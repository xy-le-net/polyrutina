// Shared mosaic for pult-sized tiles: it either leans towards a column
// (short lists stack, longer ones fill a two-column strip) or towards a
// row (short lists run horizontally, longer ones fill a single row and
// wrap onto the next line when the parent narrows).

import 'package:material_ui/material_ui.dart';

/// Direction a mosaic leans towards when the short list does not fit.
/// `column` fills two tiles per line, top to bottom; `row` fills the
/// available width on one line, wrapping to the next line if needed.
enum PultMosaicAxis { column, row }

/// Arranges pult-sized tiles. Up to [stackLimit] children keep a plain
/// column or row, depending on [axis]. Beyond that:
///
/// - in [PultMosaicAxis.column], the tiles fill a two-tile wide strip,
///   left to right then top to bottom — a column of rows;
/// - in [PultMosaicAxis.row], the tiles fill a single line, left to
///   right, wrapping onto the next line when the parent narrows.
///
/// `Block` caps its trailing column at a third of the body width; when
/// a mosaic does not fit even that, `Wrap` lets tiles fall to extra
/// lines and the slot grows in height instead of overflowing.
class PultMosaic extends StatelessWidget {
  final List<Widget> children;
  final double tileSize;
  final double spacing;
  final int stackLimit;
  final PultMosaicAxis axis;

  const PultMosaic({
    super.key,
    required this.children,
    required this.tileSize,
    this.spacing = 4,
    this.stackLimit = 4,
    this.axis = PultMosaicAxis.column,
  });

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();

    // A short list is easier to scan as a plain strip.
    if (children.length <= stackLimit) {
      if (axis == PultMosaicAxis.row) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) SizedBox(width: spacing),
              children[i],
            ],
          ],
        );
      }
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) SizedBox(height: spacing),
            children[i],
          ],
        ],
      );
    }

    // Longer list: column-leaning fills two tiles per row; row-leaning
    // fills the available width, wrapping as needed.
    if (axis == PultMosaicAxis.row) {
      return Wrap(
        spacing: spacing,
        runSpacing: spacing,
        alignment: WrapAlignment.start,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: children,
      );
    }

    final twoColumns = tileSize * 2 + spacing;
    return SizedBox(
      width: twoColumns,
      child: Wrap(
        spacing: spacing,
        runSpacing: spacing,
        alignment: WrapAlignment.end,
        children: children,
      ),
    );
  }
}
