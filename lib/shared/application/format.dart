// Shared time, duration, and size formatters used by feature UI.

typedef Translate = String Function(String key);

String fmtDate(int unixSec, Translate t) {
  final d = DateTime.fromMillisecondsSinceEpoch(unixSec * 1000);
  final wd = weekdayKey(d.weekday);
  String two(int n) => n.toString().padLeft(2, '0');
  return '${t(wd)} ${two(d.day)}.${two(d.month)} '
      '${two(d.hour)}:${two(d.minute)}';
}

String fmtDateFull(int unixSec, Translate t) {
  final d = DateTime.fromMillisecondsSinceEpoch(unixSec * 1000);
  final wd = weekdayKey(d.weekday);
  String two(int n) => n.toString().padLeft(2, '0');
  return '${t(wd)} ${two(d.day)}.${two(d.month)}.${d.year} '
      '${two(d.hour)}:${two(d.minute)}';
}

String fmtTime(int sec, Translate t) {
  if (sec < 0) sec = 0;
  final days = sec ~/ 86400;
  final hours = (sec % 86400) ~/ 3600;
  final minutes = (sec % 3600) ~/ 60;
  String two(int n) => n.toString().padLeft(2, '0');
  if (days > 0) return '$days${t('time.d')} $hours${t('time.h')}';
  if (hours > 0) return '$hours${t('time.h')} ${two(minutes)}${t('time.m')}';
  return '$minutes${t('time.m')}';
}

String fmtEditable(int sec) {
  if (sec < 0) sec = 0;
  final d = sec ~/ 86400;
  final h = (sec % 86400) ~/ 3600;
  final m = (sec % 3600) ~/ 60;
  final s = sec % 60;
  String two(int n) => n.toString().padLeft(2, '0');
  if (d > 0) return '${two(d)}:${two(h)}:${two(m)}:${two(s)}';
  if (h > 0) return '${two(h)}:${two(m)}:${two(s)}';
  return '${two(m)}:${two(s)}';
}

// 1 part: minutes (e.g., "30" -> 30 minutes).
// 2 parts: minutes:seconds.
// 3 parts: hours:minutes:seconds.
// 4 parts: days:hours:minutes:seconds.
int? parseEditable(String s) {
  final t = s.trim();
  if (t.isEmpty) return 0;
  final parts = t.split(':');
  int? n(int i) => int.tryParse(parts[i]);
  if (parts.length == 1) {
    final a = n(0);
    if (a == null) return null;
    return a * 60;
  }
  if (parts.length == 2) {
    final a = n(0);
    final b = n(1);
    if (a == null || b == null) return null;
    return a * 60 + b;
  }
  if (parts.length == 3) {
    final a = n(0);
    final b = n(1);
    final c = n(2);
    if (a == null || b == null || c == null) return null;
    return a * 3600 + b * 60 + c;
  }
  if (parts.length == 4) {
    final a = n(0);
    final b = n(1);
    final c = n(2);
    final d = n(3);
    if (a == null || b == null || c == null || d == null) return null;
    return a * 86400 + b * 3600 + c * 60 + d;
  }
  return null;
}

// Days — up to three digits; hours and minutes — always two.
// The ceiling is 999 days short of a full year.
const int kNoticeMaxSec = 999 * 86400 + 23 * 3600 + 59 * 60;

String fmtNoticeTime(int sec) {
  if (sec < 0) sec = 0;
  if (sec > kNoticeMaxSec) sec = kNoticeMaxSec;
  final d = sec ~/ 86400;
  final h = (sec % 86400) ~/ 3600;
  final m = (sec % 3600) ~/ 60;
  String two(int n) => n.toString().padLeft(2, '0');
  return '$d:${two(h)}:${two(m)}';
}

// One number — minutes. Two, colon-separated — hours and minutes.
// Three — days, hours, minutes. Any part must be a non-negative
// integer without a digit limit; the canonical reduction happens
// in fmtNoticeTime. Returns seconds; null when the input contains
// non-numeric or negative parts, or the total exceeds the ceiling.
int? parseNoticeTime(String s) {
  final t = s.trim();
  if (t.isEmpty) return 0;
  final parts = t.split(':');
  int? n(String x) {
    final v = int.tryParse(x.trim());
    if (v == null || v < 0) return null;
    return v;
  }

  int total;
  if (parts.length == 1) {
    final m = n(parts[0]);
    if (m == null) return null;
    total = m * 60;
  } else if (parts.length == 2) {
    final h = n(parts[0]);
    final m = n(parts[1]);
    if (h == null || m == null) return null;
    total = h * 3600 + m * 60;
  } else if (parts.length == 3) {
    final d = n(parts[0]);
    final h = n(parts[1]);
    final m = n(parts[2]);
    if (d == null || h == null || m == null) return null;
    total = d * 86400 + h * 3600 + m * 60;
  } else {
    return null;
  }
  if (total > kNoticeMaxSec) return null;
  return total;
}

// Public: both the formatters above and action_dialog use it.
String weekdayKey(int weekday) {
  switch (weekday) {
    case DateTime.monday:
      return 'time.mon';
    case DateTime.tuesday:
      return 'time.tue';
    case DateTime.wednesday:
      return 'time.wed';
    case DateTime.thursday:
      return 'time.thu';
    case DateTime.friday:
      return 'time.fri';
    case DateTime.saturday:
      return 'time.sat';
    case DateTime.sunday:
    default:
      return 'time.sun';
  }
}

String safeFileName(String s) {
  final bad = RegExp(r'[\\/:*?"<>|]');
  return s.replaceAllMapped(bad, (_) => 'X');
}

String safeFileNameOr(String s) {
  final out = safeFileName(s).trim();
  return out.isEmpty ? 'noname' : out;
}
