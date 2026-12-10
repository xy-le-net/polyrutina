// tools/pisar/pisar_cursor.dart
// Unified historical cursor and shift/off state machine for pisar.
// The generator walks moment by moment; on shift boundaries the cursor
// signals the generator to pause or resume running routines.
//
// A "shift" is a burst of user activity: taps spaced 1..pUserTap seconds
// apart, continuing for up to pUserShift minutes. Between shifts the user
// is off for up to pUserOff minutes, during which no action happens. The
// cursor guarantees strictly increasing timestamps within a shift, so
// two actions can never share a second; the journal's own SQLite id
// orders them anyway, but strict monotonicity keeps golden.json stable.
//
// Time arithmetic (seconds per minute, minimum shift length) comes from
// PisarTuning, so the calendar constants of the fixture are edited in
// one place rather than scattered through this file.

import 'dart:math';

import 'pisar_tuning.dart';

/// Which phase the machine is in at a given moment. Returned moments are
/// always produced while the machine is in [shift]; the [off] phase is
/// skipped internally.
enum CursorPhase { shift, off }

/// One moment produced by [PisarCursor.next]. The caller performs an
/// action at [at] unless [shiftEnding] is set, in which case the moment
/// marks the shift boundary and no action should be performed — the
/// caller pauses active routines instead, then calls [next] again.
class CursorMoment {
  const CursorMoment({
    required this.at,
    required this.phase,
    this.shiftStarted = false,
    this.shiftEnding = false,
  });

  /// Unix seconds of the moment.
  final int at;

  /// Phase at the moment. Returned moments are always produced while the
  /// machine is in [shift], except for a boundary moment that carries
  /// [shiftEnding] (where the machine has already transitioned to [off]
  /// internally, but the moment itself still reports [shift] so the
  /// caller can process the end of activity).
  final CursorPhase phase;

  /// True on the first moment of a new shift. The caller resumes active
  /// routines at [at] before performing its action.
  final bool shiftStarted;

  /// True on the last moment of the current shift. The caller performs no
  /// action here; it pauses active routines at [at] instead, then calls
  /// [next] again to leave the off phase.
  final bool shiftEnding;
}

/// Walks the historical window from horizon start to horizon end, in the
/// cadence configured by [tapSec], [shiftMin], and [offMin].
///
/// The generator's loop is expected to look like:
///
///     cursor.start();
///     while (true) {
///       final m = cursor.next();
///       if (m == null) break;
///       if (m.shiftStarted) await resumeRoutines(m.at);
///       if (m.shiftEnding) { await pauseRoutines(m.at); continue; }
///       await doAction(m.at);
///     }
///
/// The generator never sees off-phase moments; it only sees the shift
/// ending that precedes an off, and the next shift's beginning.
///
/// Construction converts the minute-based shift and off bounds into
/// seconds using PisarTuning.secondsPerMinute, and clamps the shift
/// length to PisarTuning.minShiftSeconds so an empty draw still
/// produces a non-degenerate shift. Off length may be zero: the user
/// may resume immediately.
class PisarCursor {
  PisarCursor({
    required Random rng,
    required int baseTime,
    required int spanDays,
    required int tapSec,
    required int shiftMin,
    required int offMin,
  }) : _rng = rng,
       _horizonEnd = baseTime,
       _horizonStart = baseTime - spanDays * PisarTuning.secondsPerDay,
       _tapSec = tapSec < 1 ? 1 : tapSec,
       _shiftSec = _clampShiftSeconds(shiftMin),
       _offSec = _clampOffSeconds(offMin);

  final Random _rng;
  final int _horizonStart;
  final int _horizonEnd;
  final int _tapSec;
  final int _shiftSec;
  final int _offSec;

  int _now = 0;
  int _phaseEnd = 0;
  CursorPhase _phase = CursorPhase.shift;
  bool _finished = false;

  /// Current cursor time in unix seconds. Only meaningful after [start].
  int get now => _now;

  /// Current phase. Only meaningful after [start].
  CursorPhase get phase => _phase;

  /// True once the cursor has exhausted the horizon; [next] will return
  /// null from this point onward.
  bool get finished => _finished;

  /// Unix seconds at which the historical window begins.
  int get horizonStart => _horizonStart;

  /// Unix seconds at which the historical window ends.
  int get horizonEnd => _horizonEnd;

  /// Converts a minute-based shift bound to seconds, clamping to
  /// PisarTuning.minShiftSeconds so an empty or tiny draw still yields
  /// a usable shift.
  static int _clampShiftSeconds(int shiftMin) {
    final seconds = shiftMin * PisarTuning.secondsPerMinute;
    return seconds < PisarTuning.minShiftSeconds
        ? PisarTuning.minShiftSeconds
        : seconds;
  }

  /// Converts a minute-based off bound to seconds. Zero is allowed; a
  /// negative input also collapses to zero, since a negative pause
  /// makes no sense.
  static int _clampOffSeconds(int offMin) {
    final seconds = offMin * PisarTuning.secondsPerMinute;
    return seconds < 0 ? 0 : seconds;
  }

  /// Places the cursor at [horizonStart] and opens the first shift. The
  /// initial shift length is drawn here, so two cursors with the same
  /// seed and the same base time produce identical trajectories.
  void start() {
    _now = _horizonStart;
    _phase = CursorPhase.shift;
    _phaseEnd = _clampPhaseEnd(_now + _nextShiftLength());
    _finished = _horizonStart >= _horizonEnd;
  }

  /// Advances one step and returns the next moment, or null when the
  /// horizon is exhausted.
  ///
  /// While in shift: advances by a strictly positive tap delay. If the
  /// new time reaches [phaseEnd], the shift ends here: the returned
  /// moment is the shift boundary, the machine moves to off, and the
  /// caller is expected to pause active routines at this time and call
  /// [next] again to skip the off.
  ///
  /// While in off: skips to the off phase end and immediately enters the
  /// next shift. The returned moment is the first of the new shift; the
  /// caller resumes active routines before performing its action.
  ///
  /// The very first call after [start] is in shift, so the caller has
  /// already had a chance to act at [horizonStart]; the returned moment
  /// is one tap further along and never carries [shiftStarted].
  CursorMoment? next() {
    if (_finished) return null;

    if (_phase == CursorPhase.off) {
      _now = _phaseEnd;
      if (_now >= _horizonEnd) {
        _finished = true;
        return null;
      }
      _phase = CursorPhase.shift;
      _phaseEnd = _clampPhaseEnd(_now + _nextShiftLength());
      return CursorMoment(
        at: _now,
        phase: CursorPhase.shift,
        shiftStarted: true,
      );
    }

    // Strictly positive tap keeps the journal ordered; zero-length taps
    // would pile every action of a shift into the same second.
    _now += 1 + _rng.nextInt(_tapSec);
    if (_now >= _horizonEnd) {
      _finished = true;
      return null;
    }
    if (_now >= _phaseEnd) {
      _phase = CursorPhase.off;
      _phaseEnd = _clampPhaseEnd(_now + _nextOffLength());
      return CursorMoment(
        at: _now,
        phase: CursorPhase.shift,
        shiftEnding: true,
      );
    }
    return CursorMoment(at: _now, phase: CursorPhase.shift);
  }

  /// Draws the next shift length in seconds. The lower bound of
  /// PisarTuning.minShiftSeconds is imposed by the constructor, so an
  /// empty draw still gives a non-degenerate shift.
  int _nextShiftLength() {
    final extra = _shiftSec - PisarTuning.minShiftSeconds;
    return PisarTuning.minShiftSeconds + (extra > 0 ? _rng.nextInt(extra) : 0);
  }

  /// Draws the next off length in seconds. Zero is allowed: the user
  /// may resume immediately.
  int _nextOffLength() => _offSec == 0 ? 0 : _rng.nextInt(_offSec + 1);

  /// Clamps a phase end to the horizon end so that phases never run past
  /// the window. A clamped phase still ends at [horizonEnd]; the caller
  /// sees [shiftEnding] there and finishes cleanly on the next call.
  int _clampPhaseEnd(int candidate) =>
      candidate > _horizonEnd ? _horizonEnd : candidate;
}

/// Reference point for historical generation. The horizon ends at the
/// current wall-clock time so that generated history always ends today
/// and is immediately visible in the calendar without scrolling. The
/// seed still governs all random choices (shift lengths, taps), keeping
/// the structural shape of the fixture deterministic.
int currentBaseTime() {
  return DateTime.now().millisecondsSinceEpoch ~/ 1000;
}
