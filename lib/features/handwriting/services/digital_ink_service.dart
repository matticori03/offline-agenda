import 'dart:async';

import 'package:google_mlkit_digital_ink_recognition/google_mlkit_digital_ink_recognition.dart'
    as mlkit;

import '../../../core/models/handwriting.dart';

/// Result of an on-device ML Kit Digital Ink handwriting recognition attempt.
class DigitalInkResult {
  const DigitalInkResult({
    this.text = '',
    this.errorMessage,
  });

  final String text;
  final String? errorMessage;

  bool get isSuccess => errorMessage == null;
}

/// Converts vector strokes to text using a persistent cached Google ML Kit recognizer.
class DigitalInkService {
  DigitalInkService._();

  static final mlkit.DigitalInkRecognizerModelManager _modelManager =
      mlkit.DigitalInkRecognizerModelManager();
  static final Set<String> _downloadedLanguages = {};
  static final Map<String, mlkit.DigitalInkRecognizer> _recognizers = {};
  static final Map<String, Future<mlkit.DigitalInkRecognizer?>> _initFutures =
      {};

  static Future<mlkit.DigitalInkRecognizer?> _ensureRecognizer(
    String languageCode,
  ) {
    final existing = _recognizers[languageCode];
    if (existing != null) return Future.value(existing);

    return _initFutures.putIfAbsent(languageCode, () async {
      try {
        if (!_downloadedLanguages.contains(languageCode)) {
          final downloaded =
              await _modelManager.isModelDownloaded(languageCode);
          if (!downloaded) {
            final ok = await _modelManager.downloadModel(
              languageCode,
              isWifiRequired: false,
            );
            if (!ok) return null;
          }
          _downloadedLanguages.add(languageCode);
        }
        final rec = mlkit.DigitalInkRecognizer(languageCode: languageCode);
        _recognizers[languageCode] = rec;
        return rec;
      } catch (_) {
        return null;
      } finally {
        _initFutures.remove(languageCode);
      }
    });
  }

  /// Preloads the language model & recognizer in RAM before strokes finish.
  static Future<void> warmUp({String languageCode = 'it'}) async {
    try {
      await _ensureRecognizer(languageCode);
    } catch (_) {
      // Best-effort prewarm; failures surface on actual recognizeStrokes call.
    }
  }

  static Future<DigitalInkResult> recognizeStrokes(
    List<InkStroke> strokes, {
    String languageCode = 'it',
    double? writingWidth,
    double? writingHeight,
  }) async {
    if (strokes.isEmpty) {
      return const DigitalInkResult(text: '');
    }

    try {
      final recognizer = await _ensureRecognizer(languageCode);
      if (recognizer == null) {
        return const DigitalInkResult(
          errorMessage:
              'Impossibile scaricare ciò che serve per leggere la tua calligrafia. Connettiti a Internet e riprova.',
        );
      }

      final ink = mlkit.Ink();
      for (final s in strokes) {
        if (s.points.isEmpty) continue;
        final mlStroke = mlkit.Stroke();
        for (final pt in s.points) {
          mlStroke.points.add(
            mlkit.StrokePoint(x: pt.x, y: pt.y, t: pt.timestampMs),
          );
        }
        ink.strokes.add(mlStroke);
      }

      final context = (writingWidth != null && writingHeight != null)
          ? mlkit.DigitalInkRecognitionContext(
              writingArea: mlkit.WritingArea(
                width: writingWidth,
                height: writingHeight,
              ),
            )
          : null;

      final candidates = await recognizer.recognize(ink, context: context);
      final best = candidates.isNotEmpty ? candidates.first.text.trim() : '';
      return DigitalInkResult(text: best);
    } catch (_) {
      // Evict stale recognizer so the next attempt can reinitialize cleanly.
      final stale = _recognizers.remove(languageCode);
      unawaited(stale?.close());
      return const DigitalInkResult(
        errorMessage:
            'Impossibile leggere quello che hai scritto al momento. La calligrafia resta salvata se usi "Mantieni la mia calligrafia".',
      );
    }
  }
}
