import 'package:flutter/foundation.dart';

/// Four native Android Home Screen widget formats matching the reference APK.
enum HomeWidgetFormat {
  week('Settimana', '180×250dp+'),
  daySmall('Giorno (piccolo)', '110×110dp+'),
  dayWide('Giorno (largo)', '250×40dp+'),
  dayLarge('Giorno (grande)', '180×110dp+');

  const HomeWidgetFormat(this.labelIt, this.sizeHintIt);
  final String labelIt;
  final String sizeHintIt;
}

/// Content source rendered by a specific Home Screen widget instance.
enum HomeWidgetSourceType {
  activePlanner('Planner aperto nell’app'),
  specificPlanner('Planner specifico'),
  latestNoteAny('Nota più recente'),
  notebookLatestNote('Blocco note (ultima nota)'),
  specificNote('Nota specifica');

  const HomeWidgetSourceType(this.labelIt);
  final String labelIt;
}

/// Per-`appWidgetId` configuration (`appWidgetId == 0` serves as default template).
@immutable
class HomeWidgetConfig {
  const HomeWidgetConfig({
    required this.appWidgetId,
    this.sourceType = HomeWidgetSourceType.activePlanner,
    this.plannerId,
    this.notebookId,
    this.noteId,
    this.useCustomColors = false,
    this.headerColorValue = 0xFF008577,
    this.sheetColorValue = 0xFFFFFDF7,
    this.backgroundColorValue = 0xFFF2F4F7,
    this.fontSizeSp = 12.0,
    this.showNavArrows = true,
  });

  final int appWidgetId;
  final HomeWidgetSourceType sourceType;
  final String? plannerId;
  final String? notebookId;
  final String? noteId;
  final bool useCustomColors;
  final int headerColorValue;
  final int sheetColorValue;
  final int backgroundColorValue;
  final double fontSizeSp;
  final bool showNavArrows;

  HomeWidgetConfig copyWith({
    HomeWidgetSourceType? sourceType,
    String? plannerId,
    String? notebookId,
    String? noteId,
    bool? useCustomColors,
    int? headerColorValue,
    int? sheetColorValue,
    int? backgroundColorValue,
    double? fontSizeSp,
    bool? showNavArrows,
  }) {
    return HomeWidgetConfig(
      appWidgetId: appWidgetId,
      sourceType: sourceType ?? this.sourceType,
      plannerId: plannerId ?? this.plannerId,
      notebookId: notebookId ?? this.notebookId,
      noteId: noteId ?? this.noteId,
      useCustomColors: useCustomColors ?? this.useCustomColors,
      headerColorValue: headerColorValue ?? this.headerColorValue,
      sheetColorValue: sheetColorValue ?? this.sheetColorValue,
      backgroundColorValue: backgroundColorValue ?? this.backgroundColorValue,
      fontSizeSp: fontSizeSp ?? this.fontSizeSp,
      showNavArrows: showNavArrows ?? this.showNavArrows,
    );
  }

  Map<String, dynamic> toJson() => {
        'appWidgetId': appWidgetId,
        'sourceType': sourceType.name,
        'plannerId': plannerId,
        'notebookId': notebookId,
        'noteId': noteId,
        'useCustomColors': useCustomColors,
        'headerColorValue': headerColorValue,
        'sheetColorValue': sheetColorValue,
        'backgroundColorValue': backgroundColorValue,
        'fontSizeSp': fontSizeSp,
        'showNavArrows': showNavArrows,
      };

  factory HomeWidgetConfig.fromJson(Map<String, dynamic> json) {
    final srcName = json['sourceType'] as String? ?? 'activePlanner';
    return HomeWidgetConfig(
      appWidgetId: json['appWidgetId'] as int? ?? 0,
      sourceType: HomeWidgetSourceType.values.firstWhere(
        (e) => e.name == srcName,
        orElse: () => HomeWidgetSourceType.activePlanner,
      ),
      plannerId: json['plannerId'] as String?,
      notebookId: json['notebookId'] as String?,
      noteId: json['noteId'] as String?,
      useCustomColors: json['useCustomColors'] as bool? ?? false,
      headerColorValue: json['headerColorValue'] as int? ?? 0xFF008577,
      sheetColorValue: json['sheetColorValue'] as int? ?? 0xFFFFFDF7,
      backgroundColorValue: json['backgroundColorValue'] as int? ?? 0xFFF2F4F7,
      fontSizeSp:
          ((json['fontSizeSp'] as num?)?.toDouble() ?? 12.0).clamp(9.0, 22.0),
      showNavArrows: json['showNavArrows'] as bool? ?? true,
    );
  }
}

/// Represents a Home Screen widget instance placed on the Android launcher.
@immutable
class InstalledHomeWidget {
  const InstalledHomeWidget({
    required this.appWidgetId,
    required this.format,
  });

  final int appWidgetId;
  final HomeWidgetFormat format;
}
