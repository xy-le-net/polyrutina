// tools/audit/libmap.dart
// Audits MD/libmap/ (source of truth) or MD/LIBMAP.md (fallback) against lib/.
// Modes:
//   (no args) / --check   compare baselines, write tools/audit/libmap.md
//   --build               assemble MD/LIBMAP.md from MD/libmap/
//   --listall             list all lib/**/*.dart to tools/audit/libmap_all.md
//   --cut [--yes]         split MD/LIBMAP.md into MD/libmap/ (prompts before
//                         overwriting existing files)
// Run from the repository root.

import 'dart:io';

const _reportName = 'libmap.md';
const _listAllName = 'libmap_all.md';
const _libmapDir = 'MD/libmap';
const _libmapFile = 'MD/LIBMAP.md';

void main(List<String> args) {
  final flags = args.toSet();
  if (flags.contains('--help') || flags.contains('-h')) {
    _usage();
    return;
  }
  if (flags.contains('--build')) {
    _build();
    return;
  }
  if (flags.contains('--listall')) {
    _listAll();
    return;
  }
  if (flags.contains('--cut')) {
    _cut(confirmed: flags.contains('--yes'));
    return;
  }
  _check();
}

void _usage() {
  stdout.writeln('usage: dart run tools/audit/libmap.dart [mode]');
  stdout.writeln(
    '  (no args), --check   compare baselines, write tools/audit/libmap.md',
  );
  stdout.writeln(
    '  --build               assemble MD/LIBMAP.md from MD/libmap/',
  );
  stdout.writeln(
    '  --listall             list all lib/**/*.dart to tools/audit/libmap_all.md',
  );
  stdout.writeln(
    '  --cut [--yes]         split MD/LIBMAP.md into MD/libmap/ '
    '(prompts before overwrite)',
  );
}

// ---------------------------------------------------------------------------
// --check (default)
// ---------------------------------------------------------------------------

void _check() {
  final root = Directory.current.path;
  final scriptDir = File.fromUri(Platform.script).parent.path;
  final reportFile = File('$scriptDir/$_reportName');

  final baselines = _readBaselines(root);
  if (baselines == null) {
    stderr.writeln('LIBMAP.md or MD/libmap/ not found');
    exitCode = 2;
    return;
  }
  final onDisk = _walkLib(root);

  final currentModified = <String, DateTime>{};
  final currentNew = <String, DateTime>{};
  final currentDeleted = <String>{};

  for (final entry in baselines.entries) {
    final mtime = onDisk[entry.key];
    if (mtime == null) {
      currentDeleted.add(entry.key);
    } else if (_truncMinute(mtime).isAfter(entry.value)) {
      currentModified[entry.key] = _truncMinute(mtime);
    }
  }
  for (final entry in onDisk.entries) {
    if (!baselines.containsKey(entry.key)) {
      currentNew[entry.key] = _truncMinute(entry.value);
    }
  }

  final previous = _parseReport(reportFile);
  final mergedModified = <String, DateTime>{};
  for (final entry in currentModified.entries) {
    final prev = previous.modified[entry.key];
    mergedModified[entry.key] = (prev != null && prev.isAfter(entry.value))
        ? prev
        : entry.value;
  }
  final mergedNew = <String, DateTime>{};
  for (final entry in currentNew.entries) {
    final prev = previous.added[entry.key];
    mergedNew[entry.key] = (prev != null && prev.isAfter(entry.value))
        ? prev
        : entry.value;
  }

  _writeReport(
    reportFile,
    modified: mergedModified,
    added: mergedNew,
    deleted: currentDeleted,
  );

  stdout.writeln(
    'modified: ${mergedModified.length}, '
    'new: ${mergedNew.length}, '
    'deleted: ${currentDeleted.length}',
  );
  stdout.writeln('report: ${reportFile.path}');
}

/// Reads baselines: from MD/libmap/ (all .md recursively) if it has entries,
/// else from MD/LIBMAP.md, else from LIBMAP.md at the root.
Map<String, DateTime>? _readBaselines(String root) {
  final dir = Directory('$root/$_libmapDir');
  if (dir.existsSync()) {
    final result = <String, DateTime>{};
    for (final entity in dir.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.md')) continue;
      result.addAll(_parseBaselines(entity.readAsLinesSync()));
    }
    if (result.isNotEmpty) return result;
  }
  for (final candidate in ['$root/$_libmapFile', '$root/LIBMAP.md']) {
    final f = File(candidate);
    if (f.existsSync()) return _parseBaselines(f.readAsLinesSync());
  }
  return null;
}

// ---------------------------------------------------------------------------
// --build
// ---------------------------------------------------------------------------

void _build() {
  final root = Directory.current.path;
  final dir = Directory('$root/$_libmapDir');
  if (!dir.existsSync()) {
    stderr.writeln('$_libmapDir/ not found');
    exitCode = 2;
    return;
  }
  final files = <File>[];
  for (final entity in dir.listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.md')) continue;
    files.add(entity);
  }
  files.sort((a, b) {
    final ao = _buildOrder(_baseName(a.path));
    final bo = _buildOrder(_baseName(b.path));
    if (ao != bo) return ao.compareTo(bo);
    return _normPath(a.path).compareTo(_normPath(b.path));
  });
  final buf = StringBuffer();
  var first = true;
  for (final f in files) {
    if (!first) buf.writeln();
    var content = f.readAsStringSync();
    if (!content.endsWith('\n')) content += '\n';
    buf.write(content);
    first = false;
  }
  final built = _fixGenerated(buf.toString());
  final out = File('$root/$_libmapFile');
  out.writeAsStringSync(built);
  stdout.writeln('build: ${out.path} <- ${files.length} file(s)');
}

/// Build order: .__lib.md first, .__where.md last, others lexically.
int _buildOrder(String base) {
  if (base == '.__lib.md') return 0;
  if (base == '.__where.md') return 2;
  return 1;
}

String _baseName(String path) {
  final i = path.lastIndexOf(RegExp(r'[/\\]'));
  return i < 0 ? path : path.substring(i + 1);
}

String _normPath(String p) => p.replaceAll('\\', '/');

/// Replaces the "Generated: ..." line with the build date.
String _fixGenerated(String content) {
  final now = _fmt(DateTime.now());
  return content.replaceFirst(
    RegExp(r'^Generated:.*?\.\s*', multiLine: true),
    'Generated: $now. Built from `MD/libmap/`; do not edit by hand. ',
  );
}

// ---------------------------------------------------------------------------
// --listall
// ---------------------------------------------------------------------------

void _listAll() {
  final root = Directory.current.path;
  final lib = Directory('$root/lib');
  if (!lib.existsSync()) {
    stderr.writeln('lib/ not found');
    exitCode = 2;
    return;
  }
  final out = <String>[];
  for (final entity in lib.listSync(recursive: true)) {
    if (entity is! File) continue;
    final name = entity.uri.pathSegments.last;
    if (name.startsWith('.')) continue;
    final rel = entity.path.substring(root.length + 1).replaceAll('\\', '/');
    if (rel.endsWith('.dart')) out.add(rel);
  }
  out.sort();
  final buf = StringBuffer();
  for (final p in out) {
    buf.writeln(p);
  }
  final f = File('$root/tools/audit/$_listAllName');
  f.parent.createSync(recursive: true);
  f.writeAsStringSync(buf.toString());
  stdout.writeln('listall: ${out.length} file(s) -> ${f.path}');
}

// ---------------------------------------------------------------------------
// --cut
// ---------------------------------------------------------------------------

class _Chunk {
  final String header;
  final List<String> lines;
  _Chunk(this.header, this.lines);
}

class _Entry {
  final String path;
  final String text;
  _Entry(this.path, this.text);
}

void _cut({required bool confirmed}) {
  final root = Directory.current.path;
  final libmapFile = File('$root/$_libmapFile');
  if (!libmapFile.existsSync()) {
    stderr.writeln('$_libmapFile not found');
    exitCode = 2;
    return;
  }
  final chunks = _splitChunks(libmapFile.readAsLinesSync());

  final libChunks = <_Chunk>[];
  final whereChunks = <_Chunk>[];
  final dirEntries = <String, List<_Entry>>{};
  final dirHeaders = <String, String>{};

  for (final c in chunks) {
    final htext = _headerText(c);
    if (htext == 'Where to start') {
      whereChunks.add(c);
    } else if (_isDirHeader(htext)) {
      final dir = htext.endsWith('/') ? htext : '$htext/';
      if (c.lines.isNotEmpty) dirHeaders[dir] = c.lines.first;
      for (final e in _parseEntries(c.lines)) {
        final edir = _dirOfEntry(e.path);
        dirEntries.putIfAbsent(edir, () => []).add(e);
      }
    } else {
      libChunks.add(c);
    }
  }

  final targets = <String, String>{};
  targets['$_libmapDir/.__lib.md'] = _fixGenerated(_joinChunks(libChunks));
  if (whereChunks.isNotEmpty) {
    targets['$_libmapDir/.__where.md'] = _joinChunks(whereChunks);
  }
  // Header-only files for dirs that have a header but no entries directly.
  for (final dir in dirHeaders.keys) {
    if (dirEntries.containsKey(dir)) continue;
    targets['$_libmapDir/${_dirFileRel(dir)}'] = '${dirHeaders[dir]}\n';
  }
  for (final entry in dirEntries.entries) {
    targets['$_libmapDir/${_dirFileRel(entry.key)}'] = _dirContent(
      entry.key,
      entry.value,
    );
  }

  // Confirmation before overwriting existing files.
  final existing =
      targets.keys.where((rel) => File('$root/$rel').existsSync()).toList()
        ..sort();
  if (existing.isNotEmpty && !confirmed) {
    stdout.writeln(
      '--cut will rewrite ${existing.length} existing file(s) in $_libmapDir/:',
    );
    for (final rel in existing) {
      stdout.writeln('  $rel');
    }
    stdout.write('Continue? [y/N] ');
    final answer = (stdin.readLineSync() ?? '').trim().toLowerCase();
    if (answer != 'y' && answer != 'yes') {
      stdout.writeln('aborted.');
      exitCode = 1;
      return;
    }
  }

  for (final e in targets.entries) {
    final f = File('$root/${e.key}');
    f.parent.createSync(recursive: true);
    f.writeAsStringSync(e.value);
  }
  stdout.writeln('cut: ${targets.length} file(s) -> $_libmapDir/');
}

List<_Chunk> _splitChunks(List<String> lines) {
  final chunks = <_Chunk>[];
  var buf = <String>[];
  var header = '';
  for (final line in lines) {
    if (line.startsWith('## ')) {
      if (buf.isNotEmpty || header.isNotEmpty) {
        chunks.add(_Chunk(header, buf));
      }
      header = line;
      buf = [line];
    } else {
      buf.add(line);
    }
  }
  if (buf.isNotEmpty || header.isNotEmpty) {
    chunks.add(_Chunk(header, buf));
  }
  return chunks;
}

String _headerText(_Chunk c) {
  if (c.header.isEmpty) return '';
  return c.header
      .replaceFirst(RegExp(r'^##\s+'), '')
      .replaceAll('`', '')
      .trim();
}

bool _isDirHeader(String htext) {
  return htext.startsWith('core/') ||
      htext.startsWith('features/') ||
      htext.startsWith('shared/');
}

List<_Entry> _parseEntries(List<String> lines) {
  final entries = <_Entry>[];
  final entryRe = RegExp(r'^\*\*\[`(?:\.\./)?(lib/[^`]+)`\]');
  final headerRe = RegExp(r'^#{1,6}\s');
  var i = 0;
  while (i < lines.length) {
    final m = entryRe.firstMatch(lines[i]);
    if (m == null) {
      i++;
      continue;
    }
    final path = m.group(1)!;
    final start = i;
    i++;
    while (i < lines.length) {
      final line = lines[i];
      if (entryRe.hasMatch(line) || headerRe.hasMatch(line)) break;
      i++;
    }
    var end = i;
    while (end > start && lines[end - 1].trim().isEmpty) {
      end--;
    }
    entries.add(_Entry(path, lines.sublist(start, end).join('\n')));
  }
  return entries;
}

String _dirOfEntry(String path) {
  var p = path;
  if (p.startsWith('lib/')) p = p.substring(4);
  final i = p.lastIndexOf('/');
  if (i < 0) return '';
  return p.substring(0, i + 1);
}

String _dirFileRel(String dir) {
  final t = dir.endsWith('/') ? dir.substring(0, dir.length - 1) : dir;
  final i = t.lastIndexOf('/');
  final name = i < 0 ? t : t.substring(i + 1);
  return '$t/.__$name.md';
}

String _dirContent(String dir, List<_Entry> entries) {
  final t = dir.endsWith('/') ? dir.substring(0, dir.length - 1) : dir;
  final depth = t.split('/').length;
  final hashes = '#' * (depth + 1);
  final buf = StringBuffer();
  buf.writeln('$hashes `$t/`');
  buf.writeln();
  for (final e in entries) {
    buf.writeln(e.text);
    buf.writeln();
  }
  return buf.toString();
}

String _joinChunks(List<_Chunk> chunks) {
  final buf = StringBuffer();
  for (final c in chunks) {
    final lines = List<String>.of(c.lines);
    while (lines.isNotEmpty && lines.last.trim().isEmpty) {
      lines.removeLast();
    }
    for (final line in lines) {
      buf.writeln(line);
    }
    buf.writeln();
  }
  return buf.toString();
}

// ---------------------------------------------------------------------------
// Shared helpers (unchanged from the previous version)
// ---------------------------------------------------------------------------

/// Parses a previous report into its three sections.
({
  Map<String, DateTime> modified,
  Map<String, DateTime> added,
  Set<String> deleted,
})
_parseReport(File file) {
  final modified = <String, DateTime>{};
  final added = <String, DateTime>{};
  final deleted = <String>{};
  if (!file.existsSync()) {
    return (modified: modified, added: added, deleted: deleted);
  }
  final lineRe = RegExp(r'^- (.+?)(?: — (\d{4}-\d{2}-\d{2} \d{2}:\d{2}))?$');
  String? section;
  for (final line in file.readAsLinesSync()) {
    if (line.startsWith('## Modified')) {
      section = 'modified';
    } else if (line.startsWith('## New')) {
      section = 'added';
    } else if (line.startsWith('## Deleted')) {
      section = 'deleted';
    } else if (line.startsWith('## ')) {
      section = null;
    } else if (section != null) {
      final m = lineRe.firstMatch(line);
      if (m == null) continue;
      final path = m.group(1)!.trim();
      final date = m.group(2);
      if (section == 'deleted') {
        deleted.add(path);
      } else if (date != null) {
        final dt = _parseStamp(date);
        if (section == 'modified') {
          modified[path] = dt;
        } else {
          added[path] = dt;
        }
      }
    }
  }
  return (modified: modified, added: added, deleted: deleted);
}

/// Writes the report file.
void _writeReport(
  File file, {
  required Map<String, DateTime> modified,
  required Map<String, DateTime> added,
  required Set<String> deleted,
}) {
  final buf = StringBuffer();
  buf.writeln('# LIBMAP audit');
  buf.writeln();
  buf.writeln('Last run: ${_fmt(DateTime.now())}');
  buf.writeln();

  buf.writeln('## Modified');
  for (final k in modified.keys.toList()..sort()) {
    buf.writeln('- $k — ${_fmt(modified[k]!)}');
  }
  buf.writeln();

  buf.writeln('## New');
  for (final k in added.keys.toList()..sort()) {
    buf.writeln('- $k — ${_fmt(added[k]!)}');
  }
  buf.writeln();

  buf.writeln('## Deleted');
  for (final k in deleted.toList()..sort()) {
    buf.writeln('- $k');
  }

  file.writeAsStringSync(buf.toString());
}

/// Extracts `**[`lib/...`](lib/...)**` entries and their baseline lines.
Map<String, DateTime> _parseBaselines(List<String> lines) {
  final result = <String, DateTime>{};
  // Entry headers carry the MD/-relative form (`../lib/...`) after the
  // documentation move; accept both.
  final entryRe = RegExp(r'^\*\*\[`(?:\.\./)?(lib/[^`]+)`\]');
  final dateRe = RegExp(
    r'^last modified:\s*(\d{4}-\d{2}-\d{2} \d{2}:\d{2})\.?\s*$',
  );
  for (var i = 0; i < lines.length; i++) {
    final m = entryRe.firstMatch(lines[i]);
    if (m == null) continue;
    final path = m.group(1)!;
    for (var j = i + 1; j < lines.length && j < i + 8; j++) {
      final dm = dateRe.firstMatch(lines[j]);
      if (dm != null) {
        result[path] = _parseStamp(dm.group(1)!);
        break;
      }
      if (entryRe.hasMatch(lines[j])) break;
    }
  }
  return result;
}

/// Walks lib/ recursively; dotfiles are skipped as they are not baselined.
Map<String, DateTime> _walkLib(String root) {
  final out = <String, DateTime>{};
  for (final entity in Directory('$root/lib').listSync(recursive: true)) {
    if (entity is! File) continue;
    final name = entity.uri.pathSegments.last;
    if (name.startsWith('.')) continue;
    final rel = entity.path.substring(root.length + 1).replaceAll('\\', '/');
    out[rel] = entity.lastModifiedSync();
  }
  return out;
}

/// Truncates a timestamp to minute precision, matching the baseline format.
DateTime _truncMinute(DateTime dt) =>
    DateTime(dt.year, dt.month, dt.day, dt.hour, dt.minute);

/// Parses `YYYY-MM-DD HH:MM`.
DateTime _parseStamp(String s) {
  final parts = s.split(' ');
  final d = parts[0].split('-').map(int.parse).toList();
  final t = parts[1].split(':').map(int.parse).toList();
  return DateTime(d[0], d[1], d[2], t[0], t[1]);
}

/// Formats `YYYY-MM-DD HH:MM` with zero padding.
String _fmt(DateTime dt) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${dt.year}-${two(dt.month)}-${two(dt.day)} '
      '${two(dt.hour)}:${two(dt.minute)}';
}
