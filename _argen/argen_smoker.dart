// Argen smoke harness: session-based generation + two-pass pipeline check.
//
// Usage:
//   ARGEN_SEED=7 ARGEN_K=1 ARGEN_COMPACTIONS=3 flutter test tools/argen_smoker.dart
//
// Shares tools/argen_state.json with argen.dart so that the origin_key and
// monotone seq counter are common to both tools. Each pass (clean, raw,
// dirty) reserves a non-overlapping seq window and writes the updated
// state back.
//
// Session model: sessions run at 2/day over <duration>; each session touches
// 1-3 recent routines (recency-weighted), creates ~perSession routines with
// archetypes (normal/abandoned/scheduled/deleted/running), adds power-law
// traces (70% 0-2, 20% 3-5, 10% 6+), occasionally grows a field.
//
// Three passes (the middle one optional, controlled by ARGEN_KEEP_RAW):
//   clean -> ZIP produced, roundtrip verified.
//   raw   -> separate database and ZIP, no compaction; kept for inspection
//            and re-import, so that the "before" state is never destroyed.
//   dirty -> disputed injections (random type, random slot), DLO produced.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:archive/archive.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'package:polyrutina/core/data/database.dart';
import 'package:polyrutina/core/data/installation_identity_store.dart';
import 'package:polyrutina/core/data/journal_layer.dart';
import 'package:polyrutina/core/data/journal_repository.dart';
import 'package:polyrutina/core/domain/journal_types.dart';
import 'package:polyrutina/features/export_import/application/export_context.dart';
import 'package:polyrutina/features/export_import/application/import_archive_reader.dart';
import 'package:polyrutina/features/export_import/application/import_media_repository.dart';
import 'package:polyrutina/features/export_import/application/import_service.dart';
import 'package:polyrutina/features/fields/application/field_layer.dart';
import 'package:polyrutina/features/fields/data/json_field_repository.dart';
import 'package:polyrutina/features/routines/application/routine_layer.dart';
import 'package:polyrutina/features/routines/data/json_routine_repository.dart';
import 'package:polyrutina/features/settings/application/operational_layer.dart';
import 'package:polyrutina/features/traces/application/trace_layer.dart';
import 'package:polyrutina/features/traces/data/json_trace_repository.dart';
import 'argen.dart';

// ---------------------------------------------------------------------------
// Constants
// ---------------------------------------------------------------------------

const int kDefaultSeed = 7;
const double kDefaultK = 1.0;
const int kDefaultCompactions = 3;
const String kStubBlockKind = 'work';
const int kInjectionCount = 7;
const bool kDefaultKeepRaw = true;

const List<String> kInjectionTypes = [
  'malformed_json',
  'unknown_routine_action',
  'unknown_field_action',
  'unknown_trace_action',
  'wrong_type',
  'dangling_target',
];

// Per-fixture directory override. When set (by _boot), every call to
// getApplicationDocumentsDirectory returns this path, so each fixture
// writes its snapshots to its own gen/ tree and does not collide with
// the others or with the real user documents folder.
String? _documentsDirOverride;

/// Initializes the Flutter binding and substitutes PathProviderPlatform
/// so that getApplicationDocumentsDirectory works on Windows and Linux
/// test runners, where the method-channel implementation has no native
/// counterpart.
void ensureSmokeEnvironment() {
  TestWidgetsFlutterBinding.ensureInitialized();
  PathProviderPlatform.instance = _SmokePathProvider();
}

class _SmokePathProvider extends PathProviderPlatform {
  @override
  Future<String?> getApplicationDocumentsPath() async =>
      _documentsDirOverride ?? Directory.systemTemp.path;

  @override
  Future<String?> getApplicationSupportPath() async =>
      _documentsDirOverride ?? Directory.systemTemp.path;

  @override
  Future<String?> getTemporaryPath() async =>
      _documentsDirOverride ?? Directory.systemTemp.path;

  @override
  Future<String?> getApplicationCachePath() async =>
      _documentsDirOverride ?? Directory.systemTemp.path;

  @override
  Future<String?> getDownloadsPath() async =>
      _documentsDirOverride ?? Directory.systemTemp.path;
}

// ---------------------------------------------------------------------------
// Scaling by k (log-linear across k=1,10,100,1000)
// ---------------------------------------------------------------------------

int _logLerp(double k, int v1, int v10, int v100, int v1000) {
  if (k <= 1) {
    return v1;
  }
  final t = (log(k) / ln10).clamp(0.0, 3.0);
  if (t <= 1) {
    return (v1 + (v10 - v1) * t).round();
  }
  if (t <= 2) {
    return (v10 + (v100 - v10) * (t - 1)).round();
  }
  return (v100 + (v1000 - v100) * (t - 2)).round();
}

class _Cfg {
  final int durationDays;
  final int sessions;
  final int routinesTarget;
  final int roots;
  final int branches;
  final int depthCap;

  factory _Cfg.fromK(double k) {
    final days = _logLerp(k, 7, 30, 90, 365);
    return _Cfg._(
      durationDays: days,
      sessions: days * 2,
      routinesTarget: (15 * k).round().clamp(1, 1 << 20),
      roots: _logLerp(k, 1, 2, 5, 10),
      branches: _logLerp(k, 3, 8, 25, 80),
      depthCap: _logLerp(k, 2, 3, 5, 7).clamp(2, 8),
    );
  }

  const _Cfg._({
    required this.durationDays,
    required this.sessions,
    required this.routinesTarget,
    required this.roots,
    required this.branches,
    required this.depthCap,
  });
}

// ---------------------------------------------------------------------------
// Golden (plan prediction)
// ---------------------------------------------------------------------------

class _Golden {
  int routinesCreated = 0;
  int routinesDeleted = 0;
  int fieldsCreated = 0;
  int tracesCreated = 0;
  int noops = 0;
  final Map<String, int> failuresByProjection = {};
  final Map<String, int> archetypes = {};

  Map<String, Object> toJson() => {
    'routines_created': routinesCreated,
    'routines_deleted': routinesDeleted,
    'fields_created': fieldsCreated,
    'traces_created': tracesCreated,
    'noops': noops,
    'failures_by_projection': failuresByProjection,
    'archetypes': archetypes,
  };
}

// ---------------------------------------------------------------------------
// Session state
// ---------------------------------------------------------------------------

class _Routine {
  final int id;
  final String archetype;
  String state;
  int lastTouched;
  _Routine(this.id, this.archetype, this.state, this.lastTouched);
}

class _Injection {
  final String type;
  final int slot;
  const _Injection(this.type, this.slot);
}

// ---------------------------------------------------------------------------
// Fixture boot
// ---------------------------------------------------------------------------

class _Fixture {
  final ExportContext app;
  final AppDb db;
  const _Fixture(this.app, this.db);
}

class _StubIdentity implements InstallationIdentityStore {
  _StubIdentity(this.key);
  final String key;
  @override
  Future<String> getOrCreateOriginKey() async => key;
  @override
  Future<String> replaceOriginKey() async => key;
}

class _ZipReader implements ImportArchiveReader {
  @override
  Future<List<ImportArchiveEntry>> read(String path) async {
    final archive = ZipDecoder().decodeBytes(await File(path).readAsBytes());
    return [
      for (final f in archive.files)
        ImportArchiveEntry(
          name: f.name,
          isFile: f.isFile,
          content: List<int>.from(f.content as List<int>),
        ),
    ];
  }
}

class _TempMediaRepo implements ImportMediaRepository {
  final Directory dir;
  _TempMediaRepo(this.dir);
  @override
  Future<String> save(String name, List<int> bytes) async {
    final f = File(p.join(dir.path, name));
    await f.writeAsBytes(bytes);
    return f.path;
  }

  @override
  Future<void> delete(String path) async {
    final f = File(path);
    if (await f.exists()) {
      await f.delete();
    }
  }
}

Future<_Fixture> _boot(Directory root, String originKey) async {
  await root.create(recursive: true);
  _documentsDirOverride = root.path;
  final dbFile = File(p.join(root.path, 'polyrutina.sqlite'));
  if (dbFile.existsSync()) {
    dbFile.deleteSync();
  }
  final db = AppDb.forTesting(NativeDatabase(dbFile));
  final repo = DriftJournalRepository(
    db,
    identityStore: _StubIdentity(originKey),
  );
  await repo.initialize();
  final journal = JournalLayer(repo);

  final fieldLayer = FieldLayer(JsonFieldRepository());
  final traceLayer = TraceLayer(JsonTraceRepository());
  final routineLayer = RoutineLayer(
    repository: JsonRoutineRepository(),
    fieldContext: () =>
        (rootId: fieldLayer.rootId, activeFieldId: fieldLayer.activeFieldId),
    copyTraces: (journal, sourceId, targetId, slots) async {
      await traceLayer.copyForParent(
        journal,
        sourceId: sourceId,
        targetId: targetId,
        slots: slots,
      );
    },
  );
  final bort = OperationalLayer();

  await journal.init();
  await traceLayer.init(journal);
  await fieldLayer.init(journal);
  await fieldLayer.createRootIfNeeded(journal, name: 'argen-root');
  await routineLayer.init(journal);

  return _Fixture(
    ExportContext(
      journal: journal,
      routineLayer: routineLayer,
      traceLayer: traceLayer,
      fieldLayer: fieldLayer,
      settings: bort,
    ),
    db,
  );
}

// ---------------------------------------------------------------------------
// Session-based plan
// ---------------------------------------------------------------------------

class _Plan {
  final Random rng;
  final _Cfg cfg;
  final int now;
  final bool withInjections;
  final _Golden golden = _Golden();

  final List<_Routine> routines = [];
  final List<int> fieldNodes = [];
  final Map<int, int> depths = {};
  final List<_Injection> injections = [];

  _Plan({
    required this.rng,
    required this.cfg,
    required this.now,
    required this.withInjections,
  });

  Future<void> run(ExportContext app) async {
    await _seedFields(app);
    if (withInjections) {
      _planInjections();
    }

    final start = now - cfg.durationDays * 86400;
    final gap = (cfg.durationDays * 86400) ~/ cfg.sessions;
    final perSession = (cfg.routinesTarget / cfg.sessions).round().clamp(1, 64);

    for (var i = 0; i < cfg.sessions; i++) {
      final at = start + i * gap + rng.nextInt(gap);

      if (routines.isNotEmpty) {
        final n = 1 + rng.nextInt(3);
        final seen = <int>{};
        for (var t = 0; t < n; t++) {
          final idx = _pickWeighted(at);
          if (idx < 0 || !seen.add(idx)) {
            continue;
          }
          await _touchRoutine(app, routines[idx], at);
        }
      }

      final toCreate = max(1, perSession + rng.nextInt(3) - 1);
      for (var c = 0; c < toCreate; c++) {
        await _createRoutine(app, at);
      }

      if (rng.nextDouble() < 0.15 &&
          fieldNodes.length < cfg.roots + cfg.branches) {
        await _growField(app);
      }

      if (withInjections) {
        await _fireInjections(app, i);
      }
    }

    if (withInjections) {
      await _fireInjections(app, cfg.sessions);
    }
  }

  Future<void> _seedFields(ExportContext app) async {
    final root = app.fieldLayer.rootId!;
    fieldNodes.add(root);
    depths[root] = 0;
    golden.fieldsCreated++;

    for (var i = 1; i < cfg.roots; i++) {
      final id = await app.journal.log(
        type: JournalType.fieldNode,
        body: jsonEncode({
          'action': 'create',
          'name': 'root_$i',
          'is_root': true,
          'parents': <int>[],
        }),
      );
      fieldNodes.add(id);
      depths[id] = 0;
      golden.fieldsCreated++;
    }
    for (var i = 0; i < cfg.branches; i++) {
      await _growField(app);
    }
  }

  Future<void> _growField(ExportContext app) async {
    final candidates = fieldNodes
        .where((id) => (depths[id] ?? 0) < cfg.depthCap)
        .toList();
    if (candidates.isEmpty) {
      return;
    }
    final parent = candidates[rng.nextInt(candidates.length)];
    final id = await app.journal.log(
      type: JournalType.fieldNode,
      body: jsonEncode({
        'action': 'create',
        'name': 'node_${fieldNodes.length}',
        'is_root': false,
        'parents': [parent],
      }),
    );
    fieldNodes.add(id);
    depths[id] = (depths[parent] ?? 0) + 1;
    golden.fieldsCreated++;
  }

  String _pickArchetype() {
    final r = rng.nextDouble();
    if (r < 0.60) {
      return 'normal';
    }
    if (r < 0.80) {
      return 'abandoned';
    }
    if (r < 0.90) {
      return 'scheduled';
    }
    if (r < 0.95) {
      return 'deleted';
    }
    return 'running';
  }

  Future<void> _createRoutine(ExportContext app, int at) async {
    final archetype = _pickArchetype();
    final parent = fieldNodes.isEmpty
        ? null
        : fieldNodes[rng.nextInt(fieldNodes.length)];
    final parents = parent == null ? <int>[] : [parent];

    final id = await app.journal.log(
      type: JournalType.routine,
      body: jsonEncode({
        'action': 'create',
        'field_parents': parents,
        'created_at': at,
        'source_key': 'argen-r-$archetype-$at',
      }),
    );
    golden.routinesCreated++;
    golden.archetypes[archetype] = (golden.archetypes[archetype] ?? 0) + 1;

    await app.journal.log(
      type: JournalType.routine,
      body: jsonEncode({
        'action': 'rename',
        'routine': id,
        'name': '${archetype}_$id',
      }),
    );

    switch (archetype) {
      case 'scheduled':
        // Schedule into the future relative to the harness run, not to
        // the historical session. Otherwise `scheduled` would be judged
        // overdue by the projection.
        final schedAt = now + 86400 * (1 + rng.nextInt(7));
        await app.journal.log(
          type: JournalType.routine,
          body: jsonEncode({
            'action': 'set_schedule',
            'routine': id,
            'at': schedAt,
          }),
        );
        if (rng.nextBool()) {
          await app.journal.log(
            type: JournalType.routine,
            body: jsonEncode({
              'action': 'set_notice',
              'routine': id,
              'seconds': 3600,
            }),
          );
        }
      case 'running':
        await app.journal.log(
          type: JournalType.routine,
          body: jsonEncode({
            'action': 'start_block',
            'routine': id,
            'block': kStubBlockKind,
            'at': at,
          }),
        );
      case 'deleted':
        await app.journal.log(
          type: JournalType.routine,
          body: jsonEncode({'action': 'delete', 'routine': id}),
        );
        golden.routinesDeleted++;
        return;
      default:
    }

    routines.add(
      _Routine(
        id,
        archetype,
        archetype == 'running' ? 'running' : 'active',
        at,
      ),
    );
  }

  int _pickWeighted(int at) {
    if (routines.isEmpty) {
      return -1;
    }
    final w = routines
        .map((r) => exp(-(at - r.lastTouched) / 604800.0))
        .toList();
    final total = w.fold<double>(0, (a, b) => a + b);
    var pick = rng.nextDouble() * total;
    for (var i = 0; i < w.length; i++) {
      pick -= w[i];
      if (pick <= 0) {
        return i;
      }
    }
    return routines.length - 1;
  }

  Future<void> _touchRoutine(ExportContext app, _Routine r, int at) async {
    await app.journal.log(
      type: JournalType.routine,
      body: jsonEncode({
        'action': 'start_block',
        'routine': r.id,
        'block': kStubBlockKind,
        'at': at,
      }),
    );
    r.lastTouched = at;

    final n = _traceCount();
    for (var i = 0; i < n; i++) {
      await _addTrace(app, r.id, at + 1 + i);
    }

    final done = r.archetype != 'abandoned' && rng.nextBool();
    if (done) {
      await app.journal.log(
        type: JournalType.routine,
        body: jsonEncode({
          'action': 'complete',
          'routine': r.id,
          'value': true,
          'at': at,
        }),
      );
      r.state = 'completed';
    } else {
      await app.journal.log(
        type: JournalType.routine,
        body: jsonEncode({
          'action': 'pause_block',
          'routine': r.id,
          'block': kStubBlockKind,
          'at': at + 3600,
        }),
      );
    }
  }

  int _traceCount() {
    final r = rng.nextDouble();
    if (r < 0.70) {
      return rng.nextInt(3);
    }
    if (r < 0.90) {
      return 3 + rng.nextInt(3);
    }
    return 6 + rng.nextInt(6);
  }

  Future<void> _addTrace(ExportContext app, int routineId, int at) async {
    final roll = rng.nextDouble();
    if (roll < 0.60) {
      await app.journal.log(
        type: JournalType.trace,
        body: jsonEncode({
          'kind': 'text',
          'slot': kStubBlockKind,
          'text': 't_${routineId}_$at',
          'items': <int>[],
          'parents': [routineId],
          'children': <int>[],
          'files': <int>[],
          'field_parents': <int>[],
        }),
      );
    } else if (roll < 0.85) {
      final items = List.generate(
        2 + rng.nextInt(3),
        (i) => {'text': 'i_$i', 'done': rng.nextBool()},
      );
      await app.journal.log(
        type: JournalType.trace,
        body: jsonEncode({
          'kind': 'checklist',
          'slot': kStubBlockKind,
          'text': '',
          'items': items,
          'parents': [routineId],
          'children': <int>[],
          'files': <int>[],
          'field_parents': <int>[],
        }),
      );
    } else {
      await app.journal.log(
        type: JournalType.trace,
        body: jsonEncode({
          'kind': 'text',
          'slot': kStubBlockKind,
          'text': '',
          'items': <int>[],
          'parents': [routineId],
          'children': <int>[],
          'files': [
            {
              'kind': 'geo',
              'path': '',
              'name': 'geo_$at',
              'lat': (55.0 + rng.nextDouble()).toDouble(),
              'lon': (48.0 + rng.nextDouble()).toDouble(),
              'acc': 10.0,
            },
          ],
          'field_parents': <int>[],
        }),
      );
    }
    golden.tracesCreated++;
  }

  void _planInjections() {
    for (var i = 0; i < kInjectionCount; i++) {
      final type = kInjectionTypes[rng.nextInt(kInjectionTypes.length)];
      final slot = rng.nextInt(cfg.sessions + 1);
      injections.add(_Injection(type, slot));
    }
  }

  Future<void> _fireInjections(ExportContext app, int slot) async {
    for (final inj in injections.where((i) => i.slot == slot)) {
      await _applyInjection(app, inj);
    }
  }

  Future<void> _applyInjection(ExportContext app, _Injection inj) async {
    const flags = JournalFlag.disputable;
    switch (inj.type) {
      case 'malformed_json':
        await app.journal.log(
          type: JournalType.routine,
          flags: flags,
          body: '{not-json',
        );
        _countFailure('routine');
      case 'unknown_routine_action':
        await app.journal.log(
          type: JournalType.routine,
          flags: flags,
          body: jsonEncode({'action': 'unknown_x', 'routine': 1}),
        );
        _countFailure('routine');
      case 'unknown_field_action':
        await app.journal.log(
          type: JournalType.fieldNode,
          flags: flags,
          body: jsonEncode({'action': 'unknown_x', 'id': 1}),
        );
        _countFailure('field');
      case 'unknown_trace_action':
        // TraceLayer is deliberately lenient about unknown actions
        // (forward-compatibility with later journal formats), so an
        // `unknown_x` action is a no-op and never reaches DLO. Use
        // malformed JSON instead: it fails at jsonDecode in
        // TraceLayer._applyEntry and is reliably recorded.
        await app.journal.log(
          type: JournalType.trace,
          flags: flags,
          body: '{not-json',
        );
        _countFailure('trace');
      case 'wrong_type':
        await app.journal.log(
          type: JournalType.routine,
          flags: flags,
          body: jsonEncode({
            'action': 'rename',
            'routine': 'not_int',
            'name': 1,
          }),
        );
        _countFailure('routine');
      case 'dangling_target':
        await app.journal.log(
          type: JournalType.trace,
          flags: flags | JournalFlag.correction,
          body: jsonEncode({
            'target': 999999,
            'kind': 'text',
            'slot': kStubBlockKind,
            'text': 'noop',
            'items': <int>[],
            'parents': <int>[],
            'children': <int>[],
            'files': <int>[],
            'field_parents': <int>[],
            'deleted': false,
          }),
        );
        golden.noops++;
    }
  }

  void _countFailure(String projection) {
    golden.failuresByProjection[projection] =
        (golden.failuresByProjection[projection] ?? 0) + 1;
  }
}

// ---------------------------------------------------------------------------
// Three-pass smoke
// ---------------------------------------------------------------------------

Future<void> _runArgenSmoke({
  required int seed,
  required double k,
  required String outDirPath,
  required int compactions,
}) async {
  final keepRaw = _readEnvBool('ARGEN_KEEP_RAW') ?? kDefaultKeepRaw;
  var state = loadOrCreateState(GenConfig.parse(const []).coefficientsJson());

  final outDir = Directory(outDirPath);
  await outDir.create(recursive: true);
  final cfg = _Cfg.fromK(k);
  final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;

  // --- Pass 1: clean, ZIP roundtrip --------------------------------------
  {
    final cleanDir = Directory(p.join(outDir.path, 'clean'));
    if (cleanDir.existsSync()) {
      cleanDir.deleteSync(recursive: true);
    }
    final fixture = await _boot(
      Directory(p.join(cleanDir.path, 'gen')),
      state.originKey,
    );
    await fixture.db.customStatement(
      'UPDATE journal_origins SET next_seq = MAX(next_seq, ?) WHERE is_local = 1',
      [state.seq + 1],
    );
    final plan = _Plan(
      rng: Random(seed),
      cfg: cfg,
      now: now,
      withInjections: false,
    );
    await plan.run(fixture.app);
    await fixture.app.journal.saveNow();

    final report = await runArgen(
      app: fixture.app,
      outputDir: cleanDir,
      customStatement: fixture.db.customStatement,
      compactionCount: compactions,
    );

    _check(report.zipPath != null, 'clean pass should produce ZIP');
    _check(report.errors.isEmpty, 'clean errors: ${report.errors}');
    _check(report.compactionIdempotent, 'clean compaction must be idempotent');

    final importDir = Directory(p.join(cleanDir.path, 'import'));
    final fresh = await _boot(importDir, state.originKey);
    final service = ArchiveImportService(
      archiveReader: _ZipReader(),
      mediaRepository: _TempMediaRepo(
        Directory(p.join(importDir.path, 'media'))..createSync(),
      ),
    );
    final result = await service.importArchives(
      app: fresh.app,
      paths: [report.zipPath!],
    );
    _check(result.errors.isEmpty, 'roundtrip errors: ${result.errors}');
    final zipEntries = _zipEntryCount(report.zipPath!);
    _check(
      result.journalRows == zipEntries,
      'roundtrip journalRows ${result.journalRows} != ZIP entries $zipEntries',
    );

    File(p.join(cleanDir.path, 'golden.json')).writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert(plan.golden.toJson()),
    );

    await fresh.db.close();
    final cleanMaxSeq = await fixture.db
        .customSelect('SELECT MAX(seq) AS max_seq FROM journal')
        .getSingle()
        .then((row) => row.read<int?>('max_seq') ?? 0);
    state = state.nextGeneration(state.coefficients, cleanMaxSeq);
    saveState(state);
    await fixture.db.close();
  }

  // --- Pass 1b: raw (uncompacted) generation, separate database ----------
  if (keepRaw) {
    final rawDir = Directory(p.join(outDir.path, 'raw'));
    if (rawDir.existsSync()) {
      rawDir.deleteSync(recursive: true);
    }
    final rawFixture = await _boot(
      Directory(p.join(rawDir.path, 'gen')),
      state.originKey,
    );
    await rawFixture.db.customStatement(
      'UPDATE journal_origins SET next_seq = MAX(next_seq, ?) WHERE is_local = 1',
      [state.seq + 1],
    );
    final rawPlan = _Plan(
      rng: Random(seed),
      cfg: cfg,
      now: now,
      withInjections: false,
    );
    await rawPlan.run(rawFixture.app);
    await rawFixture.app.journal.saveNow();

    final rawReport = await runArgen(
      app: rawFixture.app,
      outputDir: rawDir,
      customStatement: rawFixture.db.customStatement,
      compactionCount: 0,
    );
    _check(rawReport.zipPath != null, 'raw pass should produce ZIP');
    _check(rawReport.errors.isEmpty, 'raw errors: ${rawReport.errors}');
    File(p.join(rawDir.path, 'golden.json')).writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert(rawPlan.golden.toJson()),
    );
    stdout.writeln('raw ZIP: ${rawReport.zipPath}');
    final rawMaxSeq = await rawFixture.db
        .customSelect('SELECT MAX(seq) AS max_seq FROM journal')
        .getSingle()
        .then((row) => row.read<int?>('max_seq') ?? 0);
    state = state.nextGeneration(state.coefficients, rawMaxSeq);
    saveState(state);
    await rawFixture.db.close();
  }

  // --- Pass 2: dirty, DLO ------------------------------------------------
  {
    final dirtyDir = Directory(p.join(outDir.path, 'dirty'));
    if (dirtyDir.existsSync()) {
      dirtyDir.deleteSync(recursive: true);
    }
    final fixture = await _boot(
      Directory(p.join(dirtyDir.path, 'gen')),
      state.originKey,
    );
    await fixture.db.customStatement(
      'UPDATE journal_origins SET next_seq = MAX(next_seq, ?) WHERE is_local = 1',
      [state.seq + 1],
    );
    final plan = _Plan(
      rng: Random(seed),
      cfg: cfg,
      now: now,
      withInjections: true,
    );
    await plan.run(fixture.app);
    await fixture.app.journal.saveNow();

    final report = await runArgen(
      app: fixture.app,
      outputDir: dirtyDir,
      customStatement: fixture.db.customStatement,
      compactionCount: compactions,
    );

    _check(report.dloPath != null, 'dirty pass should produce DLO');
    _check(report.errors.isEmpty, 'dirty errors: ${report.errors}');
    _check(report.compactionIdempotent, 'dirty compaction must be idempotent');
    for (final e in plan.golden.failuresByProjection.entries) {
      _check(
        report.failuresByProjection[e.key] == e.value,
        'DLO ${e.key}: ${report.failuresByProjection[e.key]} != ${e.value}',
      );
    }

    File(p.join(dirtyDir.path, 'golden.json')).writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert(plan.golden.toJson()),
    );

    final dirtyMaxSeq = await fixture.db
        .customSelect('SELECT MAX(seq) AS max_seq FROM journal')
        .getSingle()
        .then((row) => row.read<int?>('max_seq') ?? 0);
    state = state.nextGeneration(state.coefficients, dirtyMaxSeq);
    saveState(state);
    await fixture.db.close();
  }

  stdout.writeln(
    'argen smoke OK (seed=$seed, k=$k, compactions=$compactions, '
    'keepRaw=$keepRaw, origin=${state.originKey}, next_seq=${state.seq + 1})',
  );
}

// ---------------------------------------------------------------------------
// Entry
// ---------------------------------------------------------------------------

Future<void> main() async {
  ensureSmokeEnvironment();
  final seed = _envInt('ARGEN_SEED') ?? kDefaultSeed;
  final k = _envDouble('ARGEN_K') ?? kDefaultK;
  final outDirPath = Platform.environment['ARGEN_OUT'] ?? 'build/argen';
  final compactions = _envInt('ARGEN_COMPACTIONS') ?? kDefaultCompactions;

  test(
    'argen smoke (seed=$seed, k=$k)',
    () => _runArgenSmoke(
      seed: seed,
      k: k,
      outDirPath: outDirPath,
      compactions: compactions,
    ),
    timeout: const Timeout(Duration(minutes: 30)),
  );
}

Future<void> runCli(List<String> args) async {
  ensureSmokeEnvironment();
  final seed = _intArg(args, 'seed') ?? kDefaultSeed;
  final k = _doubleArg(args, 'k') ?? kDefaultK;
  final outDirPath = _strArg(args, 'out') ?? 'build/argen';
  final compactions = _intArg(args, 'compactions') ?? kDefaultCompactions;
  await _runArgenSmoke(
    seed: seed,
    k: k,
    outDirPath: outDirPath,
    compactions: compactions,
  );
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

void _check(bool cond, String msg) {
  if (!cond) {
    fail('argen smoke: $msg');
  }
}

int _zipEntryCount(String zipPath) {
  final archive = ZipDecoder().decodeBytes(File(zipPath).readAsBytesSync());
  for (final f in archive.files) {
    if (f.name == 'journal.ndjson') {
      final content = f.content;
      final bytes = content is List<int> ? content : <int>[];
      final text = utf8.decode(bytes);
      return text.split('\n').where((l) => l.trim().isNotEmpty).length;
    }
  }
  throw StateError('journal.ndjson missing from $zipPath');
}

int? _envInt(String name) => int.tryParse(Platform.environment[name] ?? '');
double? _envDouble(String name) =>
    double.tryParse(Platform.environment[name] ?? '');

bool? _readEnvBool(String name) {
  final v = Platform.environment[name]?.toLowerCase().trim();
  if (v == null || v.isEmpty) {
    return null;
  }
  if (v == '1' || v == 'true' || v == 'yes') {
    return true;
  }
  if (v == '0' || v == 'false' || v == 'no') {
    return false;
  }
  return null;
}

int? _intArg(List<String> a, String n) {
  final i = a.indexOf('--$n');
  return i >= 0 && i + 1 < a.length ? int.tryParse(a[i + 1]) : null;
}

double? _doubleArg(List<String> a, String n) {
  final i = a.indexOf('--$n');
  return i >= 0 && i + 1 < a.length ? double.tryParse(a[i + 1]) : null;
}

String? _strArg(List<String> a, String n) {
  final i = a.indexOf('--$n');
  return i >= 0 && i + 1 < a.length ? a[i + 1] : null;
}
