import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/calendar/calendar_systems.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/models/planner.dart';
import '../../state/planner_providers.dart';
import '../widgets/day_sheet_card.dart';

enum _CalendarSpanMode { month, twoWeeks, week }

/// Monthly view with smooth interactive swipe-collapsible calendar grid and
/// keyboard-aware day-sheet overlay so typing is never obscured.
class MonthlyLayout extends ConsumerStatefulWidget {
  const MonthlyLayout({
    super.key,
    required this.planner,
    required this.focusedDate,
    required this.onSelectDate,
    required this.onOpenSingleDay,
  });

  final Planner planner;
  final DateTime focusedDate;
  final ValueChanged<DateTime> onSelectDate;
  final void Function(DateTime date) onOpenSingleDay;

  @override
  ConsumerState<MonthlyLayout> createState() => _MonthlyLayoutState();
}

class _MonthlyLayoutState extends ConsumerState<MonthlyLayout>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const double _rowHeight = 32.0;
  static const double _minGridHeight = _rowHeight; // 1 week (1 row)
  static const double _maxGridHeight = _rowHeight * 6; // full month (6 rows)
  static const double _gridSpanPx = _maxGridHeight - _minGridHeight; // 160px
  // Exact vertical chrome of the calendar card:
  // margin(4+2) + padding(6+4) + header(40) + gap(4) + weekdays(18) + gap(2) + handle(22)
  static const double _calendarChromeHeight = 102.0;

  static const double _weekValue = 0.0;
  static const double _twoWeeksValue = 0.2; // 1 extra row out of 5 -> 64px
  static const double _monthValue = 1.0;

  late final AnimationController _expandController;
  _CalendarSpanMode _spanMode = _CalendarSpanMode.month;
  bool _isDragging = false;
  bool _keyboardOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _expandController = AnimationController(
      vsync: this,
      value: _monthValue,
      duration: const Duration(milliseconds: 260),
    );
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
    _expandController.dispose();
    super.dispose();
  }

  double _valueForMode(_CalendarSpanMode mode) {
    switch (mode) {
      case _CalendarSpanMode.week:
        return _weekValue;
      case _CalendarSpanMode.twoWeeks:
        return _twoWeeksValue;
      case _CalendarSpanMode.month:
        return _monthValue;
    }
  }

  void _animateToMode(_CalendarSpanMode mode) {
    setState(() => _spanMode = mode);
    _expandController.animateTo(
      _valueForMode(mode),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  void _handleDragStart(DragStartDetails details) {
    _expandController.stop();
    setState(() => _isDragging = true);
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    final delta = details.delta.dy / _gridSpanPx;
    _expandController.value = (_expandController.value + delta).clamp(0.0, 1.0);
  }

  void _handleDragEnd(DragEndDetails details) {
    setState(() => _isDragging = false);
    final v = details.primaryVelocity ?? 0;
    final current = _expandController.value;

    _CalendarSpanMode target;
    if (v < -250) {
      // Fast swipe up -> collapse one step from current span
      if (current > 0.35) {
        target = _CalendarSpanMode.twoWeeks;
      } else {
        target = _CalendarSpanMode.week;
      }
    } else if (v > 250) {
      // Fast swipe down -> expand one step from current span
      if (current < 0.15) {
        target = _CalendarSpanMode.twoWeeks;
      } else {
        target = _CalendarSpanMode.month;
      }
    } else {
      // Snap to nearest detent
      if (current < 0.10) {
        target = _CalendarSpanMode.week;
      } else if (current < 0.55) {
        target = _CalendarSpanMode.twoWeeks;
      } else {
        target = _CalendarSpanMode.month;
      }
    }
    _animateToMode(target);
  }

  void _toggleHandleTap() {
    if (_spanMode == _CalendarSpanMode.week) {
      _animateToMode(_CalendarSpanMode.month);
    } else if (_spanMode == _CalendarSpanMode.month) {
      _animateToMode(_CalendarSpanMode.week);
    } else {
      _animateToMode(_CalendarSpanMode.month);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final effective = ref.watch(effectiveSettingsProvider(widget.planner.id));
    final selected = CalendarUtils.dateOnly(widget.focusedDate);
    final today = CalendarUtils.dateOnly(DateTime.now());
    final firstDay = settings.firstDayOfWeek;

    final firstOfMonth = DateTime(selected.year, selected.month, 1);
    final gridStart = CalendarUtils.weekStartFor(firstOfMonth, firstDay);
    final gridDays = List.generate(42, (i) => gridStart.add(Duration(days: i)));

    final selectedIndex = gridDays.indexOf(selected);
    final selectedRow = selectedIndex >= 0 ? (selectedIndex ~/ 7) : 0;

    final monthTitle =
        '${CalendarUtils.monthName(selected.month)} ${selected.year}';
    final selectedDateKey = CalendarUtils.dateKey(selected);
    final activeSheetKey = ref.watch(
      activeEditorProvider.select((s) => s.sheetKey),
    );
    final isEditingThisSheet = activeSheetKey != null &&
        activeSheetKey.plannerId == widget.planner.id &&
        activeSheetKey.dateKey == selectedDateKey;
    final keyboardOpen = _keyboardOpen || isEditingThisSheet;

    return AnimatedBuilder(
      animation: _expandController,
      builder: (context, daySheetChild) {
        final t = _expandController.value;
        final currentGridHeight = _minGridHeight + _gridSpanPx * t;
        final calendarTotalHeight = _calendarChromeHeight + currentGridHeight;

        // Keep the selected day's week smoothly anchored in view while collapsing.
        final maxScrollOffset = (_maxGridHeight - currentGridHeight).clamp(
          0.0,
          _maxGridHeight,
        );
        final desiredOffset = (selectedRow * _rowHeight).clamp(
          0.0,
          maxScrollOffset,
        );

        final visualMode = t < 0.10
            ? _CalendarSpanMode.week
            : (t < 0.55 ? _CalendarSpanMode.twoWeeks : _CalendarSpanMode.month);

        return Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 200),
                opacity: keyboardOpen ? 0.25 : 1.0,
                child: IgnorePointer(
                  ignoring: keyboardOpen,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onVerticalDragStart: _handleDragStart,
                    onVerticalDragUpdate: _handleDragUpdate,
                    onVerticalDragEnd: _handleDragEnd,
                    child: Card(
                      margin: const EdgeInsets.fromLTRB(4, 4, 4, 2),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              height: 40,
                              child: Row(
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.chevron_left),
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () {
                                      final prev = DateTime(
                                        selected.year,
                                        selected.month - 1,
                                        1,
                                      );
                                      widget.onSelectDate(prev);
                                    },
                                  ),
                                  Expanded(
                                    child: Text(
                                      monthTitle,
                                      textAlign: TextAlign.center,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                  SegmentedButton<_CalendarSpanMode>(
                                    segments: [
                                      ButtonSegment(
                                        value: _CalendarSpanMode.month,
                                        label: Text(
                                          'Mese'.tr,
                                          style: const TextStyle(fontSize: 11),
                                        ),
                                      ),
                                      ButtonSegment(
                                        value: _CalendarSpanMode.twoWeeks,
                                        label: Text(
                                          '2 sett.'.tr,
                                          style: const TextStyle(fontSize: 11),
                                        ),
                                      ),
                                      ButtonSegment(
                                        value: _CalendarSpanMode.week,
                                        label: Text(
                                          'Sett.'.tr,
                                          style: const TextStyle(fontSize: 11),
                                        ),
                                      ),
                                    ],
                                    selected: {visualMode},
                                    showSelectedIcon: false,
                                    style: const ButtonStyle(
                                      visualDensity: VisualDensity.compact,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    onSelectionChanged: (v) =>
                                        _animateToMode(v.first),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.chevron_right),
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () {
                                      final next = DateTime(
                                        selected.year,
                                        selected.month + 1,
                                        1,
                                      );
                                      widget.onSelectDate(next);
                                    },
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 4),
                            SizedBox(
                              height: 18,
                              child: Row(
                                children: List.generate(7, (i) {
                                  final w = ((firstDay - 1 + i) % 7) + 1;
                                  final isWeekend = w == DateTime.saturday ||
                                      w == DateTime.sunday;
                                  return Expanded(
                                    child: Center(
                                      child: Text(
                                        CalendarUtils.weekdayName(
                                          w,
                                          abbreviated: true,
                                        ),
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: isWeekend &&
                                                  settings.colorMonthlyWeekends
                                              ? Color(
                                                  settings
                                                      .monthlyWeekendColorValue,
                                                )
                                              : null,
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                              ),
                            ),
                            const SizedBox(height: 2),
                            SizedBox(
                              height: currentGridHeight,
                              child: ClipRect(
                                child: OverflowBox(
                                  alignment: Alignment.topCenter,
                                  minHeight: _maxGridHeight,
                                  maxHeight: _maxGridHeight,
                                  child: Transform.translate(
                                    offset: Offset(0, -desiredOffset),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        for (var r = 0; r < 6; r++)
                                          SizedBox(
                                            height: _rowHeight,
                                            child: Row(
                                              children: List.generate(7, (c) {
                                                final d = gridDays[r * 7 + c];
                                                final isCurrentMonth =
                                                    d.month == selected.month;
                                                final isSelected =
                                                    d == selected;
                                                final isToday = d == today;
                                                final isWeekend =
                                                    d.weekday ==
                                                            DateTime.saturday ||
                                                        d.weekday ==
                                                            DateTime.sunday;

                                                Color? textColor;
                                                if (isSelected) {
                                                  textColor = Colors.white;
                                                } else if (isWeekend &&
                                                    settings
                                                        .colorMonthlyWeekends) {
                                                  textColor = Color(
                                                    settings
                                                        .monthlyWeekendColorValue,
                                                  ).withValues(
                                                    alpha: isCurrentMonth
                                                        ? 1.0
                                                        : 0.45,
                                                  );
                                                } else if (!isCurrentMonth) {
                                                  textColor = Theme.of(context)
                                                      .textTheme
                                                      .bodyMedium
                                                      ?.color
                                                      ?.withValues(alpha: 0.35);
                                                }

                                                return Expanded(
                                                  child: InkWell(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      16,
                                                    ),
                                                    onTap: () =>
                                                        widget.onSelectDate(d),
                                                    child: Container(
                                                      height: 30,
                                                      margin:
                                                          const EdgeInsets.all(
                                                        1,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: isSelected
                                                            ? Color(
                                                                effective
                                                                    .appColorValue,
                                                              )
                                                            : null,
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(15),
                                                        border: isToday &&
                                                                !isSelected
                                                            ? Border.all(
                                                                color: Color(
                                                                  effective
                                                                      .appColorValue,
                                                                ),
                                                                width: 1.4,
                                                              )
                                                            : null,
                                                      ),
                                                      alignment:
                                                          Alignment.center,
                                                      child: Text(
                                                        '${d.day}',
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                          fontWeight: isToday ||
                                                                  isSelected
                                                              ? FontWeight.bold
                                                              : FontWeight
                                                                  .normal,
                                                          color: textColor,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                );
                                              }),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: _toggleHandleTap,
                              child: SizedBox(
                                height: 22,
                                child: Center(
                                  child: Transform.rotate(
                                    angle: (1.0 - t) * math.pi,
                                    child: Icon(
                                      Icons.keyboard_arrow_up,
                                      size: 18,
                                      color: Theme.of(context).hintColor,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            AnimatedPositioned(
              duration: (_isDragging || _expandController.isAnimating)
                  ? Duration.zero
                  : const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              top: keyboardOpen ? 4.0 : calendarTotalHeight,
              left: 0,
              right: 0,
              bottom: 0,
              child: Material(
                color: Colors.transparent,
                elevation: keyboardOpen ? 8 : 0,
                borderRadius: BorderRadius.circular(8),
                child: daySheetChild!,
              ),
            ),
          ],
        );
      },
      child: DaySheetCard(
        planner: widget.planner,
        dateKey: CalendarUtils.dateKey(selected),
        weekday: selected.weekday,
        date: selected,
        onHeaderTap: () => widget.onOpenSingleDay(selected),
      ),
    );
  }
}
