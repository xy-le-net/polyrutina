// test/features/routines/domain/routine_timer_test.dart
// Unit tests for RoutineBlock and Routine timer rules: start/pause,
// secondsNowAt against an explicit wall-clock value, setEditedTime with
// and without a running block, block transitions, completion and
// reopening, overdue and notice computation, and lenient JSON parsing.
// Tests never read the wall clock: every method that accepts `at` or
// `now` is called with an explicit value, so the results do not depend
// on when the test runs. Routine.totalSeconds is tested with blocks
// that are not running, so the same guarantee holds.

import 'package:flutter_test/flutter_test.dart';
import 'package:polyrutina/features/routines/domain/routine.dart';

/// Builds a routine with all five standard blocks and no scheduling.
Routine _routine({
  int id = 1,
  String name = '',
  int createdAt = 1000,
  List<int>? fieldParents,
}) => Routine.create(
  id,
  createdAt: createdAt,
  fieldParents: fieldParents ?? const [],
);

void main() {
  group('RoutineBlock', () {
    test('isRunning reflects startedAt', () {
      final b = RoutineBlock(kind: RoutineBlock.prep);
      expect(b.isRunning, isFalse);
      b.start(at: 100);
      expect(b.isRunning, isTrue);
      b.pause(at: 150);
      expect(b.isRunning, isFalse);
    });

    test('secondsNowAt returns accumulator when not running', () {
      final b = RoutineBlock(kind: RoutineBlock.prep, accumulatorSeconds: 75);
      expect(b.secondsNowAt(999999), 75);
    });

    test('secondsNowAt adds elapsed time while running', () {
      final b = RoutineBlock(kind: RoutineBlock.work, accumulatorSeconds: 30);
      b.start(at: 1000);
      expect(b.secondsNowAt(1300), 330);
    });

    test('secondsNowAt never returns negative elapsed', () {
      final b = RoutineBlock(kind: RoutineBlock.work, accumulatorSeconds: 10);
      b.start(at: 1000);
      // now < startedAt (clock skew, reordering): elapsed treated as 0.
      expect(b.secondsNowAt(500), 10);
    });

    test('start is a no-op when already running', () {
      final b = RoutineBlock(kind: RoutineBlock.work);
      b.start(at: 1000);
      b.start(at: 2000);
      expect(b.startedAt, 1000);
    });

    test('start clears the timeEdited mark', () {
      final b = RoutineBlock(kind: RoutineBlock.work, timeEdited: true);
      b.start(at: 1000);
      expect(b.timeEdited, isFalse);
    });

    test('pause adds elapsed time and clears startedAt', () {
      final b = RoutineBlock(kind: RoutineBlock.work, accumulatorSeconds: 50);
      b.start(at: 1000);
      b.pause(at: 1300);
      expect(b.startedAt, isNull);
      expect(b.accumulatorSeconds, 350);
    });

    test('pause is a no-op when not running', () {
      final b = RoutineBlock(kind: RoutineBlock.work, accumulatorSeconds: 50);
      b.pause(at: 1300);
      expect(b.accumulatorSeconds, 50);
      expect(b.startedAt, isNull);
    });

    test(
      'setEditedTime when not running sets accumulator and marks edited',
      () {
        final b = RoutineBlock(kind: RoutineBlock.work);
        b.setEditedTime(900);
        expect(b.accumulatorSeconds, 900);
        expect(b.startedAt, isNull);
        expect(b.timeEdited, isTrue);
      },
    );

    test('setEditedTime with zero clears the edited mark', () {
      final b = RoutineBlock(
        kind: RoutineBlock.work,
        accumulatorSeconds: 600,
        timeEdited: true,
      );
      b.setEditedTime(0);
      expect(b.accumulatorSeconds, 0);
      expect(b.timeEdited, isFalse);
    });

    test('setEditedTime with negative value clamps to zero', () {
      final b = RoutineBlock(kind: RoutineBlock.work);
      b.setEditedTime(-10);
      expect(b.accumulatorSeconds, 0);
    });

    test(
      'setEditedTime while running resets startedAt and clears the mark',
      () {
        final b = RoutineBlock(
          kind: RoutineBlock.work,
          accumulatorSeconds: 100,
        );
        b.start(at: 1000);
        b.setEditedTime(500, at: 2000);
        expect(b.accumulatorSeconds, 500);
        expect(b.startedAt, 2000);
        expect(b.timeEdited, isFalse);
        // Two seconds later: 500 + (2500 - 2000) = 1000.
        expect(b.secondsNowAt(2500), 1000);
      },
    );

    test('JSON round-trip preserves every field', () {
      final b = RoutineBlock(
        kind: RoutineBlock.transit,
        accumulatorSeconds: 77,
        startedAt: 1234,
        timeEdited: true,
      );
      final copy = RoutineBlock.fromJson(b.toJson());
      expect(copy.kind, b.kind);
      expect(copy.accumulatorSeconds, b.accumulatorSeconds);
      expect(copy.startedAt, b.startedAt);
      expect(copy.timeEdited, b.timeEdited);
    });

    test('fromJson rejects a missing or empty kind', () {
      expect(
        () => RoutineBlock.fromJson(<String, dynamic>{}),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => RoutineBlock.fromJson(<String, dynamic>{'kind': ''}),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('Routine.create and block lookup', () {
    test('create seeds the five standard blocks', () {
      final r = _routine();
      expect(r.blocks.map((b) => b.kind).toList(), RoutineBlock.kinds);
      for (final b in r.blocks) {
        expect(b.accumulatorSeconds, 0);
        expect(b.startedAt, isNull);
      }
    });

    test('blockOf finds a block by kind', () {
      final r = _routine();
      expect(r.blockOf(RoutineBlock.work), isNotNull);
      expect(r.blockOf(RoutineBlock.work)!.kind, RoutineBlock.work);
    });

    test('blockOf returns null for an unknown kind', () {
      final r = _routine();
      expect(r.blockOf('nonexistent'), isNull);
    });

    test('runningBlock is null when no block is running', () {
      final r = _routine();
      expect(r.runningBlock, isNull);
    });
  });

  group('block transitions', () {
    test('startBlockAt sets the block running and updates the pulse', () {
      final r = _routine();
      final ok = r.startBlockAt(RoutineBlock.work, 2000);
      expect(ok, isTrue);
      expect(r.blockOf(RoutineBlock.work)!.isRunning, isTrue);
      expect(r.lastPulseAt, 2000);
      expect(r.lastBlockKind, RoutineBlock.work);
    });

    test('startBlockAt on an already running block returns false', () {
      final r = _routine();
      r.startBlockAt(RoutineBlock.work, 2000);
      final ok = r.startBlockAt(RoutineBlock.work, 2500);
      expect(ok, isFalse);
      expect(r.lastPulseAt, 2000);
    });

    test('startBlockAt reopens a completed routine', () {
      final r = _routine();
      r.completeAt(3000);
      expect(r.completed, isTrue);
      r.startBlockAt(RoutineBlock.work, 4000);
      expect(r.completed, isFalse);
      expect(r.completedAt, isNull);
    });

    test('pauseBlockAt accumulates elapsed time', () {
      final r = _routine();
      r.startBlockAt(RoutineBlock.work, 1000);
      final ok = r.pauseBlockAt(RoutineBlock.work, 1300);
      expect(ok, isTrue);
      expect(r.blockOf(RoutineBlock.work)!.isRunning, isFalse);
      expect(r.blockOf(RoutineBlock.work)!.accumulatorSeconds, 300);
      expect(r.lastPulseAt, 1300);
    });

    test('pauseBlockAt on a non-running block returns false', () {
      final r = _routine();
      expect(r.pauseBlockAt(RoutineBlock.work, 1300), isFalse);
    });

    test('pauseRunningBlocksAt pauses every running block', () {
      final r = _routine();
      // The model allows multiple blocks to be running at once; that is
      // the layer's responsibility to prevent, but pauseRunningBlocksAt
      // must handle it.
      r.blockOf(RoutineBlock.prep)!.start(at: 1000);
      r.blockOf(RoutineBlock.work)!.start(at: 1100);
      final paused = r.pauseRunningBlocksAt(1500);
      expect(paused.toSet(), {RoutineBlock.prep, RoutineBlock.work});
      expect(r.runningBlock, isNull);
    });
  });

  group('completion and reopening', () {
    test('completeAt pauses running blocks and marks the routine done', () {
      final r = _routine();
      r.startBlockAt(RoutineBlock.work, 1000);
      final paused = r.completeAt(2000);
      expect(paused, [RoutineBlock.work]);
      expect(r.completed, isTrue);
      expect(r.completedAt, 2000);
      expect(r.runningBlock, isNull);
    });

    test('completeAt on a routine with no running block is still valid', () {
      final r = _routine();
      final paused = r.completeAt(2000);
      expect(paused, isEmpty);
      expect(r.completed, isTrue);
      expect(r.completedAt, 2000);
    });

    test('reopenAt clears completion', () {
      final r = _routine();
      r.completeAt(2000);
      r.reopenAt();
      expect(r.completed, isFalse);
      expect(r.completedAt, isNull);
    });
  });

  group('scheduling and notices', () {
    test('isOverdueAt is false without scheduledAt', () {
      final r = _routine();
      expect(r.isOverdueAt(999999), isFalse);
    });

    test('isOverdueAt is false when completed', () {
      final r = _routine();
      r.scheduledAt = 1000;
      r.completed = true;
      expect(r.isOverdueAt(2000), isFalse);
    });

    test('isOverdueAt is false at the exact due moment', () {
      final r = _routine();
      r.scheduledAt = 1000;
      expect(r.isOverdueAt(1000), isFalse);
    });

    test('isOverdueAt is true after the due moment', () {
      final r = _routine();
      r.scheduledAt = 1000;
      expect(r.isOverdueAt(1500), isTrue);
    });

    test('noticeMoment returns null without scheduledAt', () {
      final r = _routine();
      expect(r.noticeMoment(), isNull);
    });

    test('noticeMoment returns null for non-positive scheduledAt', () {
      final r = _routine();
      r.scheduledAt = 0;
      expect(r.noticeMoment(), isNull);
      r.scheduledAt = -5;
      expect(r.noticeMoment(), isNull);
    });

    test('noticeMoment without a notice returns the due moment', () {
      final r = _routine();
      r.scheduledAt = 5000;
      expect(r.noticeMoment(), 5000);
    });

    test('noticeMoment with a notice returns due minus lead', () {
      final r = _routine();
      r.scheduledAt = 5000;
      r.noticeBeforeSec = 600;
      r.noticeSet = true;
      expect(r.noticeMoment(), 4400);
    });

    test('noticeMoment allows a notice larger than the due moment', () {
      // A lead larger than the due time yields a negative moment; the
      // scheduler is expected to treat it as "fire immediately" rather
      // than something the model must guard.
      final r = _routine();
      r.scheduledAt = 100;
      r.noticeBeforeSec = 600;
      r.noticeSet = true;
      expect(r.noticeMoment(), -500);
    });
  });

  group('derived values', () {
    test('lastActionAt falls back to createdAt when no pulse exists', () {
      final r = _routine(createdAt: 100);
      expect(r.lastActionAt, 100);
    });

    test('lastActionAt uses lastPulseAt when it is later', () {
      final r = _routine(createdAt: 100);
      r.lastPulseAt = 200;
      expect(r.lastActionAt, 200);
    });

    test('lastActionAt ignores a pulse earlier than createdAt', () {
      final r = _routine(createdAt: 500);
      r.lastPulseAt = 100;
      expect(r.lastActionAt, 500);
    });

    test('totalSeconds sums idle block accumulators', () {
      final r = _routine();
      r.blockOf(RoutineBlock.prep)!.accumulatorSeconds = 100;
      r.blockOf(RoutineBlock.work)!.accumulatorSeconds = 200;
      expect(r.totalSeconds, 300);
    });

    test('hasTicker is false for a fresh routine', () {
      expect(_routine().hasTicker, isFalse);
    });

    test('hasTicker is true when any block has elapsed time', () {
      final r = _routine();
      r.blockOf(RoutineBlock.work)!.accumulatorSeconds = 10;
      expect(r.hasTicker, isTrue);
    });

    test(
      'hasTicker is false when the only accumulator was manually edited',
      () {
        final r = _routine();
        r.blockOf(RoutineBlock.work)!.setEditedTime(120);
        expect(r.hasTicker, isFalse);
      },
    );
  });

  group('JSON round-trip', () {
    test('routine survives toJson and fromJson', () {
      final r = _routine(id: 3, name: 'Inspect', createdAt: 500);
      r.scheduledAt = 1000;
      r.noticeBeforeSec = 60;
      r.noticeSet = true;
      r.flags = 5;
      r.blockOf(RoutineBlock.prep)!.accumulatorSeconds = 30;
      r.blockOf(RoutineBlock.work)!.setEditedTime(120);

      final copy = Routine.fromJson(r.toJson());
      expect(copy.id, r.id);
      expect(copy.name, r.name);
      expect(copy.createdAt, r.createdAt);
      expect(copy.scheduledAt, r.scheduledAt);
      expect(copy.noticeBeforeSec, r.noticeBeforeSec);
      expect(copy.noticeSet, r.noticeSet);
      expect(copy.flags, r.flags);
      expect(copy.blockOf(RoutineBlock.prep)!.accumulatorSeconds, 30);
      expect(copy.blockOf(RoutineBlock.work)!.accumulatorSeconds, 120);
      expect(copy.blockOf(RoutineBlock.work)!.timeEdited, isTrue);
    });

    test('missing blocks are auto-filled with empty defaults', () {
      final json = <String, dynamic>{
        'id': 1,
        'created_at': 100,
        'blocks': <Object?>[
          <String, dynamic>{'kind': 'work', 'accumulator': 500},
        ],
      };
      final r = Routine.fromJson(json);
      expect(r.blockOf(RoutineBlock.work)!.accumulatorSeconds, 500);
      // The other four standard kinds must exist as empty defaults.
      for (final kind in RoutineBlock.kinds) {
        expect(r.blockOf(kind), isNotNull);
      }
    });

    test('a malformed block entry is skipped and its kind filled in', () {
      final json = <String, dynamic>{
        'id': 1,
        'created_at': 100,
        'blocks': <Object?>[
          // Missing kind: RoutineBlock.fromJson throws, block skipped.
          <String, dynamic>{'accumulator': 500},
          <String, dynamic>{'kind': 'work', 'accumulator': 30},
        ],
      };
      final r = Routine.fromJson(json);
      expect(r.blockOf(RoutineBlock.work)!.accumulatorSeconds, 30);
      // All five kinds exist, including 'prep' which was not given.
      expect(r.blocks, hasLength(RoutineBlock.kinds.length));
    });

    test('notice_set absent with non-zero planned_seconds means set', () {
      // Legacy archive: noticeBefore was carried in planned_seconds, and
      // a positive value implies the notice was assigned.
      final r = Routine.fromJson(<String, dynamic>{
        'id': 1,
        'created_at': 100,
        'notice_before_sec': 0,
        'planned_seconds': 600,
      });
      expect(r.noticeBeforeSec, 600);
      expect(r.noticeSet, isTrue);
    });

    test('notice_set absent with zero planned_seconds means not set', () {
      final r = Routine.fromJson(<String, dynamic>{
        'id': 1,
        'created_at': 100,
        'notice_before_sec': 0,
        'planned_seconds': 0,
      });
      expect(r.noticeBeforeSec, 0);
      expect(r.noticeSet, isFalse);
    });

    test('notice_set true with zero notice is preserved', () {
      // The pair explicitly signals "a notice of zero is set"; parsing
      // must not fall back to the legacy heuristic.
      final r = Routine.fromJson(<String, dynamic>{
        'id': 1,
        'created_at': 100,
        'notice_before_sec': 0,
        'notice_set': true,
      });
      expect(r.noticeBeforeSec, 0);
      expect(r.noticeSet, isTrue);
    });

    test('fromJson rejects a missing id or created_at', () {
      expect(
        () => Routine.fromJson(<String, dynamic>{'created_at': 100}),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => Routine.fromJson(<String, dynamic>{'id': 1}),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
