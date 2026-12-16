import 'package:flutter/material.dart';

import '../calendar/calendar_systems.dart';
import 'attachment.dart';
import 'handwriting.dart';
import 'home_widget_config.dart';
import 'notebook.dart';
import 'reminder.dart';

/// Supported UI languages.
enum AppLanguage {
  italian('it', 'IT', 'Italiano'),
  english('en', 'US', 'English');

  const AppLanguage(this.languageCode, this.countryCode, this.label);
  final String languageCode;
  final String countryCode;
  final String label;

  Locale get locale => Locale(languageCode, countryCode);
}

/// How day sheets are arranged on the main screen.
enum SheetLayoutMode {
  sevenSheets('7 fogli (settimanale)'),
  twoSheetsSideBySide('2 fogli affiancati'),
  twoSheetsStacked('2 fogli in pila'),
  oneSheet('1 foglio (schermo intero)'),
  monthly('Mensile');

  const SheetLayoutMode(this.labelIt);
  final String labelIt;
}

/// Flow direction of day sheets in 7-sheet layout.
enum DayFlowDirection {
  leftToRight('Da sinistra a destra'),
  topToBottom("Dall'alto verso il basso");

  const DayFlowDirection(this.labelIt);
  final String labelIt;
}

/// Alignment options for top-bar shortcut icons.
enum TopBarAlignment {
  nearMenu('Accanto al menu'),
  center('Al centro'),
  oppositeMenu('Opposte al menu'),
  distributed('Distribuite');

  const TopBarAlignment(this.labelIt);
  final String labelIt;
}

/// Available shortcuts on the main screen top bar.
enum TopBarShortcut {
  goToToday('Vai a oggi', Icons.today),
  datePicker('Selettore data', Icons.calendar_month),
  layoutSwitcher('Organizzazione dei fogli', Icons.view_week_outlined),
  readOnlyLock('Blocca fogli', Icons.lock_outline),
  dualWeek('Doppia settimana', Icons.splitscreen),
  managePlanners('Gestisci planner', Icons.book_outlined),
  appColor('Colore app', Icons.palette_outlined),
  sheetLines('Righe dei fogli', Icons.format_line_spacing),
  timeColumn('Campo ora', Icons.schedule_outlined),
  writeWithFinger('Scrivi con il dito', Icons.gesture),
  photosAndFiles('Foto e file', Icons.perm_media_outlined),
  notebooks('Blocchi note', Icons.sticky_note_2_outlined),
  reminders('Promemoria e sveglie', Icons.alarm_outlined),
  exportPdf('Esporta / Stampa PDF', Icons.picture_as_pdf_outlined),
  search('Cerca', Icons.search),
  copy('Copia', Icons.copy_all_outlined),
  moveUnfinished('Sposta attività non completate', Icons.drive_file_move_outlined),
  repeatText('Ripeti testo', Icons.repeat),
  bulkClear('Cancella fogli', Icons.cleaning_services_outlined),
  settings('Impostazioni', Icons.settings_outlined);

  const TopBarShortcut(this.labelIt, this.icon);
  final String labelIt;
  final IconData icon;
}

/// Items available on the Phase 2 rich formatting toolbar.
enum EditorToolbarItem {
  undo('Annulla', Icons.undo),
  redo('Ripeti', Icons.redo),
  bold('Grassetto', Icons.format_bold),
  italic('Corsivo', Icons.format_italic),
  underline('Sottolinea', Icons.format_underlined),
  strikethrough('Barrato', Icons.format_strikethrough),
  textColor('Colore del testo', Icons.format_color_text),
  bgColor('Colore di sfondo del testo', Icons.format_color_fill),
  quickColor1('Colore 1', Icons.circle),
  quickColor2('Colore 2', Icons.circle),
  quickColor3('Colore 3', Icons.circle),
  align('Allineamento', Icons.format_align_left),
  bulletList('Elenco puntato', Icons.format_list_bulleted),
  numberedList('Elenco numerato', Icons.format_list_numbered),
  checkboxList('Elenco caselle di controllo', Icons.check_box_outlined),
  attachMedia('Allega file', Icons.attach_file),
  handwriting('Scrittura a mano', Icons.draw_outlined),
  clearFormatting('Cancella tutta la formattazione', Icons.format_clear);

  const EditorToolbarItem(this.labelIt, this.icon);
  final String labelIt;
  final IconData icon;
}

/// Settings fields that can be separated per planner.
enum PerPlannerOverrideField {
  appColor("Colore dell'app"),
  sheetColor('Colore del foglio'),
  layoutMode('Organizzazione dei fogli'),
  timeColumn('Campo ora');

  const PerPlannerOverrideField(this.labelIt);
  final String labelIt;
}

/// Optional indicator icon for today's sheet header.
enum TodayIndicatorIcon {
  none('Nessuna icona', null),
  star('Stella', Icons.star),
  circle('Cerchio', Icons.circle),
  bookmark('Segnalibro', Icons.bookmark),
  bolt('Fulmine', Icons.bolt),
  checkCircle('Spunta', Icons.check_circle),
  today('Calendario', Icons.today);

  const TodayIndicatorIcon(this.labelIt, this.iconData);
  final String labelIt;
  final IconData? iconData;
}

/// Global user preferences persisted locally.
@immutable
class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.appColorValue = 0xFF008577,
    this.sheetColorValue = 0xFFFFFDF7,
    this.layoutMode = SheetLayoutMode.sevenSheets,
    this.dayFlowDirection = DayFlowDirection.leftToRight,
    this.twoRowsInLandscape = true,
    this.pageFlipAnimation = true,
    this.showScrollOverflowArrow = true,
    this.firstDayOfWeek = DateTime.monday,
    this.showWeekNumber = true,
    this.abbreviatedDate = false,
    this.improveDateVisibility = true,
    this.showSheetLines = true,
    this.showTimeColumn = false,
    this.readOnlyLocked = false,
    this.fontFamily = 'Roboto',
    this.fontSize = 15.0,
    this.headerFontSize = 15.0,
    this.headerBoldWeight = 700,
    this.todayIndicatorIcon = TodayIndicatorIcon.star,
    this.todayHeaderColorValue = 0xFF008577,
    this.weekdayHeaderColors = const {},
    this.colorMonthlyWeekends = true,
    this.monthlyWeekendColorValue = 0xFFE53935,
    this.calendarSystem = CalendarSystem.gregorian,
    this.hijriOffsetDays = 0,
    this.showGregorianDate = true,
    this.enabledShortcuts = const [
      TopBarShortcut.goToToday,
      TopBarShortcut.datePicker,
      TopBarShortcut.layoutSwitcher,
      TopBarShortcut.readOnlyLock,
      TopBarShortcut.dualWeek,
    ],
    this.topBarIconSize = 22.0,
    this.topBarAlignment = TopBarAlignment.nearMenu,
    this.topBarIconSpacing = 4.0,
    this.separatedPerPlannerFields = const {},
    this.sevenSheetWeights = const [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
    this.activePlannerId,
    this.dualWeekEnabled = false,
    // Phase 2 — Formatting toolbar
    this.showFormattingToolbar = true,
    this.autoHideToolbar = true,
    this.stickyFormatting = false,
    this.toolbarOrder = EditorToolbarItem.values,
    this.hiddenToolbarItems = const {},
    this.enableQuickColorShortcuts = true,
    this.quickColorValues = const [0xFFD32F2F, 0xFF1976D2, 0xFF388E3C],
    this.textColorPalette = const [
      0xFF000000,
      0xFFD32F2F,
      0xFF1976D2,
      0xFF388E3C,
      0xFFF57C00,
      0xFF7B1FA2,
    ],
    this.highlightColorPalette = const [
      0xFFFFF59D,
      0xFFC8E6C9,
      0xFFBBDEFB,
      0xFFFFCDD2,
      0xFFE1BEE7,
      0xFFFFE0B2,
    ],
    // Phase 2 — Checklists
    this.checkboxColorValue = 0xFF008577,
    this.completedTaskColorValue = 0xFF757575,
    this.strikethroughCompletedTasks = true,
    this.checkboxScale = 1.0,
    this.moveCompletedToBottom = false,
    this.enableDragReorderCheckboxes = true,
    this.enableCollapsibleChecklists = true,
    // Phase 2 — Time column
    this.use24HourFormat = true,
    this.syncSheetWithTimeColumn = true,
    this.defaultTimeIntervalMinutes = 60,
    // Phase 3 — Handwriting & Media
    this.handwritingMode = HandwritingMode.keepInk,
    this.writeWithFinger = false,
    this.inkColorValue = 0xFF1E2022,
    this.inkStrokeWidth = 2.8,
    this.insertImagesMinimized = false,
    this.defaultImageDisplayMode = ImageDisplayMode.medium,
    // Phase 4 — Search
    this.recentSearches = const [],
    // Phase 5 — Notebooks
    this.openNoteBesideList = true,
    this.noteSortOrder = NoteSortOrder.newestFirst,
    this.activeNotebookId,
    // Phase 6 — Reminders
    this.customRecurrenceOptions = const [],
    // Phase 7 — Security
    this.biometricLockEnabled = false,
    // Phase 8 — Home Widgets
    this.widgetConfigs = const {},
    // Phase 9.1 — Holidays
    this.holidayHeaderColorValue = 0xFFD32F2F,
    this.holidayApplyHeaderInDarkMode = true,
    this.holidayHighlightName = true,
    this.holidayTextColorValue = 0xFFC62828,
    this.holidayTextBold = true,
    // Localization
    this.language = AppLanguage.italian,
  });

  final ThemeMode themeMode;
  final int appColorValue;
  final int sheetColorValue;
  final SheetLayoutMode layoutMode;
  final DayFlowDirection dayFlowDirection;
  final bool twoRowsInLandscape;
  final bool pageFlipAnimation;
  final bool showScrollOverflowArrow;
  final int firstDayOfWeek;
  final bool showWeekNumber;
  final bool abbreviatedDate;
  final bool improveDateVisibility;
  final bool showSheetLines;
  final bool showTimeColumn;
  final bool readOnlyLocked;
  final String fontFamily;
  final double fontSize;
  final double headerFontSize;
  final int headerBoldWeight;
  final TodayIndicatorIcon todayIndicatorIcon;
  final int todayHeaderColorValue;

  /// Map of weekday (1..7) -> ARGB color int.
  final Map<int, int> weekdayHeaderColors;
  final bool colorMonthlyWeekends;
  final int monthlyWeekendColorValue;
  final CalendarSystem calendarSystem;
  final int hijriOffsetDays;
  final bool showGregorianDate;
  final List<TopBarShortcut> enabledShortcuts;
  final double topBarIconSize;
  final TopBarAlignment topBarAlignment;
  final double topBarIconSpacing;
  final Set<PerPlannerOverrideField> separatedPerPlannerFields;

  /// Relative flex weights for the 7 day sheets (Mon..Sun or ordered week).
  final List<double> sevenSheetWeights;
  final String? activePlannerId;
  final bool dualWeekEnabled;

  // Phase 2 — Formatting toolbar
  final bool showFormattingToolbar;
  final bool autoHideToolbar;
  final bool stickyFormatting;
  final List<EditorToolbarItem> toolbarOrder;
  final Set<EditorToolbarItem> hiddenToolbarItems;
  final bool enableQuickColorShortcuts;
  final List<int> quickColorValues;
  final List<int> textColorPalette;
  final List<int> highlightColorPalette;

  // Phase 2 — Checklists
  final int checkboxColorValue;
  final int completedTaskColorValue;
  final bool strikethroughCompletedTasks;
  final double checkboxScale;
  final bool moveCompletedToBottom;
  final bool enableDragReorderCheckboxes;
  final bool enableCollapsibleChecklists;

  // Phase 2 — Time column
  final bool use24HourFormat;
  final bool syncSheetWithTimeColumn;
  final int defaultTimeIntervalMinutes;

  // Phase 3 — Handwriting & Media
  final HandwritingMode handwritingMode;
  final bool writeWithFinger;
  final int inkColorValue;
  final double inkStrokeWidth;
  final bool insertImagesMinimized;
  final ImageDisplayMode defaultImageDisplayMode;

  // Phase 4 — Search
  final List<String> recentSearches;

  // Phase 5 — Notebooks
  final bool openNoteBesideList;
  final NoteSortOrder noteSortOrder;
  final String? activeNotebookId;

  // Phase 6 — Reminders
  final List<RecurrenceOption> customRecurrenceOptions;

  // Phase 7 — Security
  final bool biometricLockEnabled;

  // Phase 8 — Home Widgets
  final Map<int, HomeWidgetConfig> widgetConfigs;

  // Phase 9.1 — Holidays
  final int holidayHeaderColorValue;
  final bool holidayApplyHeaderInDarkMode;
  final bool holidayHighlightName;
  final int holidayTextColorValue;
  final bool holidayTextBold;

  // Localization
  final AppLanguage language;

  static const List<double> defaultSheetWeights = [
    1.0,
    1.0,
    1.0,
    1.0,
    1.0,
    1.0,
    1.0,
  ];

  static const List<String> availableFonts = [
    'Roboto',
    'Serif',
    'Monospace',
    'Sans-serif-condensed',
  ];

  AppSettings copyWith({
    ThemeMode? themeMode,
    int? appColorValue,
    int? sheetColorValue,
    SheetLayoutMode? layoutMode,
    DayFlowDirection? dayFlowDirection,
    bool? twoRowsInLandscape,
    bool? pageFlipAnimation,
    bool? showScrollOverflowArrow,
    int? firstDayOfWeek,
    bool? showWeekNumber,
    bool? abbreviatedDate,
    bool? improveDateVisibility,
    bool? showSheetLines,
    bool? showTimeColumn,
    bool? readOnlyLocked,
    String? fontFamily,
    double? fontSize,
    double? headerFontSize,
    int? headerBoldWeight,
    TodayIndicatorIcon? todayIndicatorIcon,
    int? todayHeaderColorValue,
    Map<int, int>? weekdayHeaderColors,
    bool? colorMonthlyWeekends,
    int? monthlyWeekendColorValue,
    CalendarSystem? calendarSystem,
    int? hijriOffsetDays,
    bool? showGregorianDate,
    List<TopBarShortcut>? enabledShortcuts,
    double? topBarIconSize,
    TopBarAlignment? topBarAlignment,
    double? topBarIconSpacing,
    Set<PerPlannerOverrideField>? separatedPerPlannerFields,
    List<double>? sevenSheetWeights,
    String? activePlannerId,
    bool? dualWeekEnabled,
    bool? showFormattingToolbar,
    bool? autoHideToolbar,
    bool? stickyFormatting,
    List<EditorToolbarItem>? toolbarOrder,
    Set<EditorToolbarItem>? hiddenToolbarItems,
    bool? enableQuickColorShortcuts,
    List<int>? quickColorValues,
    List<int>? textColorPalette,
    List<int>? highlightColorPalette,
    int? checkboxColorValue,
    int? completedTaskColorValue,
    bool? strikethroughCompletedTasks,
    double? checkboxScale,
    bool? moveCompletedToBottom,
    bool? enableDragReorderCheckboxes,
    bool? enableCollapsibleChecklists,
    bool? use24HourFormat,
    bool? syncSheetWithTimeColumn,
    int? defaultTimeIntervalMinutes,
    HandwritingMode? handwritingMode,
    bool? writeWithFinger,
    int? inkColorValue,
    double? inkStrokeWidth,
    bool? insertImagesMinimized,
    ImageDisplayMode? defaultImageDisplayMode,
    List<String>? recentSearches,
    bool? openNoteBesideList,
    NoteSortOrder? noteSortOrder,
    String? activeNotebookId,
    List<RecurrenceOption>? customRecurrenceOptions,
    bool? biometricLockEnabled,
    Map<int, HomeWidgetConfig>? widgetConfigs,
    int? holidayHeaderColorValue,
    bool? holidayApplyHeaderInDarkMode,
    bool? holidayHighlightName,
    int? holidayTextColorValue,
    bool? holidayTextBold,
    AppLanguage? language,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      appColorValue: appColorValue ?? this.appColorValue,
      sheetColorValue: sheetColorValue ?? this.sheetColorValue,
      layoutMode: layoutMode ?? this.layoutMode,
      dayFlowDirection: dayFlowDirection ?? this.dayFlowDirection,
      twoRowsInLandscape: twoRowsInLandscape ?? this.twoRowsInLandscape,
      pageFlipAnimation: pageFlipAnimation ?? this.pageFlipAnimation,
      showScrollOverflowArrow:
          showScrollOverflowArrow ?? this.showScrollOverflowArrow,
      firstDayOfWeek: firstDayOfWeek ?? this.firstDayOfWeek,
      showWeekNumber: showWeekNumber ?? this.showWeekNumber,
      abbreviatedDate: abbreviatedDate ?? this.abbreviatedDate,
      improveDateVisibility:
          improveDateVisibility ?? this.improveDateVisibility,
      showSheetLines: showSheetLines ?? this.showSheetLines,
      showTimeColumn: showTimeColumn ?? this.showTimeColumn,
      readOnlyLocked: readOnlyLocked ?? this.readOnlyLocked,
      fontFamily: fontFamily ?? this.fontFamily,
      fontSize: fontSize ?? this.fontSize,
      headerFontSize: headerFontSize ?? this.headerFontSize,
      headerBoldWeight: headerBoldWeight ?? this.headerBoldWeight,
      todayIndicatorIcon: todayIndicatorIcon ?? this.todayIndicatorIcon,
      todayHeaderColorValue:
          todayHeaderColorValue ?? this.todayHeaderColorValue,
      weekdayHeaderColors: weekdayHeaderColors ?? this.weekdayHeaderColors,
      colorMonthlyWeekends: colorMonthlyWeekends ?? this.colorMonthlyWeekends,
      monthlyWeekendColorValue:
          monthlyWeekendColorValue ?? this.monthlyWeekendColorValue,
      calendarSystem: calendarSystem ?? this.calendarSystem,
      hijriOffsetDays: hijriOffsetDays ?? this.hijriOffsetDays,
      showGregorianDate: showGregorianDate ?? this.showGregorianDate,
      enabledShortcuts: enabledShortcuts ?? this.enabledShortcuts,
      topBarIconSize: topBarIconSize ?? this.topBarIconSize,
      topBarAlignment: topBarAlignment ?? this.topBarAlignment,
      topBarIconSpacing: topBarIconSpacing ?? this.topBarIconSpacing,
      separatedPerPlannerFields:
          separatedPerPlannerFields ?? this.separatedPerPlannerFields,
      sevenSheetWeights: sevenSheetWeights ?? this.sevenSheetWeights,
      activePlannerId: activePlannerId ?? this.activePlannerId,
      dualWeekEnabled: dualWeekEnabled ?? this.dualWeekEnabled,
      showFormattingToolbar:
          showFormattingToolbar ?? this.showFormattingToolbar,
      autoHideToolbar: autoHideToolbar ?? this.autoHideToolbar,
      stickyFormatting: stickyFormatting ?? this.stickyFormatting,
      toolbarOrder: toolbarOrder ?? this.toolbarOrder,
      hiddenToolbarItems: hiddenToolbarItems ?? this.hiddenToolbarItems,
      enableQuickColorShortcuts:
          enableQuickColorShortcuts ?? this.enableQuickColorShortcuts,
      quickColorValues: quickColorValues ?? this.quickColorValues,
      textColorPalette: textColorPalette ?? this.textColorPalette,
      highlightColorPalette:
          highlightColorPalette ?? this.highlightColorPalette,
      checkboxColorValue: checkboxColorValue ?? this.checkboxColorValue,
      completedTaskColorValue:
          completedTaskColorValue ?? this.completedTaskColorValue,
      strikethroughCompletedTasks:
          strikethroughCompletedTasks ?? this.strikethroughCompletedTasks,
      checkboxScale: checkboxScale ?? this.checkboxScale,
      moveCompletedToBottom:
          moveCompletedToBottom ?? this.moveCompletedToBottom,
      enableDragReorderCheckboxes:
          enableDragReorderCheckboxes ?? this.enableDragReorderCheckboxes,
      enableCollapsibleChecklists:
          enableCollapsibleChecklists ?? this.enableCollapsibleChecklists,
      use24HourFormat: use24HourFormat ?? this.use24HourFormat,
      syncSheetWithTimeColumn:
          syncSheetWithTimeColumn ?? this.syncSheetWithTimeColumn,
      defaultTimeIntervalMinutes:
          defaultTimeIntervalMinutes ?? this.defaultTimeIntervalMinutes,
      handwritingMode: handwritingMode ?? this.handwritingMode,
      writeWithFinger: writeWithFinger ?? this.writeWithFinger,
      inkColorValue: inkColorValue ?? this.inkColorValue,
      inkStrokeWidth: inkStrokeWidth ?? this.inkStrokeWidth,
      insertImagesMinimized:
          insertImagesMinimized ?? this.insertImagesMinimized,
      defaultImageDisplayMode:
          defaultImageDisplayMode ?? this.defaultImageDisplayMode,
      recentSearches: recentSearches ?? this.recentSearches,
      openNoteBesideList: openNoteBesideList ?? this.openNoteBesideList,
      noteSortOrder: noteSortOrder ?? this.noteSortOrder,
      activeNotebookId: activeNotebookId ?? this.activeNotebookId,
      customRecurrenceOptions:
          customRecurrenceOptions ?? this.customRecurrenceOptions,
      biometricLockEnabled: biometricLockEnabled ?? this.biometricLockEnabled,
      widgetConfigs: widgetConfigs ?? this.widgetConfigs,
      holidayHeaderColorValue:
          holidayHeaderColorValue ?? this.holidayHeaderColorValue,
      holidayApplyHeaderInDarkMode:
          holidayApplyHeaderInDarkMode ?? this.holidayApplyHeaderInDarkMode,
      holidayHighlightName: holidayHighlightName ?? this.holidayHighlightName,
      holidayTextColorValue:
          holidayTextColorValue ?? this.holidayTextColorValue,
      holidayTextBold: holidayTextBold ?? this.holidayTextBold,
      language: language ?? this.language,
    );
  }

  Map<String, dynamic> toJson() => {
        'themeMode': themeMode.name,
        'appColorValue': appColorValue,
        'sheetColorValue': sheetColorValue,
        'layoutMode': layoutMode.name,
        'dayFlowDirection': dayFlowDirection.name,
        'twoRowsInLandscape': twoRowsInLandscape,
        'pageFlipAnimation': pageFlipAnimation,
        'showScrollOverflowArrow': showScrollOverflowArrow,
        'firstDayOfWeek': firstDayOfWeek,
        'showWeekNumber': showWeekNumber,
        'abbreviatedDate': abbreviatedDate,
        'improveDateVisibility': improveDateVisibility,
        'showSheetLines': showSheetLines,
        'showTimeColumn': showTimeColumn,
        'readOnlyLocked': readOnlyLocked,
        'fontFamily': fontFamily,
        'fontSize': fontSize,
        'headerFontSize': headerFontSize,
        'headerBoldWeight': headerBoldWeight,
        'todayIndicatorIcon': todayIndicatorIcon.name,
        'todayHeaderColorValue': todayHeaderColorValue,
        'weekdayHeaderColors': weekdayHeaderColors
            .map((k, v) => MapEntry(k.toString(), v)),
        'colorMonthlyWeekends': colorMonthlyWeekends,
        'monthlyWeekendColorValue': monthlyWeekendColorValue,
        'calendarSystem': calendarSystem.name,
        'hijriOffsetDays': hijriOffsetDays,
        'showGregorianDate': showGregorianDate,
        'enabledShortcuts': enabledShortcuts.map((e) => e.name).toList(),
        'topBarIconSize': topBarIconSize,
        'topBarAlignment': topBarAlignment.name,
        'topBarIconSpacing': topBarIconSpacing,
        'separatedPerPlannerFields':
            separatedPerPlannerFields.map((e) => e.name).toList(),
        'sevenSheetWeights': sevenSheetWeights,
        'activePlannerId': activePlannerId,
        'dualWeekEnabled': dualWeekEnabled,
        'showFormattingToolbar': showFormattingToolbar,
        'autoHideToolbar': autoHideToolbar,
        'stickyFormatting': stickyFormatting,
        'toolbarOrder': toolbarOrder.map((e) => e.name).toList(),
        'hiddenToolbarItems': hiddenToolbarItems.map((e) => e.name).toList(),
        'enableQuickColorShortcuts': enableQuickColorShortcuts,
        'quickColorValues': quickColorValues,
        'textColorPalette': textColorPalette,
        'highlightColorPalette': highlightColorPalette,
        'checkboxColorValue': checkboxColorValue,
        'completedTaskColorValue': completedTaskColorValue,
        'strikethroughCompletedTasks': strikethroughCompletedTasks,
        'checkboxScale': checkboxScale,
        'moveCompletedToBottom': moveCompletedToBottom,
        'enableDragReorderCheckboxes': enableDragReorderCheckboxes,
        'enableCollapsibleChecklists': enableCollapsibleChecklists,
        'use24HourFormat': use24HourFormat,
        'syncSheetWithTimeColumn': syncSheetWithTimeColumn,
        'defaultTimeIntervalMinutes': defaultTimeIntervalMinutes,
        'handwritingMode': handwritingMode.name,
        'writeWithFinger': writeWithFinger,
        'inkColorValue': inkColorValue,
        'inkStrokeWidth': inkStrokeWidth,
        'insertImagesMinimized': insertImagesMinimized,
        'defaultImageDisplayMode': defaultImageDisplayMode.name,
        'recentSearches': recentSearches,
        'openNoteBesideList': openNoteBesideList,
        'noteSortOrder': noteSortOrder.name,
        'activeNotebookId': activeNotebookId,
        'customRecurrenceOptions':
            customRecurrenceOptions.map((e) => e.toJson()).toList(),
        'biometricLockEnabled': biometricLockEnabled,
        'widgetConfigs': widgetConfigs.map(
          (k, v) => MapEntry(k.toString(), v.toJson()),
        ),
        'holidayHeaderColorValue': holidayHeaderColorValue,
        'holidayApplyHeaderInDarkMode': holidayApplyHeaderInDarkMode,
        'holidayHighlightName': holidayHighlightName,
        'holidayTextColorValue': holidayTextColorValue,
        'holidayTextBold': holidayTextBold,
        'language': language.languageCode,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final weekdayMapRaw = json['weekdayHeaderColors'] as Map?;
    final weekdayMap = <int, int>{};
    if (weekdayMapRaw != null) {
      for (final entry in weekdayMapRaw.entries) {
        final k = int.tryParse(entry.key.toString());
        final v = entry.value as int?;
        if (k != null && v != null) {
          weekdayMap[k] = v;
        }
      }
    }

    final shortcutsRaw = json['enabledShortcuts'] as List<dynamic>?;
    final shortcuts = shortcutsRaw == null
        ? const AppSettings().enabledShortcuts
        : shortcutsRaw
            .map((name) => TopBarShortcut.values.where((e) => e.name == name))
            .expand((e) => e)
            .toList();

    final separatedRaw = json['separatedPerPlannerFields'] as List<dynamic>?;
    final separated = separatedRaw == null
        ? <PerPlannerOverrideField>{}
        : separatedRaw
            .map(
              (name) => PerPlannerOverrideField.values
                  .where((e) => e.name == name),
            )
            .expand((e) => e)
            .toSet();

    final weightsRaw = json['sevenSheetWeights'] as List<dynamic>?;
    final weights = weightsRaw != null && weightsRaw.length == 7
        ? weightsRaw.map((e) => (e as num).toDouble()).toList()
        : defaultSheetWeights;

    final toolbarOrderRaw = json['toolbarOrder'] as List<dynamic>?;
    final parsedToolbarOrder = toolbarOrderRaw == null
        ? EditorToolbarItem.values
        : toolbarOrderRaw
            .map(
              (name) =>
                  EditorToolbarItem.values.where((e) => e.name == name),
            )
            .expand((e) => e)
            .toList();
    // Ensure any newly added toolbar items are appended cleanly.
    final fullToolbarOrder = [
      ...parsedToolbarOrder,
      for (final item in EditorToolbarItem.values)
        if (!parsedToolbarOrder.contains(item)) item,
    ];

    final hiddenRaw = json['hiddenToolbarItems'] as List<dynamic>?;
    final hiddenToolbar = hiddenRaw == null
        ? <EditorToolbarItem>{}
        : hiddenRaw
            .map(
              (name) =>
                  EditorToolbarItem.values.where((e) => e.name == name),
            )
            .expand((e) => e)
            .toSet();

    List<int> parseColorList(String key, List<int> fallback) {
      final raw = json[key] as List<dynamic>?;
      if (raw == null || raw.isEmpty) return fallback;
      return raw.map((e) => (e as num).toInt()).toList();
    }

    return AppSettings(
      themeMode: ThemeMode.values.firstWhere(
        (e) => e.name == json['themeMode'],
        orElse: () => ThemeMode.system,
      ),
      appColorValue: json['appColorValue'] as int? ?? 0xFF008577,
      sheetColorValue: json['sheetColorValue'] as int? ?? 0xFFFFFDF7,
      layoutMode: SheetLayoutMode.values.firstWhere(
        (e) => e.name == json['layoutMode'],
        orElse: () => SheetLayoutMode.sevenSheets,
      ),
      dayFlowDirection: DayFlowDirection.values.firstWhere(
        (e) => e.name == json['dayFlowDirection'],
        orElse: () => DayFlowDirection.leftToRight,
      ),
      twoRowsInLandscape: json['twoRowsInLandscape'] as bool? ?? true,
      pageFlipAnimation: json['pageFlipAnimation'] as bool? ?? true,
      showScrollOverflowArrow:
          json['showScrollOverflowArrow'] as bool? ?? true,
      firstDayOfWeek: (json['firstDayOfWeek'] as int? ?? 1).clamp(1, 7),
      showWeekNumber: json['showWeekNumber'] as bool? ?? true,
      abbreviatedDate: json['abbreviatedDate'] as bool? ?? false,
      improveDateVisibility: json['improveDateVisibility'] as bool? ?? true,
      showSheetLines: json['showSheetLines'] as bool? ?? true,
      showTimeColumn: json['showTimeColumn'] as bool? ?? false,
      readOnlyLocked: json['readOnlyLocked'] as bool? ?? false,
      fontFamily: json['fontFamily'] as String? ?? 'Roboto',
      fontSize: (json['fontSize'] as num?)?.toDouble() ?? 15.0,
      headerFontSize: (json['headerFontSize'] as num?)?.toDouble() ?? 15.0,
      headerBoldWeight: json['headerBoldWeight'] as int? ?? 700,
      todayIndicatorIcon: TodayIndicatorIcon.values.firstWhere(
        (e) => e.name == json['todayIndicatorIcon'],
        orElse: () => TodayIndicatorIcon.star,
      ),
      todayHeaderColorValue:
          json['todayHeaderColorValue'] as int? ?? 0xFF008577,
      weekdayHeaderColors: weekdayMap,
      colorMonthlyWeekends: json['colorMonthlyWeekends'] as bool? ?? true,
      monthlyWeekendColorValue:
          json['monthlyWeekendColorValue'] as int? ?? 0xFFE53935,
      calendarSystem: CalendarSystem.values.firstWhere(
        (e) => e.name == json['calendarSystem'],
        orElse: () => CalendarSystem.gregorian,
      ),
      hijriOffsetDays: (json['hijriOffsetDays'] as int? ?? 0).clamp(-2, 2),
      showGregorianDate: json['showGregorianDate'] as bool? ?? true,
      enabledShortcuts: shortcuts,
      topBarIconSize: (json['topBarIconSize'] as num?)?.toDouble() ?? 22.0,
      topBarAlignment: TopBarAlignment.values.firstWhere(
        (e) => e.name == json['topBarAlignment'],
        orElse: () => TopBarAlignment.nearMenu,
      ),
      topBarIconSpacing: (json['topBarIconSpacing'] as num?)?.toDouble() ?? 4.0,
      separatedPerPlannerFields: separated,
      sevenSheetWeights: weights,
      activePlannerId: json['activePlannerId'] as String?,
      dualWeekEnabled: json['dualWeekEnabled'] as bool? ?? false,
      showFormattingToolbar: json['showFormattingToolbar'] as bool? ?? true,
      autoHideToolbar: json['autoHideToolbar'] as bool? ?? true,
      stickyFormatting: json['stickyFormatting'] as bool? ?? false,
      toolbarOrder: fullToolbarOrder,
      hiddenToolbarItems: hiddenToolbar,
      enableQuickColorShortcuts:
          json['enableQuickColorShortcuts'] as bool? ?? true,
      quickColorValues: parseColorList(
        'quickColorValues',
        const AppSettings().quickColorValues,
      ),
      textColorPalette: parseColorList(
        'textColorPalette',
        const AppSettings().textColorPalette,
      ),
      highlightColorPalette: parseColorList(
        'highlightColorPalette',
        const AppSettings().highlightColorPalette,
      ),
      checkboxColorValue: json['checkboxColorValue'] as int? ?? 0xFF008577,
      completedTaskColorValue:
          json['completedTaskColorValue'] as int? ?? 0xFF757575,
      strikethroughCompletedTasks:
          json['strikethroughCompletedTasks'] as bool? ?? true,
      checkboxScale:
          ((json['checkboxScale'] as num?)?.toDouble() ?? 1.0).clamp(0.7, 1.2),
      moveCompletedToBottom: json['moveCompletedToBottom'] as bool? ?? false,
      enableDragReorderCheckboxes:
          json['enableDragReorderCheckboxes'] as bool? ?? true,
      enableCollapsibleChecklists:
          json['enableCollapsibleChecklists'] as bool? ?? true,
      use24HourFormat: json['use24HourFormat'] as bool? ?? true,
      syncSheetWithTimeColumn:
          json['syncSheetWithTimeColumn'] as bool? ?? true,
      defaultTimeIntervalMinutes:
          (json['defaultTimeIntervalMinutes'] as int? ?? 60).clamp(1, 720),
      handwritingMode: HandwritingMode.values.firstWhere(
        (e) => e.name == json['handwritingMode'],
        orElse: () => HandwritingMode.keepInk,
      ),
      writeWithFinger: json['writeWithFinger'] as bool? ?? false,
      inkColorValue: json['inkColorValue'] as int? ?? 0xFF1E2022,
      inkStrokeWidth:
          ((json['inkStrokeWidth'] as num?)?.toDouble() ?? 2.8).clamp(1.0, 10.0),
      insertImagesMinimized: json['insertImagesMinimized'] as bool? ?? false,
      defaultImageDisplayMode: ImageDisplayMode.values.firstWhere(
        (e) => e.name == json['defaultImageDisplayMode'],
        orElse: () => ImageDisplayMode.medium,
      ),
      recentSearches: (json['recentSearches'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      openNoteBesideList: json['openNoteBesideList'] as bool? ?? true,
      noteSortOrder: NoteSortOrder.values.firstWhere(
        (e) => e.name == json['noteSortOrder'],
        orElse: () => NoteSortOrder.newestFirst,
      ),
      activeNotebookId: json['activeNotebookId'] as String?,
      customRecurrenceOptions: (json['customRecurrenceOptions'] as List<dynamic>?)
              ?.whereType<Map>()
              .map((m) => RecurrenceOption.fromJson(Map<String, dynamic>.from(m)))
              .toList() ??
          const [],
      biometricLockEnabled: json['biometricLockEnabled'] as bool? ?? false,
      widgetConfigs: () {
        final raw = json['widgetConfigs'] as Map?;
        if (raw == null) return const <int, HomeWidgetConfig>{};
        final out = <int, HomeWidgetConfig>{};
        for (final e in raw.entries) {
          final k = int.tryParse(e.key.toString());
          if (k != null && e.value is Map) {
            out[k] = HomeWidgetConfig.fromJson(
              Map<String, dynamic>.from(e.value as Map),
            );
          }
        }
        return out;
      }(),
      holidayHeaderColorValue:
          json['holidayHeaderColorValue'] as int? ?? 0xFFD32F2F,
      holidayApplyHeaderInDarkMode:
          json['holidayApplyHeaderInDarkMode'] as bool? ?? true,
      holidayHighlightName: json['holidayHighlightName'] as bool? ?? true,
      holidayTextColorValue:
          json['holidayTextColorValue'] as int? ?? 0xFFC62828,
      holidayTextBold: json['holidayTextBold'] as bool? ?? true,
      language: AppLanguage.values.firstWhere(
        (e) =>
            e.languageCode == json['language'] || e.name == json['language'],
        orElse: () => AppLanguage.italian,
      ),
    );
  }
}
