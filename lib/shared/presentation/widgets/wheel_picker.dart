import 'package:polyrutina/core/localization/providers.dart';
import 'package:polyrutina/features/settings/application/providers.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cupertino_ui/cupertino_ui.dart';

import 'package:polyrutina/shared/presentation/bort_metrics.dart';
import 'package:polyrutina/shared/presentation/widgets/dialog_frame.dart';
import 'package:polyrutina/shared/presentation/widgets/link_text.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';

class WheelValuePicker extends StatelessWidget {
  final List<WheelColumn> columns;
  final double side;

  const WheelValuePicker({
    super.key,
    required this.columns,
    required this.side,
  });

  @override
  Widget build(BuildContext context) {
    final bort = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(operationalLayerProvider);
    final metrics = BortMetrics.of(context);
    final columnHeight = side * BortMetrics.wheelHeightFactor;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < columns.length; i++) ...[
          if (i > 0)
            SizedBox(
              height: columnHeight,
              child: Align(
                alignment: const Alignment(0, 0.22),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: side * 0.08),
                  child: Text(
                    columns[i].separator,
                    style: TextStyle(
                      color: bort.fg,
                      fontSize: metrics.textSize(BortTextRole.base),
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              ),
            ),
          SizedBox(
            width: side,
            child: _WheelColumn(column: columns[i], side: side),
          ),
        ],
      ],
    );
  }

  static Future<int?> showDurationWheelPicker(
    BuildContext context, {
    required int initialSeconds,
    int maxHours = 24,
  }) {
    final side = PultScope.of(context).smallSide;
    final i18n = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(i18nProvider)!;
    final maxSeconds = maxHours * 3600;
    final clampedSeconds = initialSeconds.clamp(0, maxSeconds).toInt();
    var hours = clampedSeconds ~/ 3600;
    var minutes = (clampedSeconds % 3600) ~/ 60;
    var seconds = clampedSeconds % 60;

    return showDialog<int>(
      context: context,
      barrierColor: Colors.transparent,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => Focus(
          autofocus: true,
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.escape): () =>
                  Navigator.of(dialogContext).pop(),
              const SingleActivator(LogicalKeyboardKey.enter): () =>
                  Navigator.of(
                    dialogContext,
                  ).pop(hours * 3600 + minutes * 60 + seconds),
              const SingleActivator(LogicalKeyboardKey.numpadEnter): () =>
                  Navigator.of(
                    dialogContext,
                  ).pop(hours * 3600 + minutes * 60 + seconds),
            },
            child: DialogFrame(
              onDismiss: () => Navigator.of(dialogContext).pop(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: side * 4.2,
                    height: side * BortMetrics.wheelHeightFactor,
                    child: WheelValuePicker(
                      columns: [
                        WheelColumn(
                          label: i18n.t('notice.hours'),
                          value: hours,
                          itemCount: maxHours + 1,
                          onChanged: (value) => setState(() => hours = value),
                          formatter: (value) =>
                              value.toString().padLeft(2, '0'),
                        ),
                        WheelColumn(
                          label: i18n.t('notice.minutes'),
                          value: minutes,
                          itemCount: 60,
                          onChanged: (value) => setState(() => minutes = value),
                          formatter: (value) =>
                              value.toString().padLeft(2, '0'),
                        ),
                        WheelColumn(
                          label: i18n.t('notice.seconds'),
                          value: seconds,
                          itemCount: 60,
                          onChanged: (value) => setState(() => seconds = value),
                          formatter: (value) =>
                              value.toString().padLeft(2, '0'),
                        ),
                      ],
                      side: side,
                    ),
                  ),
                  SizedBox(height: side * 0.3),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Pult(
                        spec: PultSpec(
                          id: 'wheel_reset',
                          icon: Icons.replay,
                          confirm: true,
                          onTap: () => setState(() {
                            hours = 0;
                            minutes = 0;
                            seconds = 0;
                          }),
                        ),
                        fg: ProviderScope.containerOf(
                          context,
                          listen: false,
                        ).read(operationalLayerProvider).fg,
                        bg: ProviderScope.containerOf(
                          context,
                          listen: false,
                        ).read(operationalLayerProvider).bg,
                        signal: ProviderScope.containerOf(
                          context,
                          listen: false,
                        ).read(operationalLayerProvider).fgsignal,
                        overrideSize: side,
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          LinkText(
                            text: i18n.t('common.cancel'),
                            fontSize: BortMetrics.of(
                              context,
                              compact: true,
                            ).actionFontSize,
                            padding: BortMetrics.of(
                              context,
                              compact: true,
                            ).actionPadding,
                            onTap: () => Navigator.of(dialogContext).pop(),
                          ),
                          SizedBox(
                            width: BortMetrics.of(
                              context,
                              compact: true,
                            ).actionGap,
                          ),
                          LinkText(
                            text: i18n.t('common.ok'),
                            fontSize: BortMetrics.of(
                              context,
                              compact: true,
                            ).actionFontSize,
                            padding: BortMetrics.of(
                              context,
                              compact: true,
                            ).actionPadding,
                            onTap: () => Navigator.of(
                              dialogContext,
                            ).pop(hours * 3600 + minutes * 60 + seconds),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class WheelColumn {
  final String label;
  final String separator;
  final int value;
  final int itemCount;
  final ValueChanged<int> onChanged;
  final String Function(int)? formatter;
  final BortTextRole textRole;

  const WheelColumn({
    required this.label,
    this.separator = '',
    required this.value,
    required this.itemCount,
    required this.onChanged,
    this.formatter,
    this.textRole = BortTextRole.base,
  });
}

class _WheelColumn extends StatefulWidget {
  final WheelColumn column;
  final double side;

  const _WheelColumn({required this.column, required this.side});

  @override
  State<_WheelColumn> createState() => _WheelColumnState();
}

class _WheelColumnState extends State<_WheelColumn> {
  static const int _loopBase = 1000;

  late final FixedExtentScrollController _controller;
  late int _selectedValue;
  int _lastAcceptedIndex = 0;
  int _userPointerCount = 0;

  int get _loopOffset => _loopBase * widget.column.itemCount;

  int get _boundedValue =>
      widget.column.value.clamp(0, widget.column.itemCount - 1).toInt();

  int get _centeredItem => _loopOffset + _boundedValue;

  @override
  void initState() {
    super.initState();
    _selectedValue = _boundedValue;
    _lastAcceptedIndex = _centeredItem;
    _controller = FixedExtentScrollController(initialItem: _centeredItem);
  }

  @override
  void didUpdateWidget(covariant _WheelColumn oldWidget) {
    super.didUpdateWidget(oldWidget);
    final value = _boundedValue;
    if (value != _selectedValue) {
      _selectedValue = value;
      _lastAcceptedIndex = _centeredItem;
      _controller.jumpToItem(_centeredItem);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bort = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(operationalLayerProvider);
    final column = widget.column;
    final side = widget.side;
    final linkSize = BortMetrics.of(context).textSize(column.textRole);
    const itemExtentFactor = 0.65;
    final itemExtent = side * itemExtentFactor;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: side * BortMetrics.wheelLabelHeightFactor,
          child: Center(
            child: Text(
              column.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: bort.mid,
                fontSize: BortMetrics.of(
                  context,
                  compact: true,
                ).textSize(BortTextRole.caption),
                height: 1.0,
                decoration: TextDecoration.none,
              ),
            ),
          ),
        ),
        SizedBox(height: side * BortMetrics.wheelLabelGapFactor),
        SizedBox(
          width: side,
          height: side * BortMetrics.wheelViewportHeightFactor,
          child: Listener(
            onPointerDown: (_) => _userPointerCount++,
            onPointerUp: (_) => _userPointerCount = 0,
            onPointerCancel: (_) => _userPointerCount = 0,
            child: CupertinoPicker.builder(
              scrollController: _controller,
              itemExtent: itemExtent,
              useMagnifier: true,
              magnification: 1.1,
              diameterRatio: 1.5,
              squeeze: 1.05,
              selectionOverlay: const SizedBox.shrink(),
              childCount: null,
              onSelectedItemChanged: (value) {
                final delta = value - _lastAcceptedIndex;
                final isWheel = _userPointerCount == 0;
                if (isWheel && delta.abs() > 1) {
                  _controller.jumpToItem(_lastAcceptedIndex + delta.sign);
                  return;
                }
                _lastAcceptedIndex = value;
                final normalized = value % column.itemCount;
                if (normalized != _selectedValue) {
                  setState(() => _selectedValue = normalized);
                  column.onChanged(normalized);
                }
              },
              itemBuilder: (context, i) {
                final value = i % column.itemCount;
                final isSelected = value == _selectedValue;
                final label = column.formatter?.call(value) ?? value.toString();
                if (!isSelected) {
                  return Container(
                    alignment: Alignment.center,
                    child: Text(
                      label,
                      style: TextStyle(
                        color: bort.fg,
                        fontSize: linkSize,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  );
                }
                return Center(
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
                      child: Text(
                        label,
                        style: TextStyle(
                          color: bort.bgsignal,
                          fontSize: linkSize,
                          height: 1.0,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
