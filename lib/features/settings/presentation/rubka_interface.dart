// Rubka language/layout controls backed by I18n and OperationalLayer.

import 'dart:async';

import 'package:polyrutina/core/localization/providers.dart';
import 'package:polyrutina/features/settings/application/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:polyrutina/features/settings/application/operational_layer.dart';
import 'package:polyrutina/shared/application/haptics.dart';
import 'package:polyrutina/shared/presentation/widgets/bort_field.dart';
import 'package:polyrutina/shared/presentation/bort_metrics.dart';
import 'package:polyrutina/shared/presentation/help_label.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';
import 'package:polyrutina/shared/presentation/pults/pult_tick.dart';
import 'package:polyrutina/shared/presentation/sheen.dart';
import 'package:polyrutina/features/settings/presentation/rubka_columns.dart';

class RubkaInterface extends ConsumerWidget {
  final void Function(String key, String value) onSet;
  final int parity;

  const RubkaInterface({super.key, required this.onSet, this.parity = 1});

  // Timer slots a routine card can show. `summary` is gone: its data
  // now lives inside the `note` slot (see RoutineBlockView).
  static const List<String> _slotKinds = [
    'prep',
    'transit',
    'work',
    'idle',
    'closeout',
  ];

  // Language codes with their short signs in the language itself.
  static const List<({String code, String sign})> _langs = [
    (code: 'ru', sign: 'РУ'),
    (code: 'en', sign: 'EN'),
    (code: 'la', sign: 'LA'),
    (code: 'zh', sign: '中文'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bort = ref.watch(operationalLayerProvider);
    final i18n = ref.watch(i18nProvider)!;
    final fg = bort.fg;
    final dim = bort.mid;
    final bg = bort.bg;
    final signal = bort.fgsignal;
    final side = PultScope.of(context).smallSide;
    final sheenTarget = nearestSignal(bort.bg, bort.fgsignal, bort.bgsignal);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _langRow(context, fg, dim, bg, signal, side),
        _mainScreenRow(context, fg, dim, bg, signal, side),
        _settingRow(context, 'labels_buttons', fg, dim, bg, signal, side),
        _settingRow(context, 'haptics', fg, dim, bg, signal, side),
        // The switch reads "right hand" and reflects `right_handed`
        // directly; it is on by default for the ordinary layout.
        _settingRow(
          context,
          'right_handed',
          fg,
          dim,
          bg,
          signal,
          side,
          labelText: i18n.t('bort.right_handed'),
          helpKey: 'bort.right_handed',
        ),
        _sectionTitle(
          context,
          i18n.t('bort.serial_actions'),
          'bort.serial_actions',
          dim,
          side,
          sheenTarget,
        ),
        _settingRow(
          context,
          'serial_photo',
          fg,
          dim,
          bg,
          signal,
          side,
          labelText: i18n.t('media.photo'),
        ),
        _settingRow(
          context,
          'serial_video',
          fg,
          dim,
          bg,
          signal,
          side,
          labelText: i18n.t('media.video'),
        ),
        _sectionTitle(
          context,
          i18n.t('bort.default_slots'),
          'bort.default_slots',
          dim,
          side,
          sheenTarget,
        ),
        ..._slotTicks(context, fg, dim, bg, signal, side),
      ],
    );
  }

  Widget _sectionTitle(
    BuildContext context,
    String text,
    String helpKey,
    Color dim,
    double side,
    Color sheenTarget,
  ) {
    final metrics = BortMetrics.of(context, compact: true);
    return RubkaSectionDivider(
      title: HelpLabel(
        helpKey: helpKey,
        text: text,
        style: TextStyle(
          color: dim,
          fontSize: metrics.textSize(BortTextRole.caption),
        ),
      ),
      side: side,
      color: dim,
      lineWidth: metrics.stroke,
      signal: sheenTarget,
      parity: parity,
    );
  }

  Widget _langRow(
    BuildContext context,
    Color fg,
    Color dim,
    Color bg,
    Color signal,
    double side,
  ) {
    final bort = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(operationalLayerProvider);
    final i18n = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(i18nProvider)!;

    final current = _langs.firstWhere(
      (l) => l.code == bort.lang,
      orElse: () => _langs.first,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: RubkaColumns(
        side: side,
        rightHanded: bort.rightHanded,
        content: HelpLabel(
          helpKey: 'bort.lang',
          text: i18n.t('bort.lang'),
          style: TextStyle(color: fg),
          textAlign: TextAlign.end,
        ),
        controls: Pult(
          spec: PultSpec(
            id: 'lang_current',
            icon: Icons.language,
            centerText: current.sign,
            selected: false,
            subsBuilder: () => [
              for (final lang in _langs)
                PultSpec(
                  id: 'lang_${lang.code}',
                  icon: Icons.language,
                  centerText: lang.sign,
                  label: i18n.t('lang.${lang.code}'),
                  alwaysLabel: true,
                  selected: lang.code == bort.lang,
                  onTap: lang.code == bort.lang
                      ? null
                      : () => onSet('lang', lang.code),
                ),
            ],
          ),
          fg: fg,
          bg: bg,
          signal: signal,
          overrideSize: side,
        ),
      ),
    );
  }

  // Landing screen for back/escape. Two choices: the routine list or
  // the calendar; the current one is selected in the pult.
  Widget _mainScreenRow(
    BuildContext context,
    Color fg,
    Color dim,
    Color bg,
    Color signal,
    double side,
  ) {
    final bort = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(operationalLayerProvider);
    final i18n = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(i18nProvider)!;

    // The current landing screen is signalled by the icon alone: the
    // closed pult carries no label, and its icon reflects the choice.
    final currentIcon = bort.mainScreen == 'days'
        ? Icons.calendar_month
        : Icons.checklist;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: RubkaColumns(
        side: side,
        rightHanded: bort.rightHanded,
        content: HelpLabel(
          helpKey: 'bort.main_screen',
          text: i18n.t('bort.main_screen'),
          style: TextStyle(color: fg),
          textAlign: TextAlign.end,
        ),
        controls: Pult(
          spec: PultSpec(
            id: 'main_screen_current',
            icon: currentIcon,
            selected: false,
            subsBuilder: () => [
              PultSpec(
                id: 'main_screen_routines',
                icon: Icons.checklist,
                label: i18n.t('tab.routines'),
                alwaysLabel: true,
                selected: bort.mainScreen != 'days',
                onTap: () => onSet('main_screen', 'routines'),
              ),
              PultSpec(
                id: 'main_screen_days',
                icon: Icons.calendar_month,
                label: i18n.t('tab.days'),
                alwaysLabel: true,
                selected: bort.mainScreen == 'days',
                onTap: () => onSet('main_screen', 'days'),
              ),
            ],
          ),
          fg: fg,
          bg: bg,
          signal: signal,
          overrideSize: side,
        ),
      ),
    );
  }

  List<Widget> _slotTicks(
    BuildContext context,
    Color fg,
    Color dim,
    Color bg,
    Color signal,
    double side,
  ) {
    final bort = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(operationalLayerProvider);
    final i18n = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(i18nProvider)!;
    final out = <Widget>[];
    for (final k in _slotKinds) {
      final on = bort.defaultSlots.contains(k);
      out.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: RubkaColumns(
            side: side,
            rightHanded: bort.rightHanded,
            content: Text(
              i18n.t('routine.block.$k'),
              textAlign: TextAlign.end,
              style: TextStyle(color: fg),
            ),
            controls: PultTick(
              id: 'slot_$k',
              value: on,
              binary: true,
              fg: fg,
              bg: bg,
              signal: signal,
              overrideSize: side,
              onTap: () => bort.setDefaultSlot(k, !on),
            ),
          ),
        ),
      );
    }
    return out;
  }

  Widget _settingRow(
    BuildContext context,
    String key,
    Color fg,
    Color dim,
    Color bg,
    Color signal,
    double side, {
    String? labelText,
    String? helpKey,
  }) {
    final bort = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(operationalLayerProvider);
    final i18n = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(i18nProvider)!;
    final type = OperationalLayer.settingTypes[key] ?? 'string';
    final value = bort.allAsStrings[key] ?? '';
    final label = labelText ?? i18n.t('bort.$key');
    final help = helpKey ?? 'bort.$key';

    if (type == 'string') {
      return Padding(
        padding: EdgeInsets.only(top: side * 0.05),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            HelpLabel(
              helpKey: help,
              text: label,
              style: TextStyle(color: fg),
            ),
            _settingField(context, key, type, value, fg, bg, signal, side),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: RubkaColumns(
        side: side,
        rightHanded: bort.rightHanded,
        content: HelpLabel(
          helpKey: help,
          text: label,
          style: TextStyle(color: fg),
          textAlign: TextAlign.end,
        ),
        controls: _settingField(
          context,
          key,
          type,
          value,
          fg,
          bg,
          signal,
          side,
        ),
      ),
    );
  }

  Widget _settingField(
    BuildContext context,
    String key,
    String type,
    String value,
    Color fg,
    Color bg,
    Color signal,
    double side,
  ) {
    final bort = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(operationalLayerProvider);
    final i18n = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(i18nProvider)!;

    switch (type) {
      case 'bool':
        final b = value == 'true';
        // The switch reflects the stored flag directly; `right_handed`
        // is on by default for the ordinary layout.
        final shown = b;
        if (key == 'haptics') {
          return Align(
            alignment: AlignmentDirectional.centerStart,
            child: Pult(
              spec: PultSpec(
                id: 'haptics',
                icon: Icons.vibration,
                centerText: '${bort.hapticIntensity + 1}',
                selected: b,
                longSubs: () => [
                  for (var intensity = 0; intensity <= 2; intensity++)
                    PultSpec(
                      id: 'haptic_intensity_$intensity',
                      icon: Icons.vibration,
                      label: i18n.t('haptics.level.$intensity'),
                      selected: bort.hapticIntensity == intensity,
                      onTap: () {
                        onSet('haptic_intensity', '$intensity');
                        if (bort.haptics) {
                          unawaited(triggerHapticFeedback(intensity));
                        }
                      },
                    ),
                ],
                onTap: () {
                  final enabled = !b;
                  onSet(key, enabled.toString());
                  if (enabled) {
                    unawaited(triggerHapticFeedback(bort.hapticIntensity));
                  }
                },
              ),
              fg: fg,
              bg: bg,
              signal: signal,
              overrideSize: side,
            ),
          );
        }
        return Align(
          alignment: AlignmentDirectional.centerStart,
          child: PultTick(
            id: 'bool_$key',
            value: shown,
            binary: true,
            fg: fg,
            bg: bg,
            signal: signal,
            overrideSize: side,
            onTap: () => onSet(key, (!b).toString()),
          ),
        );
      case 'theme':
      case 'string':
      default:
        return BortField(
          initial: value,
          fg: fg,
          readOnly: OperationalLayer.readOnlyKeys.contains(key),
          onChanged: (v) => bort.setDraft(key, v),
          onCommit: (v) async => onSet(key, v),
        );
    }
  }
}