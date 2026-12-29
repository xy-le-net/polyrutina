// Shared "sheen" decoration: a smooth horizontal gradient replacing
// the frame on blocks and routine plates, plus the unified state
// colour triplets for pults, plates, and links.
//
// The pair is chosen by state via [sheenPair]:
//  - ordinary / signal: bg  → bgsignal
//  - disabled:          mid → bg
// The insets are sample points on that ramp, not positions of the
// gradient: the colour at the near edge is `lerp(from, to, insetStart)`
// and at the far edge `lerp(from, to, insetEnd)`, and the transition
// runs linearly across the whole length. Either order is accepted
// (the colour runs from the start sample to the end sample); equal
// values produce a flat colour. `parity` flips the direction (even —
// left to right, odd — the other way). A hosted field, link, or pult
// runs against the enclosing sheen (see [SheenScope]).
//
// [stateColors] is the single source of the three-state palette:
//  - ordinary: fill fg,        rim fg,        content bg
//  - signal:   fill bgsignal,  rim fgsignal,  content fgsignal
//  - disabled: fill mid,       rim mid,       content bg

import 'package:material_ui/material_ui.dart';

/// Default inset of the transition from the edges.
const double kSheenInsetDefault = 0.2;

/// The pair of colours for a sheen by the item's state.
({Color from, Color to}) sheenPair({
  required Color bg,
  required Color bgsignal,
  required Color mid,
  bool disabled = false,
}) {
  if (disabled) return (from: mid, to: bg);
  return (from: bg, to: bgsignal);
}

/// Unified state colours for pults, plates, and links.
///
/// Ordinary: fill fg, rim fg (same as fill — invisible), content bg.
/// Signal: fill bgsignal, rim fgsignal, content fgsignal.
/// Disabled: fill mid, rim mid, content bg.
({Color fill, Color rim, Color content}) stateColors({
  required Color bg,
  required Color bgsignal,
  required Color fg,
  required Color fgsignal,
  required Color mid,
  bool signal = false,
  bool disabled = false,
}) {
  if (disabled) return (fill: mid, rim: mid, content: bg);
  if (signal) return (fill: bgsignal, rim: fgsignal, content: fgsignal);
  return (fill: fg, rim: fg, content: bg);
}

/// Horizontal sheen gradient for one item.
///
/// [from] — the colour at inset 0 of the ramp.
/// [to] — the colour at inset 1 of the ramp.
/// [parity] — 0 for even, 1 for odd; flips the direction.
/// [insetStart], [insetEnd] — sample positions on the ramp, in
/// [0, 1]; either order is accepted. Equal values produce a flat
/// colour.
LinearGradient sheenGradient({
  required Color from,
  required Color to,
  required int parity,
  double insetStart = kSheenInsetDefault,
  double insetEnd = kSheenInsetDefault,
}) {
  final a = insetStart.isFinite
      ? insetStart.clamp(0.0, 1.0).toDouble()
      : kSheenInsetDefault;
  final b = insetEnd.isFinite
      ? insetEnd.clamp(0.0, 1.0).toDouble()
      : kSheenInsetDefault;
  final reverse = parity.isOdd;
  final c0 = Color.lerp(from, to, a) ?? from;
  final c1 = Color.lerp(from, to, b) ?? to;

  if ((a - b).abs() < 1e-6) {
    return LinearGradient(
      begin: reverse ? Alignment.centerRight : Alignment.centerLeft,
      end: reverse ? Alignment.centerLeft : Alignment.centerRight,
      colors: [c0, c0],
      stops: const [0.0, 1.0],
    );
  }

  return LinearGradient(
    begin: reverse ? Alignment.centerRight : Alignment.centerLeft,
    end: reverse ? Alignment.centerLeft : Alignment.centerRight,
    colors: [c0, c1],
  );
}

/// Direction of the sheen of the enclosing item, so a hosted field,
/// link, or pult can run against it. Absent means left to right.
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

/// A surface that paints the sheen gradient and exposes its direction
/// to the hosted widgets via [SheenScope].
class SheenSurface extends StatelessWidget {
  final Color from;
  final Color to;
  final int parity;
  final double insetStart;
  final double insetEnd;
  final BorderRadius? borderRadius;
  final Widget? child;

  const SheenSurface({
    super.key,
    required this.from,
    required this.to,
    required this.parity,
    this.insetStart = kSheenInsetDefault,
    this.insetEnd = kSheenInsetDefault,
    this.borderRadius,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: sheenGradient(
          from: from,
          to: to,
          parity: parity,
          insetStart: insetStart,
          insetEnd: insetEnd,
        ),
        borderRadius: borderRadius,
      ),
      child: SheenScope(
        reversed: parity.isOdd,
        child: child ?? const SizedBox.shrink(),
      ),
    );
  }
}