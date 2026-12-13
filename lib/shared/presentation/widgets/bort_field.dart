// Shared editable field styled with BortMetrics and operational settings.

import 'package:material_ui/material_ui.dart';

import 'package:polyrutina/shared/presentation/bort_metrics.dart';

InputDecoration bortInputDecoration(
  BuildContext context, {
  required Color borderColor,
  Color? focusedBorderColor,
  Color? fillColor,
  String? hintText,
  double? fontSize,
  bool borderless = false,
  EdgeInsets? contentPadding,
  TextStyle? hintStyle,
}) {
  final metrics = BortMetrics.of(context);
  final radius = BorderRadius.circular(metrics.radius);
  final width = metrics.fieldBorderWidth;
  final border = OutlineInputBorder(
    borderSide: BorderSide(color: borderColor, width: width),
    borderRadius: radius,
  );
  final focusedBorder = OutlineInputBorder(
    borderSide: BorderSide(
      color: focusedBorderColor ?? metrics.bort.fgsignal,
      width: width,
    ),
    borderRadius: radius,
  );
  final inputBorder = borderless ? InputBorder.none : border;

  return InputDecoration(
    isDense: true,
    filled: fillColor != null,
    fillColor: fillColor,
    hintText: hintText,
    hintStyle:
        hintStyle ??
        TextStyle(
          color: metrics.bort.mid,
          fontSize: fontSize ?? metrics.textSize(BortTextRole.caption),
        ),
    border: inputBorder,
    enabledBorder: inputBorder,
    focusedBorder: borderless ? InputBorder.none : focusedBorder,
    contentPadding:
        contentPadding ??
        EdgeInsets.symmetric(
          horizontal: borderless ? 0 : metrics.fieldPadding,
          vertical: metrics.fieldPadding,
        ),
  );
}

TextStyle bortInputTextStyle(
  BuildContext context, {
  Color? color,
  double? fontSize,
}) {
  final metrics = BortMetrics.of(context);
  return TextStyle(
    color: color ?? metrics.bort.fg,
    fontSize: fontSize ?? metrics.baseFontSize,
    decoration: TextDecoration.none,
  );
}

class BortField extends StatefulWidget {
  final String initial;
  final Color fg;
  final bool readOnly;
  final String? hint;
  final void Function(String value)? onChanged;
  final Future<void> Function(String value) onCommit;
  final Future<void> Function()? onSubmitted;
  final bool showBorder;
  final bool autofocus;
  final BortTextRole? idleTextRole;
  final double? fontSize;
  final int minLines;
  final int maxLines;
  final bool previewWhenUnfocused;

  const BortField({
    super.key,
    required this.initial,
    required this.fg,
    required this.readOnly,
    required this.onCommit,
    this.onSubmitted,
    this.hint,
    this.onChanged,
    this.showBorder = true,
    this.autofocus = false,
    this.idleTextRole,
    this.fontSize,
    this.minLines = 1,
    this.maxLines = 1,
    this.previewWhenUnfocused = false,
  });

  @override
  State<BortField> createState() => _BortFieldState();
}

class _BortFieldState extends State<BortField> {
  // Height reserved for a horizontal scrollbar on a single-line field.
  // The scrollbar may appear while the text is being edited; keeping the
  // room reserved even when it is hidden avoids a jump when it shows.
  static const double _singleLineScrollbarHeight = 8.0;

  late final TextEditingController _ctrl;
  final _focus = FocusNode();
  final _scrollController = ScrollController();
  late String _lastCommitted;
  Future<void>? _commitFuture;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initial);
    _lastCommitted = widget.initial;
    _focus.addListener(_onFocusChanged);
  }

  void _onFocusChanged() {
    if (!mounted) return;
    setState(() {});
    if (!_focus.hasFocus) _commit();
  }

  @override
  void didUpdateWidget(covariant BortField old) {
    super.didUpdateWidget(old);
    if (old.initial != widget.initial && !_focus.hasFocus) {
      _ctrl.text = widget.initial;
      _lastCommitted = widget.initial;
    }
  }

  Future<void> _commit() async {
    final v = _ctrl.text.trim();
    if (v == _lastCommitted) return;
    final inFlight = _commitFuture;
    if (inFlight != null) {
      await inFlight;
      if (_ctrl.text.trim() != _lastCommitted) await _commit();
      return;
    }

    final future = _commitValue(v);
    _commitFuture = future;
    await future;
  }

  Future<void> _commitValue(String value) async {
    try {
      await widget.onCommit(value);
      _lastCommitted = value;
    } finally {
      _commitFuture = null;
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final metrics = BortMetrics.of(context);
    final bort = metrics.bort;
    final isFocused = _focus.hasFocus;

    final fontSize =
        widget.fontSize ??
        metrics.textSize(
          widget.readOnly || !isFocused
              ? widget.idleTextRole ?? BortTextRole.base
              : BortTextRole.edit,
        );

    // View mode is active for read-only fields or when unfocused with text.
    final viewMode =
        widget.readOnly ||
        (widget.previewWhenUnfocused &&
            !isFocused &&
            _ctrl.text.trim().isNotEmpty);

    // Single-line fields always reserve room for a horizontal scrollbar.
    final singleLine = widget.maxLines == 1;
    final scrollbarPad = singleLine ? _singleLineScrollbarHeight : 0.0;

    // Border, text and cursor follow the mode: view keeps the soft
    // reading look, edit switches to the signal colour.
    final activeColor = viewMode ? bort.mid : bort.fgsignal;
    final textColor = viewMode ? widget.fg : bort.fgsignal;

    final textStyle = bortInputTextStyle(
      context,
      color: textColor,
      fontSize: fontSize,
    );

    // Cursor and selection handles follow the active colour.
    final selectionTheme = TextSelectionThemeData(
      cursorColor: activeColor,
      selectionColor: bort.bgsignal,
      selectionHandleColor: bort.fgsignal,
    );

    // Scrollbar thumb follows the active colour as well.
    final scrollbarTheme = ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(activeColor),
      radius: Radius.circular(metrics.radius),
    );

    Widget content;
    if (viewMode) {
      // Calculate heights based on lines and text size to match TextField.
      final lineH = fontSize * 1.4;
      final minH =
          widget.minLines * lineH + (metrics.fieldPadding * 2) + scrollbarPad;
      final maxH =
          widget.maxLines * lineH +
          (metrics.fieldPadding * 2) +
          (metrics.fieldBorderWidth * 2) +
          scrollbarPad;

      content = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.readOnly ? null : _focus.requestFocus,
        child: Container(
          width: double.infinity,
          constraints: BoxConstraints(minHeight: minH, maxHeight: maxH),
          padding: EdgeInsets.symmetric(
            horizontal: widget.showBorder ? metrics.fieldPadding : 0,
            vertical: metrics.fieldPadding,
          ),
          decoration: widget.showBorder
              ? BoxDecoration(
                  color: bort.bg,
                  border: Border.all(
                    color: bort.mid,
                    width: metrics.fieldBorderWidth,
                  ),
                  borderRadius: BorderRadius.circular(metrics.radius),
                )
              : null,
          child: Scrollbar(
            controller: _scrollController,
            thumbVisibility: true,
            child: SingleChildScrollView(
              controller: _scrollController,
              child: SelectionArea(child: Text(_ctrl.text, style: textStyle)),
            ),
          ),
        ),
      );
    } else {
      content = Scrollbar(
        controller: _scrollController,
        thumbVisibility: true,
        child: TextField(
          controller: _ctrl,
          focusNode: _focus,
          scrollController: _scrollController,
          textDirection: TextDirection.ltr,
          readOnly: widget.readOnly,
          autofocus: widget.autofocus,
          minLines: widget.minLines,
          maxLines: widget.maxLines,
          onTapOutside: (_) => _focus.unfocus(),
          style: textStyle,
          decoration: bortInputDecoration(
            context,
            borderColor: activeColor,
            focusedBorderColor: bort.fgsignal,
            fillColor: isFocused ? bort.bgsignal : bort.bg,
            hintText: widget.hint,
            fontSize: fontSize,
            borderless: !widget.showBorder,
            contentPadding: EdgeInsets.only(
              left: widget.showBorder ? metrics.fieldPadding : 0,
              right: widget.showBorder ? metrics.fieldPadding : 0,
              top: metrics.fieldPadding,
              bottom: metrics.fieldPadding + scrollbarPad,
            ),
          ),
          onChanged: widget.onChanged,
          onSubmitted: (_) async {
            await _commit();
            await widget.onSubmitted?.call();
            if (mounted) _focus.unfocus();
          },
        ),
      );
    }

    return TextSelectionTheme(
      data: selectionTheme,
      child: ScrollbarTheme(data: scrollbarTheme, child: content),
    );
  }
}
