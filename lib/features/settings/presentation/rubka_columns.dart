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
    // The columns keep their places in both hands: content on the left,
    // controls on the right. Only the alignment flips in left-handed
    // mode, so content hugs the outer edge (which is now on the right
    // for content) and the controls hug the inner edge. The previous
    // version swapped the columns and kept the alignment, pushing the
    // two columns towards opposite screen edges and leaving pults on
    // the wrong side of their sheets.
    final contentColumn = Expanded(
      flex: 3,
      child: Align(
        alignment: leftHanded
            ? AlignmentDirectional.centerStart
            : AlignmentDirectional.centerEnd,
        child: content,
      ),
    );
    final controlsColumn = Expanded(
      child: Align(
        alignment: leftHanded
            ? AlignmentDirectional.centerEnd
            : AlignmentDirectional.centerStart,
        child: controls,
      ),
    );
    return Row(
      textDirection: TextDirection.ltr,
      children: [
        contentColumn,
        SizedBox(width: side * 0.8),
        controlsColumn,
      ],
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
    this.leftHanded = false,
  });

  final Widget title;
  final double side;
  final Color color;
  final double lineWidth;
  final bool leftHanded;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: side * 0.2),
      child: RubkaColumns(
        side: side,
        leftHanded: leftHanded,
        content: Row(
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
        controls: const SizedBox.shrink(),
      ),
    );
  }
}
