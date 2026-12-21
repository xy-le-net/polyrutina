// Maps Routine flags to localized labels consumed by routine pult controls.

import 'package:material_ui/material_ui.dart';

import 'package:polyrutina/core/localization/i18n.dart';
import 'package:polyrutina/core/domain/journal_types.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';

// Keep bit, translation key, and icon entries at the same index.
// JournalFlag.disputable is a journal-row mark and JournalFlag.busted
// is an object mark; neither is a user-facing routine flag.
const List<int> kFlagBits = [
  JournalFlag.urgent,
  JournalFlag.emergency,
  JournalFlag.important,
  JournalFlag.complex,
];

const List<String> kFlagKeys = [
  'flag.urgent',
  'flag.emergency',
  'flag.important',
  'flag.complex',
];

const List<IconData> kFlagIcons = [
  Icons.flag,
  Icons.local_fire_department,
  Icons.star,
  Icons.fitness_center,
];

// Bits visible through kFlagBits. A routine may carry other bits in
// its flags field, but only the bits in this mask are painted on the
// plate or by the flag pult.
final int kFlagBitsMask = kFlagBits.fold(0, (acc, bit) => acc | bit);

List<PultSpec> buildFlagSubs({
  required int flags,
  required I18n i18n,
  required void Function(int) onToggle,
}) {
  final out = <PultSpec>[];
  for (var i = 0; i < kFlagBits.length; i++) {
    final f = kFlagBits[i];
    out.add(
      PultSpec(
        id: 'flag_$i',
        icon: kFlagIcons[i],
        label: i18n.t(kFlagKeys[i]),
        selected: (flags & f) != 0,
        stayOpen: true,
        onTap: () => onToggle(flags ^ f),
      ),
    );
  }
  return out;
}
