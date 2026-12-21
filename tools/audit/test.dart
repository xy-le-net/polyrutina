// Audits the test suite and quarantines tests that no longer pass.
//
// Each *_test.dart file under test/ is run in isolation through
// `flutter test` with a per-file timeout. A file that fails or times
// out is moved to test/_invalid/, preserving its relative path, and
// its name is deactivated: `foo_test.dart` becomes `foo_test_._dart`.
// The trailing `_` keeps the file out of both the test runner's
// *_test.dart glob and the analyzer's *.dart glob.
//
// Before the run the script reads test/_invalid/ and brings the
// ledger tools/audit/test.md in sync with reality:
//   - entries whose quarantined file no longer exists are dropped;
//   - quarantined files missing from the ledger are added with a
//     placeholder reason (files quarantined before the ledger
//     existed have no recorded cause).
// A file's reason line is written once, at quarantine time, and is
// never rewritten afterwards. The full captured output of an invalid
// file is stored next to it as `<deactivated name>.txt`, e.g.
// test/_invalid/foo_test_._dart.txt. The run itself is summarised in
// the console only; the durable record is the ledger.
//
// With --repass the regular audit is skipped; instead every file in
// test/_invalid/ is temporarily re-activated, re-run, and:
//   - a file that now passes is moved back to its original location
//     (name re-activated) and its ledger entry is removed; if the
//     original location is occupied, the file stays quarantined and
//     its reason is updated to say so;
//   - a file that still fails stays quarantined with its reason,
//     date and captured output refreshed.
//
// test/_invalid/ itself is skipped on traversal, so a second run does
// not touch what has already been quarantined. On a name collision a
// numeric postfix is inserted before the deactivation suffix:
// `foo_test_2_._dart`, then `_3`, and so on.
//
// Run from the project root (the directory containing pubspec.yaml):
//   dart run tools/audit/test.dart [--repass]
// Or through the single starter: `dart run tools/go.dart quarantine`.
//
// Requires the Flutter SDK on PATH. On Windows `flutter` resolves to
// flutter.bat through runInShell.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

const String _testRoot = 'test';
const String _invalidRoot = 'test/_invalid';
const String _listPath = 'tools/audit/test.md';

// Per-file timeout: a hanging test is treated as invalid.
const Duration _fileTimeout = Duration(seconds: 300);

/// One file's verdict; ok is true when flutter test exited zero.
class _Verdict {
  final String path;
  final bool ok;
  final String reason; // 'ok', 'failed', 'timeout'
  final String? detail;
  final String output; // full captured stdout+stderr

  const _Verdict(
    this.path,
    this.ok,
    this.reason, {
    this.detail,
    this.output = '',
  });
}

/// One ledger row in tools/audit/test.md, keyed by quarantined path.
class _ListEntry {
  final String original; // test/foo/bar_test.dart
  final String quarantined; // test/_invalid/foo/bar_test_._dart
  final String reason; // 'failed: ...', 'timeout: ...' or placeholder
  final String date; // 'YYYY-MM-DD HH:MM'

  const _ListEntry({
    required this.original,
    required this.quarantined,
    required this.reason,
    this.date = '',
  });

  _ListEntry copyWith({String? reason, String? date}) => _ListEntry(
    original: original,
    quarantined: quarantined,
    reason: reason ?? this.reason,
    date: date ?? this.date,
  );
}

Future<void> main(List<String> args) async {
  if (!File('pubspec.yaml').existsSync()) {
    stderr.writeln('Run from the project root (no pubspec.yaml here).');
    exit(2);
  }
  if (!Directory(_testRoot).existsSync()) {
    stderr.writeln('No $_testRoot/ directory.');
    exit(2);
  }

  if (args.contains('--repass')) {
    await _repass();
    return;
  }

  await _audit();
}

/// The regular audit: sync the ledger, run every active test, move
/// failures to quarantine, update the ledger.
Future<void> _audit() async {
  // Bring the ledger in sync with the quarantine folder before running.
  final entries = await _syncList();

  final files = _collect();
  if (files.isEmpty) {
    stdout.writeln('No *_test.dart files to audit.');
    return;
  }

  stdout.writeln(
    'Auditing ${files.length} file(s), '
    '${_fileTimeout.inSeconds}s timeout each...',
  );

  final verdicts = <_Verdict>[];
  for (var i = 0; i < files.length; i++) {
    final path = files[i];
    stdout.write('  [${i + 1}/${files.length}] $path ... ');
    final v = await _check(path);
    verdicts.add(v);
    stdout.writeln(v.ok ? 'ok' : v.reason);
  }

  final invalid = verdicts.where((v) => !v.ok).toList();
  stdout.writeln('');
  stdout.writeln(
    '${verdicts.length - invalid.length} ok, ${invalid.length} invalid.',
  );
  for (final v in invalid) {
    stdout.writeln(
      '  invalid: ${v.path} (${v.reason}'
      '${v.detail == null ? '' : ': ${v.detail}'})',
    );
  }

  // Move failures are tracked so the ledger can tell the truth about
  // where each file actually ended up.
  final movedTo = <String, String>{};
  if (invalid.isNotEmpty) {
    stdout.writeln('');
    stdout.writeln('Moving ${invalid.length} file(s) to $_invalidRoot/...');
    final now = DateTime.now();
    for (final v in invalid) {
      try {
        final dest = await _move(v.path);
        movedTo[v.path] = dest;
        // Full output next to the quarantined file.
        await File('$dest.txt').writeAsString(v.output);
        entries[dest] = _ListEntry(
          original: v.path,
          quarantined: dest,
          reason:
              '${v.reason}'
              '${v.detail == null ? '' : ': ${v.detail}'}',
          date: _fmt(now),
        );
        stdout.writeln('  moved: ${v.path} -> $dest');
        stdout.writeln('  output: $dest.txt');
      } catch (e) {
        stderr.writeln('  failed to move ${v.path}: $e');
      }
    }
  }

  await _writeList(entries);
}

/// The --repass mode: re-run every quarantined file and refresh the
/// ledger. Passing files are restored to their original location
/// (ledger entry removed); still-failing files stay quarantined with
/// their reason, date and output refreshed.
Future<void> _repass() async {
  final entries = await _syncList();

  final quarantined = _collectQuarantined();
  if (quarantined.isEmpty) {
    stdout.writeln('Nothing to repass: $_invalidRoot/ is empty.');
    return;
  }

  stdout.writeln(
    'Repassing ${quarantined.length} quarantined file(s), '
    '${_fileTimeout.inSeconds}s timeout each...',
  );

  final now = DateTime.now();
  var restored = 0;
  var stillInvalid = 0;
  var retained = 0;

  for (final q in quarantined) {
    final runPath = await _activate(q);
    stdout.write('  $q ... ');
    try {
      final v = await _check(runPath);
      if (!v.ok) {
        stillInvalid++;
        stdout.writeln(v.reason);
        final entry = entries[q];
        if (entry != null) {
          entries[q] = entry.copyWith(
            reason:
                '${v.reason}'
                '${v.detail == null ? '' : ': ${v.detail}'}'
                ' (repass ${_fmt(now)})',
            date: _fmt(now),
          );
        }
        await File('$q.txt').writeAsString(v.output);
        continue;
      }

      // Passed: restore to the original location if it is free.
      final entry = entries[q];
      final original = entry?.original ?? _originalFromQuarantine(q);
      if (File(original).existsSync()) {
        retained++;
        stdout.writeln('ok, kept (original path occupied)');
        if (entry != null) {
          entries[q] = entry.copyWith(
            reason:
                'repass: ok, but `$original` already exists — kept '
                'quarantined (${_fmt(now)})',
            date: _fmt(now),
          );
        }
        await File('$q.txt').writeAsString(v.output);
        continue;
      }

      // The file currently sits under its activated run name; move it
      // straight to the original location.
      await File(runPath).rename(original);
      entries.remove(q);
      restored++;
      stdout.writeln('ok, restored -> $original');
    } finally {
      // If anything above failed mid-way, bring the file back to its
      // deactivated name so it stays out of the runner's glob.
      final f = File(runPath);
      if (f.existsSync()) {
        await f.rename(q);
      }
    }
  }

  await _writeList(entries);
  stdout.writeln('');
  stdout.writeln(
    'repass: $restored restored, $stillInvalid still invalid, '
    '$retained kept (original occupied).',
  );
  stdout.writeln('ledger: $_listPath');
}

/// Temporarily re-activates a quarantined file for a test run.
/// `test/_invalid/foo/bar_test_._dart` becomes
/// `test/_invalid/foo/bar_test.dart` (collision counter stripped so
/// the name matches the runner's *_test.dart glob) and the activated
/// path is returned. The caller is responsible for renaming it back.
Future<String> _activate(String quarantined) async {
  final dir = p.dirname(quarantined);
  var name = p.basename(quarantined);
  if (name.endsWith('_._dart')) {
    name = name.substring(0, name.length - '_._dart'.length);
  }
  final m = RegExp(r'^(.*)_(\d+)$').firstMatch(name);
  final stem = m != null ? m.group(1)! : name;
  final activated = p.join(dir, '$stem.dart').replaceAll('\\', '/');
  await File(quarantined).rename(activated);
  return activated;
}

/// Syncs tools/audit/test.md with test/_invalid/ and returns the
/// resulting entries, keyed by quarantined path. Quarantined files
/// absent from the ledger are added with a placeholder reason;
/// entries whose quarantined file is gone are dropped. The ledger is
/// rewritten even when nothing changed, so an emptied quarantine
/// leaves a zero-content file.
Future<Map<String, _ListEntry>> _syncList() async {
  final entries = await _readList();
  final quarantined = _collectQuarantined();
  var added = 0;
  var removed = 0;

  for (final q in quarantined) {
    if (entries.containsKey(q)) continue;
    entries[q] = _ListEntry(
      original: _originalFromQuarantine(q),
      quarantined: q,
      reason: '(reason not recorded)',
    );
    added++;
  }
  final gone = entries.keys.where((q) => !File(q).existsSync()).toList();
  for (final q in gone) {
    entries.remove(q);
    removed++;
  }

  if (added > 0 || removed > 0) {
    stdout.writeln('ledger sync: $added added, $removed removed ($_listPath)');
  }
  await _writeList(entries);
  return entries;
}

/// Recursively collects deactivated test files under test/_invalid/.
List<String> _collectQuarantined() {
  final out = <String>[];
  final dir = Directory(_invalidRoot);
  if (!dir.existsSync()) return out;
  for (final e in dir.listSync(recursive: true)) {
    if (e is! File) continue;
    final rel = p.relative(e.path).replaceAll('\\', '/');
    if (!rel.endsWith('_._dart')) continue;
    out.add(rel);
  }
  out.sort();
  return out;
}

/// Reads the ledger into a map keyed by quarantined path. Lines that
/// do not match the entry format are ignored.
Future<Map<String, _ListEntry>> _readList() async {
  final entries = <String, _ListEntry>{};
  final file = File(_listPath);
  if (!file.existsSync()) return entries;
  final re = RegExp(r'^- `(.+?)` — (.*) — quarantined: `(.+?)`\s*$');
  for (final line in file.readAsLinesSync()) {
    final m = re.firstMatch(line.trim());
    if (m == null) continue;
    final entry = _ListEntry(
      original: m.group(1)!,
      reason: m.group(2)!,
      quarantined: m.group(3)!,
    );
    entries[entry.quarantined] = entry;
  }
  return entries;
}

/// Derives the original path from a quarantined path, undoing the
/// deactivation suffix and the collision counter:
/// test/_invalid/foo/bar_test_2_._dart -> test/foo/bar_test.dart.
/// Note: stripping the counter can misfire for a file genuinely named
/// `..._2.dart` that was quarantined without collision — accepted for
/// placeholder entries only; properly recorded entries carry the
/// original path from the moment of the move.
String _originalFromQuarantine(String quarantined) {
  final rel = p.relative(quarantined, from: _invalidRoot);
  final dir = p.dirname(rel);
  var name = p.basename(rel);
  if (name.endsWith('_._dart')) {
    name = name.substring(0, name.length - '_._dart'.length);
  }
  final m = RegExp(r'^(.*)_(\d+)$').firstMatch(name);
  final stem = m != null ? m.group(1)! : name;
  final joined = dir == '.' ? '$stem.dart' : p.join(dir, '$stem.dart');
  return p.join(_testRoot, joined).replaceAll('\\', '/');
}

/// Writes the ledger file. Empty ledger produces a zero-content file.
Future<void> _writeList(Map<String, _ListEntry> entries) async {
  final buf = StringBuffer();
  if (entries.isNotEmpty) {
    buf.writeln('# Quarantined tests');
    buf.writeln();
    final sorted = entries.values.toList()
      ..sort((a, b) => a.original.compareTo(b.original));
    for (final e in sorted) {
      buf.writeln(
        '- `${e.original}` — ${e.reason}'
        '${e.date.isEmpty ? '' : ' (${e.date})'}'
        ' — quarantined: `${e.quarantined}`',
      );
    }
  }
  final file = File(_listPath);
  await file.parent.create(recursive: true);
  await file.writeAsString(buf.toString());
}

/// Recursively collects *_test.dart under test/, skipping the
/// quarantine directory itself.
List<String> _collect() {
  final out = <String>[];
  for (final e in Directory(_testRoot).listSync(recursive: true)) {
    if (e is! File) continue;
    final path = p.relative(e.path);
    if (!path.endsWith('_test.dart')) continue;
    if (p.isWithin(_invalidRoot, path)) continue;
    out.add(path);
  }
  out.sort();
  return out;
}

/// Runs flutter test on one file; failure or timeout is invalid.
/// The full captured output is kept in the verdict for the .txt file.
Future<_Verdict> _check(String path) async {
  Process proc;
  try {
    proc = await Process.start('flutter', [
      'test',
      '--reporter',
      'compact',
      path,
    ], runInShell: true);
  } on ProcessException catch (e) {
    return _Verdict(path, false, 'failed', detail: '$e');
  }

  final out = StringBuffer();
  final err = StringBuffer();
  final outDone = proc.stdout
      .transform(utf8.decoder)
      .listen(out.write)
      .asFuture<void>();
  final errDone = proc.stderr
      .transform(utf8.decoder)
      .listen(err.write)
      .asFuture<void>();

  var timedOut = false;
  int code;
  try {
    code = await proc.exitCode.timeout(_fileTimeout);
  } on TimeoutException {
    timedOut = true;
    proc.kill();
    code = -1;
  }
  try {
    await Future.wait([outDone, errDone]);
  } catch (_) {
    // Streams may be torn down by kill; ignore.
  }

  final full = '$out$err';

  if (timedOut) {
    return _Verdict(
      path,
      false,
      'timeout',
      detail: 'exceeded ${_fileTimeout.inSeconds}s',
      output: full,
    );
  }
  if (code != 0) {
    return _Verdict(
      path,
      false,
      'failed',
      detail: _firstLine(out.toString()) ?? _firstLine(err.toString()),
      output: full,
    );
  }
  return _Verdict(path, true, 'ok');
}

/// Returns the first non-empty line of a captured output, capped at 120 chars.
String? _firstLine(String s) {
  for (final line in s.split('\n')) {
    final t = line.trim();
    if (t.isNotEmpty) {
      return t.length > 120 ? '${t.substring(0, 120)}…' : t;
    }
  }
  return null;
}

/// Moves [path] to test/_invalid/, preserving relative layout and
/// deactivating the name (`foo_test.dart` -> `foo_test_._dart`).
/// A numeric postfix is inserted before the deactivation suffix on
/// collision: `foo_test_2_._dart`, `foo_test_3_._dart`, ...
Future<String> _move(String path) async {
  final rel = p.relative(path, from: _testRoot);
  final relDir = p.dirname(rel);
  final baseName = p.basename(rel);

  // Deactivate: replace the trailing .dart with _._dart.
  final stem = baseName.endsWith('.dart')
      ? baseName.substring(0, baseName.length - '.dart'.length)
      : baseName;

  String targetFor(String fileName) => relDir == '.'
      ? p.join(_invalidRoot, fileName)
      : p.join(_invalidRoot, relDir, fileName);

  var fileName = '${stem}_._dart';
  var dest = File(targetFor(fileName));

  if (dest.existsSync()) {
    // Insert numeric postfix before the deactivation suffix.
    var n = 2;
    while (true) {
      fileName = '${stem}_${n}_._dart';
      dest = File(targetFor(fileName));
      if (!dest.existsSync()) break;
      n++;
    }
  }

  await dest.parent.create(recursive: true);
  await File(path).rename(dest.path);
  return dest.path;
}

/// Formats `YYYY-MM-DD HH:MM` with zero padding.
String _fmt(DateTime dt) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${dt.year}-${two(dt.month)}-${two(dt.day)} '
      '${two(dt.hour)}:${two(dt.minute)}';
}
