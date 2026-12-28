// Pult primitives consumed by root_pult, pulse, and feature pult controls.

import 'dart:async';

import 'package:polyrutina/core/localization/providers.dart';
import 'package:polyrutina/shared/application/haptics.dart';
import 'package:polyrutina/shared/application/provider_read.dart';
import 'package:polyrutina/features/settings/application/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:polyrutina/shared/presentation/bort_metrics.dart';
import 'package:polyrutina/shared/presentation/pults/pult_sheet.dart';
import 'package:polyrutina/shared/presentation/sheen.dart';
import 'package:polyrutina/shared/presentation/widgets/confirm_dialog.dart';

/// Shared ring geometry for a pult core.
class PultGeometry {
  const PultGeometry._();

  // Base rim width — one sixteenth of the side.
  static double stroke(double side) => side / 16;
  // Outer corner radius.
  static double rOuter(double side) => side * 0.18;
  // Core fill corner radius.
  static double rCore(double side) => side * 0.10;
  // Selected icon size.
  static double iconSelected(double side) => side * 0.85;
  // Idle icon size.
  static double iconIdle(double side) => side * 0.70;
  // Diameter of the small "has children" indicator.
  static double indicator(double side) =>
      (side / 5 < _minDot ? _minDot : side / 5) * 2;
  static const double _minDot = 6.0;
}

class PultSpec {
  final String id;
  final IconData icon;
  // Optional text sign drawn instead of the icon.
  final String? sign;
  final String? label;
  final String? centerText;
  final bool selected;
  // Disabled pults are drawn muted (mid → fg) and ignore taps.
  final bool disabled;
  final List<PultSpec> Function()? subsBuilder;
  final List<PultSpec> Function()? longSubs;
  final bool confirm;
  final String? confirmTitle;
  final String? confirmSubtitle;
  final String? confirmLabel;
  final String? cancelLabel;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool stayOpen;
  final bool compactLabel;
  // Show the label plate even when global button labels are off.
  final bool alwaysLabel;
  final Listenable? rebuildOn;
  final double indent;

  const PultSpec({
    required this.id,
    required this.icon,
    this.sign,
    this.label,
    this.centerText,
    this.selected = false,
    this.disabled = false,
    this.subsBuilder,
    this.longSubs,
    this.confirm = false,
    this.confirmTitle,
    this.confirmSubtitle,
    this.confirmLabel,
    this.cancelLabel,
    this.onTap,
    this.onLongPress,
    this.stayOpen = false,
    this.compactLabel = false,
    this.alwaysLabel = false,
    this.rebuildOn,
    this.indent = 0,
  });
}

class PultState extends ChangeNotifier {
  double baseSide = 32;
  double maxSide = 64;

  String? _confirmingId;
  String? get confirmingId => _confirmingId;

  void setConfirming(String? id) {
    if (_confirmingId == id) return;
    _confirmingId = id;
    notifyListeners();
  }

  double get side => baseSide > maxSide ? maxSide : baseSide;
  double get smallSide => side * 2 / 3;
}

class PultScope extends InheritedNotifier<PultState> {
  const PultScope({super.key, required PultState state, required super.child})
    : super(notifier: state);

  static PultState of(BuildContext context) {
    final s = context.dependOnInheritedWidgetOfExactType<PultScope>();
    assert(s != null, 'PultScope is not found');
    return s!.notifier!;
  }
}

class PultSheetScope extends InheritedWidget {
  final VoidCallback closeSheet;

  const PultSheetScope({
    super.key,
    required this.closeSheet,
    required super.child,
  });

  static PultSheetScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PultSheetScope>();

  @override
  bool updateShouldNotify(PultSheetScope old) => closeSheet != old.closeSheet;
}

class Pult extends ConsumerWidget {
  final PultSpec spec;
  final double? overrideSize;
  final Color fg;
  final Color bg;
  final Color signal;

  const Pult({
    super.key,
    required this.spec,
    required this.fg,
    required this.bg,
    required this.signal,
    this.overrideSize,
  });

  static final Map<String, double> _labelWidthCache = {};

  void _pulseBort(BuildContext context) {
    try {
      readProvider(context, operationalLayerProvider).pulseBort();
    } catch (_) {}
  }

  void _closeSheetIfNeeded(BuildContext context) {
    if (spec.stayOpen) return;
    final scope = PultSheetScope.maybeOf(context);
    scope?.closeSheet();
  }

  void _run(BuildContext context, PultState state) {
    state.setConfirming(null);
    _closeSheetIfNeeded(context);
    spec.onTap?.call();
  }

  Future<void> _confirm(BuildContext context, PultState state) async {
    final i18n = readProvider(context, i18nProvider)!;
    final ok = await showConfirm(
      context,
      title: spec.confirmTitle ?? i18n.t('common.confirm'),
      subtitle: spec.confirmSubtitle,
      confirmLabel: spec.confirmLabel ?? i18n.t('common.ok'),
      cancelLabel: spec.cancelLabel ?? i18n.t('common.cancel'),
    );
    state.setConfirming(null);
    if (ok) {
      spec.onTap?.call();
    }
  }

  void _execute(BuildContext context, PultState state) {
    state.setConfirming(null);
    if (spec.confirm && spec.onTap != null) {
      final navigatorContext = Navigator.of(
        context,
        rootNavigator: true,
      ).context;
      _closeSheetIfNeeded(context);
      unawaited(_confirm(navigatorContext, state));
      return;
    }
    _run(context, state);
  }

  void _handleTap(BuildContext context, PultState state) {
    if (spec.disabled) return;
    _pulseBort(context);

    if (state.confirmingId == spec.id) {
      _execute(context, state);
      return;
    }

    if (state.confirmingId != null) {
      state.setConfirming(null);
    }

    if (spec.subsBuilder != null) {
      showPultSheet(
        context: context,
        subs: spec.subsBuilder!(),
        subsBuilder: spec.subsBuilder,
        fg: fg,
        bg: bg,
        signal: signal,
        side: state.smallSide,
        rebuildOn: spec.rebuildOn,
        rightHanded: readProvider(
          context,
          operationalLayerProvider,
        ).rightHanded,
      );
      return;
    }
    if (spec.onTap == null && spec.longSubs != null) {
      showPultSheet(
        context: context,
        subs: spec.longSubs!(),
        subsBuilder: spec.longSubs,
        fg: fg,
        bg: bg,
        signal: signal,
        side: state.smallSide,
        rebuildOn: spec.rebuildOn,
        rightHanded: readProvider(
          context,
          operationalLayerProvider,
        ).rightHanded,
      );
      return;
    }

    if (spec.confirm && spec.onTap != null) {
      final bort = readProvider(context, operationalLayerProvider);
      if (bort.haptics) {
        unawaited(triggerHapticFeedback(bort.hapticIntensity));
      }
      state.setConfirming(spec.id);
      return;
    }

    _run(context, state);
  }

  void _handleLongPress(BuildContext context, PultState state) {
    if (spec.disabled) return;
    FocusManager.instance.primaryFocus?.unfocus();
    _pulseBort(context);
    if (state.confirmingId != null) {
      state.setConfirming(null);
    }
    final subs = spec.longSubs ?? spec.subsBuilder;
    if (subs != null) {
      showPultSheet(
        context: context,
        subs: subs(),
        subsBuilder: subs,
        fg: fg,
        bg: bg,
        signal: signal,
        side: state.smallSide,
        rebuildOn: spec.rebuildOn,
        rightHanded: readProvider(
          context,
          operationalLayerProvider,
        ).rightHanded,
      );
      return;
    }
    try {
      spec.onLongPress?.call();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = PultScope.of(context);
    final side = overrideSize ?? state.side;
    final confirming = state.confirmingId == spec.id;
    final bort = ref.watch(operationalLayerProvider);
    final metrics = BortMetrics.of(context);
    final rightHanded = bort.rightHanded;

    final selected = spec.selected;
    final signalOn = selected || confirming;
    final sheenReversed = SheenScope.of(context);

    final pair = sheenPair(
      bg: bg,
      bgsignal: bort.bgsignal,
      fg: fg,
      fgsignal: signal,
      mid: bort.mid,
      signal: signalOn,
      disabled: spec.disabled,
    );
    final rimPair = sheenRimPair(
      from: pair.from,
      to: pair.to,
      bg: bg,
      bgsignal: bort.bgsignal,
      fg: fg,
      fgsignal: signal,
      mid: bort.mid,
      signal: signalOn,
      disabled: spec.disabled,
    );

    // Content colour: bg on the signal pair, fg on the idle pair, mid
    // when disabled.
    final iconColor = spec.disabled
        ? bort.mid
        : (signalOn ? pair.from == fg ? bg : pair.from : fg);

    final baseIconSize = selected
        ? PultGeometry.iconSelected(side)
        : PultGeometry.iconIdle(side);

    final hasCenter = spec.centerText != null;

    Widget glyph;
    if (hasCenter) {
      glyph = Padding(
        padding: EdgeInsets.only(bottom: side * 0.04),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            spec.centerText!,
            style: TextStyle(
              color: iconColor,
              fontFamily: 'monospace',
              fontSize: metrics.textSize(BortTextRole.base),
              height: 1.0,
              decoration: TextDecoration.none,
            ),
          ),
        ),
      );
    } else if (spec.sign != null) {
      glyph = FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          spec.sign!,
          style: TextStyle(
            color: iconColor,
            fontSize: baseIconSize,
            height: 1.0,
            decoration: TextDecoration.none,
          ),
        ),
      );
    } else {
      glyph = Icon(spec.icon, color: iconColor, size: baseIconSize);
    }

    // Core: sheen fill and a single outer rim, 1.5× the base stroke,
    // paid for by shrinking the outer gap so the overall size stays.
    final rimStroke = PultGeometry.stroke(side) * 1.5;
    final gap = PultGeometry.stroke(side) * 0.25;
    final coreRadius = PultGeometry.rCore(side);

    final inner = side - gap * 2;
    final coreFill = Container(
      width: inner,
      height: inner,
      decoration: BoxDecoration(
        gradient: sheenGradient(
          from: pair.from,
          to: pair.to,
          parity: sheenReversed ? 1 : 0,
          inset: bort.sheenPultStep,
        ),
        borderRadius: BorderRadius.circular(coreRadius),
      ),
      child: Center(child: glyph),
    );

    Widget core = Padding(
      padding: EdgeInsets.all(gap),
      child: Stack(
        children: [
          coreFill,
          Positioned.fill(
            child: SheenRim(
              from: rimPair.from,
              to: rimPair.to,
              parity: sheenReversed ? 0 : 1,
              stroke: rimStroke,
              radius: coreRadius,
              inset: bort.sheenPultStep,
            ),
          ),
        ],
      ),
    );

    if (spec.longSubs != null ||
        spec.subsBuilder != null ||
        spec.onLongPress != null) {
      final dotD = PultGeometry.indicator(side);
      final dotColor = signalOn ? pair.from : signal;
      final dotOutline = signalOn ? bort.bgsignal : bg;
      core = Stack(
        clipBehavior: Clip.none,
        children: [
          core,
          PositionedDirectional(
            start: rightHanded ? null : -dotD / 4,
            end: rightHanded ? -dotD / 4 : null,
            bottom: -dotD / 4,
            child: Container(
              width: dotD,
              height: dotD,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
                border: Border.all(color: dotOutline, width: side / 20),
              ),
            ),
          ),
        ],
      );
    }

    Widget scaledCore = AnimatedScale(
      scale: confirming ? 1.25 : 1.0,
      duration: const Duration(milliseconds: 150),
      child: core,
    );

    Widget content;
    final screenW = MediaQuery.of(context).size.width;
    final maxLabelW = screenW - side - 32;
    final hasLabel =
        spec.label != null && (bort.labelsButtons || spec.alwaysLabel);

    if (!hasLabel || maxLabelW < side * 1.5) {
      content = scaledCore;
    } else {
      final labelStyle = Theme.of(context).textTheme.bodyMedium?.copyWith(
        fontSize: metrics.textSize(BortTextRole.base),
        fontWeight: FontWeight.normal,
      );

      final cacheKey =
          '${spec.label}_${side.toStringAsFixed(2)}_${spec.compactLabel}';
      double? textW = _labelWidthCache[cacheKey];

      if (textW == null) {
        final painter = TextPainter(
          text: TextSpan(text: spec.label!, style: labelStyle),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout();
        textW = painter.width;
        _labelWidthCache[cacheKey] = textW;
      }

      final desired = textW + 12;
      final labelWidth = spec.compactLabel
          ? desired.clamp(side * 0.8, maxLabelW)
          : desired.clamp(side * 1.5, maxLabelW);

      // The label plate shares the same sheen as the core.
      final labelWidget = Container(
        height: side * 0.75,
        width: labelWidth,
        decoration: BoxDecoration(
          gradient: sheenGradient(
            from: pair.from,
            to: pair.to,
            parity: sheenReversed ? 1 : 0,
            inset: bort.sheenPultStep,
          ),
          borderRadius: BorderRadiusDirectional.horizontal(
            start: rightHanded ? Radius.zero : const Radius.circular(6),
            end: rightHanded ? const Radius.circular(6) : Radius.zero,
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.noScaling),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              spec.label!,
              style:
                  labelStyle?.copyWith(
                    color: iconColor,
                    decoration: TextDecoration.none,
                  ) ??
                  TextStyle(
                    color: iconColor,
                    fontSize: metrics.textSize(BortTextRole.base),
                    fontWeight: FontWeight.normal,
                    decoration: TextDecoration.none,
                  ),
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ),
        ),
      );

      content = rightHanded
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [scaledCore, labelWidget],
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [labelWidget, scaledCore],
            );
    }

    return TapRegion(
      groupId: state,
      onTapOutside: (_) => state.setConfirming(null),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _handleTap(context, state),
        onLongPress: () => _handleLongPress(context, state),
        child: content,
      ),
    );
  }
}