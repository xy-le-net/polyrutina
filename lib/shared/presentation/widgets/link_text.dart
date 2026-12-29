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
  // Plain link: no plate, no padding — just the text (and an optional
  // icon) in the accent color.
  final bool plain;
  // Dangerous link: the plate takes fgsignal, the text bgsignal.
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
  // with a leading icon. Mirrors the layout in build so callers (the
  // calendar legend) can match it.
  static double plateHeight(
    double fontSize, {
    bool icon = false,
  }) {
    final content = fontSize * (icon ? 1.15 : 1.0);
    return content + fontSize * 0.15 * 2;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bort = ref.watch(operationalLayerProvider);
    final linkSize = fontSize;
    final iconSize = linkSize * 1.15;

    final colors = stateColors(
      bg: bort.bg,
      bgsignal: bort.bgsignal,
      fg: bort.fg,
      fgsignal: bort.fgsignal,
      mid: bort.mid,
      signal: dangerous,
    );

    final plateColor = bgColor ?? colors.fill;
    final textColor = color ?? (plain ? bort.fgsignal : colors.content);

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
    if (plain) {
      return Padding(
        padding: padding,
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            onLongPress: onLongPress,
            child: IntrinsicWidth(child: content),
          ),
        ),
      );
    }

    final padded = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: linkSize * 0.3,
        vertical: linkSize * 0.15,
      ),
      child: IntrinsicWidth(child: content),
    );
    final plate = DecoratedBox(
      decoration: BoxDecoration(
        color: plateColor,
        borderRadius: BorderRadius.circular(linkSize * 0.22),
      ),
      child: padded,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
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