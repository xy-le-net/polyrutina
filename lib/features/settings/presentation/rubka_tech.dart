// Rubka technical panel: placeholder block. The icon catalogue is
// parked; the block shows a single label «потрачено» and nothing else.

import 'package:polyrutina/core/localization/providers.dart';
import 'package:polyrutina/features/settings/application/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:polyrutina/shared/presentation/bort_metrics.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';
import 'package:polyrutina/shared/presentation/widgets/block.dart';

class RubkaTech extends ConsumerStatefulWidget {
  final int parity;

  const RubkaTech({super.key, this.parity = 5});

  @override
  ConsumerState<RubkaTech> createState() => _RubkaTechState();
}

class _RubkaTechState extends ConsumerState<RubkaTech> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final bort = ref.watch(operationalLayerProvider);
    final i18n = ref.watch(i18nProvider)!;
    final side = PultScope.of(context).smallSide;
    final metrics = BortMetrics.of(context, compact: true);
    final titleSize = metrics.textSize(
      _open ? BortTextRole.caption : BortTextRole.header,
    );
    final markSize = metrics.textSize(BortTextRole.caption);
    final pad = side * bort.kFramePad;
    final gap = side * bort.kBlockGap;
    final strokeW = side * bort.kStroke;
    final radiusW = side * bort.kRadius;

    return Block(
      title: i18n.t('block.tech'),
      collapsed: !_open,
      onToggleCollapsed: () => setState(() => _open = !_open),
      bg: bort.bg,
      dim: bort.mid,
      fg: bort.fg,
      signal: bort.fgsignal,
      titleColor: bort.fgsignal,
      titleSize: titleSize,
      expandMarkSize: markSize,
      pad: pad,
      gap: gap,
      strokeW: strokeW,
      radiusW: radiusW,
      parity: widget.parity,
      child: Text(
        '«потрачено»',
        style: TextStyle(
          color: bort.mid,
          fontFamily: 'monospace',
          fontSize: metrics.smallFontSize,
        ),
      ),
    );
  }
}