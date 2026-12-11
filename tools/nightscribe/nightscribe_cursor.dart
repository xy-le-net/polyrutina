// tools/nightscribe/nightscribe_cursor.dart
// Historical cursor and shift/off state machine. Walks from
// baseTime - k * 30 days to baseTime, emitting CursorMoment steps with
// uniform intervals in [2, 3600] seconds. Each step carries a phase
// ('shift' or 'off'), transition flags when a step ends a shift or
// starts one, and an hour multiplier that biases the density of events
// toward night hours (22:00–06:00 ×1.5, 06:00–10:00 ×1.0, 10:00–18:00
// ×0.5, 18:00–22:00 ×1.2). Shifts are 8 hours, off periods 16 hours.
//
// History ends today: deterministicBaseTime() returns the midnight
// following the current local date, so a run begun at any hour on the
// same day produces the same baseTime.

import 'dart:math';

/// Density multiplier for a given hour of the day (0..23). Night is
/// denser, day is sparser; the result biases the per-step event
/// probability in the plan.
double hourMultiplier(int hour) {
  if (hour >= 22 || hour < 6) return 1.5; // night
  if (hour >= 6 && hour < 10) return 1.0; // morning
  if (hour >= 10 && hour < 18) return 0.5; // day
  return 1.2; // evening (18..21)
}

/// One step of the cursor: the timestamp `at` is reached from `prevAt`,
/// the step ran during `phase` ('shift' or 'off'), and exactly one of
/// `phaseEnded` / `phaseStarted` may be true when a transition happened
/// at this moment.
class CursorMoment {
  final int at;
  final int prevAt;
  final String phase;
  final bool phaseEnded;
  final bool phaseStarted;
  final double hourMultiplierValue;

  const CursorMoment({
    required this.at,
    required this.prevAt,
    required this.phase,
    required this.phaseEnded,
    required this.phaseStarted,
    required this.hourMultiplierValue,
  });

  int get stepSeconds => at - prevAt;
}

/// Walks the historical window and yields CursorMoment steps until the
/// horizon is exhausted.
class NightscribeCursor {
  static const int shiftLengthSec = 8 * 3600;
  static const int offLengthSec = 16 * 3600;
  static const int minStepSec = 2;
  static const int maxStepSec = 3600;

  final int baseTime;
  final int startTime;
  final Random _rng;

  int _now = 0;
  int _phaseEnd = 0;
  String _phase = 'off';

  NightscribeCursor({
    required this.baseTime,
    required this.startTime,
    required Random rng,
  }) : _rng = rng {
    _start();
  }

  /// Convenience factory: starts from baseTime - k * 30 days.
  factory NightscribeCursor.forHorizon({
    required int baseTime,
    required int k,
    required int seed,
  }) {
    final startTime = baseTime - k * 30 * 86400;
    return NightscribeCursor(
      baseTime: baseTime,
      startTime: startTime,
      rng: Random(seed),
    );
  }

  // First shift begins at startTime plus a uniform offset within one
  // off-length; this puts shifts on a different alignment per seed.
  void _start() {
    final jitter = _rng.nextInt(offLengthSec);
    _now = startTime + jitter;
    _phase = 'shift';
    _phaseEnd = _now + shiftLengthSec;
  }

  /// Returns the next step, or null once the horizon is exhausted.
  CursorMoment? next() {
    if (_now >= baseTime) return null;
    final prev = _now;
    final step = minStepSec + _rng.nextInt(maxStepSec - minStepSec + 1);
    var at = _now + step;
    if (at >= _phaseEnd) at = _phaseEnd;
    if (at > baseTime) at = baseTime;
    _now = at;

    final phaseAtStart = _phase;
    var ended = false;
    var started = false;
    if (_now >= _phaseEnd) {
      if (_phase == 'shift') {
        ended = true;
        _phase = 'off';
        _phaseEnd = _now + offLengthSec;
      } else {
        started = true;
        _phase = 'shift';
        _phaseEnd = _now + shiftLengthSec;
      }
    }

    final hour = DateTime.fromMillisecondsSinceEpoch(at * 1000).hour;
    return CursorMoment(
      at: at,
      prevAt: prev,
      phase: phaseAtStart,
      phaseEnded: ended,
      phaseStarted: started,
      hourMultiplierValue: hourMultiplier(hour),
    );
  }

  /// Midnight following today's local date, in unix seconds. Called once
  /// per smoke run; passed unchanged to all three passes.
  static int deterministicBaseTime({DateTime? now}) {
    final n = now ?? DateTime.now();
    final tomorrow = DateTime(
      n.year,
      n.month,
      n.day,
    ).add(const Duration(days: 1));
    return tomorrow.millisecondsSinceEpoch ~/ 1000;
  }
}
