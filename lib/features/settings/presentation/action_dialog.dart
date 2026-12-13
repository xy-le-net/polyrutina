// Entry point for the shift and bort history, rendered through the
// unified TimeLogDialog (see time_log_dialog.dart).

import 'package:material_ui/material_ui.dart';

import 'package:polyrutina/features/settings/presentation/time_log_dialog.dart';

Future<void> showTimeHistory(
  BuildContext context, {
  required String key,
}) async {
  // Both registered series are unified under field 0; there is no
  // per-field history left to address, so the call takes only the
  // series kind.
  await showSeriesLog(context, kind: key);
}
