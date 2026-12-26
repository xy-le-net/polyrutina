// Shared "sheen" decoration: a soft horizontal gradient replacing the
// frame.
//
// The two edges are pure colours: `bg` on the near edge and the target
// (in Rubka, `bgsignal`) on the far edge. The transition sits between
// them: the first `inset` of the length stays `bg`, the last `inset`
// stays the target, and the gradient runs in between. The direction
// alternates with `parity`: even goes left to right, odd goes the
// other way. A hosted field or link runs against the sheen of its host
// (see `SheenScope`); without a host it runs left to right.

import 'package:material_ui/material_ui.dart';

/// Default inset of the transition from both edges.
const double kSheenInsetDefault = 0.2;

/// Largest inset; beyond it the transition collapses.
const double kSheenInsetMax = 0.45;

/// Horizontal sheen gradient for one item.
///
/// [bg] — the base colour on the near edge.
/// [target] — the colour on the far edge.
/// [parity] — 0 for even, 1 for odd; flips the direction.
/// [inset] — the fraction of the length that stays a pure colour at
/// each edge; clamped to [0, kSheenInsetMax].
LinearGradient sheenGradient({
  required Color bg,
  required Color target,
  required int parity,
  double inset = kSheenInsetDefault,
}) {
  final p = inset.isFinite
      ? inset.clamp(0.0, kSheenInsetMax).toDouble()
      : kSheenInsetDefault;
  final reverse = parity.isOdd;
  return LinearGradient(
    begin: reverse ? Alignment.centerRight : Alignment.centerLeft,
    end: reverse ? Alignment.centerLeft : Alignment.centerRight,
    colors: [bg, target],
    stops: [p, 1 - p],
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

  /// Whether the enclosing sheen runs right to left.
  bool get reversedDirection => reversed;

  static bool of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<SheenScope>();
    return scope?.reversed ?? false;
  }

  @override
  bool updateShouldNotify(SheenScope oldWidget) =>
      reversed != oldWidget.reversed;
}