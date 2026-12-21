// Rubka technical panel: lists icon contexts (flags, Rubka, list,
// plate, block, root) with their current mark and proposed variants,
// so the icon for each place can be picked visually.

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

    // Group the contexts by section, preserving the catalogue order.
    final sections = <String, List<IconContext>>{};
    for (final ctx in kIconContexts) {
      sections.putIfAbsent(ctx.section, () => []).add(ctx);
    }

    Widget cell(IconCandidate c, {required bool current}) {
      final color = current ? bort.fgsignal : bort.fg;
      final glyph = c.sign != null
          ? Text(
              c.sign!,
              style: TextStyle(color: color, fontSize: titleSize * 1.6),
            )
          : Icon(c.icon, color: color, size: titleSize * 1.6);
      return Container(
        padding: EdgeInsets.symmetric(
          horizontal: side * 0.18,
          vertical: side * 0.1,
        ),
        decoration: BoxDecoration(
          border: Border.all(
            color: current ? bort.fgsignal : bort.mid,
            width: strokeW * (current ? 2 : 1),
          ),
          borderRadius: BorderRadius.circular(radiusW * 0.4),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            glyph,
            SizedBox(height: side * 0.06),
            Text(
              c.label,
              style: TextStyle(
                color: current ? bort.fgsignal : bort.mid,
                fontSize: metrics.smallFontSize,
                fontFamily: 'monospace',
              ),
            ),
          ],
        ),
      );
    }

    Widget sectionHeader(String section) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: side * 0.2),
        child: Row(
          children: [
            Expanded(child: Container(height: strokeW, color: bort.mid)),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: side * 0.2),
              child: Text(
                section,
                style: TextStyle(
                  color: bort.mid,
                  fontSize: metrics.smallFontSize,
                  fontFamily: 'monospace',
                ),
              ),
            ),
            Expanded(child: Container(height: strokeW, color: bort.mid)),
          ],
        ),
      );
    }

    Widget contextRow(IconContext ctx) {
      final header = Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            ctx.name,
            style: TextStyle(
              color: bort.fg,
              fontFamily: 'monospace',
              fontSize: metrics.smallFontSize,
            ),
          ),
          if (ctx.bit != null) ...[
            SizedBox(width: side * 0.2),
            Text(
              '1<<${_bitIndex(ctx.bit!)}',
              style: TextStyle(
                color: bort.mid,
                fontFamily: 'monospace',
                fontSize: metrics.smallFontSize,
              ),
            ),
          ],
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
      );

      return Padding(
        padding: EdgeInsets.symmetric(vertical: side * 0.15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            header,
            SizedBox(height: side * 0.1),
            Wrap(
              spacing: side * 0.12,
              runSpacing: side * 0.12,
              children: [
                for (final s in ctx.signs)
                  cell(s, current: s.sign == ctx.currentSign),
                for (final ic in ctx.icons)
                  cell(ic, current: ic.icon == ctx.currentIcon),
              ],
            ),
          ],
        ),
      );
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
            sectionHeader(entry.key),
            for (final ctx in entry.value) contextRow(ctx),
          ],
        ],
      ),
    );
  }

  // Bit position of a single-bit mask, for the `1<<N` label.
  static int _bitIndex(int mask) {
    var n = 0;
    var v = mask;
    while (v > 1) {
      v >>= 1;
      n++;
    }
    return n;
  }
}