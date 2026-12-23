// Unified log viewer for a routine's slot timings and for the shift
// and bort series. Two columns: time on the right, name on the left.
// The same widget exports its content (share or save) for every source.

import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import 'package:polyrutina/core/localization/i18n.dart';
import 'package:polyrutina/core/localization/providers.dart';
import 'package:polyrutina/features/routines/domain/routine.dart';
import 'package:polyrutina/features/settings/application/operational_layer.dart';
import 'package:polyrutina/features/settings/application/providers.dart';
import 'package:polyrutina/shared/application/downloads.dart';
import 'package:polyrutina/shared/application/format.dart';
import 'package:polyrutina/shared/application/provider_read.dart';
import 'package:polyrutina/shared/presentation/bort_metrics.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';
import 'package:polyrutina/shared/presentation/widgets/dialog_frame.dart';
import 'package:polyrutina/shared/presentation/widgets/link_text.dart';
import 'package:polyrutina/shared/presentation/widgets/notice_dialog.dart';

/// One row of the unified log: a time label (right-aligned) and a
/// descriptive name (left-aligned). The report text mirrors the row
/// layout, so share and save yield the same content the user sees.
class TimeLogRow {
  final String time;
  final String title;

  const TimeLogRow({required this.time, required this.title});
}

/// Opens the log of a routine: the collapsed start/stop intervals of
/// its slots, as stored in the routine body. No month navigation: a
/// routine's log is one continuous history.
Future<void> showRoutineLog(
  BuildContext context, {
  required Routine routine,
}) async {
  final i18n = readProvider(context, i18nProvider)!;
  final rows = _routineRows(routine, i18n);
  final title = routine.name.isEmpty ? i18n.t('routine.no_name') : routine.name;
  await showDialog<void>(
    context: context,
    barrierColor: Colors.transparent,
    builder: (_) => _TimeLogDialog(
      title: title,
      subtitle: i18n.t('routine.summary'),
      year: null,
      month: null,
      rows: rows,
      reportName: 'polyrutina_log_${routine.id}',
    ),
  );
}

/// Opens the log of a series (shift or bort): the per-day totals of
/// the selected month. Month navigation matches the calendar and the
/// wheel picker.
Future<void> showSeriesLog(BuildContext context, {required String kind}) async {
  final now = DateTime.now();
  await showDialog<void>(
    context: context,
    barrierColor: Colors.transparent,
    builder: (_) => _SeriesLogDialog(
      seriesKey: kind,
      initialYear: now.year,
      initialMonth: now.month,
    ),
  );
}

// Build the routine rows from the collapsed log: one row per slot
// "session" (a run of consecutive log entries of the same slot).
// The slot name is shown once, at the first row of the session; the
// following entries of the same slot drop the name. Each entry carries
// its interval and duration.
List<TimeLogRow> _routineRows(Routine routine, I18n i18n) {
  final rows = <TimeLogRow>[];
  final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  final sorted = List<RoutineLogEntry>.from(routine.log)
    ..sort((a, b) => a.start.compareTo(b.start));
  String? prevKind;
  for (final e in sorted) {
    final startStr = _fmtClock(e.start);
    final endStr = e.end == null ? '…' : _fmtClock(e.end!);
    final durStr = _fmtDuration(
      e.end == null ? (now > e.start ? now - e.start : 0) : (e.end! - e.start),
    );
    final showName = e.kind != prevKind;
    prevKind = e.kind;
    rows.add(
      TimeLogRow(
        time: '$startStr → $endStr',
        title: showName
            ? '${i18n.t('routine.block.${e.kind}')} · $durStr'
            : '· $durStr',
      ),
    );
  }
  return rows;
}

String _fmtClock(int unixSec) {
  final d = DateTime.fromMillisecondsSinceEpoch(unixSec * 1000);
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.hour)}:${two(d.minute)}:${two(d.second)}';
}

String _fmtDuration(int seconds) {
  if (seconds < 0) seconds = 0;
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  final s = seconds % 60;
  String two(int n) => n.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
}

class _SeriesLogDialog extends StatelessWidget {
  final String seriesKey;
  final int initialYear;
  final int initialMonth;

  const _SeriesLogDialog({
    required this.seriesKey,
    required this.initialYear,
    required this.initialMonth,
  });

  @override
  Widget build(BuildContext context) {
    final i18n = readProvider(context, i18nProvider)!;
    final bort = readProvider(context, operationalLayerProvider);
    final rows = _seriesRows(bort, i18n, seriesKey, initialYear, initialMonth);
    final title = seriesKey == 'shift'
        ? i18n.t('bort.shift')
        : i18n.t('bort.bort');
    return _TimeLogDialog(
      title: title,
      subtitle: null,
      year: initialYear,
      month: initialMonth,
      rows: rows,
      reportName:
          'polyrutina_${seriesKey}_${initialYear}_${initialMonth.toString().padLeft(2, '0')}',
      seriesKey: seriesKey,
    );
  }
}

// The per-day rows for shift/bort: "dd.MM (weekday)" on the right,
// the series name with the total on the left. Days with zero total
// are skipped so the list stays readable. The month name is spelled
// out (same source as the calendar), not a number.
List<TimeLogRow> _seriesRows(
  OperationalLayer bort,
  I18n i18n,
  String kind,
  int year,
  int month,
) {
  final series = bort.series[kind];
  if (series == null) return const [];
  final days = series.daysFor(0, year, month);
  final keys = days.keys.toList()..sort();
  final out = <TimeLogRow>[];
  // Total first: the series sum over the month.
  var total = 0;
  for (final d in keys) {
    total += days[d] ?? 0;
  }
  if (total > 0) {
    out.add(
      TimeLogRow(
        time: 'Σ',
        title:
            '${i18n.t(kind == 'shift' ? 'bort.shift' : 'bort.bort')}'
            ' · ${fmtTime(total, i18n.t)}',
      ),
    );
  }
  for (final d in keys) {
    final sec = days[d]!;
    if (sec <= 0) continue;
    final dt = DateTime(year, month, d);
    final wd = i18n.t(weekdayKey(dt.weekday));
    String two(int n) => n.toString().padLeft(2, '0');
    out.add(
      TimeLogRow(
        time: '${two(d)}.${two(month)}.$wd',
        title:
            '${i18n.t(kind == 'shift' ? 'bort.shift' : 'bort.bort')}'
            ' · ${fmtTime(sec, i18n.t)}',
      ),
    );
  }
  return out;
}

class _TimeLogDialog extends StatefulWidget {
  final String title;
  final String? subtitle;
  // Month navigation: present only for series logs.
  final int? year;
  final int? month;
  final String seriesKey;
  final List<TimeLogRow> rows;
  final String reportName;

  const _TimeLogDialog({
    required this.title,
    required this.subtitle,
    required this.year,
    required this.month,
    required this.rows,
    required this.reportName,
    this.seriesKey = '',
  });

  @override
  State<_TimeLogDialog> createState() => _TimeLogDialogState();
}

class _TimeLogDialogState extends State<_TimeLogDialog> {
  late int _year;
  late int _month;

  @override
  void initState() {
    super.initState();
    _year = widget.year ?? DateTime.now().year;
    _month = widget.month ?? DateTime.now().month;
  }

  bool get _hasMonth => widget.year != null && widget.month != null;

  void _step(int delta) {
    var y = _year;
    var m = _month + delta;
    while (m < 1) {
      m += 12;
      y--;
    }
    while (m > 12) {
      m -= 12;
      y++;
    }
    setState(() {
      _year = y;
      _month = m;
    });
  }

  // Month title: year and the spelled-out month name (localized), same
  // as the calendar.
  String _monthTitle(I18n i18n) =>
      '$_year ${i18n.t('month.$_month').toLowerCase()}';

  List<TimeLogRow> get _rows {
    if (!_hasMonth) return widget.rows;
    final bort = readProvider(context, operationalLayerProvider);
    final i18n = readProvider(context, i18nProvider)!;
    return _seriesRows(bort, i18n, widget.seriesKey, _year, _month);
  }

  String _report(I18n i18n) {
    final buf = StringBuffer();
    buf.writeln(widget.title);
    if (_hasMonth) buf.writeln(_monthTitle(i18n));
    buf.writeln();
    for (final row in _rows) {
      buf.writeln('${row.time} : ${row.title}');
    }
    return buf.toString();
  }

  Future<void> _share(I18n i18n) async {
    try {
      await Share.share(_report(i18n), subject: widget.reportName);
    } catch (_) {}
  }

  Future<void> _save(I18n i18n) async {
    try {
      final name = '${widget.reportName}_$_monthTitle(i18n).txt';
      await saveTextToDownloads(name, _report(i18n));
      if (mounted) {
        await showNotice(context, title: i18n.t('media.saved'));
      }
    } catch (error) {
      if (mounted) {
        await showNotice(
          context,
          title: i18n.t('media.save_failed'),
          subtitle: '$error',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bort = readProvider(context, operationalLayerProvider);
    final i18n = readProvider(context, i18nProvider)!;
    final metrics = BortMetrics.of(context, compact: true);
    final side = PultScope.of(context).smallSide;
    final rows = _rows;

    return DialogFrame(
      onDismiss: () => Navigator.of(context).pop(),
      maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      scrollable: false,
      child: Column(
        mainAxisSize: MainAxisSize.max,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Text(
              widget.title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: bort.fgsignal,
                fontSize: metrics.textSize(BortTextRole.base),
              ),
            ),
          ),
          if (widget.subtitle != null)
            Center(
              child: Text(
                widget.subtitle!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: bort.mid,
                  fontSize: metrics.textSize(BortTextRole.caption),
                ),
              ),
            ),
          SizedBox(height: side * bort.kFramePad * 0.5),
          if (_hasMonth)
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Pult(
                    spec: PultSpec(
                      id: '${widget.seriesKey}_prev',
                      icon: Directionality.of(context) == TextDirection.rtl
                          ? Icons.chevron_right
                          : Icons.chevron_left,
                      onTap: () => _step(-1),
                    ),
                    fg: bort.fg,
                    bg: bort.bg,
                    signal: bort.fgsignal,
                    overrideSize: side,
                  ),
                  SizedBox(width: side * 0.3),
                  Text(
                    _monthTitle(i18n),
                    style: TextStyle(
                      color: bort.fg,
                      fontSize: metrics.textSize(BortTextRole.header),
                    ),
                  ),
                  SizedBox(width: side * 0.3),
                  Pult(
                    spec: PultSpec(
                      id: '${widget.seriesKey}_next',
                      icon: Directionality.of(context) == TextDirection.rtl
                          ? Icons.chevron_left
                          : Icons.chevron_right,
                      onTap: () => _step(1),
                    ),
                    fg: bort.fg,
                    bg: bort.bg,
                    signal: bort.fgsignal,
                    overrideSize: side,
                  ),
                ],
              ),
            ),
          SizedBox(height: side * bort.kFramePad * 0.5),
          FixedListViewport(
            child: rows.isEmpty
                ? Center(
                    child: Text(
                      '—',
                      style: TextStyle(
                        color: bort.mid,
                        fontSize: metrics.textSize(BortTextRole.caption),
                      ),
                    ),
                  )
                : ListView.builder(
                    itemCount: rows.length,
                    itemBuilder: (context, index) {
                      final row = rows[index];
                      return Padding(
                        padding: EdgeInsets.symmetric(vertical: side * 0.05),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: Text(
                                row.time,
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  color: bort.fg,
                                  fontSize: metrics.textSize(
                                    BortTextRole.caption,
                                  ),
                                  fontFamily: 'monospace',
                                ),
                              ),
                            ),
                            Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: side * 0.15,
                              ),
                              child: Text(
                                ':',
                                style: TextStyle(
                                  color: bort.mid,
                                  fontSize: metrics.textSize(
                                    BortTextRole.caption,
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Text(
                                row.title,
                                textAlign: TextAlign.left,
                                style: TextStyle(
                                  color: bort.fg,
                                  fontSize: metrics.textSize(
                                    BortTextRole.caption,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          SizedBox(height: side * bort.kFramePad * 0.8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (rows.isNotEmpty) ...[
                Pult(
                  spec: PultSpec(
                    id: '${widget.seriesKey}_share',
                    icon: Icons.ios_share,
                    onTap: () => _share(i18n),
                  ),
                  fg: bort.fg,
                  bg: bort.bg,
                  signal: bort.fgsignal,
                  overrideSize: side,
                ),
                SizedBox(width: side * 0.3),
                Pult(
                  spec: PultSpec(
                    id: '${widget.seriesKey}_save',
                    icon: Icons.save_alt,
                    onTap: () => _save(i18n),
                  ),
                  fg: bort.fg,
                  bg: bort.bg,
                  signal: bort.fgsignal,
                  overrideSize: side,
                ),
                SizedBox(width: side * 0.3),
              ],
              LinkText(
                text: i18n.t('common.ok'),
                fontSize: metrics.actionFontSize,
                padding: metrics.actionPadding,
                onTap: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}