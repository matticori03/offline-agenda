import 'package:flutter/foundation.dart';

/// How S Pen / finger handwriting is handled on day sheets.
enum HandwritingMode {
  keepInk('Mantieni la mia calligrafia'),
  convertToText('Converti in testo digitato'),
  disabled('Disattivata');

  const HandwritingMode(this.labelIt);
  final String labelIt;
}

/// Single sampled ink point with optional stylus pressure and timestamp.
@immutable
class InkPoint {
  const InkPoint({
    required this.x,
    required this.y,
    this.pressure = 0.5,
    this.timestampMs = 0,
  });

  final double x;
  final double y;
  final double pressure;
  final int timestampMs;

  Map<String, dynamic> toJson() => {
        'x': x,
        'y': y,
        'p': pressure,
        't': timestampMs,
      };

  factory InkPoint.fromJson(Map<String, dynamic> json) {
    return InkPoint(
      x: (json['x'] as num).toDouble(),
      y: (json['y'] as num).toDouble(),
      pressure: (json['p'] as num?)?.toDouble() ?? 0.5,
      timestampMs: (json['t'] as num?)?.toInt() ?? 0,
    );
  }
}

/// A single continuous stroke drawn with S Pen, stylus, or finger.
@immutable
class InkStroke {
  const InkStroke({
    required this.points,
    required this.colorValue,
    required this.strokeWidth,
  });

  final List<InkPoint> points;
  final int colorValue;
  final double strokeWidth;

  Map<String, dynamic> toJson() => {
        'points': points.map((p) => p.toJson()).toList(),
        'colorValue': colorValue,
        'strokeWidth': strokeWidth,
      };

  factory InkStroke.fromJson(Map<String, dynamic> json) {
    final ptsRaw = json['points'] as List<dynamic>? ?? const [];
    return InkStroke(
      points: ptsRaw
          .map((e) => InkPoint.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      colorValue: json['colorValue'] as int? ?? 0xFF1E2022,
      strokeWidth: (json['strokeWidth'] as num?)?.toDouble() ?? 2.8,
    );
  }
}

/// Saved handwriting block embedded inline in a day sheet.
@immutable
class HandwritingStrokeBlock {
  const HandwritingStrokeBlock({
    required this.id,
    required this.strokes,
    this.recognizedText = '',
    this.canvasWidth = 360.0,
    this.canvasHeight = 160.0,
    required this.createdAt,
  });

  final String id;
  final List<InkStroke> strokes;
  final String recognizedText;
  final double canvasWidth;
  final double canvasHeight;
  final DateTime createdAt;

  HandwritingStrokeBlock copyWith({
    List<InkStroke>? strokes,
    String? recognizedText,
    double? canvasWidth,
    double? canvasHeight,
  }) {
    return HandwritingStrokeBlock(
      id: id,
      strokes: strokes ?? this.strokes,
      recognizedText: recognizedText ?? this.recognizedText,
      canvasWidth: canvasWidth ?? this.canvasWidth,
      canvasHeight: canvasHeight ?? this.canvasHeight,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'strokes': strokes.map((s) => s.toJson()).toList(),
        'recognizedText': recognizedText,
        'canvasWidth': canvasWidth,
        'canvasHeight': canvasHeight,
        'createdAt': createdAt.toIso8601String(),
      };

  factory HandwritingStrokeBlock.fromJson(Map<String, dynamic> json) {
    final strokesRaw = json['strokes'] as List<dynamic>? ?? const [];
    return HandwritingStrokeBlock(
      id: json['id'] as String,
      strokes: strokesRaw
          .map((e) => InkStroke.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      recognizedText: json['recognizedText'] as String? ?? '',
      canvasWidth: (json['canvasWidth'] as num?)?.toDouble() ?? 360.0,
      canvasHeight: (json['canvasHeight'] as num?)?.toDouble() ?? 160.0,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}
