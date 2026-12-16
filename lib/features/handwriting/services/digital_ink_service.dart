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

/// Converts vector strokes to text using Google ML Kit Digital Ink Recognition.
class DigitalInkService {
  DigitalInkService._();

  static final mlkit.DigitalInkRecognizerModelManager _modelManager =
      mlkit.DigitalInkRecognizerModelManager();

  static Future<DigitalInkResult> recognizeStrokes(
    List<InkStroke> strokes, {
    String languageCode = 'it',
    double? writingWidth,
    double? writingHeight,
  }) async {
    if (strokes.isEmpty) {
      return const DigitalInkResult(text: '');
    }

    mlkit.DigitalInkRecognizer? recognizer;
    try {
      final downloaded = await _modelManager.isModelDownloaded(languageCode);
      if (!downloaded) {
        final ok = await _modelManager.downloadModel(
          languageCode,
          isWifiRequired: false,
        );
        if (!ok) {
          return const DigitalInkResult(
            errorMessage:
                'Impossibile scaricare ciò che serve per leggere la tua calligrafia. Connettiti a Internet e riprova.',
          );
        }
      }

      recognizer = mlkit.DigitalInkRecognizer(languageCode: languageCode);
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
      return const DigitalInkResult(
        errorMessage:
            'Impossibile leggere quello che hai scritto al momento. La calligrafia resta salvata se usi "Mantieni la mia calligrafia".',
      );
    } finally {
      await recognizer?.close();
    }
  }
}
