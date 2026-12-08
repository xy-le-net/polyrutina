// Aligns screen content with the fixed root pult across tabs.

import 'package:material_ui/material_ui.dart';

class ControlRow extends StatelessWidget {
  // Declared root-pult width.
  final double rootSide;
  // Match the root pult's screen offset.
  final double rootPad;
  // Content beside the root pult.
  final Widget? child;
  // Gap between the pult and content.
  final double gap;
  // Alignment within the remaining width.
  final AlignmentGeometry alignment;

  const ControlRow({
    super.key,
    required this.rootSide,
    this.rootPad = defaultRootPad,
    this.gap = 4.0,
    this.child,
    this.alignment = Alignment.center,
  });

  // The root pult is 25% smaller than the standard pult side.
  static const double rootSizeFactor = 0.6;
  // Default offset shared by the root pult placement.
  static const double defaultRootPad = 6.0;

  // Width reserved for the root pult and its gap.
  static double reserve(
    double rootSide, {
    double rootPad = defaultRootPad,
    double gap = 4.0,
  }) => rootPad + rootSide + gap;

  // Top padding that clears the root pult for a given standard pult side.
  static double topReserveFor(double standardSide, {double gap = 4.0}) =>
      defaultRootPad + standardSide * rootSizeFactor + gap;

  @override
  Widget build(BuildContext context) {
    return Container(
      // Align with the root pult; callers should not add top padding.
      margin: EdgeInsetsDirectional.only(start: rootPad, top: rootPad),
      // Constrain the row to the root pult's height.
      constraints: BoxConstraints.tightFor(height: rootSide),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(width: rootSide + gap),
          Expanded(
            child: Align(
              alignment: alignment,
              child: child == null
                  ? const SizedBox.shrink()
                  : SizedBox(width: double.infinity, child: child),
            ),
          ),
        ],
      ),
    );
  }
}
