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
class JournalLayer extends ChangeNotifier {
  final JournalRepository repository;
  JournalLayer(this.repository);

  final Map<String, _LayerReg> _layers = {};
  final Map<String, int> _savedIds = {};
  final Map<String, JournalProjectionFailure> _projectionFailures = {};
  final Map<String, Map<int, int>> _sourceIds = {};
  final Map<String, Map<String, String>> _sourceMediaPaths = {};
  final Map<String, JournalEntry> _resolvedImportBodies = {};
  final Set<String> _blockedLayers = {};
  final Set<String> _retryingLayers = {};

  File? _stateFile;
  Timer? _saveTimer;
  Object? lastPumpError;

  bool _stateDirty = false;
  bool _healthLoaded = false;
  bool _pumping = false;
  bool _pumpRequested = false;
  int _txDepth = 0;

  StreamSubscription<int>? _sub;

  Future<void> init() async {
    await repository.initialize();
    _replaceSourceIdMappings(await repository.sourceIdMappings());
    _replaceMediaPathMappings(await repository.mediaPathMappings());
    await _reloadResolutionOverrides();
    await _loadProjectionFailures();
    final dir = await getApplicationDocumentsDirectory();
    _stateFile = File(p.join(dir.path, 'journal_layer.json'));
    await _loadState();
  }

  Set<String> get degradedProjections =>
      Set.unmodifiable(_projectionFailures.keys);

  List<JournalProjectionFailure> get projectionFailures =>
      List.unmodifiable(_projectionFailures.values);

  void start() {
    _sub ??= repository.watchLastEntryId().listen((lastId) {
      final minLast = _minimumHealthyCursor;
      if (minLast != null && lastId > minLast) _runBackgroundPump();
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
    final layer = _LayerReg(
      types: types,
      apply: apply,
      reset: reset,
      onProgress: onProgress,
      lastId: initialLastId ?? _savedIds[name] ?? 0,
    );
    _layers[name] = layer;
    _applyFailureBarrier(name, layer);
  }

  // Drops the persisted mark for one layer and zeroes its in-memory
  // lastId, so that the next pump replays the journal from the
  // beginning for that layer only. Called by a layer whose cache was
  // discarded (schema bump): otherwise the caught-up mark would
  // short-circuit pump and leave the layer empty.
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

  Future<T> transaction<T>(Future<T> Function() action) async {
    _txDepth++;
    try {
      return await repository.transaction(action);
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
      }
    }
  }

  Future<JournalImportResult> importEntry(JournalEntry entry) async {
    final result = await repository.insertImported(entry);
    if (result.status != JournalImportStatus.conflict) {
      final localId = result.existing?.id ?? result.incoming.id;
      _sourceIds.putIfAbsent(entry.originKey, () => {})[entry.sourceId!] =
          localId;
    }
    if (result.status == JournalImportStatus.inserted &&
        entry.type == JournalType.importResolution) {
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

  String? localMediaPath(String originKey, String sourcePath) =>
      _sourceMediaPaths[originKey]?[sourcePath];

  Future<void> _reloadResolutionOverrides() async {
    final entries = await repository.all();
    _resolvedImportBodies.clear();
    for (final event in entries) {
      if (event.type != JournalType.importResolution) continue;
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

  Future<void> resolveImportConflict(
    int id,
    String resolution, {
    String? mergedBody,
  }) async {
    await repository.resolveImportConflict(
      id,
      resolution,
      mergedBody: mergedBody,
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
      case JournalType.fieldNode:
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

  Future<void> pump() async {
    if (_pumping) {
      _pumpRequested = true;
      return;
    }
    if (_layers.isEmpty) return;
    _pumping = true;
    try {
      await _loadProjectionFailures();
      do {
        _pumpRequested = false;
        while (true) {
          final minLast = _minimumHealthyCursor;
          if (minLast == null) break;
          final entries = await entriesAfter(minLast);
          if (entries.isEmpty) break;
          for (final e in entries) {
            for (final entry in _layers.entries) {
              final name = entry.key;
              final l = entry.value;
              if (_blockedLayers.contains(name)) continue;
              if (e.id <= l.lastId) continue;
              final failure = _projectionFailures[name];
              if (!_retryingLayers.contains(name) &&
                  failure != null &&
                  e.id >= failure.sourceJournalId) {
                _blockedLayers.add(name);
                continue;
              }
              if (l.types.contains(e.type)) {
                try {
                  l.apply(_entryForProjection(e));
                } catch (error) {
                  try {
                    await repository.recordProjectionFailure(
                      entry: e,
                      projection: name,
                      error: error,
                    );
                  } catch (_) {
                    await _restoreProjectionBefore(name, l, e.id);
                    rethrow;
                  }
                  final failure = JournalProjectionFailure(
                    sourceJournalId: e.id,
                    sourceKey: e.key,
                    projection: name,
                    stage: 'apply',
                    error: '$error',
                    failedAt: DateTime.now().millisecondsSinceEpoch,
                    attempts: 1,
                    disputed: (e.flags & JournalFlag.disputable) != 0,
                  );
                  if (failure.disputed) {
                    // Disputed entries do not block the projection: advance
                    // past the failed row and continue. The failure is
                    // recorded in the database (so the DLO carries it) but
                    // is deliberately not kept in _projectionFailures. If it
                    // were, the pre-check at the top of the loop would block
                    // the projection on the next entry whose id is greater
                    // than or equal to the failed entry's id, and the
                    // projection would never recover without an explicit
                    // retryProjection.
                    _retryingLayers.remove(name);
                    l.lastId = e.id;
                    l.onProgress?.call(e.id);
                    _stateDirty = true;
                    continue;
                  }
                  _projectionFailures[name] = failure;
                  _blockedLayers.add(name);
                  _retryingLayers.remove(name);
                  await _restoreProjectionBefore(name, l, e.id);
                  continue;
                }
              }
              l.lastId = e.id;
              l.onProgress?.call(e.id);
              _stateDirty = true;
            }
          }
        }
        await _completeSuccessfulRetries();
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

  Future<void> reread() async {
    _blockedLayers.clear();
    _retryingLayers.clear();
    for (final l in _layers.values) {
      l.reset?.call();
      l.lastId = 0;
      l.onProgress?.call(0);
    }
    _savedIds.clear();
    _stateDirty = true;
    await _saveStateNow();
    await pump();
  }

  // Appends a journal entry. The optional [time] overrides the wall-clock
  // timestamp for the new row; it is used by replay harnesses that walk a
  // historical cursor. Production callers leave it null and get now().
  Future<int> log({
    required int type,
    String body = '{}',
    int flags = 0,
    int? time,
  }) async {
    final id = await repository.insert(
      type: type,
      body: body,
      flags: flags,
      time: time,
    );
    if (_txDepth == 0) await pump();
    return id;
  }

  Future<List<JournalEntry>> entriesAfter(int fromId, {int? type}) {
    return repository.entriesAfter(fromId, type: type);
  }

  Future<List<JournalEntry>> all() => repository.all();

  Future<void> clearAll() async {
    await repository.clearAll();
    _projectionFailures.clear();
    _blockedLayers.clear();
    _retryingLayers.clear();
    for (final l in _layers.values) {
      l.reset?.call();
      l.lastId = 0;
      l.onProgress?.call(0);
    }
    _savedIds.clear();
    _stateDirty = true;
    await _saveStateNow();
    try {
      await repository.reclaimSpace();
    } catch (_) {}
    notifyListeners();
  }

  Future<void> deleteSynced() async {
    final n = await repository.deleteSynced();
    if (n > 0) notifyListeners();
  }

  Future<int> countSynced() => repository.countSynced();

  Future<void> markSynced(int id) => repository.markSynced(id);

  Future<int> countEntries() => repository.countEntries();

  Future<int> lastEntryId() => repository.lastEntryId();

  Future<void> reclaimSpace() => repository.reclaimSpace();

  Future<void> retryProjection(String name) async {
    final layer = _layers[name];
    if (layer == null) {
      throw ArgumentError.value(name, 'name', 'Unknown journal projection');
    }
    if (!_projectionFailures.containsKey(name)) return;
    if (layer.reset == null) {
      throw StateError('Projection "$name" does not support rebuilding.');
    }
    layer.reset!();
    layer.lastId = 0;
    layer.onProgress?.call(0);
    _blockedLayers.remove(name);
    _retryingLayers.add(name);
    _stateDirty = true;
    await pump();
  }

  int? get _minimumHealthyCursor {
    final cursors = [
      for (final entry in _layers.entries)
        if (!_blockedLayers.contains(entry.key)) entry.value.lastId,
    ];
    if (cursors.isEmpty) return null;
    return cursors.reduce((a, b) => a < b ? a : b);
  }

  Future<void> _loadProjectionFailures() async {
    if (_healthLoaded) return;
    final failures = await repository.unresolvedProjectionFailures();
    for (final failure in failures) {
      if (failure.disputed) continue;
      _projectionFailures.putIfAbsent(failure.projection, () => failure);
    }
    for (final entry in _layers.entries) {
      _applyFailureBarrier(entry.key, entry.value);
    }
    _healthLoaded = true;
  }

  void _applyFailureBarrier(String name, _LayerReg layer) {
    final failure = _projectionFailures[name];
    if (failure == null) return;
    if (layer.lastId >= failure.sourceJournalId) {
      if (layer.reset == null) {
        _blockedLayers.add(name);
        return;
      }
      layer.reset!();
      layer.lastId = 0;
      layer.onProgress?.call(0);
      _stateDirty = true;
    }
  }

  Future<void> _restoreProjectionBefore(
    String name,
    _LayerReg layer,
    int failedJournalId,
  ) async {
    if (layer.reset == null) return;
    layer.reset!();
    layer.lastId = 0;
    layer.onProgress?.call(0);
    final entries = await entriesAfter(0);
    for (final entry in entries) {
      if (entry.id >= failedJournalId) break;
      if (layer.types.contains(entry.type)) {
        try {
          layer.apply(_entryForProjection(entry));
        } catch (error) {
          await repository.recordProjectionFailure(
            entry: entry,
            projection: name,
            error: error,
          );
          _projectionFailures[name] = JournalProjectionFailure(
            sourceJournalId: entry.id,
            sourceKey: entry.key,
            projection: name,
            stage: 'rebuild',
            error: '$error',
            failedAt: DateTime.now().millisecondsSinceEpoch,
            attempts: 1,
          );
          _blockedLayers.add(name);
          _retryingLayers.remove(name);
          return;
        }
      }
      layer.lastId = entry.id;
      layer.onProgress?.call(entry.id);
    }
    _stateDirty = true;
  }

  Future<void> _completeSuccessfulRetries() async {
    if (_retryingLayers.isEmpty) return;
    final latestId = await repository.lastEntryId();
    final completed = [
      for (final name in _retryingLayers)
        if (!_blockedLayers.contains(name) && _layers[name]!.lastId >= latestId)
          name,
    ];
    for (final name in completed) {
      await repository.markProjectionHealthy(name);
      _projectionFailures.remove(name);
      _retryingLayers.remove(name);
    }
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
