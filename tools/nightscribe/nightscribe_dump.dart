// Writes a JSON dump of the field tree, routines, series, and counters
// after a pass. Diagnostic: lets a reader see the whole generated world
// — roots, branches, orphans, routine distribution, series, facts —
// without unpacking the state or journal ZIPs. The dumpTree flag in
// NightscribeConfig gates the call site; when false, the caller must not
// invoke writeTreeDump.
//
// The field tree is walked from every node that has isRoot=true. Nodes
// unreachable from any root are listed separately under "orphans" so
// that detached leftovers become visible instead of silently vanishing.
//
// The dump is a snapshot taken after the plan, compaction, DLO write,
// and export; it reflects whatever state survived into the verify
// phase. It is not compared by the smoke harness (see tree_* entries in
// smoke_report.json only for the path), so structural changes to the
// JSON are safe.

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'nightscribe_actions.dart' show NightscribePlanState;
import 'nightscribe_config.dart';
import 'nightscribe_plan.dart' show NightscribeLayers;

/// Writes the tree dump to [outDir]/tree_<passName>.json and returns
/// its path. [baseTime] is the resolved horizon end in unix seconds
/// (config.baseTime or the deterministic fallback), passed in so the
/// dump's meta section is self-contained.
Future<String> writeTreeDump({
  required String passName,
  required NightscribeLayers layers,
  required NightscribePlanState state,
  required Map<String, List<String>> facts,
  required NightscribeConfig config,
  required Directory outDir,
  required int baseTime,
  required int startSeq,
  required int endSeq,
  required int wallSeconds,
}) async {
  final nodes = layers.fieldLayer.nodes;
  final routines = layers.routineLayer.routines;

  // Reachability: a node is reachable when following parents upwards
  // leads to any isRoot node.
  bool isRootNode(int id) {
    final n = nodes[id];
    return n != null && n.isRoot;
  }

  bool reachable(int id) {
    if (isRootNode(id)) return true;
    final seen = <int>{};
    final stack = <int>[id];
    while (stack.isNotEmpty) {
      final cur = stack.removeLast();
      if (!seen.add(cur)) continue;
      final n = nodes[cur];
      if (n == null) continue;
      for (final pId in n.parents) {
        if (isRootNode(pId)) return true;
        stack.add(pId);
      }
    }
    return false;
  }

  // Routine-by-field index. Routines are created with a `fieldParents`
  // list; the dump groups by every parent field so a routine with more
  // than one field parent appears under each. The brief map reference is
  // shared across all field parents of the same routine — it is never
  // mutated after construction, so sharing is safe.
  final routinesByField = <int, List<Map<String, dynamic>>>{};
  for (final r in routines) {
    final brief = <String, dynamic>{
      'id': r.id,
      'name': r.name,
      'completed': r.completed,
      'scheduled_at': r.scheduledAt,
      'scheduled_iso': r.scheduledAt == null ? null : _iso(r.scheduledAt!),
      'running': r.runningBlock != null,
      'last_block': r.lastBlockKind,
      'flags': r.flags,
      'repeat_period_sec': r.repeatPeriodSec,
      'repeat_until': r.repeatUntil,
      'last_answered_tick': r.lastAnsweredTick,
      'snooze_until': r.snoozeUntil,
    };
    // `fieldParents` is the symmetric accessor of the create call's
    // `fieldParents:` argument. An empty list means the routine
    // belongs to no field.
    for (final fId in r.fieldParents) {
      routinesByField.putIfAbsent(fId, () => []).add(brief);
    }
  }

  // Recursive tree build from a root.
  Map<String, dynamic> nodeJson(int id, int depth) {
    final n = nodes[id];
    if (n == null) return {'id': id, 'missing': true};
    return {
      'id': n.id,
      'name': n.name,
      'is_root': n.isRoot,
      'depth': depth,
      'parents': List<int>.from(n.parents),
      'children': List<int>.from(n.children),
      'routines': routinesByField[id] ?? const [],
      'children_nodes': [
        for (final c in n.children)
          if (nodes.containsKey(c) && reachable(c)) nodeJson(c, depth + 1),
      ],
    };
  }

  final roots = <Map<String, dynamic>>[];
  for (final n in nodes.values) {
    if (n.isRoot) roots.add(nodeJson(n.id, 0));
  }

  final orphans = <Map<String, dynamic>>[];
  for (final n in nodes.values) {
    if (!reachable(n.id)) {
      orphans.add({
        'id': n.id,
        'name': n.name,
        'parents': List<int>.from(n.parents),
        'children': List<int>.from(n.children),
        'is_root': n.isRoot,
      });
    }
  }

  // Counts.
  var reachableNodes = 0;
  var edgeCount = 0;
  for (final n in nodes.values) {
    if (!reachable(n.id)) continue;
    reachableNodes++;
    for (final pId in n.parents) {
      if (reachable(pId)) edgeCount++;
    }
  }
  final orphanNodes = nodes.length - reachableNodes;

  final openRoutines = routines.where((r) => !r.completed).length;
  final completedRoutines = routines.where((r) => r.completed).length;
  final scheduledRoutines = routines.where((r) => r.scheduledAt != null).length;
  final runningRoutines = routines.where((r) => r.runningBlock != null).length;

  final traces = layers.traceLayer.traces.values
      .where((t) => !t.deleted)
      .toList();
  final tracesByKind = <String, int>{};
  for (final t in traces) {
    tracesByKind[t.kind] = (tracesByKind[t.kind] ?? 0) + 1;
  }

  // Series: every kind, every month, every day. The kind names come from
  // applySeriesMonth calls in the plan ('shift', 'bort').
  final seriesJson = <String, dynamic>{};
  for (final entry in layers.operationalLayer.series.entries) {
    final kind = entry.key;
    final s = entry.value;
    final months = <Map<String, dynamic>>[];
    for (final m in s.allMonths(0)) {
      months.add({
        'year': m.year,
        'month': m.month,
        'days': {for (final e in m.days.entries) e.key.toString(): e.value},
      });
    }
    seriesJson[kind] = months;
  }

  // Facts: residual lists (cleared after each report) plus the
  // cumulative totals that never clear.
  final factsJson = <String, dynamic>{
    'portals': List<String>.from(facts['portals'] ?? const []),
    'licenses': List<String>.from(facts['licenses'] ?? const []),
    'apprehensions': List<String>.from(facts['apprehensions'] ?? const []),
    'totals': {
      'portals': state.totalPortals,
      'licenses': state.totalLicenses,
      'apprehensions': state.totalApprehensions,
    },
  };

  final startTime = baseTime - config.timeSpanDays * 86400;
  final payload = <String, dynamic>{
    'meta': {
      'pass': passName,
      'generated_at': DateTime.now().toUtc().toIso8601String(),
      'base_time': baseTime,
      'base_time_iso': _iso(baseTime),
      'start_time': startTime,
      'start_time_iso': _iso(startTime),
      'seq_start': startSeq,
      'seq_end': endSeq,
      'wall_seconds': wallSeconds,
    },
    'config_summary': {
      'seed': config.seed,
      'k': config.k,
      'd': config.d,
      'target_fields': config.targetFields,
      'target_branches': config.targetBranches,
      'target_routines': config.targetRoutines,
      'routine_root_share': config.routineRootShare,
      'checklist_next_step_probability': config.checklistNextStepProbability,
    },
    'counts': {
      'fields_total': nodes.length,
      'fields_reachable': reachableNodes,
      'fields_orphan': orphanNodes,
      'edges_reachable': edgeCount,
      'roots': roots.length,
      'routines_total': routines.length,
      'routines_open': openRoutines,
      'routines_completed': completedRoutines,
      'routines_scheduled': scheduledRoutines,
      'routines_running': runningRoutines,
      'traces_total': traces.length,
      'traces_by_kind': tracesByKind,
      'others': state.others.length,
      'threads': state.threads.length,
      'media': {
        'photo': state.mediaPhotos,
        'audio': state.mediaAudios,
        'video': state.mediaVideos,
        'geo': state.mediaGeos,
        'file': state.mediaFiles,
      },
    },
    'facts': factsJson,
    'roots': roots,
    'orphans': orphans,
    'routines_by_field': {
      for (final e in routinesByField.entries) e.key.toString(): e.value,
    },
    'series': seriesJson,
  };

  await outDir.create(recursive: true);
  final path = p.join(outDir.path, 'tree_$passName.json');
  final file = File(path);
  await file.writeAsString(
    const JsonEncoder.withIndent('  ').convert(payload),
    flush: true,
  );
  return path;
}

String _iso(int unixSec) => DateTime.fromMillisecondsSinceEpoch(
  unixSec * 1000,
  isUtc: true,
).toIso8601String();
