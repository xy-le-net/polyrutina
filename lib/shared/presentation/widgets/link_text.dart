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
    final rimWidth = fontSize * 0.0525;
    final rimGap = fontSize * (0.12 - 0.0175);
    return inner + (rimGap + rimWidth) * 2;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bort = ref.watch(operationalLayerProvider);
    final linkSize = fontSize;
    final iconSize = linkSize * 1.15;

    // Resolve the palette once; overrides win.
    final textColor = color ?? (plain ? bort.fgsignal : bort.bgsignal);
    final plateColor = bgColor ?? bort.fgsignal;

    // Counter-signal rim: a plate in fgsignal takes a bgsignal rim and
    // vice versa; it is drawn inside the plate, so the size does not
    // change.
    final Color? rimColor = plateColor == bort.fgsignal
        ? bort.bgsignal
        : plateColor == bort.bgsignal
        ? bort.fgsignal
        : null;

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
      // Rim 1.5x thicker; the gap before it is reduced by the same
      // difference, so the overall plate size stays the same.
      final rimWidth = linkSize * 0.0525;
      final rimGap = linkSize * (0.12 - 0.0175);
      // The plate fill is a sheen gradient towards the rim colour,
      // running against the enclosing sheen (or left to right without
      // one); the corners stay rounded.
      final sheenReversed = SheenScope.of(context);
      final plateDecoration = BoxDecoration(
        gradient: sheenGradient(
          bg: plateColor,
          target: rimColor ?? bort.bgsignal,
          parity: sheenReversed ? 1 : 0,
          inset: bort.sheenLinkStep,
        ),
        borderRadius: BorderRadius.circular(linkSize * 0.22),
      );
      plate = rimColor == null
          ? DecoratedBox(
              decoration: plateDecoration,
              child: padded,
            )
          : DecoratedBox(
              decoration: plateDecoration,
              child: Padding(
                padding: EdgeInsets.all(rimGap),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(linkSize * 0.16),
                    border: Border.all(color: rimColor, width: rimWidth),
                  ),
                  child: padded,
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