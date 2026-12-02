// Tracks Bort activity pulses and day-boundary state for OperationalLayer.

const int kBortTimeoutSec = 20;

const int kDefaultScheduleHour = 12;
const int kDefaultScheduleMinute = 0;

/// Tracks Bort activity pulses, recent activity, and daily rollover.
class BortTime {
  int bortTime = 0;
  int yesterday = 0;
  int lastActionAt = 0;
  int previousDayStart = 0;

  void pulse() {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if (lastActionAt != 0) {
      final dt = now - lastActionAt;
      if (dt > 0 && dt <= kBortTimeoutSec) {
        bortTime += dt;
      }
    }
    lastActionAt = now;
  }

  void tick() {
    if (lastActionAt == 0) return;
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if (now - lastActionAt > kBortTimeoutSec) {
      lastActionAt = 0;
    }
  }

  void stopNow() {
    lastActionAt = 0;
  }

  int checkDayBoundary() {
    final currentDayStart = dayStartBefore(DateTime.now());
    if (previousDayStart == 0) {
      previousDayStart = currentDayStart;
      return 0;
    }
    if (currentDayStart <= previousDayStart) return 0;
    yesterday = bortTime;
    bortTime = 0;
    previousDayStart = currentDayStart;
    return currentDayStart;
  }

  int dayStartBefore(DateTime now) {
    var candidate = DateTime(now.year, now.month, now.day);
    if (candidate.isAfter(now)) {
      candidate = candidate.subtract(const Duration(days: 1));
    }
    return candidate.millisecondsSinceEpoch ~/ 1000;
  }

  Map<String, dynamic> toJson() => {
    'bort_time': bortTime,
    'bort_yesterday': yesterday,
    'bort_last_action_at': lastActionAt,
    'bort_prev_day_start': previousDayStart,
  };

  void loadJson(Map<String, dynamic> data) {
    bortTime = (data['bort_time'] as num?)?.toInt() ?? 0;
    yesterday = (data['bort_yesterday'] as num?)?.toInt() ?? 0;
    lastActionAt = (data['bort_last_action_at'] as num?)?.toInt() ?? 0;
    final storedStart =
        (data['bort_prev_day_start'] as num?)?.toInt() ??
        (data['bort_prev_midnight'] as num?)?.toInt() ??
        0;
    if (storedStart == 0) {
      previousDayStart = 0;
    } else {
      final local = DateTime.fromMillisecondsSinceEpoch(storedStart * 1000);
      previousDayStart =
          DateTime(local.year, local.month, local.day).millisecondsSinceEpoch ~/
          1000;
    }
  }

  void reset() {
    bortTime = 0;
    yesterday = 0;
    lastActionAt = 0;
    previousDayStart = 0;
  }
}
