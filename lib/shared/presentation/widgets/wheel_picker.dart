// Date/time picker reused by routine timers and operational settings.

import 'package:polyrutina/core/localization/providers.dart';
import 'package:polyrutina/core/localization/i18n.dart';
import 'package:polyrutina/features/settings/application/providers.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cupertino_ui/cupertino_ui.dart';

import 'package:polyrutina/features/settings/domain/bort_time.dart';
import 'package:polyrutina/shared/presentation/bort_metrics.dart';
import 'package:polyrutina/shared/presentation/control_row.dart';
import 'package:polyrutina/shared/presentation/widgets/dialog_frame.dart';
import 'package:polyrutina/shared/presentation/widgets/link_text.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';

double _availableDialogContentWidth(BuildContext context, BortMetrics metrics) {
  final frameSpace = metrics.unit(1.2) + metrics.framePadding + metrics.stroke;
  return (MediaQuery.sizeOf(context).width - frameSpace * 2)
      .clamp(0.0, double.infinity)
      .toDouble();
}

// The height the dialog's content can occupy before it overflows the
// screen: screen minus keyboard, minus the root pult reserve the
// DialogFrame sits below, minus the frame's own padding, then capped
// at 0.9 the way DialogFrame caps its body.
double _availableDialogContentHeight(
  BuildContext context,
  BortMetrics metrics,
) {
  final size = MediaQuery.sizeOf(context);
  final insets = MediaQuery.viewInsetsOf(context);
  final reserve = ControlRow.reserve(PultScope.of(context).smallSide);
  final frameSpace = metrics.framePadding * 2 + metrics.stroke * 2;
  final available = size.height - insets.bottom - reserve - frameSpace;
  return (available * 0.9).clamp(0.0, double.infinity).toDouble();
}

// Widest month name in the current language at the caption size, with
// parentheses. Pinning the middle label to this width keeps the pults
// on either side from shifting when the month changes — the same rule
// the calendar tab follows.
double _measureMonthLabelWidth(BuildContext context, I18n i18n) {
  final metrics = BortMetrics.of(context, compact: true);
  final style = TextStyle(
    color: metrics.bort.mid,
    fontSize: metrics.textSize(BortTextRole.caption),
  );
  var widest = 0.0;
  for (var m = 1; m <= 12; m++) {
    final painter = TextPainter(
      text: TextSpan(
        text: '(${i18n.t('month.$m').toLowerCase()})',
        style: style,
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    if (painter.width > widest) widest = painter.width;
  }
  return widest;
}

class WheelValuePicker extends StatelessWidget {
  final List<WheelColumn> columns;
  final double side;

  const WheelValuePicker({
    super.key,
    required this.columns,
    required this.side,
  });

  @override
  Widget build(BuildContext context) {
    final bort = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(operationalLayerProvider);
    final metrics = BortMetrics.of(context);
    final columnHeight = side * BortMetrics.wheelHeightFactor;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < columns.length; i++) ...[
          SizedBox(
            width: side,
            child: _WheelColumn(column: columns[i], side: side),
          ),
          if (columns[i].separator.isNotEmpty)
            SizedBox(
              height: columnHeight,
              child: Align(
                alignment: const Alignment(0, 0.22),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: side * 0.08),
                  child: Text(
                    columns[i].separator,
                    style: TextStyle(
                      color: bort.fg,
                      fontSize: metrics.textSize(BortTextRole.base),
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }

  static Future<int?> showDurationWheelPicker(
    BuildContext context, {
    required int initialSeconds,
    int? maxSeconds,
    bool showDays = false,
    String? title,
  }) {
    final requestedSide = PultScope.of(context).smallSide;
    final metrics = BortMetrics.of(context, compact: true);
    final i18n = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(i18nProvider)!;
    final ceiling = showDays ? 86399999 : 86399;
    final requested = maxSeconds ?? ceiling;
    final cappedMax = requested.clamp(0, ceiling).toInt();
    final clampedSeconds = initialSeconds.clamp(0, cappedMax).toInt();

    var days = showDays ? clampedSeconds ~/ 86400 : 0;
    var hours = (clampedSeconds % 86400) ~/ 3600;
    var minutes = (clampedSeconds % 3600) ~/ 60;
    var seconds = clampedSeconds % 60;
    final hoursMax = showDays ? (cappedMax % 86400) ~/ 3600 : cappedMax ~/ 3600;

    return showDialog<int>(
      context: context,
      barrierColor: Colors.transparent,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) {
          int currentTotal() =>
              (days * 86400 + hours * 3600 + minutes * 60 + seconds).clamp(
                0,
                cappedMax,
              );

          final columns = <WheelColumn>[
            if (showDays)
              WheelColumn(
                label: i18n.t('notice.days'),
                separator: '\u00A0',
                value: days,
                itemCount: 1000,
                onChanged: (value) => setState(() => days = value),
              ),
            WheelColumn(
              label: i18n.t('notice.hours'),
              separator: '\u00A0',
              value: hours,
              itemCount: hoursMax + 1,
              onChanged: (value) => setState(() => hours = value),
              formatter: (value) => value.toString().padLeft(2, '0'),
            ),
            WheelColumn(
              label: i18n.t('notice.minutes'),
              separator: ':',
              value: minutes,
              itemCount: 60,
              onChanged: (value) => setState(() => minutes = value),
              formatter: (value) => value.toString().padLeft(2, '0'),
            ),
            WheelColumn(
              label: i18n.t('notice.seconds'),
              separator: '',
              value: seconds,
              itemCount: 60,
              onChanged: (value) => setState(() => seconds = value),
              formatter: (value) => value.toString().padLeft(2, '0'),
            ),
          ];
          final separatorCount = columns
              .where((column) => column.separator.isNotEmpty)
              .length;
          final widthFactor = columns.length + separatorCount * 0.8;
          final side = requestedSide
              .clamp(
                0.0,
                _availableDialogContentWidth(context, metrics) / widthFactor,
              )
              .toDouble();

          return _WheelPickerDialog(
            title: title,
            side: side,
            content: SizedBox(
              width: side * widthFactor,
              height: side * BortMetrics.wheelHeightFactor,
              child: WheelValuePicker(columns: columns, side: side),
            ),
            onReset: () => setState(() {
              days = 0;
              hours = 0;
              minutes = 0;
              seconds = 0;
            }),
            onConfirm: () => Navigator.of(dialogContext).pop(currentTotal()),
            onCancel: () => Navigator.of(dialogContext).pop(),
            shortcuts: {
              const SingleActivator(LogicalKeyboardKey.escape): () =>
                  Navigator.of(dialogContext).pop(),
              const SingleActivator(LogicalKeyboardKey.enter): () =>
                  Navigator.of(dialogContext).pop(currentTotal()),
              const SingleActivator(LogicalKeyboardKey.numpadEnter): () =>
                  Navigator.of(dialogContext).pop(currentTotal()),
            },
          );
        },
      ),
    );
  }

  static Future<DateTime?> showDateWheelPicker(
    BuildContext context,
    DateTime initial, {
    bool withTime = true,
    String? title,
  }) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final i18n = container.read(i18nProvider)!;
    final metrics = BortMetrics.of(context, compact: true);
    // The side is capped by both axes: horizontally by seven cells at
    // 0.9 side each, vertically by the header, the six-row grid, the
    // time wheel and the reset pult. A large pult side on a short
    // screen used to overflow the dialog past the buttons.
    final availableW = _availableDialogContentWidth(context, metrics);
    final availableH = _availableDialogContentHeight(context, metrics);
    // Approximate per-side vertical demand: header 1.0, gap 0.3, grid
    // 5.4, gap 0.5 (with time), wheel 2.8, gap 0.3, pult 1.0 — about
    // 11.3 with time and 8.0 without. A small margin covers rounding.
    final verticalDemand = withTime ? 11.5 : 8.2;
    final sideFromW = availableW / 4.9;
    final sideFromH = availableH / verticalDemand;
    final ceiling = sideFromW < sideFromH ? sideFromW : sideFromH;
    final side = metrics.side.clamp(0.0, ceiling).toDouble();
    final cellSize = side * 0.9;
    final gridW = cellSize * 7;
    final gridH = cellSize * 6;
    final monthLabelWidth = _measureMonthLabelWidth(context, i18n);

    DateTime viewing = DateTime(initial.year, initial.month, 1);

    String two(int n) => n.toString().padLeft(2, '0');

    final hasTime =
        initial.hour != 0 || initial.minute != 0 || initial.second != 0;
    var selectedDay = initial.day;
    var selectedMonth = initial.month;
    var selectedYear = initial.year;
    var hour = hasTime ? initial.hour : kDefaultScheduleHour;
    var minute = hasTime ? initial.minute : kDefaultScheduleMinute;
    var second = hasTime ? initial.second : 0;

    try {
      final picked = await showDialog<DateTime>(
        context: context,
        barrierColor: Colors.transparent,
        builder: (ctx) => StatefulBuilder(
          builder: (context, setState) {
            final bort = container.read(operationalLayerProvider);
            final firstWeekday = viewing.weekday;
            final daysInMonth = DateTime(
              viewing.year,
              viewing.month + 1,
              0,
            ).day;
            final now = DateTime.now();
            final isViewingNow =
                now.year == viewing.year && now.month == viewing.month;
            final todayNum = isViewingNow ? now.day : null;
            final isViewingSelected =
                viewing.year == selectedYear && viewing.month == selectedMonth;

            // Grid mirrors the calendar tab: cells one-pult wide, day
            // number in the header role, today tinted with the soft
            // signal, selected day filled with the strong signal.
            final grid = <Widget>[];
            for (var i = 0; i < 42; i++) {
              final dayNum = i - (firstWeekday - 1) + 1;
              if (dayNum < 1 || dayNum > daysInMonth) {
                grid.add(const SizedBox.shrink());
                continue;
              }
              final isSelected = isViewingSelected && dayNum == selectedDay;
              final isToday = todayNum == dayNum;
              grid.add(
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() {
                    selectedDay = dayNum;
                    selectedMonth = viewing.month;
                    selectedYear = viewing.year;
                  }),
                  child: Center(
                    child: SizedBox(
                      width: cellSize,
                      height: cellSize,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          if (isToday && !isSelected)
                            Positioned.fill(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: bort.bgsignal,
                                  borderRadius: BorderRadius.circular(
                                    side * 0.12,
                                  ),
                                ),
                              ),
                            ),
                          if (isSelected)
                            Positioned.fill(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: bort.fgsignal,
                                  borderRadius: BorderRadius.circular(
                                    side * 0.12,
                                  ),
                                ),
                              ),
                            ),
                          Text(
                            '$dayNum',
                            style: TextStyle(
                              color: isSelected ? bort.bgsignal : bort.fg,
                              fontSize: metrics.textSize(BortTextRole.header),
                              height: 1.0,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }

            final timeColumns = <WheelColumn>[
              WheelColumn(
                label: i18n.t('notice.hours'),
                separator: ':',
                value: hour,
                itemCount: 24,
                onChanged: (v) => setState(() => hour = v),
                formatter: two,
                textRole: BortTextRole.header,
              ),
              WheelColumn(
                label: i18n.t('notice.minutes'),
                separator: ':',
                value: minute,
                itemCount: 60,
                onChanged: (v) => setState(() => minute = v),
                formatter: two,
                textRole: BortTextRole.header,
              ),
              WheelColumn(
                label: i18n.t('notice.seconds'),
                separator: '',
                value: second,
                itemCount: 60,
                onChanged: (v) => setState(() => second = v),
                formatter: two,
                textRole: BortTextRole.header,
              ),
            ];

            return _WheelPickerDialog(
              title: title,
              side: side,
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Header mirrors the calendar tab: side pults, year and
                  // month number at header size, month name at caption
                  // size in lowercase, label pinned to the widest name.
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Pult(
                        spec: PultSpec(
                          id: 'date_prev',
                          icon: Directionality.of(context) == TextDirection.rtl
                              ? Icons.chevron_right
                              : Icons.chevron_left,
                          onTap: () => setState(() {
                            viewing = DateTime(
                              viewing.year,
                              viewing.month - 1,
                              1,
                            );
                          }),
                        ),
                        fg: bort.fg,
                        bg: bort.bg,
                        signal: bort.fgsignal,
                        overrideSize: side,
                      ),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${viewing.year}.${two(viewing.month)}',
                              style: TextStyle(
                                color: bort.fg,
                                fontSize: metrics.textSize(BortTextRole.header),
                                height: 1.0,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                            ),
                            SizedBox(
                              width: monthLabelWidth,
                              child: Text(
                                '(${i18n.t('month.${viewing.month}').toLowerCase()})',
                                style: TextStyle(
                                  color: bort.mid,
                                  fontSize: metrics.textSize(
                                    BortTextRole.caption,
                                  ),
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
                      Pult(
                        spec: PultSpec(
                          id: 'date_next',
                          icon: Directionality.of(context) == TextDirection.rtl
                              ? Icons.chevron_left
                              : Icons.chevron_right,
                          onTap: () => setState(() {
                            viewing = DateTime(
                              viewing.year,
                              viewing.month + 1,
                              1,
                            );
                          }),
                        ),
                        fg: bort.fg,
                        bg: bort.bg,
                        signal: bort.fgsignal,
                        overrideSize: side,
                      ),
                    ],
                  ),
                  SizedBox(height: side * 0.3),
                  // Smooth month switching: swipe shifts the visible
                  // month; the switch slides and fades in place.
                  GestureDetector(
                    onHorizontalDragEnd: (details) {
                      if (details.primaryVelocity == null) return;
                      if (details.primaryVelocity! > 200) {
                        setState(() {
                          viewing = DateTime(
                            viewing.year,
                            viewing.month - 1,
                            1,
                          );
                        });
                      } else if (details.primaryVelocity! < -200) {
                        setState(() {
                          viewing = DateTime(
                            viewing.year,
                            viewing.month + 1,
                            1,
                          );
                        });
                      }
                    },
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 180),
                      transitionBuilder: (child, animation) {
                        final slide =
                            Tween<Offset>(
                              begin: const Offset(0.15, 0),
                              end: Offset.zero,
                            ).animate(
                              CurvedAnimation(
                                parent: animation,
                                curve: Curves.easeOut,
                              ),
                            );
                        return FadeTransition(
                          opacity: animation,
                          child: SlideTransition(position: slide, child: child),
                        );
                      },
                      child: SizedBox(
                        key: ValueKey('${viewing.year}-${viewing.month}'),
                        width: gridW,
                        height: gridH,
                        child: GridView.count(
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisCount: 7,
                          childAspectRatio: 1,
                          children: grid,
                        ),
                      ),
                    ),
                  ),
                  if (withTime) ...[
                    SizedBox(height: side * 0.5),
                    SizedBox(
                      height: side * BortMetrics.wheelHeightFactor,
                      child: WheelValuePicker(columns: timeColumns, side: side),
                    ),
                  ],
                ],
              ),
              onReset: () {
                final today = DateTime.now();
                setState(() {
                  selectedDay = today.day;
                  selectedMonth = today.month;
                  selectedYear = today.year;
                  viewing = DateTime(today.year, today.month, 1);
                  hour = today.hour;
                  minute = today.minute;
                  second = today.second;
                });
              },
              onConfirm: () => Navigator.of(ctx).pop(
                DateTime(
                  selectedYear,
                  selectedMonth,
                  selectedDay
                      .clamp(
                        1,
                        DateTime(selectedYear, selectedMonth + 1, 0).day,
                      )
                      .toInt(),
                  hour,
                  minute,
                  second,
                ),
              ),
              onCancel: () => Navigator.of(ctx).pop(),
            );
          },
        ),
      );
      return picked;
    } catch (_) {
      return null;
    }
  }
}

class _WheelPickerDialog extends StatelessWidget {
  final String? title;
  final double side;
  final Widget content;
  final VoidCallback onReset;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;
  final Map<ShortcutActivator, VoidCallback>? shortcuts;

  const _WheelPickerDialog({
    required this.side,
    required this.content,
    required this.onReset,
    required this.onConfirm,
    required this.onCancel,
    this.title,
    this.shortcuts,
  });

  @override
  Widget build(BuildContext context) {
    final bort = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(operationalLayerProvider);
    final metrics = BortMetrics.of(context, compact: true);
    final maxWidth = (MediaQuery.sizeOf(context).width - metrics.unit(1.2) * 2)
        .clamp(0.0, double.infinity)
        .toDouble();

    Widget child = DialogFrame(
      onDismiss: onCancel,
      maxWidth: maxWidth,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null) ...[
            Text(
              title!,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: bort.fgsignal,
                fontSize: metrics.textSize(BortTextRole.base),
                decoration: TextDecoration.none,
              ),
            ),
            SizedBox(height: side * 0.35),
          ],
          content,
          SizedBox(height: side * 0.3),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Pult(
                spec: PultSpec(
                  id: 'wheel_reset',
                  icon: Icons.replay,
                  confirm: true,
                  onTap: onReset,
                ),
                fg: bort.fg,
                bg: bort.bg,
                signal: bort.fgsignal,
                overrideSize: side,
              ),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerEnd,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      LinkText(
                        text: ProviderScope.containerOf(
                          context,
                          listen: false,
                        ).read(i18nProvider)!.t('common.cancel'),
                        fontSize: metrics.actionFontSize,
                        padding: metrics.actionPadding,
                        onTap: onCancel,
                      ),
                      LinkText(
                        text: ProviderScope.containerOf(
                          context,
                          listen: false,
                        ).read(i18nProvider)!.t('common.ok'),
                        fontSize: metrics.actionFontSize,
                        padding: metrics.actionPadding,
                        onTap: onConfirm,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    if (shortcuts != null) {
      child = Focus(
        autofocus: true,
        child: CallbackShortcuts(bindings: shortcuts!, child: child),
      );
    }

    return child;
  }
}

class WheelColumn {
  final String label;
  final String separator;
  final int value;
  final int itemCount;
  final ValueChanged<int> onChanged;
  final String Function(int)? formatter;
  final BortTextRole textRole;

  const WheelColumn({
    required this.label,
    this.separator = '',
    required this.value,
    required this.itemCount,
    required this.onChanged,
    this.formatter,
    this.textRole = BortTextRole.header,
  });
}

class _WheelColumn extends StatefulWidget {
  final WheelColumn column;
  final double side;

  const _WheelColumn({required this.column, required this.side});

  @override
  State<_WheelColumn> createState() => _WheelColumnState();
}

class _WheelColumnState extends State<_WheelColumn> {
  static const int _loopBase = 1000;

  late final FixedExtentScrollController _controller;
  late int _selectedValue;
  int _lastAcceptedIndex = 0;
  int _userPointerCount = 0;

  int get _loopOffset => _loopBase * widget.column.itemCount;

  int get _boundedValue =>
      widget.column.value.clamp(0, widget.column.itemCount - 1).toInt();

  int get _centeredItem => _loopOffset + _boundedValue;

  @override
  void initState() {
    super.initState();
    _selectedValue = _boundedValue;
    _lastAcceptedIndex = _centeredItem;
    _controller = FixedExtentScrollController(initialItem: _centeredItem);
  }

  @override
  void didUpdateWidget(covariant _WheelColumn oldWidget) {
    super.didUpdateWidget(oldWidget);
    final value = _boundedValue;
    if (value != _selectedValue) {
      _selectedValue = value;
      _lastAcceptedIndex = _centeredItem;
      _controller.jumpToItem(_centeredItem);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bort = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(operationalLayerProvider);
    final column = widget.column;
    final side = widget.side;
    final linkSize = BortMetrics.of(context).textSize(column.textRole);
    const itemExtentFactor = 0.65;
    final itemExtent = side * itemExtentFactor;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: side * BortMetrics.wheelLabelHeightFactor,
          child: Center(
            child: Text(
              column.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: bort.mid,
                fontSize: BortMetrics.of(
                  context,
                  compact: true,
                ).textSize(BortTextRole.caption),
                height: 1.0,
                decoration: TextDecoration.none,
              ),
            ),
          ),
        ),
        SizedBox(height: side * BortMetrics.wheelLabelGapFactor),
        SizedBox(
          width: side,
          height: side * BortMetrics.wheelViewportHeightFactor,
          child: Listener(
            onPointerDown: (_) => _userPointerCount++,
            onPointerUp: (_) => _userPointerCount = 0,
            onPointerCancel: (_) => _userPointerCount = 0,
            child: CupertinoPicker.builder(
              scrollController: _controller,
              itemExtent: itemExtent,
              useMagnifier: true,
              magnification: 1.1,
              diameterRatio: 1.5,
              squeeze: 1.05,
              selectionOverlay: const SizedBox.shrink(),
              childCount: null,
              onSelectedItemChanged: (value) {
                final delta = value - _lastAcceptedIndex;
                final isWheel = _userPointerCount == 0;
                if (isWheel && delta.abs() > 1) {
                  _controller.jumpToItem(_lastAcceptedIndex + delta.sign);
                  return;
                }
                _lastAcceptedIndex = value;
                final normalized = value % column.itemCount;
                if (normalized != _selectedValue) {
                  setState(() => _selectedValue = normalized);
                  column.onChanged(normalized);
                }
              },
              itemBuilder: (context, i) {
                final value = i % column.itemCount;
                final isSelected = value == _selectedValue;
                final label = column.formatter?.call(value) ?? value.toString();
                if (!isSelected) {
                  return Container(
                    alignment: Alignment.center,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        style: TextStyle(
                          color: bort.fg,
                          fontSize: linkSize,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                  );
                }
                return Center(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: bort.fg,
                      borderRadius: BorderRadius.circular(linkSize * 0.22),
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: linkSize * 0.3,
                        vertical: linkSize * 0.15,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          style: TextStyle(
                            color: bort.bg,
                            fontSize: linkSize,
                            height: 1.0,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
