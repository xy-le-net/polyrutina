// lib/features/traces/application/trace_layer.dart
// Projects trace events and indexes links used by routine and field views.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import 'package:polyrutina/core/data/journal_layer.dart';
import 'package:polyrutina/core/domain/journal_entry.dart';
import 'package:polyrutina/core/domain/journal_types.dart';
import 'package:polyrutina/features/traces/application/trace_repository.dart';
import 'package:polyrutina/features/traces/application/trace_access.dart';
import 'package:polyrutina/features/traces/domain/trace.dart';

export 'package:polyrutina/features/traces/domain/trace.dart';

/// Maintains trace state and indexes it by object, field, kind, and slot.
class TraceLayer extends ChangeNotifier implements TraceAccess {
  TraceLayer(this._repository);

  final TraceRepository _repository;
  @override
  final Map<int, Trace> traces = {};

  // Index: parentId -> "kind:slot" -> minimum trace ID.
  final Map<int, Map<String, int>> _traceIndex = {};
  final Map<int, Set<int>> _fieldTraceIndex = {};

  Timer? _saveTimer;
  int _lastJournalId = 0;
  JournalLayer? _journal;

  Future<void> init(JournalLayer journal) async {
    _journal = journal;
    final cache = await _repository.load();
    _lastJournalId = cache.needsJournalReplay ? 0 : cache.lastJournalId;
    for (final trace in cache.traces) {
      traces[trace.id] = trace;
    }
    _rebuildIndices();

    journal.register(
      name: 'trace',
      types: [JournalType.trace],
      apply: _applyEntry,
      reset: _resetMemory,
      initialLastId: _lastJournalId,
      onProgress: (id) {
        _lastJournalId = id;
        _scheduleSave();
      },
    );
    if (cache.needsJournalReplay) {
      journal.clearMark('trace');
      await journal.pump();
    }

    notifyListeners();
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    super.dispose();
  }

  void _rebuildIndices() {
    _traceIndex.clear();
    _fieldTraceIndex.clear();
    for (final t in traces.values) {
      if (t.deleted) continue;
      for (final pId in t.parents) {
        final key = '${t.kind}:${t.slot}';
        final existingId = _traceIndex[pId]?[key];
        if (existingId == null || t.id < existingId) {
          _traceIndex.putIfAbsent(pId, () => {})[key] = t.id;
        }
      }
      for (final fieldId in t.fieldParents) {
        _fieldTraceIndex.putIfAbsent(fieldId, () => {}).add(t.id);
      }
    }
  }

  void _updateIndexForTrace(Trace t) {
    if (t.deleted) return;
    for (final pId in t.parents) {
      final key = '${t.kind}:${t.slot}';
      final existingId = _traceIndex[pId]?[key];
      if (existingId == null || t.id < existingId) {
        _traceIndex.putIfAbsent(pId, () => {})[key] = t.id;
      }
    }
    for (final fieldId in t.fieldParents) {
      _fieldTraceIndex.putIfAbsent(fieldId, () => {}).add(t.id);
    }
  }

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 200), _saveToFile);
  }

  Future<void> _saveToFile() async {
    await _repository.save(
      traces: traces.values.toList(),
      lastJournalId: _lastJournalId,
    );
  }

  Future<void> saveNow() async {
    _saveTimer?.cancel();
    _saveTimer = null;
    await _saveToFile();
  }

  void _applyEntry(JournalEntry e) {
    final data = jsonDecode(e.body) as Map<String, dynamic>;
    final isCorrection = (e.flags & JournalFlag.correction) != 0;
    final target = (data['target'] as num?)?.toInt();
    final id = target ?? e.id;

    if (isCorrection) {
      final existing = traces[id];
      if (existing == null) return;
      existing.kind = data['kind'] as String? ?? existing.kind;
      existing.slot = data['slot'] as String? ?? existing.slot;
      existing.text = data['text'] as String? ?? existing.text;
      if (data['items'] is List) {
        existing.items = (data['items'] as List)
            .map((x) => TraceItem.fromJson(x as Map<String, dynamic>))
            .toList();
      }
      if (data['files'] is List) {
        existing.files = (data['files'] as List)
            .map((x) => TraceFile.fromJson(x as Map<String, dynamic>))
            .toList();
      }
      if (data['parents'] is List) {
        existing.parents = (data['parents'] as List)
            .map((x) => (x as num).toInt())
            .toList();
      }
      if (data['children'] is List) {
        existing.children = (data['children'] as List)
            .map((x) => (x as num).toInt())
            .toList();
      }
      if (data['field_parents'] is List) {
        existing.fieldParents = (data['field_parents'] as List)
            .map((x) => (x as num).toInt())
            .toList();
      }
      existing.deleted = data['deleted'] as bool? ?? existing.deleted;
      _rebuildIndices();
      return;
    }

    // Unknown trace actions are recorded as a noop diagnostic and
    // skipped, matching the unified lenient policy of all projections:
    // an action introduced by a later version does not break older
    // projections. The row stays in the journal; the cursor advances.
    final action = data['action'] as String?;
    if (action != null &&
        action != 'create' &&
        action != 'attach_file' &&
        action != 'update_items') {
      _journal?.reportNoop(e, 'trace', action);
      return;
    }

    if (traces.containsKey(e.id)) return;
    final t = Trace.fromJson(e.id, data);
    traces[e.id] = t;
    _updateIndexForTrace(t);
  }

  void _resetMemory() {
    traces.clear();
    _traceIndex.clear();
    _fieldTraceIndex.clear();
    notifyListeners();
  }

  Trace? find(int id) => traces[id];

  List<Trace> attachedTo(int objectId) {
    final out = <Trace>[];
    for (final t in traces.values) {
      if (t.deleted) continue;
      if (t.parents.contains(objectId)) out.add(t);
    }
    out.sort((a, b) => a.id.compareTo(b.id));
    return out;
  }

  List<Trace> attachedToField(int nodeId) {
    final ids = _fieldTraceIndex[nodeId];
    if (ids == null || ids.isEmpty) return [];
    final out = [
      for (final id in ids)
        if (traces[id] case final trace?) trace,
    ];
    out.sort((a, b) => a.id.compareTo(b.id));
    return out;
  }

  int traceCountForField(int nodeId) => _fieldTraceIndex[nodeId]?.length ?? 0;

  Set<String> attachedMediaNames({
    required Set<int> parentIds,
    required Set<int> fieldIds,
  }) {
    final names = <String>{};
    for (final t in traces.values) {
      if (t.deleted) continue;
      final attached =
          t.parents.any(parentIds.contains) ||
          t.fieldParents.any(fieldIds.contains);
      if (!attached) continue;
      for (final f in t.files) {
        if (f.path.isNotEmpty) names.add(p.basename(f.path));
        if (f.name.isNotEmpty) names.add(p.basename(f.name));
      }
    }
    return names;
  }

  Trace? findFirstBySlot(int objectId, String slot) {
    return findFirstByKindSlot(objectId, TraceKind.text, slot) ??
        findFirstByKindSlot(objectId, TraceKind.checklist, slot);
  }

  Trace? findFirstByKindSlot(int objectId, String kind, String slot) {
    final key = '$kind:$slot';
    final id = _traceIndex[objectId]?[key];

    if (id != null) {
      final t = traces[id];
      if (t != null && !t.deleted && t.parents.contains(objectId)) {
        return t;
      }
    }

    // Fallback if index is stale or missing.
    Trace? found;
    for (final t in traces.values) {
      if (t.deleted) continue;
      if (t.kind != kind) continue;
      if (t.slot != slot) continue;
      if (!t.parents.contains(objectId)) continue;
      if (found == null || t.id < found.id) found = t;
    }
    if (found != null) {
      _traceIndex.putIfAbsent(objectId, () => {})[key] = found.id;
    }
    return found;
  }

  @override
  Future<int> createText(
    JournalLayer journal, {
    String slot = '',
    String text = '',
    List<int> parents = const [],
    List<int> fieldParents = const [],
    int? at,
  }) async {
    final body = jsonEncode({
      'kind': TraceKind.text,
      'slot': slot,
      'text': text,
      'items': <dynamic>[],
      'parents': parents,
      'children': <dynamic>[],
      'files': <dynamic>[],
      'field_parents': fieldParents,
    });
    final id = await journal.log(type: JournalType.trace, body: body, time: at);

    final t = Trace(
      id: id,
      slot: slot,
      text: text,
      parents: List<int>.from(parents),
      fieldParents: List<int>.from(fieldParents),
    );
    traces.putIfAbsent(id, () => t);
    _updateIndexForTrace(t);

    _scheduleSave();
    return id;
  }

  @override
  Future<int> createChecklist(
    JournalLayer journal, {
    String slot = '',
    List<String> items = const [],
    List<int> parents = const [],
    List<int> fieldParents = const [],
    int? at,
  }) async {
    final body = jsonEncode({
      'kind': TraceKind.checklist,
      'slot': slot,
      'text': '',
      'items': items.map((s) => {'text': s, 'done': false}).toList(),
      'parents': parents,
      'children': <dynamic>[],
      'files': <dynamic>[],
      'field_parents': fieldParents,
    });
    final id = await journal.log(type: JournalType.trace, body: body, time: at);

    final t = Trace(
      id: id,
      kind: TraceKind.checklist,
      slot: slot,
      items: [for (final s in items) TraceItem(text: s, done: false)],
      parents: List<int>.from(parents),
      fieldParents: List<int>.from(fieldParents),
    );
    traces.putIfAbsent(id, () => t);
    _updateIndexForTrace(t);

    _scheduleSave();
    return id;
  }

  Future<void> _updateBody(
    JournalLayer journal,
    int traceId,
    Trace t, {
    int? at,
  }) async {
    final body = <String, dynamic>{
      'target': traceId,
      'kind': t.kind,
      'slot': t.slot,
      'text': t.text,
      'items': t.items.map((e) => e.toJson()).toList(),
      'parents': t.parents,
      'children': t.children,
      'files': t.files.map((e) => e.toJson()).toList(),
      'field_parents': t.fieldParents,
      'deleted': t.deleted,
    };
    await journal.log(
      type: JournalType.trace,
      body: jsonEncode(body),
      flags: JournalFlag.correction,
      time: at,
    );
    _updateIndexForTrace(t);
    _scheduleSave();
  }

  Future<void> updateText(
    JournalLayer journal,
    int traceId,
    String text, {
    int? at,
  }) async {
    final t = traces[traceId];
    if (t == null) return;
    t.text = text;
    await _updateBody(journal, traceId, t, at: at);
  }

  @override
  Future<void> updateItems(
    JournalLayer journal,
    int traceId,
    List<TraceItem> items, {
    int? at,
  }) async {
    final t = traces[traceId];
    if (t == null) return;
    t.items = items;
    await _updateBody(journal, traceId, t, at: at);
  }

  @override
  Future<int> attachFile(
    JournalLayer journal, {
    required int objectId,
    required String slot,
    required TraceFile file,
    int? at,
  }) async {
    var t = findFirstByKindSlot(objectId, TraceKind.text, slot);
    if (t == null) {
      final id = await createText(
        journal,
        slot: slot,
        text: '',
        parents: [objectId],
        at: at,
      );
      t = traces[id];
    }
    if (t == null) throw StateError('Failed to create text container');
    t.files = [...t.files, file];
    await _updateBody(journal, t.id, t, at: at);
    notifyListeners();
    return t.id;
  }

  Future<void> copyForParent(
    JournalLayer journal, {
    required int sourceId,
    required int targetId,
    required List<String> slots,
    int? at,
  }) async {
    for (final trace in attachedTo(sourceId)) {
      if (!slots.contains(trace.slot)) continue;

      if (trace.kind == TraceKind.text) {
        final copiedId = await createText(
          journal,
          slot: trace.slot,
          text: trace.text,
          parents: [targetId],
          at: at,
        );
        if (trace.files.isNotEmpty) {
          final copiedTrace = traces[copiedId]!;
          copiedTrace.files = [
            for (final file in trace.files)
              TraceFile(
                kind: file.kind,
                path: file.path,
                name: file.name,
                lat: file.lat,
                lon: file.lon,
                acc: file.acc,
              ),
          ];
          await _updateBody(journal, copiedId, copiedTrace, at: at);
        }
      } else if (trace.kind == TraceKind.checklist) {
        await createChecklist(
          journal,
          slot: trace.slot,
          items: trace.items
              .where((item) => item.text.trim().isNotEmpty)
              .map((item) => item.text)
              .toList(),
          parents: [targetId],
          at: at,
        );
      } else {
        await attach(journal, trace.id, targetId, at: at);
      }
    }
  }

  Future<void> removeFile(
    JournalLayer journal,
    int traceId,
    int index, {
    int? at,
  }) async {
    final t = traces[traceId];
    if (t == null) return;
    if (index < 0 || index >= t.files.length) return;
    t.files = [...t.files]..removeAt(index);
    if (t.kind == TraceKind.text && t.text.trim().isEmpty && t.files.isEmpty) {
      await remove(journal, traceId, at: at);
      return;
    }
    await _updateBody(journal, traceId, t, at: at);
    notifyListeners();
  }

  Future<void> remove(JournalLayer journal, int traceId, {int? at}) async {
    final t = traces[traceId];
    if (t == null || t.deleted) return;
    t.deleted = true;
    await _updateBody(journal, traceId, t, at: at);
    _rebuildIndices();
    // Index will fallback and find the next available trace or none.
    notifyListeners();
  }

  Future<void> attach(
    JournalLayer journal,
    int traceId,
    int objectId, {
    int? at,
  }) async {
    final t = traces[traceId];
    if (t == null) return;
    if (t.parents.contains(objectId)) return;
    t.parents = [...t.parents, objectId];
    await _updateBody(journal, traceId, t, at: at);
  }

  Future<void> detach(
    JournalLayer journal,
    int traceId,
    int objectId, {
    int? at,
  }) async {
    final t = traces[traceId];
    if (t == null) return;
    t.parents = t.parents.where((x) => x != objectId).toList();
    await _updateBody(journal, traceId, t, at: at);
  }

  Future<void> attachToField(
    JournalLayer journal,
    int traceId,
    int nodeId, {
    int? at,
  }) async {
    final t = traces[traceId];
    if (t == null) return;
    if (t.fieldParents.contains(nodeId)) return;
    t.fieldParents = [...t.fieldParents, nodeId];
    _fieldTraceIndex.putIfAbsent(nodeId, () => {}).add(traceId);
    await _updateBody(journal, traceId, t, at: at);
    notifyListeners();
  }

  Future<void> detachFromField(
    JournalLayer journal,
    int traceId,
    int nodeId, {
    int? at,
  }) async {
    final t = traces[traceId];
    if (t == null) return;
    t.fieldParents = t.fieldParents.where((x) => x != nodeId).toList();
    final ids = _fieldTraceIndex[nodeId];
    ids?.remove(traceId);
    if (ids != null && ids.isEmpty) _fieldTraceIndex.remove(nodeId);
    await _updateBody(journal, traceId, t, at: at);
    notifyListeners();
  }

  Future<void> resetAll() async {
    traces.clear();
    _traceIndex.clear();
    _fieldTraceIndex.clear();
    await _saveToFile();
    notifyListeners();
  }
}
