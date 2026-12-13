// Renders Routine data with timer, TraceField inputs, and routine actions.

import 'package:polyrutina/core/localization/providers.dart';
import 'package:polyrutina/features/routines/application/routine_commands.dart';
import 'package:polyrutina/shared/application/provider_read.dart';
import 'package:polyrutina/features/settings/application/providers.dart';
import 'package:polyrutina/features/fields/application/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:polyrutina/core/application/providers.dart';
import 'package:polyrutina/features/routines/application/providers.dart';
import 'package:polyrutina/features/routines/domain/routine.dart';
import 'package:polyrutina/shared/presentation/widgets/block.dart';
import 'package:polyrutina/shared/presentation/bort_metrics.dart';
import 'package:polyrutina/shared/application/format.dart';
import 'package:polyrutina/features/routines/presentation/routine_flags.dart';
import 'package:polyrutina/features/routines/presentation/timer_text.dart';
import 'package:polyrutina/features/traces/presentation/trace_field.dart';
import 'package:polyrutina/shared/presentation/pults/pulse.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';
import 'package:polyrutina/shared/presentation/pults/pult_tick.dart';

/// Renders one routine block with its timer, trace inputs, and controls.
///
/// The `note` slot is now the merged "description + total" slot: it
/// shows the note field, the per-block time totals, and the summary
/// pults (export, move, delete, completion tick). The `summary` slot
/// no longer renders on its own; its data stays in the journal and is
/// simply folded into `note` here.
class RoutineBlockView extends ConsumerWidget {
  final Routine routine;
  final String kind;
  final String title;
  final bool running;
  final int seconds;
  final bool showPulse;
  final bool timeEdited;
  final bool collapsed;
  final bool showAllSlots;
  final int parity;
  final bool scheduledActive;
  final TraceFieldActionsController? traceActionsController;
  final VoidCallback? onPickDate;
  final VoidCallback? onClearDate;
  final VoidCallback? onPickNotice;
  final VoidCallback? onClearNotice;

  final VoidCallback onToggleCollapsed;
  final VoidCallback? onStartEdit;
  final VoidCallback? onToggleCompleted;
  final VoidCallback? onExport;
  final VoidCallback? onMove;
  final VoidCallback? onDelete;
  // Restore clears the tombstone; the card passes it only for deleted
  // routines, in which case the other summary pults are absent.
  final VoidCallback? onRestore;
  final VoidCallback onToggleShowAll;

  const RoutineBlockView({
    super.key,
    required this.routine,
    required this.kind,
    required this.title,
    required this.running,
    required this.seconds,
    required this.showPulse,
    required this.timeEdited,
    required this.collapsed,
    required this.showAllSlots,
    required this.onToggleCollapsed,
    this.onStartEdit,
    this.onToggleCompleted,
    this.onExport,
    this.onMove,
    this.onDelete,
    this.onRestore,
    required this.onToggleShowAll,
    this.parity = 0,
    this.scheduledActive = false,
    this.traceActionsController,
    this.onPickDate,
    this.onClearDate,
    this.onPickNotice,
    this.onClearNotice,
  });

  static IconData _blockIcon(String kind) {
    switch (kind) {
      case RoutineBlock.prep:
        return Icons.build_outlined;
      case RoutineBlock.transit:
        return Icons.directions_walk;
      case RoutineBlock.work:
        return Icons.construction;
      case RoutineBlock.idle:
        return Icons.hourglass_empty;
      case RoutineBlock.closeout:
        return Icons.check_circle_outline;
      default:
        return Icons.circle_outlined;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bort = ref.watch(operationalLayerProvider);
    final i18n = ref.watch(i18nProvider)!;
    final ticker = ref.read(tickerProvider);
    final colonVisible = ticker.colonVisible;
    final side = PultScope.of(context).smallSide;
    final metrics = BortMetrics.of(context);
    final fieldId =
        ref.watch(fieldLayerProvider).activeFieldId ??
        ref.read(fieldLayerProvider).rootId;

    final Color bg;
    final Color dim;
    final Color fg;
    final Color signal;
    if (running) {
      final c = bort.runningColors();
      bg = c.bg;
      dim = c.mid;
      fg = c.fg;
      signal = c.fgsignal;
    } else {
      bg = bort.bg;
      dim = bort.mid;
      fg = bort.fg;
      signal = bort.fgsignal;
    }

    final titleSize = metrics.textSize(
      collapsed ? BortTextRole.header : BortTextRole.caption,
    );
    final expandMarkSize = metrics.textSize(BortTextRole.caption);
    final pad = side * bort.kFramePad;
    final gap = side * bort.kBlockGap;

    final strokeW = side * bort.kStroke;
    final radiusW = side * bort.kRadius;
    final numberSize = metrics.textSize(BortTextRole.base);
    final pultSide = side;

    // The merged slot also carries the summary pults and the
    // completion tick, so treat `note` as "summary-bearing".
    final bool showSummaryPults = kind == 'note' || kind == 'summary';
    // A tombstone carries no date, notice, flags or slot toggles.
    final bool showFlags = kind == 'note' && !routine.deleted;
    final bool showTotals = kind == 'note' || kind == 'summary';

    Widget? cornerTop;
    if (showPulse) {
      Widget pulse = Pulse(
        spec: PultSpec(
          id: 'block_$kind',
          icon: _blockIcon(kind),
          selected: running,
          onTap: () {
            if (fieldId != null) {
              ref
                  .read(routineCommandsProvider)
                  .toggleBlockWithShift(routine.id, kind);
            }
          },
          onLongPress: onStartEdit,
        ),
        seconds: seconds,
        running: running,
        fg: fg,
        dim: dim,
        bg: bg,
        signal: signal,
        side: side,
        colonVisible: colonVisible,
        pultSize: pultSide,
        t: i18n.t,
        ticker: ticker,
      );
      if (timeEdited) {
        pulse = Container(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: dim, width: strokeW * 2),
            ),
          ),
          child: pulse,
        );
      }
      cornerTop = pulse;
    } else if (showTotals && onToggleCompleted != null) {
      // Header for the merged slot: total time on the left, the
      // completion tick on the right.
      cornerTop = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (seconds > 0)
            TimerText(
              seconds: seconds,
              running: false,
              fg: fg,
              dim: dim,
              numberSize: numberSize,
              colonVisible: colonVisible,
              t: i18n.t,
            ),
          SizedBox(width: side * 0.15),
          PultTick(
            id: 'complete_${routine.id}',
            value: routine.completed,
            binary: true,
            fg: fg,
            bg: bg,
            signal: signal,
            overrideSize: pultSide,
            onTap: onToggleCompleted,
          ),
        ],
      );
    } else if (seconds > 0) {
      cornerTop = TimerText(
        seconds: seconds,
        running: false,
        fg: fg,
        dim: dim,
        numberSize: numberSize,
        colonVisible: colonVisible,
        t: i18n.t,
      );
    }

    // Per-block totals ride along inside the merged slot, above the
    // note field, so the reader sees the timings and the text at once.
    Widget? totalsBody;
    if (showTotals) {
      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final rows = <Widget>[];
      for (final b in routine.blocks) {
        final sec = b.secondsNowAt(now);
        if (sec > 0) {
          rows.add(
            Padding(
              padding: EdgeInsets.only(top: side * 0.1),
              child: Text(
                '${i18n.t('routine.block.${b.kind}')}: '
                '${fmtTime(sec, i18n.t)}.',
                style: TextStyle(
                  color: dim,
                  fontSize: metrics.textSize(BortTextRole.caption),
                ),
              ),
            ),
          );
        }
      }
      totalsBody = rows.isEmpty
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: rows,
            );
    }

    Widget body;
    if (kind == 'summary') {
      // Kept for backward compatibility: a summary block renders the
      // timings only. The card no longer emits it, but the widget stays
      // usable in tests.
      body = totalsBody ?? SizedBox(height: pultSide + side * 0.15);
    } else {
      final traceBody = TraceField(
        objectId: routine.id,
        slot: kind,
        fg: fg,
        dim: dim,
        bg: bg,
        signal: signal,
        fieldBg: running ? bg : bort.bg,
        side: side,
        blockTitle: title,
        routineTitle: routine.name.isEmpty
            ? i18n.t('routine.no_name')
            : routine.name,
        showControls: false,
        actionsController: traceActionsController,
      );
      body = totalsBody == null
          ? traceBody
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                totalsBody,
                SizedBox(height: side * 0.1),
                traceBody,
              ],
            );
    }

    final bool canCollapse = kind != 'summary';

    // Trace actions share the side column with the other pults.
    final Widget? traceActions = traceActionsController == null
        ? null
        : TraceFieldActions(
            controller: traceActionsController!,
            objectId: routine.id,
            slot: kind,
            blockTitle: title,
            routineTitle: routine.name.isEmpty
                ? i18n.t('routine.no_name')
                : routine.name,
            side: side,
            fg: fg,
            bg: bg,
            signal: signal,
          );

    // Collect all body-side pults in display order.
    final bodyPults = <Widget>[];

    if (showFlags) {
      final hasFlags = routine.flags != 0;
      final datePult = onPickDate == null
          ? null
          : Pult(
              spec: PultSpec(
                id: 'date_${routine.id}',
                icon: Icons.event,
                selected: scheduledActive,
                onTap: onPickDate,
                longSubs: (scheduledActive && onClearDate != null)
                    ? () => [
                        PultSpec(
                          id: 'clear_date_${routine.id}',
                          icon: Icons.event_busy,
                          label: i18n.t('routine.clear_date'),
                          confirm: true,
                          onTap: onClearDate,
                        ),
                      ]
                    : null,
              ),
              fg: scheduledActive ? signal : fg,
              bg: bg,
              signal: signal,
              overrideSize: pultSide,
            );
      final noticePult = onPickNotice == null
          ? null
          : Pult(
              spec: PultSpec(
                id: 'notice_${routine.id}',
                icon: Icons.notifications_active_outlined,
                selected: routine.noticeSet,
                onTap: onPickNotice,
                longSubs: (routine.noticeSet && onClearNotice != null)
                    ? () => [
                        PultSpec(
                          id: 'clear_notice_${routine.id}',
                          icon: Icons.notifications_off_outlined,
                          label: i18n.t('routine.clear_notice'),
                          confirm: true,
                          onTap: onClearNotice,
                        ),
                      ]
                    : null,
              ),
              fg: routine.noticeSet ? signal : fg,
              bg: bg,
              signal: signal,
              overrideSize: pultSide,
            );
      final showAllPult = Pult(
        spec: PultSpec(
          id: 'show_all_${routine.id}',
          icon: showAllSlots ? Icons.visibility : Icons.visibility_off,
          selected: showAllSlots,
          onTap: onToggleShowAll,
        ),
        fg: fg,
        bg: bg,
        signal: signal,
        overrideSize: pultSide,
      );
      final flagsPult = Pult(
        spec: PultSpec(
          id: 'flags_${routine.id}',
          icon: Icons.flag,
          selected: hasFlags,
          rebuildOn: ref.watch(routineLayerProvider),
          subsBuilder: () => buildFlagSubs(
            flags: routine.flags,
            i18n: i18n,
            onToggle: (newVal) => ref
                .read(routineLayerProvider)
                .setFlags(
                  readProvider(context, journalLayerProvider),
                  routine.id,
                  newVal,
                ),
          ),
        ),
        fg: fg,
        bg: bg,
        signal: signal,
        overrideSize: pultSide,
      );
      if (datePult != null) bodyPults.add(datePult);
      if (noticePult != null) bodyPults.add(noticePult);
      bodyPults.add(showAllPult);
      bodyPults.add(flagsPult);
    }

    if (traceActions != null) {
      bodyPults.add(traceActions);
    }

    if (showSummaryPults) {
      if (onMove != null) {
        bodyPults.add(
          Pult(
            spec: PultSpec(
              id: 'move_${routine.id}',
              icon: Icons.drive_file_move,
              onTap: onMove,
            ),
            fg: fg,
            bg: bg,
            signal: signal,
            overrideSize: pultSide,
          ),
        );
      }
      if (onExport != null) {
        bodyPults.add(
          Pult(
            spec: PultSpec(
              id: 'export_${routine.id}',
              icon: Icons.ios_share,
              onTap: onExport,
            ),
            fg: fg,
            bg: bg,
            signal: signal,
            overrideSize: pultSide,
          ),
        );
      }
      if (onDelete != null) {
        bodyPults.add(
          Pult(
            spec: PultSpec(
              id: 'delete_${routine.id}',
              icon: Icons.delete_outline,
              confirm: true,
              onTap: onDelete,
            ),
            fg: fg,
            bg: bg,
            signal: signal,
            overrideSize: pultSide,
          ),
        );
      }
      if (onRestore != null) {
        bodyPults.add(
          Pult(
            spec: PultSpec(
              id: 'restore_${routine.id}',
              icon: Icons.restore,
              selected: true,
              confirm: true,
              onTap: onRestore,
            ),
            fg: fg,
            bg: bg,
            signal: signal,
            overrideSize: pultSide,
          ),
        );
      }
    }

    // The side column stays a vertical stack while it fits in four
    // pults; beyond that it becomes a mosaic filled left to right,
    // top to bottom. The mosaic width is two pult columns; if it does
    // not fit, it wraps onto more rows and the slot grows in height.
    Widget? bodyTrailing;
    if (bodyPults.isNotEmpty) {
      if (bodyPults.length > 4) {
        bodyTrailing = SizedBox(
          width: pultSide * 2 + side * 0.15,
          child: Wrap(
            spacing: side * 0.15,
            runSpacing: side * 0.15,
            alignment: WrapAlignment.end,
            children: bodyPults,
          ),
        );
      } else {
        bodyTrailing = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < bodyPults.length; i++) ...[
              if (i > 0) SizedBox(height: side * 0.15),
              bodyPults[i],
            ],
          ],
        );
      }
    }

    final headerPults = cornerTop;

    return Block(
      title: title,
      collapsed: collapsed,
      canCollapse: canCollapse,
      onToggleCollapsed: onToggleCollapsed,
      cornerRightTop: headerPults,
      bodyTrailing: bodyTrailing,
      bg: bg,
      dim: dim,
      fg: fg,
      signal: signal,
      titleColor: signal,
      titleSize: titleSize,
      expandMarkSize: expandMarkSize,
      pad: pad,
      gap: gap,
      strokeW: strokeW,
      radiusW: radiusW,
      active: running || routine.flags != 0 || routine.isOverdue,
      parity: parity,
      reserveBottom: 0,
      child: body,
    );
  }
}
