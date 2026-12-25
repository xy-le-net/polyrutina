// Persists journal entries and dispatches them to registered projections.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:polyrutina/core/data/atomic_json.dart';
import 'package:polyrutina/core/data/journal_repository.dart';
import 'package:polyrutina/core/domain/journal_entry.dart';
import 'package:polyrutina/core/domain/journal_types.dart';

typedef ApplyFn = void Function(JournalEntry entry);
typedef ResetFn = void Function();
typedef ProgressFn = void Function(int lastId);

/// One deferred after-transaction pair: [action] runs on commit, and
/// [onRollback], when given, runs instead when the transaction rolls back.
class _AfterTransaction {
  final Future<void> Function() action;
  final Future<void> Function()? onRollback;

  const _AfterTransaction(this.action, [this.onRollback]);
}

class _LayerReg {
  final List<int> types;
  final ApplyFn apply;
  final ResetFn? reset;
  final ProgressFn? onProgress;
  int lastId;

  _LayerReg({
    required this.types,
    required this.apply,
    this.reset,
    this.onProgress,
    this.lastId = 0,
  });
}

/// Appends journal entries and dispatches them to registered feature
/// projections, tracking each projection's replay cursor.
///
/// Nothing blocks: a projection that throws on an entry gets the row
/// marked `disputable` (the row is skipped from then on, the cursor
/// advances), and an unknown action is recorded as a `noop`. Neither
/// degrades a projection nor stops compaction.
class JournalLayer extends ChangeNotifier {
  final JournalRepository repository;
  JournalLayer(this.repository);

  final Map<String, _LayerReg> _layers = {};
  final Map<String, int> _savedIds = {};
  final Map<String, Map<int, int>> _sourceIds = {};
  final Map<String, Map<String, String>> _sourceMediaPaths = {};
  final Map<String, JournalEntry> _resolvedImportBodies = {};

  // Cached diagnostics from the database; refreshed after changes.
  List<JournalDiagnostic> _diagnostics = const [];

  // Entity ids whose rows are marked disputable; the UI walks ancestors.
  Set<int> _affectedByDisputable = {};

  File? _stateFile;
  Timer? _saveTimer;
  Object? lastPumpError;

  bool _stateDirty = false;
  bool _pumping = false;
  bool _pumpRequested = false;
  int _txDepth = 0;

  // Actions deferred until the outermost journal transaction finishes:
  // e.g. saving a time series after its period_month record is durable.
  // On commit the action runs; on rollback its onRollback runs instead
  // (in reverse order), so in-memory state can be restored exactly.
  final List<_AfterTransaction> _afterTransaction = [];

  // Maintenance queue: reclaimSpace, compaction, clearAll, and reread run
  // exclusively, one at a time, never while a pump or a write transaction
  // is active. New pumps are deferred until maintenance finishes.
  Future<void> _maintenanceTail = Future.value();
  bool _maintenance = false;

  StreamSubscription<int>? _sub;

  Future<void> init() async {
    await repository.initialize();
    _replaceSourceIdMappings(await repository.sourceIdMappings());
    _replaceMediaPathMappings(await repository.mediaPathMappings());
    await _reloadResolutionOverrides();
    await _loadDiagnostics();
    final dir = await getApplicationDocumentsDirectory();
    _stateFile = File(p.join(dir.path, 'journal_layer.json'));
    await _loadState();
  }

  /// Diagnostics (disputable rows and noop records), newest last.
  List<JournalDiagnostic> get diagnostics => List.unmodifiable(_diagnostics);

  int get disputableCount => _diagnostics
      .where((d) => d.kind == JournalDiagnosticKind.disputable)
      .length;

  int get noopCount =>
      _diagnostics.where((d) => d.kind == JournalDiagnosticKind.noop).length;

  /// Entity ids whose rows are marked disputable. The UI marks these
  /// entities and their ancestors with the warning sign.
  Set<int> get affectedByDisputable => Set.unmodifiable(_affectedByDisputable);

  bool isAffectedByDisputable(int entityId) =>
      _affectedByDisputable.contains(entityId);

  void start() {
    _sub ??= repository.watchLastEntryId().listen((lastId) {
      final min = _minCursor;
      if (min != null && lastId > min) _runBackgroundPump();
    });
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _sub?.cancel();
    super.dispose();
  }

  void register({
    required String name,
    required List<int> types,
    required ApplyFn apply,
    ResetFn? reset,
    ProgressFn? onProgress,
    int? initialLastId,
  }) {
    _layers[name] = _LayerReg(
      types: types,
      apply: apply,
      reset: reset,
      onProgress: onProgress,
      lastId: initialLastId ?? _savedIds[name] ?? 0,
    );
  }

  /// Drops the persisted mark for one layer and zeroes its in-memory
  /// lastId, so that the next pump replays the journal from the
  /// beginning for that layer only. Called by a layer whose cache was
  /// discarded (schema bump): otherwise the caught-up mark would
  /// short-circuit pump and leave the layer empty.
  void clearMark(String name) {
    _savedIds.remove(name);
    final l = _layers[name];
    if (l != null) {
      l.lastId = 0;
      l.onProgress?.call(0);
    }
    _stateDirty = true;
    _scheduleSave();
  }

  /// Runs [action] after the outermost journal transaction finishes: on
  /// commit it runs; on rollback [onRollback], when given, runs instead.
  /// Inside a transaction the pair is queued; outside a transaction the
  /// action runs immediately and onRollback is not used.
  void afterTransaction(
    Future<void> Function() action, {
    Future<void> Function()? onRollback,
  }) {
    if (_txDepth > 0) {
      _afterTransaction.add(_AfterTransaction(action, onRollback));
    } else {
      unawaited(action());
    }
  }

  bool get inTransaction => _txDepth > 0;

  Future<T> transaction<T>(Future<T> Function() action) async {
    _txDepth++;
    var committed = false;
    try {
      final result = await repository.transaction(action);
      committed = true;
      return result;
    } catch (_) {
      _replaceSourceIdMappings(await repository.sourceIdMappings());
      _replaceMediaPathMappings(await repository.mediaPathMappings());
      rethrow;
    } finally {
      _txDepth--;
      if (_txDepth == 0) {
        _replaceSourceIdMappings(await repository.sourceIdMappings());
        _replaceMediaPathMappings(await repository.mediaPathMappings());
        await _reloadResolutionOverrides();
        await pump();
        if (committed) {
          await _runAfterTransaction();
        } else {
          await _rollbackAfterTransaction();
        }
      }
    }
  }

  /// Runs and clears the deferred after-transaction actions. A failing
  /// action is logged and does not block the others.
  Future<void> _runAfterTransaction() async {
    if (_afterTransaction.isEmpty) return;
    final actions = List<_AfterTransaction>.of(_afterTransaction);
    _afterTransaction.clear();
    for (final entry in actions) {
      try {
        await entry.action();
      } catch (error, stackTrace) {
        debugPrint('journal: deferred after-transaction action failed: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    }
  }

  /// Runs the rollback halves of the deferred actions in reverse order.
  /// A failing rollback is logged and does not block the others.
  Future<void> _rollbackAfterTransaction() async {
    if (_afterTransaction.isEmpty) return;
    final actions = List<_AfterTransaction>.of(_afterTransaction);
    _afterTransaction.clear();
    for (final entry in actions.reversed) {
      final rollback = entry.onRollback;
      if (rollback == null) continue;
      try {
        await rollback();
      } catch (error, stackTrace) {
        debugPrint(
          'journal: deferred after-transaction rollback failed: $error',
        );
        debugPrintStack(stackTrace: stackTrace);
      }
    }
  }

  /// Runs [action] as an exclusive maintenance operation: it is queued
  /// after any earlier maintenance, waits for an active pump to finish,
  /// and defers new pumps until it completes. Used for reclaimSpace,
  /// compaction, clearAll, and reread.
  Future<T> runMaintenance<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _maintenanceTail = _maintenanceTail.then((_) async {
      _maintenance = true;
      try {
        // Wait for an in-flight pump to finish before starting.
        while (_pumping) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        final result = await action();
        completer.complete(result);
      } catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      } finally {
        _maintenance = false;
        // A pump requested while maintenance ran starts now.
        if (_pumpRequested) {
          _pumpRequested = false;
          unawaited(pump());
        }
      }
    });
    return completer.future;
  }

  bool get inMaintenance => _maintenance;

  Future<JournalImportResult> importEntry(JournalEntry entry) async {
    final result = await repository.insertWithIdentity(entry);
    // A local reinstall (compaction) carries no source id; only foreign
    // imports populate the source-to-local mapping.
    if (result.status != JournalImportStatus.conflict &&
        entry.sourceId != null) {
      final localId = result.existing?.id ?? result.incoming.id;
      _sourceIds.putIfAbsent(entry.originKey, () => {})[entry.sourceId!] =
          localId;
    }
    if (result.status == JournalImportStatus.inserted &&
        entry.type == JournalType.import) {
      await _reloadResolutionOverrides();
    }
    if (result.status == JournalImportStatus.inserted && _txDepth == 0) {
      await pump();
    }
    return result;
  }

  void _replaceSourceIdMappings(Map<String, Map<int, int>> mappings) {
    _sourceIds
      ..clear()
      ..addAll({
        for (final entry in mappings.entries)
          entry.key: Map<int, int>.of(entry.value),
      });
  }

  void _replaceMediaPathMappings(Map<String, Map<String, String>> mappings) {
    _sourceMediaPaths
      ..clear()
      ..addAll({
        for (final entry in mappings.entries)
          entry.key: Map<String, String>.of(entry.value),
      });
  }

  Future<void> saveImportedMediaMapping({
    required String originKey,
    required String sourcePath,
    required String localPath,
  }) async {
    await repository.saveMediaPathMapping(
      originKey: originKey,
      sourcePath: sourcePath,
      localPath: localPath,
    );
    _sourceMediaPaths.putIfAbsent(originKey, () => {})[sourcePath] = localPath;
  }

  /// Removes a media path mapping saved during import; used for rollback
  /// when a journal-copy import fails after media extraction.
  Future<void> deleteImportedMediaMapping({
    required String originKey,
    required String sourcePath,
  }) async {
    await repository.deleteMediaPathMapping(
      originKey: originKey,
      sourcePath: sourcePath,
    );
    final byOrigin = _sourceMediaPaths[originKey];
    if (byOrigin != null) {
      byOrigin.remove(sourcePath);
    }
  }

  String? localMediaPath(String originKey, String sourcePath) =>
      _sourceMediaPaths[originKey]?[sourcePath];

  Future<void> _reloadResolutionOverrides() async {
    final entries = await repository.all();
    _resolvedImportBodies.clear();
    for (final event in entries) {
      if (event.type != JournalType.import) continue;
      final decoded = jsonDecode(event.body);
      if (decoded is! Map<String, dynamic> ||
          !{'choose_new', 'merge'}.contains(decoded['resolution'])) {
        continue;
      }
      final originKey = decoded['origin_key'];
      final seq = decoded['seq'];
      final type = decoded['type'];
      final time = decoded['time'];
      final flags = decoded['flags'];
      final body = decoded['body'];
      final sourceId = decoded['source_id'];
      if (originKey is! String ||
          seq is! int ||
          type is! int ||
          time is! int ||
          flags is! int ||
          body is! String ||
          sourceId is! int) {
        throw const FormatException('Import resolution event is malformed.');
      }
      final key = '$originKey.${seq.toString().padLeft(20, '0')}';
      _resolvedImportBodies[key] = JournalEntry(
        id: event.id,
        originKey: originKey,
        seq: seq,
        sourceId: sourceId,
        time: time,
        flags: flags,
        type: type,
        body: body,
      );
    }
  }

  /// Resolves an import conflict and records the resolution as a journal
  /// entry, including who resolved it when [resolvedBy] is given.
  Future<void> resolveImportConflict(
    int id,
    String resolution, {
    String? mergedBody,
    String? resolvedBy,
  }) async {
    await repository.resolveImportConflict(
      id,
      resolution,
      mergedBody: mergedBody,
      resolvedBy: resolvedBy,
    );
    await _reloadResolutionOverrides();
    await reread();
  }

  int _localSourceId(String originKey, int sourceId) =>
      _sourceIds[originKey]?[sourceId] ?? sourceId;

  JournalEntry _entryForProjection(JournalEntry entry) {
    final resolved = _resolvedImportBodies[entry.key];
    final source = resolved == null
        ? entry
        : JournalEntry(
            id: entry.id,
            originKey: entry.originKey,
            seq: entry.seq,
            sourceId: resolved.sourceId,
            time: resolved.time,
            flags: resolved.flags,
            type: resolved.type,
            body: resolved.body,
          );
    if (source.sourceId == null) return source;
    final decoded = jsonDecode(source.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Journal event body is not an object.');
    }
    final data = Map<String, dynamic>.of(decoded);
    int mapValue(Object? value) => value is num
        ? _localSourceId(source.originKey, value.toInt())
        : value as int;
    List<dynamic> mapList(Object? value) =>
        value is List ? value.map(mapValue).toList() : value as List<dynamic>;

    switch (source.type) {
      case JournalType.routine:
        final routine = data['routine'];
        if (routine is num) {
          data['routine'] = mapValue(routine);
        } else if (routine is Map<String, dynamic>) {
          final mappedRoutine = Map<String, dynamic>.of(routine);
          if (mappedRoutine['id'] is num) {
            mappedRoutine['id'] = mapValue(mappedRoutine['id']);
          }
          if (mappedRoutine['field_parents'] is List) {
            mappedRoutine['field_parents'] = mapList(
              mappedRoutine['field_parents'],
            );
          }
          data['routine'] = mappedRoutine;
        }
        if (data['node'] is num) data['node'] = mapValue(data['node']);
        if (data['field_parents'] is List) {
          data['field_parents'] = mapList(data['field_parents']);
        }
      case JournalType.field:
        for (final key in ['id', 'parent']) {
          if (data[key] is num) data[key] = mapValue(data[key]);
        }
        for (final key in ['parents', 'children']) {
          if (data[key] is List) data[key] = mapList(data[key]);
        }
      case JournalType.trace:
        for (final key in ['target']) {
          if (data[key] is num) data[key] = mapValue(data[key]);
        }
        for (final key in ['parents', 'children', 'field_parents']) {
          if (data[key] is List) data[key] = mapList(data[key]);
        }
        if (data['items'] is List) {
          data['items'] = (data['items'] as List).map((value) {
            if (value is! Map<String, dynamic>) return value;
            final item = Map<String, dynamic>.of(value);
            for (final key in ['parents', 'children']) {
              if (item[key] is List) item[key] = mapList(item[key]);
            }
            return item;
          }).toList();
        }
        if (data['files'] is List) {
          data['files'] = (data['files'] as List).map((value) {
            if (value is! Map<String, dynamic>) return value;
            final file = Map<String, dynamic>.of(value);
            final path = file['path'];
            if (path is String) {
              file['path'] = localMediaPath(source.originKey, path) ?? path;
            }
            return file;
          }).toList();
        }
    }
    return source.copyWith(body: jsonEncode(data));
  }

  /// Reports an unknown journal action from a projection. The row is not
  /// marked; a `noop` diagnostic is recorded for the DLO and Rubka. A
  /// failure of the diagnostic write goes to the application log and
  /// never breaks the pump.
  void reportNoop(JournalEntry entry, String projection, String action) {
    unawaited(_recordNoop(entry, projection, action));
  }

  Future<void> _recordNoop(
    JournalEntry entry,
    String projection,
    String action,
  ) async {
    try {
      await repository.recordDiagnostic(
        entry: entry,
        projection: projection,
        kind: JournalDiagnosticKind.noop,
        stage: 'noop',
        error: 'unknown action: $action',
        action: action,
      );
      await _loadDiagnostics();
      notifyListeners();
    } catch (error) {
      debugPrint('journal: noop diagnostic write failed: $error');
    }
  }

  /// Records a disputed row: marks the journal row `disputable` and
  /// writes a diagnostic. The row is skipped on later pumps; the cursor
  /// advances; nothing blocks. Called from pump on a projection throw.
  Future<void> _markDisputable(
    JournalEntry entry,
    String projection,
    Object error,
  ) async {
    try {
      await repository.markDisputable(entry.id);
      await repository.recordDiagnostic(
        entry: entry,
        projection: projection,
        kind: JournalDiagnosticKind.disputable,
        stage: 'apply',
        error: '$error',
      );
      _affectedByDisputable.addAll(_collectAffected(entry));
      await _loadDiagnostics();
    } catch (e) {
      debugPrint('journal: disputable diagnostic write failed: $e');
    }
  }

  Future<void> _loadDiagnostics() async {
    try {
      _diagnostics = await repository.listDiagnostics();
      final affected = <int>{};
      for (final d in _diagnostics) {
        if (d.kind != JournalDiagnosticKind.disputable) continue;
        affected.addAll(
          _collectAffectedById(d.sourceJournalId, d.type, d.body),
        );
      }
      _affectedByDisputable = affected;
    } catch (error) {
      debugPrint('journal: diagnostics load failed: $error');
    }
  }

  /// Extracts the entity id a journal row concerns, so the UI can mark
  /// the entity and its ancestors. Unreadable bodies yield nothing.
  Set<int> _collectAffected(JournalEntry entry) =>
      _collectAffectedById(entry.id, entry.type, entry.body);

  Set<int> _collectAffectedById(int journalId, int type, String body) {
    try {
      final data = jsonDecode(body);
      if (data is! Map<String, dynamic>) return {};
      switch (type) {
        case JournalType.routine:
          final routine = data['routine'];
          if (routine is num) return {routine.toInt()};
          if (routine is Map<String, dynamic> && routine['id'] is num) {
            return {(routine['id'] as num).toInt()};
          }
          return {journalId};
        case JournalType.field:
          final id = data['id'];
          return {id is num ? id.toInt() : journalId};
        case JournalType.trace:
          final target = data['target'];
          return {target is num ? target.toInt() : journalId};
        default:
          return {};
      }
    } catch (_) {
      return {};
    }
  }

  /// Replays journal entries into every projection. Rows already marked
  /// `disputable` are skipped; a projection throw marks the row and
  /// continues. There is no blocking and no health state. While
  /// maintenance runs, a pump is deferred until it finishes.
  Future<void> pump() async {
    if (_maintenance) {
      _pumpRequested = true;
      return;
    }
    await _pumpCore();
  }

  /// The pump proper; skips the maintenance guard so a re-read inside
  /// maintenance can rebuild projections.
  Future<void> _pumpCore() async {
    if (_pumping) {
      _pumpRequested = true;
      return;
    }
    if (_layers.isEmpty) return;
    _pumping = true;
    try {
      do {
        _pumpRequested = false;
        while (true) {
          final min = _minCursor;
          if (min == null) break;
          final entries = await entriesAfter(min);
          if (entries.isEmpty) break;
          for (final e in entries) {
            for (final entry in _layers.entries) {
              final name = entry.key;
              final l = entry.value;
              if (e.id <= l.lastId) continue;
              if (l.types.contains(e.type)) {
                // Rows already marked disputable are skipped: the row is
                // probably invalid, and re-applying it would fail again.
                if ((e.flags & JournalFlag.disputable) == 0) {
                  try {
                    l.apply(_entryForProjection(e));
                  } catch (error) {
                    await _markDisputable(e, name, error);
                  }
                }
              }
              l.lastId = e.id;
              l.onProgress?.call(e.id);
              _stateDirty = true;
            }
          }
        }
      } while (_pumpRequested);
      lastPumpError = null;
    } catch (error) {
      lastPumpError = error;
      rethrow;
    } finally {
      _pumping = false;
    }
    if (_stateDirty) _scheduleSave();
    notifyListeners();
  }

  Future<void> reread() => runMaintenance(rereadNow);

  /// Runs a re-read without entering the maintenance queue. Used by
  /// compaction, which is already a maintenance operation.
  Future<void> rereadNow() async {
    for (final l in _layers.values) {
      l.reset?.call();
      l.lastId = 0;
      l.onProgress?.call(0);
    }
    _savedIds.clear();
    _stateDirty = true;
    await _saveStateNow();
    await _loadDiagnostics();
    await _pumpCore();
  }

  // Appends a journal entry. The optional [time] overrides the wall-clock
  // timestamp for the new row. When it is given, the row is marked with
  // the nightscribe bit: the time was set explicitly (replay harness,
  // imported history, day rollover) rather than derived from wall clock
  // at write time. Production callers leave [time] null.
  Future<int> log({
    required int type,
    String body = '{}',
    int flags = 0,
    int? time,
  }) async {
    final effectiveFlags = time != null
        ? flags | JournalFlag.nightscribe
        : flags;
    final id = await repository.insert(
      type: type,
      body: body,
      flags: effectiveFlags,
      time: time,
    );
    if (_txDepth == 0) await pump();
    return id;
  }

  Future<List<JournalEntry>> entriesAfter(int fromId, {int? type}) {
    return repository.entriesAfter(fromId, type: type);
  }

  Future<List<JournalEntry>> all() => repository.all();

  Future<void> clearAll() => runMaintenance(clearAllNow);

  /// Runs a full wipe without entering the maintenance queue. Used by
  /// callers that already hold the maintenance slot.
  Future<void> clearAllNow() async {
    await repository.clearAll();
    for (final l in _layers.values) {
      l.reset?.call();
      l.lastId = 0;
      l.onProgress?.call(0);
    }
    _savedIds.clear();
    _stateDirty = true;
    await _saveStateNow();
    await repository.reclaimSpace();
    await _loadDiagnostics();
    notifyListeners();
  }

  Future<void> deleteAnchored() async {
    final n = await repository.deleteAnchored();
    if (n > 0) notifyListeners();
  }

  Future<int> countAnchored() => repository.countAnchored();

  Future<void> markAnchored(int id) => repository.markAnchored(id);

  Future<int> countEntries() => repository.countEntries();

  Future<int> lastEntryId() => repository.lastEntryId();

  Future<void> reclaimSpace() {
    _ensureNotInTransaction();
    return runMaintenance(repository.reclaimSpace);
  }

  /// Runs space reclamation without entering the maintenance queue. Used
  /// by compaction, which is already a maintenance operation.
  Future<void> reclaimSpaceNow() {
    _ensureNotInTransaction();
    return repository.reclaimSpace();
  }

  void _ensureNotInTransaction() {
    // VACUUM cannot run inside a write transaction; fail loudly instead
    // of letting SQLite reject it mid-maintenance.
    if (_txDepth > 0) {
      throw StateError(
        'reclaimSpace cannot run inside a journal transaction.',
      );
    }
  }

  int? get _minCursor {
    if (_layers.isEmpty) return null;
    var m = _layers.values.first.lastId;
    for (final l in _layers.values) {
      if (l.lastId < m) m = l.lastId;
    }
    return m;
  }

  void _runBackgroundPump() {
    unawaited(
      pump().catchError((Object error, StackTrace stackTrace) {
        debugPrint('Journal projection processing failed: $error');
        debugPrintStack(stackTrace: stackTrace);
        notifyListeners();
      }),
    );
  }

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 200), _saveStateNow);
  }

  Future<void> saveNow() async {
    _saveTimer?.cancel();
    _saveTimer = null;
    await _saveStateNow();
  }

  Future<void> _loadState() async {
    if (_stateFile == null || !await _stateFile!.exists()) return;
    try {
      final raw = await _stateFile!.readAsString();
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final layers = data['layers'];
      if (layers is Map) {
        for (final k in layers.keys) {
          final v = layers[k];
          if (v is num) _savedIds[k.toString()] = v.toInt();
        }
      }
    } catch (_) {}
  }

  Future<void> _saveStateNow() async {
    if (_stateFile == null) return;
    final data = {'layers': _layers.map((k, v) => MapEntry(k, v.lastId))};
    await atomicWriteJson(_stateFile!, data);
    _stateDirty = false;
  }
}