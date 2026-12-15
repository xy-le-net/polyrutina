// Pult action sheet used by app and feature screens.

import 'package:material_ui/material_ui.dart';

import 'package:polyrutina/shared/presentation/control_row.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';

// Track the sheet route so it can be removed without popping later routes.
Route<void>? _currentSheetRoute;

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
  // When false (default), tapping a pult keeps the sheet open so
  // several toggles can be changed in a row; the sheet closes only on
  // a tap outside its area. Pass true to close after a single tap.
  bool closeOnSelect = false,
}) async {
  if (subs.isEmpty) return;
  final state = PultScope.of(context);
  final navigator = Navigator.of(context);

  // Remove only the previous sheet, preserving routes beneath it.
  final stale = _currentSheetRoute;
  if (stale != null) {
    if (stale.isActive) {
      navigator.removeRoute(stale);
    }
    _currentSheetRoute = null;
    await Future<void>.delayed(Duration.zero);
    if (!context.mounted) return;
  }

  // The sheet body and scope share this route-specific closer.
  late final RawDialogRoute<void> route;

  void closeNow() {
    if (!route.isActive) return;
    navigator.removeRoute(route);
  }

  // Pult taps call closeSheet; a no-op keeps the sheet open until the
  // barrier is tapped (barrierDismissible is true on the route).
  final VoidCallback sheetClose = closeOnSelect ? closeNow : () {};

  route = RawDialogRoute<void>(
    pageBuilder: (_, __, ___) => const SizedBox.shrink(),
    barrierDismissible: true,
    barrierLabel: '',
    barrierColor: Colors.transparent,
    // Display the sheet without an entrance transition.
    transitionDuration: Duration.zero,
    transitionBuilder: (ctx, anim, _, __) {
      final body = _SheetBody(
        subs: subs,
        fg: fg,
        bg: bg,
        signal: signal,
        side: side,
        state: state,
        closeSheet: sheetClose,
        leftHanded: leftHanded,
      );
      // Directional alignment: `centerEnd` reads as the left edge under
      // RTL, so in left-handed mode the sheet sits on the same side as
      // the pults and the root pult's submenu stays next to the pult.
      return Align(
        alignment: leftHanded
            ? AlignmentDirectional.centerEnd
            : AlignmentDirectional.centerStart,
        child: Padding(
          // Keep the submenu clear of the fixed root pult.
          padding: EdgeInsets.only(top: ControlRow.reserve(state.smallSide)),
          child: rebuildOn == null || subsBuilder == null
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
                    closeSheet: sheetClose,
                    leftHanded: leftHanded,
                  ),
                ),
        ),
      );
    },
  );

  _currentSheetRoute = route;
  try {
    await navigator.push(route);
  } finally {
    if (identical(_currentSheetRoute, route)) {
      _currentSheetRoute = null;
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
            // content. BorderRadiusDirectional mirrors by itself: `end`
            // is right in LTR and left in RTL — the very side the
            // border sits on. A single form now matches the border in
            // both hands; the previous left-handed branch used `start`,
            // which put the rounded corners on the opposite side from
            // the border and made the rim look shifted.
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
