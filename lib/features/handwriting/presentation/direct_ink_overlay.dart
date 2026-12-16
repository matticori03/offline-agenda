import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../../core/models/handwriting.dart';
import '../services/digital_ink_service.dart';
import 'handwriting_pad_dialog.dart';

/// Direct in-place handwriting canvas overlay for S Pen / single-finger writing.
///
/// Strokes are drawn live over the child content with zero widget rebuilds per
/// sample; after 1400ms of pen inactivity they commit either to typed text
/// ([HandwritingMode.convertToText]) or to a cropped inline ink block
/// ([HandwritingMode.keepInk]) with zero modal popups.
class DirectInkOverlay extends StatefulWidget {
  const DirectInkOverlay({
    super.key,
    required this.mode,
    required this.writeWithFinger,
    required this.readOnly,
    required this.inkColorValue,
    required this.inkStrokeWidth,
    required this.builder,
    required this.onCommitText,
    required this.onCommitInkBlock,
    this.onBackgroundRecognized,
  });

  final HandwritingMode mode;
  final bool writeWithFinger;
  final bool readOnly;
  final int inkColorValue;
  final double inkStrokeWidth;
  final Widget Function(BuildContext context, bool isDrawing) builder;
  final Future<void> Function(String text) onCommitText;
  final Future<void> Function(HandwritingStrokeBlock block) onCommitInkBlock;
  final Future<void> Function(String blockId, String recognizedText)?
      onBackgroundRecognized;

  @override
  State<DirectInkOverlay> createState() => _DirectInkOverlayState();
}

class _DirectInkOverlayState extends State<DirectInkOverlay> {
  static const Uuid _uuid = Uuid();

  final GlobalKey _overlayKey = GlobalKey();
  final Set<int> _activeTouchPointers = {};
  final List<InkStroke> _strokes = [];
  final ValueNotifier<int> _paintTick = ValueNotifier<int>(0);
  final List<InkPoint> _currentPoints = [];
  int? _activePointer;
  PointerDeviceKind? _activePointerKind;
  Offset? _downPos;
  bool _isDrawing = false;
  bool _isRecognizing = false;
  Timer? _commitTimer;

  @override
  void dispose() {
    _commitTimer?.cancel();
    _paintTick.dispose();
    super.dispose();
  }

  bool _isStylus(PointerEvent event) =>
      event.kind == PointerDeviceKind.stylus ||
      event.kind == PointerDeviceKind.invertedStylus;

  bool _canDraw(PointerEvent event) {
    if (widget.readOnly || widget.mode == HandwritingMode.disabled) {
      return false;
    }
    if (_isStylus(event)) return true;
    return widget.writeWithFinger && _activeTouchPointers.length <= 1;
  }

  void _onPointerDown(PointerDownEvent event) {
    final stylus = _isStylus(event);
    if (!stylus) {
      _activeTouchPointers.add(event.pointer);
    }

    // Strict stylus palm rejection: never let accidental finger/palm touches
    // interrupt, clear, or restart state while a stylus stroke is active.
    if (_activePointer != null &&
        (_activePointerKind == PointerDeviceKind.stylus ||
            _activePointerKind == PointerDeviceKind.invertedStylus) &&
        !stylus) {
      return;
    }

    if (!_canDraw(event)) {
      // Multi-finger touch cancels single-finger drawing cleanly to allow scroll.
      if (!widget.readOnly &&
          _activePointer != null &&
          _activePointerKind == PointerDeviceKind.touch &&
          _activeTouchPointers.length > 1) {
        setState(() {
          _activePointer = null;
          _activePointerKind = null;
          _downPos = null;
          _currentPoints.clear();
          _isDrawing = _strokes.isNotEmpty;
        });
        _paintTick.value++;
        if (_strokes.isNotEmpty) {
          _commitTimer?.cancel();
          _commitTimer =
              Timer(const Duration(milliseconds: 1400), _commitStrokes);
        }
      } else if (_activePointer == null &&
          _strokes.isEmpty &&
          _isDrawing &&
          !_isRecognizing) {
        // Self-healing guard so accidental touch never leaves _isDrawing stuck.
        setState(() => _isDrawing = false);
      }
      return;
    }

    if (_isRecognizing) return;

    unawaited(DigitalInkService.warmUp());
    _commitTimer?.cancel();
    _activePointer = event.pointer;
    _activePointerKind = event.kind;
    _downPos = event.localPosition;
    _currentPoints
      ..clear()
      ..add(
        InkPoint(
          x: event.localPosition.dx,
          y: event.localPosition.dy,
          pressure: event.pressure > 0 ? event.pressure : 0.5,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    _paintTick.value++;
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (event.pointer != _activePointer) return;
    final down = _downPos;
    if (down == null) return;

    if (!_isDrawing && (event.localPosition - down).distance > 8.0) {
      setState(() => _isDrawing = true);
    }

    if (_currentPoints.isNotEmpty) {
      final last = _currentPoints.last;
      final dx = event.localPosition.dx - last.x;
      final dy = event.localPosition.dy - last.y;
      if ((dx * dx + dy * dy) < 4.0) return;
    }

    _currentPoints.add(
      InkPoint(
        x: event.localPosition.dx,
        y: event.localPosition.dy,
        pressure: event.pressure > 0 ? event.pressure : 0.5,
        timestampMs: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    _paintTick.value++;
  }

  void _onPointerEnd(PointerEvent event) {
    _activeTouchPointers.remove(event.pointer);
    if (event.pointer != _activePointer) return;

    final wasDrawing = _isDrawing;
    _activePointer = null;
    _activePointerKind = null;
    _downPos = null;

    if (wasDrawing && _currentPoints.length >= 2) {
      _strokes.add(
        InkStroke(
          points: List<InkPoint>.from(_currentPoints),
          colorValue: widget.inkColorValue,
          strokeWidth: widget.inkStrokeWidth,
        ),
      );
      _currentPoints.clear();
      _paintTick.value++;
      _commitTimer?.cancel();
      _commitTimer = Timer(const Duration(milliseconds: 1400), _commitStrokes);
    } else {
      _currentPoints.clear();
      _paintTick.value++;
      if (_strokes.isNotEmpty) {
        // Restart commit timer after a short tap so prior strokes don't freeze.
        _commitTimer?.cancel();
        _commitTimer =
            Timer(const Duration(milliseconds: 1400), _commitStrokes);
      } else if (_isDrawing) {
        setState(() => _isDrawing = false);
      }
    }
  }

  Future<void> _commitStrokes() async {
    if (_isRecognizing || _strokes.isEmpty || !mounted) return;

    final committed = List<InkStroke>.from(_strokes);
    final size = _overlayKey.currentContext?.size ?? const Size(320, 180);

    try {
      if (widget.mode == HandwritingMode.convertToText) {
        // Keep strokes visible during recognition so the page never flashes blank.
        setState(() => _isRecognizing = true);
        final res = await DigitalInkService.recognizeStrokes(
          committed,
          writingWidth: size.width,
          writingHeight: size.height,
        );
        if (!mounted) return;

        final text = res.text.trim();
        if (res.isSuccess && text.isNotEmpty) {
          setState(() {
            _strokes.clear();
            _currentPoints.clear();
            _isDrawing = false;
            _isRecognizing = false;
          });
          _paintTick.value++;
          await widget.onCommitText(text);
          return;
        }

        setState(() {
          _strokes.clear();
          _currentPoints.clear();
          _isDrawing = false;
          _isRecognizing = false;
        });
        _paintTick.value++;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 2),
            content: Text(
              res.errorMessage ??
                  'Testo non riconosciuto: salvato come calligrafia.',
            ),
          ),
        );
        // Fallback to keeping the ink block so strokes are never lost.
      } else {
        setState(() {
          _strokes.clear();
          _currentPoints.clear();
          _isDrawing = false;
        });
        _paintTick.value++;
      }

      final cropped = _cropVertically(committed, size.width);
      final block = HandwritingStrokeBlock(
        id: _uuid.v4(),
        strokes: cropped.strokes,
        recognizedText: '',
        canvasWidth: cropped.width,
        canvasHeight: cropped.height,
        createdAt: DateTime.now(),
      );
      await widget.onCommitInkBlock(block);

      // Run OCR silently in background without blocking subsequent pen input.
      if (widget.onBackgroundRecognized != null) {
        unawaited(
          DigitalInkService.recognizeStrokes(
            committed,
            writingWidth: size.width,
            writingHeight: size.height,
          ).then((bg) async {
            final rec = bg.text.trim();
            if (bg.isSuccess && rec.isNotEmpty) {
              await widget.onBackgroundRecognized!(block.id, rec);
            }
          }),
        );
      }
    } finally {
      if (mounted && _isRecognizing) {
        setState(() {
          _isRecognizing = false;
          _isDrawing = _strokes.isNotEmpty;
        });
      }
    }
  }

  ({List<InkStroke> strokes, double width, double height}) _cropVertically(
    List<InkStroke> strokes,
    double canvasWidth,
  ) {
    var minY = double.infinity;
    var maxY = double.negativeInfinity;
    for (final s in strokes) {
      for (final p in s.points) {
        if (p.y < minY) minY = p.y;
        if (p.y > maxY) maxY = p.y;
      }
    }
    if (!minY.isFinite || !maxY.isFinite) {
      return (strokes: strokes, width: canvasWidth, height: 80.0);
    }

    const pad = 10.0;
    final shiftY = minY - pad;
    final rawHeight = (maxY - minY) + pad * 2;
    final height = rawHeight.clamp(48.0, 220.0);

    final shifted = [
      for (final s in strokes)
        InkStroke(
          colorValue: s.colorValue,
          strokeWidth: s.strokeWidth,
          points: [
            for (final p in s.points)
              InkPoint(
                x: p.x,
                y: p.y - shiftY,
                pressure: p.pressure,
                timestampMs: p.timestampMs,
              ),
          ],
        ),
    ];

    return (
      strokes: shifted,
      width: canvasWidth > 40 ? canvasWidth : 320.0,
      height: height,
    );
  }

  @override
  Widget build(BuildContext context) {
    final canWrite = !widget.readOnly && widget.mode != HandwritingMode.disabled;
    final drawDevices = widget.writeWithFinger
        ? const {
            PointerDeviceKind.stylus,
            PointerDeviceKind.invertedStylus,
            PointerDeviceKind.touch,
          }
        : const {
            PointerDeviceKind.stylus,
            PointerDeviceKind.invertedStylus,
          };

    Widget content = Stack(
      children: [
        widget.builder(context, _isDrawing),
        if (_isDrawing || _strokes.isNotEmpty)
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: InkStrokesPainter(
                    strokes: _strokes,
                    activePoints: _currentPoints,
                    activeColorValue: widget.inkColorValue,
                    activeStrokeWidth: widget.inkStrokeWidth,
                    repaint: _paintTick,
                  ),
                ),
              ),
            ),
          ),
        if (_isRecognizing)
          const Positioned(
            right: 8,
            top: 6,
            child: IgnorePointer(
              child: SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ),
      ],
    );

    if (canWrite) {
      content = RawGestureDetector(
        behavior: HitTestBehavior.translucent,
        gestures: <Type, GestureRecognizerFactory>{
          PanGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<PanGestureRecognizer>(
            () => PanGestureRecognizer(supportedDevices: drawDevices),
            (instance) {
              instance
                ..onStart = (_) {}
                ..onUpdate = (_) {}
                ..onEnd = (_) {};
            },
          ),
        },
        child: content,
      );
    }

    return Listener(
      key: _overlayKey,
      behavior: HitTestBehavior.translucent,
      onPointerDown: _onPointerDown,
      onPointerMove: _onPointerMove,
      onPointerUp: _onPointerEnd,
      onPointerCancel: _onPointerEnd,
      child: content,
    );
  }
}
