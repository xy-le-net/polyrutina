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
    final side = PultScope.of(context).smallSide;
    final metrics = BortMetrics.of(context, compact: true);
    final rightHanded = bort.rightHanded;

    final titleSize = metrics.textSize(BortTextRole.caption);
    final primarySize = metrics.textSize(BortTextRole.header);

    final titleBlock = Expanded(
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
    );

    final exitPult = (onExit != null &&
            (exitLongSubs != null || exitCenterText != null))
        ? Pult(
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
          )
        : null;

    // The exit pult sits on the side the hand does not start from:
    // trailing on the right hand, leading on the left hand.
    final children = <Widget>[
      if (rightHanded) ...[titleBlock, if (exitPult != null) exitPult],
      if (!rightHanded) ...[if (exitPult != null) exitPult, titleBlock],
    ];

    return Padding(
      padding: EdgeInsets.only(bottom: 8, right: rightHanded ? 6 : 0, left: rightHanded ? 0 : 6),
      child: ControlRow(
        rootSide: side,
        alignment: rightHanded
            ? AlignmentDirectional.centerStart
            : AlignmentDirectional.centerEnd,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: children,
        ),
      ),
    );
  }
}