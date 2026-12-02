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
class RoutineBlockView extends ConsumerWidget {
  final Routine routine;
  final String kind;
  final String title;
  final bool running;
  final int seconds;
  final bool showPulse;
  final bool showCompletion;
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
  final VoidCallback onToggleShowAll;

  const RoutineBlockView({
    super.key,
    required this.routine,
    required this.kind,
    required this.title,
    required this.running,
    required this.seconds,
    required this.showPulse,
    required this.showCompletion,
    required this.timeEdited,
    required this.collapsed,
    required this.showAllSlots,
    required this.onToggleCollapsed,
    this.onStartEdit,
    this.onToggleCompleted,
    this.onExport,
    this.onMove,
    this.onDelete,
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
    final pultSide = side * bort.kPultSmall;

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
    } else if (showCompletion) {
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

    if (showCompletion && timeEdited && cornerTop != null) {
      cornerTop = Container(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: dim, width: strokeW * 2),
          ),
        ),
        child: cornerTop,
      );
    }

    Widget? body;
    if (kind == 'summary') {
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
      body = rows.isEmpty
          ? SizedBox(height: pultSide + side * 0.15)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: rows,
            );
    } else {
      body = TraceField(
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
    }

    final bool canCollapse = kind != 'summary';
    final bool showFlags = kind == 'note';
    final bool showSummaryPults = kind == 'summary';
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

    Widget? topRight = kind == 'note' || kind == 'summary' || collapsed
        ? cornerTop
        : null;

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
      topRight = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (datePult != null) ...[datePult, SizedBox(width: side * 0.15)],
          if (noticePult != null) ...[noticePult, SizedBox(width: side * 0.15)],
          showAllPult,
          SizedBox(width: side * 0.15),
          flagsPult,
          if (cornerTop != null) SizedBox(width: side * 0.15),
          if (cornerTop != null) cornerTop,
          if (traceActions != null) SizedBox(width: side * 0.15),
          if (traceActions != null) traceActions,
        ],
      );
    } else if (traceActions != null) {
      final tickerWidget = collapsed ? topRight : cornerTop;
      topRight = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (tickerWidget != null) tickerWidget,
          if (tickerWidget != null) SizedBox(width: side * 0.15),
          traceActions,
        ],
      );
    }

    Widget? cornerBottom;
    if (showSummaryPults) {
      cornerBottom = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (onMove != null) ...[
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
            SizedBox(width: side * 0.15),
          ],
          if (onExport != null) ...[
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
            SizedBox(width: side * 0.15),
          ],
          if (onDelete != null)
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
        ],
      );
    }

    return Block(
      title: title,
      collapsed: collapsed,
      canCollapse: canCollapse,
      onToggleCollapsed: onToggleCollapsed,
      cornerRightTop: topRight,
      cornerRightBottom: cornerBottom,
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
      reserveBottom: showSummaryPults ? pultSide + side * 0.15 : 0,
      child: body,
    );
  }
}
