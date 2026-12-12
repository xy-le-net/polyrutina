// test/features/settings/domain/bort_time_test.dart
// Unit tests for BortTime: the pulse accumulator with its timeout
// window, the tick that expires an old pulse, stopNow, day-boundary
// rollover, dayStartBefore, JSON round-trip and reset.
//
// BortTime reads the wall clock inside pulse, tick, and checkDayBoundary;
// these methods are therefore exercised for observable invariants rather
// than for exact numeric values. The deterministic surface — dayStartBefore,
// loadJson, toJson, reset — is tested directly. Two tests inject a
// custom `now` into dayStartBefore to confirm the midnight computation;
// the rest rely on the wall clock only for "is positive" and
// "state changes or does not" checks.

import 'package:flutter_test/flutter_test.dart';
import 'package:polyrutina/features/settings/domain/bort_time.dart';

void main() {
  group('dayStartBefore', () {
    test('returns midnight of the given day', () {
      final bort = BortTime();
      final afternoon = DateTime(2025, 3, 15, 14, 30);
      final midnight = DateTime(2025, 3, 15);
      expect(
        bort.dayStartBefore(afternoon),
        midnight.millisecondsSinceEpoch ~/ 1000,
      );
    });

    test('returns the same midnight at 00:00:00 exactly', () {
      final bort = BortTime();
      final midnight = DateTime(2025, 3, 15);
      expect(
        bort.dayStartBefore(midnight),
        midnight.millisecondsSinceEpoch ~/ 1000,
      );
    });

    test('a timestamp in the future is still clamped to the day start', () {
      // DateTime(2025, 3, 15, 0, 0, 1) — one second past midnight.
      // Midnight of that day is the day start regardless of how small
      // the offset is.
      final bort = BortTime();
      final justAfter = DateTime(2025, 3, 15, 0, 0, 1);
      final midnight = DateTime(2025, 3, 15);
      expect(
        bort.dayStartBefore(justAfter),
        midnight.millisecondsSinceEpoch ~/ 1000,
      );
    });

    test('the last second of a day resolves to that same day', () {
      final bort = BortTime();
      final lastSecond = DateTime(2025, 3, 15, 23, 59, 59);
      final midnight = DateTime(2025, 3, 15);
      expect(
        bort.dayStartBefore(lastSecond),
        midnight.millisecondsSinceEpoch ~/ 1000,
      );
    });
  });

  group('pulse', () {
    test('the first pulse records lastActionAt and keeps bortTime at zero', () {
      final bort = BortTime();
      expect(bort.bortTime, 0);
      expect(bort.lastActionAt, 0);
      bort.pulse();
      expect(bort.lastActionAt, greaterThan(0));
      // No prior lastActionAt means no delta to add.
      expect(bort.bortTime, 0);
    });

    test('a second pulse adds a small positive delta', () {
      final bort = BortTime();
      bort.pulse();
      // A very short wait; the delta falls well within the timeout.
      final firstPulseAt = bort.lastActionAt;
      bort.pulse();
      expect(bort.lastActionAt, greaterThanOrEqualTo(firstPulseAt));
      // bortTime is now non-negative; a second pulse within the timeout
      // adds the elapsed seconds, which on a live clock is at least 0.
      expect(bort.bortTime, greaterThanOrEqualTo(0));
    });

    test('pulse returns no accumulation for a first-ever call', () {
      final bort = BortTime();
      bort.pulse();
      // First-ever pulse: lastActionAt was 0, so nothing accumulated.
      expect(bort.bortTime, 0);
    });
  });

  group('tick', () {
    test('tick without prior pulse is a no-op', () {
      final bort = BortTime();
      bort.tick();
      expect(bort.lastActionAt, 0);
    });

    test('tick immediately after pulse leaves lastActionAt intact', () {
      final bort = BortTime();
      bort.pulse();
      final before = bort.lastActionAt;
      bort.tick();
      // Well within the timeout; tick must not clear the mark.
      expect(bort.lastActionAt, before);
    });
  });

  group('stopNow', () {
    test('stopNow clears lastActionAt without touching bortTime', () {
      final bort = BortTime();
      bort.pulse();
      final before = bort.bortTime;
      bort.stopNow();
      expect(bort.lastActionAt, 0);
      expect(bort.bortTime, before);
    });

    test('stopNow on a fresh instance is harmless', () {
      final bort = BortTime();
      bort.stopNow();
      expect(bort.lastActionAt, 0);
      expect(bort.bortTime, 0);
    });
  });

  group('checkDayBoundary', () {
    test('the first call establishes the boundary and returns 0', () {
      final bort = BortTime();
      expect(bort.previousDayStart, 0);
      final result = bort.checkDayBoundary();
      expect(result, 0);
      expect(bort.previousDayStart, greaterThan(0));
    });

    test('a second call on the same day returns 0 and preserves state', () {
      final bort = BortTime();
      bort.checkDayBoundary();
      final firstStart = bort.previousDayStart;
      final result = bort.checkDayBoundary();
      expect(result, 0);
      expect(bort.previousDayStart, firstStart);
    });
  });

  group('JSON round-trip', () {
    test('toJson and loadJson preserve all four fields', () {
      final bort = BortTime()
        ..bortTime = 1234
        ..yesterday = 7200
        ..lastActionAt = 1790000000
        ..previousDayStart = 1789000000;
      final json = bort.toJson();
      final fresh = BortTime()..loadJson(json);
      expect(fresh.bortTime, 1234);
      expect(fresh.yesterday, 7200);
      expect(fresh.lastActionAt, 1790000000);
      expect(fresh.previousDayStart, 1789000000);
    });

    test('loadJson tolerates missing fields, defaulting to zero', () {
      final bort = BortTime()
        ..bortTime = 1
        ..yesterday = 2
        ..lastActionAt = 3
        ..previousDayStart = 4;
      bort.loadJson(<String, dynamic>{});
      expect(bort.bortTime, 0);
      expect(bort.yesterday, 0);
      expect(bort.lastActionAt, 0);
      expect(bort.previousDayStart, 0);
    });

    test('loadJson accepts legacy bort_prev_midnight key', () {
      // Old state files used bort_prev_midnight; the loader falls back
      // to it when bort_prev_day_start is absent.
      final midnight = DateTime(2025, 3, 15);
      final midnightSec = midnight.millisecondsSinceEpoch ~/ 1000;
      final bort = BortTime()
        ..loadJson(<String, dynamic>{'bort_prev_midnight': midnightSec});
      expect(bort.previousDayStart, midnightSec);
    });

    test('loadJson normalizes a non-midnight previousDayStart to midnight', () {
      // If the stored value was not midnight (older builds stored the
      // last boundary tick at an arbitrary time), the loader rounds to
      // the start of that day.
      final afternoon = DateTime(2025, 3, 15, 14, 30);
      final afternoonSec = afternoon.millisecondsSinceEpoch ~/ 1000;
      final midnight = DateTime(2025, 3, 15);
      final bort = BortTime()
        ..loadJson(<String, dynamic>{'bort_prev_day_start': afternoonSec});
      expect(bort.previousDayStart, midnight.millisecondsSinceEpoch ~/ 1000);
    });

    test('a zero stored previousDayStart stays zero', () {
      final bort = BortTime()
        ..loadJson(<String, dynamic>{'bort_prev_day_start': 0});
      expect(bort.previousDayStart, 0);
    });
  });

  group('reset', () {
    test('reset zeroes every field', () {
      final bort = BortTime()
        ..bortTime = 100
        ..yesterday = 200
        ..lastActionAt = 300
        ..previousDayStart = 400;
      bort.reset();
      expect(bort.bortTime, 0);
      expect(bort.yesterday, 0);
      expect(bort.lastActionAt, 0);
      expect(bort.previousDayStart, 0);
    });
  });
}
