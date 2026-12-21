// Pult action sheet used by app and feature screens.

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:polyrutina/shared/presentation/control_row.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';

// The open sheet entry and its completer, so the sheet can be closed
// from outside (the back/escape handler) and replaced on re-open.
OverlayEntry? _currentSheetEntry;
Completer<void>? _currentSheetCompleter;

/// Closes the currently open pult sheet, if any. Returns true when a
/// sheet was closed.
bool closePultSheet() {
  final entry = _currentSheetEntry;
  if (entry == null) return false;
  _currentSheetEntry = null;
  final completer = _currentSheetCompleter;
  _currentSheetCompleter = null;
  if (entry.mounted) entry.remove();
  if (completer != null && !completer.isCompleted) completer.complete();
  return true;
}

/// Shows the action sheet for [subs].
///
/// The sheet is inserted into an [Overlay] rather than pushed as a
/// route, so the screen below stays scrollable: the translucent barrier
/// only closes on a tap; a drag is claimed by the scrollable below.
///
/// [overlay] is required when the calling context is not a descendant
/// of an overlay (the root pult calls from the navigator's own context):
/// pass `navigator.overlay` there. When omitted the nearest root overlay
/// is used.
Future<void> showPultSheet({
  required BuildContext context,
  required List<PultSpec> subs,
  List<PultSpec> Function()? subsBuilder,
  required Color fg,
  required Color bg,
  required Color signal,
  required double side,
  Listenable? rebuildOn,
  bool leftHanded = false,
  OverlayState? overlay,
}) async {
  if (subs.isEmpty) return;
  final state = PultScope.of(context);
  final targetOverlay =
      overlay ?? Overlay.of(context, rootOverlay: true);

  // Replace the previous sheet, if one is open.
  if (_currentSheetEntry != null) {
    closePultSheet();
    await Future<void>.delayed(Duration.zero);
    if (!context.mounted) return;
  }

  final completer = Completer<void>();
  _currentSheetCompleter = completer;

  late final OverlayEntry entry;

  void closeNow() {
    if (!identical(_currentSheetEntry, entry)) return;
    _currentSheetEntry = null;
    _currentSheetCompleter = null;
    if (entry.mounted) entry.remove();
    if (!completer.isCompleted) completer.complete();
  }

  entry = OverlayEntry(
    builder: (ctx) {
      final body = _SheetBody(
        subs: subs,
        fg: fg,
        bg: bg,
        signal: signal,
        side: side,
        state: state,
        closeSheet: closeNow,
        leftHanded: leftHanded,
      );
      final content = rebuildOn == null || subsBuilder == null
          ? body
          : ListenableBuilder(
              listenable: rebuildOn,
              builder: (_, __) => _SheetBody(
                subs: subsBuilder(),
                fg: fg,
                bg: bg,
                signal: signal,
                side: side,
                state: state,
                closeSheet: closeNow,
                leftHanded: leftHanded,
              ),
            );
      return Stack(
        children: [
          // Translucent barrier: a tap outside the sheet closes it; a
          // drag passes to the scrollable below.
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: closeNow,
              child: const SizedBox.expand(),
            ),
          ),
          // The sheet itself, on the handed side. The top inset clears
          // the root pult, which is drawn at the small side.
          Align(
            alignment: leftHanded
                ? AlignmentDirectional.centerEnd
                : AlignmentDirectional.centerStart,
            child: Padding(
              padding: EdgeInsets.only(
                top: ControlRow.reserve(state.smallSide),
              ),
              child: content,
            ),
          ),
        ],
      );
    },
  );

  _currentSheetEntry = entry;
  targetOverlay.insert(entry);
  try {
    await completer.future;
  } finally {
    if (identical(_currentSheetEntry, entry)) {
      _currentSheetEntry = null;
      _currentSheetCompleter = null;
    }
    state.setConfirming(null);
  }
}

class _SheetBody extends StatelessWidget {
  final List<PultSpec> subs;
  final Color fg;
  final Color bg;
  final Color signal;
  final double side;
  final PultState state;
  final VoidCallback closeSheet;
  final bool leftHanded;

  const _SheetBody({
    required this.subs,
    required this.fg,
    required this.bg,
    required this.signal,
    required this.side,
    required this.state,
    required this.closeSheet,
    required this.leftHanded,
  });

  @override
  Widget build(BuildContext context) {
    final strokeW = side / 16;
    final radiusR = side * 0.3;

    final items = <Widget>[
      for (final s in subs)
        Padding(
          padding: EdgeInsetsDirectional.only(
            top: 6,
            bottom: 6,
            start: 8 + s.indent,
            end: 8,
          ),
          child: Pult(
            spec: s,
            fg: fg,
            bg: bg,
            signal: signal,
            overrideSize: side,
          ),
        ),
    ];

    return PultSheetScope(
      closeSheet: closeSheet,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => state.setConfirming(null),
        child: Container(
          decoration: BoxDecoration(
            color: bg,
            // Flat edge against the screen side, rounded edge facing
            // content; directional radius mirrors by itself.
            borderRadius: BorderRadiusDirectional.only(
              topEnd: Radius.circular(radiusR),
              bottomEnd: Radius.circular(radiusR),
            ),
            border: Border(
              top: BorderSide(color: signal, width: strokeW),
              bottom: BorderSide(color: signal, width: strokeW),
              left: leftHanded
                  ? BorderSide(color: signal, width: strokeW)
                  : BorderSide.none,
              right: leftHanded
                  ? BorderSide.none
                  : BorderSide(color: signal, width: strokeW),
            ),
          ),
          child: SafeArea(
            child: IntrinsicWidth(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: items,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}