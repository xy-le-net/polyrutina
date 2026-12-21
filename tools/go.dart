// tools/go.dart
// Single entry point for local tooling: check, prepare, build, quarantine,
// and the `full` run of every tool.
// Run from the repository root: `dart run tools/go.dart <command> [args]`.

import 'dart:io';

void main(List<String> args) {
  if (args.isEmpty) {
    _usage();
    exitCode = 2;
    return;
  }
  final command = args.first;
  final rest = args.sublist(1);
  switch (command) {
    case 'check':
      exitCode = _check() ? 0 : 1;
    case 'prepare':
      exitCode = _prepare() ? 0 : 1;
    case 'build':
      exitCode = _delegate('tools/build.dart', rest) ? 0 : 1;
    case 'quarantine':
      exitCode = _delegate('tools/audit/test.dart', rest) ? 0 : 1;
    case 'full':
      exitCode = _full() ? 0 : 1;
    default:
      _usage();
      exitCode = 2;
  }
}

/// Runs analyze and both documentation audits. Tests are not part of
/// check: they run once, through the quarantine audit (see full).
bool _check() {
  var ok = true;
  ok = _run(_exe('flutter'), ['analyze']) && ok;
  ok = _run(_exe('dart'), ['run', 'tools/audit/libmap.dart']) && ok;
  ok = _run(_exe('dart'), ['run', 'tools/audit/links.dart']) && ok;
  return ok;
}

/// Cleans the build cache, fetches packages, and runs analyze.
bool _prepare() {
  var ok = true;
  ok = _run(_exe('flutter'), ['clean']) && ok;
  ok = _run(_exe('flutter'), ['pub', 'get']) && ok;
  ok = _run(_exe('flutter'), ['analyze']) && ok;
  return ok;
}

/// Delegates to another Dart entry point in tools/.
bool _delegate(String script, List<String> args) {
  return _run(_exe('dart'), ['run', script, ...args]);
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

/// Runs every tool in order. A failing tool does not stop the sequence:
/// the point of `full` is the summary at the end. Tests run once, here,
/// through the quarantine audit — which is destructive: files that
/// fail are moved to test/_invalid/. nightscribe is deliberately
/// absent — its pass takes minutes and runs on demand.
bool _full() {
  // Order: environment first (prepare), then audits and the test
  // quarantine, and the heavy build last.
  final steps = <String, bool Function()>{
    'prepare': _prepare,
    'check': _check,
    'quarantine': () => _delegate('tools/audit/test.dart', const []),
    'build': () => _delegate('tools/build.dart', const []),
  };
  final summary = <String, String>{};
  for (final entry in steps.entries) {
    stdout.writeln('=== full: ${entry.key} ===');
    bool ok;
    try {
      ok = entry.value();
    } catch (e) {
      stderr.writeln('${entry.key} threw: $e');
      ok = false;
    }
    summary[entry.key] = ok ? 'ok' : 'FAIL';
    stdout.writeln();
  }
  stdout.writeln('=== full summary ===');
  for (final e in summary.entries) {
    stdout.writeln('  ${e.key}: ${e.value}');
  }
  return summary.values.every((v) => v == 'ok');
}

/// Prints the command list.
void _usage() {
  stdout.writeln('usage: dart run tools/go.dart <command> [args]');
  stdout.writeln('  check       analyze, both documentation audits');
  stdout.writeln('  prepare     clean, pub get, analyze');
  stdout.writeln(
    '  build       build Windows/Android (delegates to tools/build.dart)',
  );
  stdout.writeln(
    '  quarantine  run every test once; failed files are moved to '
    'test/_invalid/ (delegates to tools/audit/test.dart)',
  );
  stdout.writeln(
    '  full        run every tool in order, summary at the end; '
    'quarantine is destructive',
  );
}
