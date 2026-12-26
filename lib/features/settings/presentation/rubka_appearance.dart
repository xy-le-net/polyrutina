// Rubka palette and scale controls backed by ThemeStore and BortMetrics.

import 'package:polyrutina/core/localization/providers.dart';
import 'package:polyrutina/features/settings/application/providers.dart';
import 'package:polyrutina/features/settings/application/operational_layer.dart';
import 'package:polyrutina/features/settings/data/theme_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:polyrutina/shared/presentation/widgets/block.dart';
import 'package:polyrutina/shared/presentation/bort_metrics.dart';
import 'package:polyrutina/shared/presentation/sheen.dart';
import 'package:polyrutina/shared/presentation/widgets/bort_field.dart';
import 'package:polyrutina/shared/presentation/help_label.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';
import 'package:polyrutina/shared/presentation/pults/pult_tick.dart';
import 'package:polyrutina/features/settings/presentation/rubka_columns.dart';
import 'package:polyrutina/shared/presentation/widgets/action_row.dart';
import 'package:polyrutina/shared/presentation/widgets/dialog_frame.dart';
import 'package:polyrutina/shared/presentation/widgets/link_text.dart';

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
    final sheenTarget = nearestSignal(bort.bg, bort.fgsignal, bort.bgsignal);

    void set(String key, String value) => bort.set(key, value);

    final scaleRow = Padding(
      padding: EdgeInsets.symmetric(vertical: side * 0.05),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: HelpLabel(
                    helpKey: 'bort.scale',
                    text: i18n.t('bort.scale'),
                    style: TextStyle(color: fg),
                  ),
                ),
                Text(
                  '${bort.scale.toStringAsFixed(1)}×',
                  style: TextStyle(
                    color: fg,
                    fontSize: metrics.textSize(BortTextRole.caption),
                  ),
                ),
              ],
            ),
            // Value indicator: background in fg, text in bg.
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                valueIndicatorColor: fg,
                valueIndicatorTextStyle: TextStyle(
                  color: bg,
                  fontSize: metrics.textSize(BortTextRole.caption),
                ),
              ),
              child: Slider(
                value: bort.scale,
                min: OperationalLayer.minScale,
                max: OperationalLayer.maxScale,
                divisions: 12,
                label: '${bort.scale.toStringAsFixed(1)}×',
                activeColor: fgsignal,
                onChanged: (value) =>
                    bort.set('scale', value.toStringAsFixed(1)),
              ),
            ),
          ],
        ),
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
      sheen: true,
      sheenTarget: sheenTarget,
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
    final bort = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(operationalLayerProvider);
    final metrics = BortMetrics.of(context, compact: true);
    final sheenTarget = nearestSignal(bort.bg, bort.fgsignal, bort.bgsignal);
    return RubkaSectionDivider(
      title: HelpLabel(
        helpKey: 'theme.custom',
        text: text,
        style: TextStyle(
          color: mid,
          fontSize: metrics.textSize(BortTextRole.caption),
        ),
      ),
      side: side,
      color: mid,
      lineWidth: metrics.stroke,
      signal: sheenTarget,
      parity: parity,
      rightHanded: bort.rightHanded,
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
        child: RubkaColumns(
          side: side,
          rightHanded: bort.rightHanded,
          content: HelpLabel(
            helpKey: helpKey,
            text: label,
            style: TextStyle(color: fg),
            textAlign: TextAlign.end,
          ),
          controls: PultTick(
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
    final metrics = BortMetrics.of(context, compact: true);
    final captionSize = metrics.textSize(BortTextRole.caption);
    final fieldWidth =
        metrics.textSize(BortTextRole.edit) * 4.8 + metrics.fieldPadding * 2;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: RubkaColumns(
        side: side,
        rightHanded: bort.rightHanded,
        content: SizedBox(
          width: fieldWidth,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Padding(
                padding: EdgeInsets.only(top: captionSize * 0.45),
                child: BortField(
                  initial: value,
                  fg: fg,
                  readOnly: false,
                  onChanged: (v) => bort.setDraft(key, v),
                  onCommit: (v) async => bort.set(key, v),
                ),
              ),
              PositionedDirectional(
                end: metrics.fieldPadding,
                top: -captionSize * 2 / 3,
                child: Container(
                  color: bg,
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Text(
                    role,
                    style: TextStyle(color: fg, fontSize: captionSize),
                  ),
                ),
              ),
            ],
          ),
        ),
        controls: Pult(
          spec: PultSpec(
            id: 'color_$role',
            icon: Icons.color_lens_outlined,
            selected: true,
            onTap: () async {
              final selected = await _pickColor(context, role, c);
              if (selected != null) {
                bort.set(key, colorToHex(selected));
              }
            },
          ),
          fg: fg,
          bg: bg,
          signal: c,
          overrideSize: side,
        ),
      ),
    );
  }

  Future<Color?> _pickColor(
    BuildContext context,
    String role,
    Color initial,
  ) async {
    final i18n = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(i18nProvider)!;
    var hsv = HSVColor.fromColor(initial);
    return showDialog<Color>(
      context: context,
      barrierColor: Colors.transparent,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setPickerState) {
          final color = hsv.toColor();
          final metrics = BortMetrics.of(context, compact: true);

          Widget channel(
            String label,
            double value,
            double max,
            ValueChanged<double> onChanged,
          ) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$label ${value.toStringAsFixed(0)}',
                style: TextStyle(
                  color: metrics.bort.fg,
                  fontSize: metrics.smallFontSize,
                ),
              ),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: metrics.bort.fgsignal,
                  inactiveTrackColor: metrics.bort.fgsignal,
                  secondaryActiveTrackColor: metrics.bort.fgsignal,
                  thumbColor: metrics.bort.fgsignal,
                  overlayColor: Colors.transparent,
                ),
                child: Slider(
                  value: value,
                  min: 0,
                  max: max,
                  activeColor: metrics.bort.fgsignal,
                  onChanged: onChanged,
                ),
              ),
            ],
          );

          return DialogFrame(
            onDismiss: () => Navigator.of(dialogContext).pop(),
            maxWidth: MediaQuery.sizeOf(context).width * 0.9,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DialogTitle(text: role),
                SizedBox(height: metrics.unit(0.3)),
                Container(
                  width: double.infinity,
                  height: metrics.unit(1.4),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(metrics.radius * 0.5),
                  ),
                ),
                channel(
                  'H',
                  hsv.hue,
                  360,
                  (value) => setPickerState(() => hsv = hsv.withHue(value)),
                ),
                channel(
                  'S',
                  hsv.saturation * 100,
                  100,
                  (value) => setPickerState(
                    () => hsv = hsv.withSaturation(value / 100),
                  ),
                ),
                channel(
                  'V',
                  hsv.value * 100,
                  100,
                  (value) =>
                      setPickerState(() => hsv = hsv.withValue(value / 100)),
                ),
                ActionRow(
                  near: LinkText(
                    text: i18n.t('common.ok'),
                    fontSize: metrics.actionFontSize,
                    padding: metrics.actionPadding,
                    onTap: () => Navigator.of(dialogContext).pop(color),
                  ),
                  far: LinkText(
                    text: i18n.t('common.cancel'),
                    fontSize: metrics.actionFontSize,
                    padding: metrics.actionPadding,
                    onTap: () => Navigator.of(dialogContext).pop(),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}