// Embeds trace text, checklist, and attachment actions in routine blocks.

import 'dart:math' as math;

import 'package:polyrutina/core/localization/providers.dart';
import 'package:polyrutina/shared/application/provider_read.dart';
import 'package:polyrutina/features/settings/application/providers.dart';
import 'package:polyrutina/features/traces/application/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:polyrutina/core/application/providers.dart';
import 'package:polyrutina/core/data/journal_layer.dart';
import 'package:polyrutina/features/settings/application/operational_layer.dart';
import 'package:polyrutina/features/traces/application/trace_layer.dart';
import 'package:polyrutina/shared/presentation/widgets/bort_field.dart';
import 'package:polyrutina/shared/presentation/bort_metrics.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';
import 'package:polyrutina/features/traces/presentation/screens/checklist_screen.dart';
import 'package:polyrutina/features/traces/presentation/screens/media_viewer.dart';
import 'package:polyrutina/features/traces/presentation/services/media_picker.dart';
import 'package:polyrutina/features/traces/presentation/trace_media_row.dart';

class TraceFieldActionsController extends ChangeNotifier {
  bool _canSend = false;
  VoidCallback? _send;

  bool get canSend => _canSend;

  void update({required bool canSend, required VoidCallback? send}) {
    final changed = _canSend != canSend || (_send == null) != (send == null);
    _canSend = canSend;
    _send = send;
    if (changed) notifyListeners();
  }

  void send() => _send?.call();
}

class TraceField extends ConsumerStatefulWidget {
  final int objectId;
  final String slot;
  final Color fg;
  final Color dim;
  final Color bg;
  final Color signal;
  // Keep the input field readable when its block is dimmed.
  final Color fieldBg;
  final double side;
  final String blockTitle;
  final String routineTitle;
  final Widget? ticker;
  final bool showControls;
  final TraceFieldActionsController? actionsController;

  const TraceField({
    super.key,
    required this.objectId,
    required this.slot,
    required this.fg,
    required this.dim,
    required this.bg,
    required this.signal,
    Color? fieldBg,
    required this.side,
    this.blockTitle = '',
    this.routineTitle = '',
    this.ticker,
    this.showControls = true,
    this.actionsController,
  }) : fieldBg = fieldBg ?? bg;

  @override
  ConsumerState<TraceField> createState() => _TraceFieldState();
}

class _TraceFieldState extends ConsumerState<TraceField>
    with WidgetsBindingObserver {
  static const int _maxExpandedLines = 24;
  static const int _collapsedLines = 3;
  static const int _emptyLines = 2;

  final _fieldKey = GlobalKey();

  bool _initialized = false;
  bool _isFocused = false;
  String _currentText = '';
  String _lastSent = '';

  int _traceId = -1;

  TraceLayer? _traceLayer;
  OperationalLayer? _bort;
  JournalLayer? _journal;

  String get _key =>
      OperationalLayer.traceDraftKey(widget.objectId, widget.slot);

  // A text trace that has already been saved becomes read-only. The
  // first input locks the trace; later edits go through the journal
  // as corrections, not through this field.
  bool get _locked => _traceId != -1 && _lastSent.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  void _syncActionController({bool defer = false}) {
    final controller = widget.actionsController;
    if (controller == null) return;
    void update() {
      if (!mounted) return;
      controller.update(canSend: _canSend(), send: _send);
    }

    if (defer) {
      WidgetsBinding.instance.addPostFrameCallback((_) => update());
    } else {
      update();
    }
  }

  // Scroll after layout so the expanded field is visible.
  void _ensureVisible() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = _fieldKey.currentContext;
      if (ctx == null) return;
      Scrollable.ensureVisible(ctx, alignment: 0.0, duration: Duration.zero);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Retain layers so pending edits can be saved during dispose.
    _traceLayer = ref.read(traceLayerProvider);
    _bort = ref.read(operationalLayerProvider);
    _journal = readProvider(context, journalLayerProvider);

    if (_initialized) return;
    _initialized = true;
    _reloadFromLayer();
    _syncActionController(defer: true);
  }

  void _reloadFromLayer() {
    final traceLayer = _traceLayer;
    final bort = _bort;
    if (traceLayer == null || bort == null) return;
    final t = traceLayer.findFirstByKindSlot(
      widget.objectId,
      TraceKind.text,
      widget.slot,
    );
    if (t != null) {
      _traceId = t.id;
      _lastSent = t.text;
      _currentText = t.text;
    } else {
      _currentText = bort.draft(_key);
      _lastSent = _currentText;
    }
  }

  @override
  void didUpdateWidget(covariant TraceField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.actionsController != widget.actionsController) {
      oldWidget.actionsController?.update(canSend: false, send: null);
      _syncActionController(defer: true);
    }
  }

  @override
  void dispose() {
    _autoSend();
    widget.actionsController?.update(canSend: false, send: null);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _autoSend();
    }
  }

  @override
  void didChangeMetrics() {
    setState(() {});
    _ensureVisible();
  }

  Future<void> _autoSend() async {
    if (!_initialized) return;

    final traceLayer = _traceLayer;
    final bort = _bort;
    final journal = _journal;
    if (traceLayer == null || bort == null || journal == null) return;

    final text = _currentText;
    if (text == _lastSent) {
      _syncActionController();
      return;
    }

    if (_traceId != -1) {
      await traceLayer.updateText(journal, _traceId, text);
      _lastSent = text;
      bort.markTraceSent(_key);
      _syncActionController();
      if (mounted) setState(() {});
      return;
    }

    if (text.trim().isEmpty) {
      _lastSent = text;
      _syncActionController();
      return;
    }

    final id = await traceLayer.createText(
      journal,
      slot: widget.slot,
      text: text,
      parents: [widget.objectId],
    );
    _traceId = id;
    _lastSent = text;
    bort.markTraceSent(_key);
    _syncActionController();
    if (mounted) setState(() {});
  }

  bool _canSend() => !_locked && _currentText != _lastSent;

  Future<void> _send() async {
    // Unfocusing triggers _autoSend through onCommit.
    FocusManager.instance.primaryFocus?.unfocus();
  }

  void _openChecklist() {
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => ChecklistScreen(
              objectId: widget.objectId,
              slot: widget.slot,
              blockTitle: widget.blockTitle,
              routineTitle: widget.routineTitle,
            ),
          ),
        )
        .then((_) {
          if (mounted) setState(() {});
        });
  }

  // Count non-empty checklist items and their checked subset.
  ({int done, int total}) _checklistCounts() {
    final traceLayer = _traceLayer;
    if (traceLayer == null) return (done: 0, total: 0);
    final t = traceLayer.findFirstByKindSlot(
      widget.objectId,
      TraceKind.checklist,
      widget.slot,
    );
    if (t == null) return (done: 0, total: 0);
    var done = 0;
    var total = 0;
    for (final it in t.items) {
      if (it.text.trim().isEmpty) continue;
      total++;
      if (it.done) done++;
    }
    return (done: done, total: total);
  }

  List<TraceFile> _files() {
    final traceLayer = _traceLayer;
    if (traceLayer == null) return const [];
    final t = traceLayer.findFirstByKindSlot(
      widget.objectId,
      TraceKind.text,
      widget.slot,
    );
    return t?.files ?? const [];
  }

  Future<void> _openMediaPicker() async {
    FocusManager.instance.primaryFocus?.unfocus();
    await showMediaPicker(
      context: context,
      objectId: widget.objectId,
      slot: widget.slot,
    );
    if (mounted) setState(() {});
  }

  void _openMediaViewer(List<TraceFile> files, int index) {
    if (index < 0 || index >= files.length) return;
    final traceLayer = _traceLayer;
    if (traceLayer == null) return;
    final t = traceLayer.findFirstByKindSlot(
      widget.objectId,
      TraceKind.text,
      widget.slot,
    );
    if (t == null) return;
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => MediaViewer(
              traceId: t.id,
              objectId: widget.objectId,
              slot: widget.slot,
              files: files,
              startIndex: index,
              blockTitle: widget.blockTitle,
              routineTitle: widget.routineTitle,
            ),
          ),
        )
        .then((_) {
          if (mounted) setState(() {});
        });
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(traceLayerProvider);
    final bort = ref.watch(operationalLayerProvider);
    final i18n = ref.watch(i18nProvider)!;
    final canSend = _canSend();
    final locked = _locked;
    final pultSide = widget.side;

    // A selected checklist pult means every non-empty item is checked.
    final counts = _checklistCounts();
    final int unchecked = counts.total - counts.done;
    final String? chkCenter = unchecked > 0 ? '$unchecked' : null;
    final bool chkSelected = counts.total > 0;

    final files = _files();

    final metrics = BortMetrics.of(context);

    // Bound the editor height by the available viewport and text scale.
    final bool isEmpty = _currentText.trim().isEmpty;
    final int maxLines;
    final int minLines;
    if (_isFocused || !isEmpty || locked) {
      final mediaInsets = MediaQuery.of(context).viewInsets.bottom;
      final viewInsets = MediaQueryData.fromView(
        View.of(context),
      ).viewInsets.bottom;
      final keyboardInset = math.max(mediaInsets, viewInsets);
      final textScale = MediaQuery.textScalerOf(context).scale(1.0);
      final lineH = metrics.textSize(BortTextRole.edit) * 1.4 * textScale;
      final availableH = (MediaQuery.of(context).size.height - keyboardInset)
          .clamp(0.0, double.infinity)
          .toDouble();
      final reserved = widget.side * 4;
      final heightBudget = ((availableH - reserved) * 0.55)
          .clamp(0.0, availableH)
          .toDouble();
      final inputChrome =
          metrics.fieldPadding * 2 + metrics.fieldBorderWidth * 2;
      final linesThatFit = ((heightBudget - inputChrome) / lineH).floor();
      maxLines = linesThatFit < 1
          ? 1
          : linesThatFit > _maxExpandedLines
          ? _maxExpandedLines
          : linesThatFit;
      minLines = maxLines < _collapsedLines ? maxLines : _collapsedLines;
    } else {
      maxLines = _emptyLines;
      minLines = _emptyLines;
    }

    final fieldWidget = Focus(
      onFocusChange: (hasFocus) {
        if (hasFocus) _ensureVisible();
        setState(() {
          _isFocused = hasFocus;
        });
      },
      child: BortField(
        key: _fieldKey,
        initial: _currentText,
        fg: widget.fg,
        // Once the trace is saved, the field is read-only; further
        // changes go through the journal, not through the field.
        readOnly: locked,
        previewWhenUnfocused: true,
        minLines: minLines,
        maxLines: maxLines,
        hint: i18n.t('routine.block.note'),
        onChanged: (v) {
          _currentText = v;
          bort.setDraft(_key, v);
          setState(() {});
          _syncActionController();
        },
        onCommit: (v) async {
          _currentText = v;
          await _autoSend();
        },
        onSubmitted: () async {
          await _autoSend();
        },
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.showControls) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (widget.ticker != null) widget.ticker!,
              if (widget.ticker != null) SizedBox(width: widget.side * 0.1),
              Pult(
                spec: PultSpec(
                  id: 'checklist',
                  icon: Icons.check_box_outlined,
                  centerText: chkCenter,
                  selected: chkSelected,
                  onTap: _openChecklist,
                ),
                fg: widget.fg,
                bg: widget.bg,
                signal: widget.signal,
                overrideSize: pultSide,
              ),
              SizedBox(width: widget.side * 0.1),
              Pult(
                spec: PultSpec(
                  id: 'send_or_media',
                  icon: canSend ? Icons.edit_note : Icons.attach_file,
                  selected: canSend,
                  onTap: canSend ? _send : _openMediaPicker,
                ),
                fg: widget.fg,
                bg: widget.bg,
                signal: widget.signal,
                overrideSize: pultSide,
              ),
            ],
          ),
          SizedBox(height: widget.side * 0.15),
        ],
        fieldWidget,
        if (files.isNotEmpty) ...[
          SizedBox(height: widget.side * 0.15),
          TraceMediaRow(
            files: files,
            side: widget.side,
            fontSize: metrics.textSize(BortTextRole.caption),
            onOpen: _openMediaViewer,
          ),
        ],
      ],
    );
  }
}

class TraceFieldActions extends ConsumerWidget {
  const TraceFieldActions({
    super.key,
    required this.controller,
    required this.objectId,
    required this.slot,
    required this.blockTitle,
    required this.routineTitle,
    required this.side,
    required this.fg,
    required this.bg,
    required this.signal,
  });

  final TraceFieldActionsController controller;
  final int objectId;
  final String slot;
  final String blockTitle;
  final String routineTitle;
  final double side;
  final Color fg;
  final Color bg;
  final Color signal;

  void _openChecklist(BuildContext context) {
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChecklistScreen(
          objectId: objectId,
          slot: slot,
          blockTitle: blockTitle,
          routineTitle: routineTitle,
        ),
      ),
    );
  }

  Future<void> _openMediaPicker(BuildContext context) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await showMediaPicker(context: context, objectId: objectId, slot: slot);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final traceLayer = ref.watch(traceLayerProvider);
    final bort = ref.watch(operationalLayerProvider);
    final checklist = traceLayer.findFirstByKindSlot(
      objectId,
      TraceKind.checklist,
      slot,
    );
    var done = 0;
    var total = 0;
    if (checklist != null) {
      for (final item in checklist.items) {
        if (item.text.trim().isEmpty) continue;
        total++;
        if (item.done) done++;
      }
    }
    final unchecked = total - done;
    final pultSide = side;

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final canSend = controller.canSend;
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Pult(
              spec: PultSpec(
                id: 'checklist',
                icon: Icons.check_box_outlined,
                centerText: unchecked > 0 ? '$unchecked' : null,
                selected: total > 0,
                onTap: () => _openChecklist(context),
              ),
              fg: fg,
              bg: bg,
              signal: signal,
              overrideSize: pultSide,
            ),
            SizedBox(width: side * 0.1),
            Pult(
              spec: PultSpec(
                id: 'send_or_media',
                icon: canSend ? Icons.edit_note : Icons.attach_file,
                selected: canSend,
                onTap: canSend
                    ? controller.send
                    : () => _openMediaPicker(context),
              ),
              fg: fg,
              bg: bg,
              signal: signal,
              overrideSize: pultSide,
            ),
          ],
        );
      },
    );
  }
}
