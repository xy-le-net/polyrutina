// Formats and renders a timer value, ticking on the app ticker.

import 'package:material_ui/material_ui.dart';

import 'package:polyrutina/core/application/ticker.dart';
import 'package:polyrutina/shared/application/format.dart';

class TimerText extends StatefulWidget {
  final int seconds;
  final bool running;
  final Color fg;
  final Color dim;
  final double numberSize;
  final bool colonVisible;
  final String Function(String) t;
  // Optional: when given, the label rebuilds on each tick while the
  // timer is running. Without a ticker the label is static.
  final AppTicker? ticker;
  // Signal colour: fgsignal + underline for an edited or active time.
  final Color? signal;
  final bool edited;

  const TimerText({
    super.key,
    required this.seconds,
    required this.running,
    required this.fg,
    required this.dim,
    required this.numberSize,
    required this.colonVisible,
    required this.t,
    this.ticker,
    this.signal,
    this.edited = false,
  });

  @override
  State<TimerText> createState() => _TimerTextState();
}

class _TimerTextState extends State<TimerText> {
  @override
  void initState() {
    super.initState();
    widget.ticker?.addListener(_onTick);
  }

  @override
  void didUpdateWidget(covariant TimerText old) {
    super.didUpdateWidget(old);
    if (old.ticker != widget.ticker) {
      old.ticker?.removeListener(_onTick);
      widget.ticker?.addListener(_onTick);
    }
  }

  @override
  void dispose() {
    widget.ticker?.removeListener(_onTick);
    super.dispose();
  }

  void _onTick() {
    if (!mounted || !widget.running) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final text = fmtTime(widget.seconds, widget.t);
    final signal = widget.signal ?? widget.fg;
    final color = widget.edited ? signal : widget.fg;
    final style = TextStyle(
      color: color,
      fontSize: widget.numberSize,
      fontFamily: 'monospace',
      height: 1.0,
      decoration: widget.edited
          ? TextDecoration.underline
          : TextDecoration.none,
      decorationColor: signal,
    );
    return Text(text, style: style);
  }
}