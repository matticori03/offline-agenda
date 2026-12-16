import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/calendar/calendar_systems.dart';
import '../../../../core/models/app_settings.dart';
import '../../../../core/models/planner.dart';
import '../../state/planner_providers.dart';
import '../widgets/day_sheet_card.dart';

/// 7-sheet weekly view with configurable flow direction, 2-row landscape, and manual resize.
class SevenSheetsLayout extends ConsumerStatefulWidget {
  const SevenSheetsLayout({
    super.key,
    required this.planner,
    required this.anchorDate,
    required this.onOpenSingleDay,
  });

  final Planner planner;
  final DateTime anchorDate;
  final void Function(DateTime? date, int weekday) onOpenSingleDay;

  @override
  ConsumerState<SevenSheetsLayout> createState() => _SevenSheetsLayoutState();
}

class _SevenSheetsLayoutState extends ConsumerState<SevenSheetsLayout> {
  List<double>? _draftWeights;

  List<({String dateKey, int weekday, DateTime? date})> _buildDays(
    AppSettings settings,
  ) {
    if (widget.planner.type == PlannerType.fixed) {
      return List.generate(7, (i) {
        final weekday = ((settings.firstDayOfWeek - 1 + i) % 7) + 1;
        return (
          dateKey: CalendarUtils.fixedWeekdayKey(weekday),
          weekday: weekday,
          date: null,
        );
      });
    }
    final weekStart = CalendarUtils.weekStartFor(
      widget.anchorDate,
      settings.firstDayOfWeek,
    );
    return List.generate(7, (i) {
      final d = weekStart.add(Duration(days: i));
      return (
        dateKey: CalendarUtils.dateKey(d),
        weekday: d.weekday,
        date: d,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final nav = ref.watch(navigationProvider);
    final isResizing = nav.isResizingSheets;
    final weights = _draftWeights ?? settings.sevenSheetWeights;
    final days = _buildDays(settings);

    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape ||
            MediaQuery.of(context).size.width > 720;

    Widget buildSheet(int index) {
      final d = days[index];
      return DaySheetCard(
        planner: widget.planner,
        dateKey: d.dateKey,
        weekday: d.weekday,
        date: d.date,
        compact: true,
        onHeaderTap: isResizing
            ? null
            : () => widget.onOpenSingleDay(d.date, d.weekday),
      );
    }

    Widget content;
    if (isLandscape && settings.twoRowsInLandscape && !isResizing) {
      // 7 sheets in 2 rows: Mon–Wed top, Thu–Sun bottom.
      content = Column(
        children: [
          Expanded(
            child: Row(
              children: [
                for (var i = 0; i < 3; i++) Expanded(child: buildSheet(i)),
              ],
            ),
          ),
          Expanded(
            child: Row(
              children: [
                for (var i = 3; i < 7; i++) Expanded(child: buildSheet(i)),
              ],
            ),
          ),
        ],
      );
    } else if (settings.dayFlowDirection == DayFlowDirection.topToBottom) {
      content = _buildResizableColumn(
        daysCount: 7,
        weights: weights,
        isResizing: isResizing,
        builder: buildSheet,
      );
    } else {
      // Default left-to-right 2-column classic paper planner grid (4 left, 3 right)
      // or single vertical list when resizing cleanly.
      if (isResizing) {
        content = _buildResizableColumn(
          daysCount: 7,
          weights: weights,
          isResizing: true,
          builder: buildSheet,
        );
      } else {
        content = Row(
          children: [
            Expanded(
              child: Column(
                children: [
                  for (var i = 0; i < 4; i++)
                    Expanded(
                      flex: (weights[i] * 100).round().clamp(40, 300),
                      child: buildSheet(i),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Column(
                children: [
                  for (var i = 4; i < 7; i++)
                    Expanded(
                      flex: (weights[i] * 100).round().clamp(40, 300),
                      child: buildSheet(i),
                    ),
                ],
              ),
            ),
          ],
        );
      }
    }

    if (!isResizing) return content;

    return Stack(
      children: [
        content,
        Positioned(
          left: 12,
          right: 12,
          bottom: 12,
          child: Material(
            elevation: 6,
            borderRadius: BorderRadius.circular(12),
            color: Theme.of(context).colorScheme.surfaceContainerHigh,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Trascina le barre blu per ridimensionare i fogli.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      setState(() => _draftWeights = null);
                      await ref
                          .read(settingsProvider.notifier)
                          .resetSheetWeights();
                    },
                    child: const Text('Ripristina'),
                  ),
                  const SizedBox(width: 4),
                  FilledButton.icon(
                    onPressed: () async {
                      final toSave = _draftWeights ?? settings.sevenSheetWeights;
                      await ref.read(settingsProvider.notifier).update(
                            (s) => s.copyWith(sevenSheetWeights: toSave),
                          );
                      setState(() => _draftWeights = null);
                      ref.read(navigationProvider.notifier).setResizingSheets(false);
                    },
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('Concludi'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildResizableColumn({
    required int daysCount,
    required List<double> weights,
    required bool isResizing,
    required Widget Function(int index) builder,
  }) {
    final children = <Widget>[];
    for (var i = 0; i < daysCount; i++) {
      children.add(
        Expanded(
          flex: (weights[i] * 100).round().clamp(40, 300),
          child: builder(i),
        ),
      );
      if (isResizing && i < daysCount - 1) {
        children.add(
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragUpdate: (details) {
              final next = List<double>.from(
                _draftWeights ?? ref.read(settingsProvider).sevenSheetWeights,
              );
              final delta = details.delta.dy / 160.0;
              next[i] = (next[i] + delta).clamp(0.45, 2.8);
              next[i + 1] = (next[i + 1] - delta).clamp(0.45, 2.8);
              setState(() => _draftWeights = next);
            },
            child: Container(
              height: 10,
              margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 1),
              decoration: BoxDecoration(
                color: Colors.blueAccent.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(5),
              ),
              child: const Center(
                child: Icon(Icons.drag_handle, size: 12, color: Colors.white),
              ),
            ),
          ),
        );
      }
    }
    return Column(children: children);
  }
}
