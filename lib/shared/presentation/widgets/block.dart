// Collapsible section used by routine cards and Rubka settings panels.

import 'package:material_ui/material_ui.dart';

import 'package:polyrutina/shared/presentation/frame.dart';

class Block extends StatelessWidget {
  final String title;
  final Widget? titleWidget;
  final Widget? child;
  // Optional side column rendered to the right of the body; pults and
  // similar controls move here to keep the body wide.
  final Widget? bodyTrailing;
  final bool collapsed;
  final bool canCollapse;
  final VoidCallback? onToggleCollapsed;

  // Right corners: optional widgets.
  final Widget? cornerRightTop;
  final Widget? cornerRightBottom;

  // Colors.
  final Color bg;
  final Color dim;
  final Color fg;
  final Color signal;
  final Color? titleColor;

  // Sizes.
  final double titleSize;
  final double? expandMarkSize;
  final double pad;
  final double gap;
  final double strokeW;
  final double radiusW;

  // Frame state.
  // active — the item is running (frame turns fgsignal, doubled).
  // parity — 0 for an even position in the visible order, 1 for an
  // odd one; decides between fg and mid for the non-active frame.
  // Ignored when active is true.
  final bool active;
  final int parity;

  // Reserve at the bottom under the corner pult.
  final double reserveBottom;

  // Bottom-left corner pult (horizontal mosaic).
  final Widget? cornerLeftBottom;

  const Block({
    super.key,
    required this.title,
    this.cornerLeftBottom,
    this.titleWidget,
    this.child,
    this.bodyTrailing,
    this.collapsed = false,
    this.canCollapse = true,
    this.onToggleCollapsed,
    this.cornerRightTop,
    this.cornerRightBottom,
    required this.bg,
    required this.dim,
    required this.fg,
    required this.signal,
    this.titleColor,
    required this.titleSize,
    this.expandMarkSize,
    required this.pad,
    required this.gap,
    required this.strokeW,
    required this.radiusW,
    this.active = false,
    this.parity = 0,
    this.reserveBottom = 0,
  });

  // The side column may claim no more than a third of the body width;
  // the rest is reserved for the body itself.
  static const double trailingWidthFactor = 1 / 3;

  @override
  Widget build(BuildContext context) {
    final isCollapsed = canCollapse && collapsed;
    // Collapse mark: signal-colored, slightly overhanging the outline.
    final markSize = (expandMarkSize ?? titleSize) * 1.2;

    // Frame rule: one call to borderFor decides color and stroke.
    final frame = borderFor(
      parity: parity,
      active: active,
      strokeW: strokeW,
      fg: fg,
      mid: dim,
      fgsignal: signal,
    );

    // Gap between a pult and the block edge, matching inter-pult gaps.
    final edgePad = pad * 0.8;
    // Gap between title and right-corner pults in the header.
    final headerGap = gap * 1.5;

    return Container(
      margin: EdgeInsets.only(bottom: gap),
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: frame.color, width: frame.width),
        borderRadius: BorderRadius.circular(radiusW),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(pad, pad, pad, pad + reserveBottom),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Title — tappable to toggle collapse.
                Padding(
                  padding: EdgeInsetsDirectional.only(start: markSize * 0.75),
                  child: SizedBox(
                    width: double.infinity,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: canCollapse ? onToggleCollapsed : null,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child:
                                titleWidget ??
                                Text(
                                  title,
                                  style: TextStyle(
                                    color: titleColor ?? dim,
                                    fontSize: titleSize,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                          ),
                          if (cornerRightTop != null) ...[
                            SizedBox(width: headerGap),
                            cornerRightTop!,
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                if (!isCollapsed &&
                    (child != null || bodyTrailing != null)) ...[
                  SizedBox(height: pad * 0.5),
                  // The body and its side column share a row. The
                  // trailing column is capped at one third of the body
                  // width; it stays top-aligned and is never stretched
                  // to the body height, so a tall text field grows the
                  // block instead of pulling the pults apart.
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final trailingMaxWidth =
                          constraints.maxWidth * trailingWidthFactor;
                      if (bodyTrailing == null) {
                        return child!;
                      }
                      final trailing = ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: trailingMaxWidth),
                        child: bodyTrailing!,
                      );
                      if (child == null) return trailing;
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: child!),
                          SizedBox(width: gap * 1.5),
                          trailing,
                        ],
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
          // Collapse mark — top left corner.
          if (canCollapse)
            PositionedDirectional(
              start: -markSize * 0.25,
              top: -markSize * 0.25,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onToggleCollapsed,
                child: Container(
                  width: markSize,
                  height: markSize,
                  decoration: BoxDecoration(
                    color: signal,
                    borderRadius: BorderRadius.circular(markSize * 0.2),
                  ),
                  child: Icon(
                    collapsed ? Icons.unfold_more : Icons.unfold_less,
                    color: bg,
                    size: markSize * 0.65,
                  ),
                ),
              ),
            ),
          // Pulse — bottom right corner, aligned with pult-edge gaps.
          if (cornerRightBottom != null)
            PositionedDirectional(
              end: edgePad,
              bottom: edgePad,
              child: cornerRightBottom!,
            ),
          // Mosaic — bottom left corner, aligned with pult-edge gaps.
          if (cornerLeftBottom != null)
            PositionedDirectional(
              start: edgePad,
              bottom: edgePad,
              child: cornerLeftBottom!,
            ),
        ],
      ),
    );
  }
}
