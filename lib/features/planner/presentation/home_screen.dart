import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/calendar/calendar_systems.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/models/app_settings.dart';
import '../../../core/models/handwriting.dart';
import '../../../core/models/planner.dart';
import '../../export/presentation/export_pdf_screen.dart';
import '../../media/presentation/photos_and_files_screen.dart';
import '../../notebooks/presentation/notebooks_screen.dart';
import '../../planners_manager/presentation/manage_planners_screen.dart';
import '../../productivity/presentation/bulk_clear_sheet.dart';
import '../../productivity/presentation/copy_sheets_sheet.dart';
import '../../productivity/presentation/move_unfinished_dialog.dart';
import '../../productivity/presentation/repeated_text_screen.dart';
import '../../productivity/presentation/search_screen.dart';
import '../../reminders/presentation/reminders_screen.dart';
import '../../settings/presentation/interface_settings_screen.dart';
import '../../settings/presentation/settings_screen.dart';
import '../../settings/presentation/time_column_settings_screen.dart';
import '../state/planner_providers.dart';
import 'layouts/monthly_layout.dart';
import 'layouts/one_sheet_layout.dart';
import 'layouts/seven_sheets_layout.dart';
import 'layouts/two_sheets_layout.dart';
import 'widgets/formatting_toolbar.dart';

/// Main planner screen supporting single/dual panes, all 5 layouts, and customizable top bar.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _hasTextInputFocus = false;

  bool _computeTextFocus() {
    final focus = FocusManager.instance.primaryFocus;
    return focus != null && focus is! FocusScopeNode;
  }

  void _handleFocusChange() {
    final has = _computeTextFocus();
    if (has != _hasTextInputFocus && mounted) {
      setState(() => _hasTextInputFocus = has);
    }
  }

  @override
  void initState() {
    super.initState();
    _hasTextInputFocus = _computeTextFocus();
    FocusManager.instance.addListener(_handleFocusChange);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_handleFocusChange);
    super.dispose();
  }

  Future<void> _pickDate(
    BuildContext context,
    WidgetRef ref,
    DateTime initialDate,
    int pane,
  ) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      locale: ref.read(settingsProvider).language.locale,
    );
    if (picked != null) {
      ref.read(navigationProvider.notifier).jumpToDate(picked, pane: pane);
    }
  }

  Future<void> _showLanguagePicker(
    BuildContext context,
    WidgetRef ref,
    AppLanguage current,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('Scegli lingua'.tr),
        children: [
          for (final lang in AppLanguage.values)
            RadioListTile<AppLanguage>(
              title: Text(lang.label),
              value: lang,
              groupValue: current,
              onChanged: (v) async {
                if (v != null) {
                  await ref
                      .read(settingsProvider.notifier)
                      .update((s) => s.copyWith(language: v));
                }
                if (ctx.mounted) Navigator.pop(ctx);
              },
            ),
        ],
      ),
    );
  }

  Future<void> _showLayoutPicker(
    BuildContext context,
    WidgetRef ref,
    Planner planner,
    EffectivePlannerSettings effective,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                'Organizzazione dei fogli'.tr,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            for (final mode in SheetLayoutMode.values)
              RadioListTile<SheetLayoutMode>(
                title: Text(mode.labelIt.tr),
                subtitle: (planner.type == PlannerType.fixed &&
                        mode == SheetLayoutMode.monthly)
                    ? Text('Solo nei planner settimanali'.tr)
                    : null,
                value: mode,
                groupValue: effective.layoutMode,
                onChanged: (v) async {
                  if (v == null) return;
                  if (planner.type == PlannerType.fixed &&
                      v == SheetLayoutMode.monthly) {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'La vista mensile è disponibile solo nei planner settimanali'
                              .tr,
                        ),
                      ),
                    );
                    return;
                  }
                  final sep = ref
                      .read(settingsProvider)
                      .separatedPerPlannerFields
                      .contains(PerPlannerOverrideField.layoutMode);
                  if (sep) {
                    await ref.read(plannersProvider.notifier).updateOverrides(
                          planner.id,
                          (o) => o.copyWith(layoutMode: v),
                        );
                  } else {
                    await ref
                        .read(settingsProvider.notifier)
                        .update((s) => s.copyWith(layoutMode: v));
                  }
                  if (ctx.mounted) Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }

  void _triggerShortcut(
    BuildContext context,
    WidgetRef ref,
    TopBarShortcut shortcut,
    Planner planner,
    EffectivePlannerSettings effective,
    PlannerNavigationState nav,
  ) {
    final settingsNotifier = ref.read(settingsProvider.notifier);
    switch (shortcut) {
      case TopBarShortcut.goToToday:
        ref.read(navigationProvider.notifier).goToToday();
      case TopBarShortcut.datePicker:
        final date = nav.activePane == 0 ? nav.focusedDate : nav.secondaryDate;
        _pickDate(context, ref, date, nav.activePane);
      case TopBarShortcut.layoutSwitcher:
        _showLayoutPicker(context, ref, planner, effective);
      case TopBarShortcut.readOnlyLock:
        settingsNotifier.update(
          (s) => s.copyWith(readOnlyLocked: !s.readOnlyLocked),
        );
      case TopBarShortcut.dualWeek:
        settingsNotifier.update(
          (s) => s.copyWith(dualWeekEnabled: !s.dualWeekEnabled),
        );
      case TopBarShortcut.managePlanners:
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ManagePlannersScreen()),
        );
      case TopBarShortcut.appColor:
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const InterfaceSettingsScreen()),
        );
      case TopBarShortcut.sheetLines:
        settingsNotifier.update(
          (s) => s.copyWith(showSheetLines: !s.showSheetLines),
        );
      case TopBarShortcut.timeColumn:
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const TimeColumnSettingsScreen()),
        );
      case TopBarShortcut.writeWithFinger:
        settingsNotifier.update(
          (s) => s.copyWith(writeWithFinger: !s.writeWithFinger),
        );
      case TopBarShortcut.photosAndFiles:
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const PhotosAndFilesScreen()),
        );
      case TopBarShortcut.notebooks:
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const NotebooksScreen()),
        );
      case TopBarShortcut.reminders:
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const RemindersScreen()),
        );
      case TopBarShortcut.exportPdf:
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ExportPdfScreen()),
        );
      case TopBarShortcut.search:
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const SearchScreen()),
        );
      case TopBarShortcut.copy:
        showCopySheetsDialog(
          context: context,
          ref: ref,
          planner: planner,
          anchorDate: nav.activePane == 0 ? nav.focusedDate : nav.secondaryDate,
        );
      case TopBarShortcut.moveUnfinished:
        showMoveUnfinishedDialog(
          context: context,
          ref: ref,
          planner: planner,
          anchorDate: nav.activePane == 0 ? nav.focusedDate : nav.secondaryDate,
        );
      case TopBarShortcut.repeatText:
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const RepeatedTextScreen()),
        );
      case TopBarShortcut.bulkClear:
        showBulkClearDialog(
          context: context,
          ref: ref,
          planner: planner,
          anchorDate: nav.activePane == 0 ? nav.focusedDate : nav.secondaryDate,
        );
      case TopBarShortcut.settings:
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const SettingsScreen()),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final planners = ref.watch(plannersProvider);
    final activePlanner = ref.watch(activePlannerProvider);
    final effective = ref.watch(effectiveSettingsProvider(activePlanner.id));
    final nav = ref.watch(navigationProvider);
    final activeEditor = ref.watch(activeEditorProvider);
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final shouldInterceptBack = _hasTextInputFocus ||
        activeEditor.sheetKey != null ||
        keyboardOpen ||
        nav.isResizingSheets;

    final secondaryPlanner = planners.firstWhere(
      (p) => p.id == nav.secondaryPlannerId,
      orElse: () => activePlanner,
    );

    final shortcutWidgets = settings.enabledShortcuts.map((s) {
      final isActiveToggle = (s == TopBarShortcut.readOnlyLock &&
              settings.readOnlyLocked) ||
          (s == TopBarShortcut.dualWeek && settings.dualWeekEnabled) ||
          (s == TopBarShortcut.sheetLines && settings.showSheetLines) ||
          (s == TopBarShortcut.writeWithFinger && settings.writeWithFinger);

      return Padding(
        padding: EdgeInsets.symmetric(horizontal: settings.topBarIconSpacing / 2),
        child: IconButton(
          tooltip: s.labelIt,
          iconSize: settings.topBarIconSize,
          visualDensity: VisualDensity.compact,
          color: isActiveToggle
              ? Theme.of(context).colorScheme.primary
              : null,
          icon: Icon(s.icon),
          onPressed: () => _triggerShortcut(
            context,
            ref,
            s,
            activePlanner,
            effective,
            nav,
          ),
        ),
      );
    }).toList();

    final MainAxisAlignment barAlign = switch (settings.topBarAlignment) {
      TopBarAlignment.nearMenu => MainAxisAlignment.start,
      TopBarAlignment.center => MainAxisAlignment.center,
      TopBarAlignment.oppositeMenu => MainAxisAlignment.end,
      TopBarAlignment.distributed => MainAxisAlignment.spaceEvenly,
    };

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (nav.isResizingSheets) {
            ref.read(navigationProvider.notifier).setResizingSheets(false);
          } else {
            FocusManager.instance.primaryFocus?.unfocus();
            SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
            ref.read(activeEditorProvider.notifier).clearAll();
          }
        },
      },
      child: Listener(
        onPointerSignal: (event) {
          if (event is PointerScrollEvent &&
              HardwareKeyboard.instance.isControlPressed) {
            final delta = event.scrollDelta.dy < 0 ? 1.0 : -1.0;
            ref.read(settingsProvider.notifier).update(
                  (s) => s.copyWith(
                    fontSize: (s.fontSize + delta).clamp(11.0, 24.0),
                  ),
                );
          }
        },
        child: PopScope(
          canPop: !shouldInterceptBack,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            if (_scaffoldKey.currentState?.isDrawerOpen == true) {
              _scaffoldKey.currentState?.closeDrawer();
              return;
            }
            if (nav.isResizingSheets) {
              ref.read(navigationProvider.notifier).setResizingSheets(false);
              return;
            }
            FocusManager.instance.primaryFocus?.unfocus();
            SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
            ref.read(activeEditorProvider.notifier).clearAll();
          },
          child: Scaffold(
            key: _scaffoldKey,
          appBar: AppBar(
            titleSpacing: 8,
            title: Row(
              children: [
                PopupMenuButton<String>(
                  tooltip: 'Cambia planner',
                  onSelected: (value) {
                    if (value == '__manage__') {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ManagePlannersScreen(),
                        ),
                      );
                    } else {
                      ref
                          .read(plannersProvider.notifier)
                          .selectPlanner(value);
                    }
                  },
                  itemBuilder: (_) => [
                    for (final p in planners)
                      PopupMenuItem(
                        value: p.id,
                        child: Row(
                          children: [
                            Icon(
                              p.type == PlannerType.weekly
                                  ? Icons.date_range
                                  : Icons.repeat,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(child: Text(p.name)),
                            if (p.id == activePlanner.id)
                              const Icon(Icons.check, size: 18),
                          ],
                        ),
                      ),
                    const PopupMenuDivider(),
                    PopupMenuItem(
                      value: '__manage__',
                      child: Row(
                        children: [
                          const Icon(Icons.edit_note, size: 18),
                          const SizedBox(width: 8),
                          Text('Gestisci planner'.tr),
                        ],
                      ),
                    ),
                  ],
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          activePlanner.name,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const Icon(Icons.arrow_drop_down, size: 20),
                    ],
                  ),
                ),
                if (shortcutWidgets.isNotEmpty)
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minWidth: 120),
                        child: Row(
                          mainAxisAlignment: barAlign,
                          children: shortcutWidgets,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: switch (settings.handwritingMode) {
                  HandwritingMode.keepInk =>
                    'S Pen: Calligrafia (tocca per Converti in testo)'.tr,
                  HandwritingMode.convertToText =>
                    'S Pen: Converti in testo (tocca per disattivare)'.tr,
                  HandwritingMode.disabled =>
                    'S Pen: Disattivata (tocca per Calligrafia)'.tr,
                },
                icon: Icon(
                  switch (settings.handwritingMode) {
                    HandwritingMode.keepInk => Icons.draw,
                    HandwritingMode.convertToText => Icons.text_fields,
                    HandwritingMode.disabled => Icons.draw_outlined,
                  },
                  color: settings.handwritingMode == HandwritingMode.disabled
                      ? Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: 0.45)
                      : Theme.of(context).colorScheme.primary,
                ),
                onPressed: () {
                  final nextMode = switch (settings.handwritingMode) {
                    HandwritingMode.keepInk => HandwritingMode.convertToText,
                    HandwritingMode.convertToText => HandwritingMode.disabled,
                    HandwritingMode.disabled => HandwritingMode.keepInk,
                  };
                  ref.read(settingsProvider.notifier).update(
                        (s) => s.copyWith(handwritingMode: nextMode),
                      );
                  ScaffoldMessenger.of(context)
                    ..clearSnackBars()
                    ..showSnackBar(
                      SnackBar(
                        duration: const Duration(seconds: 1),
                        content: Text('S Pen: ${nextMode.labelIt.tr}'),
                      ),
                    );
                },
              ),
              PopupMenuButton<String>(
                tooltip: 'Altre opzioni'.tr,
                onSelected: (value) async {
                  switch (value) {
                    case 'layout':
                      await _showLayoutPicker(
                        context,
                        ref,
                        activePlanner,
                        effective,
                      );
                    case 'resize':
                      ref
                          .read(navigationProvider.notifier)
                          .setResizingSheets(!nav.isResizingSheets);
                    case 'date':
                      await _pickDate(
                        context,
                        ref,
                        nav.focusedDate,
                        0,
                      );
                    case 'today':
                      ref.read(navigationProvider.notifier).goToToday();
                    case 'lock':
                      await ref.read(settingsProvider.notifier).update(
                            (s) => s.copyWith(
                              readOnlyLocked: !s.readOnlyLocked,
                            ),
                          );
                    case 'dual':
                      await ref.read(settingsProvider.notifier).update(
                            (s) => s.copyWith(
                              dualWeekEnabled: !s.dualWeekEnabled,
                            ),
                          );
                    case 'planners':
                      if (context.mounted) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ManagePlannersScreen(),
                          ),
                        );
                      }
                    case 'files':
                      if (context.mounted) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const PhotosAndFilesScreen(),
                          ),
                        );
                      }
                    case 'notebooks':
                      if (context.mounted) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const NotebooksScreen(),
                          ),
                        );
                      }
                    case 'reminders':
                      if (context.mounted) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const RemindersScreen(),
                          ),
                        );
                      }
                    case 'export_pdf':
                      if (context.mounted) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ExportPdfScreen(),
                          ),
                        );
                      }
                    case 'search':
                      if (context.mounted) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const SearchScreen(),
                          ),
                        );
                      }
                    case 'copy':
                      await showCopySheetsDialog(
                        context: context,
                        ref: ref,
                        planner: activePlanner,
                        anchorDate: nav.focusedDate,
                      );
                    case 'move_unfinished':
                      await showMoveUnfinishedDialog(
                        context: context,
                        ref: ref,
                        planner: activePlanner,
                        anchorDate: nav.focusedDate,
                      );
                    case 'repeat_text':
                      if (context.mounted) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const RepeatedTextScreen(),
                          ),
                        );
                      }
                    case 'bulk_clear':
                      await showBulkClearDialog(
                        context: context,
                        ref: ref,
                        planner: activePlanner,
                        anchorDate: nav.focusedDate,
                      );
                    case 'language':
                      await _showLanguagePicker(
                        context,
                        ref,
                        settings.language,
                      );
                    case 'settings':
                      if (context.mounted) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const SettingsScreen(),
                          ),
                        );
                      }
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'layout',
                    child: Text('Organizzazione dei fogli'.tr),
                  ),
                  if (effective.layoutMode == SheetLayoutMode.sevenSheets)
                    PopupMenuItem(
                      value: 'resize',
                      child: Text(
                        nav.isResizingSheets
                            ? 'Termina ridimensionamento'.tr
                            : 'Ridimensiona i fogli manualmente'.tr,
                      ),
                    ),
                  if (activePlanner.type == PlannerType.weekly) ...[
                    PopupMenuItem(
                      value: 'date',
                      child: Text('Scegli la data'.tr),
                    ),
                    PopupMenuItem(
                      value: 'today',
                      child: Text('Vai a oggi'.tr),
                    ),
                  ],
                  PopupMenuItem(
                    value: 'lock',
                    child: Text(
                      settings.readOnlyLocked
                          ? 'Attiva modifica testo'.tr
                          : 'Blocca i fogli (sola lettura)'.tr,
                    ),
                  ),
                  PopupMenuItem(
                    value: 'dual',
                    child: Text(
                      settings.dualWeekEnabled
                          ? 'Mostra solo una settimana'.tr
                          : 'Mostra due settimane'.tr,
                    ),
                  ),
                  PopupMenuItem(
                    value: 'planners',
                    child: Text('Gestisci planner'.tr),
                  ),
                  PopupMenuItem(
                    value: 'files',
                    child: Text('Foto e file'.tr),
                  ),
                  PopupMenuItem(
                    value: 'notebooks',
                    child: Text('Blocchi note'.tr),
                  ),
                  PopupMenuItem(
                    value: 'reminders',
                    child: Text('Promemoria e sveglie'.tr),
                  ),
                  PopupMenuItem(
                    value: 'export_pdf',
                    child: Text('Esporta / Stampa PDF'.tr),
                  ),
                  const PopupMenuDivider(),
                  PopupMenuItem(
                    value: 'search',
                    child: Text('Cerca'.tr),
                  ),
                  PopupMenuItem(
                    value: 'copy',
                    child: Text('Copia'.tr),
                  ),
                  PopupMenuItem(
                    value: 'move_unfinished',
                    child: Text('Sposta attività non completate'.tr),
                  ),
                  PopupMenuItem(
                    value: 'repeat_text',
                    child: Text('Ripeti testo'.tr),
                  ),
                  PopupMenuItem(
                    value: 'bulk_clear',
                    child: Text('Cancella fogli'.tr),
                  ),
                  const PopupMenuDivider(),
                  PopupMenuItem(
                    value: 'language',
                    child: Row(
                      children: [
                        const Icon(Icons.language, size: 18),
                        const SizedBox(width: 8),
                        Expanded(child: Text('Lingua'.tr)),
                        Text(
                          settings.language.languageCode.toUpperCase(),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'settings',
                    child: Text('Impostazioni'.tr),
                  ),
                ],
              ),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: settings.dualWeekEnabled
                      ? Row(
                          children: [
                            Expanded(
                              child: _PlannerPane(
                                paneIndex: 0,
                                planner: activePlanner,
                                anchorDate: nav.focusedDate,
                                isFocusedPane: nav.activePane == 0,
                                showDualHeader: true,
                                onPickDate: () =>
                                    _pickDate(context, ref, nav.focusedDate, 0),
                              ),
                            ),
                            const VerticalDivider(width: 2),
                            Expanded(
                              child: _PlannerPane(
                                paneIndex: 1,
                                planner: secondaryPlanner,
                                anchorDate: nav.secondaryDate,
                                isFocusedPane: nav.activePane == 1,
                                showDualHeader: true,
                                onChangeSecondaryPlanner: (id) => ref
                                    .read(navigationProvider.notifier)
                                    .setSecondaryPlanner(id),
                                onPickDate: () => _pickDate(
                                  context,
                                  ref,
                                  nav.secondaryDate,
                                  1,
                                ),
                              ),
                            ),
                          ],
                        )
                      : _PlannerPane(
                          paneIndex: 0,
                          planner: activePlanner,
                          anchorDate: nav.focusedDate,
                          isFocusedPane: true,
                          showDualHeader: false,
                          onPickDate: () =>
                              _pickDate(context, ref, nav.focusedDate, 0),
                        ),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.bottomCenter,
                  child: const FormattingToolbar(),
                ),
              ],
            ),
          ),
        ),
        ),
      ),
    );
  }
}

class _PlannerPane extends ConsumerStatefulWidget {
  const _PlannerPane({
    required this.paneIndex,
    required this.planner,
    required this.anchorDate,
    required this.isFocusedPane,
    required this.showDualHeader,
    required this.onPickDate,
    this.onChangeSecondaryPlanner,
  });

  final int paneIndex;
  final Planner planner;
  final DateTime anchorDate;
  final bool isFocusedPane;
  final bool showDualHeader;
  final VoidCallback onPickDate;
  final ValueChanged<String>? onChangeSecondaryPlanner;

  @override
  ConsumerState<_PlannerPane> createState() => _PlannerPaneState();
}

class _PlannerPaneState extends ConsumerState<_PlannerPane>
    with SingleTickerProviderStateMixin {
  int _lastDirection = 1;
  double _dragOffsetPx = 0.0;
  late final AnimationController _snapBackController;
  double _snapStartOffset = 0.0;

  @override
  void initState() {
    super.initState();
    _snapBackController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(() {
        setState(() {
          _dragOffsetPx = _snapStartOffset *
              (1.0 - Curves.easeOutCubic.transform(_snapBackController.value));
        });
      });
  }

  @override
  void dispose() {
    _snapBackController.dispose();
    super.dispose();
  }

  void _animateDragSnapBack() {
    if (_dragOffsetPx.abs() < 0.5) {
      if (_dragOffsetPx != 0) setState(() => _dragOffsetPx = 0.0);
      return;
    }
    _snapStartOffset = _dragOffsetPx;
    _snapBackController.forward(from: 0.0);
  }

  void _stepLayout(int dir, SheetLayoutMode mode) {
    if (widget.planner.type == PlannerType.fixed &&
        mode == SheetLayoutMode.sevenSheets) {
      return;
    }
    setState(() => _lastDirection = dir);
    final step = switch (mode) {
      SheetLayoutMode.sevenSheets => 7 * dir,
      SheetLayoutMode.twoSheetsSideBySide ||
      SheetLayoutMode.twoSheetsStacked =>
        2 * dir,
      SheetLayoutMode.oneSheet => 1 * dir,
      SheetLayoutMode.monthly => 30 * dir,
    };
    ref
        .read(navigationProvider.notifier)
        .stepDays(step, pane: widget.paneIndex);
  }

  void _openSingleDay(DateTime? date, int weekday) {
    if (date != null) {
      ref
          .read(navigationProvider.notifier)
          .jumpToDate(date, pane: widget.paneIndex);
    }
    final sep = ref
        .read(settingsProvider)
        .separatedPerPlannerFields
        .contains(PerPlannerOverrideField.layoutMode);
    if (sep) {
      ref.read(plannersProvider.notifier).updateOverrides(
            widget.planner.id,
            (o) => o.copyWith(layoutMode: SheetLayoutMode.oneSheet),
          );
    } else {
      ref
          .read(settingsProvider.notifier)
          .update((s) => s.copyWith(layoutMode: SheetLayoutMode.oneSheet));
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final effective = ref.watch(effectiveSettingsProvider(widget.planner.id));
    final planners = ref.watch(plannersProvider);
    final mode = effective.layoutMode;

    final isWeekly = widget.planner.type == PlannerType.weekly;
    final weekStart = CalendarUtils.weekStartFor(
      widget.anchorDate,
      settings.firstDayOfWeek,
    );
    final weekEnd = weekStart.add(const Duration(days: 6));
    final weekNum = CalendarUtils.isoWeekNumber(weekStart);

    String rangeLabel;
    if (!isWeekly) {
      rangeLabel = AppStrings.fixedPlannerLabel(widget.planner.name);
    } else {
      final startStr = CalendarUtils.formatSheetDate(
        weekStart,
        calendarSystem: settings.calendarSystem,
        hijriOffsetDays: settings.hijriOffsetDays,
        abbreviated: true,
      );
      final endStr = CalendarUtils.formatSheetDate(
        weekEnd,
        calendarSystem: settings.calendarSystem,
        hijriOffsetDays: settings.hijriOffsetDays,
        abbreviated: true,
        includeYear: true,
      );
      rangeLabel = AppStrings.weekRangeLabel(
        showWeekNumber: settings.showWeekNumber,
        weekNum: weekNum,
        startStr: startStr,
        endStr: endStr,
      );
    }

    final supportsFlip = settings.pageFlipAnimation &&
        (mode == SheetLayoutMode.sevenSheets ||
            mode == SheetLayoutMode.twoSheetsSideBySide);

    final contentKey = ValueKey(
      '${widget.planner.id}_${mode.name}_${CalendarUtils.dateKey(widget.anchorDate)}',
    );

    Widget bodyLayout;
    switch (mode) {
      case SheetLayoutMode.sevenSheets:
        bodyLayout = SevenSheetsLayout(
          key: contentKey,
          planner: widget.planner,
          anchorDate: widget.anchorDate,
          onOpenSingleDay: _openSingleDay,
        );
      case SheetLayoutMode.twoSheetsSideBySide:
        bodyLayout = TwoSheetsLayout(
          key: contentKey,
          planner: widget.planner,
          anchorDate: widget.anchorDate,
          stacked: false,
          onOpenSingleDay: _openSingleDay,
        );
      case SheetLayoutMode.twoSheetsStacked:
        bodyLayout = TwoSheetsLayout(
          key: contentKey,
          planner: widget.planner,
          anchorDate: widget.anchorDate,
          stacked: true,
          onOpenSingleDay: _openSingleDay,
        );
      case SheetLayoutMode.oneSheet:
        bodyLayout = OneSheetLayout(
          key: contentKey,
          planner: widget.planner,
          anchorDate: widget.anchorDate,
        );
      case SheetLayoutMode.monthly:
        bodyLayout = MonthlyLayout(
          key: contentKey,
          planner: widget.planner,
          focusedDate: widget.anchorDate,
          onSelectDate: (d) => ref
              .read(navigationProvider.notifier)
              .jumpToDate(d, pane: widget.paneIndex),
          onOpenSingleDay: (d) => _openSingleDay(d, d.weekday),
        );
    }

    final allowSwipe = !(settings.writeWithFinger &&
        settings.handwritingMode != HandwritingMode.disabled);
    final swipeDevices =
        settings.handwritingMode == HandwritingMode.disabled
            ? PointerDeviceKind.values.toSet()
            : const {
                PointerDeviceKind.touch,
                PointerDeviceKind.mouse,
                PointerDeviceKind.trackpad,
              };

    return RawGestureDetector(
      behavior: HitTestBehavior.translucent,
      gestures: <Type, GestureRecognizerFactory>{
        TapGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
          () => TapGestureRecognizer(),
          (instance) {
            instance.onTap = () => ref
                .read(navigationProvider.notifier)
                .setActivePane(widget.paneIndex);
          },
        ),
        if (allowSwipe)
          HorizontalDragGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<
                  HorizontalDragGestureRecognizer>(
            () => HorizontalDragGestureRecognizer(
              supportedDevices: swipeDevices,
            ),
            (instance) {
              instance
                ..onStart = (_) {
                  _snapBackController.stop();
                }
                ..onUpdate = (details) {
                  setState(() {
                    _dragOffsetPx =
                        (_dragOffsetPx + details.delta.dx).clamp(-180.0, 180.0);
                  });
                }
                ..onCancel = _animateDragSnapBack
                ..onEnd = (details) {
                  final v = details.primaryVelocity ?? 0;
                  if (v < -300 || _dragOffsetPx < -85) {
                    _snapBackController.stop();
                    setState(() => _dragOffsetPx = 0.0);
                    _stepLayout(1, mode);
                  } else if (v > 300 || _dragOffsetPx > 85) {
                    _snapBackController.stop();
                    setState(() => _dragOffsetPx = 0.0);
                    _stepLayout(-1, mode);
                  } else {
                    _animateDragSnapBack();
                  }
                };
            },
          ),
      },
      child: Container(
        decoration: widget.showDualHeader && widget.isFocusedPane
            ? BoxDecoration(
                border: Border.all(
                  color: Theme.of(context)
                      .colorScheme
                      .primary
                      .withValues(alpha: 0.5),
                  width: 1.5,
                ),
              )
            : null,
        child: Column(
          children: [
            Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              color: Color(effective.appColorValue).withValues(alpha: 0.08),
              child: Row(
                children: [
                  if (widget.showDualHeader &&
                      widget.onChangeSecondaryPlanner != null)
                    DropdownButton<String>(
                      value: widget.planner.id,
                      underline: const SizedBox.shrink(),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                      items: [
                        for (final p in planners)
                          DropdownMenuItem(value: p.id, child: Text(p.name)),
                      ],
                      onChanged: (id) {
                        if (id != null) widget.onChangeSecondaryPlanner!(id);
                      },
                    ),
                  if (isWeekly || mode != SheetLayoutMode.sevenSheets)
                    IconButton(
                      icon: const Icon(Icons.chevron_left, size: 20),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _stepLayout(-1, mode),
                    ),
                  Expanded(
                    child: InkWell(
                      onTap: isWeekly ? widget.onPickDate : null,
                      child: Center(
                        child: Text(
                          rangeLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (settings.readOnlyLocked)
                    const Padding(
                      padding: EdgeInsets.only(right: 4),
                      child: Icon(Icons.lock, size: 15),
                    ),
                  if (isWeekly || mode != SheetLayoutMode.sevenSheets)
                    IconButton(
                      icon: const Icon(Icons.chevron_right, size: 20),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _stepLayout(1, mode),
                    ),
                ],
              ),
            ),
            Expanded(
              child: ClipRect(
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, supportsFlip ? 0.0008 : 0.0)
                    ..translateByDouble(_dragOffsetPx * 0.45, 0.0, 0.0, 1.0)
                    ..rotateY(
                      supportsFlip ? (-_dragOffsetPx / 1200.0) : 0.0,
                    ),
                  child: AnimatedSwitcher(
                    duration: Duration(milliseconds: supportsFlip ? 280 : 230),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) {
                      final isIncoming = child.key == contentKey;
                      final dir = _lastDirection >= 0 ? 1.0 : -1.0;
                      final slideOffset = isIncoming
                          ? Tween<Offset>(
                              begin: Offset(dir * 0.16, 0),
                              end: Offset.zero,
                            ).animate(animation)
                          : Tween<Offset>(
                              begin: Offset(-dir * 0.12, 0),
                              end: Offset.zero,
                            ).animate(animation);

                      if (!supportsFlip) {
                        return SlideTransition(
                          position: slideOffset,
                          child: FadeTransition(
                            opacity: animation,
                            child: child,
                          ),
                        );
                      }

                      final rotate = Tween<double>(
                        begin: (isIncoming ? dir : -dir) * (math.pi / 7),
                        end: 0.0,
                      ).animate(animation);
                      return AnimatedBuilder(
                        animation: animation,
                        child: child,
                        builder: (_, c) => Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()
                            ..setEntry(3, 2, 0.001)
                            ..rotateY(rotate.value),
                          child: SlideTransition(
                            position: slideOffset,
                            child: FadeTransition(
                              opacity: animation,
                              child: c,
                            ),
                          ),
                        ),
                      );
                    },
                    child: bodyLayout,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
