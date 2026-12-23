// Rubka technical panel: the list of icon contexts actually in use —
// one line per context with its current icon or sign, no variants and
// no candidate names. Everything comes from icon_contexts.dart: flags,
// tallies, root pult, Rubka, list, plate, block.

import 'package:polyrutina/core/localization/providers.dart';
import 'package:polyrutina/features/settings/application/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:polyrutina/features/routines/presentation/icon_contexts.dart';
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

    // One line: context name (section/name for non-flags, the plain
    // flag name for flags) and its current icon or sign.
    Widget row(IconContext ctx) {
      final label = ctx.section == 'flags'
          ? ctx.name
          : '${ctx.section}/${ctx.name}';
      return Padding(
        padding: EdgeInsets.symmetric(vertical: side * 0.08),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: side * 5,
              child: Text(
                label,
                style: TextStyle(
                  color: bort.fg,
                  fontFamily: 'monospace',
                  fontSize: metrics.smallFontSize,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            SizedBox(width: side * 0.2),
            if (ctx.currentSign != null)
              Text(
                ctx.currentSign!,
                style: TextStyle(
                  color: bort.fgsignal,
                  fontSize: metrics.smallFontSize * 1.4,
                ),
              )
            else if (ctx.currentIcon != null)
              Icon(
                ctx.currentIcon,
                color: bort.fgsignal,
                size: metrics.smallFontSize * 1.4,
              )
            else
              Text(
                i18n.t('tech.hidden'),
                style: TextStyle(
                  color: bort.mid,
                  fontSize: metrics.smallFontSize,
                ),
              ),
          ],
        ),
      );
    }

    // Group by section, preserving the catalogue order.
    final sections = <String, List<IconContext>>{};
    for (final ctx in kIconContexts) {
      sections.putIfAbsent(ctx.section, () => []).add(ctx);
    }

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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final entry in sections.entries) ...[
            Padding(
              padding: EdgeInsets.symmetric(vertical: side * 0.12),
              child: Text(
                entry.key,
                style: TextStyle(
                  color: bort.mid,
                  fontFamily: 'monospace',
                  fontSize: metrics.smallFontSize,
                ),
              ),
            ),
            for (final ctx in entry.value) row(ctx),
          ],
        ],
      ),
    );
  }
}