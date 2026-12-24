# `lib/` source map

Generated: — (manual; `MD/libmap/` migration pending). This guide describes
each current file under `lib/`: its purpose, then its role, main types, and
key members. It is a navigation aid, not a substitute for reading
implementation and tests. When adding, removing, or moving source files,
update the relevant section.

Every entry carries a `last modified` baseline — the file's working-tree mtime
recorded at review. A change-tracking run compares these baselines against
current mtimes; `tools/audit/libmap.dart` parses these baselines, walks `lib/`,
and accumulates the pending updates (modified with their actual mtime, new,
deleted) in `tools/audit/libmap.md`. The plan is to make `MD/libmap/` the
source of truth and generate this file.

## At a glance

| Path | Role |
| --- | --- |
| [`../lib/main.dart`](../lib/main.dart) | Application composition, startup, root navigation, and platform-facing app actions. |
| [`../lib/core/`](../lib/core) | Infrastructure used across features: journal/database, shared providers, ticker, localization, and notifications. |
| [`../lib/features/`](../lib/features) | Product capabilities organized by feature and layer. |
| [`../lib/shared/`](../lib/shared) | Reusable application helpers and UI components that are not owned by one feature. |
| [`../lib/.gitignore`](../lib/.gitignore) | Ignore rules for files created under `lib/`. |

Developer tooling under `tools/` is described in
[`../tools/TOOLS.md`](../tools/TOOLS.md), not in this map; the test-data
generator in
[`../tools/nightscribe/NIGHTSCRIBE.md`](../tools/nightscribe/NIGHTSCRIBE.md).
Most feature directories use `domain/` for models and rules, `application/`
for feature operations/state/ports, `data/` for persistence or integration
adapters, and `presentation/` for screens and widgets. A feature may omit
layers it does not need; for example, `days` currently has presentation code
that reads other features' application state.

## App entry point

**[`../lib/main.dart`](../lib/main.dart)** — Starts Flutter and Riverpod, initializes core and feature layers, handles the three root tabs, routes into routine cards, and coordinates notifications and incoming archives.

last modified: 2026-12-22 14:27.

Application composition and root shell.

- `PolyRutinaApp` — root widget. `_init()` boots layers in dependency order:
  journal → operational layer → trace → field (creates the root field) →
  routine (runs `migrateFieldParents`) → attaches the operational layer to the
  journal, starts the journal pump. On failure shows a visible error screen.
- Owns lifecycle: on pause saves all layers and pauses the ticker; on resume
  restores the ticker, system brightness, and pending notification actions.
- Routes root tabs (routines / days / rubka), pushes `RoutineCard` onto a nested
  navigator, and wires back/Escape/right-click to the same back handler. The
  root button is a plain `Pult` (`Icons.dashboard`) — `RootPult` was removed;
  its `selected` state follows the open tab sheet (`_tabsSheetOpen`);
  `_openTabsSheet` passes the navigator overlay state to `showPultSheet`, and
  closing goes through `closePultSheet`.
- Applies theme from the operational layer via a palette signature
  (`_computeBortSignature`), reloads `I18n` on language change; handedness is
  applied to control clusters only, not by a global `Directionality` flip.
- Listens to the `polyrutina/incoming_archives` EventChannel (Android share
  target) and routes paths to `incomingArchivePathsProvider`.
- `_waitingScreen` shows icon and a random localized slogan during startup;
  the alpha label at the bottom is built from `PackageInfo` (`draft x.y.z(build)`)
  with `TextDecoration.none`.
- `_OverdueSchedulerImpl` — implements `OverdueScheduler` over
  `NotificationService`; serializes notification updates through a future tail;
  passes ack/snooze labels; body reads «срочно: дата» and «пропущено: N.» when
  more than one tick was missed.
- `_applyShadeAction` handles `ack_tick`, `snooze_15`, `snooze_60`, and the
  stop actions; `_handleBack`/`_handleEscape` close the pult sheet first and
  signal `calendarTodayTickProvider` on the calendar tab.
- `_AlwaysScrollbarBehavior` no longer draws global scrollbars (artifacts in
  input fields removed).
- Boot ends by selecting the root tab: Rubka on the first launch
  (`OperationalLayer.wasFirstLaunch`), the calendar on later launches.

## `core/`

### `core/application/`

**[`../lib/core/application/notification_service.dart`](../lib/core/application/notification_service.dart)** — Platform notification initialization, scheduling, and notification action/payload access.

last modified: 2026-12-22 18:43.

Static bridge to platform notifications (`flutter_local_notifications` on
Android, `win_toast` on Windows). Two channels: silent `ongoing` (running
routine/shift) and audible `overdue`. Key members: `init()`, `enabled` (the
gate; when disabled `cancelAll()`, the OS permission is not revoked; `cancel*`
not gated), `showOverdue`/`scheduleOverdueNotice`/`cancelOverdueNotice`
(per-routine, ID range `200000+`, with ack/snooze labels), ongoing
routine/shift notifications, `payloadNotifier`, `consumePendingAction()`,
`cancelShift`/`cancelRoutine`. Overdue actions: `actionAck`, `actionSnooze15`,
`actionSnooze60`. Windows uses timers and signature dedup because toasts are
not persistent.

**[`../lib/core/application/providers.dart`](../lib/core/application/providers.dart)** — App-wide providers for the database, journal repository/layer, and ticker; also `dataRefreshTickProvider` with `bumpDataRefresh`.

last modified: 2026-12-08 21:21.

Core Riverpod providers: `appDbProvider` (Drift `AppDb`),
`journalRepositoryProvider` (`DriftJournalRepository`),
`journalLayerProvider` (`JournalLayer`), `tickerProvider` (`AppTicker`).

**[`../lib/core/application/ticker.dart`](../lib/core/application/ticker.dart)** — Shared periodic tick source for time-dependent UI and operational state.

last modified: 2026-12-02 17:15.

`AppTicker extends ChangeNotifier` — a single periodic timer whose ticks notify
listeners; `pause()`/`resume()` follow app lifecycle. Drives shift/timer
accounting in the operational layer.

### `core/data/`

**[`../lib/core/data/atomic_json.dart`](../lib/core/data/atomic_json.dart)** — Writes JSON through an atomic replacement so snapshots are not left half-written.

last modified: 2026-12-03 20:42.

`atomicWriteJson(File, Map)` — writes JSON via a temp file plus rename, so a
crash never leaves a half-written snapshot. Serializes concurrent writers per
target file through a per-path future tail.

**[`../lib/core/data/database.dart`](../lib/core/data/database.dart)** — Drift schema and database setup for the SQLite journal.

last modified: 2026-12-22 17:34.

Drift schema (`schemaVersion` 7): tables `Journal` (append-only entries with
immutable `originKey` + zero-padded `seq` identity, `type`, `body`, `flags`,
optional `sourceId`), `JournalOrigins` (local origin registry),
`JournalDeadLetters` (repurposed diagnostics: `kind` default `'disputable'`,
nullable `action`, source key and flags, projection, stage, error, failed-at,
attempts), `JournalImportConflicts` (with optional `resolvedAt` and
self-sufficient `existing_*` columns), `JournalMediaMappings` (source media
path → local path per origin). `JournalProjectionHealth` is dropped.
Pre-release database compatibility is dropped: on `onUpgrade` from an old
schema a `StateError` is thrown with advice to recreate the database;
`onCreate` creates the v7 schema from scratch. `AppDb` opens SQLite lazily,
creates type and identity indexes. `database.g.dart` is the generated
companion, not edited by hand.

**[`../lib/core/data/database.g.dart`](../lib/core/data/database.g.dart)** — Generated Drift database code; regenerate from `database.dart`, do not edit by hand.

last modified: 2026-12-18 22:11.

Generated by Drift from `database.dart` (`schemaVersion` 7): the `_$AppDb`
base class, the table classes (`Journal`, `JournalOrigins`,
`JournalDeadLetters`, `JournalImportConflicts`, `JournalMediaMappings`), their
row and companion classes, and the queries used by the repository.

**[`../lib/core/data/installation_identity_store.dart`](../lib/core/data/installation_identity_store.dart)** — Platform channel port for protected journal-origin UUID storage on Android and Windows.

last modified: 2026-12-08 21:21.

`InstallationIdentityStore` interface — `getOrCreateOriginKey()`,
`replaceOriginKey()` for the durable local origin.
`MethodChannelInstallationIdentityStore` bridges to platform storage: Android
Keystore, Windows Credential Manager.

**[`../lib/core/data/journal_layer.dart`](../lib/core/data/journal_layer.dart)** — Appends journal entries, dispatches them to registered projections, and coordinates cursors, diagnostics, and transaction-time pumping.

last modified: 2026-12-17 21:54.

`JournalLayer extends ChangeNotifier` — the journal pump and projection
registry. `log()` allocates `seq` in one transaction and appends; a passed
`time` also sets `JournalFlag.nightscribe`. `pump()` delivers new entries to
registered projections (`register()` binds a projection name to a type set and
an apply callback) and tracks a per-projection cursor; inside transactions the
pump defers until the outer transaction completes; rows already marked
`disputable` are skipped. Nothing blocks: no degraded state and no
`retryProjection`. Projection failure: `_markDisputable` sets the row bit and
records a `disputable` diagnostic; an unrecognized action calls `reportNoop`
(synchronous, `unawaited`) and records a `noop` diagnostic; a diagnostic write
failure goes to `debugPrint` and does not break the pump. Diagnostic access:
`diagnostics`, `disputableCount`, `noopCount`, `affectedByDisputable`,
`isAffectedByDisputable` (entities parsed from `disputable` bodies by type —
routine, field node, trace; an unreadable body contributes nothing). Import
support: `importEntry()` (tolerates a null source id for re-inserting local
disputed rows during compaction), source-id and media-path remapping,
`resolveImportConflict()` with `resolvedBy`, `deleteImportedMediaMapping()` for
rolling back a failed journal-copy import. Also `reread()`, `clearAll()`,
`reclaimSpace()`, snapshot state save (`journal_layer.json`) with deferred
scheduling, and `deleteAnchored`/`countAnchored`/`markAnchored`.

**[`../lib/core/data/journal_repository.dart`](../lib/core/data/journal_repository.dart)** — Journal persistence interface and Drift adapter; initializes origin identity, allocates sequence values atomically with inserts, and stores diagnostics and conflicts.

last modified: 2026-12-21 19:54.

`JournalRepository` port + `DriftJournalRepository`. Transactional sequence
allocation (counter resumes at `max(seq)+1`), `insert()` with flags,
`insertWithIdentity()` with identity dedup producing `JournalImportResult`
(`inserted`/`duplicate`/`conflict`) and `JournalImportConflict` records built
from self-sufficient `existing_*` columns; `recordDiagnostic(entry, projection,
kind, stage, error, {action})`, `listDiagnostics`, `markDisputable`;
`JournalDiagnostic` fields and `JournalDiagnosticKind` (`disputable`, `noop`);
`resolveImportConflict` writes `resolved_by` and flags the resolution with
`JournalFlag.correction`; `localEntryAtOffset(offset)` returns one local row
without `source_id` for conflict injection; `deleteMediaPathMapping` for
journal-copy rollback; maintenance (`clearEntries` no longer refuses,
`deleteAnchored`, `reclaimSpace` = checkpoint + VACUUM + optimize),
`watchLastEntryId()` stream.

**[`../lib/core/data/json_io.dart`](../lib/core/data/json_io.dart)** — Shared JSON file read/write helpers used by local persistence.

last modified: 2026-12-02 17:15.

Compatibility re-export of `atomicWriteJson` for feature repositories.

### `core/domain/`

**[`../lib/core/domain/journal_entry.dart`](../lib/core/domain/journal_entry.dart)** — Typed in-memory representation of a journal row and its `origin_key.seq` identity.

last modified: 2026-12-08 21:21.

`JournalEntry` — immutable journal row: `id` (SQLite rowid, local order and
object link), `originKey` + `seq` (portable identity), `type`, `body` (JSON
string), `flags`, `createdAt`. `copyWith` changes the body only.

**[`../lib/core/domain/journal_types.dart`](../lib/core/domain/journal_types.dart)** — Stable journal event type identifiers and entry flags.

last modified: 2026-12-18 22:14.

`JournalType` — stable numeric event IDs (trace 0, routine 1, timer 2, actor 3,
bort 4, field 5, template 6, import 7, dispute 8) with `active`/`all` lists;
`field` (was `fieldNode`) and `import` (was `importResolution`) are renamed;
`dispute` is new. `JournalFlag` — bit flags in order: `urgent` 0, `emergency`
1, `important` 2, `busted` 3, `complex` 4, `disputable` 5, `anchored` 6,
`correction` 7, `nightscribe` 8; `fromServer` and `serviceMask` are gone,
`synced` is merged into `anchored`, `complexOp` renamed to `complex`; `all`
lists all nine named bits. `kJournalOverhead` constant.

### `core/localization/`

**[`../lib/core/localization/i18n.dart`](../lib/core/localization/i18n.dart)** — Loads dictionaries and resolves localized strings.

last modified: 2026-12-02 17:15.

`I18n` — loads the bundled dictionary (assets) for a language code; `t(key)`
translation lookup with key fallback.

**[`../lib/core/localization/providers.dart`](../lib/core/localization/providers.dart)** — Riverpod state for the currently loaded localization dictionary.

last modified: 2026-12-02 17:15.

`i18nProvider` — `NotifierProvider<I18nController, I18n?>` holding the live
dictionary; `update()` swaps it on language change.

## `features/`

### `features/days/`

**[`../lib/features/days/presentation/days_tab.dart`](../lib/features/days/presentation/days_tab.dart)** — Calendar tab: month navigation, routine date/status marks, repeat corners, and opening routines associated with a day.

last modified: 2026-12-23 07:54.

`DaysTab` — calendar tab over routines read through other features' providers
(no own layer): horizontally paged months, day cells with status marks
(scheduled/unfinished/completed from `scheduledAt`, `completedAt`, running
blocks), repeat corners (`_RepeatCornersPainter`, a `CustomPaint`), legend as a
centred `Wrap` with flag counters as `LinkText` chips, categories via
`_countMark`, deleted counter as a cross last; the number row is a `PultMosaic`
without labels. The «today» section is full-width outside `calendarWidth` and
grouped by field path with `LinkPath`; `calendarTodayTickProvider` drives the
jump to today's month (month title tap, back/Escape). `_createOnDay` creates a
routine scheduled on the cell. The calendar consumes routine and operational
state; it does not define a separate calendar data repository.

### `features/export_import/`

#### `application/`

**[`../lib/features/export_import/application/dlo_archive.dart`](../lib/features/export_import/application/dlo_archive.dart)** — Serializes diagnostics and unresolved import conflicts into one JSON document.

last modified: 2026-12-17 21:32.

`DloArchive.encode(diagnostics:, conflicts:)` — version 2, three always-present
sections: `disputable`, `conflicts`, `noop`; `action` only on `noop`;
`correction` derived from the source row's flags. A diagnostic and hand-off
artifact, not a sync format.

**[`../lib/features/export_import/application/export_context.dart`](../lib/features/export_import/application/export_context.dart)** — Bundles feature access ports needed by archive export/import.

last modified: 2026-12-03 20:42.

`ExportContext` — bundle of all layers an export needs (journal, routines,
fields, traces, operational); `exportContextProvider` composes it.

**[`../lib/features/export_import/application/import_archive_reader.dart`](../lib/features/export_import/application/import_archive_reader.dart)** — Port and entry model for reading files from an import archive.

last modified: 2026-12-02 17:15.

`ImportArchiveReader` port + `ImportArchiveEntry(name, bytes)` — read entries of
an archive file.

**[`../lib/features/export_import/application/import_media_repository.dart`](../lib/features/export_import/application/import_media_repository.dart)** — Port for storing media extracted during import.

last modified: 2026-12-02 17:15.

`ImportMediaRepository` port — `save(fileName, bytes)` → local path, `delete`.

**[`../lib/features/export_import/application/import_service.dart`](../lib/features/export_import/application/import_service.dart)** — Parses archive data, maps imported objects, applies journal changes, and handles imported media/rollback.

last modified: 2026-12-21 19:48.

`ArchiveImportService` — the import engine. `importArchives()` dispatches per
file: `_importZip` (state ZIP: manifest → routines/fields/traces/series applied
in one journal transaction with media extraction and rollback) and
`_importJournalCopy` (journal.ndjson archive: identity-preserving copy through
`JournalLayer.importEntry`, conflicts recorded for review). The field tree is
restored always when `fields` are present; an imported root becomes a regular
field and the application root is neither reused nor renamed. Rollback deletes
saved media and their mappings through `deleteImportedMediaMapping`. Conflicts
are resolved through `resolveImportConflict` with `resolvedBy`. Layer deltas
(routines, fields, traces by kind, media by kind) are reported for the
journal-copy import instead of zeros. Import progress is reported in 5%
sections of the rows (`onProgress` local and global). `_applyParsed` writes
parsed entities as journal entries and carries repeat fields.

**[`../lib/features/export_import/application/journal_archive_format.dart`](../lib/features/export_import/application/journal_archive_format.dart)** — Defines the versioned full-history ZIP manifest and immutable event records.

last modified: 2026-12-13 23:55.

`JournalArchiveFormat` — the journal-copy archive contract: `encodeManifest`,
`encodeEvents` (one JSON per line with position/origin/seq),
`encodeMediaIndex`; strict `decode` with structural validation.
`JournalArchiveData`/`JournalArchiveMedia`.

**[`../lib/features/export_import/application/journal_compactor.dart`](../lib/features/export_import/application/journal_compactor.dart)** — Rebuilds compact journal state from current feature projections.

last modified: 2026-12-21 20:25.

`JournalCompactor.compact(...)` — user-invoked compaction with an optional `at`
threaded as `time: at`; snapshots current state, rebuilds the journal from
feature layers; not blocked by diagnostics or by unresolved import conflicts
(`clearEntries()` no longer refuses); rows flagged `disputable` are collected
before `clearEntries()` and re-inserted through `insertWithIdentity` with
their original `origin_key` and `seq`, with failures reported in
`preserveErrors`; first trace pass omits children, second pass checks
parents/children; `CompactResult` with sizes, idempotency, `preservedEntries`,
and `preserveErrors`.

**[`../lib/features/export_import/application/providers.dart`](../lib/features/export_import/application/providers.dart)** — Providers for archive import ports/service and the queue of incoming archive paths.

last modified: 2026-12-02 17:15.

`importArchiveReaderProvider` (`ZipImportArchiveReader`),
`importMediaRepositoryProvider` (`LocalImportMediaRepository`),
`archiveImportServiceProvider`, `incomingArchivePathsProvider` (queue fed by the
Android share target).

**[`../lib/features/export_import/application/report_json.dart`](../lib/features/export_import/application/report_json.dart)** — Converts fields, routines, traces, and time series into the versioned export manifest.

last modified: 2026-12-19 23:10.

`ReportJson` — builds the export manifest body: `buildFields`, `buildSeries`,
`buildRoutine` (blocks, traces with files, field links, repeat fields) from
live layers.

#### `data/`

**[`../lib/features/export_import/data/local_import_media_repository.dart`](../lib/features/export_import/data/local_import_media_repository.dart)** — Saves extracted import media to app-managed local storage.

last modified: 2026-12-02 17:15.

`LocalImportMediaRepository` — writes imported media under the media directory,
collision-safe naming; `delete` for rollback.

**[`../lib/features/export_import/data/zip_import_archive_reader.dart`](../lib/features/export_import/data/zip_import_archive_reader.dart)** — Reads ZIP entries and exposes them through the archive-reader port.

last modified: 2026-12-02 17:15.

`ZipImportArchiveReader` — unzips and returns all entries in memory.

#### `domain/`

**[`../lib/features/export_import/domain/import_manifest.dart`](../lib/features/export_import/domain/import_manifest.dart)** — Parses and validates versioned routine and time-series manifest data.

last modified: 2026-12-19 23:11.

Parsing of the exported state manifest into plain records: `ImportManifest` —
`parseRoutine` (repeat fields instead of notice), `parseSeries`;
`ParsedRoutine`/`ParsedBlock`, `ParsedTrace`/`ParsedItem`/`ParsedFile`,
`ParsedMonth`. Validation lives here so the service stays transport-focused.

#### `presentation/`

**[`../lib/features/export_import/presentation/dlo_report.dart`](../lib/features/export_import/presentation/dlo_report.dart)** — Builds and shares the DLO/conflict JSON export; called from Rubka's data panel.

last modified: 2026-12-17 21:47.

`buildDloCopy(journal)` — collects diagnostics (`journal.diagnostics`) and
unresolved import conflicts, encodes via `DloArchive`, saves to Downloads for
hand-off.

**[`../lib/features/export_import/presentation/import_conflict_dialog.dart`](../lib/features/export_import/presentation/import_conflict_dialog.dart)** — Shows a single import conflict and returns the chosen resolution.

last modified: 2026-12-17 21:22.

`ImportConflictDialog` — shows existing vs incoming entry bodies;
`ImportConflictChoice(resolution)` returns `keep_existing` / `choose_new` /
`merge` / `dead_letter`.

**[`../lib/features/export_import/presentation/report.dart`](../lib/features/export_import/presentation/report.dart)** — Builds archive/report output and presents export results/actions.

last modified: 2026-12-20 21:38.

`ReportBuilder` — export entry points: `build` (state ZIP), `buildFullCopy`
(journal-copy ZIP), `buildSingle`/`buildSelected` (single routine or selection)
→ `_buildAndShare` (share sheet / Downloads). Heavy work runs in isolates.
The share call in the copy export is wrapped in `try/catch`, as in the slice
export. Repeat fields (`repeat_period_sec`, `repeat_until`) are written instead
of notice fields.

**[`../lib/features/export_import/presentation/incoming_archive_handler.dart`](../lib/features/export_import/presentation/incoming_archive_handler.dart)** — Consumes incoming archive paths at the app root, confirms acceptance, and runs the shared import flow independently of Rubka's collapsible data section.

last modified: 2026-12-08 21:21.

`IncomingArchiveHandler` — app-root widget that drains
`incomingArchivePathsProvider` and runs `runArchiveImport(context, ref, paths)`
behind a progress dialog (`ProgressDialog`/`ProgressToken`, indeterminate
phases), then bumps `bumpDataRefresh(ref)` so the Rubka data panel refreshes
size and conflict-count views even off-screen.

**[`../lib/features/export_import/presentation/rubka_data.dart`](../lib/features/export_import/presentation/rubka_data.dart)** — Rubka data controls: manual import/export, compaction, diagnostics, DLO export, and local storage/media views; listens to `dataRefreshTickProvider`.

last modified: 2026-12-23 12:43.

`RubkaData` — Rubka's data panel: DB/media size, media list (mosaic columns by
scale: `(3.6 / scale).round().clamp(1, 4)`), export/import actions, journal
compaction (`_compress` surfaces errors), a single `journal-dlo` pult
(`Icons.bug_report_outlined`) with a sub-pult of four (disputable, noop,
conflicts, export), counters shown in brackets only when non-zero, disabled at
zero, each opening a list dialog (`_showDiagnostics(kind)`), and import-conflict
review (`_reviewImportConflicts` passes `resolvedBy`). No `retryProjection`, no
inline failure list. Subscribes to `journalLayerProvider` for counters and to
`dataRefreshTickProvider` for sizes. Confirmation dialogs use
`PultSpec.confirmTitle`.

**[`../lib/features/export_import/presentation/rubka_tab.dart`](../lib/features/export_import/presentation/rubka_tab.dart)** — Composes the Rubka settings and data sections into the root tab.

last modified: 2026-12-19 15:44.

`RubkaTab` — root tab assembling Rubka panels (control, data, appearance,
columns, permissions, technical) behind `ScreenHeader`; the technical block
`RubkaTech` is inserted as the sixth block.

### `features/fields/`

#### `application/`

**[`../lib/features/fields/application/field_access.dart`](../lib/features/fields/application/field_access.dart)** — Consumer-facing interface for field state and operations.

last modified: 2026-12-02 17:15.

`FieldAccess` interface — read surface other features use (nodes map, active
field id, root id).

**[`../lib/features/fields/application/field_layer.dart`](../lib/features/fields/application/field_layer.dart)** — Loads the field graph, applies journal events, manages active field and graph mutations.

last modified: 2026-12-17 21:29.

`FieldLayer extends ChangeNotifier implements FieldAccess` — journal projection
for field nodes (type `field`). `init()` registers with the journal;
`_applyEntry` replays create/rename/attach/detach/delete, recording an
unrecognized action as a `noop` diagnostic (`reportNoop`); a damaged body
throws and the journal marks the row `disputable`. `setActiveField` tracks
the currently browsed field; `createRootIfNeeded` seeds the tree root;
`createField`/`createNode`, `renameNode`, `attachNode`/`detachNode`,
`deleteNode` (reparenting policy), `isDescendant`. Snapshot to
`field_layer.json` with deferred save.

**[`../lib/features/fields/application/field_repository.dart`](../lib/features/fields/application/field_repository.dart)** — Field snapshot/cache model and persistence interface.

last modified: 2026-12-02 17:15.

`FieldRepository` port + `FieldCache` (nodes + journal position).

**[`../lib/features/fields/application/providers.dart`](../lib/features/fields/application/providers.dart)** — Providers for field persistence and the field layer.

last modified: 2026-12-02 17:15.

`fieldRepositoryProvider` (`JsonFieldRepository`), `fieldLayerProvider`.

#### `data/`

**[`../lib/features/fields/data/json_field_repository.dart`](../lib/features/fields/data/json_field_repository.dart)** — Reads and writes the local JSON field snapshot.

last modified: 2026-12-02 17:15.

`JsonFieldRepository` — atomic `field_layer.json` load/save with journal
position; malformed → empty cache + debug log.

#### `domain/`

**[`../lib/features/fields/domain/field_node.dart`](../lib/features/fields/domain/field_node.dart)** — Field node model, including its parent and child IDs.

last modified: 2026-12-02 17:18.

`FieldNode` — one field-tree node: id, name, parent ids (multi-parent),
`createdAt`, `sourceKey`; JSON round-trip.

**[`../lib/features/fields/domain/field_tree.dart`](../lib/features/fields/domain/field_tree.dart)** — DAG link operations and cycle/consistency checks.

last modified: 2026-12-02 17:18.

`FieldTree` — pure static tree rules over a `Map<int, FieldNode>`: `canAttach`
(cycle check), `attach`, `detach`, `remove`, `isDescendant`.

### `features/routines/`

#### `application/`

**[`../lib/features/routines/application/notification_manager.dart`](../lib/features/routines/application/notification_manager.dart)** — Reconciles and schedules routine reminders/overdue notifications.

last modified: 2026-12-02 17:18.

Keeps ongoing notifications in sync with live state: on each ticker tick updates
the shift notification (`_updateShift`) and the running-routine notification
(`_updateRoutine`) with elapsed time and a Stop action; dedupes by signature;
`dispose()` cancels both.

**[`../lib/features/routines/application/providers.dart`](../lib/features/routines/application/providers.dart)** — Providers for routine persistence and the routine layer.

last modified: 2026-12-02 17:15.

`routineRepositoryProvider` (`JsonRoutineRepository`), `routineLayerProvider` —
builds `RoutineLayer` with the field/trace dependency callbacks resolved from
other feature providers.

**[`../lib/features/routines/application/routine_access.dart`](../lib/features/routines/application/routine_access.dart)** — Consumer-facing routine state and operation interface.

last modified: 2026-12-19 22:50.

`RoutineAccess` interface (extends `Listenable`) — the read/write contract other
features call: `findRoutine`, `findRoutineBySourceKey`, `createRoutine`,
`duplicateRoutine`, `writeSnapshot`, `renameRoutine`, `deleteRoutine`,
`setFlags`, `setSchedule`, `setRepeat`/`clearRepeat`, `answerTick`/`snoozeTick`,
`attachToField` / `detachFromField`, `setCompleted`, `setBlockTime`,
`toggleBlock`, `pauseBlock`. Notice methods are removed. Every mutator takes
the `JournalLayer` and appends its journal entry.

**[`../lib/features/routines/application/routine_commands.dart`](../lib/features/routines/application/routine_commands.dart)** — Coordinates timer commands and their journal/operational side effects.

last modified: 2026-12-02 17:18.

`RoutineCommands` (`routineCommandsProvider`) — cross-cutting user commands:
`toggleBlockWithShift` (mutex between shift and routine timers per settings),
`toggleShift`.

**[`../lib/features/routines/application/routine_dependencies.dart`](../lib/features/routines/application/routine_dependencies.dart)** — Typed callbacks/ports for field context, field labels, and trace copying.

last modified: 2026-12-03 20:42.

Typed callbacks wiring RoutineLayer to other features without a feature→feature
import: `RoutineFieldContext(Reader)` (active field/root), `RoutineFieldNameReader`,
`RoutineTraceCopier` (copy trace slots when duplicating a routine).

**[`../lib/features/routines/application/routine_layer.dart`](../lib/features/routines/application/routine_layer.dart)** — Routine projection, journal event application, routine operations, and list indexes.

last modified: 2026-12-19 23:37.

`RoutineLayer extends ChangeNotifier implements RoutineAccess` — the journal
projection for routines (type `routine`). Registers with `JournalLayer.init`;
`_applyEntry` replays create/rename/flags/schedule/block/field-attach bodies and
the repeat/tick actions (`set_repeat`, `clear_repeat`, `answer_tick`,
`snooze_tick`); `set_notice`/`clear_notice` fall to `reportNoop`; `set_schedule`
at `null` clears `lastAnsweredTick`/`snoozeUntil` and at a past moment answers
the tick by `lastTickAt(e.time)`; an unrecognized action calls `reportNoop`, a
damaged body throws and the journal marks the row `disputable`. Maintains
indexes and `migrateFieldParents`. Snapshot persistence to `routine_layer.json`
(deferred save). `OverdueScheduler` (`refresh`/`cancel`) is invoked on schedule
changes; `duplicateRoutine` copies traces through the injected copier and copies
neither the period nor the date. Journal writes use `time: at` while the body
still carries the timestamp.

**[`../lib/features/routines/application/routine_repository.dart`](../lib/features/routines/application/routine_repository.dart)** — Routine snapshot/cache model and persistence interface.

last modified: 2026-12-02 17:15.

`RoutineRepository` port + `RoutineCache` (routines + journal position).

#### `data/`

**[`../lib/features/routines/data/json_routine_repository.dart`](../lib/features/routines/data/json_routine_repository.dart)** — Reads and writes the local JSON routine snapshot.

last modified: 2026-12-02 17:15.

`JsonRoutineRepository` — loads/saves `routine_layer.json` via atomic write;
records the journal position the snapshot represents; malformed file → empty
cache with a debug log.

#### `domain/`

**[`../lib/features/routines/domain/routine.dart`](../lib/features/routines/domain/routine.dart)** — Routine and timer-block models, timer transitions, scheduling, completion rules, and repeat series.

last modified: 2026-12-21 19:52.

Pure domain model (no Flutter import). `RoutineBlock` — one timer phase
(`prep`/`transit`/`work`/`idle`/`closeout`): accumulator seconds, optional
`startedAt`, `timeEdited` mark; `secondsNowAt`, `start`, `pause`,
`setEditedTime`. `Routine` — id, name, `createdAt`, blocks, `scheduledAt` due
date, `repeatPeriodSec`, `repeatUntil`, `lastAnsweredTick`, `snoozeUntil`,
`flags`, `completed`, `sourceKey`, `fieldParents`, `lastBlockKind`; rules:
`blockOf`, `startBlockAt`, `pauseBlockAt`, `pauseRunningBlocksAt`, `completeAt`,
`reopenAt`, `isOverdueAt`, `noticeMoment`, `lastTickAt`, `answerTickAt`,
`snoozeTickUntil`, `nextPendingTick`, `missedCountAt`. Notice fields are
removed. JSON round-trip both classes.

#### `presentation/`

**[`../lib/features/routines/presentation/routines_tab.dart`](../lib/features/routines/presentation/routines_tab.dart)** — Field-oriented routine list, tree controls, running-only mode, and create/open actions.

last modified: 2026-12-23 12:42.

`RoutinesTab` — the main tab: builds `_RoutineListModel`/`_RoutineListSection`
grouping routines by field ancestry, filters running routines, orders by recent
action. The path to the first visible routine is shown above the list
(`LinkPath`), tracked by scroll keys (`_routineRowKeys`, `_syncFirstVisible`);
branch plates are plain `LinkText`. Basket visibility is split into independent
toggles; the collapse toggle sits in the bottom-right corner; filters are a
sub-pult on long press rebuilt on layer notification. «burn» uses
`PultSpec.confirmTitle`. Largest presentation file of the feature.

**[`../lib/features/routines/presentation/routine_block_view.dart`](../lib/features/routines/presentation/routine_block_view.dart)** — Presentation of one routine block, its timer, trace inputs, and controls.

last modified: 2026-12-20 23:31.

`RoutineBlockView` — one timer block row: live timer text, start/pause control,
editable time, edited-mark; repeat pult instead of notice (`Icons.repeat`,
`selected: routine.hasRepeat`, long subs clear repeat); `onToggleShowAll` is
optional; the description block shows totals via `RichText` (slot `mid`,
number `fg`, units and period `mid`, `¶` signal); the slot log repeats no
slot name; trace actions laid out as separate tiles.

**[`../lib/features/routines/presentation/routine_card.dart`](../lib/features/routines/presentation/routine_card.dart)** — Routine detail screen: name, field links, blocks, schedule, summary, and actions.

last modified: 2026-12-21 21:57.

`RoutineCard` — routine detail screen: name edit (height matches the root pult
at `side`), flags pult, repeat pult (period wheel + end-date wheel; zero period
clears), block views, traces section, delete/duplicate actions; the show-all
toggle is an overlay in the screen corner; `onPickRepeat`/`onClearRepeat` are
passed to the block. Pushed by `AppActions.openRoutine`.

**[`../lib/features/routines/presentation/routine_flags.dart`](../lib/features/routines/presentation/routine_flags.dart)** — UI for displaying and changing routine flags.

last modified: 2026-12-19 22:28.

`buildFlagSubs()` — builds the pult sub-controls for routine flags: `urgent` →
`Icons.flag`, `emergency` → `Icons.local_fire_department`, `important` →
`Icons.star`, `complex` → `Icons.fitness_center`; `kFlagBits` — four bits;
`busted` is not in the routine menu; `disputable` is a journal mark and does not
enter the pult.

**[`../lib/features/routines/presentation/routine_plate.dart`](../lib/features/routines/presentation/routine_plate.dart)** — Compact routine row/plate used in lists and selection views.

last modified: 2026-12-20 23:31.

`RoutinePlate` — compact routine tile for the routines list (name, running
block, quick start/stop pult, flag icons). A repeat mark `↻︎` (U+21BB U+FE0E)
precedes the date when a repeat is set and taps through `onEditSchedule`; the
checklist chip opens the last open checklist (`ChecklistScreen`) or the card;
media chips open `MediaViewer` at the last file of their kind; the ticker time
is positioned by handedness.

**[`../lib/features/routines/presentation/timer_text.dart`](../lib/features/routines/presentation/timer_text.dart)** — Formats and renders the timer value in routine UI.

last modified: 2026-12-02 17:15.

`TimerText` — self-ticking timer label (hmmss) driven by AppTicker.

### `features/settings/`

#### `application/`

**[`../lib/features/settings/application/operational_access.dart`](../lib/features/settings/application/operational_access.dart)** — Interface for settings, shift state, and operational preferences.

last modified: 2026-12-08 21:21.

`OperationalAccess` interface — what other features need: `nextMediaIndex`,
`nextExportIndex`, `applySeriesMonth`, `setLastExportId`, `setLastRereadId`.

**[`../lib/features/settings/application/operational_layer.dart`](../lib/features/settings/application/operational_layer.dart)** — Operational settings/state, including theme/UI preferences and shift timer behavior.

last modified: 2026-12-22 18:41.

`OperationalLayer extends ChangeNotifier implements OperationalAccess` — the
central settings/operational store (`operational_layer.json`). Composes
`BortTime`, `FieldShiftState` per field, `TimeSeries`, `DraftsStore`,
`InstallStore`, `ThemeStore`. Exposes palette getters (`bg`, `fg`, `mid`,
signals), language, scale, left-handed flag, night/auto theme, button-label and
shift settings, permission toggles (`notificationsEnabled`, `cameraEnabled`,
`microphoneEnabled`, `geolocationEnabled`; default true; persisted in
`operational_layer.json`). Journal-backed parts: `attachJournal` +
`_applySeriesEntry` replay series-month entries; `_applySeriesEntry` follows
the common policy (unknown action → `reportNoop`, damaged body throws, known
non-series actor actions silently skipped); `startShift`/`stopShift` accept an
optional `at`. `tickBort()` per ticker tick; day-boundary recording;
`pulseBort`. Not a full projection — most settings persist outside the journal.
First-run layout: `firstRunDone`, `wasFirstLaunch`,
`_applyFirstLaunchLayout()`.

**[`../lib/features/settings/application/providers.dart`](../lib/features/settings/application/providers.dart)** — Provider for the operational layer.

last modified: 2026-12-02 17:15.

`operationalLayerProvider`.

#### `data/`

**[`../lib/features/settings/data/bort_file.dart`](../lib/features/settings/data/bort_file.dart)** — Persists operational settings and associated Bort state to JSON.

last modified: 2026-12-02 17:15.

`BortFile` — atomic load/save of the operational settings JSON with a deferred
save timer.

**[`../lib/features/settings/data/drafts_store.dart`](../lib/features/settings/data/drafts_store.dart)** — Persists in-progress text drafts separately from journal records.

last modified: 2026-12-02 17:15.

`DraftsStore` — unfinished text drafts keyed by object/slot, plus sent marks;
persisted separately from journal-backed traces.

**[`../lib/features/settings/data/install_store.dart`](../lib/features/settings/data/install_store.dart)** — Stores installation identity and first-run metadata used by archive source keys.

last modified: 2026-12-02 17:15.

`InstallStore` — device identity (`deviceId`, `firstRunUnixSec`) and monotonic
counters (`nextMediaIndex`, `nextExportIndex`) used by export and attachment
naming.

**[`../lib/features/settings/data/json_time_series_repository.dart`](../lib/features/settings/data/json_time_series_repository.dart)** — JSON persistence adapter for time-series totals.

last modified: 2026-12-02 17:15.

`JsonTimeSeriesRepository` — atomic JSON persistence for the series document.

**[`../lib/features/settings/data/theme_store.dart`](../lib/features/settings/data/theme_store.dart)** — Loads and stores theme-related preferences.

last modified: 2026-12-02 17:15.

`ThemeStore` — resolves palettes (default/custom, day/night), migrates legacy
color keys, `colorToHex`. Feeds `OperationalLayer` palette getters.

#### `domain/`

**[`../lib/features/settings/domain/bort_time.dart`](../lib/features/settings/domain/bort_time.dart)** — Operational time-boundary and day calculations.

last modified: 2026-12-02 17:15.

`BortTime` — continuous "bort" (on-duty) clock: `pulse()` marks activity,
`tick()` accumulates an active second, `stopNow()`, `checkDayBoundary()` closes
a day, `dayStartBefore(now)` midnight helper; JSON state, `reset()`.

**[`../lib/features/settings/domain/field_shift_state.dart`](../lib/features/settings/domain/field_shift_state.dart)** — Shift state associated with a field.

last modified: 2026-12-02 17:15.

`FieldShiftState` — shift state for one field: on/off, started-at, accumulated
seconds, edited mark; JSON round-trip.

**[`../lib/features/settings/domain/shift_accounting.dart`](../lib/features/settings/domain/shift_accounting.dart)** — Pure calculations for elapsed shift seconds and daily totals.

last modified: 2026-12-02 17:15.

Pure shift math: `ShiftDailyTotal(dayStart, seconds)`; `ShiftAccounting` —
`secondsAt()` live value, `closeDay()` splits running shift at a day boundary
with `_capDay` sanity cap.

**[`../lib/features/settings/domain/time_series.dart`](../lib/features/settings/domain/time_series.dart)** — Time-series/monthly totals model and aggregation operations.

last modified: 2026-12-02 17:15.

`TimeSeries` — per-field monthly totals history (bort/shift seconds per day):
`addDay`, `daysFor`, `lastMonth`, `pruneBefore`, deferred save; `MonthTotals`.

**[`../lib/features/settings/domain/time_series_repository.dart`](../lib/features/settings/domain/time_series_repository.dart)** — Persistence interface for time-series data.

last modified: 2026-12-02 17:15.

`TimeSeriesRepository` port — load/save the series document.

#### `presentation/`

**[`../lib/features/settings/presentation/action_dialog.dart`](../lib/features/settings/presentation/action_dialog.dart)** — Displays and edits operational time-history/series actions.

last modified: 2026-12-13 23:57.

`showTimeHistory()` — dialog of time-accounting history: per-month day grids
from `TimeSeries` (`_SeriesUi`), live shift/bort values.

**[`../lib/features/settings/presentation/rubka_appearance.dart`](../lib/features/settings/presentation/rubka_appearance.dart)** — Theme and scale controls.

last modified: 2026-12-19 15:07.

`RubkaAppearance` — appearance panel: theme choice, custom colors, scale slider
(tooltip `fg`/`bg`), night/auto switches, language selection; `ActionRow` in
color choice.

**[`../lib/features/settings/presentation/rubka_columns.dart`](../lib/features/settings/presentation/rubka_columns.dart)** — Shared layout helpers for Rubka settings sections and columns.

last modified: 2026-12-17 21:22.

`RubkaColumns` / `RubkaSectionDivider` — two-column layout scaffold for Rubka
panels (flipped by handedness).

**[`../lib/features/settings/presentation/rubka_control.dart`](../lib/features/settings/presentation/rubka_control.dart)** — Timer, shift, and other operational behavior controls.

last modified: 2026-12-13 23:57.

`RubkaControl` — main control panel: shift row, journal actions, links to other
Rubka panels.

**[`../lib/features/settings/presentation/rubka_interface.dart`](../lib/features/settings/presentation/rubka_interface.dart)** — Language and interface/layout preferences.

last modified: 2026-12-17 21:22.

`RubkaInterface` — a `ConsumerWidget` rendering the interface section: language
short labels (`РУ`/`EN`/`LA`/`中文`), default-slot ticks, haptic intensity
picker, hand switch («правая рука»), serial-actions section, one row per
interface setting. Rows use `RubkaColumns`, `HelpLabel`, `Pult`, `PultTick`.

**[`../lib/features/settings/presentation/rubka_permissions.dart`](../lib/features/settings/presentation/rubka_permissions.dart)** — Permission status and permission-management controls.

last modified: 2026-12-22 18:45.

`RubkaPermissions` — platform permission status and request UI (notifications,
camera, microphone, geolocation): a two-state checkbox (`enabled && granted`);
a tap toggles the flag (if enabling without an OS permission — request/settings;
the UX mechanism is not yet applied); long press → system settings.

**[`../lib/features/settings/presentation/rubka_tech.dart`](../lib/features/settings/presentation/rubka_tech.dart)** — Technical block of Rubka.

last modified: 2026-12-23 12:46.

`RubkaTech` — currently a placeholder («потрачено»); the icon catalogue
`icon_contexts.dart` was removed. When the catalogue returns, the block lists
the used key → icon/sign pairs.

**[`../lib/features/settings/presentation/shift_row.dart`](../lib/features/settings/presentation/shift_row.dart)** — Shift timer row and its start/stop/time controls.

last modified: 2026-12-13 23:57.

`ShiftRow` — live shift timer row with start/stop control and manual edit.

**[`../lib/features/settings/presentation/time_log_dialog.dart`](../lib/features/settings/presentation/time_log_dialog.dart)** — Unified log viewer: a routine's slot timings and the shift/bort series in one dialog, with share and save.

last modified: 2026-12-20 23:08.

`TimeLogRow(time, title)` — one row of the unified log; `showRoutineLog(context,
routine)` opens collapsed start/stop intervals without repeating the slot name;
`showSeriesLog(context, kind)` opens per-day totals of the selected month with
month navigation; the month is spelled out in the title and the file name; the
report text mirrors the row layout; share and save pults; `_seriesRows` skips
zero-total days.

### `features/traces/`

#### `application/`

**[`../lib/features/traces/application/providers.dart`](../lib/features/traces/application/providers.dart)** — Providers for trace state/persistence and geolocation access.

last modified: 2026-12-02 17:15.

`traceLayerProvider`, `traceRepositoryProvider` (`JsonTraceRepository`),
`geoRepositoryProvider` (`GeolocatorGeoRepository`).

**[`../lib/features/traces/application/trace_access.dart`](../lib/features/traces/application/trace_access.dart)** — Consumer-facing trace state and operation interface.

last modified: 2026-12-09 21:11.

`TraceAccess` interface — create/update contract: `createText`,
`createChecklist`, `updateItems`, `attachFile` (each appends a journal entry).

**[`../lib/features/traces/application/trace_layer.dart`](../lib/features/traces/application/trace_layer.dart)** — Trace projection, journal updates, trace/item edits, and object/field links.

last modified: 2026-12-17 21:29.

`TraceLayer extends ChangeNotifier implements TraceAccess` — journal projection
for traces (type `trace`). `_applyEntry` replays create/attach_file/update_items;
an unrecognized action calls `reportNoop` (a `noop` diagnostic), and a damaged
body throws so the journal marks the row `disputable`. Indexes by object, by
field, by slot, media names. Mutators: `createText`, `createChecklist`,
`updateText`, `updateItems`, `attachFile`, `removeFile`, `copyForParent`.
Snapshot `trace_layer.json`; media content lives as files. A tick-list is the
agreed next-commit plan (see `ROADMAP.md`).

**[`../lib/features/traces/application/trace_repository.dart`](../lib/features/traces/application/trace_repository.dart)** — Trace snapshot/cache model and persistence interface.

last modified: 2026-12-02 17:15.

`TraceRepository` port + `TraceCache` (traces + journal position).

#### `data/`

**[`../lib/features/traces/data/geo_repository.dart`](../lib/features/traces/data/geo_repository.dart)** — Geolocation access interface and platform-backed implementation.

last modified: 2026-12-02 17:15.

`GeoRepository` port — `watchPosition()`, `currentPosition()`,
`searchAddress()`. `GeolocatorGeoRepository` — geolocator-backed, requests
permission lazily, parses placemark results into `GeoAddress`.

**[`../lib/features/traces/data/json_trace_repository.dart`](../lib/features/traces/data/json_trace_repository.dart)** — Reads and writes the local JSON trace snapshot.

last modified: 2026-12-02 17:15.

`JsonTraceRepository` — atomic `trace_layer.json` load/save with journal
position; malformed → empty cache + log.

#### `domain/`

**[`../lib/features/traces/domain/geo_location.dart`](../lib/features/traces/domain/geo_location.dart)** — Coordinates/address value models.

last modified: 2026-12-02 17:18.

`GeoCoordinates` (lat/lon), `GeoAddress` (display name + coordinates).

**[`../lib/features/traces/domain/trace.dart`](../lib/features/traces/domain/trace.dart)** — Trace, checklist item, and media metadata models and kind identifiers.

last modified: 2026-12-02 17:15.

Trace models. `TraceKind` — `text`/`checklist` (`tally` planned). `MediaKind` —
`audio`, `photo`, `video`, `geo`, `file` (`all`). `Trace` — id, kind, `slot`,
text, `items`, `parents`/`children`, `files`, `fieldParents`, `deleted`
tombstone. `TraceItem` — checklist line with done mark and parent/child links.
`TraceFile` — one stored media file (path, media kind, optional geo). JSON
round-trip for all.

#### `presentation/`

**[`../lib/features/traces/presentation/trace_field.dart`](../lib/features/traces/presentation/trace_field.dart)** — Text/checklist/media input area and actions embedded in routine views.

last modified: 2026-12-15 20:44.

`TraceField` — the trace section attached to a routine/card: lists traces by
slot, opens checklist/media/text editors. `TraceFieldActionsController` — the
pult cluster for adding traces; the former `TraceFieldActions` widget was
removed.

**[`../lib/features/traces/presentation/trace_media_row.dart`](../lib/features/traces/presentation/trace_media_row.dart)** — Inline display and opening of trace attachments.

last modified: 2026-12-15 22:13.

`TraceMediaRow` — horizontal strip of a trace's media thumbnails; grouping by
effective kind (by extension), consistent with the viewer.

##### `presentation/screens/`

**[`../lib/features/traces/presentation/screens/checklist_screen.dart`](../lib/features/traces/presentation/screens/checklist_screen.dart)** — Checklist editing screen.

last modified: 2026-12-13 23:57.

`ChecklistScreen` — full-screen checklist editor: add/edit/toggle/delete items,
nested item relations, saves through `updateItems`.

**[`../lib/features/traces/presentation/screens/geo_picker.dart`](../lib/features/traces/presentation/screens/geo_picker.dart)** — Map-based location selection and geo attachment creation.

last modified: 2026-12-22 18:48.

`showGeoPicker()` — map screen for geo traces: live position via
`GeoRepository`, tile sources, pan/zoom map (`GeoMapPreview`), address search,
saves a `geo` media file; gated by `geolocationEnabled`.

**[`../lib/features/traces/presentation/screens/media_viewer.dart`](../lib/features/traces/presentation/screens/media_viewer.dart)** — Viewing or playing trace media.

last modified: 2026-12-20 23:03.

`MediaViewer` — full-screen viewer for trace media (photo/video/audio/geo) with
navigation across a trace's files; single-file index limit, audio duration
update, file name color, correct source index on delete; the coordinate chip and
the «скопировано» notice use `LinkText`.

**[`../lib/features/traces/presentation/screens/windows_camera_capture.dart`](../lib/features/traces/presentation/screens/windows_camera_capture.dart)** — Windows-specific camera capture UI/adapter.

last modified: 2026-12-02 17:18.

`captureWindowsCamera()` — Windows-only camera capture dialog (win32 camera
frame source) returning an `XFile`; fallback path for photo/video capture where
mobile pickers are absent.

##### `presentation/services/`

**[`../lib/features/traces/presentation/services/audio_dialog.dart`](../lib/features/traces/presentation/services/audio_dialog.dart)** — Audio recording controls used by the media picker.

last modified: 2026-12-22 18:46.

`showAudioDialog()` — record audio (record plugin) with level meter, then attach
as an `audio` trace file; gated by `microphoneEnabled`.

**[`../lib/features/traces/presentation/services/media_picker.dart`](../lib/features/traces/presentation/services/media_picker.dart)** — Presents media choices and attaches selected/captured content to a trace.

last modified: 2026-12-22 18:46.

`showMediaPicker()` — unified pick-and-attach entry: photo/video loops
(multi-pick), file pick, camera routing; each picked file goes through
`TraceAccess.attachFile`; photo/video loops gated by `cameraEnabled`.

## `shared/`

### `shared/application/`

**[`../lib/shared/application/app_actions.dart`](../lib/shared/application/app_actions.dart)** — Cross-feature app actions exposed to screens, such as opening/exporting routines and refreshing state.

last modified: 2026-12-02 17:15.

`AppActions` — bundle of app-level callbacks published by `main.dart`:
`refresh`, `reloadI18n`, `openRoutine`, `exportRoutine`, `afterJournalReset`.
`appActionsProvider` — nullable `StateProvider`.

**[`../lib/shared/application/downloads.dart`](../lib/shared/application/downloads.dart)** — Saves generated files/text to the platform's downloads location.

last modified: 2026-12-02 17:18.

Saves export artifacts to a `Downloads/polyrutina` directory:
`saveFileToDownloads(File)`, `saveTextToDownloads(name, text)`; `_availableTarget`
picks a non-colliding name.

**[`../lib/shared/application/format.dart`](../lib/shared/application/format.dart)** — Shared formatting types/helpers used by presentation code.

last modified: 2026-12-02 17:18.

Locale-aware formatters taking a `Translate` function: `fmtDate`, `fmtDateFull`,
`fmtTime`, `fmtEditable`/`parseEditable`, `fmtNoticeTime`/`parseNoticeTime`,
`weekdayKey`.

**[`../lib/shared/application/haptics.dart`](../lib/shared/application/haptics.dart)** — Triggers the configured haptic feedback intensity through Flutter platform APIs.

last modified: 2026-12-02 19:24.

`triggerHapticFeedback(intensity)` — maps an app intensity level to a platform
haptic.

**[`../lib/shared/application/navigation_provider.dart`](../lib/shared/application/navigation_provider.dart)** — Holds the selected root tab.

last modified: 2026-12-02 17:18.

`selectedTabProvider` / `SelectedTabController` — the current root tab index.

**[`../lib/shared/application/provider_read.dart`](../lib/shared/application/provider_read.dart)** — Small helper for reading providers from a build context.

last modified: 2026-12-02 17:15.

`readProvider(context, provider)` — one-shot Riverpod read from a `BuildContext`
for plain callbacks.

### `shared/presentation/`

**[`../lib/shared/presentation/app_layout.dart`](../lib/shared/presentation/app_layout.dart)** — Shared layout constraints and app-level screen sizing.

last modified: 2026-12-02 17:15.

`appScreenMaxWidth(side)` — caps the root content width on wide screens.

**[`../lib/shared/presentation/bort_metrics.dart`](../lib/shared/presentation/bort_metrics.dart)** — Scaled UI metrics, text roles, and style sizing derived from Bort settings.

last modified: 2026-12-02 18:11.

Scale system. `BortTextRole` enum and `BortMetrics`: `calculateSide()`,
`fontSizeForSide()`, `textScaleForSide()`, `unit(factor)`,
`normalizeTextTheme()`.

**[`../lib/shared/presentation/control_row.dart`](../lib/shared/presentation/control_row.dart)** — Layout wrapper for rows of pult controls.

last modified: 2026-12-17 21:22.

`ControlRow` — horizontal row of round pult controls with enlargement;
`ControlRow.reserve()` computes the space a control claims at the screen edge.

**[`../lib/shared/presentation/frame.dart`](../lib/shared/presentation/frame.dart)** — Shared frame/style definitions.

last modified: 2026-12-02 17:15.

`FrameStyle(color, width)` — shared bordered-frame style from the palette.

**[`../lib/shared/presentation/help_label.dart`](../lib/shared/presentation/help_label.dart)** — Help/information label presentation.

last modified: 2026-12-17 21:22.

`HelpLabel` — inline label that opens a help notice dialog; `wrap: true` by
default.

**[`../lib/shared/presentation/stub_tab.dart`](../lib/shared/presentation/stub_tab.dart)** — Placeholder tab widget for incomplete/unused tab surfaces.

last modified: 2026-12-02 17:18.

`StubTab` — placeholder screen for an unimplemented tab.

#### `shared/presentation/pults/`

**[`../lib/shared/presentation/pults/pulse.dart`](../lib/shared/presentation/pults/pulse.dart)** — Visual pulse/feedback effect for pult interactions.

last modified: 2026-12-02 17:18.

`Pulse` — animated pulsing ring overlay marking the recently touched control.

**[`../lib/shared/presentation/pults/pult_core.dart`](../lib/shared/presentation/pults/pult_core.dart)** — Pult model, state/scope, and base control widget/behavior.

last modified: 2026-12-23 12:40.

The pult model: `PultSpec` — control descriptor (icon, `sign`, label, `selected`,
`disabled`, `confirm`, `confirmTitle`/`confirmSubtitle`/`confirmLabel`/
`cancelLabel`, `subs`/`subsBuilder`/`longSubs`, `stayOpen`, `onTap`, `onLongPress`,
`indent`); `PultState extends ChangeNotifier` — shared layout state (base side,
confirming id); `PultScope` InheritedNotifier; `PultSheetScope`. `Pult` —
`ConsumerWidget`: a confirm pult closes the sheet before showing `showConfirm`
(on the root navigator context) and runs `onTap` only after «ok»; `disabled`
is drawn in `mid` and ignores taps; a selected/confirming pult takes the
counter-signal middle ring; icon sizes `iconSelected 0.85` / `iconIdle 0.70`.

**[`../lib/shared/presentation/pults/pult_mosaic.dart`](../lib/shared/presentation/pults/pult_mosaic.dart)** — Pult group layout: folding by free space along the chosen orientation.

last modified: 2026-12-17 21:22.

`PultMosaic` — lays out a group of pult tiles by free space, without
`stackLimit`; on overflow the continuation goes in the orientation direction
(column or row).

**[`../lib/shared/presentation/pults/pult_sheet.dart`](../lib/shared/presentation/pults/pult_sheet.dart)** — Sheet presentation for pult action groups.

last modified: 2026-12-21 21:41.

`showPultSheet({context, subs, subsBuilder, fg, bg, signal, side, overlay, rebuildOn, leftHanded})`
— presents controls as a floating sheet in an explicit `OverlayState`
(`OverlayEntry`, not a route), replaces a previously open sheet, returns a
future completed on close. `closePultSheet()` closes from outside (back/Escape).
A translucent barrier closes on tap outside; `PultSheetScope` exposes
`closeSheet` to `Pult` children; top inset from `smallSide`.

**[`../lib/shared/presentation/pults/pult_tick.dart`](../lib/shared/presentation/pults/pult_tick.dart)** — Compact pult control for tick/timer actions.

last modified: 2026-12-02 17:18.

`PultTick` — compact pult control for shift/timer start-stop actions.

#### `shared/presentation/widgets/`

**[`../lib/shared/presentation/widgets/action_row.dart`](../lib/shared/presentation/widgets/action_row.dart)** — Dialog button row following handedness and danger order.

last modified: 2026-12-19 14:32.

`ActionRow` — full-width `Wrap` of buttons: the dangerous or interrupting
action is far from the thumb, the obvious one close, the middle in between;
only the dangerous/irreversible action is signalled (`dangerous`); safe and
dangerous colouring.

**[`../lib/shared/presentation/widgets/block.dart`](../lib/shared/presentation/widgets/block.dart)** — Collapsible section/block used by feature screens.

last modified: 2026-12-21 21:52.

`Block` — framed titled content block (header, padding, palette-aware);
a `StatefulWidget` with a `bottomStrip` slot, body height measurement, and a
side column height limit. The trailing column is capped to header + body only
when that cap is not less than the natural mosaic height (`_trailingKey`,
`_trailingNaturalHeight`).

**[`../lib/shared/presentation/widgets/bort_field.dart`](../lib/shared/presentation/widgets/bort_field.dart)** — Styled editable/read-only text field following Bort metrics.

last modified: 2026-12-13 23:57.

`BortField` — themed text field with deferred commit: `onChanged` live callback,
`onCommit` persists on focus loss/submit, `onSubmitted` for explicit submit;
handles external value updates via `didUpdateWidget`.

**[`../lib/shared/presentation/widgets/confirm_dialog.dart`](../lib/shared/presentation/widgets/confirm_dialog.dart)** — Shared confirmation dialog helper.

last modified: 2026-12-17 21:22.

`showConfirm()` — yes/no dialog returning `Future<bool>`; buttons on `ActionRow`
with `dangerous: true`.

**[`../lib/shared/presentation/widgets/dialog_frame.dart`](../lib/shared/presentation/widgets/dialog_frame.dart)** — Shared dialog frame, title, and fixed-list viewport.

last modified: 2026-12-02 17:18.

`DialogFrame` — dialog shell; `DialogTitle` header; `FixedListViewport` for
non-scrolling list sizing inside dialogs.

**[`../lib/shared/presentation/widgets/link_text.dart`](../lib/shared/presentation/widgets/link_text.dart)** — Styled link text component.

last modified: 2026-12-23 12:38.

`LinkText` — tappable styled text link: `color`/`bgColor`, `plain` (no plate,
rim, or padding), `onLongPress`, `truncate` (`maxLines: 1`, `softWrap: false`,
ellipsis); an inner counter-signal rim (1.5×) without growing the plate; the
tap area is the plate body only.

**[`../lib/shared/presentation/widgets/link_path.dart`](../lib/shared/presentation/widgets/link_path.dart)** — Path of plain links with ellipsis.

last modified: 2026-12-23 12:39.

`LinkPath` — a `Wrap` of plain `LinkText` segments (`truncate: true`) with a gap
of `caption * 0.1`; `padding` is an `EdgeInsetsGeometry`. Used for field paths
in the routines tab and the calendar «today» section.

**[`../lib/shared/presentation/widgets/notice_dialog.dart`](../lib/shared/presentation/widgets/notice_dialog.dart)** — Shared informational notice dialog helper.

last modified: 2026-12-17 21:22.

`showNotice()` — informational dialog.

**[`../lib/shared/presentation/widgets/progress_dialog.dart`](../lib/shared/presentation/widgets/progress_dialog.dart)** — Progress dialog and progress token/state.

last modified: 2026-12-08 21:21.

`ProgressToken extends ChangeNotifier` — worker reports `report(0..1)` and
`cancel()`; `ProgressDialog` renders it. `setIndeterminate(bool)` switches to a
spinner while the total is unknown.

**[`../lib/shared/presentation/widgets/screen_header.dart`](../lib/shared/presentation/widgets/screen_header.dart)** — Reusable screen header widget.

last modified: 2026-12-21 21:54.

`ScreenHeader` — screen title row with a pult cluster (including optional
`exitLongSubs`), reserving space for the root pult (`ControlRow(rootSide: side)`).

**[`../lib/shared/presentation/widgets/wheel_picker.dart`](../lib/shared/presentation/widgets/wheel_picker.dart)** — Reusable wheel-based picker, including duration/date-time selection columns.

last modified: 2026-12-13 23:57.

Wheel pickers: `WheelValuePicker` (generic), `WheelColumn` (values + optional
formatter), static `showDurationWheelPicker` and `showDateWheelPicker`, plus
the dialog scaffolding.

## Where to start

- For app startup and top-level navigation, start at
  [`../lib/main.dart`](../lib/main.dart).
- For a domain rule, start in that feature's `domain/`, then follow its layer
  and tests.
- For persistence, follow the feature's repository port from
  `application/` to its `data/` implementation.
- For a user journey, use [`UI_FLOWS.md`](UI_FLOWS.md), then open the linked
  presentation screen.
- For overall boundaries and journal/data flow, use
  [`ARCHITECTURE.md`](ARCHITECTURE.md).
- For developer tooling (`go.dart`, audits, quarantine, builds), use
  [`../tools/TOOLS.md`](../tools/TOOLS.md); for the test-data generator, use
  [`../tools/nightscribe/NIGHTSCRIBE.md`](../tools/nightscribe/NIGHTSCRIBE.md).
- To audit this map against `lib/`, run
  [`../tools/audit/libmap.dart`](../tools/audit/libmap.dart).