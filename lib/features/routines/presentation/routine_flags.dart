// Maps Routine flags to localized labels consumed by routine pult controls.

import 'package:material_ui/material_ui.dart';

import 'package:polyrutina/core/localization/i18n.dart';
import 'package:polyrutina/core/domain/journal_types.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';

// Keep bit, translation key, icon, and sign entries at the same index.
// JournalFlag.disputable is not listed here: it is a diagnostic bit
// for the journal layer, not a user-facing routine flag. JournalFlag.busted
// IS listed: it is an object mark the user toggles on a routine.
const List<int> kFlagBits = [
  JournalFlag.urgent,
  JournalFlag.emergency,
  JournalFlag.important,
  JournalFlag.complex,
<<<<<<< HEAD
=======
  JournalFlag.busted,
>>>>>>> UI_wrx
];

const List<String> kFlagKeys = [
  'flag.urgent',
  'flag.emergency',
  'flag.important',
<<<<<<< HEAD
  'flag.complex',
=======
  'flag.complexOp',
  'flag.busted',
>>>>>>> UI_wrx
];

const List<IconData> kFlagIcons = [
  Icons.access_time,
  Icons.warning_amber,
  Icons.star_border,
  Icons.fitness_center,
  Icons.build_outlined,
];

// Optional text sign drawn instead of the icon (⚒ for busted).
const List<String?> kFlagSigns = [null, null, null, null, '⚒'];

// Bits visible through kFlagBits. A routine may carry other bits in
// its flags field (disputable, anchored, correction, ...), but only the
// bits in this mask are painted on the plate or by the flag pult.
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
        sign: kFlagSigns[i],
        label: i18n.t(kFlagKeys[i]),
        selected: (flags & f) != 0,
        stayOpen: true,
        onTap: () => onToggle(flags ^ f),
      ),
    );
  }
  return out;
}
