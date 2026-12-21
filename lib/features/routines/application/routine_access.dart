// Routine state and operations exposed to other feature layers and UI.

import 'package:flutter/foundation.dart';
import 'package:polyrutina/core/data/journal_layer.dart';
import 'package:polyrutina/features/routines/domain/routine.dart';

abstract interface class RoutineAccess implements Listenable {
  List<Routine> get routines;
  bool get anyRunning;
  int? get currentRoutineId;
  String? get lastActiveBlockKind;

  Routine? findRoutine(int id);
  Routine? findRoutineBySourceKey(String key);

  Future<Routine?> duplicateRoutine(
    JournalLayer journal,
    int sourceId, {
    String copyPrefix = 'копия',
    int? createdAt,
    int? at,
  });
  Future<Routine> createRoutine(
    JournalLayer journal, {
    String sourceKey,
    int? createdAt,
    List<int>? fieldParents,
    int? at,
  });
  Future<void> writeSnapshot(JournalLayer journal, Routine routine, {int? at});
  Future<void> renameRoutine(
    JournalLayer journal,
    int id,
    String name, {
    int? at,
  });
  Future<void> deleteRoutine(JournalLayer journal, int id, {int? at});
  // Clears the tombstone and returns the routine to the ordinary lists.
  Future<void> restoreRoutine(JournalLayer journal, int id, {int? at});
  Future<void> setFlags(JournalLayer journal, int id, int flags, {int? at});
  Future<void> setSchedule(
    JournalLayer journal,
    int id,
    int? at, {
    int? journalAt,
  });

  // Repeat series: `seconds` > 0 sets the period; `until` (unix seconds)
  // limits the series, null = no end. Setting zero seconds clears the
  // period the same way clearRepeat does (the end date is kept).
  Future<void> setRepeat(
    JournalLayer journal,
    int id,
    int seconds, {
    int? until,
    int? at,
  });
  // Stops the series; the period becomes zero, the end date is kept for
  // restoring the period later.
  Future<void> clearRepeat(JournalLayer journal, int id, {int? at});

  // Tick acknowledgement: `answerTick` marks the last tick at or before
  // now as answered (clears the overdue state); `snoozeTick` re-schedules
  // the reminder for the same unanswered tick after `seconds`.
  Future<void> answerTick(JournalLayer journal, int id, {int? at});
  Future<void> snoozeTick(
    JournalLayer journal,
    int id,
    int seconds, {
    int? at,
  });

  Future<void> attachToField(
    JournalLayer journal,
    int routineId,
    int nodeId, {
    int? at,
  });
  Future<void> detachFromField(
    JournalLayer journal,
    int routineId,
    int nodeId, {
    int? at,
  });
  Future<void> setCompleted(
    JournalLayer journal,
    int id,
    bool value, {
    int? at,
  });
  Future<void> setBlockTime(
    JournalLayer journal,
    int routineId,
    String kind,
    int seconds, {
    bool? timeEdited,
    int? at,
  });
  Future<void> toggleBlock(
    JournalLayer journal,
    int routineId,
    String kind, {
    bool mutex,
    bool mutexSlots,
    int? at,
  });
  Future<void> pauseBlock(
    JournalLayer journal,
    int routineId,
    String kind, {
    int? at,
  });
}