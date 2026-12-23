// Aligns screen content with the fixed root pult across tabs.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:polyrutina/features/settings/application/providers.dart';

/// Row that starts after the root pult and reserves its width. The row
/// height is a lower bound, not a fixed box: a taller child (a shift
/// pult at the standard size, for instance) grows the row instead of
/// being clipped to the root pult's height.
///
/// The reserve sits on the left for the right hand and on the right
/// for the left hand; the hand is read from the settings layer, so the
/// row does not depend on the ambient Directionality (which stays LTR).
class ControlRow extends ConsumerWidget {
  // Reserved width for the root pult (the root pult's own side, not the
  // small side — callers must pass the full side to avoid the title
  // sliding under the pult).
  final double rootSide;
  // Match the root pult's screen offset.
  final double rootPad;
  // Content beside the root pult.
  final Widget? child;
  // Gap between the pult and content.
  final double gap;
  // Alignment within the remaining width (LTR: start = left, end =
  // right; the hand swaps the reserve side, not this alignment).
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
  Widget build(BuildContext context, WidgetRef ref) {
    final rightHanded = ref.watch(operationalLayerProvider).rightHanded;

    final spacer = SizedBox(width: rootSide + gap);
    final content = Expanded(
      child: Align(
        alignment: alignment,
        child: child == null
            ? const SizedBox.shrink()
            : SizedBox(width: double.infinity, child: child),
      ),
    );

    return Container(
      // Mirror the pult offset: pad on the left for the right hand,
      // on the right for the left hand.
      margin: EdgeInsets.only(
        left: rightHanded ? rootPad : 0,
        right: rightHanded ? 0 : rootPad,
        top: rootPad,
      ),
      // Lower bound rather than a fixed height: taller children are not
      // squeezed.
      constraints: BoxConstraints(minHeight: rootSide),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: rightHanded ? [spacer, content] : [content, spacer],
      ),
    );
  }
}