// Path of field branches: a chain of LinkText names, wrapping onto the
// next line when the chain is wider than the available space. No
// separator; a minimal gap between names. Used by the routine list,
// the calendar's today section, and other path displays.

import 'package:material_ui/material_ui.dart';

import 'package:polyrutina/shared/presentation/bort_metrics.dart';
import 'package:polyrutina/shared/presentation/widgets/link_text.dart';

/// One entry of the path: a field node id and its display name.
typedef LinkPathEntry = ({int id, String name});

class LinkPath extends StatelessWidget {
  final List<LinkPathEntry> entries;
  final void Function(int id)? onTap;
  final void Function(int id)? onLongPress;
  final double? fontSize;
  final EdgeInsetsGeometry padding;

  const LinkPath({
    super.key,
    required this.entries,
    this.onTap,
    this.onLongPress,
    this.fontSize,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return const SizedBox.shrink();
    final metrics = BortMetrics.of(context, compact: true);
    final size = fontSize ?? metrics.textSize(BortTextRole.caption);
    final gap = size * 0.1;

    // Each segment is bounded by the available width so `truncate`
    // actually ellipsizes a name that cannot fit; the chain wraps onto
    // the next line.
    return Padding(
      padding: padding,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxW = constraints.maxWidth;
          return Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final e in entries)
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxW),
                  child: LinkText(
                    text: e.name,
                    fontSize: size,
                    onTap: onTap == null ? null : () => onTap!(e.id),
                    onLongPress: onLongPress == null
                        ? null
                        : () => onLongPress!(e.id),
                    truncate: true,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}