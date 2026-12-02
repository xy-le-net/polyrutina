// Converts RoutineLayer and OperationalLayer state into platform notifications.

import 'package:polyrutina/core/localization/i18n.dart';
import 'package:polyrutina/features/settings/application/operational_layer.dart';
import 'package:polyrutina/features/routines/application/routine_dependencies.dart';
import 'package:polyrutina/features/routines/application/routine_access.dart';
import 'package:polyrutina/core/application/ticker.dart';
import 'package:polyrutina/shared/application/format.dart';
import 'package:polyrutina/core/application/notification_service.dart';

/// Publishes ongoing routine and shift timer state to platform notifications.
class NotificationManager {
  final OperationalLayer bort;
  final RoutineAccess routineLayer;
  final RoutineFieldNameReader fieldNameForId;
  final AppTicker ticker;
  final I18n i18n;

  String _lastShiftBody = '';
  String _lastRoutineBody = '';

  bool _wasShiftActive = false;
  int? _lastRoutineId;
  String? _lastBlockKind;

  // The shift is unified: its identity is the zero-field key.
  static const int _shiftFieldId = 0;

  NotificationManager({
    required this.bort,
    required this.routineLayer,
    required this.fieldNameForId,
    required this.ticker,
    required this.i18n,
  }) {
    ticker.addListener(_onTick);
    _update(force: true);
  }

  void dispose() {
    ticker.removeListener(_onTick);
  }

  void _onTick() {
    _update();
  }

  void _update({bool force = false}) {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    _updateShift(now, force: force);
    _updateRoutine(now, force: force);
  }

  // Recompute the shift total each tick, but push only when visible text
  // changes; Android's notification chronometer handles sub-minute updates.
  void _updateShift(int now, {bool force = false}) {
    final shiftActive = bort.shiftEnabled && bort.onShift(_shiftFieldId);

    if (!shiftActive) {
      if (_wasShiftActive || force) {
        NotificationService.cancelShift();
      }
      _wasShiftActive = false;
      _lastShiftBody = '';
      return;
    }

    final startedAt = bort.shiftStartedAt(_shiftFieldId);
    final sessionSec = startedAt != null ? now - startedAt : 0;
    final totalSec = bort.shiftSecondsNow(_shiftFieldId);

    final title = i18n.t('bort.shift');
    final body =
        '${i18n.t('notif.current')}: ${fmtTime(sessionSec, i18n.t)}\n'
        '${i18n.t('notif.today')}: ${fmtTime(totalSec, i18n.t)}';

    if (force || !_wasShiftActive || body != _lastShiftBody) {
      NotificationService.showShift(
        fieldId: _shiftFieldId,
        title: title,
        body: body,
        elapsedSec: sessionSec,
        stopLabel: _stopLabel(),
      );
      _lastShiftBody = body;
    }
    _wasShiftActive = true;
  }

  // The notification title is the field label; its body contains the routine,
  // active block, and total time. The block timer restarts on a slot change,
  // but the routine total does not.
  void _updateRoutine(int now, {bool force = false}) {
    final currentId = routineLayer.currentRoutineId;
    var currentRoutine = currentId != null
        ? routineLayer.findRoutine(currentId)
        : null;
    if (currentRoutine?.runningBlock == null) {
      currentRoutine = null;
      for (final routine in routineLayer.routines) {
        if (routine.runningBlock == null) continue;
        if (currentRoutine == null ||
            routine.lastActionAt > currentRoutine.lastActionAt) {
          currentRoutine = routine;
        }
      }
    }
    final runningBlock = currentRoutine?.runningBlock;

    if (currentRoutine == null || runningBlock == null) {
      if (_lastRoutineId != null || force) {
        NotificationService.cancelRoutine();
      }
      _lastRoutineId = null;
      _lastBlockKind = null;
      _lastRoutineBody = '';
      return;
    }

    // Use the first linked field as the title, or the shared label if none
    // is linked.
    String fieldName;
    if (currentRoutine.fieldParents.isNotEmpty) {
      final fId = currentRoutine.fieldParents.first;
      final name = fieldNameForId(fId);
      fieldName = name != null && name.isNotEmpty ? name : i18n.t('field.root');
    } else {
      fieldName = i18n.t('field.shared');
    }

    final rTitle = currentRoutine.name.isEmpty
        ? i18n.t('routine.no_name')
        : currentRoutine.name;
    final blockTitle = i18n.t('routine.block.${runningBlock.kind}');
    final blockSec = runningBlock.secondsNowAt(now);
    final totalSec = currentRoutine.totalSeconds;

    // The title carries the field label; the routine name opens
    // the body, so the field name is not repeated inside.
    final title = fieldName;
    final body =
        '$rTitle\n'
        '$blockTitle: ${fmtTime(blockSec, i18n.t)}\n'
        '${i18n.t('notif.total')}: ${fmtTime(totalSec, i18n.t)}';

    if (force ||
        _lastRoutineId != currentRoutine.id ||
        _lastBlockKind != runningBlock.kind ||
        body != _lastRoutineBody) {
      NotificationService.showRoutine(
        routineId: currentRoutine.id,
        title: title,
        body: body,
        elapsedSec: blockSec,
        stopLabel: _stopLabel(),
      );
      _lastRoutineBody = body;
      _lastBlockKind = runningBlock.kind;
    }
    _lastRoutineId = currentRoutine.id;
  }

  String _stopLabel() => bort.lang == 'ru' ? 'Остановить' : 'Stop';
}
