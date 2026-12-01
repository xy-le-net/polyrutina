import 'package:polyrutina/core/localization/providers.dart';
import 'package:polyrutina/features/settings/application/providers.dart';
import 'package:polyrutina/features/settings/data/theme_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:polyrutina/shared/presentation/widgets/block.dart';
import 'package:polyrutina/shared/presentation/bort_metrics.dart';
import 'package:polyrutina/shared/presentation/widgets/bort_field.dart';
import 'package:polyrutina/shared/presentation/help_label.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';
import 'package:polyrutina/shared/presentation/pults/pult_tick.dart';

class RubkaAppearance extends ConsumerWidget {
  final int parity;

  const RubkaAppearance({super.key, this.parity = 1});

  static const List<String> _roles = [
    'bgsignal',
    'bg',
    'mid',
    'fg',
    'fgsignal',
  ];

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
      bort.blockAppearance ? BortTextRole.caption : BortTextRole.header,
    );
    final markSize = metrics.textSize(BortTextRole.caption);
    final pad = side * bort.kFramePad;
    final gap = side * bort.kBlockGap;
    final strokeW = side * bort.kStroke;
    final radiusW = side * bort.kRadius;

    void set(String key, String value) => bort.set(key, value);

    final scaleRow = Padding(
      padding: EdgeInsets.symmetric(vertical: side * 0.05),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          HelpLabel(
            helpKey: 'bort.scale',
            text: i18n.t('bort.scale'),
            style: TextStyle(color: fg),
          ),
          BortField(
            initial: bort.scale.toStringAsFixed(2),
            fg: fg,
            readOnly: false,
            onChanged: (v) => bort.setDraft('scale', v),
            onCommit: (v) async => set('scale', v),
          ),
        ],
      ),
    );

    return Block(
      title: i18n.t('block.appearance'),
      collapsed: !bort.blockAppearance,
      onToggleCollapsed: () =>
          set('block_appearance', (!bort.blockAppearance).toString()),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          scaleRow,
          _themeRow(context, fg, mid, bg, fgsignal, side),
          if (bort.themeCustom) ...[
            _sectionTitle(context, i18n.t('theme.custom'), mid, side),
            for (final role in _roles)
              _colorRow(context, 'custom', role, fg, mid, bg, fgsignal, side),
          ],
        ],
      ),
    );
  }

  Widget _sectionTitle(
    BuildContext context,
    String text,
    Color mid,
    double side,
  ) {
    return Padding(
      padding: EdgeInsets.only(top: side * 0.3, bottom: side * 0.1),
      child: HelpLabel(
        helpKey: 'theme.custom',
        text: text,
        style: TextStyle(
          color: mid,
          fontSize: BortMetrics.of(
            context,
            compact: true,
          ).textSize(BortTextRole.caption),
        ),
      ),
    );
  }

  Widget _themeRow(
    BuildContext context,
    Color fg,
    Color mid,
    Color bg,
    Color fgsignal,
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

    Widget toggle({
      required String id,
      required String helpKey,
      required String label,
      required bool value,
      required VoidCallback onTap,
    }) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: Align(
                alignment: Alignment.centerLeft,
                child: HelpLabel(
                  helpKey: helpKey,
                  text: label,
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
                  id: id,
                  value: value,
                  binary: true,
                  fg: fg,
                  bg: bg,
                  signal: fgsignal,
                  overrideSize: side,
                  onTap: onTap,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        toggle(
          id: 'theme_custom',
          helpKey: 'theme.custom',
          label: i18n.t('theme.custom'),
          value: bort.themeCustom,
          onTap: () => bort.setBool('theme_custom', !bort.themeCustom),
        ),
        toggle(
          id: 'theme_night',
          helpKey: 'theme.night',
          label: i18n.t('theme.night'),
          value: bort.themeNight,
          onTap: () => bort.setBool('theme_night', !bort.themeNight),
        ),
        toggle(
          id: 'theme_auto',
          helpKey: 'theme.auto',
          label: i18n.t('theme.auto'),
          value: bort.themeAuto,
          onTap: () => bort.setBool('theme_auto', !bort.themeAuto),
        ),
      ],
    );
  }

  Widget _colorRow(
    BuildContext context,
    String themeName,
    String role,
    Color fg,
    Color mid,
    Color bg,
    Color fgsignal,
    double side,
  ) {
    final bort = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(operationalLayerProvider);
    final key = 'theme.$themeName.$role';
    final value = bort.allAsStrings[key] ?? '';
    final c = parseColor(value) ?? Colors.transparent;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(role, style: TextStyle(color: fg)),
          Row(
            children: [
              Expanded(
                child: BortField(
                  initial: value,
                  fg: fg,
                  readOnly: false,
                  onChanged: (v) => bort.setDraft(key, v),
                  onCommit: (v) async => bort.set(key, v),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: c,
                  border: Border.all(color: fg),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
