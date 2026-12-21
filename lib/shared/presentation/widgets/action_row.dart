// Row of dialog action links, ordered by hand and danger.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:polyrutina/features/settings/application/providers.dart';
import 'package:polyrutina/shared/presentation/widgets/link_text.dart';

/// Builds a wrap-able row of dialog actions ordered by the dominant
/// hand.
///
/// [near] is the narrative default (safest, most obvious) and sits
/// close to the thumb; [far] is the destructive or interrupting
/// choice and sits away from it. Any [middle] actions sit between the
/// two, keeping the order given. For the left hand the row mirrors.
///
/// The row is a [Wrap], so on a narrow screen the actions spill onto
/// a second line instead of being squeezed; the near action ends up on
/// the last line, still at the thumb's edge.
///
/// Colours: near and middle are neutral (fg plate, bg text); far is
/// signal-coloured when [dangerous] is true, neutral otherwise.
class ActionRow extends ConsumerWidget {
  final LinkText near;
  final LinkText far;
  final List<LinkText> middle;
  final bool dangerous;
  final double spacing;

  const ActionRow({
    super.key,
    required this.near,
    required this.far,
    this.middle = const [],
    this.dangerous = false,
    this.spacing = 12,
  });

  // Copy a LinkText with the given plate and text colours.
  LinkText _recolour(LinkText source, Color bg, Color fg) => LinkText(
    text: source.text,
    fontSize: source.fontSize,
    onTap: source.onTap,
    padding: source.padding,
    fontFamily: source.fontFamily,
    icon: source.icon,
    bgColor: bg,
    color: fg,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bort = ref.watch(operationalLayerProvider);
    final leftHanded = bort.leftHanded;

    // Neutral: plate in foreground colour, text in background colour.
    final nearWidget = _recolour(near, bort.fg, bort.bg);
    final middleWidgets = [
      for (final m in middle) _recolour(m, bort.fg, bort.bg),
    ];
    // Dangerous far takes the signal pair; a plain far stays neutral.
    final farWidget = dangerous
        ? _recolour(far, bort.fgsignal, bort.bgsignal)
        : _recolour(far, bort.fg, bort.bg);

    // Order: the far action first in the right-hand layout (so it sits
    // at the outer edge with end alignment), near first for the left
    // hand. Wrap packs along the reading direction of the row.
    final ordered = leftHanded
        ? <Widget>[nearWidget, ...middleWidgets, farWidget]
        : <Widget>[farWidget, ...middleWidgets, nearWidget];

    // Wrap shrinks to its content; without a full-width box it hugs the
    // dialog's start edge and the alignment has nothing to work on.
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: leftHanded ? WrapAlignment.start : WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: spacing,
        runSpacing: spacing * 0.5,
        children: ordered,
      ),
    );
  }
}
