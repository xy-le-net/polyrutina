// tools/check.dart
// Local pre-commit checks: analyze, focused tests, documentation audits.
// Run from the repository root: `dart run tools/check.dart`.

import 'dart:io';

void main() {
  var ok = true;
  ok = _run(_exe('flutter'), ['analyze']) && ok;
  ok = _runTests() && ok;
  ok = _run(_exe('dart'), ['run', 'tools/audit/libmap.dart']) && ok;
  ok = _run(_exe('dart'), ['run', 'tools/audit/links.dart']) && ok;
  exitCode = ok ? 0 : 1;
}

/// Runs the focused test set, leaving the deferred routine_plate_test aside.
bool _runTests() {
  final files = <String>[];
  for (final e in Directory('test').listSync(recursive: true)) {
    if (e is! File) continue;
    final p = e.path.replaceAll('\\', '/');
    if (!p.endsWith('_test.dart')) continue;
    if (p.endsWith('routine_plate_test.dart')) continue;
    files.add(p);
  }
  files.sort();
  return _run(_exe('flutter'), ['test', ...files]);
}

/// On Windows the tools are batch files; elsewhere bare names suffice.
String _exe(String name) => Platform.isWindows ? '$name.bat' : name;

/// Runs a process and forwards its output; true on exit code zero.
bool _run(String exe, List<String> args) {
  stdout.writeln('> $exe ${args.join(' ')}');
  final r = Process.runSync(exe, args, runInShell: Platform.isWindows);
  if (r.stdout.toString().isNotEmpty) stdout.write(r.stdout);
  if (r.stderr.toString().isNotEmpty) stderr.write(r.stderr);
  return r.exitCode == 0;
}
