// Localized help widget used by settings controls through I18n.

import 'package:polyrutina/core/localization/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:polyrutina/shared/presentation/widgets/notice_dialog.dart';

class HelpLabel extends ConsumerWidget {
  // Dictionary key (without the `help.` prefix) — e.g. `bort.scale`.
  final String helpKey;

  // Label text to display. The caller is responsible for translating
  // the visible label; the widget does not re-translate it.
  final String text;

  // Text style (colour, size). Passed through unchanged.
  final TextStyle? style;

  // Optional width; when null, the label shrinks to its content.
  // Use when the label should occupy an explicit width.
  final double? width;

  // Optional text alignment; null keeps the default (start).
  final TextAlign? textAlign;

  // Optional maxLines; only honoured when [wrap] is false. When null
  // and wrap is false, the label stays a single truncated line.
  final int? maxLines;

  // Allow the label to wrap onto several lines. On by default so help
  // labels in the settings sections do not truncate; pass false for
  // one-line labels that must clip with an ellipsis.
  final bool wrap;

  const HelpLabel({
    super.key,
    required this.helpKey,
    required this.text,
    this.style,
    this.width,
    this.textAlign,
    this.maxLines = 1,
    this.wrap = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final i18n = ref.watch(i18nProvider)!;
    final key = 'help.$helpKey';
    final translated = i18n.t(key);
    final hasHelp = translated != key && translated.isNotEmpty;

    // Wrapping labels keep no line cap and no ellipsis; single-line
    // ones clip as before.
    final int? effectiveMaxLines = wrap ? null : (maxLines ?? 1);

    final child = Text(
      text,
      style: style,
      textAlign: textAlign,
      maxLines: effectiveMaxLines,
      overflow: effectiveMaxLines == null ? null : TextOverflow.ellipsis,
    );
    final wrapped = width == null
        ? child
        : SizedBox(width: width, child: child);

    if (!hasHelp) return wrapped;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => showNotice(context, title: i18n.t(key)),
      child: wrapped,
    );
  }
}
