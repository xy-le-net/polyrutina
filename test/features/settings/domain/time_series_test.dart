// test/features/settings/domain/time_series_test.dart
// Unit tests for TimeSeries: addDay, daysFor, allMonths, lastMonth,
// pruneBefore, and reset, isolated from the filesystem by an in-memory
// TimeSeriesRepository. TimeSeries schedules a deferred save through its
// Timer; tests either call saveNow() (which flushes and cancels the
// timer) or skip saving entirely, but never wait on a wall-clock delay.
// A single group covers JSON shape and load-time sanitization through
// the fake repository.

import 'package:flutter_test/flutter_test.dart';
import 'package:polyrutina/features/settings/domain/time_series.dart';
import 'package:polyrutina/features/settings/domain/time_series_repository.dart';

/// In-memory TimeSeriesRepository. Records each save so tests can assert
/// on the persisted shape, and serves a canned document on load.
class _FakeRepository implements TimeSeriesRepository {
  _FakeRepository({this.canned});
  final Map<String, dynamic>? canned;
  int saveCount = 0;
  Map<String, dynamic>? lastSaved;

  @override
  Future<Map<String, dynamic>?> load() async => canned;

  @override
  Future<void> save(Map<String, dynamic> data) async {
    saveCount++;
    lastSaved = data;
  }
}

/// A TimeSeries over a fresh fake repository with no canned data.
TimeSeries _emptySeries([_FakeRepository? repo]) =>
    TimeSeries(repo ?? _FakeRepository());

void main() {
  group('addDay and daysFor', () {
    test('adds a single day and reads it back', () {
      final series = _emptySeries();
      series.addDay(0, 2025, 3, 15, 3600, persist: false);
      expect(series.daysFor(0, 2025, 3), {15: 3600});
    });

    test('adds multiple days and reads them back', () {
      final series = _emptySeries();
      series.addDay(0, 2025, 3, 15, 3600, persist: false);
      series.addDay(0, 2025, 3, 16, 7200, persist: false);
      expect(series.daysFor(0, 2025, 3), {15: 3600, 16: 7200});
    });

    test('a second addDay for the same day overwrites the value', () {
      final series = _emptySeries();
      series.addDay(0, 2025, 3, 15, 100, persist: false);
      series.addDay(0, 2025, 3, 15, 200, persist: false);
      expect(series.daysFor(0, 2025, 3), {15: 200});
    });

    test('non-positive seconds are not recorded', () {
      final series = _emptySeries();
      series.addDay(0, 2025, 3, 15, 0, persist: false);
      series.addDay(0, 2025, 3, 15, -10, persist: false);
      expect(series.daysFor(0, 2025, 3), isEmpty);
    });

    test(
      'daysFor returns an empty map for an unknown field, year, or month',
      () {
        final series = _emptySeries();
        series.addDay(0, 2025, 3, 15, 3600, persist: false);
        expect(series.daysFor(99, 2025, 3), isEmpty);
        expect(series.daysFor(0, 2024, 3), isEmpty);
        expect(series.daysFor(0, 2025, 4), isEmpty);
      },
    );

    test('two fields are independent', () {
      final series = _emptySeries();
      series.addDay(0, 2025, 3, 15, 100, persist: false);
      series.addDay(1, 2025, 3, 15, 200, persist: false);
      expect(series.daysFor(0, 2025, 3), {15: 100});
      expect(series.daysFor(1, 2025, 3), {15: 200});
    });
  });

  group('allMonths', () {
    test('empty series yields no months', () {
      final series = _emptySeries();
      expect(series.allMonths(0), isEmpty);
    });

    test('months come out in chronological order', () {
      final series = _emptySeries();
      series.addDay(0, 2025, 3, 15, 10, persist: false);
      series.addDay(0, 2025, 1, 2, 20, persist: false);
      series.addDay(0, 2024, 12, 31, 30, persist: false);
      final months = series.allMonths(0);
      expect(months, hasLength(3));
      expect(months[0].year, 2024);
      expect(months[0].month, 12);
      expect(months[1].year, 2025);
      expect(months[1].month, 1);
      expect(months[2].year, 2025);
      expect(months[2].month, 3);
    });

    test('each month carries a copy of its day map', () {
      final series = _emptySeries();
      series.addDay(0, 2025, 3, 15, 100, persist: false);
      final months = series.allMonths(0);
      final copy = months.single.days;
      // Mutating the returned copy must not affect the underlying data.
      copy[15] = 999;
      expect(series.daysFor(0, 2025, 3), {15: 100});
    });

    test('fields are not mixed', () {
      final series = _emptySeries();
      series.addDay(0, 2025, 3, 15, 100, persist: false);
      series.addDay(1, 2025, 3, 15, 200, persist: false);
      expect(series.allMonths(0), hasLength(1));
      expect(series.allMonths(1), hasLength(1));
      expect(series.allMonths(2), isEmpty);
    });
  });

  group('lastMonth', () {
    test('returns null on an empty series', () {
      final series = _emptySeries();
      expect(series.lastMonth(0), isNull);
    });

    test('returns the most recent year and month', () {
      final series = _emptySeries();
      series.addDay(0, 2024, 12, 31, 30, persist: false);
      series.addDay(0, 2025, 3, 15, 10, persist: false);
      series.addDay(0, 2025, 1, 2, 20, persist: false);
      final last = series.lastMonth(0);
      expect(last, isNotNull);
      expect(last!.year, 2025);
      expect(last.month, 3);
      expect(last.days, {'15': 10});
    });

    test('skips empty months when searching', () {
      // addDay with zero never creates a month; lastMonth therefore
      // never reports a month with no positive days.
      final series = _emptySeries();
      series.addDay(0, 2024, 12, 31, 5, persist: false);
      series.addDay(0, 2025, 1, 1, 0, persist: false);
      final last = series.lastMonth(0)!;
      expect(last.year, 2024);
      expect(last.month, 12);
    });
  });

  group('pruneBefore', () {
    test('keeps the month itself and everything after it', () {
      final series = _emptySeries();
      series.addDay(0, 2024, 11, 1, 10, persist: false);
      series.addDay(0, 2024, 12, 1, 20, persist: false);
      series.addDay(0, 2025, 1, 1, 30, persist: false);
      series.pruneBefore(0, MonthTotals(year: 2024, month: 12, days: const {}));
      expect(series.daysFor(0, 2024, 11), isEmpty);
      expect(series.daysFor(0, 2024, 12), {1: 20});
      expect(series.daysFor(0, 2025, 1), {1: 30});
    });

    test('pruning an unknown field is a no-op', () {
      final series = _emptySeries();
      series.addDay(0, 2025, 1, 1, 10, persist: false);
      series.pruneBefore(99, MonthTotals(year: 2025, month: 1, days: const {}));
      expect(series.daysFor(0, 2025, 1), {1: 10});
    });
  });

  group('reset', () {
    test('clears every month and field', () {
      final series = _emptySeries();
      series.addDay(0, 2025, 1, 1, 10, persist: false);
      series.addDay(1, 2025, 2, 2, 20, persist: false);
      series.reset();
      expect(series.daysFor(0, 2025, 1), isEmpty);
      expect(series.daysFor(1, 2025, 2), isEmpty);
      expect(series.allMonths(0), isEmpty);
    });
  });

  group('init and JSON shape', () {
    test('init loads a canned document', () async {
      final repo = _FakeRepository(
        canned: <String, dynamic>{
          '0': <String, dynamic>{
            '2025': <String, dynamic>{
              '3': <String, dynamic>{'15': 3600, '16': 7200},
            },
          },
        },
      );
      final series = TimeSeries(repo);
      await series.init();
      expect(series.daysFor(0, 2025, 3), {15: 3600, 16: 7200});
    });

    test('init drops zero and malformed day values', () async {
      final repo = _FakeRepository(
        canned: <String, dynamic>{
          '0': <String, dynamic>{
            '2025': <String, dynamic>{
              '3': <String, dynamic>{
                '15': 3600,
                '16': 0,
                '17': 'not a number',
                'x': 100, // non-numeric day key
              },
            },
          },
        },
      );
      final series = TimeSeries(repo);
      await series.init();
      expect(series.daysFor(0, 2025, 3), {15: 3600});
    });

    test('saveNow writes the same JSON shape it reads', () async {
      final repo = _FakeRepository();
      final series = TimeSeries(repo);
      await series.init();
      series.addDay(0, 2025, 3, 15, 3600, persist: false);
      series.addDay(0, 2025, 3, 16, 7200, persist: false);
      series.addDay(1, 2024, 12, 31, 10, persist: false);
      await series.saveNow();
      expect(repo.saveCount, 1);
      final saved = repo.lastSaved!;
      expect(saved.keys.toSet(), {'0', '1'});
      final field0 = saved['0'] as Map<String, dynamic>;
      final year2025 = field0['2025'] as Map<String, dynamic>;
      final month3 = year2025['3'] as Map<String, dynamic>;
      expect(month3['15'], 3600);
      expect(month3['16'], 7200);
      final field1 = saved['1'] as Map<String, dynamic>;
      final year2024 = field1['2024'] as Map<String, dynamic>;
      final month12 = year2024['12'] as Map<String, dynamic>;
      expect(month12['31'], 10);
    });

    test('saveNow drops empty months from the persisted shape', () async {
      final repo = _FakeRepository();
      final series = TimeSeries(repo);
      await series.init();
      series.addDay(0, 2025, 3, 15, 0, persist: false);
      await series.saveNow();
      expect(repo.saveCount, 1);
      expect(repo.lastSaved, isEmpty);
    });
  });
}
