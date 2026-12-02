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

  const LinkText({
    super.key,
    required this.text,
    required this.fontSize,
    required this.onTap,
    this.padding = EdgeInsets.zero,
    this.fontFamily,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bort = ref.watch(operationalLayerProvider);
    final linkSize = fontSize;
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
              decoration: BoxDecoration(
                color: bort.fgsignal,
                borderRadius: BorderRadius.circular(linkSize * 0.22),
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: linkSize * 0.3,
                  vertical: linkSize * 0.15,
                ),
                child: IntrinsicWidth(
                  child: Text(
                    text,
                    style: TextStyle(
                      color: bort.bgsignal,
                      fontSize: linkSize,
                      fontWeight: FontWeight.normal,
                      fontFamily: fontFamily,
                      height: 1.0,
                      decoration: TextDecoration.none,
                    ),
                    textWidthBasis: TextWidthBasis.longestLine,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
