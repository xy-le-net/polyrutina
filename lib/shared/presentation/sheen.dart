// Shared "sheen" decoration: a soft horizontal gradient replacing the
// frame.
//
// One edge is the pair start, the other is the pair end:
//  - idle:     bg  → bgsignal
//  - signal:   fg  → fgsignal
//  - disabled: mid → fg
// The first `inset` of the length stays the start colour and the last
// `inset` stays the end colour. Direction alternates with `parity`
// (even — left to right, odd — the other way); a hosted field, link,
// or pult runs against the enclosing sheen (see `SheenScope`).
//
// The rim is the opposite pair and the opposite direction: for
// `bg → bgsignal` the rim is `fgsignal → fg`, for `fg → fgsignal` it
// is `bgsignal → bg`, for `mid → fg` it is `fg → mid`.

import 'package:material_ui/material_ui.dart';

/// Default inset of the transition from both edges.
const double kSheenInsetDefault = 0.2;

/// Largest inset; beyond it the transition collapses.
const double kSheenInsetMax = 0.45;

/// The pair of colours for a sheen by the item's state.
({Color from, Color to}) sheenPair({
  required Color bg,
  required Color bgsignal,
  required Color fg,
  required Color fgsignal,
  required Color mid,
  bool signal = false,
  bool disabled = false,
}) {
  if (disabled) return (from: mid, to: fg);
  if (signal) return (from: fg, to: fgsignal);
  return (from: bg, to: bgsignal);
}

/// The opposite pair for the rim: the end's partner to the start's
/// partner, in reverse order.
({Color from, Color to}) sheenRimPair({
  required Color from,
  required Color to,
  required Color bg,
  required Color bgsignal,
  required Color fg,
  required Color fgsignal,
  required Color mid,
  bool signal = false,
  bool disabled = false,
}) {
  // Partner colours: bg <-> bgsignal, fg <-> fgsignal, mid <-> fg.
  Color partner(Color c) {
    if (c == bg) return bgsignal;
    if (c == bgsignal) return bg;
    if (c == fg) return fgsignal;
    if (c == fgsignal) return fg;
    if (c == mid) return fg;
    return c;
  }

  // The rim runs from the partner of the end colour to the partner of
  // the start colour.
  return (from: partner(to), to: partner(from));
}

/// Horizontal sheen gradient for one item.
///
/// [from] — the colour on the near edge.
/// [to] — the colour on the far edge.
/// [parity] — 0 for even, 1 for odd; flips the direction.
/// [inset] — the fraction of the length that stays a pure colour at
/// each edge; clamped to [0, kSheenInsetMax].
LinearGradient sheenGradient({
  required Color from,
  required Color to,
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
    colors: [from, to],
    stops: [p, 1 - p],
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

/// Paints a sheen rim: a rounded-rect stroke filled with a horizontal
/// gradient. [stroke] is the rim width; the rect is the outer edge of
/// the rim.
class SheenRimPainter extends CustomPainter {
  final LinearGradient gradient;
  final double stroke;
  final double radius;

  const SheenRimPainter({
    required this.gradient,
    required this.stroke,
    required this.radius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final inset = stroke / 2;
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(inset, inset, size.width - stroke, size.height - stroke),
      Radius.circular(radius),
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..shader = gradient.createShader(rect);
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant SheenRimPainter old) =>
      old.gradient != gradient || old.stroke != stroke || old.radius != radius;
}

/// Convenience: paints a sheen rim widget filling its parent.
class SheenRim extends StatelessWidget {
  final Color from;
  final Color to;
  final int parity;
  final double inset;
  final double stroke;
  final double radius;

  const SheenRim({
    super.key,
    required this.from,
    required this.to,
    required this.parity,
    required this.stroke,
    required this.radius,
    this.inset = kSheenInsetDefault,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: SheenRimPainter(
        gradient: sheenGradient(
          from: from,
          to: to,
          parity: parity,
          inset: inset,
        ),
        stroke: stroke,
        radius: radius,
      ),
    );
  }
}