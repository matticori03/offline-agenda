import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/calendar/calendar_systems.dart';
import '../../../../core/models/planner.dart';
import '../../state/planner_providers.dart';
import '../widgets/day_sheet_card.dart';

/// Displays 2 consecutive days either side-by-side or stacked vertically,
/// with smooth keyboard-aware overlay so the active sheet rises above the
/// keyboard while typing and glides back cleanly when the keyboard closes.
class TwoSheetsLayout extends ConsumerStatefulWidget {
  const TwoSheetsLayout({
    super.key,
    required this.planner,
    required this.anchorDate,
    required this.stacked,
    required this.onOpenSingleDay,
  });

  final Planner planner;
  final DateTime anchorDate;
  final bool stacked;
  final void Function(DateTime? date, int weekday) onOpenSingleDay;

  @override
  ConsumerState<TwoSheetsLayout> createState() => _TwoSheetsLayoutState();
}

class _TwoSheetsLayoutState extends ConsumerState<TwoSheetsLayout>
    with WidgetsBindingObserver {
  final Map<String, GlobalKey> _slotKeys = {};
  bool _keyboardOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeMetrics() {
    if (!mounted) return;
    final view = View.of(context);
    final inset = view.viewInsets.bottom / view.devicePixelRatio;
    final nowOpen = inset > 60.0;
    if (_keyboardOpen && !nowOpen) {
      FocusManager.instance.primaryFocus?.unfocus();
      ref.read(activeEditorProvider.notifier).clearAll();
    }
    if (nowOpen != _keyboardOpen) {
      setState(() => _keyboardOpen = nowOpen);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  GlobalKey _keyFor(String dateKey) =>
      _slotKeys.putIfAbsent(dateKey, GlobalKey.new);

  @override
  Widget build(BuildContext context) {
    final days = List.generate(2, (i) {
      if (widget.planner.type == PlannerType.fixed) {
        final w = ((widget.anchorDate.weekday - 1 + i) % 7) + 1;
        return (
          dateKey: CalendarUtils.fixedWeekdayKey(w),
          weekday: w,
          date: null as DateTime?,
        );
      }
      final d = CalendarUtils.dateOnly(widget.anchorDate).add(Duration(days: i));
      return (
        dateKey: CalendarUtils.dateKey(d),
        weekday: d.weekday,
        date: d as DateTime?,
      );
    });

    // Prune stale keys when navigating to another date range.
    final activeDateKeys = days.map((d) => d.dateKey).toSet();
    _slotKeys.removeWhere((k, _) => !activeDateKeys.contains(k));

    final activeSheetKey = ref.watch(
      activeEditorProvider.select((s) => s.sheetKey),
    );
    final keyboardOpen = _keyboardOpen ||
        (activeSheetKey != null && activeSheetKey.plannerId == widget.planner.id);

    int? focusedIndex;
    if (keyboardOpen &&
        activeSheetKey != null &&
        activeSheetKey.plannerId == widget.planner.id) {
      for (var i = 0; i < days.length; i++) {
        if (days[i].dateKey == activeSheetKey.dateKey) {
          focusedIndex = i;
          break;
        }
      }
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final totalW = constraints.maxWidth;
        final totalH = constraints.maxHeight;
        final halfW = totalW / 2;
        final halfH = totalH / 2;

        // Place the focused sheet last in the Stack so it overlays the other sheet cleanly,
        // while GlobalKeys keep both DaySheetCard states & TextField focus intact.
        final order = focusedIndex == 0 ? const [1, 0] : const [0, 1];

        return Stack(
          children: [
            for (final i in order)
              () {
                final d = days[i];
                final isOverlayActive = focusedIndex == i;
                final isDimmed = focusedIndex != null && focusedIndex != i;

                final double left;
                final double top;
                final double width;
                final double height;

                if (isOverlayActive) {
                  left = 4;
                  top = 4;
                  width = (totalW - 8).clamp(0.0, totalW);
                  height = (totalH - 8).clamp(0.0, totalH);
                } else if (widget.stacked) {
                  left = 0;
                  top = i == 0 ? 0 : halfH;
                  width = totalW;
                  height = halfH;
                } else {
                  left = i == 0 ? 0 : halfW;
                  top = 0;
                  width = halfW;
                  height = totalH;
                }

                return AnimatedPositioned(
                  key: _keyFor(d.dateKey),
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  left: left,
                  top: top,
                  width: width,
                  height: height,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity: isDimmed ? 0.25 : 1.0,
                    child: IgnorePointer(
                      ignoring: isDimmed,
                      child: Material(
                        color: Colors.transparent,
                        elevation: isOverlayActive ? 8 : 0,
                        borderRadius: BorderRadius.circular(8),
                        child: DaySheetCard(
                          planner: widget.planner,
                          dateKey: d.dateKey,
                          weekday: d.weekday,
                          date: d.date,
                          onHeaderTap: () =>
                              widget.onOpenSingleDay(d.date, d.weekday),
                        ),
                      ),
                    ),
                  ),
                );
              }(),
          ],
        );
      },
    );
  }
}
