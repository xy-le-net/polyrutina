// Shared column and divider layout used by Rubka settings sections.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:polyrutina/features/settings/application/providers.dart';
import 'package:polyrutina/shared/presentation/bort_metrics.dart';
import 'package:polyrutina/shared/presentation/sheen.dart';

class RubkaColumns extends StatelessWidget {
  const RubkaColumns({
    super.key,
    required this.content,
    required this.controls,
    required this.side,
    this.rightHanded = true,
  });

  final Widget content;
  final Widget controls;
  final double side;
  final bool rightHanded;

  @override
  Widget build(BuildContext context) {
    // The content column takes three parts, the controls one. For the
    // right hand the content goes first (left), the controls trail
    // (right); for the left hand the columns swap. Text direction stays
    // LTR.
    final contentColumn = Expanded(
      flex: 3,
      child: Align(alignment: Alignment.centerRight, child: content),
    );
    final controlsColumn = Expanded(
      child: Align(alignment: Alignment.centerLeft, child: controls),
    );
    return Row(
      textDirection: TextDirection.ltr,
      children: rightHanded
          ? [contentColumn, SizedBox(width: side * 0.8), controlsColumn]
          : [controlsColumn, SizedBox(width: side * 0.8), contentColumn],
    );
  }
}

class RubkaSectionDivider extends ConsumerWidget {
  const RubkaSectionDivider({
    super.key,
    required this.title,
    required this.side,
    // Parent parity: the sheen strip runs against the parent's sheen.
    this.parity = 0,
    // Kept for API compatibility; the divider is symmetric (strip —
    // title — strip) so the hand does not affect its layout.
    this.rightHanded = true,
  });

  final Widget title;
  final double side;
  final int parity;
  final bool rightHanded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The strip is 0.1em thick and takes the signal sheen pair and
    // range, running against the parent's sheen.
    final bort = ref.watch(operationalLayerProvider);
    final metrics = BortMetrics.of(context, compact: true);
    final thickness = metrics.textSize(BortTextRole.base) * 0.1;
    final gradient = sheenGradient(
      from: bort.bg,
      to: bort.bgsignal,
      parity: parity + 1,
      insetStart: bort.sheenSignalStart,
      insetEnd: bort.sheenSignalEnd,
    );
    Widget strip() => Container(
      height: thickness,
      decoration: BoxDecoration(gradient: gradient),
    );
    return Padding(
      padding: EdgeInsets.symmetric(vertical: side * 0.2),
      child: Row(
        children: [
          Expanded(child: strip()),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: side * 0.2),
            child: title,
          ),
          Expanded(child: strip()),
        ],
      ),
    );
  }
}