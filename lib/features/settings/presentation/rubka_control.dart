// Rubka timer and shift controls backed by OperationalLayer state.

import 'package:polyrutina/core/localization/providers.dart';
import 'package:polyrutina/features/settings/application/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:polyrutina/shared/presentation/widgets/block.dart';
import 'package:polyrutina/shared/presentation/bort_metrics.dart';
import 'package:polyrutina/shared/application/format.dart';
import 'package:polyrutina/shared/presentation/help_label.dart';
import 'package:polyrutina/shared/presentation/sheen.dart';
import 'package:polyrutina/shared/presentation/widgets/link_text.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';
import 'package:polyrutina/shared/presentation/pults/pult_tick.dart';
import 'package:polyrutina/features/settings/presentation/action_dialog.dart';
import 'package:polyrutina/features/settings/presentation/rubka_columns.dart';

class RubkaControl extends ConsumerWidget {
  final int parity;

  const RubkaControl({super.key, this.parity = 2});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bort = ref.watch(operationalLayerProvider);
    final i18n = ref.watch(i18nProvider)!;
    final fg = bort.fg;
    final mid = bort.mid;
    final bg = bort.bg;
    final fgsignal = bort.fgsignal;
    final side = PultScope.of(context).smallSide;

    final metrics = BortMetrics.of(context, compact: true);
    final titleSize = metrics.textSize(
      bort.blockControl ? BortTextRole.caption : BortTextRole.header,
    );
    final markSize = metrics.textSize(BortTextRole.caption);
    final pad = side * bort.kFramePad;
    final gap = side * bort.kBlockGap;
    final strokeW = side * bort.kStroke;
    final radiusW = side * bort.kRadius;
    final sheenTarget = nearestSignal(bort.bg, bort.fgsignal, bort.bgsignal);

    final rowPad = EdgeInsets.symmetric(vertical: side * 0.1);

    Widget row({
      required String helpKey,
      required String label,
      required Widget control,
    }) {
      return Padding(
        padding: rowPad,
        child: RubkaColumns(
          side: side,
          rightHanded: bort.rightHanded,
          content: HelpLabel(
            helpKey: helpKey,
            text: label,
            style: TextStyle(color: fg),
            textAlign: TextAlign.end,
          ),
          controls: control,
        ),
      );
    }

    final bortRow = Padding(
      padding: rowPad,
      child: RubkaColumns(
        side: side,
        rightHanded: bort.rightHanded,
        content: HelpLabel(
          helpKey: 'bort.bort',
          text: i18n.t('bort.bort'),
          style: TextStyle(color: fg),
          textAlign: TextAlign.end,
        ),
        controls: LinkText(
          text: bort.bortTime <= 0
              ? '0${i18n.t('time.m')}'
              : fmtTime(bort.bortTime, i18n.t),
          fontSize: metrics.textSize(BortTextRole.base),
          fontFamily: 'monospace',
          onTap: () => showTimeHistory(context, key: 'bort'),
        ),
      ),
    );

    final shiftTimeStr = bort.shiftSecondsNow(0) <= 0
        ? '0${i18n.t('time.m')}'
        : fmtTime(bort.shiftSecondsNow(0), i18n.t);

    final shiftLabel = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        HelpLabel(
          helpKey: 'bort.shift',
          text: i18n.t('bort.shift'),
          style: TextStyle(color: fg),
        ),
        if (bort.shiftEnabled) ...[
          Text(
            ' (',
            style: TextStyle(color: fgsignal, fontFamily: 'monospace'),
          ),
          LinkText(
            text: shiftTimeStr,
            fontSize: metrics.textSize(BortTextRole.base),
            fontFamily: 'monospace',
            onTap: () => showTimeHistory(context, key: 'shift'),
          ),
          Text(
            ')',
            style: TextStyle(color: fgsignal, fontFamily: 'monospace'),
          ),
        ],
      ],
    );

    final shiftRow = Padding(
      padding: rowPad,
      child: RubkaColumns(
        side: side,
        rightHanded: bort.rightHanded,
        content: Align(
          alignment: AlignmentDirectional.centerEnd,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerEnd,
            child: shiftLabel,
          ),
        ),
        controls: PultTick(
          id: 'shift_enabled',
          value: bort.shiftEnabled,
          binary: true,
          fg: fg,
          bg: bg,
          signal: fgsignal,
          overrideSize: side,
          onTap: () => bort.setBool('shift_enabled', !bort.shiftEnabled),
        ),
      ),
    );

    final mutexes = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RubkaSectionDivider(
          title: HelpLabel(
            helpKey: 'bort.mutexes',
            text: i18n.t('bort.mutexes'),
            style: TextStyle(
              color: mid,
              fontSize: metrics.textSize(BortTextRole.caption),
            ),
          ),
          side: side,
          color: mid,
          lineWidth: strokeW,
          signal: sheenTarget,
          parity: parity,
          rightHanded: bort.rightHanded,
        ),
        row(
          helpKey: 'bort.mutex_routines',
          label: i18n.t('bort.mutex_routines'),
          control: Align(
            alignment: AlignmentDirectional.centerStart,
            child: PultTick(
              id: 'mutex_routines',
              value: bort.mutexRoutines,
              binary: true,
              fg: fg,
              bg: bg,
              signal: fgsignal,
              overrideSize: side,
              onTap: () => bort.setBool('mutex_routines', !bort.mutexRoutines),
            ),
          ),
        ),
        row(
          helpKey: 'bort.mutex_slots',
          label: i18n.t('bort.mutex_slots'),
          control: Align(
            alignment: AlignmentDirectional.centerStart,
            child: PultTick(
              id: 'mutex_slots',
              value: bort.mutexSlots,
              binary: true,
              fg: fg,
              bg: bg,
              signal: fgsignal,
              overrideSize: side,
              onTap: () => bort.setBool('mutex_slots', !bort.mutexSlots),
            ),
          ),
        ),
        if (bort.shiftEnabled)
          row(
            helpKey: 'bort.mutex_shift',
            label: i18n.t('bort.mutex_shift'),
            control: Align(
              alignment: AlignmentDirectional.centerStart,
              child: PultTick(
                id: 'mutex_shift',
                value: bort.mutexShift,
                binary: true,
                fg: fg,
                bg: bg,
                signal: fgsignal,
                overrideSize: side,
                onTap: () => bort.setBool('mutex_shift', !bort.mutexShift),
              ),
            ),
          ),
      ],
    );

    return Block(
      title: i18n.t('block.control'),
      collapsed: !bort.blockControl,
      onToggleCollapsed: () =>
          bort.setBool('block_control', !bort.blockControl),
      bg: bg,
      dim: mid,
      fg: fg,
      signal: fgsignal,
      titleColor: fgsignal,
      titleSize: titleSize,
      expandMarkSize: markSize,
      pad: pad,
      gap: gap,
      strokeW: strokeW,
      radiusW: radiusW,
      parity: parity,
      sheen: true,
      sheenTarget: sheenTarget,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [bortRow, shiftRow, mutexes],
      ),
    );
  }
}