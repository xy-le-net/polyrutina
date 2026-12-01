import 'dart:async';

import 'package:polyrutina/core/localization/providers.dart';
import 'package:polyrutina/features/settings/application/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:polyrutina/features/settings/application/operational_layer.dart';
import 'package:polyrutina/shared/presentation/widgets/bort_field.dart';
import 'package:polyrutina/shared/presentation/bort_metrics.dart';
import 'package:polyrutina/shared/presentation/help_label.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';
import 'package:polyrutina/shared/presentation/pults/pult_tick.dart';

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
    return Padding(
      padding: EdgeInsets.only(top: side * 0.3, bottom: side * 0.1),
      child: HelpLabel(
        helpKey: 'bort.default_slots',
        text: text,
        style: TextStyle(
          color: dim,
          fontSize: BortMetrics.of(
            context,
            compact: true,
          ).textSize(BortTextRole.caption),
        ),
      ),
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

    const langs = <(String, String)>[('ru', 'lang.ru'), ('en', 'lang.en')];
    const shortNames = {'ru': 'РУ', 'en': 'EN'};

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Align(
              alignment: Alignment.centerLeft,
              child: HelpLabel(
                helpKey: 'bort.lang',
                text: i18n.t('bort.lang'),
                style: TextStyle(color: fg),
              ),
            ),
          ),
          Expanded(
            flex: 1,
            child: Align(
              alignment: bort.leftHanded
                  ? AlignmentDirectional.centerEnd
                  : AlignmentDirectional.centerStart,
              child: Pult(
                spec: PultSpec(
                  id: 'lang',
                  icon: Icons.language,
                  centerText: shortNames[bort.lang],
                  label: i18n.t('lang.${bort.lang}'),
                  alwaysLabel: true,
                  subsBuilder: () {
                    final out = <PultSpec>[];
                    for (final l in langs) {
                      if (l.$1 == bort.lang) continue;
                      out.add(
                        PultSpec(
                          id: 'lang_${l.$1}',
                          icon: Icons.language,
                          centerText: shortNames[l.$1],
                          label: i18n.t(l.$2),
                          alwaysLabel: true,
                          onTap: () => onSet('lang', l.$1),
                        ),
                      );
                    }
                    return out;
                  },
                ),
                fg: fg,
                bg: bg,
                signal: signal,
                overrideSize: side,
              ),
            ),
          ),
        ],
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
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    i18n.t('routine.block.$k'),
                    style: TextStyle(color: fg),
                  ),
                ),
              ),
              Expanded(
                flex: 1,
                child: Align(
                  alignment: bort.leftHanded
                      ? AlignmentDirectional.centerStart
                      : AlignmentDirectional.centerEnd,
                  child: PultTick(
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
            ],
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
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Align(
              alignment: Alignment.centerLeft,
              child: HelpLabel(
                helpKey: 'bort.$key',
                text: i18n.t('bort.$key'),
                style: TextStyle(color: fg),
              ),
            ),
          ),
          Expanded(
            flex: 1,
            child: Align(
              alignment: bort.leftHanded
                  ? AlignmentDirectional.centerStart
                  : AlignmentDirectional.centerEnd,
              child: _settingField(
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
          ),
        ],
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

    switch (type) {
      case 'bool':
        final b = value == 'true';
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
            onTap: () {
              final enabled = !b;
              onSet(key, enabled.toString());
              if (key == 'haptics' && enabled) {
                unawaited(HapticFeedback.vibrate());
              }
            },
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
