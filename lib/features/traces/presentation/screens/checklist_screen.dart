// Edits checklist items through TraceLayer operations.

import 'dart:math' as math;

import 'package:polyrutina/core/localization/providers.dart';
import 'package:polyrutina/shared/application/provider_read.dart';
import 'package:polyrutina/features/settings/application/providers.dart';
import 'package:polyrutina/features/traces/application/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:polyrutina/core/application/providers.dart';
import 'package:polyrutina/features/traces/application/trace_layer.dart';
import 'package:polyrutina/shared/presentation/widgets/bort_field.dart';
import 'package:polyrutina/shared/presentation/bort_metrics.dart';
import 'package:polyrutina/shared/presentation/widgets/screen_header.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';
import 'package:polyrutina/shared/presentation/pults/pult_tick.dart';

typedef _Item = ({String text, bool done});

class ChecklistScreen extends ConsumerStatefulWidget {
  final int objectId;
  final String slot;
  final String blockTitle;
  final String routineTitle;

  const ChecklistScreen({
    super.key,
    required this.objectId,
    required this.slot,
    required this.blockTitle,
    required this.routineTitle,
  });

  @override
  ConsumerState<ChecklistScreen> createState() => _ChecklistScreenState();
}

class _ChecklistScreenState extends ConsumerState<ChecklistScreen> {
  int _traceId = -1;
  List<_Item> _items = [];
  final List<TextEditingController> _controllers = [];
  final List<FocusNode> _focusNodes = [];
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _items = [(text: '', done: false)];
    _controllers.add(TextEditingController());
    _focusNodes.add(FocusNode());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    _loadTrace();
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void _loadTrace() {
    final traceLayer = ref.read(traceLayerProvider);
    final t = traceLayer.findFirstByKindSlot(
      widget.objectId,
      TraceKind.checklist,
      widget.slot,
    );
    if (t == null) return;
    _traceId = t.id;
    final loaded = <_Item>[
      for (final e in t.items) (text: e.text, done: e.done),
    ];
    _items = [...loaded, (text: '', done: false)];
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.dispose();
    }
    _controllers.clear();
    _focusNodes.clear();
    for (final it in _items) {
      _controllers.add(TextEditingController(text: it.text));
      _focusNodes.add(FocusNode());
    }
    if (mounted) setState(() {});
  }

  Future<void> _save() async {
    final traceLayer = ref.read(traceLayerProvider);
    final journal = readProvider(context, journalLayerProvider);
    final saved = <TraceItem>[];
    for (var i = 0; i < _items.length; i++) {
      final it = _items[i];
      if (i == _items.length - 1 && it.text.trim().isEmpty) continue;
      saved.add(TraceItem(text: it.text, done: it.done));
    }

    if (_traceId == -1) {
      if (saved.isEmpty) return;
      final id = await traceLayer.createChecklist(
        journal,
        slot: widget.slot,
        items: saved.map((e) => e.text).toList(),
        parents: [widget.objectId],
      );
      _traceId = id;
      final hasDone = saved.any((e) => e.done);
      if (hasDone) {
        await traceLayer.updateItems(journal, id, saved);
      }
    } else {
      await traceLayer.updateItems(journal, _traceId, saved);
    }
  }

  Future<void> _toggleDone(int i) async {
    if (_items[i].text.trim().isEmpty) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _items[i] = (text: _items[i].text, done: !_items[i].done);
    });
    await _save();
  }

  Future<void> _onBlur(int i) async {
    if (i < 0 || i >= _items.length) return;
    final text = _controllers[i].text;
    if (text.trim().isEmpty && i < _items.length - 1) {
      setState(() {
        _items.removeAt(i);
        _controllers[i].dispose();
        _focusNodes[i].dispose();
        _controllers.removeAt(i);
        _focusNodes.removeAt(i);
      });
    } else {
      setState(() {
        _items[i] = (text: text, done: _items[i].done);
      });
    }
    await _save();
  }

  void _ensureTrailingEmpty() {
    if (_items.isEmpty) {
      setState(() {
        _items.add((text: '', done: false));
        _controllers.add(TextEditingController());
        _focusNodes.add(FocusNode());
      });
      return;
    }
    final last = _items.last;
    if (last.text.isNotEmpty) {
      setState(() {
        _items.add((text: '', done: false));
        _controllers.add(TextEditingController());
        _focusNodes.add(FocusNode());
      });
    }
  }

  Future<void> _submitAndAdvance(int i) async {
    final text = _controllers[i].text;
    setState(() {
      _items[i] = (text: text, done: _items[i].done);
    });
    _ensureTrailingEmpty();
    await _save();
    if (_focusNodes.isNotEmpty) {
      _focusNodes.last.requestFocus();
      final ctrl = _controllers.last;
      ctrl.selection = TextSelection.collapsed(offset: ctrl.text.length);
    }
  }

  Future<void> _markAll() async {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      for (var i = 0; i < _items.length; i++) {
        if (_items[i].text.trim().isNotEmpty) {
          _items[i] = (text: _items[i].text, done: true);
        }
      }
    });
    await _save();
  }

  Future<void> _unmarkAll() async {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      for (var i = 0; i < _items.length; i++) {
        _items[i] = (text: _items[i].text, done: false);
      }
    });
    await _save();
  }

  Future<void> _clearAll() async {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      for (final c in _controllers) {
        c.dispose();
      }
      for (final f in _focusNodes) {
        f.dispose();
      }
      _controllers.clear();
      _focusNodes.clear();
      _items = [(text: '', done: false)];
      _controllers.add(TextEditingController());
      _focusNodes.add(FocusNode());
    });
    await _save();
  }

  Future<void> _close() async {
    FocusManager.instance.primaryFocus?.unfocus();
    await _save();
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  ({int done, int total}) _counts() {
    var done = 0;
    var total = 0;
    for (final it in _items) {
      if (it.text.trim().isEmpty) continue;
      total++;
      if (it.done) done++;
    }
    return (done: done, total: total);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(traceLayerProvider);
    final bort = ref.watch(operationalLayerProvider);
    final i18n = ref.watch(i18nProvider)!;
    final side = PultScope.of(context).smallSide;

    final metrics = BortMetrics.of(context, compact: true);
    // Ticks and inputs share the standard side, so a mark lines up
    // with a pult in a routine slot.
    final pultSide = side;
    final measureStyle = bortInputTextStyle(
      context,
      color: bort.fg,
      fontSize: metrics.textSize(BortTextRole.edit),
    );
    final inputLineHeight = TextPainter(
      text: TextSpan(text: ' ', style: measureStyle),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final inputMinHeight = math.max(
      (inputLineHeight.height + side * 0.3 + 2) * 4 / 3,
      pultSide * 1.25,
    );

    final counts = _counts();
    final unchecked = counts.total - counts.done;

    return Scaffold(
      backgroundColor: bort.bg,
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(
              title: widget.blockTitle,
              subtitle: widget.routineTitle,
              exitCenterText: unchecked > 0 ? '$unchecked' : null,
              exitSelected: unchecked > 0,
              onExit: _close,
              exitLongSubs: () => [
                PultSpec(
                  id: 'chk_all',
                  icon: Icons.done_all,
                  label: i18n.t('checklist.mark_all'),
                  confirm: true,
                  onTap: _markAll,
                ),
                PultSpec(
                  id: 'chk_none',
                  icon: Icons.check_box_outline_blank,
                  label: i18n.t('checklist.unmark_all'),
                  confirm: true,
                  onTap: _unmarkAll,
                ),
                PultSpec(
                  id: 'chk_clear',
                  icon: Icons.clear_all,
                  label: i18n.t('checklist.clear_all'),
                  confirm: true,
                  onTap: _clearAll,
                ),
              ],
            ),
            Expanded(
              child: ListView.builder(
                padding: EdgeInsets.fromLTRB(12, 8, 12, side * 1.4),
                itemCount: _items.length,
                itemBuilder: (context, i) {
                  final it = _items[i];
                  final canToggle = it.text.trim().isNotEmpty;
                  final inputSize = metrics.textSize(
                    _focusNodes[i].hasFocus
                        ? BortTextRole.edit
                        : BortTextRole.base,
                  );
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        PultTick(
                          id: 'chk_$i',
                          value: it.done,
                          binary: true,
                          fg: bort.fg,
                          bg: bort.bg,
                          signal: bort.fgsignal,
                          overrideSize: pultSide,
                          onTap: canToggle ? () => _toggleDone(i) : null,
                        ),
                        SizedBox(width: side * 0.15),
                        Expanded(
                          child: Focus(
                            onFocusChange: (hasFocus) {
                              if (mounted) setState(() {});
                              if (!hasFocus) _onBlur(i);
                            },
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: inputMinHeight,
                              ),
                              // Center the field vertically so its text
                              // baseline aligns with the checklist mark.
                              child: Center(
                                child: TextField(
                                  controller: _controllers[i],
                                  focusNode: _focusNodes[i],
                                  textDirection: TextDirection.ltr,
                                  onTapOutside: (_) => _focusNodes[i].unfocus(),
                                  style: bortInputTextStyle(
                                    context,
                                    color: bort.fg,
                                    fontSize: inputSize,
                                  ),
                                  decoration: bortInputDecoration(
                                    context,
                                    borderColor: bort.fg,
                                    focusedBorderColor: bort.bgsignal,
                                    hintText: i18n.t('routine.block.note'),
                                    fontSize: inputSize,
                                    hintStyle: TextStyle(
                                      color: bort.mid,
                                      fontSize: inputSize,
                                    ),
                                    contentPadding: EdgeInsets.all(side * 0.15),
                                  ),
                                  textAlignVertical: TextAlignVertical.center,
                                  onChanged: (v) {
                                    _items[i] = (text: v, done: _items[i].done);
                                    if (i == _items.length - 1 &&
                                        v.isNotEmpty) {
                                      _ensureTrailingEmpty();
                                    }
                                    setState(() {});
                                  },
                                  onSubmitted: (_) => _submitAndAdvance(i),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
