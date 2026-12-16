// test/features/settings/domain/shift_accounting_test.dart
// Unit tests for ShiftAccounting: live elapsed seconds bounded by the
// day start, and daily rollover that splits the previous day from the
// day just closed when one or more days were skipped. Every method is
// pure; all inputs are explicit unix seconds, so the results do not
// depend on the wall clock. Local unix-second values are declared
// const so the analyzer is satisfied and the arithmetic stays
// compile-time where possible.

import 'package:flutter_test/flutter_test.dart';
import 'package:polyrutina/features/settings/domain/shift_accounting.dart';

/// One day in seconds; mirrors Duration.secondsPerDay without needing it
/// from dart:core in every test. Kept as a local constant so the tests
/// read on one line.
const int day = 86400;

void main() {
  group('secondsAt', () {
    test('returns accumulator when no shift has a start time', () {
      const now = 2000;
      const dayStart = 1000;
      expect(
        ShiftAccounting.secondsAt(
          accumulatedSeconds: 500,
          startedAt: null,
          now: now,
          dayStart: dayStart,
        ),
        500,
      );
    });

    test('counts from startedAt when it is after the day start', () {
      expect(
        ShiftAccounting.secondsAt(
          accumulatedSeconds: 100,
          startedAt: 1500,
          now: 2000,
          dayStart: 1000,
        ),
        600, // 100 + (2000 - 1500)
      );
    });

    test('counts from the day start when the shift began before it', () {
      expect(
        ShiftAccounting.secondsAt(
          accumulatedSeconds: 100,
          startedAt: 500,
          now: 2000,
          dayStart: 1000,
        ),
        1100, // 100 + (2000 - 1000)
      );
    });

    test('returns accumulator when start equals now', () {
      expect(
        ShiftAccounting.secondsAt(
          accumulatedSeconds: 300,
          startedAt: 2000,
          now: 2000,
          dayStart: 1000,
        ),
        300,
      );
    });

    test('returns accumulator when start is ahead of now', () {
      // Out-of-order timestamps should not produce a negative delta.
      expect(
        ShiftAccounting.secondsAt(
          accumulatedSeconds: 300,
          startedAt: 3000,
          now: 2000,
          dayStart: 1000,
        ),
        300,
      );
    });

    test('returns zero when nothing has accumulated and no start exists', () {
      expect(
        ShiftAccounting.secondsAt(
          accumulatedSeconds: 0,
          startedAt: null,
          now: 2000,
          dayStart: 1000,
        ),
        0,
      );
    });
  });

  group('closeDay without a skipped day', () {
    test('rolls the whole day into one entry keyed to the day start', () {
      const previousMidnight = 1000;
      const currentMidnight = previousMidnight + day;
      final totals = ShiftAccounting.closeDay(
        currentMidnight: currentMidnight,
        previousMidnight: previousMidnight,
        onShift: true,
        startedAt: previousMidnight + 100,
        accumulatedSeconds: 200,
      );
      expect(totals, hasLength(1));
      final t = totals.single;
      expect(t.dayStart, currentMidnight - day); // previous day start
      // Accumulated 200 plus one full day of running: 200 + 86400 - 100.
      expect(t.seconds, 200 + day - 100);
    });

    test('accumulator alone is returned when the shift is not running', () {
      final totals = ShiftAccounting.closeDay(
        currentMidnight: 1000 + day,
        previousMidnight: 1000,
        onShift: false,
        startedAt: null,
        accumulatedSeconds: 600,
      );
      expect(totals, hasLength(1));
      expect(totals.single.seconds, 600);
    });

    test('returns an empty list when nothing accumulated and no start', () {
      final totals = ShiftAccounting.closeDay(
        currentMidnight: 1000 + day,
        previousMidnight: 1000,
        onShift: false,
        startedAt: null,
        accumulatedSeconds: 0,
      );
      expect(totals, isEmpty);
    });

    test('caps a full day of running plus accumulator at one day', () {
      // Accumulated + running can exceed one day if the running segment
      // is counted from day start, so _capDay clamps to 86400.
      final totals = ShiftAccounting.closeDay(
        currentMidnight: 1000 + day,
        previousMidnight: 1000,
        onShift: true,
        startedAt: 500, // began before the day start
        accumulatedSeconds: 5000,
      );
      expect(totals, hasLength(1));
      expect(totals.single.seconds, day);
    });

    test('first close with previousMidnight = 0 (no prior record) still '
        'produces one day', () {
      // previousMidnight == 0 means "no prior rollover"; the skip test
      // is short-circuited by the previousMidnight > 0 guard, so we take
      // the non-skip branch and emit one entry.
      final totals = ShiftAccounting.closeDay(
        currentMidnight: 5000 + day,
        previousMidnight: 0,
        onShift: false,
        startedAt: null,
        accumulatedSeconds: 120,
      );
      expect(totals, hasLength(1));
      expect(totals.single.seconds, 120);
    });
  });

  group('closeDay with skipped days', () {
    test('splits accumulated and running into two entries', () {
      const previousMidnight = 1000;
      // Two full days between rollovers: currentMidnight - previousMidnight
      // is 2 * day, strictly greater than day.
      const currentMidnight = previousMidnight + 2 * day;
      final totals = ShiftAccounting.closeDay(
        currentMidnight: currentMidnight,
        previousMidnight: previousMidnight,
        onShift: true,
        startedAt: currentMidnight - 300,
        accumulatedSeconds: 400,
      );
      expect(totals, hasLength(2));
      // Accumulated goes under the previous (older) midnight.
      expect(totals[0].dayStart, previousMidnight);
      expect(totals[0].seconds, 400);
      // Running goes under the day just closed (yesterday's midnight).
      expect(totals[1].dayStart, currentMidnight - day);
      expect(totals[1].seconds, 300);
    });

    test('only the accumulator entry when the shift is not running', () {
      const previousMidnight = 1000;
      const currentMidnight = previousMidnight + 2 * day;
      final totals = ShiftAccounting.closeDay(
        currentMidnight: currentMidnight,
        previousMidnight: previousMidnight,
        onShift: false,
        startedAt: null,
        accumulatedSeconds: 250,
      );
      expect(totals, hasLength(1));
      expect(totals.single.dayStart, previousMidnight);
      expect(totals.single.seconds, 250);
    });

    test('only the running entry when nothing was accumulated', () {
      const previousMidnight = 1000;
      const currentMidnight = previousMidnight + 2 * day;
      final totals = ShiftAccounting.closeDay(
        currentMidnight: currentMidnight,
        previousMidnight: previousMidnight,
        onShift: true,
        startedAt: currentMidnight - 600,
        accumulatedSeconds: 0,
      );
      expect(totals, hasLength(1));
      expect(totals.single.dayStart, currentMidnight - day);
      expect(totals.single.seconds, 600);
    });

    test('exactly one day between rollovers does not count as a skip', () {
      // Gap == day is the normal non-skipped case; the code requires
      // strictly greater than day to enter the skipped branch.
      const previousMidnight = 1000;
      const currentMidnight = previousMidnight + day;
      final totals = ShiftAccounting.closeDay(
        currentMidnight: currentMidnight,
        previousMidnight: previousMidnight,
        onShift: true,
        startedAt: currentMidnight - 60,
        accumulatedSeconds: 90,
      );
      expect(totals, hasLength(1));
      expect(totals.single.seconds, 90 + 60);
    });

    test('previousMidnight = 0 with a large gap still yields one entry', () {
      // A first-ever rollover (previousMidnight == 0) with a large
      // currentMidnight should not attempt to emit a "previous" entry
      // keyed at 0. Only the running portion survives.
      const currentMidnight = 2 * day;
      final totals = ShiftAccounting.closeDay(
        currentMidnight: currentMidnight,
        previousMidnight: 0,
        onShift: true,
        startedAt: currentMidnight - 120,
        accumulatedSeconds: 500,
      );
      // previousMidnight == 0 short-circuits the skip test to false.
      expect(totals, hasLength(1));
      expect(totals.single.seconds, 500 + 120);
    });

    test('caps both entries at one day each when inputs overflow', () {
      const previousMidnight = 1000;
      const currentMidnight = previousMidnight + 5 * day;
      final totals = ShiftAccounting.closeDay(
        currentMidnight: currentMidnight,
        previousMidnight: previousMidnight,
        onShift: true,
        startedAt: previousMidnight, // running from the very first instant
        accumulatedSeconds: 2 * day,
      );
      expect(totals, hasLength(2));
      expect(totals[0].seconds, day);
      expect(totals[1].seconds, day);
    });
  });
}
