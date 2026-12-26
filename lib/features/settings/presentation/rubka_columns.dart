// Shared column and divider layout used by Rubka settings sections.

import 'package:material_ui/material_ui.dart';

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

class RubkaSectionDivider extends StatelessWidget {
  const RubkaSectionDivider({
    super.key,
    required this.title,
    required this.side,
    required this.color,
    required this.lineWidth,
    this.signal,
    // Parent parity: the sheen strip runs against the parent's sheen.
    this.parity = 0,
    // Kept for API compatibility; the divider is symmetric (strip —
    // title — strip) so the hand does not affect its layout.
    this.rightHanded = true,
  });

  final Widget title;
  final double side;
  final Color color;
  final double lineWidth;

  // Target colour of the strip gradient; null keeps the strip flat.
  final Color? signal;
  final int parity;
  final bool rightHanded;

  @override
  Widget build(BuildContext context) {
    // Full-width divider: no column split, so the strip runs to both
    // edges of the section. The strip is a thin sheen gradient running
    // against the parent's sheen; without a signal it stays a flat line.
    final gradient = signal == null
        ? null
        : sheenGradient(
            bg: color,
            target: signal!,
            parity: parity + 1,
          );
    Widget strip() => Container(
      height: lineWidth,
      decoration: gradient == null
          ? BoxDecoration(color: color)
          : BoxDecoration(gradient: gradient),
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