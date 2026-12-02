// Compact routine row shared by routine lists and selection views.

import 'package:polyrutina/core/localization/providers.dart';
import 'package:polyrutina/features/routines/application/routine_commands.dart';
import 'package:polyrutina/shared/application/app_actions.dart';
import 'package:polyrutina/shared/application/provider_read.dart';
import 'package:polyrutina/features/settings/application/providers.dart';
import 'package:polyrutina/features/fields/application/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:polyrutina/features/traces/application/providers.dart';
import 'package:polyrutina/features/traces/domain/trace.dart';
import 'package:polyrutina/core/application/providers.dart';
import 'package:polyrutina/features/routines/application/providers.dart';
import 'package:polyrutina/features/routines/domain/routine.dart';
import 'package:polyrutina/shared/presentation/bort_metrics.dart';
import 'package:polyrutina/shared/application/format.dart';
import 'package:polyrutina/shared/presentation/frame.dart';
import 'package:polyrutina/features/routines/presentation/routine_flags.dart';
import 'package:polyrutina/features/routines/presentation/timer_text.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';
import 'package:polyrutina/shared/presentation/pults/pult_tick.dart';

class RoutinePlate extends ConsumerWidget {
  final Routine routine;
  final int parity;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onChanged;

  const RoutinePlate({
    super.key,
    required this.routine,
    required this.onTap,
    required this.onLongPress,
    required this.onChanged,
    this.parity = 0,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bort = ref.watch(operationalLayerProvider);
    final i18n = ref.watch(i18nProvider)!;
    final ticker = ref.read(tickerProvider);
    final routineLayer = ref.watch(routineLayerProvider);
    final traceLayer = ref.watch(traceLayerProvider);
    final fieldId =
        ref.watch(fieldLayerProvider).activeFieldId ??
        ref.read(fieldLayerProvider).rootId;
    final pult = PultScope.of(context);
    final metrics = BortMetrics.of(context);
    final side = pult.smallSide;
    final running = routine.runningBlock != null;

    final overdue = !running && routine.isOverdue;
    final attention = running || overdue || routine.flags != 0;

    final Color plateBg;
    final Color textMain;
    final Color textSoft;
    final Color accent;
    final Color scheduleColor;
    if (running) {
      final c = bort.runningColors();
      plateBg = c.bg;
      textMain = c.fg;
      textSoft = c.mid;
      accent = c.fgsignal;
      scheduleColor = overdue || routine.flags != 0 ? c.fgsignal : c.fg;
    } else {
      plateBg = bort.bg;
      textMain = bort.fg;
      textSoft = bort.mid;
      accent = bort.fgsignal;
      scheduleColor = overdue || routine.flags != 0 ? bort.fgsignal : bort.fg;
    }

    final nameSize = metrics.textSize(BortTextRole.base);
    final dateSize = metrics.textSize(BortTextRole.caption);
    final numberSize = metrics.textSize(BortTextRole.caption);
    final pultSide = side * bort.kPultSmall;
    final strokeW = side * bort.kStroke;
    final radiusW = side * bort.kRadius;
    final framePad = side * bort.kFramePad * 0.6;
    final hasTicker = routine.hasTicker;
    final traceKinds = <String>{};
    final traceMediaKinds = <String>{};
    var hasIncompleteChecklist = false;
    for (final trace in traceLayer.attachedTo(routine.id)) {
      traceKinds.add(trace.kind);
      if (trace.kind == TraceKind.checklist &&
          trace.items.any(
            (item) => item.text.trim().isNotEmpty && !item.done,
          )) {
        hasIncompleteChecklist = true;
      }
      for (final file in trace.files) {
        traceMediaKinds.add(file.kind);
      }
    }
    final traceIndicators = <IconData>[
      if (traceKinds.contains(TraceKind.text)) Icons.edit_note,
      if (traceKinds.contains(TraceKind.checklist)) Icons.check_box_outlined,
      if (traceMediaKinds.contains(MediaKind.audio)) Icons.mic_none,
      if (traceMediaKinds.contains(MediaKind.photo))
        Icons.photo_camera_outlined,
      if (traceMediaKinds.contains(MediaKind.video)) Icons.videocam_outlined,
      if (traceMediaKinds.contains(MediaKind.geo)) Icons.place_outlined,
      if (traceMediaKinds.contains(MediaKind.file)) Icons.attach_file,
    ];

    final frame = borderFor(
      parity: parity,
      active: attention,
      strokeW: strokeW,
      fg: textMain,
      mid: textSoft,
      fgsignal: accent,
    );

    final IconData pulseIcon;
    final VoidCallback? pulseTap;
    if (routine.completed) {
      pulseIcon = Icons.check_box_outlined;
      pulseTap = () => appActionsOf(context).openRoutine(routine.id);
    } else if (running) {
      pulseIcon = Icons.pause;
      pulseTap = () async {
        for (final b in routine.blocks) {
          if (b.isRunning) {
            await routineLayer.pauseBlock(
              readProvider(context, journalLayerProvider),
              routine.id,
              b.kind,
            );
          }
        }
        onChanged();
      };
    } else {
      pulseIcon = Icons.play_arrow;
      pulseTap = () async {
        if (fieldId != null) {
          final kind = routine.lastBlockKind ?? RoutineBlock.work;
          await ref
              .read(routineCommandsProvider)
              .toggleBlockWithShift(routine.id, kind);
          onChanged();
        }
      };
    }

    final completionTick = PultTick(
      id: 'list_complete_${routine.id}',
      value: routine.completed,
      binary: true,
      fg: textMain,
      bg: plateBg,
      signal: accent,
      overrideSize: pultSide,
      onTap: () => routineLayer.setCompleted(
        readProvider(context, journalLayerProvider),
        routine.id,
        !routine.completed,
      ),
    );
    final rightControl = hasTicker
        ? Pult(
            spec: PultSpec(
              id: 'routine_${routine.id}',
              icon: pulseIcon,
              selected: false,
              onTap: pulseTap,
              onLongPress: onLongPress,
            ),
            fg: textMain,
            bg: plateBg,
            signal: accent,
            overrideSize: pultSide,
          )
        : completionTick;

    final Widget? flagsColumn = routine.flags == 0
        ? null
        : Container(
            padding: EdgeInsets.symmetric(
              horizontal: side * 0.1,
              vertical: side * 0.05,
            ),
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(radiusW * 0.4),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < kFlagBits.length; i++)
                  if ((routine.flags & kFlagBits[i]) != 0)
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: side * 0.03),
                      child: Icon(
                        kFlagIcons[i],
                        color: plateBg,
                        size: nameSize * 1.125,
                      ),
                    ),
              ],
            ),
          );

    final Widget? overdueLabel = overdue
        ? Padding(
            padding: EdgeInsets.only(top: dateSize * 0.3),
            child: Text(
              i18n.t('routine.overdue'),
              style: TextStyle(color: accent, fontSize: dateSize),
            ),
          )
        : null;

    final body = IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (flagsColumn != null) ...[flagsColumn],
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    routine.name.isEmpty
                        ? i18n.t('routine.no_name')
                        : routine.name,
                    style: TextStyle(
                      color: routine.flags != 0 ? accent : textMain,
                      fontSize: nameSize,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 10),
                  if (routine.scheduledAt != null)
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: dateSize * 0.3,
                        vertical: dateSize * 0.1,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: scheduleColor,
                          width: strokeW * 2,
                        ),
                        borderRadius: BorderRadius.circular(radiusW * 0.3),
                      ),
                      child: Text(
                        fmtDate(routine.scheduledAt!, i18n.t),
                        style: TextStyle(
                          color: scheduleColor,
                          fontSize: dateSize,
                        ),
                      ),
                    )
                  else
                    Text(
                      fmtDate(routine.createdAt, i18n.t),
                      style: TextStyle(color: textSoft, fontSize: dateSize),
                    ),
                  if (overdueLabel != null) overdueLabel,
                ],
              ),
            ),
          ),
          SizedBox(width: side * 0.15),
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Column(
                key: ValueKey('routine-control-${routine.id}'),
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  rightControl,
                  if (hasTicker)
                    Padding(
                      padding: EdgeInsets.only(top: dateSize * 0.25),
                      child: TimerText(
                        seconds: routine.totalSeconds,
                        running: running,
                        fg: textMain,
                        dim: textSoft,
                        numberSize: numberSize,
                        colonVisible: ticker.colonVisible,
                        t: i18n.t,
                        ticker: ticker,
                      ),
                    ),
                ],
              ),
              if (traceIndicators.isNotEmpty) ...[
                SizedBox(width: side * 0.15),
                Container(
                  key: ValueKey('routine-traces-${routine.id}'),
                  padding: EdgeInsets.symmetric(
                    horizontal: dateSize * 0.25,
                    vertical: dateSize * 0.15,
                  ),
                  decoration: BoxDecoration(
                    color: textMain,
                    borderRadius: BorderRadius.circular(radiusW * 0.35),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < traceIndicators.length; i++) ...[
                        if (i != 0) SizedBox(width: dateSize * 0.15),
                        if (traceIndicators[i] == Icons.check_box_outlined &&
                            hasIncompleteChecklist)
                          Container(
                            padding: EdgeInsets.all(dateSize * 0.08),
                            decoration: BoxDecoration(
                              color: bort.bgsignal,
                              borderRadius: BorderRadius.circular(
                                radiusW * 0.2,
                              ),
                            ),
                            child: Icon(
                              traceIndicators[i],
                              size: dateSize,
                              color: bort.fgsignal,
                            ),
                          )
                        else
                          Icon(
                            traceIndicators[i],
                            size: dateSize,
                            color: plateBg,
                          ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        decoration: BoxDecoration(
          color: plateBg,
          border: Border.all(color: frame.color, width: frame.width),
          borderRadius: BorderRadius.circular(radiusW),
        ),
        padding: EdgeInsets.all(framePad),
        child: body,
      ),
    );
  }
}
