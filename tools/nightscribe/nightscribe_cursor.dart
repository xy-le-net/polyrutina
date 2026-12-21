// Historical cursor and shift/off state machine. Every cadence knob —
// shift and off lengths, step range, the four hour-band multipliers —
// comes from NightscribeConfig, so the schedule is tuned in one place.
// The free `hourMultiplier` function is gone; the same operation is a
// method on the cursor, using the config values.
//
// History ends at `baseTime`: deterministicBaseTime() returns the
// midnight following the current local date, so a run begun at any hour
// on the same day produces the same baseTime. The horizon span comes
// from config.timeSpanDays (k years of 365 days), not k*30.

import 'dart:math';

import 'nightscribe_config.dart';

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
  final NightscribeConfig config;
  final int baseTime;
  final int startTime;
  final Random _rng;

  int _now = 0;
  int _phaseEnd = 0;
  String _phase = 'off';

  NightscribeCursor({
    required this.config,
    required this.baseTime,
    required this.startTime,
    required Random rng,
  }) : _rng = rng {
    _start();
  }

  /// Convenience factory for the plan: starts from
  /// `baseTime - config.timeSpanDays` days and uses the seed from the
  /// config.
  factory NightscribeCursor.forHorizon({
    required NightscribeConfig config,
    required int baseTime,
  }) {
    final startTime = baseTime - config.timeSpanDays * 86400;
    return NightscribeCursor(
      config: config,
      baseTime: baseTime,
      startTime: startTime,
      rng: Random(config.seed),
    );
  }

  /// Density multiplier for a given hour of the day (0..23). The four
  /// values come from config; bands are fixed: night 22–05, morning
  /// 06–09, day 10–17, evening 18–21.
  double hourMultiplier(int hour) {
    if (hour >= 22 || hour < 6) return config.hourMultNight;
    if (hour < 10) return config.hourMultMorning;
    if (hour < 18) return config.hourMultDay;
    return config.hourMultEvening;
  }

  // First shift begins at startTime plus a uniform offset within one
  // off-length; this puts shifts on a different alignment per seed.
  void _start() {
    final jitter = _rng.nextInt(config.offLengthSec);
    _now = startTime + jitter;
    _phase = 'shift';
    _phaseEnd = _now + config.shiftLengthSec;
  }

  /// Returns the next step, or null once the horizon is exhausted.
  CursorMoment? next() {
    if (_now >= baseTime) return null;
    final prev = _now;
    final range = config.maxStepSec - config.minStepSec + 1;
    final step = config.minStepSec + _rng.nextInt(range);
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
        _phaseEnd = _now + config.offLengthSec;
      } else {
        started = true;
        _phase = 'shift';
        _phaseEnd = _now + config.shiftLengthSec;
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
