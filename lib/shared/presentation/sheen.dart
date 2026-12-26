// Shared "sheen" decoration: a soft gradient replacing the frame.
//
// The sheen runs across the whole figure from `bg` towards a signal
// colour by a small step, so adjacent items read apart without a
// stroke. The direction alternates with `parity`: even goes left to
// right (or top to bottom), odd goes the other way. An item hosted on
// another one takes the opposite direction (see `SheenScope`).

import 'package:material_ui/material_ui.dart';

/// Fraction of the way to the target colour at the far edge.
const double kSheenStep = 0.10;

/// The nearer of the two signal colours to [bg] by Euclidean RGB
/// distance. Kept a function rather than a constant so a custom
/// palette is measured honestly.
Color nearestSignal(Color bg, Color fgsignal, Color bgsignal) {
  double dist(Color a, Color b) {
    final dr = a.r - b.r;
    final dg = a.g - b.g;
    final db = a.b - b.b;
    return dr * dr + dg * dg + db * db;
  }

  return dist(bg, bgsignal) <= dist(bg, fgsignal) ? bgsignal : fgsignal;
}

/// Sheen gradient for one item.
///
/// [bg] — the base colour of the item.
/// [target] — the signal colour to drift towards.
/// [parity] — 0 for even, 1 for odd; flips the direction.
/// [horizontal] — true for a full-width block, false for a vertical
/// field or link.
LinearGradient sheenGradient({
  required Color bg,
  required Color target,
  required int parity,
  bool horizontal = true,
}) {
  final far = Color.lerp(bg, target, kSheenStep) ?? target;
  final reverse = parity.isOdd;
  if (horizontal) {
    return LinearGradient(
      begin: reverse ? Alignment.centerRight : Alignment.centerLeft,
      end: reverse ? Alignment.centerLeft : Alignment.centerRight,
      colors: [bg, far],
    );
  }
  return LinearGradient(
    begin: reverse ? Alignment.bottomCenter : Alignment.topCenter,
    end: reverse ? Alignment.topCenter : Alignment.bottomCenter,
    colors: [bg, far],
  );
}

/// Direction of the sheen of the enclosing item, so a hosted field or
/// link can run against it. Absent means left to right.
class SheenScope extends InheritedWidget {
  final bool reversed;

  const SheenScope({
    super.key,
    required this.reversed,
    required super.child,
  });

  /// Whether the enclosing sheen runs right to left (or bottom to top).
  bool get reversedDirection => reversed;

  static bool of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<SheenScope>();
    return scope?.reversed ?? false;
  }

  @override
  bool updateShouldNotify(SheenScope oldWidget) => reversed != oldWidget.reversed;
}