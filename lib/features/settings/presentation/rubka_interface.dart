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
import 'package:polyrutina/features/settings/presentation/rubka_columns.dart';

class RubkaInterface extends ConsumerWidget {
  final void Function(String key, String value) onSet;

  const RubkaInterface({super.key, required this.onSet});

  static const List<String> _slotKinds = [
    'prep',
    'transit',
    'work',
    'idle',
    'closeout',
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _langRow(context, fg, dim, bg, signal, side),
        _settingRow(context, 'labels_buttons', fg, dim, bg, signal, side),
        _settingRow(context, 'haptics', fg, dim, bg, signal, side),
        _settingRow(context, 'left_handed', fg, dim, bg, signal, side),
        _settingRow(context, 'serial_photo', fg, dim, bg, signal, side),
        _settingRow(context, 'serial_video', fg, dim, bg, signal, side),
        _sectionTitle(context, i18n.t('bort.default_slots'), dim, side),
        ..._slotTicks(context, fg, dim, bg, signal, side),
      ],
    );
  }

  Widget _sectionTitle(
    BuildContext context,
    String text,
    Color dim,
    double side,
  ) {
    final bort = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(operationalLayerProvider);
    final metrics = BortMetrics.of(context, compact: true);
    return RubkaSectionDivider(
      title: HelpLabel(
        helpKey: 'bort.default_slots',
        text: text,
        style: TextStyle(
          color: dim,
          fontSize: metrics.textSize(BortTextRole.caption),
        ),
      ),
      side: side,
      color: dim,
      lineWidth: metrics.stroke,
      leftHanded: bort.leftHanded,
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

    const langs = <String>['ru', 'en'];
    final currentLanguage = bort.lang.toUpperCase();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: RubkaColumns(
        side: side,
        leftHanded: bort.leftHanded,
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
            centerText: currentLanguage,
            selected: true,
            subsBuilder: () => [
              for (final lang in langs)
                PultSpec(
                  id: 'lang_$lang',
                  icon: Icons.language,
                  label: i18n.t('lang.$lang'),
                  selected: lang == bort.lang,
                  onTap: lang == bort.lang ? null : () => onSet('lang', lang),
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
            leftHanded: bort.leftHanded,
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
    final type = OperationalLayer.settingTypes[key] ?? 'string';
    final value = bort.allAsStrings[key] ?? '';

    if (type == 'string') {
      return Padding(
        padding: EdgeInsets.only(top: side * 0.05),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            HelpLabel(
              helpKey: 'bort.$key',
              text: i18n.t('bort.$key'),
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
        leftHanded: bort.leftHanded,
        content: HelpLabel(
          helpKey: 'bort.$key',
          text: i18n.t('bort.$key'),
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
        if (key == 'haptics') {
          return Align(
            alignment: AlignmentDirectional.centerStart,
            child: Pult(
              spec: PultSpec(
                id: 'haptics',
                icon: Icons.vibration,
                label: '${bort.hapticIntensity + 1}',
                alwaysLabel: true,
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
            value: b,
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
