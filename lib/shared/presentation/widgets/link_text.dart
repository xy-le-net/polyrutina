// Styled link used by help labels and attachment viewers.

import 'package:polyrutina/features/settings/application/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:polyrutina/shared/presentation/sheen.dart';

class LinkText extends ConsumerWidget {
  final String text;
  final double fontSize;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsets padding;
  final String? fontFamily;
  // Optional leading icon, drawn in the same accent color as the text.
  final IconData? icon;
  // Optional overrides: the plate background and the text/icon color.
  final Color? bgColor;
  final Color? color;
  // Plain link: no plate, no rim, no inner padding — just the text
  // (and an optional icon) in the accent color.
  final bool plain;
  // Signal (dangerous) link: the plate takes the fg → fgsignal pair
  // and the rim the bgsignal → bg pair.
  final bool dangerous;
  // Truncate: single line, no soft wrap, ellipsis on overflow. Used in
  // LinkPath for long branch names.
  final bool truncate;

  const LinkText({
    super.key,
    required this.text,
    required this.fontSize,
    required this.onTap,
    this.onLongPress,
    this.padding = EdgeInsets.zero,
    this.fontFamily,
    this.icon,
    this.bgColor,
    this.color,
    this.plain = false,
    this.dangerous = false,
    this.truncate = false,
  });

  // Height of the non-plain plate for a given font size, optionally
  // with a leading icon and the inner counter-signal rim. Mirrors the
  // layout in build so callers (the calendar legend) can match it.
  static double plateHeight(
    double fontSize, {
    bool icon = false,
    bool rim = true,
  }) {
    final content = fontSize * (icon ? 1.15 : 1.0);
    final inner = content + fontSize * 0.15 * 2;
    if (!rim) return inner;
    final rimStroke = fontSize * 0.07875;
    final gap = fontSize * 0.03;
    return inner + (rimStroke + gap) * 2;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bort = ref.watch(operationalLayerProvider);
    final linkSize = fontSize;
    final iconSize = linkSize * 1.15;

    // Resolve the palette once; overrides win.
    final textColor = color ?? (plain ? bort.fgsignal : bort.fg);
    final plateColor = bgColor ?? bort.bgsignal;

    final pair = sheenPair(
      bg: plateColor,
      bgsignal: bort.bgsignal,
      fg: bort.fg,
      fgsignal: bort.fgsignal,
      mid: bort.mid,
      signal: dangerous,
    );
    final rimPair = sheenRimPair(
      from: pair.from,
      to: pair.to,
      bg: plateColor,
      bgsignal: bort.bgsignal,
      fg: bort.fg,
      fgsignal: bort.fgsignal,
      mid: bort.mid,
      signal: dangerous,
    );

    final label = Text(
      text,
      style: TextStyle(
        color: textColor,
        fontSize: linkSize,
        fontWeight: FontWeight.normal,
        fontFamily: fontFamily,
        height: 1.0,
        decoration: TextDecoration.none,
      ),
      textWidthBasis: TextWidthBasis.longestLine,
      maxLines: truncate ? 1 : null,
      softWrap: truncate ? false : null,
      overflow: truncate ? TextOverflow.ellipsis : null,
    );

    final content = icon == null
        ? label
        : Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(icon, color: textColor, size: iconSize),
              SizedBox(width: linkSize * 0.25),
              label,
            ],
          );

    // Plain link: the content alone, no plate, no padding.
    final Widget plate;
    if (plain) {
      plate = IntrinsicWidth(child: content);
    } else {
      final padded = Padding(
        padding: EdgeInsets.symmetric(
          horizontal: linkSize * 0.3,
          vertical: linkSize * 0.15,
        ),
        child: IntrinsicWidth(child: content),
      );
      final sheenReversed = SheenScope.of(context);
      final plateDecoration = BoxDecoration(
        gradient: sheenGradient(
          from: pair.from,
          to: pair.to,
          parity: sheenReversed ? 1 : 0,
          inset: bort.sheenLinkStep,
        ),
        borderRadius: BorderRadius.circular(linkSize * 0.22),
      );
      // The rim is a gradient frame of the opposite pair and direction;
      // its stroke is 1.5× thicker, paid for by shrinking the outer gap
      // so the overall plate size stays the same.
      final rimStroke = linkSize * 0.07875;
      final gap = linkSize * 0.03;
      plate = DecoratedBox(
        decoration: plateDecoration,
        child: Padding(
          padding: EdgeInsets.all(gap),
          child: Stack(
            children: [
              padded,
              Positioned.fill(
                child: SheenRim(
                  from: rimPair.from,
                  to: rimPair.to,
                  parity: sheenReversed ? 0 : 1,
                  stroke: rimStroke,
                  radius: linkSize * 0.16,
                  inset: bort.sheenLinkStep,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Link only on the plate (not on the surrounding padding): the
    // outer Padding stays outside the tap area.
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: plain ? 0 : 4),
      child: Padding(
        padding: padding,
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            onLongPress: onLongPress,
            child: plate,
          ),
        ),
      ),
    );
  }
}