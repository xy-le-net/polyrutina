// Rubka technical panel: the list of icon contexts actually in use —
// one line per context with its current icon or sign, no variants and
// no candidate names. Routine flags come from routine_flags.dart,
// everything else from icon_contexts.dart.

import 'package:polyrutina/core/localization/providers.dart';
import 'package:polyrutina/features/settings/application/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:polyrutina/features/routines/presentation/icon_contexts.dart';
import 'package:polyrutina/features/routines/presentation/routine_flags.dart';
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

    // One line: context name, its current sign or icon, and the
    // optional bit position for flags.
    Widget row(String name, {int? bit, IconData? icon, String? sign}) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: side * 0.08),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: side * 4,
              child: Text(
                name,
                style: TextStyle(
                  color: bort.fg,
                  fontFamily: 'monospace',
                  fontSize: metrics.smallFontSize,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (bit != null) ...[
              SizedBox(
                width: side * 1.2,
                child: Text(
                  '1<<$bit',
                  style: TextStyle(
                    color: bort.mid,
                    fontFamily: 'monospace',
                    fontSize: metrics.smallFontSize,
                  ),
                ),
              ),
            ],
            SizedBox(width: side * 0.2),
            if (sign != null)
              Text(
                sign,
                style: TextStyle(
                  color: bort.fgsignal,
                  fontSize: metrics.smallFontSize * 1.4,
                ),
              )
            else if (icon != null)
              Icon(
                icon,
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

    // Flags in use: the routine flag sets (routine_flags.dart) — key
    // next to its icon. Bit positions come from the flag list order.
    final flagRows = <Widget>[];
    for (var i = 0; i < kFlagBits.length; i++) {
      flagRows.add(
        row(kFlagKeys[i], bit: _bitIndex(kFlagBits[i]), icon: kFlagIcons[i]),
      );
    }

    // Other contexts: only the current mark of each.
    final otherRows = <Widget>[];
    for (final ctx in kIconContexts) {
      if (ctx.section == 'flags') continue;
      otherRows.add(
        row(
          '${ctx.section}/${ctx.name}',
          icon: ctx.currentIcon,
          sign: ctx.currentSign,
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
          for (final r in flagRows) r,
          SizedBox(height: side * 0.2),
          for (final r in otherRows) r,
        ],
      ),
    );
  }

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
