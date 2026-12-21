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
import 'package:polyrutina/shared/presentation/frame.dart';
import 'package:polyrutina/features/routines/presentation/routine_flags.dart';
import 'package:polyrutina/features/routines/presentation/timer_text.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';
import 'package:polyrutina/shared/presentation/pults/pult_tick.dart';

/// Sign shown next to an edited time (see RoutineBlockView).
const String _correctionSign = '¶';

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

  const RoutinePlate({
    super.key,
    required this.routine,
    required this.onTap,
    required this.onLongPress,
    required this.onChanged,
    this.onEditSchedule,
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

    // A routine with any manually edited block marks its total time.
    final anyEdited = routine.blocks.any((b) => b.timeEdited);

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
    // Trace chips share the caption size with the block rows, so a
    // counter on the plate matches the symbols inside a slot.
    final dateSize = metrics.textSize(BortTextRole.caption);
    final numberSize = metrics.textSize(BortTextRole.caption);
    final pultSide = side;
    final strokeW = side * bort.kStroke;
    final radiusW = side * bort.kRadius;
    final framePad = side * bort.kFramePad * 0.6;
    final hasTicker = routine.hasTicker;
    // Completed and deleted routines paint their ticker in the soft
    // colour, so live work stands out in the list.
    final tickerColor = (routine.completed || routine.deleted)
        ? textSoft
        : textMain;

    // Collect which trace kinds are present and group media by kind
    // for the plate chips. Text and checklist are boolean flags; media
    // stays grouped by kind so each present kind gets its own chip.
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
    if (routine.deleted) {
      // Tombstone: the pult restores the routine; opening the card for
      // inspection happens on a plain tap on the plate itself.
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

    // For a tombstone the right control is always the restore pult,
    // regardless of whether the routine ever had a ticker. Live
    // routines keep the completion tick when there is no ticker.
    final rightControlFallback = routine.deleted
        ? Pult(
            spec: PultSpec(
              id: 'list_restore_${routine.id}',
              icon: Icons.restore,
              confirm: true,
              onTap: pulseTap,
            ),
            fg: tickerColor,
            bg: plateBg,
            signal: accent,
            overrideSize: pultSide,
          )
        : PultTick(
            id: 'list_complete_${routine.id}',
            value: routine.completed,
            binary: true,
            fg: tickerColor,
            bg: plateBg,
            signal: accent,
            overrideSize: pultSide,
            onTap: () => routineLayer.setCompleted(
              readProvider(context, journalLayerProvider),
              routine.id,
              !routine.completed,
            ),
          );
    final completionTick = rightControlFallback;
    final rightControl = hasTicker
        ? Pult(
            spec: PultSpec(
              id: 'routine_${routine.id}',
              icon: pulseIcon,
              selected: false,
              // Restoring is destructive to the tombstone marker, so
              // it asks for a second tap.
              confirm: routine.deleted,
              onTap: pulseTap,
              onLongPress: onLongPress,
            ),
            fg: tickerColor,
            bg: plateBg,
            signal: accent,
            overrideSize: pultSide,
          )
        : completionTick;

    // The flags column appears only when a live flag bit is set. Bits
    // kept for the journal (disputable, anchored, correction, ...) do
    // not paint the column: an empty plate with an accent rim used to
    // show up for routines that only carried such bits.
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

    // First line: ticker pult with its time. Second line: one row of
    // trace and media signs. The row order is fixed, so the plate
    // keeps a stable height across routines. In right-handed mode the
    // time sits to the left of the pult; in left-handed mode it sits
    // to the right. The row opts out of the mirror and places the
    // children explicitly. An edited total carries the correction sign
    // next to its time.
    final tickerRow = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      textDirection: TextDirection.ltr,
      children: [
        if (bort.leftHanded && hasTicker) ...[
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
          ),
          if (anyEdited) ...[
            SizedBox(width: dateSize * 0.15),
            Text(
              _correctionSign,
              style: TextStyle(color: accent, fontSize: dateSize),
            ),
          ],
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
            ),
            if (anyEdited) ...[
              SizedBox(width: dateSize * 0.15),
              Text(
                _correctionSign,
                style: TextStyle(color: accent, fontSize: dateSize),
              ),
            ],
            SizedBox(width: dateSize * 0.4),
          ],
          rightControl,
        ],
      ],
    );

    // One chip per present trace kind and per present media kind,
    // laid out in a single row. Text and checklist chips open the
    // card; a checklist chip opens the last open checklist instead. A
    // media chip opens the viewer at the last file of its kind. Only a
    // checklist with open items is signal-coloured.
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

    // Date line with an optional repeat mark before the date. The mark
    // opens the schedule editor (the routine card with the date field
    // focused), and is signal-coloured like a link.
    Widget scheduleLabel() {
      final label = routine.scheduledAt != null
          ? Container(
              padding: EdgeInsets.symmetric(
                horizontal: dateSize * 0.3,
                vertical: dateSize * 0.1,
              ),
              decoration: BoxDecoration(
                border: Border.all(color: scheduleColor, width: strokeW * 2),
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

  // Plate trace pointer: one LinkText, no count, opens media when
  // present, otherwise the plate's own tap. Keeps the chip plate for
  // visual consistency with the routine row, but the label is empty.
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

  // Opens the last open checklist (the one with unanswered items) in
  // the slot where it lives, or falls back to the routine card when
  // every checklist is closed.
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
      if (hasOpen) target = t; // later checklists win — the last open one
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

  // Media chip opens the viewer at the last file of its kind.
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