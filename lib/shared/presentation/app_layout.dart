// Shared screen constraints and sizing based on BortMetrics.

import 'package:polyrutina/shared/presentation/bort_metrics.dart';

/// The design width in base characters: the content is capped to
/// roughly this many average-width base glyphs.
const double appMaxWidthBaseCharacters = 68;
/// Average base glyph width as a fraction of the base font size.
const double appAverageBaseCharacterWidth = 0.55;

/// Lower and upper bounds of the content width in logical pixels.
const double appMinContentWidth = 360;
const double appMaxContentWidth = 960;

/// Content width for the given pult `side` (1em = the base font size
/// at that side): 68 average base glyphs, clamped to the bounds.
double appScreenMaxWidth(double side) {
  final em = BortMetrics.fontSizeForSide(side, BortTextRole.base);
  final width = em * appAverageBaseCharacterWidth * appMaxWidthBaseCharacters;
  if (!width.isFinite) return appMinContentWidth;
  return width.clamp(appMinContentWidth, appMaxContentWidth).toDouble();
}