// tools/go.dart
// Single entry point for local tooling: check, prepare, build, quarantine,
// extract, and the `full` run of every tool.
// Run from the repository root: `dart run tools/go.dart <command> [args]`.
// Every run appends a human-readable report to tools/go.md.

import 'dart:io';

/// The human-readable run log, appended next to the tool itself.
const _logPath = 'tools/go.md';

/// Open handle for the run; null when the file could not be opened.
RandomAccessFile? _log;

void main(List<String> args) {
  _log = _openLog(args);
  var ok = false;
  if (args.isEmpty) {
    _usage();
  } else {
    switch (args.first) {
      case 'check':
        ok = _stage('check', _check);
      case 'prepare':
        ok = _prepare();
      case 'build':
        final (targets, rest) = _splitBuildArgs(args.sublist(1));
        ok = _build(targets, rest);
      case 'quarantine':
        ok = _delegate('tools/audit/test.dart', args.sublist(1));
      case 'extract':
        ok = _delegate('tools/nightscribe/nightscribe_extractor.dart', args.sublist(1));
      case 'full':
        ok = _full(args.sublist(1));
      default:
        _usage();
    }
  }
  _closeLog(ok);
  exitCode = ok ? 0 : 1;
}

/// Opens go.md and writes a run header. On failure logs stay on stdout
/// only — tooling must not break because a report file is locked.
RandomAccessFile? _openLog(List<String> args) {
  final cmd = args.isEmpty ? '<none>' : args.join(' ');
  try {
    final f = File(_logPath).openSync(mode: FileMode.append);
    f.writeStringSync(
      '\n---\n\n# go.dart: `$cmd`\n\n'
      '_запуск: ${DateTime.now().toIso8601String()}_\n\n',
    );
    return f;
  } catch (e) {
    stderr.writeln('go.md is not writable, logging to stdout only: $e');
    return null;
  }
}

/// Writes the run verdict and closes the log.
void _closeLog(bool ok) {
  final f = _log;
  if (f == null) return;
  f.writeStringSync('\n**exit code: ${ok ? 0 : 1}**\n');
  f.closeSync();
}

/// One line to stdout, same line to the log.
void _out(String line) {
  stdout.writeln(line);
  _log?.writeStringSync('$line\n');
}

/// stderr goes to the terminal and, as a blockquote, into the log.
void _err(String line) {
  stderr.writeln(line);
  _log?.writeStringSync('> $line\n\n');
}

/// A block heading: plain on stdout, a markdown heading in the log.
void _heading(String title) {
  stdout.writeln('=== $title ===');
  _log?.writeStringSync('\n## $title\n\n');
}

/// Runs a named stage: heading, body, result line. When [summary] is
/// given, records the verdict there. A thrown error counts as FAIL.
bool _stage(String name, bool Function() body, [Map<String, String>? summary]) {
  _heading(name);
  bool ok;
  try {
    ok = body();
  } catch (e) {
    _err('$name threw: $e');
    ok = false;
  }
  summary?[name] = ok ? 'ok' : 'FAIL';
  stdout.writeln();
  _log?.writeStringSync('\n');
  return ok;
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

/// Cleans the build cache, fetches packages, and runs analyze —
/// each as its own stage.
bool _prepare([Map<String, String>? summary]) {
  var ok = true;
  ok = _stage(
    'prepare: clean',
    () => _run(_exe('flutter'), ['clean']),
    summary,
  ) && ok;
  ok = _stage(
    'prepare: pub get',
    () => _run(_exe('flutter'), ['pub', 'get']),
    summary,
  ) && ok;
  ok = _stage(
    'prepare: analyze',
    () => _run(_exe('flutter'), ['analyze']),
    summary,
  ) && ok;
  return ok;
}

/// Splits build args into a platform and the rest: the first non-flag
/// token selects win/apk/all (default all), flags and other tokens are
/// forwarded to tools/build.dart.
(String, List<String>) _splitBuildArgs(List<String> args) {
  final target = args.where((a) => !a.startsWith('--')).firstOrNull;
  switch (target) {
    case null:
      return ('all', args);
    case 'win' || 'windows':
      return ('win', _dropFirst(args, target));
    case 'apk' || 'android':
      return ('apk', _dropFirst(args, target));
    case 'all':
      return ('all', _dropFirst(args, target));
    default:
      // Not a platform token — treat it as an argument for build.dart.
      return ('all', args);
  }
}

/// Returns [args] without the first occurrence of [token].
List<String> _dropFirst(List<String> args, String token) {
  final i = args.indexOf(token);
  return [...args.sublist(0, i), ...args.sublist(i + 1)];
}

/// Builds each platform as its own stage. [targets] is 'win', 'apk' or
/// 'all'; [rest] holds flags and extra args for tools/build.dart.
/// When both targets run, the second reuses the first call's prep:
/// another clean would wipe the fresh Windows build, and a second
/// bump would raise the build number twice.
bool _build(
  String targets,
  List<String> rest, [
  Map<String, String>? summary,
]) {
  final both = targets == 'all';
  final firstPrep = <String>[];
  final secondPrep = both ? const ['--no-prep'] : <String>[];
  final secondBump = both ? const ['--no-bump'] : <String>[];

  var ok = true;
  if (both || targets == 'win') {
    ok = _stage(
      'build: windows',
      () => _delegate('tools/build.dart', ['win', ...firstPrep, ...rest]),
      summary,
    ) && ok;
  }
  if (both || targets == 'apk') {
    ok = _stage(
      'build: android',
      () => _delegate('tools/build.dart', ['apk', ...secondPrep, ...secondBump, ...rest]),
      summary,
    ) && ok;
  }
  return ok;
}

/// Delegates to another Dart entry point in tools/.
bool _delegate(String script, List<String> args) {
  return _run(_exe('dart'), ['run', script, ...args]);
}

/// On Windows the tools are batch files; elsewhere bare names suffice.
String _exe(String name) => Platform.isWindows ? '$name.bat' : name;

/// Runs a process, forwards its output, and records it in the log
/// inside a fenced code block with the verdict. true on exit code zero.
bool _run(String exe, List<String> args) {
  final cmdline = '$exe ${args.join(' ')}';
  _out('> $cmdline');
  _log?.writeStringSync('```\n\$ $cmdline\n');
  final r = Process.runSync(exe, args, runInShell: Platform.isWindows);
  final out = r.stdout.toString();
  final err = r.stderr.toString();
  if (out.isNotEmpty) stdout.write(out);
  if (err.isNotEmpty) stderr.write(err);
  if (out.isNotEmpty) _log?.writeStringSync(out);
  if (err.isNotEmpty) _log?.writeStringSync(err);
  _log?.writeStringSync(
    '```\n\nРезультат: ${r.exitCode == 0 ? 'ok' : 'FAIL (exit ${r.exitCode})'}\n\n',
  );
  return r.exitCode == 0;
}

/// Runs every tool in order. A failing tool does not stop the sequence:
/// the point of `full` is the summary at the end. Tests run once, here,
/// through the quarantine audit — which is destructive: files that
/// fail are moved to test/_invalid/. The nightscribe smoke runs unless
/// `--noscribe` is passed; its extractor is built into the smoke.
bool _full(List<String> args) {
  final noScribe = args.contains('--noscribe');
  // Order: environment first (prepare), then audits and the test
  // quarantine, nightscribe, and the heavy build last.
  final summary = <String, String>{};
  _prepare(summary);
  _stage('check', _check, summary);
  _stage('quarantine', () => _delegate('tools/audit/test.dart', const []), summary);
  if (!noScribe) {
    _stage(
      'nightscribe',
      () => _delegate('tools/nightscribe/nightscribe_smoker.dart', const []),
      summary,
    );
  } else {
    summary['nightscribe'] = 'skipped';
  }
  _build('all', const [], summary);
  _heading('full summary');
  for (final e in summary.entries) {
    stdout.writeln('  ${e.key}: ${e.value}');
    _log?.writeStringSync(
      '- **${e.key}**: ${e.value == 'ok' ? 'ok' : e.value == 'skipped' ? 'skipped' : '**FAIL**'}\n',
    );
  }
  return summary.values.every((v) => v == 'ok' || v == 'skipped');
}

/// Prints the command list.
void _usage() {
  _out('usage: dart run tools/go.dart <command> [args]');
  _out('  check       analyze, both documentation audits');
  _out('  prepare     clean, pub get, analyze — each as a stage');
  _out(
    '  build       build Windows and/or Android as separate stages '
    '(delegates to tools/build.dart)',
  );
  _out('              target: win | apk | all (default all)');
  _out(
    '  quarantine  run every test once; failed files are moved to '
    'test/_invalid/ (delegates to tools/audit/test.dart)',
  );
  _out(
    '  extract     run the nightscribe extractor on the out dir '
    '(delegates to tools/nightscribe/nightscribe_extractor.dart)',
  );
  _out(
    '  full [--noscribe]  run every tool in order, summary at the end; '
    'quarantine is destructive; nightscribe smoke runs unless --noscribe',
  );
}