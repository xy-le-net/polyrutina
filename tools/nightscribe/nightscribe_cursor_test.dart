// tools/nightscribe/nightscribe_cursor_test.dart
// Unit tests for NightscribeCursor and hourMultiplier. All tests are
// deterministic: Random(seed) produces the same sequence across runs,
// and deterministicBaseTime accepts an explicit `now`. Cursor tests use
// a 24-hour horizon so a full shift (8 h) and a full off period (16 h)
// fit inside; the shared `base` is a stable unix second so the expected
// bounds do not drift between days.

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'nightscribe_cursor.dart';

void main() {
  // ---- hourMultiplier ----

  group('hourMultiplier', () {
    test('night band (22–05) returns 1.5', () {
      for (final h in const [22, 23, 0, 1, 2, 3, 4, 5]) {
        expect(hourMultiplier(h), 1.5, reason: 'hour $h');
      }
    });

    test('morning band (06–09) returns 1.0', () {
      for (final h in const [6, 7, 8, 9]) {
        expect(hourMultiplier(h), 1.0, reason: 'hour $h');
      }
    });

    test('day band (10–17) returns 0.5', () {
      for (final h in const [10, 11, 12, 13, 14, 15, 16, 17]) {
        expect(hourMultiplier(h), 0.5, reason: 'hour $h');
      }
    });

    test('evening band (18–21) returns 1.2', () {
      for (final h in const [18, 19, 20, 21]) {
        expect(hourMultiplier(h), 1.2, reason: 'hour $h');
      }
    });

    test('band boundaries', () {
      expect(hourMultiplier(5), 1.5);
      expect(hourMultiplier(6), 1.0);
      expect(hourMultiplier(9), 1.0);
      expect(hourMultiplier(10), 0.5);
      expect(hourMultiplier(17), 0.5);
      expect(hourMultiplier(18), 1.2);
      expect(hourMultiplier(21), 1.2);
      expect(hourMultiplier(22), 1.5);
    });
  });

  // ---- deterministicBaseTime ----

  group('deterministicBaseTime', () {
    test('returns the midnight following the given now', () {
      final now = DateTime(2025, 3, 15, 14, 30);
      final base = NightscribeCursor.deterministicBaseTime(now: now);
      final expected = DateTime(2025, 3, 16).millisecondsSinceEpoch ~/ 1000;
      expect(base, expected);
    });

    test('is idempotent within one calendar day', () {
      final morning = DateTime(2025, 3, 15, 0, 0, 1);
      final evening = DateTime(2025, 3, 15, 23, 59, 59);
      expect(
        NightscribeCursor.deterministicBaseTime(now: morning),
        NightscribeCursor.deterministicBaseTime(now: evening),
      );
    });

    test('differs across days', () {
      final d1 = DateTime(2025, 3, 15, 12);
      final d2 = DateTime(2025, 3, 16, 12);
      expect(
        NightscribeCursor.deterministicBaseTime(now: d1),
        isNot(NightscribeCursor.deterministicBaseTime(now: d2)),
      );
    });

    test('the default call derives from the wall clock', () {
      final before = DateTime.now();
      final base = NightscribeCursor.deterministicBaseTime();
      final after = DateTime.now();
      // If the call crossed local midnight, both tomorrows are valid;
      // otherwise only one is.
      final beforeSec =
          DateTime(
            before.year,
            before.month,
            before.day,
          ).add(const Duration(days: 1)).millisecondsSinceEpoch ~/
          1000;
      final afterSec =
          DateTime(
            after.year,
            after.month,
            after.day,
          ).add(const Duration(days: 1)).millisecondsSinceEpoch ~/
          1000;
      expect(<int>{beforeSec, afterSec}, contains(base));
    });
  });

  // ---- cursor stepping ----

  group('cursor stepping', () {
    // A fixed reference so test results do not drift between days. A
    // 24-hour horizon fits one full shift (8 h) and one full off (16 h).
    const base = 1797109200;
    const start = base - 24 * 3600;

    NightscribeCursor fresh({int seed = 7}) =>
        NightscribeCursor(baseTime: base, startTime: start, rng: Random(seed));

    test('the first step has at > prevAt, both within the horizon', () {
      final c = fresh();
      final m = c.next();
      expect(m, isNotNull);
      final moment = m!;
      expect(moment.at, greaterThan(moment.prevAt));
      expect(moment.prevAt, greaterThanOrEqualTo(start));
      expect(moment.at, lessThanOrEqualTo(base));
    });

    test('step lengths are positive; uncapped steps fit [2, 3600]', () {
      final c = fresh();
      while (true) {
        final m = c.next();
        if (m == null) break;
        final len = m.at - m.prevAt;
        expect(len, greaterThanOrEqualTo(1));
        // A step that ended a phase, or was cut at baseTime, may be
        // shorter than the configured step size; otherwise it must lie
        // in [minStepSec, maxStepSec].
        if (!m.phaseEnded && !m.phaseStarted && m.at < base) {
          expect(len, greaterThanOrEqualTo(NightscribeCursor.minStepSec));
          expect(len, lessThanOrEqualTo(NightscribeCursor.maxStepSec));
        }
      }
    });

    test('cumulative timestamps are strictly increasing', () {
      final c = fresh();
      var prev = -1;
      while (true) {
        final m = c.next();
        if (m == null) break;
        expect(m.at, greaterThan(prev));
        prev = m.at;
      }
    });

    test('terminates at baseTime and returns null afterwards', () {
      final c = fresh();
      CursorMoment? last;
      while (true) {
        final m = c.next();
        if (m == null) break;
        last = m;
      }
      expect(last, isNotNull);
      expect(last!.at, base);
      expect(c.next(), isNull);
    });

    test('phase is always "shift" or "off"', () {
      final c = fresh();
      while (true) {
        final m = c.next();
        if (m == null) break;
        expect(m.phase == 'shift' || m.phase == 'off', isTrue);
      }
    });

    test('phaseEnded and phaseStarted are mutually exclusive', () {
      final c = fresh();
      while (true) {
        final m = c.next();
        if (m == null) break;
        expect(m.phaseEnded && m.phaseStarted, isFalse);
      }
    });

    test('at least one phase transition happens within the horizon', () {
      final c = fresh();
      var transitions = 0;
      while (true) {
        final m = c.next();
        if (m == null) break;
        if (m.phaseEnded || m.phaseStarted) transitions++;
      }
      expect(transitions, greaterThan(0));
    });

    test('hourMultiplierValue matches hourMultiplier of the moment hour', () {
      final c = fresh();
      while (true) {
        final m = c.next();
        if (m == null) break;
        final hour = DateTime.fromMillisecondsSinceEpoch(m.at * 1000).hour;
        expect(m.hourMultiplierValue, hourMultiplier(hour));
      }
    });

    test('the same seed yields the same sequence', () {
      final a = fresh(seed: 42);
      final b = fresh(seed: 42);
      while (true) {
        final ma = a.next();
        final mb = b.next();
        if (ma == null) {
          expect(mb, isNull);
          break;
        }
        expect(mb, isNotNull);
        expect(ma.at, mb!.at);
        expect(ma.prevAt, mb.prevAt);
        expect(ma.phase, mb.phase);
        expect(ma.phaseEnded, mb.phaseEnded);
        expect(ma.phaseStarted, mb.phaseStarted);
      }
    });

    test('different seeds yield different starting points', () {
      final a = fresh(seed: 1);
      final b = fresh(seed: 2);
      final ma = a.next()!;
      final mb = b.next()!;
      // The jitter is drawn from offLengthSec (0..57599); two seeds
      // collide only by chance.
      expect(ma.prevAt == mb.prevAt && ma.at == mb.at, isFalse);
    });
  });

  // ---- CursorMoment ----

  group('CursorMoment', () {
    test('stepSeconds is at - prevAt', () {
      const m = CursorMoment(
        at: 1000,
        prevAt: 800,
        phase: 'shift',
        phaseEnded: false,
        phaseStarted: false,
        hourMultiplierValue: 1.5,
      );
      expect(m.stepSeconds, 200);
    });
  });

  // ---- factory forHorizon ----

  group('NightscribeCursor.forHorizon', () {
    test('the first prevAt lies in [start, start + offLengthSec)', () {
      // forHorizon sets startTime = baseTime - k * 30 days and adds a
      // uniform jitter in [0, offLengthSec) to it. The very first
      // moment's prevAt reveals that jittered start.
      const base = 1797109200;
      const k = 1;
      final cursor = NightscribeCursor.forHorizon(
        baseTime: base,
        k: k,
        seed: 3,
      );
      final m = cursor.next();
      expect(m, isNotNull);
      const startTime = base - k * 30 * 86400;
      expect(m!.prevAt, greaterThanOrEqualTo(startTime));
      expect(m.prevAt, lessThan(startTime + NightscribeCursor.offLengthSec));
    });
  });
}
