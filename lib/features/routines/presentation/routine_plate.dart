// Compact routine row shared by routine lists and selection views.

import 'package:polyrutina/core/localization/i18n.dart';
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
import 'package:polyrutina/features/traces/presentation/screens/checklist_screen.dart';
import 'package:polyrutina/features/traces/presentation/screens/media_viewer.dart';
import 'package:polyrutina/core/application/providers.dart';
import 'package:polyrutina/features/routines/application/providers.dart';
import 'package:polyrutina/features/routines/domain/routine.dart';
import 'package:polyrutina/shared/presentation/bort_metrics.dart';
import 'package:polyrutina/shared/application/format.dart';
import 'package:polyrutina/shared/presentation/sheen.dart';
import 'package:polyrutina/features/routines/presentation/routine_flags.dart';
import 'package:polyrutina/features/routines/presentation/timer_text.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';
import 'package:polyrutina/shared/presentation/pults/pult_tick.dart';

/// Monochrome repeat mark; U+FE0E keeps the text form.
const String _repeatSign = '↻\uFE0E';

class RoutinePlate extends ConsumerWidget {
  final Routine routine;
  final int parity;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onChanged;
  // Tap on the repeat mark: open the schedule editor (the routine card
  // with the date field focused). Null falls back to the plate tap.
  final VoidCallback? onEditSchedule;
  // Flush to the screen edge (root branch or the today section): the
  // left side is square, the right corners rounded.
  final bool edgeFlush;

  const RoutinePlate({
    super.key,
    required this.routine,
    required this.onTap,
    required this.onLongPress,
    required this.onChanged,
    this.onEditSchedule,
    this.parity = 0,
    this.edgeFlush = false,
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
    final signalOn = overdue || routine.flags != 0;

    final Color plateBg;
    final Color plateFgsignal;
    final Color plateBgsignal;
    final Color textMain;
    final Color textSoft;
    final Color accent;
    final Color scheduleColor;
    if (running) {
      final c = bort.runningColors();
      final opp = bort.colorsForOpposite();
      plateBg = c.bg;
      plateFgsignal = c.fgsignal;
      plateBgsignal = opp?['bgsignal'] ?? bort.bgsignal;
      textMain = c.fg;
      textSoft = c.mid;
      accent = c.fgsignal;
      scheduleColor = overdue || routine.flags != 0 ? c.fgsignal : c.fg;
    } else {
      plateBg = bort.bg;
      plateFgsignal = bort.fgsignal;
      plateBgsignal = bort.bgsignal;
      textMain = bort.fg;
      textSoft = bort.mid;
      accent = bort.fgsignal;
      scheduleColor = overdue || routine.flags != 0 ? bort.fgsignal : bort.fg;
    }

    final colors = stateColors(
      bg: plateBg,
      bgsignal: plateBgsignal,
      fg: textMain,
      fgsignal: plateFgsignal,
      mid: textSoft,
      signal: signalOn,
    );

    final anyEdited = routine.blocks.any((b) => b.timeEdited);

    final nameSize = metrics.textSize(BortTextRole.base);
    final dateSize = metrics.textSize(BortTextRole.caption);
    final numberSize = metrics.textSize(BortTextRole.caption);
    final pultSide = side;
    final strokeW = side * bort.kStroke;
    final radiusW = side * bort.kRadius;
    final framePad = side * bort.kFramePad * 0.6;
    final hasTicker = routine.hasTicker;
    final tickerColor = (routine.completed || routine.deleted)
        ? textSoft
        : textMain;

    var hasTextTrace = false;
    var hasChecklistTrace = false;
    final mediaByKind = <String, List<({Trace trace, int index})>>{};
    var openChecklist = 0;
    for (final trace in traceLayer.attachedTo(routine.id)) {
      if (trace.kind == TraceKind.text && trace.text.trim().isNotEmpty) {
        hasTextTrace = true;
      } else if (trace.kind == TraceKind.checklist) {
        final items = trace.items
            .where((it) => it.text.trim().isNotEmpty)
            .toList();
        if (items.isNotEmpty) {
          hasChecklistTrace = true;
          openChecklist += items.where((it) => !it.done).length;
        }
      }
      for (var i = 0; i < trace.files.length; i++) {
        mediaByKind.putIfAbsent(trace.files[i].kind, () => []).add((
          trace: trace,
          index: i,
        ));
      }
    }

    final IconData pulseIcon;
    final VoidCallback? pulseTap;
    if (routine.deleted) {
      pulseIcon = Icons.restore;
      pulseTap = () async {
        await routineLayer.restoreRoutine(
          readProvider(context, journalLayerProvider),
          routine.id,
        );
        onChanged();
      };
    } else if (routine.completed) {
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

    final rightControlFallback = routine.deleted
        ? Pult(
            spec: PultSpec(
              id: 'list_restore_${routine.id}',
              icon: Icons.restore,
              confirm: true,
              onTap: pulseTap,
            ),
            fg: textMain,
            bg: plateBg,
            signal: plateFgsignal,
            bgsignal: plateBgsignal,
            overrideSize: pultSide,
          )
        : PultTick(
            id: 'list_complete_${routine.id}',
            value: routine.completed,
            binary: true,
            fg: textMain,
            bg: plateBg,
            signal: plateFgsignal,
            bgsignal: plateBgsignal,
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
              confirm: routine.deleted,
              onTap: pulseTap,
              onLongPress: onLongPress,
            ),
            fg: textMain,
            bg: plateBg,
            signal: plateFgsignal,
            bgsignal: plateBgsignal,
            overrideSize: pultSide,
          )
        : rightControlFallback;

    final hasVisibleFlags = (routine.flags & kFlagBitsMask) != 0;
    final Widget? flagsColumn = !hasVisibleFlags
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

    final tickerRow = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      textDirection: TextDirection.ltr,
      children: [
        if (bort.rightHanded && hasTicker) ...[
          rightControl,
          SizedBox(width: dateSize * 0.4),
          TimerText(
            seconds: routine.totalSeconds,
            running: running,
            fg: tickerColor,
            dim: textSoft,
            numberSize: numberSize,
            colonVisible: ticker.colonVisible,
            t: i18n.t,
            ticker: ticker,
            signal: accent,
            edited: anyEdited,
          ),
        ] else ...[
          if (hasTicker) ...[
            TimerText(
              seconds: routine.totalSeconds,
              running: running,
              fg: tickerColor,
              dim: textSoft,
              numberSize: numberSize,
              colonVisible: ticker.colonVisible,
              t: i18n.t,
              ticker: ticker,
              signal: accent,
              edited: anyEdited,
            ),
            SizedBox(width: dateSize * 0.4),
          ],
          rightControl,
        ],
      ],
    );

    IconData mediaIcon(String kind) => switch (kind) {
      MediaKind.audio => Icons.mic_none,
      MediaKind.photo => Icons.photo_camera_outlined,
      MediaKind.video => Icons.videocam_outlined,
      MediaKind.geo => Icons.place_outlined,
      _ => Icons.attach_file,
    };

    final chips = <Widget>[];
    if (hasTextTrace) {
      chips.add(
        _traceLink(
          icon: Icons.edit_note,
          iconColor: plateBg,
          chipBg: textMain,
          dateSize: dateSize,
          onTap: onTap,
        ),
      );
    }
    if (hasChecklistTrace) {
      chips.add(
        _traceLink(
          icon: Icons.check_box_outlined,
          iconColor: plateBg,
          chipBg: openChecklist > 0 ? accent : textMain,
          dateSize: dateSize,
          onTap: openChecklist > 0
              ? () => _openChecklist(context, traceLayer)
              : onTap,
        ),
      );
    }
    for (final kind in MediaKind.all) {
      final entries = mediaByKind[kind];
      if (entries == null || entries.isEmpty) continue;
      chips.add(
        _traceLink(
          icon: mediaIcon(kind),
          iconColor: plateBg,
          chipBg: textMain,
          dateSize: dateSize,
          onTap: () => _openMedia(context, entries, i18n),
        ),
      );
    }

    final trailing = Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        tickerRow,
        if (chips.isNotEmpty) ...[
          SizedBox(height: dateSize * 0.35),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < chips.length; i++) ...[
                if (i > 0) SizedBox(width: dateSize * 0.35),
                chips[i],
              ],
            ],
          ),
        ],
      ],
    );

    Widget scheduleLabel() {
      final label = routine.scheduledAt != null
          ? Container(
              padding: EdgeInsets.symmetric(
                horizontal: dateSize * 0.3,
                vertical: dateSize * 0.1,
              ),
              decoration: BoxDecoration(
                border: Border.all(
                  color: scheduleColor,
                  width: strokeW,
                ),
                borderRadius: BorderRadius.circular(radiusW * 0.3),
              ),
              child: Text(
                fmtDate(routine.scheduledAt!, i18n.t),
                style: TextStyle(color: scheduleColor, fontSize: dateSize),
              ),
            )
          : Text(
              fmtDate(routine.createdAt, i18n.t),
              style: TextStyle(color: textSoft, fontSize: dateSize),
            );
      if (!routine.hasRepeat) return label;
      final repeatTap = onEditSchedule ?? onTap;
      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: repeatTap,
            child: Text(
              _repeatSign,
              style: TextStyle(color: accent, fontSize: dateSize * 1.1),
            ),
          ),
          SizedBox(width: dateSize * 0.25),
          label,
        ],
      );
    }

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
                      color: hasVisibleFlags ? accent : textMain,
                      fontSize: nameSize,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 10),
                  scheduleLabel(),
                  if (overdueLabel != null) overdueLabel,
                ],
              ),
            ),
          ),
          SizedBox(width: side * 0.15),
          trailing,
        ],
      ),
    );

    final pair = sheenPair(
      bg: plateBg,
      bgsignal: plateBgsignal,
      mid: textSoft,
    );
    final insetStart = signalOn ? bort.sheenSignalStart : bort.sheenStart;
    final insetEnd = signalOn ? bort.sheenSignalEnd : bort.sheenEnd;

    final radius = edgeFlush
        ? BorderRadius.zero
        : BorderRadius.horizontal(left: Radius.circular(radiusW));

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onLongPress: onLongPress,
      child: SheenSurface(
        from: pair.from,
        to: pair.to,
        parity: parity,
        insetStart: insetStart,
        insetEnd: insetEnd,
        borderRadius: radius,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(color: colors.rim, width: strokeW),
          ),
          padding: EdgeInsets.all(framePad),
          child: body,
        ),
      ),
    );
  }

  Widget _traceLink({
    required IconData icon,
    required Color iconColor,
    required Color chipBg,
    required double dateSize,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: dateSize * 0.25,
          vertical: dateSize * 0.15,
        ),
        decoration: BoxDecoration(
          color: chipBg,
          borderRadius: BorderRadius.circular(dateSize * 0.35),
        ),
        child: Icon(icon, size: dateSize, color: iconColor),
      ),
    );
  }

  void _openChecklist(BuildContext context, dynamic traceLayer) {
    final i18n = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(i18nProvider)!;
    final routineTitle = routine.name.isEmpty
        ? i18n.t('routine.no_name')
        : routine.name;
    final all = traceLayer.attachedTo(routine.id) as List<Trace>;
    Trace? target;
    for (final t in all) {
      if (t.kind != TraceKind.checklist) continue;
      final hasOpen = t.items.any(
        (it) => it.text.trim().isNotEmpty && !it.done,
      );
      if (hasOpen) target = t;
    }
    if (target == null) {
      onTap();
      return;
    }
    final slot = target.slot;
    final blockTitle = slot == 'note'
        ? i18n.t('routine.block.note')
        : i18n.t('routine.block.$slot');
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChecklistScreen(
          objectId: routine.id,
          slot: slot,
          blockTitle: blockTitle,
          routineTitle: routineTitle,
        ),
      ),
    );
  }

  void _openMedia(
    BuildContext context,
    List<({Trace trace, int index})> entries,
    I18n i18n,
  ) {
    if (entries.isEmpty) return;
    final last = entries.last;
    final trace = last.trace;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MediaViewer(
          traceId: trace.id,
          objectId: routine.id,
          slot: trace.slot,
          files: trace.files,
          startIndex: last.index,
          blockTitle: trace.slot,
          routineTitle: routine.name.isEmpty
              ? i18n.t('routine.no_name')
              : routine.name,
        ),
      ),
    );
  }
}