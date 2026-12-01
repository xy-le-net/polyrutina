import 'package:flutter_test/flutter_test.dart';
import 'package:polyrutina/features/settings/domain/bort_time.dart';

void main() {
  test('daily accounting uses the local calendar-day boundary', () {
    final time = BortTime();
    final sample = DateTime(2024, 3, 10, 14, 30);
    final dayStart = DateTime(2024, 3, 10);

    expect(
      time.dayStartBefore(sample),
      dayStart.millisecondsSinceEpoch ~/ 1000,
    );
  });

  test('legacy previous-boundary marker migrates to the local day start', () {
    final time = BortTime();
    final legacyMarker = DateTime(2024, 3, 10, 3, 0);

    time.loadJson({
      'bort_time': 120,
      'bort_prev_midnight': legacyMarker.millisecondsSinceEpoch ~/ 1000,
    });

    expect(time.bortTime, 120);
    expect(
      time.previousDayStart,
      DateTime(2024, 3, 10).millisecondsSinceEpoch ~/ 1000,
    );
    expect(time.toJson().containsKey('bort_prev_day_start'), isTrue);
    expect(time.toJson().containsKey('bort_prev_midnight'), isFalse);
  });

  test('new previous-day marker takes precedence over the legacy marker', () {
    final time = BortTime();
    final legacy = DateTime(2024, 3, 9);
    final current = DateTime(2024, 3, 10);

    time.loadJson({
      'bort_prev_midnight': legacy.millisecondsSinceEpoch ~/ 1000,
      'bort_prev_day_start': current.millisecondsSinceEpoch ~/ 1000,
    });

    expect(
      time.previousDayStart,
      current.millisecondsSinceEpoch ~/ 1000,
    );
  });
}
