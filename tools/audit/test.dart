// tools/audit/test.dart
// Audits the test suite and quarantines tests that no longer pass.
//
// Each *_test.dart file under test/ is run in isolation through
// `flutter test` with a per-file timeout. A file that fails or times
// out is moved to test/_invalid/, preserving its relative path, and
// its name is deactivated: `foo_test.dart` becomes `foo_test_._dart`.
// The trailing `_` keeps the file out of both the test runner's
// *_test.dart glob and the analyzer's *.dart glob.
//
// test/_invalid/ itself is skipped on traversal, so a second run does
// not touch what has already been quarantined. On a name collision a
// numeric postfix is inserted before the deactivation suffix:
// `foo_test_2_._dart`, then `_3`, and so on.
//
// Run from the project root (the directory containing pubspec.yaml):
//   dart tools/audit/test.dart
//
// Requires the Flutter SDK on PATH. On Windows `flutter` resolves to
// flutter.bat through runInShell.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

const String _testRoot = 'test';
const String _invalidRoot = 'test/_invalid';

// Per-file timeout: a hanging test is treated as invalid.
const Duration _fileTimeout = Duration(seconds: 300);

/// One file's verdict; ok is true when flutter test exited zero.
class _Verdict {
  final String path;
  final bool ok;
  final String reason; // 'ok', 'failed', 'timeout'
  final String? detail;

  const _Verdict(this.path, this.ok, this.reason, {this.detail});
}

Future<void> main() async {
  if (!File('pubspec.yaml').existsSync()) {
    stderr.writeln('Run from the project root (no pubspec.yaml here).');
    exit(2);
  }
  if (!Directory(_testRoot).existsSync()) {
    stderr.writeln('No $_testRoot/ directory.');
    exit(2);
  }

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

  if (invalid.isEmpty) return;

  stdout.writeln('');
  stdout.writeln('Moving ${invalid.length} file(s) to $_invalidRoot/...');
  for (final v in invalid) {
    try {
      final dest = await _move(v.path);
      stdout.writeln('  moved: ${v.path} -> $dest');
    } catch (e) {
      stderr.writeln('  failed to move ${v.path}: $e');
    }
  }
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
Future<_Verdict> _check(String path) async {
  Process proc;
  try {
    proc = await Process.start(
      'flutter',
      ['test', '--reporter', 'compact', path],
      runInShell: true,
    );
  } on ProcessException catch (e) {
    return _Verdict(path, false, 'failed', detail: '$e');
  }

  final out = StringBuffer();
  final err = StringBuffer();
  final outDone =
      proc.stdout.transform(utf8.decoder).listen(out.write).asFuture<void>();
  final errDone =
      proc.stderr.transform(utf8.decoder).listen(err.write).asFuture<void>();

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

  if (timedOut) {
    return _Verdict(
      path,
      false,
      'timeout',
      detail: 'exceeded ${_fileTimeout.inSeconds}s',
    );
  }
  if (code != 0) {
    return _Verdict(
      path,
      false,
      'failed',
      detail: _firstLine(out.toString()) ?? _firstLine(err.toString()),
    );
  }
  return _Verdict(path, true, 'ok');
}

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