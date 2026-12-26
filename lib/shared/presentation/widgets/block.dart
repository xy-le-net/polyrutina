// Collapsible section used by routine cards and Rubka settings panels.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:polyrutina/features/settings/application/providers.dart';
import 'package:polyrutina/shared/presentation/bort_metrics.dart';
import 'package:polyrutina/shared/presentation/frame.dart';
import 'package:polyrutina/shared/presentation/sheen.dart';

class Block extends ConsumerStatefulWidget {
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
  // Kept for callers; horizontal/vertical inner padding now comes from
  // `k_block_pad_h` / `k_block_pad_v` in the operational layer.
  final double pad;
  final double gap;
  final double strokeW;
  final double radiusW;

  // Frame state.
  final bool active;
  final int parity;

  // Sheen: a gradient replaces the frame. When [sheen] is false the
  // frame is drawn as before.
  final bool sheen;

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
    this.sheen = false,
    this.reserveBottom = 0,
  });

  // The side column may claim no more than a third of the body width;
  // the rest is reserved for the body itself.
  static const double trailingWidthFactor = 1 / 3;

  @override
  ConsumerState<Block> createState() => _BlockState();
}

class _BlockState extends ConsumerState<Block> {
  final _headerKey = GlobalKey();
  final _bodyKey = GlobalKey();
  final _trailingKey = GlobalKey();
  double? _headerHeight;
  double? _bodyHeight;
  double? _trailingNaturalHeight;

  // Measure the header, body, and the trailing column's natural height
  // after layout. The trailing column is capped to header + body only
  // when that cap is at least the column's own natural height (a short
  // body must not squeeze the mosaic).
  void _scheduleMeasure() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final headerH = _headerKey.currentContext?.size?.height;
      final bodyH = _bodyKey.currentContext?.size?.height;
      final trailingH = _trailingKey.currentContext?.size?.height;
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
      if (trailingH != null &&
          (_trailingNaturalHeight == null ||
              (_trailingNaturalHeight! - trailingH).abs() > 0.5)) {
        _trailingNaturalHeight = trailingH;
        changed = true;
      }
      if (changed) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final isCollapsed = widget.canCollapse && widget.collapsed;

    // The sheen reads its target and inset from the operational layer so
    // every block shares one style without per-panel wiring.
    final bort = ref.watch(operationalLayerProvider);
    final frame = widget.sheen
        ? null
        : borderFor(
            parity: widget.parity,
            active: widget.active,
            strokeW: widget.strokeW,
            fg: widget.fg,
            mid: widget.dim,
            fgsignal: widget.signal,
          );

    final metrics = BortMetrics.of(context);
    final em = metrics.textSize(BortTextRole.base);
    // Inner padding comes from the layer: horizontal and vertical
    // factors of the base text unit. Spacing between blocks is half an
    // em.
    final padH = bort.blockPadH * em;
    final padV = bort.blockPadV * em;
    final blockGap = em * 0.5;
    final headerGap = widget.gap * 1.5;

    final bottomPad = padV + widget.reserveBottom;

    final double? trailingMaxHeight = (() {
      final h = _headerHeight;
      final b = _bodyHeight;
      final t = _trailingNaturalHeight;
      if (h == null || b == null || t == null) return null;
      final sum = h + b;
      // Cap to header + body only when it does not squeeze the mosaic.
      return sum < t ? null : sum;
    })();

    final decoration = widget.sheen
        ? BoxDecoration(
            gradient: sheenGradient(
              bg: widget.bg,
              target: bort.bgsignal,
              parity: widget.parity,
              inset: bort.sheenStep,
            ),
          )
        : BoxDecoration(
            color: widget.bg,
            border: Border.all(color: frame!.color, width: frame.width),
          );

    final Widget inner = Stack(
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(padH, padV, padH, bottomPad),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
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
                if (!isCollapsed &&
                    (widget.child != null ||
                        widget.bodyTrailing != null)) ...[
                  SizedBox(height: widget.gap),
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
                        child: KeyedSubtree(
                          key: _trailingKey,
                          child: widget.bodyTrailing!,
                        ),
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
          if (widget.cornerRightBottom != null)
            PositionedDirectional(
              end: padH,
              bottom: bottomPad,
              child: widget.cornerRightBottom!,
            ),
          if (widget.cornerLeftBottom != null)
            PositionedDirectional(
              start: padH,
              bottom: bottomPad,
              child: widget.cornerLeftBottom!,
            ),
        ],
      );

    return Container(
      margin: EdgeInsets.only(bottom: blockGap),
      decoration: decoration,
      child: widget.sheen
          ? SheenScope(reversed: widget.parity.isOdd, child: inner)
          : inner,
    );
  }
}