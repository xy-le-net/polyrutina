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
    onLongPress: source.onLongPress,
    padding: source.padding,
    fontFamily: source.fontFamily,
    icon: source.icon,
    bgColor: bg,
    color: fg,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rightHanded = ref.watch(operationalLayerProvider).rightHanded;

    // Neutral: plate in foreground colour, text in background colour.
    final nearWidget = _recolour(near, bortFg(ref), bortBg(ref));
    final middleWidgets = [
      for (final m in middle) _recolour(m, bortFg(ref), bortBg(ref)),
    ];
    // Dangerous far takes the signal pair; a plain far stays neutral.
    final farWidget = dangerous
        ? _recolour(far, bortFgsignal(ref), bortBgsignal(ref))
        : _recolour(far, bortFg(ref), bortBg(ref));

    // Right hand: the far action first (outer edge, end alignment),
    // near last; the left hand mirrors. Wrap packs along the reading
    // direction of the row, which stays LTR.
    final ordered = rightHanded
        ? <Widget>[farWidget, ...middleWidgets, nearWidget]
        : <Widget>[nearWidget, ...middleWidgets, farWidget];

    // Wrap shrinks to its content; without a full-width box it hugs the
    // dialog's start edge and the alignment has nothing to work on.
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: rightHanded ? WrapAlignment.end : WrapAlignment.start,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: spacing,
        runSpacing: spacing * 0.5,
        children: ordered,
      ),
    );
  }

  Color bortFg(WidgetRef ref) =>
      ref.read(operationalLayerProvider).fg;
  Color bortBg(WidgetRef ref) =>
      ref.read(operationalLayerProvider).bg;
  Color bortFgsignal(WidgetRef ref) =>
      ref.read(operationalLayerProvider).fgsignal;
  Color bortBgsignal(WidgetRef ref) =>
      ref.read(operationalLayerProvider).bgsignal;
}