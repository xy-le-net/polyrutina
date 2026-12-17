// Shared title row used by feature screens.

import 'package:polyrutina/features/settings/application/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:polyrutina/shared/presentation/bort_metrics.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';
import 'package:polyrutina/shared/presentation/control_row.dart';

class ScreenHeader extends ConsumerWidget {
  final String title;
  final String? subtitle;
  final VoidCallback? onExit;
  final String? exitCenterText;
  final bool exitSelected;
  final List<PultSpec> Function()? exitLongSubs;

  const ScreenHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onExit,
    this.exitCenterText,
    this.exitSelected = false,
    this.exitLongSubs,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bort = ref.watch(operationalLayerProvider);
    final pultState = PultScope.of(context);
    final side = pultState.smallSide;
    // ControlRow reserves the root pult's full side, not the small one.
    final rootSide = pultState.side;
    final metrics = BortMetrics.of(context, compact: true);

    final titleSize = metrics.textSize(BortTextRole.caption);
    final primarySize = metrics.textSize(BortTextRole.header);

    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 8, end: 6),
      child: ControlRow(
        rootSide: rootSide,
        alignment: AlignmentDirectional.centerStart,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: subtitle == null
                  ? Text(
                      title,
                      style: TextStyle(
                        color: bort.fg,
                        fontSize: primarySize,
                        height: 1,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            color: bort.fg,
                            fontSize: primarySize,
                            height: 1,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          subtitle!,
                          style: TextStyle(
                            color: bort.mid,
                            fontSize: titleSize,
                            height: 1,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
            ),
            // Exit control matches every other pult in size: the row
            // itself is already aligned with the root pult, so an
            // additional shrink factor would make it look stunted.
            if (onExit != null &&
                (exitLongSubs != null || exitCenterText != null))
              Pult(
                spec: PultSpec(
                  id: 'header_exit',
                  icon: Icons.keyboard_arrow_down,
                  centerText: exitCenterText,
                  selected: exitSelected,
                  onTap: onExit,
                  longSubs: exitLongSubs,
                ),
                fg: bort.fg,
                bg: bort.bg,
                signal: bort.fgsignal,
                overrideSize: side,
              ),
          ],
        ),
      ),
    );
  }
}
