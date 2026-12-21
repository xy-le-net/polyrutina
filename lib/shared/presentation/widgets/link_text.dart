// Styled link used by help labels and attachment viewers.

import 'package:polyrutina/features/settings/application/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class LinkText extends ConsumerWidget {
  final String text;
  final double fontSize;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final String? fontFamily;
  // Optional leading icon, drawn in the same accent color as the text.
  final IconData? icon;
  // Optional overrides: the plate background and the text/icon color.
  // When null, the palette defaults (fgsignal plate, bgsignal text)
  // apply.
  final Color? bgColor;
  final Color? color;

  const LinkText({
    super.key,
    required this.text,
    required this.fontSize,
    required this.onTap,
    this.padding = EdgeInsets.zero,
    this.fontFamily,
    this.icon,
    this.bgColor,
    this.color,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bort = ref.watch(operationalLayerProvider);
    final linkSize = fontSize;
    final iconSize = linkSize * 1.15;

    // Resolve the palette once; overrides win.
    final textColor = color ?? bort.bgsignal;
    final plateColor = bgColor ?? bort.fgsignal;

    // Signal border: a plate in fgsignal takes a bgsignal outline and
    // vice versa, so the signal state stands out from its surroundings.
    final Color? signalBorder = plateColor == bort.fgsignal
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

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: padding,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: DecoratedBox(
              // Signal state is carried by a thin contour in the
              // counter-signal colour (bgsignal on fgsignal and vice
              // versa), drawn inside the plate so the size does not
              // change.
              decoration: BoxDecoration(
                color: plateColor,
                borderRadius: BorderRadius.circular(linkSize * 0.22),
                border: signalBorder != null
                    ? Border.all(
                        color: signalBorder,
                        width: linkSize * 0.035,
                      )
                    : null,
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: linkSize * 0.3,
                  vertical: linkSize * 0.15,
                ),
                child: IntrinsicWidth(child: content),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
