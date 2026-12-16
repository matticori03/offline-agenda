import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:perfect_freehand/perfect_freehand.dart';
import 'package:uuid/uuid.dart';

import '../../../core/models/handwriting.dart';
import '../services/digital_ink_service.dart';

/// Output returned by [HandwritingPadDialog].
class HandwritingPadResult {
  const HandwritingPadResult({
    this.block,
    this.convertedText,
  });

  final HandwritingStrokeBlock? block;
  final String? convertedText;
}

/// Interactive S Pen / finger handwriting pad using `perfect_freehand` and ML Kit Digital Ink.
class HandwritingPadDialog extends StatefulWidget {
  const HandwritingPadDialog({
    super.key,
    required this.mode,
    required this.writeWithFinger,
    required this.initialColorValue,
    required this.initialStrokeWidth,
    this.existingBlock,
  });

  final HandwritingMode mode;
  final bool writeWithFinger;
  final int initialColorValue;
  final double initialStrokeWidth;
  final HandwritingStrokeBlock? existingBlock;

  @override
  State<HandwritingPadDialog> createState() => _HandwritingPadDialogState();
}

class _HandwritingPadDialogState extends State<HandwritingPadDialog> {
  static const Uuid _uuid = Uuid();
  late List<InkStroke> _strokes;
  List<InkPoint> _activePoints = [];
  late int _colorValue;
  late double _strokeWidth;
  bool _isRecognizing = false;
  int _activePointerCount = 0;
  int? _activeInkPointer;

  static const List<int> _inkColors = [
    0xFF1E2022,
    0xFF1976D2,
    0xFFD32F2F,
    0xFF388E3C,
    0xFF7B1FA2,
    0xFFF57C00,
  ];

  @override
  void initState() {
    super.initState();
    _strokes = List<InkStroke>.from(widget.existingBlock?.strokes ?? const []);
    _colorValue = widget.initialColorValue;
    _strokeWidth = widget.initialStrokeWidth;
  }

  bool _shouldCapturePointer(PointerEvent event) {
    final isStylus = event.kind == PointerDeviceKind.stylus ||
        event.kind == PointerDeviceKind.invertedStylus;
    if (isStylus) return true;
    // Allow mouse in testing/desktop or finger when writeWithFinger is enabled.
    if (event.kind == PointerDeviceKind.mouse) return true;
    return widget.writeWithFinger && _activePointerCount <= 1;
  }

  Future<void> _confirm(Size canvasSize) async {
    if (_strokes.isEmpty) {
      Navigator.pop(context);
      return;
    }

    setState(() => _isRecognizing = true);
    final res = await DigitalInkService.recognizeStrokes(
      _strokes,
      writingWidth: canvasSize.width,
      writingHeight: canvasSize.height,
    );
    if (!mounted) return;
    setState(() => _isRecognizing = false);

    if (widget.mode == HandwritingMode.convertToText) {
      if (!res.isSuccess || res.text.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res.errorMessage ?? 'Nessun testo riconosciuto dalla calligrafia.',
            ),
          ),
        );
        return;
      }
      Navigator.pop(
        context,
        HandwritingPadResult(convertedText: res.text),
      );
      return;
    }

    final block = HandwritingStrokeBlock(
      id: widget.existingBlock?.id ?? _uuid.v4(),
      strokes: _strokes,
      recognizedText: res.text,
      canvasWidth: canvasSize.width,
      canvasHeight: canvasSize.height,
      createdAt: widget.existingBlock?.createdAt ?? DateTime.now(),
    );
    Navigator.pop(context, HandwritingPadResult(block: block));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const canvasSize = Size(360, 220);

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.draw_outlined, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Scrittura a mano',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          '${widget.mode.labelIt} • ${widget.writeWithFinger ? "S Pen e dito attivi" : "Solo S Pen / stilo"}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Annulla tratto',
                    icon: const Icon(Icons.undo),
                    onPressed: _strokes.isEmpty
                        ? null
                        : () => setState(() => _strokes.removeLast()),
                  ),
                  IconButton(
                    tooltip: 'Cancella tutto',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: _strokes.isEmpty
                        ? null
                        : () => setState(() => _strokes.clear()),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final c in _inkColors)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => setState(() => _colorValue = c),
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: Color(c),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _colorValue == c
                                  ? Theme.of(context).colorScheme.primary
                                  : Colors.grey.shade400,
                              width: _colorValue == c ? 2.5 : 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    child: Slider(
                      min: 1.5,
                      max: 7.0,
                      value: _strokeWidth,
                      onChanged: (v) => setState(() => _strokeWidth = v),
                    ),
                  ),
                ],
              ),
              Container(
                height: canvasSize.height,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E1F22) : const Color(0xFFFFFDF7),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Theme.of(context).dividerColor),
                ),
                clipBehavior: Clip.antiAlias,
                child: Listener(
                  onPointerDown: (event) {
                    _activePointerCount++;
                    if (!_shouldCapturePointer(event)) {
                      _activeInkPointer = null;
                      return;
                    }
                    _activeInkPointer = event.pointer;
                    final pos = event.localPosition;
                    setState(() {
                      _activePoints = [
                        InkPoint(
                          x: pos.dx,
                          y: pos.dy,
                          pressure: event.pressure > 0 ? event.pressure : 0.5,
                          timestampMs: DateTime.now().millisecondsSinceEpoch,
                        ),
                      ];
                    });
                  },
                  onPointerMove: (event) {
                    if (_activeInkPointer != event.pointer) return;
                    final pos = event.localPosition;
                    setState(() {
                      _activePoints = [
                        ..._activePoints,
                        InkPoint(
                          x: pos.dx,
                          y: pos.dy,
                          pressure: event.pressure > 0 ? event.pressure : 0.5,
                          timestampMs: DateTime.now().millisecondsSinceEpoch,
                        ),
                      ];
                    });
                  },
                  onPointerUp: (event) {
                    _activePointerCount =
                        (_activePointerCount - 1).clamp(0, 10);
                    if (_activeInkPointer == event.pointer &&
                        _activePoints.isNotEmpty) {
                      setState(() {
                        _strokes = [
                          ..._strokes,
                          InkStroke(
                            points: _activePoints,
                            colorValue: _colorValue,
                            strokeWidth: _strokeWidth,
                          ),
                        ];
                        _activePoints = [];
                        _activeInkPointer = null;
                      });
                    }
                  },
                  onPointerCancel: (_) {
                    _activePointerCount =
                        (_activePointerCount - 1).clamp(0, 10);
                    _activePoints = [];
                    _activeInkPointer = null;
                  },
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: InkStrokesPainter(
                      strokes: [
                        ..._strokes,
                        if (_activePoints.isNotEmpty)
                          InkStroke(
                            points: _activePoints,
                            colorValue: _colorValue,
                            strokeWidth: _strokeWidth,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              if (_isRecognizing)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: LinearProgressIndicator(),
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isRecognizing ? null : () => Navigator.pop(context),
                    child: const Text('Annulla'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _isRecognizing
                        ? null
                        : () => _confirm(canvasSize),
                    icon: const Icon(Icons.check, size: 18),
                    label: Text(
                      widget.mode == HandwritingMode.convertToText
                          ? 'Converti e inserisci'
                          : (widget.existingBlock != null
                              ? 'Aggiorna'
                              : 'Salva calligrafia'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Renders [InkStroke]s smoothly using `perfect_freehand`.
class InkStrokesPainter extends CustomPainter {
  InkStrokesPainter({
    required this.strokes,
    this.activePoints,
    this.activeColorValue,
    this.activeStrokeWidth,
    this.scaleX = 1.0,
    this.scaleY = 1.0,
    super.repaint,
  });

  final List<InkStroke> strokes;
  final List<InkPoint>? activePoints;
  final int? activeColorValue;
  final double? activeStrokeWidth;
  final double scaleX;
  final double scaleY;

  static final Expando<Path> _pathCache = Expando<Path>('inkStrokePath');

  Path? _buildFreehandPath(List<InkPoint> points, double strokeWidth) {
    if (points.isEmpty) return null;
    final vectors = points
        .map(
          (p) => PointVector(
            p.x * scaleX,
            p.y * scaleY,
            p.pressure,
          ),
        )
        .toList();

    final outline = getStroke(
      vectors,
      options: StrokeOptions(
        size: strokeWidth * ((scaleX + scaleY) / 2) * 1.6,
        thinning: 0.45,
        smoothing: 0.5,
        streamline: 0.5,
        simulatePressure: false,
        isComplete: true,
      ),
    );
    if (outline.isEmpty) return null;

    final path = Path()..moveTo(outline.first.dx, outline.first.dy);
    for (var i = 1; i < outline.length - 1; i++) {
      final p0 = outline[i];
      final p1 = outline[i + 1];
      path.quadraticBezierTo(
        p0.dx,
        p0.dy,
        (p0.dx + p1.dx) / 2,
        (p0.dy + p1.dy) / 2,
      );
    }
    path.close();
    return path;
  }

  void _paintFinishedStroke(Canvas canvas, InkStroke stroke) {
    if (stroke.points.isEmpty) return;
    final isUnscaled = scaleX == 1.0 && scaleY == 1.0;
    Path? path = isUnscaled ? _pathCache[stroke] : null;
    if (path == null) {
      path = _buildFreehandPath(stroke.points, stroke.strokeWidth);
      if (path == null) return;
      if (isUnscaled) {
        _pathCache[stroke] = path;
      }
    }
    final paint = Paint()
      ..color = Color(stroke.colorValue)
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, paint);
  }

  void _paintLiveStroke(
    Canvas canvas,
    List<InkPoint> points,
    int colorValue,
    double strokeWidth,
  ) {
    if (points.isEmpty) return;
    final scaledWidth = strokeWidth * ((scaleX + scaleY) / 2) * 1.15;
    if (points.length == 1) {
      final p = points.first;
      canvas.drawCircle(
        Offset(p.x * scaleX, p.y * scaleY),
        scaledWidth * 0.5,
        Paint()
          ..color = Color(colorValue)
          ..style = PaintingStyle.fill,
      );
      return;
    }

    final first = points.first;
    final path = Path()..moveTo(first.x * scaleX, first.y * scaleY);
    for (var i = 1; i < points.length - 1; i++) {
      final p0x = points[i].x * scaleX;
      final p0y = points[i].y * scaleY;
      final p1x = points[i + 1].x * scaleX;
      final p1y = points[i + 1].y * scaleY;
      path.quadraticBezierTo(p0x, p0y, (p0x + p1x) / 2, (p0y + p1y) / 2);
    }
    final last = points.last;
    path.lineTo(last.x * scaleX, last.y * scaleY);

    final paint = Paint()
      ..color = Color(colorValue)
      ..style = PaintingStyle.stroke
      ..strokeWidth = scaledWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    for (final stroke in strokes) {
      _paintFinishedStroke(canvas, stroke);
    }
    if (activePoints != null && activePoints!.isNotEmpty) {
      _paintLiveStroke(
        canvas,
        activePoints!,
        activeColorValue ?? 0xFF1E2022,
        activeStrokeWidth ?? 2.8,
      );
    }
  }

  @override
  bool shouldRepaint(covariant InkStrokesPainter oldDelegate) {
    return oldDelegate.strokes != strokes ||
        oldDelegate.activePoints != activePoints ||
        oldDelegate.activeColorValue != activeColorValue ||
        oldDelegate.activeStrokeWidth != activeStrokeWidth ||
        oldDelegate.scaleX != scaleX ||
        oldDelegate.scaleY != scaleY;
  }
}
