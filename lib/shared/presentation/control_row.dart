// Aligns screen content with the fixed root pult across tabs.

import 'package:material_ui/material_ui.dart';

/// Row that starts after the root pult and reserves its width. The row
/// height is a lower bound, not a fixed box: a taller child (a shift
/// pult at the standard size, for instance) grows the row instead of
/// being clipped to the root pult's height.
class ControlRow extends StatelessWidget {
  // Reserved width for the root pult.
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

  // Default offset shared by the root pult placement.
  static const double defaultRootPad = 6.0;

  // Width reserved for the root pult and its gap.
  static double reserve(
    double rootSide, {
    double rootPad = defaultRootPad,
    double gap = 4.0,
  }) => rootPad + rootSide + gap;

  // Top padding that clears the root pult for a given pult side.
  static double topReserveFor(double side, {double gap = 4.0}) =>
      defaultRootPad + side + gap;

  @override
  Widget build(BuildContext context) {
    return Container(
      // Align with the root pult; callers should not add top padding.
      margin: EdgeInsetsDirectional.only(start: rootPad, top: rootPad),
      // Lower bound rather than a fixed height: taller children are not
      // squeezed. This is what fixes vertically flattened shift and
      // calendar pults that exceed the root pult's side.
      constraints: BoxConstraints(minHeight: rootSide),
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
