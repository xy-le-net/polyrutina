// tools/nightscribe/nightscribe_extractor.dart
// Collects a compact digest of the nightscribe output directory into
// extract.json (machine-readable) and extract.md (human-readable): the
// pipeline result, the smoke report, tree dumps (root summaries and
// deduplicated routine statistics only — no full node trees), the DLO
// document, conflict satellites, journal-copy ZIPs, and the shared
// state. Pure Dart (no Flutter) so it runs under `dart`.
//
// Usage (from the project root):
//   dart tools/nightscribe/nightscribe_extractor.dart [outDir]
//
// The out dir defaults to the `out` field of
// tools/nightscribe/nightscribe_config.json, else
// tools/nightscribe/out.

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;

const String _defaultOut = 'tools/nightscribe/out';
const String _configPath = 'tools/nightscribe/nightscribe_config.json';
const String _statePath = 'tools/nightscribe/nightscribe_state.json';

Future<void> main(List<String> args) async {
  final outDir = _resolveOutDir(args);
  if (!Directory(outDir).existsSync()) {
    stderr.writeln('nightscribe_extractor: out dir not found: $outDir');
    exit(2);
  }
  await runExtractor(Directory(outDir));
}

/// Collects the digest of [outDir] into extract.json and extract.md and
/// prints a short summary. Used by the CLI main and by the smoke harness
/// at the end of a run, so the digest is produced automatically.
Future<void> runExtractor(Directory outDir) async {
  if (!outDir.existsSync()) {
    stderr.writeln('nightscribe_extractor: out dir not found: ${outDir.path}');
    return;
  }
  final outDirPath = outDir.path;

  final out = <String, dynamic>{
    'generated_at': DateTime.now().toUtc().toIso8601String(),
    'out_dir': outDirPath,
  };

  final cfg = _readJson(_configPath);
  if (cfg != null) out['config'] = cfg;
  final state = _readJson(_statePath);
  if (state != null) out['state'] = state;

  final pipeline = _readJson(p.join(outDirPath, 'pipeline_result.json'));
  if (pipeline != null) out['pipeline'] = pipeline;
  final smoke = _readJson(p.join(outDirPath, 'smoke_report.json'));
  if (smoke != null) out['smoke'] = smoke;

  final trees = <String, dynamic>{};
  final satellites = <String, dynamic>{};
  final copies = <String, dynamic>{};
  final stateZips = <String, dynamic>{};
  Map<String, dynamic>? dlo;

  for (final e in Directory(outDirPath).listSync()) {
    if (e is! File) continue;
    final name = p.basename(e.path);
    final size = e.lengthSync();
    if (name == 'dlo.json') {
      final data = _readJson(e.path);
      if (data != null) dlo = data;
    } else if (name.startsWith('tree_') && name.endsWith('.json')) {
      final data = _readJson(e.path);
      if (data != null) trees[name] = _treeSummary(data);
    } else if (name.endsWith('_conflict.zip')) {
      satellites[name] = await _satelliteSummary(e.path, size);
    } else if (name.startsWith('nightscribe_copy_') && name.endsWith('.zip')) {
      copies[name] = await _journalCopySummary(e.path, size);
    } else if (name.startsWith('nightscribe_state_') && name.endsWith('.zip')) {
      stateZips[name] = {'bytes': size};
    }
  }

  out['trees'] = trees;
  if (dlo != null) out['dlo'] = _dloSummary(dlo);
  out['satellites'] = satellites;
  out['journal_copies'] = copies;
  out['state_zips'] = stateZips;

  // Sizes across the whole out tree (recursive).
  final byExt = <String, int>{};
  var total = 0;
  for (final e in Directory(outDirPath).listSync(recursive: true)) {
    if (e is! File) continue;
    final ext = p.extension(e.path).replaceFirst('.', '').toLowerCase();
    final key = ext.isEmpty ? '(none)' : ext;
    final len = e.lengthSync();
    byExt[key] = (byExt[key] ?? 0) + len;
    total += len;
  }
  out['sizes'] = {'total_bytes': total, 'by_ext': byExt};

  final jsonPath = p.join(outDirPath, 'extract.json');
  File(jsonPath).writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(out),
    flush: true,
  );
  final mdPath = p.join(outDirPath, 'extract.md');
  File(mdPath).writeAsStringSync(_renderMarkdown(out), flush: true);

  stdout.writeln('extract: $jsonPath');
  stdout.writeln('extract: $mdPath');
  _printSummary(out);
}

// ---------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------

String _resolveOutDir(List<String> args) {
  for (final a in args) {
    if (a.startsWith('-')) continue;
    return a;
  }
  final cfg = _readJson(_configPath);
  final fromCfg = cfg?['out'];
  if (fromCfg is String && fromCfg.isNotEmpty) return fromCfg;
  return _defaultOut;
}

Map<String, dynamic>? _readJson(String path) {
  try {
    final f = File(path);
    if (!f.existsSync()) return null;
    final raw = f.readAsStringSync();
    final d = jsonDecode(raw);
    return d is Map<String, dynamic> ? d : null;
  } catch (_) {
    return null;
  }
}

String _fmtBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  final kb = bytes / 1024;
  if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
  final mb = kb / 1024;
  if (mb < 1024) return '${mb.toStringAsFixed(1)} MB';
  return '${(mb / 1024).toStringAsFixed(2)} GB';
}

String _pct(num a, num b) {
  if (b == 0) return '—';
  return '${(a * 100 / b).toStringAsFixed(1)} %';
}

Map<String, int> _top(Map<String, int> m, [int n = 10]) {
  final list = m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  return {for (final e in list.take(n)) e.key: e.value};
}

String _fmtTop(Map<dynamic, dynamic>? top) {
  if (top == null || top.isEmpty) return '—';
  return top.entries.map((e) => '«${e.key}»×${e.value}').join(', ');
}

Map<String, dynamic> _treeSummary(Map<String, dynamic> t) {
  final rootsRaw = t['roots'];
  final roots = <Map<String, dynamic>>[];
  final routines = <int, Map<String, dynamic>>{};
  final visitedNodes = <int>{};
  final fieldNames = <String, int>{};
  if (rootsRaw is List) {
    for (final r in rootsRaw) {
      if (r is! Map) continue;
      final rm = Map<String, dynamic>.from(r);
      roots.add(_rootSummary(rm));
      _walkTree(rm, visitedNodes, routines, fieldNames);
    }
  }
  final routineNames = <String, int>{};
  for (final r in routines.values) {
    final nm = r['name'];
    if (nm is String && nm.isNotEmpty) {
      routineNames[nm] = (routineNames[nm] ?? 0) + 1;
    }
  }
  final orphans = t['orphans'];
  final orphanCount = orphans is List ? orphans.length : 0;

  return {
    'meta': t['meta'],
    'config_summary': t['config_summary'],
    'counts': t['counts'],
    'facts': t['facts'],
    'roots': roots,
    'orphans': orphanCount,
    'routines': _routineStats(routines),
    'series': _seriesSummary(t['series']),
    'top_routine_names': _top(routineNames),
    'top_field_names': _top(fieldNames),
  };
}

Map<String, dynamic> _rootSummary(Map<String, dynamic> root) {
  final ids = <int>{};
  final routineIds = <int>{};
  var maxDepth = 0;

  void walk(Map<String, dynamic> n, int depth) {
    final id = (n['id'] as num?)?.toInt();
    if (id != null && !ids.add(id)) return;
    if (depth > maxDepth) maxDepth = depth;
    final rs = n['routines'];
    if (rs is List) {
      for (final r in rs) {
        if (r is Map) {
          final rid = (r['id'] as num?)?.toInt();
          if (rid != null) routineIds.add(rid);
        }
      }
    }
    final ch = n['children_nodes'];
    if (ch is List) {
      for (final c in ch) {
        if (c is Map) walk(Map<String, dynamic>.from(c), depth + 1);
      }
    }
  }

  walk(root, 0);
  return {
    'id': root['id'],
    'name': root['name'],
    'is_root': root['is_root'],
    'parents': (root['parents'] as List?)?.length ?? 0,
    'children': (root['children'] as List?)?.length ?? 0,
    'routines_direct': (root['routines'] as List?)?.length ?? 0,
    'nodes_total': ids.length,
    'routines_total': routineIds.length,
    'max_depth': maxDepth,
  };
}

void _walkTree(
  Map<String, dynamic> node,
  Set<int> visitedNodes,
  Map<int, Map<String, dynamic>> routines,
  Map<String, int> fieldNames,
) {
  final id = (node['id'] as num?)?.toInt();
  if (id != null && !visitedNodes.add(id)) return;
  final name = node['name'];
  if (name is String && name.isNotEmpty) {
    fieldNames[name] = (fieldNames[name] ?? 0) + 1;
  }
  final rs = node['routines'];
  if (rs is List) {
    for (final r in rs) {
      if (r is! Map) continue;
      final rid = (r['id'] as num?)?.toInt();
      if (rid == null) continue;
      routines.putIfAbsent(rid, () => Map<String, dynamic>.from(r));
    }
  }
  final ch = node['children_nodes'];
  if (ch is List) {
    for (final c in ch) {
      if (c is Map) {
        _walkTree(
          Map<String, dynamic>.from(c),
          visitedNodes,
          routines,
          fieldNames,
        );
      }
    }
  }
}

Map<String, dynamic> _routineStats(Map<int, Map<String, dynamic>> routines) {
  var withRepeat = 0;
  var withUntil = 0;
  var withAnswered = 0;
  var withSnooze = 0;
  var emptyNames = 0;
  var completed = 0;
  var scheduled = 0;
  var running = 0;
  var legacyNotice = 0;
  for (final r in routines.values) {
    final rep = (r['repeat_period_sec'] as num?)?.toInt() ?? 0;
    if (rep > 0) withRepeat++;
    if (r['repeat_until'] != null) withUntil++;
    if (r['last_answered_tick'] != null) withAnswered++;
    if (r['snooze_until'] != null) withSnooze++;
    final nm = r['name'];
    if (nm is! String || nm.isEmpty) emptyNames++;
    if (r['completed'] == true) completed++;
    if (r['scheduled_at'] != null) scheduled++;
    if (r['running'] == true) running++;
    if (r.containsKey('notice_set')) legacyNotice++;
  }
  return {
    'total': routines.length,
    'with_repeat': withRepeat,
    'with_until': withUntil,
    'with_answered': withAnswered,
    'with_snooze': withSnooze,
    'empty_names': emptyNames,
    'completed': completed,
    'scheduled': scheduled,
    'running': running,
    'legacy_notice': legacyNotice > 0,
  };
}

Map<String, dynamic> _seriesSummary(dynamic series) {
  if (series is! Map) return const {};
  final out = <String, dynamic>{};
  for (final entry in series.entries) {
    final kind = entry.key.toString();
    final months = entry.value;
    if (months is! List) continue;
    var monthCount = 0;
    var dayCount = 0;
    var totalSec = 0;
    var minDay = 1 << 62;
    var maxDay = 0;
    String? first;
    String? last;
    for (final m in months) {
      if (m is! Map) continue;
      monthCount++;
      final y = m['year'];
      final mo = m['month'];
      final label = '$y-${mo.toString().padLeft(2, '0')}';
      first ??= label;
      last = label;
      final days = m['days'];
      if (days is Map) {
        for (final v in days.values) {
          final sec = (v as num?)?.toInt() ?? 0;
          dayCount++;
          totalSec += sec;
          if (sec < minDay) minDay = sec;
          if (sec > maxDay) maxDay = sec;
        }
      }
    }
    out[kind] = {
      'months': monthCount,
      'days': dayCount,
      'total_sec': totalSec,
      'avg_day_sec': dayCount > 0 ? (totalSec / dayCount).round() : 0,
      'min_day_sec': dayCount > 0 ? minDay : 0,
      'max_day_sec': maxDay,
      'first_month': first,
      'last_month': last,
    };
  }
  return out;
}

Map<String, dynamic> _dloSummary(Map<String, dynamic> dlo) {
  final disputable = (dlo['disputable'] as List?) ?? const [];
  final noop = (dlo['noop'] as List?) ?? const [];
  final conflicts = (dlo['conflicts'] as List?) ?? const [];
  var corrections = 0;
  for (final d in disputable) {
    if (d is Map && d['correction'] == true) corrections++;
  }
  final byRes = <String, int>{};
  for (final c in conflicts) {
    if (c is Map) {
      final r = c['resolution'];
      final key = r is String && r.isNotEmpty ? r : 'unresolved';
      byRes[key] = (byRes[key] ?? 0) + 1;
    }
  }
  return {
    'disputable': disputable.length,
    'disputable_correction': corrections,
    'noop': noop.length,
    'conflicts': conflicts.length,
    'conflicts_by_resolution': byRes,
    'samples': {
      'disputable': disputable.isNotEmpty
          ? _trimSample(disputable.first)
          : null,
      'noop': noop.isNotEmpty ? _trimSample(noop.first) : null,
      'conflict': conflicts.isNotEmpty ? _trimSample(conflicts.first) : null,
    },
  };
}

String _trimSample(dynamic v) {
  Object? cut(Object? x) {
    if (x is String) {
      return x.length > 160 ? '${x.substring(0, 160)}…' : x;
    }
    if (x is Map) {
      final m = <String, dynamic>{};
      for (final e in x.entries) {
        m[e.key.toString()] = cut(e.value);
      }
      return m;
    }
    if (x is List) {
      final lim = x.length > 8 ? 8 : x.length;
      final l = <Object?>[for (var i = 0; i < lim; i++) cut(x[i])];
      if (x.length > lim) l.add('… (${x.length})');
      return l;
    }
    return x;
  }

  return jsonEncode(cut(v));
}

Future<Map<String, dynamic>> _satelliteSummary(String path, int size) async {
  final s = <String, dynamic>{'bytes': size};
  final input = InputFileStream(path);
  try {
    final archive = ZipDecoder().decodeBuffer(input);
    String? eventsText;
    var mediaFiles = 0;
    var files = 0;
    for (final e in archive.files) {
      if (!e.isFile) continue;
      files++;
      if (e.name == 'journal.ndjson') {
        eventsText = utf8.decode(e.content as List<int>);
      }
      if (e.name.startsWith('media/') && e.name != 'media/index.json') {
        mediaFiles++;
      }
    }
    s['files'] = files;
    s['media_files'] = mediaFiles;
    if (eventsText != null) {
      var rows = 0;
      var mutated = 0;
      for (final line in eventsText.split('\n')) {
        if (line.trim().isEmpty) continue;
        rows++;
        if (line.contains('__dirty_conflict')) mutated++;
      }
      s['rows'] = rows;
      s['mutated'] = mutated;
    }
  } finally {
    await input.close();
  }
  return s;
}

Future<Map<String, dynamic>> _journalCopySummary(String path, int size) async {
  final summary = <String, dynamic>{'bytes': size};
  final input = InputFileStream(path);
  try {
    final archive = ZipDecoder().decodeBuffer(input);
    String? eventsText;
    String? mediaIndexText;
    var mediaFiles = 0;
    var files = 0;
    for (final e in archive.files) {
      if (!e.isFile) continue;
      files++;
      if (e.name == 'journal.ndjson') {
        eventsText = utf8.decode(e.content as List<int>);
      } else if (e.name == 'media/index.json') {
        mediaIndexText = utf8.decode(e.content as List<int>);
      } else if (e.name.startsWith('media/')) {
        mediaFiles++;
      }
    }
    summary['files'] = files;
    summary['media_files'] = mediaFiles;
    if (mediaIndexText != null) {
      try {
        final mi = jsonDecode(mediaIndexText);
        if (mi is Map && mi['files'] is List) {
          summary['media_index'] = (mi['files'] as List).length;
        }
      } catch (_) {}
    }
    if (eventsText != null) {
      var rows = 0;
      final byType = <String, int>{};
      var disputable = 0;
      var corrections = 0;
      var nightscribeMarked = 0;
      final resolutions = <String, int>{};
      for (final line in eventsText.split('\n')) {
        if (line.trim().isEmpty) continue;
        rows++;
        Object? d;
        try {
          d = jsonDecode(line);
        } catch (_) {
          continue;
        }
        if (d is! Map<String, dynamic>) continue;
        final type = (d['type'] as num?)?.toInt();
        final tk = '${type ?? '?'}';
        byType[tk] = (byType[tk] ?? 0) + 1;
        final flags = (d['flags'] as num?)?.toInt() ?? 0;
        if (flags & (1 << 5) != 0) disputable++;
        if (flags & (1 << 7) != 0) corrections++;
        if (flags & (1 << 8) != 0) nightscribeMarked++;
        if (type == 7) {
          final body = d['body'];
          if (body is String) {
            try {
              final bd = jsonDecode(body);
              if (bd is Map<String, dynamic>) {
                final r = bd['resolution'];
                if (r is String) {
                  resolutions[r] = (resolutions[r] ?? 0) + 1;
                }
              }
            } catch (_) {}
          }
        }
      }
      summary['rows'] = rows;
      summary['by_type'] = byType;
      summary['disputable'] = disputable;
      summary['corrections'] = corrections;
      summary['nightscribe_marked'] = nightscribeMarked;
      summary['resolutions'] = resolutions;
    }
  } finally {
    await input.close();
  }
  return summary;
}

// ---------------------------------------------------------------------
// Human-readable summary
// ---------------------------------------------------------------------

String _renderMarkdown(Map<String, dynamic> out) {
  final b = StringBuffer();
  b.writeln('# nightscribe — извлечение результатов');
  b.writeln();
  b.writeln('- сформировано: ${out['generated_at']}');
  b.writeln('- каталог: `${out['out_dir']}`');
  final sizes = out['sizes'];
  if (sizes is Map) {
    b.writeln('- объём: ${_fmtBytes(sizes['total_bytes'] as int? ?? 0)}');
  }
  b.writeln();

  final state = out['state'];
  b.writeln('## Состояние');
  if (state is Map) {
    b.writeln('- origin_key: `${state['origin_key']}`');
    b.writeln('- seq (последний израсходованный): ${state['seq']}');
    b.writeln('- generation: ${state['generation']}');
  } else {
    b.writeln('- (нет `nightscribe_state.json`)');
  }
  final cfg = out['config'];
  if (cfg is Map) {
    b.writeln(
      '- конфиг: seed=${cfg['seed']}, k=${cfg['k']}, d=${cfg['d']}, '
      'compactions=${cfg['compactions']}, keep_raw=${cfg['keep_raw']}, '
      'dump_tree=${cfg['dump_tree']}, locale=${cfg['locale']}, '
      'base_time=${cfg['base_time']}',
    );
    b.writeln('- k_days: ${cfg['k_days'] ?? 32} (по умолчанию 32)');
  }
  b.writeln();

  final pipeline = out['pipeline'];
  if (pipeline is Map) {
    b.writeln('## Одиночный проход (pipeline_result.json)');
    b.writeln(
      '- pass: `${pipeline['pass']}`; seq '
      '${pipeline['start_seq']}..${pipeline['end_seq']}',
    );
    b.writeln(
      '- строк: ${pipeline['journal_rows']}, медиа: ${pipeline['journal_media']}',
    );
    b.writeln(
      '- рутин: ${pipeline['state_routines']}, полей: ${pipeline['state_fields']}',
    );
    b.writeln(
      '- действий: ${pipeline['actions_executed']}, блоков: '
      '${pipeline['blocks_succeeded']}/${pipeline['blocks_attempted']} '
      '(отказов ${pipeline['blocks_failed']})',
    );
    b.writeln(
      '- инъекций: отказов ${pipeline['failures']}, '
      'конфликтов ${pipeline['conflicts']}',
    );
    b.writeln('- verified: ${pipeline['verified']}');
    final errs = pipeline['verification_errors'];
    if (errs is List && errs.isNotEmpty) {
      b.writeln('- ошибки верификации:');
      for (final e in errs) {
        b.writeln('  - $e');
      }
    }
    b.writeln(
      '- файлы: state=`${pipeline['state_zip']}`, '
      'copy=`${pipeline['journal_copy']}`, '
      'conflict=`${pipeline['conflict_copy']}`, '
      'dlo=`${pipeline['dlo']}`, tree=`${pipeline['tree_dump']}`',
    );
    b.writeln();
  }

  final smoke = out['smoke'];
  if (smoke is Map) {
    b.writeln('## Смокер (smoke_report.json)');
    b.writeln('- base_time: ${smoke['base_time']}');
    final passes = smoke['passes'];
    if (passes is List) {
      for (final s in passes) {
        if (s is! Map) continue;
        b.writeln('### ${s['pass']}');
        b.writeln(
          '- seq ${s['start_seq']}..${s['end_seq']}; строк ${s['rows']}; '
          'рутин ${s['routines']}; полей ${s['fields']}',
        );
        b.writeln(
          '- действий ${s['actions_executed']}; блоков '
          '${s['blocks_succeeded']}/${s['blocks_attempted']}',
        );
        b.writeln(
          '- инъекций: отказов ${s['failures']}, конфликтов ${s['conflicts']}',
        );
        b.writeln(
          '- DLO: disputable ${s['dlo_disputable']}, noop ${s['dlo_noop']}, '
          'conflicts ${s['dlo_conflicts']}',
        );
        b.writeln('- разрешения: ${s['resolution_counts']}');
        b.writeln('- verified: ${s['verified']}');
        final errs = s['errors'];
        if (errs is List && errs.isNotEmpty) {
          for (final e in errs) {
            b.writeln('  - $e');
          }
        }
        b.writeln('- conflict_copy: ${s['conflict_copy'] ?? '—'}');
        b.writeln('- tree_dump: ${s['tree_dump'] ?? '—'}');
      }
    }
    b.writeln();
  }

  final trees = out['trees'];
  if (trees is Map && trees.isNotEmpty) {
    b.writeln('## Деревья');
    for (final entry in trees.entries) {
      final name = entry.key as String;
      final t = entry.value;
      if (t is! Map) continue;
      b.writeln('### $name');
      final meta = t['meta'];
      if (meta is Map) {
        b.writeln(
          '- pass: ${meta['pass']}; wall: ${meta['wall_seconds']}s; '
          'seq ${meta['seq_start']}..${meta['seq_end']}',
        );
        b.writeln(
          '- base_time: ${meta['base_time_iso']} (${meta['base_time']}); '
          'start: ${meta['start_time_iso']}',
        );
      }
      final cs = t['config_summary'];
      final counts = t['counts'];
      if (cs is Map) {
        b.writeln(
          '- цели: поля ${cs['target_fields']}, ветви ${cs['target_branches']}, '
          'рутины ${cs['target_routines']}, глубина ${cs['target_depth']}',
        );
      }
      if (counts is Map) {
        b.writeln(
          '- поля: всего ${counts['fields_total']}, достижимо '
          '${counts['fields_reachable']}, сирот ${counts['fields_orphan']}, '
          'корней ${counts['roots']}, рёбер ${counts['edges_reachable']}',
        );
        final total = (counts['routines_total'] as num?) ?? 0;
        final open = (counts['routines_open'] as num?) ?? 0;
        final done = (counts['routines_completed'] as num?) ?? 0;
        b.writeln(
          '- рутины: всего $total, открыто $open (${_pct(open, total)}), '
          'завершено $done (${_pct(done, total)}), '
          'назначено ${counts['routines_scheduled']}, '
          'бегущих ${counts['routines_running']}',
        );
        b.writeln(
          '- следы: всего ${counts['traces_total']}, по видам: '
          '${counts['traces_by_kind']}',
        );
        b.writeln(
          '- прочие: others=${counts['others']}, '
          'threads=${counts['threads']}',
        );
        final media = counts['media'];
        if (media is Map) {
          b.writeln('- медиа: $media');
        }
      }
      final facts = t['facts'];
      if (facts is Map) {
        b.writeln('- факты: $facts');
      }
      final roots = t['roots'];
      if (roots is List && roots.isNotEmpty) {
        b.writeln('- корни:');
        for (final r in roots) {
          if (r is! Map) continue;
          b.writeln(
            '  - #${r['id']} «${r['name']}»: детей ${r['children']}, '
            'рутин ${r['routines_direct']}, узлов ${r['nodes_total']}, '
            'глубина ${r['max_depth']}',
          );
        }
      }
      b.writeln('- сирот-узлов: ${t['orphans']}');
      final series = t['series'];
      if (series is Map) {
        for (final se in series.entries) {
          final s = se.value;
          if (s is! Map) continue;
          b.writeln(
            '- серия ${se.key}: месяцев ${s['months']}, дней ${s['days']}, '
            'сумма ${s['total_sec']}с, средн ${s['avg_day_sec']}с, '
            'мин ${s['min_day_sec']}с, макс ${s['max_day_sec']}с, '
            '${s['first_month']}..${s['last_month']}',
          );
        }
      }
      final rs = t['routines'];
      if (rs is Map) {
        b.writeln(
          '- рутины (дедуп): всего ${rs['total']}; с повтором '
          '${rs['with_repeat']}, с until ${rs['with_until']}, '
          'с answered ${rs['with_answered']}, с snooze ${rs['with_snooze']}; '
          'пустых имён ${rs['empty_names']}; завершено ${rs['completed']}, '
          'назначено ${rs['scheduled']}, бегущих ${rs['running']}',
        );
        if (rs['legacy_notice'] == true) {
          b.writeln(
            '- внимание: в дампе ещё присутствуют notice-поля (старый формат)',
          );
        }
      }
      final top = t['top_routine_names'];
      if (top is Map) {
        b.writeln('- топ имён рутин: ${_fmtTop(top)}');
      }
      final topFields = t['top_field_names'];
      if (topFields is Map) {
        b.writeln('- топ имён полей: ${_fmtTop(topFields)}');
      }
      b.writeln();
    }
  }

  final dlo = out['dlo'];
  if (dlo is Map) {
    b.writeln('## DLO (dlo.json)');
    b.writeln(
      '- disputable: ${dlo['disputable']} '
      '(correction: ${dlo['disputable_correction']})',
    );
    b.writeln('- noop: ${dlo['noop']}');
    b.writeln(
      '- conflicts: ${dlo['conflicts']} '
      '(по разрешению: ${dlo['conflicts_by_resolution']})',
    );
    b.writeln('- образцы:');
    final samples = dlo['samples'];
    if (samples is Map) {
      for (final e in samples.entries) {
        if (e.value == null) continue;
        b.writeln('  - ${e.key}: ${e.value}');
      }
    }
    b.writeln();
  }

  final sats = out['satellites'];
  if (sats is Map && sats.isNotEmpty) {
    b.writeln('## Спутники конфликтов');
    for (final e in sats.entries) {
      final s = e.value;
      if (s is! Map) continue;
      b.writeln(
        '- ${e.key}: ${_fmtBytes((s['bytes'] as num?)?.toInt() ?? 0)}, '
        'строк ${s['rows']}, мутированных ${s['mutated']}, '
        'медиа ${s['media_files']}',
      );
    }
    b.writeln();
  }

  final copies = out['journal_copies'];
  if (copies is Map && copies.isNotEmpty) {
    b.writeln('## Копии журнала');
    for (final e in copies.entries) {
      final s = e.value;
      if (s is! Map) continue;
      b.writeln(
        '- ${e.key}: ${_fmtBytes((s['bytes'] as num?)?.toInt() ?? 0)}, '
        'строк ${s['rows']}',
      );
      b.writeln('  - по типам: ${s['by_type']}');
      b.writeln(
        '  - disputable ${s['disputable']}, correction '
        '${s['corrections']}, nightscribe-метка ${s['nightscribe_marked']}',
      );
      b.writeln('  - разрешения: ${s['resolutions']}');
      b.writeln(
        '  - медиа: файлов ${s['media_files']}, в индексе ${s['media_index']}',
      );
    }
    b.writeln();
  }

  b.writeln('## Размеры файлов');
  if (sizes is Map) {
    b.writeln('- всего: ${_fmtBytes(sizes['total_bytes'] as int? ?? 0)}');
    final byExt = sizes['by_ext'];
    if (byExt is Map) {
      final entries = byExt.entries.toList()
        ..sort((a, b) => (b.value as int).compareTo(a.value as int));
      for (final e in entries) {
        b.writeln('- .${e.key}: ${_fmtBytes(e.value as int)}');
      }
    }
  }
  b.writeln();
  return b.toString();
}

void _printSummary(Map<String, dynamic> out) {
  final sizes = out['sizes'];
  final total = (sizes is Map ? sizes['total_bytes'] as int? : null) ?? 0;
  stdout.writeln('out: ${out['out_dir']} (${_fmtBytes(total)})');
  final trees = out['trees'];
  if (trees is Map && trees.isNotEmpty) {
    for (final e in trees.entries) {
      final t = e.value;
      if (t is! Map) continue;
      final counts = t['counts'];
      if (counts is Map) {
        stdout.writeln(
          '  tree ${e.key}: roots=${counts['roots']}, '
          'fields=${counts['fields_total']}, '
          'routines=${counts['routines_total']}, '
          'open=${counts['routines_open']}',
        );
      }
    }
  }
  final dlo = out['dlo'];
  if (dlo is Map) {
    stdout.writeln(
      '  dlo: disputable=${dlo['disputable']}, noop=${dlo['noop']}, '
      'conflicts=${dlo['conflicts']}',
    );
  }
  final sats = out['satellites'];
  if (sats is Map) stdout.writeln('  satellites: ${sats.length}');
  final copies = out['journal_copies'];
  if (copies is Map) stdout.writeln('  journal copies: ${copies.length}');
}
