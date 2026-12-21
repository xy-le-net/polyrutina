// Audits MD/LIBRARY_MAP.md against the current lib/ tree.
// The result lives next to this script in `libmap.md`: a cumulative list of
// pending updates (modified with their actual mtime, new, deleted) meant for
// a separate tool that applies them to LIBRARY_MAP.md.
// On each run the previous result is read and merged; new findings are added,
// known findings are updated to the latest date, resolved ones are dropped.
// Run from the repository root with no arguments.

import 'dart:io';

const _reportName = 'libmap.md';

void main() {
  final root = Directory.current.path;
  final scriptDir = File.fromUri(Platform.script).parent.path;
  final reportFile = File('$scriptDir/$_reportName');

  // Accept both the MD/-relative link form and the root-level one.
  final mdPath = '$root/MD/LIBRARY_MAP.md';
  final mapFile = File(mdPath).existsSync()
      ? File(mdPath)
      : File('$root/LIBRARY_MAP.md');
  if (!mapFile.existsSync()) {
    stderr.writeln('LIBRARY_MAP.md not found');
    exitCode = 2;
    return;
  }

  final baselines = _parseBaselines(mapFile.readAsLinesSync());
  final onDisk = _walkLib(root);

  // Current findings: compare the baselines with the actual dates.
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

  // Read the previous result and merge: resolved entries drop, pending ones
  // keep the latest date, new findings are added.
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
  final mergedDeleted = {...currentDeleted};

  _writeReport(
    reportFile,
    modified: mergedModified,
    added: mergedNew,
    deleted: mergedDeleted,
  );

  stdout.writeln(
    'modified: ${mergedModified.length}, '
    'new: ${mergedNew.length}, '
    'deleted: ${mergedDeleted.length}',
  );
  stdout.writeln('report: ${reportFile.path}');
}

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
  buf.writeln('# LIBRARY_MAP audit');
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