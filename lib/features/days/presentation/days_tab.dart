// Calendar view of routine state; opens selected routines through app actions.

import 'package:polyrutina/core/localization/providers.dart';
import 'package:polyrutina/shared/application/app_actions.dart';
import 'package:polyrutina/shared/application/navigation_provider.dart';
import 'package:polyrutina/features/settings/application/providers.dart';
import 'package:polyrutina/features/fields/application/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:polyrutina/core/application/providers.dart';
import 'package:polyrutina/features/routines/application/providers.dart';
import 'package:polyrutina/core/localization/i18n.dart';
import 'package:polyrutina/features/settings/application/operational_layer.dart';
import 'package:polyrutina/features/routines/domain/routine.dart';
import 'package:polyrutina/features/routines/presentation/routine_flags.dart';
import 'package:polyrutina/features/routines/presentation/routine_plate.dart';
import 'package:polyrutina/features/settings/domain/bort_time.dart';
import 'package:polyrutina/shared/presentation/bort_metrics.dart';
import 'package:polyrutina/shared/presentation/control_row.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';
import 'package:polyrutina/shared/presentation/pults/pult_mosaic.dart';
import 'package:polyrutina/shared/presentation/pults/pult_sheet.dart';

/// Bumped when the user asks to return to today (back/escape on the
/// calendar tab). The calendar listens and jumps to the current month.
final calendarTodayTickProvider = StateProvider<int>((_) => 0);

class DaysTab extends ConsumerStatefulWidget {
  const DaysTab({super.key});

  @override
  ConsumerState<DaysTab> createState() => _DaysTabState();
}

class _DaysTabState extends ConsumerState<DaysTab> {
  // A generous anchor so that both directions are effectively
  // unbounded. About 8300 years in either direction.
  static const int _centerPage = 100000;

  late final PageController _controller;
  late final DateTime _baseMonth;

  int _currentPage = _centerPage;
  bool _animating = false;

  // Fixed width of the middle label, computed from the longest month
  // name so the navigation pults do not jitter between months.
  double _monthLabelWidth = 0;

  @override
  void initState() {
    super.initState();
    // Open on the last visited month if the operational layer recorded
    // one; otherwise fall back to the current month.
    final saved = ref.read(operationalLayerProvider).lastOpenedCalendarMonth;
    if (saved != null) {
      final d = DateTime.fromMillisecondsSinceEpoch(saved * 1000);
      _baseMonth = DateTime(d.year, d.month, 1);
    } else {
      final n = DateTime.now();
      _baseMonth = DateTime(n.year, n.month, 1);
    }
    _controller = PageController(initialPage: _centerPage)
      ..addListener(_onScroll);
  }

  @override
  void dispose() {
    _controller.removeListener(_onScroll);
    _controller.dispose();
    super.dispose();
  }

  DateTime _monthOf(int pageIndex) {
    final delta = pageIndex - _centerPage;
    return DateTime(_baseMonth.year, _baseMonth.month + delta, 1);
  }

  DateTime get _visibleMonth => _monthOf(_currentPage);

  void _onScroll() {
    final p = _controller.page;
    if (p == null) return;
    final rounded = p.round();
    if (rounded != _currentPage) {
      setState(() => _currentPage = rounded);
      final m = _monthOf(rounded);
      ref
          .read(operationalLayerProvider)
          .setLastOpenedCalendarMonth(m.millisecondsSinceEpoch ~/ 1000);
    }
  }

  Future<void> _shift(int delta) async {
    if (_animating) return;
    _animating = true;
    try {
      await _controller.animateToPage(
        _currentPage + delta,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    } finally {
      _animating = false;
    }
  }

  // Jump to the month of today; used by the calendar's own controls and
  // by the back/escape handler.
  void _goToday() {
    final now = DateTime.now();
    final target = DateTime(now.year, now.month, 1);
    final delta =
        (target.year - _baseMonth.year) * 12 +
        (target.month - _baseMonth.month);
    final page = _centerPage + delta;
    if (page != _currentPage) {
      _controller.jumpToPage(page);
    }
  }

  int? _dayOf(DateTime month, Routine r) {
    if (r.completed && r.completedAt != null) {
      return _sameMonthOf(month, r.completedAt!);
    }
    if (r.scheduledAt != null) return _sameMonthOf(month, r.scheduledAt!);
    if (r.lastPulseAt != null) return _sameMonthOf(month, r.lastPulseAt!);
    return _sameMonthOf(month, r.createdAt);
  }

  int? _sameMonthOf(DateTime month, int unixSec) {
    final d = DateTime.fromMillisecondsSinceEpoch(unixSec * 1000);
    if (d.year != month.year || d.month != month.month) return null;
    return d.day;
  }

  _Mark _markOfRoutine(DateTime month, Routine r, int day) {
    if (r.completed &&
        r.completedAt != null &&
        _sameMonthOf(month, r.completedAt!) == day) {
      return _Mark.completed;
    }
    if (r.scheduledAt != null && _sameMonthOf(month, r.scheduledAt!) == day) {
      return _Mark.scheduled;
    }
    if (!r.completed) {
      return _Mark.unfinished;
    }
    return _Mark.none;
  }

  // Repeating routines: the set of day numbers in `month` that carry a
  // future tick (from the first pending tick through repeatUntil, or the
  // end of the month when no end date is set).
  Set<int> _repeatDaysInMonth(DateTime month, Routine r) {
    final out = <int>{};
    if (!r.hasRepeat || r.deleted) return out;
    final start = r.nextPendingTick;
    if (start == null) return out;
    final first = r.scheduledAt;
    if (first == null || r.repeatPeriodSec <= 0) return out;
    final monthStart = DateTime(month.year, month.month, 1)
            .millisecondsSinceEpoch ~/
        1000;
    final monthEnd = DateTime(month.year, month.month + 1, 1)
            .millisecondsSinceEpoch ~/
        1000 -
        1;
    var from = start > monthStart ? start : monthStart;
    final cap = (r.repeatUntil != null && r.repeatUntil! < monthEnd)
        ? r.repeatUntil!
        : monthEnd;
    if (from > cap) return out;
    if (r.repeatUntil != null && r.repeatUntil! < start) return out;
    // Snap `from` up to the grid.
    if (from > first) {
      final k = ((from - first) + r.repeatPeriodSec - 1) ~/ r.repeatPeriodSec;
      from = first + k * r.repeatPeriodSec;
    }
    for (var t = from; t <= cap; t += r.repeatPeriodSec) {
      final d = DateTime.fromMillisecondsSinceEpoch(t * 1000);
      if (d.year == month.year && d.month == month.month) {
        out.add(d.day);
      }
      // Guard against a zero/negative step.
      if (r.repeatPeriodSec <= 0) break;
    }
    return out;
  }

  ({
    bool completed,
    bool completedSignal,
    bool unfinished,
    bool unfinishedSignal,
    bool scheduled,
    bool scheduledSignal,
    bool anySignal,
  })
  _marksOf(DateTime month, int day, List<Routine> routines) {
    var completed = false;
    var completedSignal = false;
    var unfinished = false;
    var unfinishedSignal = false;
    var scheduled = false;
    var scheduledSignal = false;
    var anySignal = false;
    for (final r in routines) {
      final mark = _markOfRoutine(month, r, day);
      final sig = r.flags != 0;
      if (sig) anySignal = true;
      switch (mark) {
        case _Mark.completed:
          completed = true;
          if (sig) completedSignal = true;
          break;
        case _Mark.unfinished:
          unfinished = true;
          if (sig) unfinishedSignal = true;
          break;
        case _Mark.scheduled:
          scheduled = true;
          if (sig) scheduledSignal = true;
          break;
        case _Mark.none:
          break;
      }
    }
    return (
      completed: completed,
      completedSignal: completedSignal,
      unfinished: unfinished,
      unfinishedSignal: unfinishedSignal,
      scheduled: scheduled,
      scheduledSignal: scheduledSignal,
      anySignal: anySignal,
    );
  }

  void _showLegendSheet(List<Routine> routines) {
    if (routines.isEmpty) return;
    final bort = ref.read(operationalLayerProvider);
    final openRoutine = appActionsOf(context).openRoutine;

    showPultSheet(
      context: context,
      subs: [
        for (final r in routines)
          PultSpec(
            id: 'r_${r.id}',
            icon: _statusIcon(r),
            label: r.name.isEmpty ? '—' : r.name,
            alwaysLabel: true,
            selected: r.flags != 0,
            onTap: () => openRoutine(r.id),
          ),
      ],
      fg: bort.fg,
      bg: bort.bg,
      signal: bort.fgsignal,
      side: PultScope.of(context).smallSide,
      leftHanded: bort.leftHanded,
    );
  }

  // Flag-filtered routines: same sheet, only routines carrying the flag.
  void _showFlaggedSheet(int flagBit, List<Routine> routines) {
    final filtered = [
      for (final r in routines)
        if ((r.flags & flagBit) != 0) r,
    ];
    _showLegendSheet(filtered);
  }

  // Widest month name in the current language at the caption size,
  // with parentheses. Measured with the same style the Text widget
  // will use, plus a small margin so a slight theme difference does
  // not truncate the name.
  double _measureMonthLabelWidth(BuildContext context, I18n i18n) {
    final metrics = BortMetrics.of(context);
    final style = DefaultTextStyle.of(context).style.merge(
      TextStyle(
        color: metrics.bort.mid,
        fontSize: metrics.textSize(BortTextRole.caption),
      ),
    );
    var widest = 0.0;
    for (var m = 1; m <= 12; m++) {
      final painter = TextPainter(
        text: TextSpan(
          text: '(${i18n.t('month.$m').toLowerCase()})',
          style: style,
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      if (painter.width > widest) widest = painter.width;
    }
    return widest + 8;
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(operationalLayerProvider);
    ref.watch(routineLayerProvider);
    // Back/escape on the calendar tab bumps this tick; jump to today.
    ref.listen<int>(calendarTodayTickProvider, (_, __) => _goToday());
    final bort = ref.read(operationalLayerProvider);
    final i18n = ref.watch(i18nProvider)!;
    final pultState = PultScope.of(context);
    final side = pultState.smallSide;
    final rootSide = pultState.side;

    _monthLabelWidth = _measureMonthLabelWidth(context, i18n);

    final vm = _visibleMonth;
    final monthName = i18n.t('month.${vm.month}').toLowerCase();
    final monthLabelSize = BortMetrics.of(
      context,
    ).textSize(BortTextRole.caption);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(bottom: 8, end: 12),
          child: ControlRow(
            rootSide: rootSide,
            alignment: Alignment.center,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Pult(
                  spec: PultSpec(
                    id: 'prev_month',
                    icon: bort.leftHanded
                        ? Icons.chevron_right
                        : Icons.chevron_left,
                    onTap: () => _shift(-1),
                  ),
                  fg: bort.fg,
                  bg: bort.bg,
                  signal: bort.fgsignal,
                  overrideSize: side,
                ),
                Flexible(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _goToday,
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: side * 0.15),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${vm.year}.'
                            '${vm.month.toString().padLeft(2, '0')}',
                            style: TextStyle(
                              color: bort.fg,
                              fontSize: BortMetrics.of(
                                context,
                              ).textSize(BortTextRole.header),
                              height: 1.0,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                          ),
                          SizedBox(
                            width: _monthLabelWidth,
                            child: Text(
                              '($monthName)',
                              style: TextStyle(
                                color: bort.mid,
                                fontSize: monthLabelSize,
                                height: 1.0,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Pult(
                  spec: PultSpec(
                    id: 'next_month',
                    icon: bort.leftHanded
                        ? Icons.chevron_left
                        : Icons.chevron_right,
                    onTap: () => _shift(1),
                  ),
                  fg: bort.fg,
                  bg: bort.bg,
                  signal: bort.fgsignal,
                  overrideSize: side,
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: PageView.builder(
            controller: _controller,
            itemCount: null,
            itemBuilder: (context, index) {
              return _buildMonthPage(index, bort, i18n, side);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildMonthPage(
    int pageIndex,
    OperationalLayer bort,
    I18n i18n,
    double side,
  ) {
    final month = _monthOf(pageIndex);

    final now = DateTime.now();
    final todayMonth = DateTime(now.year, now.month, 1);

    final cells = <int, List<Routine>>{};
    final scheduledRoutines = <Routine>[];
    final unfinishedRoutines = <Routine>[];
    final completedRoutines = <Routine>[];
    final todayRoutines = <Routine>[];
    final repeatDays = <int>{};

    for (final r in ref.read(routineLayerProvider).routines) {
      final day = _dayOf(month, r);
      if (day != null) {
        cells.putIfAbsent(day, () => []).add(r);
        switch (_markOfRoutine(month, r, day)) {
          case _Mark.scheduled:
            scheduledRoutines.add(r);
            break;
          case _Mark.unfinished:
            unfinishedRoutines.add(r);
            break;
          case _Mark.completed:
            completedRoutines.add(r);
            break;
          case _Mark.none:
            break;
        }
      }
      repeatDays.addAll(_repeatDaysInMonth(month, r));
      final todayDayNum = _dayOf(todayMonth, r);
      if (todayDayNum == now.day) todayRoutines.add(r);
    }

    final int? todayDay = (now.year == month.year && now.month == month.month)
        ? now.day
        : null;

    final firstWeekday = month.weekday;
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final totalCells = (((firstWeekday - 1) + daysInMonth + 6) ~/ 7) * 7;

    final grid = <Widget>[];
    for (var i = 0; i < totalCells; i++) {
      final dayNum = i - (firstWeekday - 1) + 1;
      if (dayNum < 1 || dayNum > daysInMonth) {
        grid.add(const SizedBox.shrink());
        continue;
      }
      final list = cells[dayNum] ?? const <Routine>[];
      grid.add(
        _cell(
          month,
          dayNum,
          list,
          side,
          bort,
          isToday: dayNum == todayDay,
          repeatTick: repeatDays.contains(dayNum),
        ),
      );
    }

    final gridWidget = GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 7,
      childAspectRatio: 1,
      children: grid,
    );

    // The number row replaces the old labeled legend: category marks
    // (scheduled / unfinished / completed) followed by flag marks, all
    // in one centered horizontal mosaic, without labels.
    final legendWidget = _legend(
      side,
      bort,
      i18n,
      allRoutines: cells.values.expand((l) => l).toList(),
      scheduled: scheduledRoutines,
      unfinished: unfinishedRoutines,
      completed: completedRoutines,
    );

    final todaySection = _todaySection(bort, i18n, side, todayRoutines);

    return LayoutBuilder(
      builder: (context, constraints) {
        final pagePadding = side * 0.3;
        final calendarWidth = (constraints.maxWidth - pagePadding * 2)
            .clamp(0.0, 300.0)
            .toDouble();

        return SingleChildScrollView(
          padding: EdgeInsets.all(pagePadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: SizedBox(
                  width: calendarWidth,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      gridWidget,
                      SizedBox(height: side * 0.6),
                      Center(child: legendWidget),
                    ],
                  ),
                ),
              ),
              SizedBox(height: side * 0.4),
              // Today's plates span the full width like the routine list.
              todaySection,
            ],
          ),
        );
      },
    );
  }

  // Today's routines: the same plates as the routine list, with the
  // field path above each plate. The section shows always, with just
  // the heading when there are none.
  Widget _todaySection(
    OperationalLayer bort,
    I18n i18n,
    double side,
    List<Routine> routines,
  ) {
    final metrics = BortMetrics.of(context);
    final caption = metrics.textSize(BortTextRole.caption);

    final sorted = List<Routine>.from(routines);
    sorted.sort((a, b) {
      final aDone = a.completed;
      final bDone = b.completed;
      if (aDone != bDone) return aDone ? 1 : -1;
      final aRun = a.runningBlock != null;
      final bRun = b.runningBlock != null;
      if (aRun != bRun) return aRun ? -1 : 1;
      return b.lastActionAt.compareTo(a.lastActionAt);
    });

    final openRoutine = appActionsOf(context).openRoutine;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: side * 0.2, bottom: side * 0.15),
          child: Text(
            i18n.t('days.today'),
            style: TextStyle(color: bort.mid, fontSize: caption),
          ),
        ),
        for (final r in sorted) ...[
          _fieldPathRow(r, i18n, bort, caption),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: RoutinePlate(
              routine: r,
              onTap: () => openRoutine(r.id),
              onLongPress: () => openRoutine(r.id),
              onChanged: () {
                if (mounted) setState(() {});
              },
              onEditSchedule: () => openRoutine(r.id),
            ),
          ),
        ],
      ],
    );
  }

  // Field path above a plate: linkText(root)/linkText(branch)/... The
  // tap switches the active field and lands on the routine tab.
  Widget _fieldPathRow(
    Routine r,
    I18n i18n,
    OperationalLayer bort,
    double fontSize,
  ) {
    if (r.fieldParents.isEmpty) return const SizedBox.shrink();
    final nodes = ref.read(fieldLayerProvider).nodes;
    final chain = <({int id, String name})>[];
    final visited = <int>{};
    int? current = r.fieldParents.first;
    while (current != null && visited.add(current)) {
      final node = nodes[current];
      if (node == null) break;
      chain.add((id: node.id, name: node.name.isEmpty ? '—' : node.name));
      current = node.parents.isEmpty ? null : node.parents.first;
    }
    if (chain.isEmpty) return const SizedBox.shrink();
    final ordered = chain.reversed.toList();

    void openField(int id) {
      ref.read(fieldLayerProvider).setActiveField(id);
      ref.read(selectedTabProvider.notifier).select(0);
      Navigator.of(context).popUntil((route) => route.isFirst);
    }

    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 2),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (var i = 0; i < ordered.length; i++) ...[
            if (i > 0)
              Text(
                '/',
                style: TextStyle(color: bort.mid, fontSize: fontSize),
              ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => openField(ordered[i].id),
              child: Text(
                ordered[i].name,
                style: TextStyle(color: bort.fgsignal, fontSize: fontSize),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // The number row: a centered horizontal mosaic of category marks
  // followed by flag marks with counts. No labels; a mark or a flag
  // without routines is not shown. Tapping a mark opens the routine
  // list of its category; tapping a flag opens the flagged routines.
  Widget _legend(
    double side,
    OperationalLayer bort,
    I18n i18n, {
    required List<Routine> allRoutines,
    required List<Routine> scheduled,
    required List<Routine> unfinished,
    required List<Routine> completed,
  }) {
    final color = bort.mid;
    final markStroke = side * 0.04;
    final fontSize = BortMetrics.of(context).textSize(BortTextRole.base);
    final tile = side * 0.7;

    Widget counter({
      required Widget glyph,
      required int count,
      required VoidCallback onTap,
      required Color tint,
    }) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: tile,
          height: tile,
          child: Stack(
            alignment: Alignment.center,
            children: [
              glyph,
              Text(
                '$count',
                style: TextStyle(
                  color: tint,
                  fontSize: fontSize,
                  height: 1.0,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final marks = <Widget>[];
    if (scheduled.isNotEmpty) {
      marks.add(
        counter(
          glyph: Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: color, width: markStroke),
                borderRadius: BorderRadius.circular(side * 0.05),
              ),
            ),
          ),
          count: scheduled.length,
          tint: color,
          onTap: () => _showLegendSheet(scheduled),
        ),
      );
    }
    if (unfinished.isNotEmpty) {
      marks.add(
        counter(
          glyph: Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: color, width: markStroke),
              ),
            ),
          ),
          count: unfinished.length,
          tint: color,
          onTap: () => _showLegendSheet(unfinished),
        ),
      );
    }
    if (completed.isNotEmpty) {
      marks.add(
        counter(
          glyph: Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              margin: EdgeInsets.only(bottom: tile * 0.12),
              height: markStroke,
              width: tile * 0.6,
              color: color,
            ),
          ),
          count: completed.length,
          tint: color,
          onTap: () => _showLegendSheet(completed),
        ),
      );
    }

    // Flags: one counter per flag bit present on any routine in the
    // month, ordered as in kFlagBits.
    final flags = <Widget>[];
    for (var i = 0; i < kFlagBits.length; i++) {
      final bit = kFlagBits[i];
      final flagged = [
        for (final r in allRoutines)
          if ((r.flags & bit) != 0) r,
      ];
      if (flagged.isEmpty) continue;
      flags.add(
        counter(
          glyph: Icon(kFlagIcons[i], color: bort.fgsignal, size: tile * 0.5),
          count: flagged.length,
          tint: bort.fgsignal,
          onTap: () => _showFlaggedSheet(bit, allRoutines),
        ),
      );
    }

    if (marks.isEmpty && flags.isEmpty) return const SizedBox.shrink();

    return PultMosaic(
      tileSize: tile,
      spacing: side * 0.25,
      axis: PultMosaicAxis.row,
      children: [...marks, ...flags],
    );
  }

  Widget _cell(
    DateTime month,
    int day,
    List<Routine> routines,
    double side,
    OperationalLayer bort, {
    required bool isToday,
    required bool repeatTick,
  }) {
    final m = _marksOf(month, day, routines);

    final numberColor = m.anySignal ? bort.fgsignal : bort.mid;
    final scheduledColor = m.scheduledSignal ? bort.fgsignal : bort.mid;
    final unfinishedColor = m.unfinishedSignal ? bort.fgsignal : bort.mid;

    final TextStyle style = TextStyle(
      color: numberColor,
      fontSize: BortMetrics.of(context).textSize(BortTextRole.header),
      height: 1.0,
      decoration: m.completed ? TextDecoration.underline : TextDecoration.none,
      decorationColor: bort.mid,
    );

    final boxSide = side * 0.9;
    final circleSide = boxSide;
    final markStroke = side * 0.04;

    final layers = <Widget>[];

    if (isToday) {
      layers.add(
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: bort.bgsignal,
              borderRadius: BorderRadius.circular(side * 0.12),
            ),
          ),
        ),
      );
    }

    if (m.scheduled) {
      layers.add(
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: scheduledColor, width: markStroke),
              borderRadius: BorderRadius.circular(side * 0.05),
            ),
          ),
        ),
      );
    }
    if (repeatTick) {
      // Four corner brackets ("cover") around the scheduled square:
      // a contour hugging the square, with thickened corners. One
      // CustomPaint draws all four.
      layers.add(
        Positioned.fill(
          child: CustomPaint(
            painter: _RepeatCornersPainter(
              color: bort.fgsignal,
              stroke: markStroke * 2,
              arm: boxSide * 0.24,
            ),
          ),
        ),
      );
    }
    if (m.unfinished) {
      layers.add(
        Center(
          child: SizedBox(
            width: circleSide,
            height: circleSide,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: unfinishedColor, width: markStroke),
              ),
            ),
          ),
        ),
      );
    }
    layers.add(Text('$day', style: style));

    return GestureDetector(
      onTap: routines.isEmpty ? null : () => _openDay(routines),
      onLongPress: () => _createOnDay(month, day),
      child: Center(
        child: SizedBox(
          width: boxSide,
          height: boxSide,
          child: Stack(alignment: Alignment.center, children: layers),
        ),
      ),
    );
  }

  // (the corner brackets are painted by _RepeatCornersPainter below)

  void _openDay(List<Routine> routines) {
    final bort = ref.read(operationalLayerProvider);
    final openRoutine = appActionsOf(context).openRoutine;
    showPultSheet(
      context: context,
      subs: [
        for (final r in routines)
          PultSpec(
            id: 'r_${r.id}',
            icon: _statusIcon(r),
            label: r.name.isEmpty ? '—' : r.name,
            selected: r.flags != 0,
            onTap: () => openRoutine(r.id),
          ),
      ],
      fg: bort.fg,
      bg: bort.bg,
      signal: bort.fgsignal,
      side: PultScope.of(context).smallSide,
      leftHanded: bort.leftHanded,
    );
  }

  Future<void> _createOnDay(DateTime month, int day) async {
    final routineLayer = ref.read(routineLayerProvider);
    final journal = ref.read(journalLayerProvider);
    final openRoutine = appActionsOf(context).openRoutine;
    final r = await routineLayer.createRoutine(journal);
    final dt = DateTime(month.year, month.month, day);

    final scheduledAt = DateTime(
      dt.year,
      dt.month,
      dt.day,
      kDefaultScheduleHour,
      kDefaultScheduleMinute,
    );

    await routineLayer.setSchedule(
      journal,
      r.id,
      scheduledAt.millisecondsSinceEpoch ~/ 1000,
    );
    if (!mounted) return;
    await openRoutine(r.id, autofocusName: true);
  }

  IconData _statusIcon(Routine r) {
    if (r.completed) return Icons.check;
    if (r.scheduledAt != null) return Icons.crop_square;
    return Icons.circle_outlined;
  }
}

enum _Mark { none, scheduled, unfinished, completed }

/// Paints the four corner brackets ("cover") of a repeating routine's
/// scheduled day: an L-shaped stroke at each corner of the square,
/// hugging it without a gap.
class _RepeatCornersPainter extends CustomPainter {
  final Color color;
  final double stroke;
  final double arm;

  const _RepeatCornersPainter({
    required this.color,
    required this.stroke,
    required this.arm,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.square
      ..style = PaintingStyle.stroke;

    final w = size.width;
    final h = size.height;
    final a = arm;

    // Top-left.
    canvas.drawPath(
      Path()
        ..moveTo(0, a)
        ..lineTo(0, 0)
        ..lineTo(a, 0),
      paint,
    );
    // Top-right.
    canvas.drawPath(
      Path()
        ..moveTo(w - a, 0)
        ..lineTo(w, 0)
        ..lineTo(w, a),
      paint,
    );
    // Bottom-left.
    canvas.drawPath(
      Path()
        ..moveTo(0, h - a)
        ..lineTo(0, h)
        ..lineTo(a, h),
      paint,
    );
    // Bottom-right.
    canvas.drawPath(
      Path()
        ..moveTo(w - a, h)
        ..lineTo(w, h)
        ..lineTo(w, h - a),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _RepeatCornersPainter old) =>
      old.color != color || old.stroke != stroke || old.arm != arm;
}