import 'package:flutter/foundation.dart';

/// Media category for an attached file.
enum AttachmentType {
  image('Foto'),
  video('Video'),
  audio('Audio'),
  file('Documento');

  const AttachmentType(this.labelIt);
  final String labelIt;
}

/// Visual rendering mode of an attached image inside a day sheet.
enum ImageDisplayMode {
  chip('Minimizzata'),
  small('Piccola'),
  medium('Media'),
  large('Grande');

  const ImageDisplayMode(this.labelIt);
  final String labelIt;
}

/// Metadata for a locally stored attachment linked to one or more sheets.
@immutable
class Attachment {
  const Attachment({
    required this.id,
    required this.type,
    required this.displayName,
    required this.localPath,
    required this.mimeType,
    required this.sizeBytes,
    this.displayMode = ImageDisplayMode.medium,
    this.linkedSheetIds = const [],
    required this.createdAt,
  });

  final String id;
  final AttachmentType type;
  final String displayName;
  final String localPath;
  final String mimeType;
  final int sizeBytes;
  final ImageDisplayMode displayMode;
  final List<String> linkedSheetIds;
  final DateTime createdAt;

  Attachment copyWith({
    String? displayName,
    String? localPath,
    String? mimeType,
    int? sizeBytes,
    ImageDisplayMode? displayMode,
    List<String>? linkedSheetIds,
  }) {
    return Attachment(
      id: id,
      type: type,
      displayName: displayName ?? this.displayName,
      localPath: localPath ?? this.localPath,
      mimeType: mimeType ?? this.mimeType,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      displayMode: displayMode ?? this.displayMode,
      linkedSheetIds: linkedSheetIds ?? this.linkedSheetIds,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'displayName': displayName,
        'localPath': localPath,
        'mimeType': mimeType,
        'sizeBytes': sizeBytes,
        'displayMode': displayMode.name,
        'linkedSheetIds': linkedSheetIds,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Attachment.fromJson(Map<String, dynamic> json) {
    return Attachment(
      id: json['id'] as String,
      type: AttachmentType.values.firstWhere(
        (e) => e.name == json['type'],
        orElse: () => AttachmentType.file,
      ),
      displayName: json['displayName'] as String? ?? 'Allegato',
      localPath: json['localPath'] as String? ?? '',
      mimeType: json['mimeType'] as String? ?? 'application/octet-stream',
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      displayMode: ImageDisplayMode.values.firstWhere(
        (e) => e.name == json['displayMode'],
        orElse: () => ImageDisplayMode.medium,
      ),
      linkedSheetIds: (json['linkedSheetIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}
