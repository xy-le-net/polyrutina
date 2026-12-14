// tools/nightscribe/nightscribe_actions_test.dart
// Unit tests for NightscribeActionTable and NightscribePlanState.
// Covers the action-kind catalogue, the plan-state getters, the
// adaptive multipliers for representative kinds (grow, shrink, floors,
// thread doubling, write-observation decay, close-portal growth),
// specificity of the physically-impossible zeroes, and the weight
// arithmetic base * adaptive * hourMult that the picker relies on.
//
// All tests are deterministic: hourMult is passed explicitly (1.0
// unless a test cares about the multiplier), and no test reads the
// wall clock.

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'nightscribe_actions.dart';
import 'nightscribe_vocab.dart';

// ---- Helpers ----

/// A plan state with every target derived from a single density
/// coefficient d, matching NightscribeConfig's derivation.
NightscribePlanState _state({int d = 3}) => NightscribePlanState(
  targetFields: d,
  targetBranches: d,
  targetRoutines: 20 * d,
  targetTraces: 6 * d,
  targetPhoto: 4 * d,
  targetAudio: 2 * d,
  targetVideo: d,
  targetGeo: 2 * d,
  targetFile: d,
  targetOthers: d,
  targetThreads: 1 + d,
);

PlanRoutine _routine({
  int id = 1,
  String name = 'r',
  String lastBlockKind = '',
  bool running = false,
  bool completed = false,
  bool hasScheduled = false,
  bool hasNotice = false,
  int flags = 0,
}) => PlanRoutine(
  id: id,
  name: name,
  lastBlockKind: lastBlockKind,
  running: running,
  completed: completed,
  hasScheduled: hasScheduled,
  hasNotice: hasNotice,
  flags: flags,
);

/// A plot thread whose next beat is writeObservation; used to exercise
/// the _writeObsMult doubling path.
const PlotThread _obsThread = PlotThread(
  name: 'obs',
  archetype: ThreadArchetype.routine,
  routineName: 'r',
  otherKind: 'lightMage',
  beats: ['writeObservation', 'writeReport'],
  summary: 'obs',
);

/// A plot thread whose next beat is writeTextTrace; used to exercise
/// the _threadMult doubling for non-observation kinds.
const PlotThread _textThread = PlotThread(
  name: 'txt',
  archetype: ThreadArchetype.routine,
  routineName: 'r',
  otherKind: 'lightMage',
  beats: ['writeTextTrace', 'writeReport'],
  summary: 'txt',
);

/// The single table the tests share. Building it once keeps the test
/// file cheap and means a change to a spec is visible everywhere.
final NightscribeActionTable _table = NightscribeActionTable.standard();

/// Weight of [kind] at the given state, hourMult defaulting to 1.0.
double _w(String kind, NightscribePlanState state, {double hourMult = 1.0}) {
  final spec = _table.specs.firstWhere((s) => s.kind == kind);
  return spec.weight(state, hourMult);
}

void main() {
  // ---- catalogue ----

  group('ActionKind.all', () {
    test('contains every declared kind exactly once', () {
      expect(ActionKind.all, hasLength(47));
      final unique = ActionKind.all.toSet();
      expect(unique.length, ActionKind.all.length);
    });

    test('every entry has a matching spec in the standard table', () {
      final specKinds = _table.specs.map((s) => s.kind).toSet();
      for (final k in ActionKind.all) {
        expect(specKinds, contains(k), reason: 'missing spec for $k');
      }
    });

    test('the table has no specs beyond ActionKind.all', () {
      final declared = ActionKind.all.toSet();
      for (final spec in _table.specs) {
        expect(
          declared,
          contains(spec.kind),
          reason: 'undeclared ${spec.kind}',
        );
      }
    });
  });

  // ---- plan-state getters ----

  group('NightscribePlanState getters', () {
    test('counts on an empty state are zero', () {
      final s = _state();
      expect(s.runningCount, 0);
      expect(s.openCount, 0);
      expect(s.completedCount, 0);
      expect(s.scheduledCount, 0);
      expect(s.noticeCount, 0);
      expect(s.traceCount, 0);
      expect(s.openChecklistItems, 0);
      expect(s.anyInWork, isFalse);
    });

    test('counts reflect the routine map', () {
      final s = _state();
      s.routines[1] = _routine(id: 1, running: true, lastBlockKind: 'work');
      s.routines[2] = _routine(
        id: 2,
        running: true,
        lastBlockKind: 'prep',
        hasScheduled: true,
      );
      s.routines[3] = _routine(
        id: 3,
        completed: true,
        hasScheduled: true,
        hasNotice: true,
      );
      expect(s.runningCount, 2);
      expect(s.openCount, 2);
      expect(s.completedCount, 1);
      expect(s.scheduledCount, 2);
      expect(s.noticeCount, 1);
      expect(s.anyInWork, isTrue);
    });

    test('anyInWork requires running and lastBlockKind == work', () {
      final s = _state();
      s.routines[1] = _routine(id: 1, running: true, lastBlockKind: 'transit');
      expect(s.anyInWork, isFalse);
      s.routines[2] = _routine(id: 2, running: true, lastBlockKind: 'work');
      expect(s.anyInWork, isTrue);
    });

    test('openChecklistItems sums PlanTrace.openItems', () {
      final s = _state();
      s.traces[10] = PlanTrace(
        id: 10,
        routineId: 1,
        kind: 'checklist',
        slot: 'work',
        openItems: 3,
      );
      s.traces[11] = PlanTrace(
        id: 11,
        routineId: 1,
        kind: 'checklist',
        slot: 'prep',
        openItems: 2,
      );
      expect(s.openChecklistItems, 5);
      expect(s.traceCount, 2);
    });
  });

  // ---- weight arithmetic ----

  group('weight arithmetic', () {
    test('base * adaptive * hourMult', () {
      final s = _state(d: 3); // targetRoutines = 60
      // createRoutine: base 30, adaptive _grow(0, 60) = 1.0.
      expect(_w(ActionKind.createRoutine, s), closeTo(30.0, 1e-9));
      expect(
        _w(ActionKind.createRoutine, s, hourMult: 1.5),
        closeTo(45.0, 1e-9),
      );
      expect(
        _w(ActionKind.createRoutine, s, hourMult: 0.5),
        closeTo(15.0, 1e-9),
      );
    });

    test('flag bases are the ones declared in the table', () {
      // The flag kinds' adaptive is constant 1.0, so weight == base *
      // hourMult. These are the post-tuning bases; the earlier halves
      // were 0.5/0.6/0.2/0.3/0.1.
      final s = _state();
      expect(_w(ActionKind.flagUrgent, s), closeTo(0.25, 1e-9));
      expect(_w(ActionKind.flagImportant, s), closeTo(0.3, 1e-9));
      expect(_w(ActionKind.flagEmergency, s), closeTo(0.1, 1e-9));
      expect(_w(ActionKind.flagComplex, s), closeTo(0.15, 1e-9));
      expect(_w(ActionKind.flagBusted, s), closeTo(0.05, 1e-9));
    });
  });

  // ---- _grow behaviour via kinds ----

  group('grow behaviour', () {
    test('createRoutine at 0/60 has adaptive 1.0', () {
      final s = _state(d: 3);
      expect(_w(ActionKind.createRoutine, s), closeTo(30.0, 1e-9));
    });

    test('createRoutine at 60/60 falls to the 0.1 floor', () {
      final s = _state(d: 3);
      for (var i = 1; i <= 60; i++) {
        s.routines[i] = _routine(id: i);
      }
      // base 30 * 0.1 = 3.0
      expect(_w(ActionKind.createRoutine, s), closeTo(3.0, 1e-9));
    });

    test('createFieldNode at target uses the 0.02 floor', () {
      final s = _state(d: 3);
      s.fields = 3;
      // base 60 * 0.02 = 1.2
      expect(_w(ActionKind.createFieldNode, s), closeTo(1.2, 1e-9));
    });

    test('attachNode at target uses the 0.02 floor', () {
      final s = _state(d: 3);
      s.branches = 3;
      // base 20 * 0.02 = 0.4
      expect(_w(ActionKind.attachNode, s), closeTo(0.4, 1e-9));
    });

    test('scheduleRoutine at 0/0 falls back to 1.0 (empty pool)', () {
      // _grow returns 1.0 when target <= 0; with no routines, target
      // is 0, so scheduleRoutine keeps its full base.
      final s = _state(d: 3);
      expect(_w(ActionKind.scheduleRoutine, s), closeTo(200.0, 1e-9));
    });
  });

  // ---- _shrink behaviour via kinds ----

  group('shrink behaviour', () {
    test('renameRoutine at target is 1.0', () {
      final s = _state(d: 3);
      for (var i = 1; i <= 60; i++) {
        s.routines[i] = _routine(id: i);
      }
      // base 8 * 1.0 = 8
      expect(_w(ActionKind.renameRoutine, s), closeTo(8.0, 1e-9));
    });

    test('renameRoutine above target is capped at 1.0', () {
      final s = _state(d: 3);
      // 120 routines vs target 60: current/target = 2.0, capped to 1.0.
      for (var i = 1; i <= 120; i++) {
        s.routines[i] = _routine(id: i);
      }
      expect(_w(ActionKind.renameRoutine, s), closeTo(8.0, 1e-9));
    });

    test('renameRoutine at 0/target falls to the 0.1 floor', () {
      final s = _state(d: 3);
      // 0/60 = 0, floored to 0.1. base 8 * 0.1 = 0.8
      expect(_w(ActionKind.renameRoutine, s), closeTo(0.8, 1e-9));
    });
  });

  // ---- physically impossible kinds ----

  group('zero-weight kinds', () {
    test('pauseBlock has zero weight when no routine runs', () {
      final s = _state();
      expect(_w(ActionKind.pauseBlock, s), 0.0);
    });

    test('closePortal has zero weight when the portal is closed', () {
      final s = _state();
      expect(_w(ActionKind.closePortal, s), 0.0);
    });

    test('respondToCall has zero weight when no call is active', () {
      final s = _state();
      expect(_w(ActionKind.respondToCall, s), 0.0);
    });

    test('negotiateOther has zero weight when no Other is present', () {
      final s = _state();
      expect(_w(ActionKind.negotiateOther, s), 0.0);
    });

    test('updateChecklistItems has zero weight when nothing is open', () {
      final s = _state();
      expect(_w(ActionKind.updateChecklistItems, s), 0.0);
    });

    test('stopShift has zero weight when not in shift phase', () {
      final s = _state();
      // default shiftPhase is 'off'
      expect(_w(ActionKind.stopShift, s), 0.0);
    });
  });

  // ---- specific multipliers ----

  group('specific multipliers', () {
    test('pauseBlock scales linearly with runningCount', () {
      final s = _state();
      s.routines[1] = _routine(id: 1, running: true);
      s.routines[2] = _routine(id: 2, running: true);
      // base 20 * adaptive (2) = 40
      expect(_w(ActionKind.pauseBlock, s), closeTo(40.0, 1e-9));
    });

    test('closePortal grows by 1/3 per portalAgeSteps', () {
      final s = _state();
      s.portalOpen = true;
      s.portalAgeSteps = 0;
      expect(_w(ActionKind.closePortal, s), closeTo(30.0, 1e-9));
      s.portalAgeSteps = 3;
      expect(_w(ActionKind.closePortal, s), closeTo(60.0, 1e-9));
      s.portalAgeSteps = 6;
      expect(_w(ActionKind.closePortal, s), closeTo(90.0, 1e-9));
    });

    test('respondToCall is 1.5 when a call is active', () {
      final s = _state();
      s.callActive = true;
      // base 12 * 1.5 = 18
      expect(_w(ActionKind.respondToCall, s), closeTo(18.0, 1e-9));
    });

    test('startShift and stopShift follow the phase', () {
      final s = _state();
      s.shiftPhase = 'off';
      expect(_w(ActionKind.startShift, s), closeTo(200.0, 1e-9));
      expect(_w(ActionKind.stopShift, s), 0.0);
      s.shiftPhase = 'shift';
      expect(_w(ActionKind.startShift, s), 0.0);
      expect(_w(ActionKind.stopShift, s), closeTo(200.0, 1e-9));
    });

    test('completeRoutine adapts by openCount/2, capped at 3.0', () {
      final s = _state();
      // Empty: openCount 0 → adaptive = min(3, 0) = 0, so weight 0.
      expect(_w(ActionKind.completeRoutine, s), 0.0);
      s.routines[1] = _routine(id: 1);
      s.routines[2] = _routine(id: 2);
      // openCount 2 → adaptive = 1.0; base 5 * 1.0 = 5
      expect(_w(ActionKind.completeRoutine, s), closeTo(5.0, 1e-9));
      for (var i = 3; i <= 10; i++) {
        s.routines[i] = _routine(id: i);
      }
      // openCount 10 → adaptive capped at 3.0; 5 * 3 = 15
      expect(_w(ActionKind.completeRoutine, s), closeTo(15.0, 1e-9));
    });

    test('updateChecklistItems grows with open items, capped at 2.0', () {
      final s = _state();
      s.traces[10] = PlanTrace(
        id: 10,
        routineId: 1,
        kind: 'checklist',
        slot: 'work',
        openItems: 1,
      );
      // adaptive = min(2, 1 + 1*0.2) = 1.2; 15 * 1.2 = 18
      expect(_w(ActionKind.updateChecklistItems, s), closeTo(18.0, 1e-9));
      s.traces[10]!.openItems = 20;
      // adaptive = min(2, 1 + 20*0.2) = min(2, 5) = 2.0; 15 * 2 = 30
      expect(_w(ActionKind.updateChecklistItems, s), closeTo(30.0, 1e-9));
    });
  });

  // ---- thread multipliers ----

  group('thread multipliers', () {
    test('writeTextTrace doubles with a matching thread beat', () {
      final s = _state();
      // No thread: adaptive 1.0.
      expect(_w(ActionKind.writeTextTrace, s), closeTo(30.0, 1e-9));
      // With a thread whose next beat is writeTextTrace.
      s.threads.add(
        PlanThread(
          thread: _textThread,
          routineId: 1,
          otherKind: 'lightMage',
          otherName: 'X',
        ),
      );
      // adaptive 2.0; base 30 * 2 = 60
      expect(_w(ActionKind.writeTextTrace, s), closeTo(60.0, 1e-9));
    });

    test(
      'writeObservation doubles when its beat is next, even outside work',
      () {
        final s = _state();
        s.threads.add(
          PlanThread(
            thread: _obsThread,
            routineId: 1,
            otherKind: 'lightMage',
            otherName: 'X',
          ),
        );
        // adaptive 2.0; base 15 * 2 = 30
        expect(_w(ActionKind.writeObservation, s), closeTo(30.0, 1e-9));
      },
    );

    test('writeObservation drops to 0.2 outside work and without a thread', () {
      final s = _state();
      s.routines[1] = _routine(id: 1, running: true, lastBlockKind: 'prep');
      // adaptive 0.2; base 15 * 0.2 = 3
      expect(_w(ActionKind.writeObservation, s), closeTo(3.0, 1e-9));
    });

    test('writeObservation stays at 1.0 when any routine is in work', () {
      final s = _state();
      s.routines[1] = _routine(id: 1, running: true, lastBlockKind: 'work');
      // adaptive 1.0; base 15 * 1.0 = 15
      expect(_w(ActionKind.writeObservation, s), closeTo(15.0, 1e-9));
    });
  });

  // ---- applicable and pick ----

  group('applicable and pick', () {
    test('applicable drops kinds whose weight is zero', () {
      final s = _state();
      final pool = _table.applicable(s, 1.0);
      // closePortal and pauseBlock have zero weight on an empty state,
      // so they must not be in the pool.
      final kinds = pool.map((p) => p.kind).toSet();
      expect(kinds, isNot(contains(ActionKind.closePortal)));
      expect(kinds, isNot(contains(ActionKind.pauseBlock)));
      // The pool is otherwise non-empty.
      expect(pool, isNotEmpty);
    });

    test('applicable weights match spec.weight', () {
      final s = _state();
      for (final p in _table.applicable(s, 1.0)) {
        expect(p.weight, closeTo(_w(p.kind, s), 1e-9));
      }
    });

    test('pick returns a kind that is in ActionKind.all', () {
      final s = _state();
      final kind = _table.pick(Random(7), s, 1.0);
      expect(kind, isNotNull);
      expect(ActionKind.all, contains(kind));
    });

    test('pick returns null only when the pool is empty', () {
      // The standard table has no truly empty state because startShift
      // and the flag kinds have positive weights; but we can force the
      // pool empty by hand-building a table with no specs.
      final empty = NightscribeActionTable(const <NightscribeActionSpec>[]);
      final s = _state();
      expect(empty.pick(Random(1), s, 1.0), isNull);
      expect(empty.applicable(s, 1.0), isEmpty);
    });

    test('pick respects weight bias at a strong skew', () {
      // Build a state where scheduleRoutine (base 300) dominates all
      // else; the picker must return it most of the time over many
      // rolls with a fixed seed.
      final s = _state();
      final rng = Random(2024);
      var scheduled = 0;
      const trials = 200;
      for (var i = 0; i < trials; i++) {
        final k = _table.pick(rng, s, 1.0);
        if (k == ActionKind.scheduleRoutine) scheduled++;
      }
      // scheduleRoutine's share on an empty state is roughly
      // 200 / total; total carries 200 from scheduleRoutine, 200 from
      // startShift (excluded only by the plan's picker, not by the
      // table's), and a few hundred from the rest. Expect a quarter of
      // the picks; a stronger floor would be brittle to further weight
      // changes.
      expect(scheduled, greaterThan(trials ~/ 4));
    });
  });
}
