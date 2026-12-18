// tools/audit/links.dart
// Checks relative links and backticked repository paths in the docs.
// Scans README.md, AGENTS.md, and MD/*.md; writes tools/audit/links.md.
// Run from the repository root with no arguments.

import 'dart:io';

void main() {
  final root = Directory.current.path;
  final docs = <File>[];

  // Root documents and the whole MD/ directory are scanned.
  for (final name in ['README.md', 'AGENTS.md']) {
    final f = File('$root/$name');
    if (f.existsSync()) docs.add(f);
  }
  final mdDir = Directory('$root/MD');
  if (mdDir.existsSync()) {
    for (final e in mdDir.listSync()) {
      if (e is File && e.path.endsWith('.md')) docs.add(e);
    }
  }

  final brokenLinks = <String>[];
  final missingPaths = <String>[];

  // Markdown link: [text](target); backticked path in one of the repo roots.
  final linkRe = RegExp(r'\[[^\]]*\]\(([^)]+)\)');
  final codePathRe = RegExp(
    r'`((?:\.\./)?(?:lib|test|tools|assets|MD)/[^`\s]+)`',
  );

  for (final doc in docs) {
    final relDoc = doc.path.substring(root.length + 1).replaceAll('\\', '/');
    final lines = doc.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];

      for (final m in linkRe.allMatches(line)) {
        var target = m.group(1)!.trim();
        if (target.startsWith('http://') ||
            target.startsWith('https://') ||
            target.startsWith('mailto:')) {
          continue;
        }
        if (target.startsWith('#')) continue;
        target = target.split('#').first;
        if (target.isEmpty) continue;
        final resolved = Uri.file(doc.path).resolve(target).toFilePath();
        if (!_exists(resolved)) {
          brokenLinks.add('$relDoc:${i + 1}: $target');
        }
      }

      for (final m in codePathRe.allMatches(line)) {
        final p = m.group(1)!;
        if (p.contains('<') || p.contains('*')) continue;
        final resolved = p.startsWith('../') || p.startsWith('./')
            ? Uri.file(doc.path).resolve(p).toFilePath()
            : '$root/$p';
        if (!_exists(resolved)) {
          missingPaths.add('$relDoc:${i + 1}: $p');
        }
      }
    }
  }

  final out = StringBuffer();
  out.writeln('# Links audit');
  out.writeln();
  out.writeln('Last run: ${_fmt(DateTime.now())}');
  out.writeln();
  out.writeln('## Broken links (${brokenLinks.length})');
  for (final x in brokenLinks) {
    out.writeln('- $x');
  }
  out.writeln();
  out.writeln('## Missing paths (${missingPaths.length})');
  for (final x in missingPaths) {
    out.writeln('- $x');
  }

  final file = File('$root/tools/audit/links.md');
  file.writeAsStringSync(out.toString());
  stdout.writeln(
    'broken links: ${brokenLinks.length}, '
    'missing paths: ${missingPaths.length}',
  );
  stdout.writeln('report: ${file.path}');
}

/// True when the path exists as a file or a directory.
bool _exists(String path) =>
    File(path).existsSync() || Directory(path).existsSync();

/// Formats `YYYY-MM-DD HH:MM` with zero padding.
String _fmt(DateTime dt) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${dt.year}-${two(dt.month)}-${two(dt.day)} '
      '${two(dt.hour)}:${two(dt.minute)}';
}
