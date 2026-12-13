// Root tab selector built on pult geometry and shared by app screens.

import 'package:material_ui/material_ui.dart';

import 'package:polyrutina/shared/presentation/pults/pult_core.dart';

class RootTabItem {
  final IconData icon;
  final String labelKey;
  const RootTabItem({required this.icon, required this.labelKey});
}

/// Corner button that opens the root tab sheet. Drawn with the same
/// geometry as a standard pult — one rim, one fill — so it matches the
/// rest of the interface instead of standing out.
class RootPult extends StatelessWidget {
  final double side;
  final Color fg;
  final Color bg;
  final VoidCallback onOpen;

  const RootPult({
    super.key,
    required this.side,
    required this.fg,
    required this.bg,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (_) => onOpen(),
      child: _core(side),
    );
  }

  Widget _core(double s) {
    final borderW = PultGeometry.stroke(s);

    // Single rim with the app icon inside — no nested rings, so the
    // root reads as a normal pult at the same size.
    return Container(
      width: s,
      height: s,
      decoration: BoxDecoration(
        color: fg,
        borderRadius: BorderRadius.circular(PultGeometry.rOuter(s)),
        border: Border.all(color: fg, width: borderW),
      ),
      child: Center(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(PultGeometry.rCore(s)),
          child: Image.asset(
            'assets/icon.png',
            width: s,
            height: s,
            fit: BoxFit.cover,
          ),
        ),
      ),
    );
  }
}
