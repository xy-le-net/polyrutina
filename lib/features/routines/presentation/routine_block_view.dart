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
import 'package:polyrutina/features/traces/application/providers.dart';
import 'package:polyrutina/features/traces/domain/trace.dart';
import 'package:polyrutina/features/traces/presentation/screens/checklist_screen.dart';
import 'package:polyrutina/features/traces/presentation/services/media_picker.dart';
import 'package:polyrutina/features/traces/presentation/trace_field.dart';
import 'package:polyrutina/features/settings/presentation/time_log_dialog.dart';
import 'package:polyrutina/shared/presentation/pults/pulse.dart';
import 'package:polyrutina/shared/presentation/widgets/link_text.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';
import 'package:polyrutina/shared/presentation/pults/pult_tick.dart';
import 'package:polyrutina/shared/presentation/pults/pult_mosaic.dart';

/// Sign shown next to an edited time (slot total or routine total).
const String kCorrectionSign = '¶';

/// Renders one routine block with its timer, trace inputs, and controls.
///
/// The `note` slot is the merged "description + total" slot: it shows
/// the note field, the per-block time totals, and the summary pults.
///
/// Pults are arranged in two mosaics: the routine summary pults
/// (move, export, delete, or restore) run as a horizontal row in the
/// block's bottom strip; every other pult except the ticker sits in a
/// vertical mosaic to the right of the trace field.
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
  // Repeat pult: tap opens the period wheel (the card then asks for the
  // end date), long-press clears the repeat. Null hides the pult.
  final VoidCallback? onPickRepeat;
  final VoidCallback? onClearRepeat;

  final VoidCallback onToggleCollapsed;
  final VoidCallback? onStartEdit;
  final VoidCallback? onToggleCompleted;
  final VoidCallback? onExport;
  final VoidCallback? onMove;
  final VoidCallback? onDelete;
  // Restore clears the tombstone; the card passes it only for deleted
  // routines, in which case the other summary pults are absent.
  final VoidCallback? onRestore;
  // Optional: the card hosts the show-all toggle as a screen-corner
  // overlay, so the block no longer draws its own.
  final VoidCallback? onToggleShowAll;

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
    this.onToggleShowAll,
    this.parity = 0,
    this.scheduledActive = false,
    this.traceActionsController,
    this.onPickDate,
    this.onClearDate,
    this.onPickRepeat,
    this.onClearRepeat,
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
    // The trace layer drives the checklist badge and the checklist
    // pult tile; the send tile reads the controller instead.
    final traceLayer = ref.watch(traceLayerProvider);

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
    final signSize = metrics.textSize(BortTextRole.caption);

    // The merged slot also carries the summary pults and the
    // completion tick, so treat `note` as "summary-bearing".
    final bool showSummaryPults = kind == 'note' || kind == 'summary';
    // A tombstone carries no date, repeat, flags or slot toggles.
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
      // A manually edited time is marked with a sign beside the timer
      // instead of an underline.
      if (timeEdited) {
        pulse = Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            pulse,
            SizedBox(width: side * 0.1),
            Text(
              kCorrectionSign,
              style: TextStyle(color: signal, fontSize: signSize),
            ),
          ],
        );
      }
      cornerTop = pulse;
    } else if (showTotals && onToggleCompleted != null) {
      // Header for the merged slot: total time (a link to the slot
      // log) on the left, the completion tick on the right.
      cornerTop = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (seconds > 0)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => showRoutineLog(context, routine: routine),
              child: LinkText(
                text: fmtTime(seconds, i18n.t),
                fontSize: numberSize,
                onTap: () => showRoutineLog(context, routine: routine),
              ),
            ),
          if (timeEdited) ...[
            SizedBox(width: side * 0.1),
            Text(
              kCorrectionSign,
              style: TextStyle(color: signal, fontSize: signSize),
            ),
          ],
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

    // Per-block totals inside the merged slot, above the note field:
    // "slot: 0:12:30." with the slot name in mid, the number in fg, and
    // the units and final period in mid. An edited block carries the
    // correction sign after the number.
    Widget? totalsBody;
    if (showTotals) {
      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final rows = <Widget>[];
      final totalStyle = TextStyle(
        fontSize: metrics.textSize(BortTextRole.caption),
      );
      for (final b in routine.blocks) {
        final sec = b.secondsNowAt(now);
        if (sec > 0) {
          final t = fmtTime(sec, i18n.t);
          rows.add(
            Padding(
              padding: EdgeInsets.only(top: side * 0.1),
              child: RichText(
                text: TextSpan(
                  style: totalStyle,
                  children: [
                    TextSpan(
                      text: '${i18n.t('routine.block.${b.kind}')}: ',
                      style: TextStyle(color: dim),
                    ),
                    TextSpan(
                      text: t,
                      style: TextStyle(color: fg),
                    ),
                    if (b.timeEdited)
                      TextSpan(
                        text: ' $kCorrectionSign',
                        style: TextStyle(color: signal),
                      ),
                    TextSpan(text: '.', style: TextStyle(color: dim)),
                  ],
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

    // Collect pults for the two mosaics. The vertical mosaic sits to
    // the right of the trace field, except the ticker which stays in
    // the header. The horizontal mosaic carries the routine summary
    // pults and is laid out in the block's bottom strip.
    final bodyPults = <Widget>[];
    final horizontalPults = <Widget>[];

    Widget? cornerLeftPult;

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
      final repeatPult = onPickRepeat == null
          ? null
          : Pult(
              spec: PultSpec(
                id: 'repeat_${routine.id}',
                icon: Icons.repeat,
                selected: routine.hasRepeat,
                onTap: onPickRepeat,
                longSubs: (routine.hasRepeat && onClearRepeat != null)
                    ? () => [
                        PultSpec(
                          id: 'clear_repeat_${routine.id}',
                          icon: Icons.sync_disabled,
                          label: i18n.t('routine.clear_repeat'),
                          confirm: true,
                          onTap: onClearRepeat,
                        ),
                      ]
                    : null,
              ),
              fg: routine.hasRepeat ? signal : fg,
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
      if (repeatPult != null) bodyPults.add(repeatPult);
      bodyPults.add(flagsPult);
      // The show-all toggle used to live in this corner; the card now
      // hosts it as a screen-corner overlay, so the block draws it only
      // when a callback is supplied (tests, other callers).
      if (onToggleShowAll != null) {
        cornerLeftPult = Pult(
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
      }
    }

    // Trace actions are split into individual tiles: the checklist
    // pult and the send-or-attach pult. The summary slot has no trace
    // field, so it contributes no tiles.
    if (traceActionsController != null && kind != 'summary') {
      final checklistTrace = traceLayer.findFirstByKindSlot(
        routine.id,
        TraceKind.checklist,
        kind,
      );
      var chkDone = 0;
      var chkTotal = 0;
      if (checklistTrace != null) {
        for (final item in checklistTrace.items) {
          if (item.text.trim().isEmpty) continue;
          chkTotal++;
          if (item.done) chkDone++;
        }
      }
      final chkUnchecked = chkTotal - chkDone;
      final routineTitle = routine.name.isEmpty
          ? i18n.t('routine.no_name')
          : routine.name;

      bodyPults.add(
        Pult(
          spec: PultSpec(
            id: 'checklist_$kind',
            icon: Icons.check_box_outlined,
            centerText: chkUnchecked > 0 ? '$chkUnchecked' : null,
            selected: chkTotal > 0,
            onTap: () {
              FocusManager.instance.primaryFocus?.unfocus();
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ChecklistScreen(
                    objectId: routine.id,
                    slot: kind,
                    blockTitle: title,
                    routineTitle: routineTitle,
                  ),
                ),
              );
            },
          ),
          fg: fg,
          bg: bg,
          signal: signal,
          overrideSize: pultSide,
        ),
      );

      final controller = traceActionsController!;
      bodyPults.add(
        AnimatedBuilder(
          animation: controller,
          builder: (context, _) {
            final canSend = controller.canSend;
            return Pult(
              spec: PultSpec(
                id: 'send_or_media_$kind',
                icon: canSend ? Icons.edit_note : Icons.attach_file,
                selected: canSend,
                onTap: canSend
                    ? controller.send
                    : () async {
                        FocusManager.instance.primaryFocus?.unfocus();
                        await showMediaPicker(
                          context: context,
                          objectId: routine.id,
                          slot: kind,
                        );
                      },
              ),
              fg: fg,
              bg: bg,
              signal: signal,
              overrideSize: pultSide,
            );
          },
        ),
      );
    }

    // Summary pults form the horizontal strip at the block's bottom
    // edge: move, export, delete for a live routine, restore for a
    // tombstone.
    if (showSummaryPults) {
      if (onMove != null) {
        horizontalPults.add(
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
        horizontalPults.add(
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
        horizontalPults.add(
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
        horizontalPults.add(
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

    final Widget? bodyTrailing = bodyPults.isEmpty
        ? null
        : PultMosaic(
            tileSize: pultSide,
            spacing: side * 0.15,
            children: bodyPults,
          );

    final Widget? bottomStrip = horizontalPults.isEmpty
        ? null
        : PultMosaic(
            tileSize: pultSide,
            spacing: side * 0.15,
            axis: PultMosaicAxis.row,
            children: horizontalPults,
          );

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

    final headerPults = cornerTop;

    // Reserve the corner pult's height so the bottom strip never sits
    // under it.
    final reserveBottom = cornerLeftPult == null ? 0.0 : pultSide + side * 0.15;

    return Block(
      title: title,
      collapsed: collapsed,
      canCollapse: canCollapse,
      onToggleCollapsed: onToggleCollapsed,
      cornerRightTop: headerPults,
      cornerLeftBottom: cornerLeftPult,
      bodyTrailing: bodyTrailing,
      bottomStrip: bottomStrip,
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
      reserveBottom: reserveBottom,
      child: body,
    );
  }
}