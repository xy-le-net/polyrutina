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
    final contentColumn = Flexible(
      flex: 3,
      fit: FlexFit.loose,
      child: Align(alignment: Alignment.centerRight, child: content),
    );
    final controlsColumn = Flexible(
      fit: FlexFit.loose,
      child: Align(alignment: Alignment.centerLeft, child: controls),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: leftHanded
          ? [controlsColumn, SizedBox(width: side * 0.8), contentColumn]
          : [contentColumn, SizedBox(width: side * 0.8), controlsColumn],
    );
  }
}
