// Collapsible section used by routine cards and Rubka settings panels.

import 'package:material_ui/material_ui.dart';

import 'package:polyrutina/shared/presentation/frame.dart';

class Block extends StatefulWidget {
  final String title;
  final Widget? titleWidget;
  final Widget? child;
  // Optional side column rendered to the right of the body; pults and
  // similar controls move here to keep the body wide.
  final Widget? bodyTrailing;
  // Optional strip laid out under the body, close to the block's
  // bottom edge.
  final Widget? bottomStrip;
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
    this.bottomStrip,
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
  State<Block> createState() => _BlockState();
}

class _BlockState extends State<Block> {
  final _headerKey = GlobalKey();
  final _bodyKey = GlobalKey();
  double? _headerHeight;
  double? _bodyHeight;

  // Measure the header and body after layout. The trailing column is
  // capped to their sum (header + body) so a mosaic in the column can
  // fold; when the body is shorter than the mosaic itself, the cap is
  // not applied (a short body must not squeeze the mosaic).
  void _scheduleMeasure() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final headerH = _headerKey.currentContext?.size?.height;
      final bodyH = _bodyKey.currentContext?.size?.height;
      var changed = false;
      if (headerH != null &&
          (_headerHeight == null || (_headerHeight! - headerH).abs() > 0.5)) {
        _headerHeight = headerH;
        changed = true;
      }
      if (bodyH != null &&
          (_bodyHeight == null || (_bodyHeight! - bodyH).abs() > 0.5)) {
        _bodyHeight = bodyH;
        changed = true;
      }
      if (changed) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final isCollapsed = widget.canCollapse && widget.collapsed;
    // Collapse mark: signal-colored, slightly overhanging the outline.
    final markSize = (widget.expandMarkSize ?? widget.titleSize) * 1.2;

    // Frame rule: one call to borderFor decides color and stroke.
    final frame = borderFor(
      parity: widget.parity,
      active: widget.active,
      strokeW: widget.strokeW,
      fg: widget.fg,
      mid: widget.dim,
      fgsignal: widget.signal,
    );

    // Gap between a pult and the block edge, matching inter-pult gaps.
    final edgePad = widget.pad * 0.8;
    // Gap between title and right-corner pults in the header.
    final headerGap = widget.gap * 1.5;

    // Bottom padding: the strip tightens the base inset, and the reserve
    // is always added on top of it, so a corner pult never overlaps the
    // strip.
    final bottomPad =
        (widget.bottomStrip != null ? edgePad : widget.pad) +
        widget.reserveBottom;

    final double? trailingMaxHeight = (() {
      final h = _headerHeight;
      final b = _bodyHeight;
      if (h == null || b == null) return null;
      // Cap to header + body; when the body is very short, the mosaic
      // may still need more room — the cap below only applies when the
      // body is at least as tall as the mosaic's own natural height.
      // Since the mosaic height is unknown here, use header + body as
      // the cap only when it is at least a tile-sized minimum; below
      // that, leave the column unconstrained.
      final sum = h + b;
      final minCap = widget.titleSize * 2;
      return sum < minCap ? null : sum;
    })();

    return Container(
      margin: EdgeInsets.only(bottom: widget.gap),
      decoration: BoxDecoration(
        color: widget.bg,
        border: Border.all(color: frame.color, width: frame.width),
        borderRadius: BorderRadius.circular(widget.radiusW),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              widget.pad,
              widget.pad,
              widget.pad,
              bottomPad,
            ),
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
                      onTap: widget.canCollapse
                          ? widget.onToggleCollapsed
                          : null,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: KeyedSubtree(
                              key: _headerKey,
                              child:
                                  widget.titleWidget ??
                                  Text(
                                    widget.title,
                                    style: TextStyle(
                                      color: widget.titleColor ?? widget.dim,
                                      fontSize: widget.titleSize,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                            ),
                          ),
                          if (widget.cornerRightTop != null) ...[
                            SizedBox(width: headerGap),
                            widget.cornerRightTop!,
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                if (!isCollapsed &&
                    (widget.child != null ||
                        widget.bodyTrailing != null)) ...[
                  SizedBox(height: widget.pad * 0.5),
                  // The body and its side column share a row. The
                  // trailing column is capped at one third of the body
                  // width and, once measured, at header + body height,
                  // so a mosaic in the column can fold.
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final trailingMaxWidth =
                          constraints.maxWidth * Block.trailingWidthFactor;
                      if (widget.bodyTrailing == null) {
                        return KeyedSubtree(
                          key: _bodyKey,
                          child: widget.child!,
                        );
                      }
                      final trailing = ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: trailingMaxWidth,
                          maxHeight: trailingMaxHeight ?? double.infinity,
                        ),
                        child: widget.bodyTrailing!,
                      );
                      if (widget.child == null) return trailing;
                      _scheduleMeasure();
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: KeyedSubtree(
                              key: _bodyKey,
                              child: widget.child!,
                            ),
                          ),
                          SizedBox(width: widget.gap * 1.5),
                          trailing,
                        ],
                      );
                    },
                  ),
                ],
                if (widget.bottomStrip != null && !isCollapsed) ...[
                  widget.bottomStrip!,
                ],
              ],
            ),
          ),
          // Collapse mark — top left corner.
          if (widget.canCollapse)
            PositionedDirectional(
              start: -markSize * 0.25,
              top: -markSize * 0.25,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onToggleCollapsed,
                child: Container(
                  width: markSize,
                  height: markSize,
                  decoration: BoxDecoration(
                    color: widget.signal,
                    borderRadius: BorderRadius.circular(markSize * 0.2),
                  ),
                  child: Icon(
                    isCollapsed ? Icons.unfold_more : Icons.unfold_less,
                    color: widget.bg,
                    size: markSize * 0.65,
                  ),
                ),
              ),
            ),
          // Pulse — bottom right corner, aligned with pult-edge gaps.
          if (widget.cornerRightBottom != null)
            PositionedDirectional(
              end: edgePad,
              bottom: edgePad,
              child: widget.cornerRightBottom!,
            ),
          // Mosaic — bottom left corner, aligned with pult-edge gaps.
          if (widget.cornerLeftBottom != null)
            PositionedDirectional(
              start: edgePad,
              bottom: edgePad,
              child: widget.cornerLeftBottom!,
            ),
        ],
      ),
    );
  }
}