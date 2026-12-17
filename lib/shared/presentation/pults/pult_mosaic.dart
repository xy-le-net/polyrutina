// Shared mosaic for pult-sized tiles: arranges tiles along an axis and
// folds them into an extra line when they reach the available space.

import 'package:material_ui/material_ui.dart';

/// Direction the mosaic fills and folds in.
/// `column` fills top to bottom and folds left to right (columns);
/// `row` fills left to right and folds top to bottom (rows).
enum PultMosaicAxis { column, row }

/// Arranges pult-sized tiles in a grid that adapts to the available
/// space. The mosaic is a secondary element: it folds to avoid growing
/// its parent, and only when the tiles still exceed the grid does it
/// continue beyond the edge in its own orientation direction.
///
/// - [PultMosaicAxis.column]: tiles fill a column top to bottom; when
///   the bottom is reached, the next column starts to the right. The
///   number of columns is limited by the available width; surplus tiles
///   extend the last column downward.
/// - [PultMosaicAxis.row]: tiles fill a row left to right; when the
///   right edge is reached, the next row starts below. The number of
///   rows is limited by the available height; surplus tiles extend the
///   last row rightward.
class PultMosaic extends StatelessWidget {
  final List<Widget> children;
  final double tileSize;
  final double spacing;
  final PultMosaicAxis axis;

  const PultMosaic({
    super.key,
    required this.children,
    required this.tileSize,
    this.spacing = 4,
    this.axis = PultMosaicAxis.column,
  });

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        return axis == PultMosaicAxis.column
            ? _columnOriented(constraints.maxWidth, constraints.maxHeight)
            : _rowOriented(constraints.maxWidth, constraints.maxHeight);
      },
    );
  }

  // How many tiles fit along a limit; an unbounded limit holds them all.
  int _fitAlong(double limit) {
    if (limit.isInfinite) return children.length;
    final step = tileSize + spacing;
    final n = ((limit + spacing) / step).floor();
    return n < 1 ? 1 : n;
  }

  // Builds one line of tiles with the given spacing and alignment.
  Widget _line(List<Widget> tiles, {required bool horizontal}) {
    if (horizontal) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          for (var i = 0; i < tiles.length; i++) ...[
            if (i > 0) SizedBox(width: spacing),
            tiles[i],
          ],
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < tiles.length; i++) ...[
          if (i > 0) SizedBox(height: spacing),
          tiles[i],
        ],
      ],
    );
  }

  // Distribute N tiles across `lines` balanced lines: the base count
  // per line plus one extra to the last lines, so surplus continues in
  // the orientation direction instead of lumping everything into the
  // last column/row.
  List<int> _distribute(int total, int lines) {
    final base = total ~/ lines;
    final extra = total % lines;
    return [
      for (var i = 0; i < lines; i++) base + (i >= lines - extra ? 1 : 0),
    ];
  }

  // Vertical mosaic: columns top to bottom, folding left to right.
  Widget _columnOriented(double maxW, double maxH) {
    final perColumn = _fitAlong(maxH);
    final columnsFit = _fitAlong(maxW);
    final needed = (children.length / perColumn).ceil();
    final columns = needed < columnsFit ? needed : columnsFit;

    final counts = _distribute(children.length, columns);

    final lines = <Widget>[];
    var index = 0;
    for (var c = 0; c < columns; c++) {
      final tiles = <Widget>[];
      for (var i = 0; i < counts[c] && index < children.length; i++, index++) {
        tiles.add(children[index]);
      }
      lines.add(_line(tiles, horizontal: false));
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < lines.length; i++) ...[
          if (i > 0) SizedBox(width: spacing),
          lines[i],
        ],
      ],
    );
  }

  // Horizontal mosaic: rows left to right, folding top to bottom.
  Widget _rowOriented(double maxW, double maxH) {
    final perRow = _fitAlong(maxW);
    final rowsFit = _fitAlong(maxH);
    final needed = (children.length / perRow).ceil();
    final rows = needed < rowsFit ? needed : rowsFit;

    final counts = _distribute(children.length, rows);

    final lines = <Widget>[];
    var index = 0;
    for (var r = 0; r < rows; r++) {
      final tiles = <Widget>[];
      for (var i = 0; i < counts[r] && index < children.length; i++, index++) {
        tiles.add(children[index]);
      }
      lines.add(_line(tiles, horizontal: true));
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < lines.length; i++) ...[
          if (i > 0) SizedBox(height: spacing),
          lines[i],
        ],
      ],
    );
  }
}
