import 'package:flutter/foundation.dart';

/// Sorting strategies supported inside a notebook's note list.
enum NoteSortOrder {
  newestFirst('Più recenti prima'),
  oldestFirst('Più vecchi prima'),
  titleAsc('Titolo (A-Z)'),
  titleDesc('Titolo (Z-A)'),
  byColor('Per colore');

  const NoteSortOrder(this.labelIt);
  final String labelIt;
}

/// Independent container for free-form notes (Phase 5).
@immutable
class Notebook {
  const Notebook({
    required this.id,
    required this.name,
    required this.sortOrder,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final int sortOrder;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Validates a notebook name (non-empty and case-insensitively unique).
  static String? validateName(
    String raw,
    Iterable<Notebook> existing, {
    String? ignoreId,
  }) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return 'Inserisci un nome per il blocco note';
    }
    final lower = trimmed.toLowerCase();
    final duplicate = existing.any(
      (n) => n.id != ignoreId && n.name.trim().toLowerCase() == lower,
    );
    if (duplicate) {
      return 'Esiste già un blocco note con questo nome';
    }
    return null;
  }

  Notebook copyWith({
    String? name,
    int? sortOrder,
    DateTime? updatedAt,
  }) {
    return Notebook(
      id: id,
      name: name ?? this.name,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'sortOrder': sortOrder,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory Notebook.fromJson(Map<String, dynamic> json) {
    return Notebook(
      id: json['id'] as String,
      name: json['name'] as String,
      sortOrder: json['sortOrder'] as int? ?? 0,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
    );
  }
}

/// A standalone rich-text note belonging to a [Notebook].
@immutable
class Note {
  const Note({
    required this.id,
    required this.notebookId,
    required this.title,
    this.plainText = '',
    this.deltaJson,
    this.colorValue,
    this.isPinned = false,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String notebookId;
  final String title;
  final String plainText;
  final String? deltaJson;
  final int? colorValue;
  final bool isPinned;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Soft & accent ARGB colors available for quick note tinting.
  static const List<int> presetColors = [
    0xFFFFF59D, // Giallo pastello
    0xFFFFCC80, // Arancio morbido
    0xFFFFAB91, // Corallo chiaro
    0xFFEF9A9A, // Rosa/rosso tenue
    0xFFE1BEE7, // Lilla
    0xFFB39DDB, // Lavanda
    0xFF90CAF9, // Azzurro
    0xFF80DEEA, // Ciano
    0xFFA5D6A7, // Verde menta
    0xFFD7CCC8, // Sabbia
  ];

  /// Validates a note title (non-empty and unique within the same notebook).
  static String? validateTitle(
    String raw,
    Iterable<Note> existingInNotebook, {
    String? ignoreId,
  }) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return 'Inserisci un titolo per la nota';
    }
    final lower = trimmed.toLowerCase();
    final duplicate = existingInNotebook.any(
      (n) => n.id != ignoreId && n.title.trim().toLowerCase() == lower,
    );
    if (duplicate) {
      return 'Esiste già una nota con questo titolo in questo blocco note';
    }
    return null;
  }

  Note copyWith({
    String? notebookId,
    String? title,
    String? plainText,
    String? deltaJson,
    int? colorValue,
    bool clearColor = false,
    bool? isPinned,
    DateTime? updatedAt,
  }) {
    return Note(
      id: id,
      notebookId: notebookId ?? this.notebookId,
      title: title ?? this.title,
      plainText: plainText ?? this.plainText,
      deltaJson: deltaJson ?? this.deltaJson,
      colorValue: clearColor ? null : (colorValue ?? this.colorValue),
      isPinned: isPinned ?? this.isPinned,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'notebookId': notebookId,
        'title': title,
        'plainText': plainText,
        'deltaJson': deltaJson,
        'colorValue': colorValue,
        'isPinned': isPinned,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory Note.fromJson(Map<String, dynamic> json) {
    return Note(
      id: json['id'] as String,
      notebookId: json['notebookId'] as String,
      title: json['title'] as String,
      plainText: json['plainText'] as String? ?? '',
      deltaJson: json['deltaJson'] as String?,
      colorValue: json['colorValue'] as int?,
      isPinned: json['isPinned'] as bool? ?? false,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
    );
  }
}

/// Sorts [notes] keeping pinned notes first and applying [order] within each group.
List<Note> sortNotes(Iterable<Note> notes, NoteSortOrder order) {
  final list = notes.toList();
  int compareWithinGroup(Note a, Note b) {
    switch (order) {
      case NoteSortOrder.newestFirst:
        return b.updatedAt.compareTo(a.updatedAt);
      case NoteSortOrder.oldestFirst:
        return a.updatedAt.compareTo(b.updatedAt);
      case NoteSortOrder.titleAsc:
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      case NoteSortOrder.titleDesc:
        return b.title.toLowerCase().compareTo(a.title.toLowerCase());
      case NoteSortOrder.byColor:
        if (a.colorValue != null && b.colorValue == null) return -1;
        if (a.colorValue == null && b.colorValue != null) return 1;
        if (a.colorValue != null && b.colorValue != null) {
          final colorCmp = a.colorValue!.compareTo(b.colorValue!);
          if (colorCmp != 0) return colorCmp;
        }
        return b.updatedAt.compareTo(a.updatedAt);
    }
  }

  list.sort((a, b) {
    if (a.isPinned != b.isPinned) {
      return a.isPinned ? -1 : 1;
    }
    return compareWithinGroup(a, b);
  });
  return list;
}
