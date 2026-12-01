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
    final contentColumn = Expanded(
      flex: 3,
      child: Align(alignment: Alignment.centerRight, child: content),
    );
    final controlsColumn = Expanded(
      child: Align(alignment: Alignment.centerLeft, child: controls),
    );
    return Row(
      children: leftHanded
          ? [controlsColumn, SizedBox(width: side * 0.8), contentColumn]
          : [contentColumn, SizedBox(width: side * 0.8), controlsColumn],
    );
  }
}
