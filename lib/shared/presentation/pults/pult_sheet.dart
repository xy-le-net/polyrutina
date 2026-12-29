// Sheet presentation for pult action groups.
//
// The sheet is an OverlayEntry in the root overlay (not a route) with
// an explicit OverlayState, a translucent barrier, and a top inset from
// `smallSide`. Back and Escape close the sheet first through the shared
// back dispatcher; the in-sheet focus shortcut also closes it without
// letting the key event reach the route below.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'package:polyrutina/shared/application/back_stack.dart';
import 'package:polyrutina/shared/presentation/bort_metrics.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';

OverlayEntry? _activeSheet;
void Function()? _activeClose;

OverlayEntry? get activePultSheet => _activeSheet;

/// Closes the active pult sheet, if any. Safe to call from back/Escape
/// handlers; returns true when a sheet was closed.
bool closePultSheet() {
  final entry = _activeSheet;
  if (entry == null) return false;
  final close = _activeClose;
  _activeSheet = null;
  _activeClose = null;
  if (entry.mounted) entry.remove();
  close?.call();
  return true;
}

/// Shows a pult sheet and returns a future completed when it is closed.
Future<void> showPultSheet({
  required BuildContext context,
  List<PultSpec>? subs,
  List<PultSpec> Function()? subsBuilder,
  Widget? header,
  required Color fg,
  required Color bg,
  required Color signal,
  required double side,
  OverlayState? overlay,
  Listenable? rebuildOn,
  bool rightHanded = true,
}) {
  // Replace any previously open sheet.
  closePultSheet();

  final overlayState =
      overlay ?? Overlay.of(context, rootOverlay: true);
  final completer = Completer<void>();
  late final OverlayEntry entry;
  late final BackHandler handler;

  void close() {
    if (_activeSheet == entry) _activeSheet = null;
    if (_activeClose == close) _activeClose = null;
    if (entry.mounted) entry.remove();
    backDispatcher.remove(handler);
    if (!completer.isCompleted) completer.complete();
  }

  handler = closePultSheet;

  entry = OverlayEntry(
    builder: (overlayContext) {
      return _PultSheetOverlay(
        subs: subs,
        subsBuilder: subsBuilder,
        header: header,
        fg: fg,
        bg: bg,
        signal: signal,
        side: side,
        rebuildOn: rebuildOn,
        rightHanded: rightHanded,
        onClosed: close,
      );
    },
  );
  _activeSheet = entry;
  _activeClose = close;
  backDispatcher.push(handler);
  overlayState.insert(entry);
  return completer.future;
}

class _PultSheetOverlay extends StatefulWidget {
  final List<PultSpec>? subs;
  final List<PultSpec> Function()? subsBuilder;
  final Widget? header;
  final Color fg;
  final Color bg;
  final Color signal;
  final double side;
  final Listenable? rebuildOn;
  final bool rightHanded;
  final VoidCallback onClosed;

  const _PultSheetOverlay({
    required this.subs,
    required this.subsBuilder,
    required this.header,
    required this.fg,
    required this.bg,
    required this.signal,
    required this.side,
    required this.rebuildOn,
    required this.rightHanded,
    required this.onClosed,
  });

  @override
  State<_PultSheetOverlay> createState() => _PultSheetOverlayState();
}

class _PultSheetOverlayState extends State<_PultSheetOverlay> {
  @override
  void initState() {
    super.initState();
    widget.rebuildOn?.addListener(_onRebuild);
  }

  @override
  void didUpdateWidget(covariant _PultSheetOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rebuildOn != widget.rebuildOn) {
      oldWidget.rebuildOn?.removeListener(_onRebuild);
      widget.rebuildOn?.addListener(_onRebuild);
    }
  }

  @override
  void dispose() {
    widget.rebuildOn?.removeListener(_onRebuild);
    super.dispose();
  }

  void _onRebuild() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final metrics = BortMetrics.of(context, compact: true);
    final subs = widget.subsBuilder != null
        ? widget.subsBuilder!()
        : (widget.subs ?? const <PultSpec>[]);
    final sheetMaxHeight = MediaQuery.sizeOf(context).height -
        widget.side * 2 -
        metrics.unit(0.5);

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onClosed,
            child: Container(color: Colors.transparent),
          ),
        ),
        Positioned.fill(
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: widget.side * 0.4,
                  vertical: widget.side + metrics.unit(0.3),
                ),
                child: CallbackShortcuts(
                  bindings: <ShortcutActivator, VoidCallback>{
                    const SingleActivator(LogicalKeyboardKey.escape):
                        widget.onClosed,
                  },
                  child: Focus(
                    autofocus: true,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: sheetMaxHeight,
                      ),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: widget.bg,
                          border: Border.all(
                            color: widget.signal,
                            width: 1,
                          ),
                          borderRadius:
                              BorderRadius.circular(metrics.radius * 0.6),
                        ),
                        child: Padding(
                          padding: EdgeInsets.all(widget.side * 0.2),
                          child: PultSheetScope(
                            closeSheet: widget.onClosed,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (widget.header != null) ...[
                                  widget.header!,
                                  SizedBox(height: widget.side * 0.15),
                                ],
                                Flexible(
                                  child: SingleChildScrollView(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        for (final spec in subs)
                                          Padding(
                                            padding: EdgeInsets.symmetric(
                                              vertical: widget.side * 0.05,
                                            ),
                                            child: Pult(
                                              spec: spec,
                                              fg: widget.fg,
                                              bg: widget.bg,
                                              signal: widget.signal,
                                              overrideSize: widget.side,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}