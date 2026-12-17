// Shared column and divider layout used by Rubka settings sections.

import 'package:material_ui/material_ui.dart';

class RubkaColumns extends StatelessWidget {
  const RubkaColumns({
    super.key,
    required this.content,
    required this.controls,
    required this.side,
    this.leftHanded = false,
  });

  final Widget content;
  final Widget controls;
  final double side;
  final bool leftHanded;

  @override
  Widget build(BuildContext context) {
    // Left-handed mode swaps the columns; the alignments stay put.
    // Under RTL `centerStart` reads as the right edge and `centerEnd`
    // as the left, so keeping both aligns makes the pults and labels
    // hug the same central gap in both hands: the pult sits on the
    // side its sheet expects, and the label lines up with it.
    final contentColumn = Expanded(
      flex: 3,
      child: Align(alignment: AlignmentDirectional.centerEnd, child: content),
    );
    final controlsColumn = Expanded(
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: controls,
      ),
    );
    return Row(
      textDirection: TextDirection.ltr,
      children: leftHanded
          ? [controlsColumn, SizedBox(width: side * 0.8), contentColumn]
          : [contentColumn, SizedBox(width: side * 0.8), controlsColumn],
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
    // Kept for API compatibility; the divider is symmetric (line —
    // title — line) so the hand does not affect its layout.
    this.leftHanded = false,
  });

  final Widget title;
  final double side;
  final Color color;
  final double lineWidth;
  final bool leftHanded;

  @override
  Widget build(BuildContext context) {
    // Full-width divider: no column split, so the line runs to both
    // edges of the section.
    return Padding(
      padding: EdgeInsets.symmetric(vertical: side * 0.2),
      child: Row(
        children: [
          Expanded(
            child: Container(height: lineWidth, color: color),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: side * 0.2),
            child: title,
          ),
          Expanded(
            child: Container(height: lineWidth, color: color),
          ),
        ],
      ),
    );
  }
}
