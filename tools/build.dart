// Bumps the build number in pubspec.yaml, cleans the cache, fetches packages,
// runs analyze, and builds Windows and Android, writing logs to tools/build_win.md
// and tools/build_apk.md.
// Usage: dart run tools/build.dart [win|apk|all] [--no-bump] [--no-prep]

import 'dart:io';

void main(List<String> args) {
  if (!File('pubspec.yaml').existsSync()) {
    stderr.writeln(' • pubspec.yaml not found — run from the repository root');
    exitCode = 2;
    return;
  }

  final flags = args.where((a) => a.startsWith('--')).toSet();
  final positional = args.where((a) => !a.startsWith('--')).toList();
  final target = _normalizeTarget(
    positional.isEmpty ? 'all' : positional.first,
  );
  final doBump = !flags.contains('--no-bump');
  final doPrep = !flags.contains('--no-prep');

  if (target.isEmpty) {
    stderr.writeln(
      ' • usage: dart run tools/build.dart [win|apk|all] [--no-bump] [--no-prep]',
    );
    exitCode = 2;
    return;
  }

  // Read or bump the version line in pubspec.yaml.
  final String version;
  if (doBump) {
    final bumped = _bumpPubspec();
    if (bumped == null) {
      stderr.writeln(' • pubspec.yaml: version line not found');
      exitCode = 2;
      return;
    }
    version = bumped;
    stdout.writeln(' • version bumped: $version');
  } else {
    final current = _readVersion();
    if (current == null) {
      stderr.writeln(' • pubspec.yaml: version line not found');
      exitCode = 2;
      return;
    }
    version = current;
  }

  // Prep: clean the cache, fetch packages, and run analyze once for every
  // target. Skipped with --no-prep — used when the caller (go.dart) has
  // already run the same steps.
  final String prepText;
  final bool prepFailed;
  if (doPrep) {
    final prepBuf = StringBuffer();
    final (cleanCode, cleanOut) = _run(_exe('flutter'), ['clean']);
    _appendStep(prepBuf, 'flutter clean', cleanOut);

    final (getCode, getOut) = _run(_exe('flutter'), ['pub', 'get']);
    _appendStep(prepBuf, 'flutter pub get', getOut);

    final (analyzeCode, analyzeOut) = _run(_exe('flutter'), ['analyze']);
    _appendStep(prepBuf, 'flutter analyze', analyzeOut);

    prepFailed = cleanCode != 0 || getCode != 0 || analyzeCode != 0;
    prepText = prepBuf.toString();
  } else {
    prepFailed = false;
    prepText = '';
  }

  // Build each requested target; prep failure is recorded but does not
  // prevent the log entry.
  var ok = true;

  if (target == 'all' || target == 'win') {
    ok =
        _buildTarget(
          logPath: 'tools/build_win.md',
          platform: 'windows',
          version: version,
          prepText: prepText,
          prepFailed: prepFailed,
        ) &&
        ok;
  }

  if (target == 'all' || target == 'apk') {
    final apkOk = _buildTarget(
      logPath: 'tools/build_apk.md',
      platform: 'apk',
      version: version,
      prepText: prepText,
      prepFailed: prepFailed,
    );
    if (apkOk) _renameApk(version);
    ok = apkOk && ok;
  }

  exitCode = ok ? 0 : 1;
}

/// Appends one prep step's heading and captured output to the shared buffer.
void _appendStep(StringBuffer buf, String heading, String output) {
  buf.writeln('### $heading');
  buf.writeln('```');
  buf.writeln(output.trimRight());
  buf.writeln('```');
  buf.writeln();
}

/// Normalizes the target argument.
String _normalizeTarget(String raw) {
  switch (raw) {
    case 'win':
    case 'windows':
      return 'win';
    case 'apk':
    case 'android':
      return 'apk';
    case 'all':
      return 'all';
    default:
      return '';
  }
}

/// Reads the `version: X.Y.Z+N` line and returns the whole version string.
String? _readVersion() {
  final file = File('pubspec.yaml');
  if (!file.existsSync()) return null;
  final re = RegExp(
    r'^version:\s*(\d+\.\d+\.\d+(?:\+\d+)?)\s*$',
    multiLine: true,
  );
  return re.firstMatch(file.readAsStringSync())?.group(1);
}

/// Increments the build number in `version: X.Y.Z+N`; returns the new string.
String? _bumpPubspec() {
  final file = File('pubspec.yaml');
  if (!file.existsSync()) return null;
  final text = file.readAsStringSync();
  final re = RegExp(
    r'^version:\s*(\d+\.\d+\.\d+)(?:\+(\d+))?\s*$',
    multiLine: true,
  );
  final m = re.firstMatch(text);
  if (m == null) return null;
  final semver = m.group(1)!;
  final build = (m.group(2) == null ? 0 : int.parse(m.group(2)!)) + 1;
  final updated = '$semver+$build';
  file.writeAsStringSync(text.replaceFirst(re, 'version: $updated'));
  return updated;
}

/// Builds one target and prepends a block to its log file.
bool _buildTarget({
  required String logPath,
  required String platform,
  required String version,
  required String prepText,
  required bool prepFailed,
}) {
  final args = platform == 'windows'
      ? ['build', 'windows', '--release']
      : ['build', 'apk', '--release'];
  final command = 'flutter ${args.join(' ')}';

  if (prepFailed) {
    _prependLog(
      logPath,
      _block(
        version: version,
        prepText: prepText,
        command: command,
        output: ' • (skipped: prep step failed)',
        exitCode: -1,
      ),
    );
    return false;
  }

  final (code, out) = _run(_exe('flutter'), args);
  _prependLog(
    logPath,
    _block(
      version: version,
      prepText: prepText,
      command: command,
      output: out,
      exitCode: code,
    ),
  );
  return code == 0;
}

/// Builds one markdown block for a target log.
String _block({
  required String version,
  required String prepText,
  required String command,
  required String output,
  required int exitCode,
}) {
  final buf = StringBuffer();
  buf.writeln(
    '## ${_fmt(DateTime.now())} — $version — '
    '${exitCode == 0 ? ' • success' : ' • failed ($exitCode)'}',
  );
  buf.writeln();
  buf.write(prepText);
  buf.writeln('### $command');
  buf.writeln('```');
  buf.writeln(output.trimRight());
  buf.writeln('```');
  buf.writeln();
  return buf.toString();
}

/// Prepends a block to a log file, keeping a stable header.
void _prependLog(String path, String block) {
  final file = File(path);
  final header = '# $path\n\n';
  final existing = file.existsSync() ? file.readAsStringSync() : '';
  final body = existing.startsWith(header)
      ? existing.substring(header.length)
      : existing;
  file.writeAsStringSync('$header$block$body');
}

/// Formats `YYYY-MM-DD HH:MM` with zero padding.
String _fmt(DateTime dt) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${dt.year}-${two(dt.month)}-${two(dt.day)} '
      '${two(dt.hour)}:${two(dt.minute)}';
}

/// On Windows the tools are batch files; elsewhere bare names suffice.
String _exe(String name) => Platform.isWindows ? '$name.bat' : name;

/// Runs a command, echoes output, returns the exit code and the captured text.
(int, String) _run(String exe, List<String> args) {
  stdout.writeln('> $exe ${args.join(' ')}');
  final r = Process.runSync(exe, args, runInShell: Platform.isWindows);
  final out = '${r.stdout}${r.stderr}';
  if (out.isNotEmpty) stdout.write(out);
  return (r.exitCode, out);
}

/// Renames the built release APK to polyx-<version>.apk, where the
/// build number is joined with a dot: 1.2.3+4 -> polyx-1.2.3.4.apk.
/// Called only after a successful apk build.
void _renameApk(String version) {
  const dir = 'build/app/outputs/flutter-apk';
  final src = File('$dir/app-release.apk');
  if (!src.existsSync()) {
    stderr.writeln(' • apk rename: ${src.path} not found');
    return;
  }
  final dst = File('$dir/polyx-${version.replaceAll('+', '.')}.apk');
  if (dst.existsSync()) dst.deleteSync();
  src.renameSync(dst.path);
  stdout.writeln(' • apk renamed: ${dst.path}');
}
