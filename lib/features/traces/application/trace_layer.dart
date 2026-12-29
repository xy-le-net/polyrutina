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
///
/// Atomicity rule: a mutating operation builds the changed trace on a
/// copy, writes the journal entry first, and only on success replaces the
/// stored trace with the copy and updates the indexes. If the journal write
/// fails, the stored trace is untouched. Inside a journal transaction the
/// published state is not changed directly; the copy is kept in a
/// copy-on-write draft and the pump publishes it on commit. Listeners are
/// notified only outside transactions.
class TraceLayer extends ChangeNotifier implements TraceAccess {
  TraceLayer(this._repository);

  final TraceRepository _repository;
  @override
  final Map<int, Trace> traces = {};

  // Index: parentId -> "kind:slot" -> minimum trace ID.
  final Map<int, Map<String, int>> _traceIndex = {};
  final Map<int, Set<int>> _fieldTraceIndex = {};

  // Copy-on-write draft active while a journal transaction is open. The
  // published map stays untouched; the draft holds modified traces and
  // newly created ones.
  bool _draftActive = false;
  final Map<int, Trace> _draftTraces = {};
  final Set<int> _draftDeleted = {};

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

  // ---------------------------------------------------------------- draft

  void _ensureDraft(JournalLayer journal) {
    if (_draftActive) return;
    if (!journal.inTransaction) return;
    _draftActive = true;
    _draftTraces.clear();
    _draftDeleted.clear();
    journal.afterTransaction(_commitDraft, onRollback: _dropDraft);
  }

  Future<void> _commitDraft() async {
    _draftActive = false;
    _draftTraces.clear();
    _draftDeleted.clear();
    _scheduleSave();
    notifyListeners();
  }

  Future<void> _dropDraft() async {
    _draftActive = false;
    _draftTraces.clear();
    _draftDeleted.clear();
    notifyListeners();
  }

  /// Published trace by id, bypassing the draft; used by `_applyEntry`.
  Trace? _publishedTrace(int id) => traces[id];

  /// Returns the current view of a trace: the draft copy inside a
  /// transaction, the published trace otherwise.
  Trace? _view(int id) {
    if (_draftActive) {
      final draft = _draftTraces[id];
      if (draft != null) return draft;
    }
    return traces[id];
  }

  /// Marks a trace as deleted in the current view (draft or published).
  void _markDeletedView(JournalLayer journal, int id) {
    if (journal.inTransaction) {
      _draftDeleted.add(id);
      final draft = _draftTraces[id];
      if (draft != null) draft.deleted = true;
    } else {
      traces[id]?.deleted = true;
    }
  }

  void _afterMutation(JournalLayer journal) {
    if (journal.inTransaction) return;
    _scheduleSave();
    notifyListeners();
  }

  // ------------------------------------------------------------- indexes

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

  // ------------------------------------------------------------ projection

  void _applyEntry(JournalEntry e) {
    final data = jsonDecode(e.body) as Map<String, dynamic>;
    final isCorrection = (e.flags & JournalFlag.correction) != 0;
    final target = (data['target'] as num?)?.toInt();
    final id = target ?? e.id;

    if (isCorrection) {
      final existing = _publishedTrace(id);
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

  Trace? find(int id) => _view(id);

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
        // Compare by the stored file path only: under the content-addressed
        // scheme the path basename is the hash name on disk; `f.name` may
        // carry the original archive/source name and would produce false
        // "used" entries.
        if (f.path.isNotEmpty) names.add(p.basename(f.path));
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
      final t = _view(id);
      if (t != null && !t.deleted && t.parents.contains(objectId)) {
        return t;
      }
    }

    // Fallback if index is stale or missing; the draft is searched too,
    // so a trace created earlier in the same transaction is found.
    // `found` is written inside the closure, so it is not promoted to
    // non-null by the analyzer; the current best is read into a local
    // first, which does promote.
    Trace? found;
    void consider(Trace t) {
      if (t.deleted) return;
      if (t.kind != kind) return;
      if (t.slot != slot) return;
      if (!t.parents.contains(objectId)) return;
      final current = found;
      if (current == null || t.id < current.id) found = t;
    }

    for (final t in traces.values) {
      consider(t);
    }
    if (_draftActive) {
      for (final t in _draftTraces.values) {
        consider(t);
      }
    }
    final match = found;
    if (match != null && !_draftActive) {
      _traceIndex.putIfAbsent(objectId, () => {})[key] = match.id;
    }
    return match;
  }

  // ----------------------------------------------------------- operations

  /// Builds the correction body for a trace copy, writes it, and on
  /// success publishes the copy: replaces the stored trace and updates
  /// the indexes. Inside a transaction the copy is kept in the draft.
  Future<void> _writeCorrection(
    JournalLayer journal,
    Trace copy, {
    int? at,
  }) async {
    final body = <String, dynamic>{
      'target': copy.id,
      'kind': copy.kind,
      'slot': copy.slot,
      'text': copy.text,
      'items': copy.items.map((e) => e.toJson()).toList(),
      'parents': copy.parents,
      'children': copy.children,
      'files': copy.files.map((e) => e.toJson()).toList(),
      'field_parents': copy.fieldParents,
      'deleted': copy.deleted,
    };
    await journal.log(
      type: JournalType.trace,
      body: jsonEncode(body),
      flags: JournalFlag.correction,
      time: at,
    );
    if (journal.inTransaction) {
      _ensureDraft(journal);
      _draftTraces[copy.id] = copy;
      if (copy.deleted) _draftDeleted.add(copy.id);
    } else {
      traces[copy.id] = copy;
      _updateIndexForTrace(copy);
    }
  }

  Trace _copyOf(Trace t) => Trace.fromJson(t.id, t.toJson());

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
    // Inside a transaction the new trace lives in the draft; outside it
    // is published by the pump. The operation never writes the published
    // map by hand.
    if (journal.inTransaction) {
      _ensureDraft(journal);
      _draftTraces[id] = t;
    }
    _afterMutation(journal);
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
    // Inside a transaction the new trace lives in the draft; outside it
    // is published by the pump.
    if (journal.inTransaction) {
      _ensureDraft(journal);
      _draftTraces[id] = t;
    }
    _afterMutation(journal);
    return id;
  }

  Future<void> updateText(
    JournalLayer journal,
    int traceId,
    String text, {
    int? at,
  }) async {
    final current = _view(traceId);
    if (current == null) return;
    final copy = _copyOf(current)..text = text;
    await _writeCorrection(journal, copy, at: at);
    _afterMutation(journal);
  }

  @override
  Future<void> updateItems(
    JournalLayer journal,
    int traceId,
    List<TraceItem> items, {
    int? at,
  }) async {
    final current = _view(traceId);
    if (current == null) return;
    final copy = _copyOf(current)..items = items;
    await _writeCorrection(journal, copy, at: at);
    _afterMutation(journal);
  }

  @override
  Future<int> attachFile(
    JournalLayer journal, {
    required int objectId,
    required String slot,
    required TraceFile file,
    int? at,
  }) async {
    final found = findFirstByKindSlot(objectId, TraceKind.text, slot);
    final Trace t;
    if (found != null) {
      t = found;
    } else {
      // No text container at this slot yet: create it here, without
      // reading the projection back. The created trace is constructed
      // directly, written as a create entry, and then corrected with the
      // file; the pump publishes it, so no read-after-write race.
      final body = jsonEncode({
        'kind': TraceKind.text,
        'slot': slot,
        'text': '',
        'items': <dynamic>[],
        'parents': [objectId],
        'children': <dynamic>[],
        'files': <dynamic>[],
        'field_parents': <dynamic>[],
      });
      final id = await journal.log(type: JournalType.trace, body: body, time: at);
      t = Trace(
        id: id,
        slot: slot,
        parents: [objectId],
      );
      if (journal.inTransaction) {
        _ensureDraft(journal);
        _draftTraces[id] = t;
      }
    }
    final copy = _copyOf(t)..files = [...t.files, file];
    await _writeCorrection(journal, copy, at: at);
    _afterMutation(journal);
    return copy.id;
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
          if (!journal.inTransaction) await journal.pump();
          final copiedTrace = _view(copiedId);
          if (copiedTrace == null) {
            throw StateError('Copied trace $copiedId is not projected.');
          }
          final copy = _copyOf(copiedTrace)
            ..files = [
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
          await _writeCorrection(journal, copy, at: at);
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
    _afterMutation(journal);
  }

  Future<void> removeFile(
    JournalLayer journal,
    int traceId,
    int index, {
    int? at,
  }) async {
    final current = _view(traceId);
    if (current == null) return;
    if (index < 0 || index >= current.files.length) return;
    final copy = _copyOf(current);
    copy.files = [...copy.files]..removeAt(index);
    if (copy.kind == TraceKind.text &&
        copy.text.trim().isEmpty &&
        copy.files.isEmpty) {
      await remove(journal, traceId, at: at);
      return;
    }
    await _writeCorrection(journal, copy, at: at);
    _afterMutation(journal);
  }

  Future<void> remove(JournalLayer journal, int traceId, {int? at}) async {
    final current = _view(traceId);
    if (current == null || current.deleted) return;
    final copy = _copyOf(current)..deleted = true;
    await _writeCorrection(journal, copy, at: at);
    _markDeletedView(journal, traceId);
    if (!journal.inTransaction) _rebuildIndices();
    _afterMutation(journal);
  }

  Future<void> attach(
    JournalLayer journal,
    int traceId,
    int objectId, {
    int? at,
  }) async {
    final current = _view(traceId);
    if (current == null) return;
    if (current.parents.contains(objectId)) return;
    final copy = _copyOf(current)..parents = [...current.parents, objectId];
    await _writeCorrection(journal, copy, at: at);
    _afterMutation(journal);
  }

  Future<void> detach(
    JournalLayer journal,
    int traceId,
    int objectId, {
    int? at,
  }) async {
    final current = _view(traceId);
    if (current == null) return;
    final copy = _copyOf(current)
      ..parents = current.parents.where((x) => x != objectId).toList();
    await _writeCorrection(journal, copy, at: at);
    _afterMutation(journal);
  }

  Future<void> attachToField(
    JournalLayer journal,
    int traceId,
    int nodeId, {
    int? at,
  }) async {
    final current = _view(traceId);
    if (current == null) return;
    if (current.fieldParents.contains(nodeId)) return;
    final copy = _copyOf(current)
      ..fieldParents = [...current.fieldParents, nodeId];
    await _writeCorrection(journal, copy, at: at);
    _afterMutation(journal);
  }

  Future<void> detachFromField(
    JournalLayer journal,
    int traceId,
    int nodeId, {
    int? at,
  }) async {
    final current = _view(traceId);
    if (current == null) return;
    final copy = _copyOf(current)
      ..fieldParents = current.fieldParents.where((x) => x != nodeId).toList();
    await _writeCorrection(journal, copy, at: at);
    _afterMutation(journal);
  }

  Future<void> resetAll() async {
    traces.clear();
    _traceIndex.clear();
    _fieldTraceIndex.clear();
    await _saveToFile();
    notifyListeners();
  }
}