# `lib/` source map

[русская версия](LIBRARY_MAP_ru.md)

Inventory reviewed: 2026-12-06. This guide describes each current file
under `lib/`: its purpose, then its role, main types, and key members.
It is a navigation aid, not a substitute for reading implementation and
tests. When adding, removing, or moving source files, update the relevant
section.

Every entry carries a `last modified` baseline — the file's working-tree
mtime recorded at review. A change-tracking run compares these baselines
against current mtimes; a checkout or clone resets mtimes, so a baseline
is meaningful only within one working tree.

## At a glance

| Path | Role |
| --- | --- |
| [`lib/main.dart`](lib/main.dart) | Application composition, startup, root navigation, and platform-facing app actions. |
| [`lib/core/`](lib/core) | Infrastructure used across features: journal/database, shared providers, ticker, localization, and notifications. |
| [`lib/features/`](lib/features) | Product capabilities organized by feature and layer. |
| [`lib/shared/`](lib/shared) | Reusable application helpers and UI components that are not owned by one feature. |
| [`tools/`](tools) | Developer-only Dart entry points; not shipped with the app. |
| [`lib/.gitignore`](lib/.gitignore) | Ignore rules for files created under `lib/`. |

Most feature directories use `domain/` for models and rules, `application/`
for feature operations/state/ports, `data/` for persistence or integration
adapters, and `presentation/` for screens and widgets. A feature may omit
layers it does not need; for example, `days` currently has presentation code
that reads other features' application state.

## App entry point

**[`lib/main.dart`](lib/main.dart)** — Starts Flutter and Riverpod, initializes core and feature layers, handles the three root tabs, routes into routine cards, and coordinates notifications and incoming archives.

last modified: 2026-12-03 20:42.

Application composition and root shell.

- `PolyRutinaApp` — root widget. `_init()` boots layers in dependency order:
  journal → operational layer → trace → field (creates the root field) →
  routine (runs `migrateFieldParents`) → attaches the operational layer to the
  journal, starts the journal pump. On failure shows a visible error screen.
- Owns lifecycle: on pause saves all layers and pauses the ticker; on resume
  restores the ticker, system brightness, and pending notification actions.
- Routes root tabs (routines / days / rubka), pushes `RoutineCard` onto a nested
  navigator, and wires back/Escape/right-click to the same back handler.
- Applies theme from the operational layer via a palette signature
  (`_computeBortSignature`), reloads `I18n` on language change, and supports
  left-handed layout through a global `Directionality` flip.
- Listens to the `polyrutina/incoming_archives` EventChannel (Android share
  target) and routes paths to `incomingArchivePathsProvider`.
- `RootPult` + `showPultSheet` render the root tab switcher; `_waitingScreen`
  shows icon and a random localized slogan during startup.
- `_OverdueSchedulerImpl` — implements `OverdueScheduler` over
  `NotificationService`; serializes notification updates through a future tail
  so stale alarms cannot interleave.
- Boot ends by selecting the root tab: Rubka on the first launch
  (`OperationalLayer.wasFirstLaunch`), the calendar on later launches.

## `core/`

### `core/application/`

**[`lib/core/application/notification_service.dart`](lib/core/application/notification_service.dart)** — Platform notification initialization, scheduling, and notification action/payload access.

last modified: 2026-12-02 21:16.

Static bridge to platform notifications (`flutter_local_notifications` on
Android, `win_toast` on Windows). Two channels: silent `ongoing` (running
routine/shift) and audible `overdue`. Key members: `init()`,
`showOverdue`/`scheduleOverdueNotice`/`cancelOverdueNotice` (per-routine, ID
range `200000+`), ongoing routine/shift notifications, `payloadNotifier` (tap
payload for the app to consume), `consumePendingAction()` (notification action
buttons, e.g. `stop_shift`/`stop_routine`), `cancelShift`/`cancelRoutine`.
Windows uses timers and signature dedup because toasts are not persistent.

**[`lib/core/application/providers.dart`](lib/core/application/providers.dart)** — App-wide providers for the database, journal repository/layer, and ticker; also `dataRefreshTickProvider` with `bumpDataRefresh`, signaling journal-backed data changes outside the layer-listener path.

last modified: 2026-12-03 20:42.

Core Riverpod providers: `appDbProvider` (Drift `AppDb`),
`journalRepositoryProvider` (`DriftJournalRepository`),
`journalLayerProvider` (`JournalLayer`), `tickerProvider` (`AppTicker`).

**[`lib/core/application/ticker.dart`](lib/core/application/ticker.dart)** — Shared periodic tick source for time-dependent UI and operational state.

last modified: 2026-12-02 17:15.

`AppTicker extends ChangeNotifier` — a single periodic timer whose ticks notify
listeners; `pause()`/`resume()` follow app lifecycle. Drives shift/timer
accounting in the operational layer.

### `core/data/`

**[`lib/core/data/atomic_json.dart`](lib/core/data/atomic_json.dart)** — Writes JSON through an atomic replacement so snapshots are not left half-written.

last modified: 2026-12-03 20:42.

`atomicWriteJson(File, Map)` — writes JSON via a temp file plus rename, so a
crash never leaves a half-written snapshot. Serializes concurrent writers per
target file through a per-path future tail.

**[`lib/core/data/database.dart`](lib/core/data/database.dart)** — Drift schema and database setup for the SQLite journal.

last modified: 2026-12-03 09:15.

Drift schema (`schemaVersion` 6): tables `Journal` (append-only entries with
immutable `originKey` + zero-padded `seq` identity, `type`, `body`, `flags`,
optional `sourceId`), `JournalOrigins` (local origin registry),
`JournalDeadLetters` (durable projection-failure records),
`JournalProjectionHealth` (degraded projections), `JournalImportConflicts`
(import conflicts with optional `resolvedAt`), `JournalMediaMappings` (source
media path → local path per origin). `AppDb` opens SQLite lazily, creates type
and identity indexes, and runs in-place migrations. `database.g.dart` is the
generated companion, not edited by hand.

**[`lib/core/data/database.g.dart`](lib/core/data/database.g.dart)** — Generated Drift database code; regenerate from `database.dart`, do not edit by hand.

last modified: 2026-12-03 09:17.

Generated by Drift from `database.dart` (`schemaVersion` 6): the `_$AppDb`
base class, the table classes (`Journal`, `JournalOrigins`,
`JournalDeadLetters`, `JournalProjectionHealth`, `JournalImportConflicts`,
`JournalMediaMappings`), their row and companion classes, and the queries
used by the repository. Regenerate it with `build_runner`; never edit it by
hand.

**[`lib/core/data/installation_identity_store.dart`](lib/core/data/installation_identity_store.dart)** — Platform channel port for protected journal-origin UUID storage on Android and Windows.

last modified: 2026-12-03 20:42.

`InstallationIdentityStore` interface — `getOrCreateOriginKey()`,
`replaceOriginKey()` for the durable local origin.
`MethodChannelInstallationIdentityStore` bridges to platform storage: Android
Keystore, Windows Credential Manager.

**[`lib/core/data/journal_layer.dart`](lib/core/data/journal_layer.dart)** — Appends journal entries, dispatches them to registered projections, and coordinates cursors and transaction-time pumping.

last modified: 2026-12-05 21:25.

`JournalLayer extends ChangeNotifier` — the journal pump and projection
registry. `log()` allocates `seq` in one transaction and appends; `pump()`
delivers new entries to registered projections (`register()` binds a projection
name to a type set and an apply callback) and tracks a per-projection cursor;
inside transactions the pump defers until the outer transaction completes.
Projection failure: records a dead letter and marks the projection degraded in
one transaction; `retryProjection()` rebuilds the projection from empty by
replaying in source order and clears failure only after reaching the latest
entry. Import support: `importEntry()` (inserted/duplicate/conflict), source-id
and media-path remapping, `resolveImportConflict()`. Also `reread()`,
`clearAll()`, `reclaimSpace()`, snapshot state save (`journal_layer.json`) with
deferred scheduling.

**[`lib/core/data/journal_repository.dart`](lib/core/data/journal_repository.dart)** — Journal persistence interface and Drift adapter; initializes origin identity and allocates sequence values atomically with inserts.

last modified: 2026-12-05 20:51.

`JournalRepository` port + `DriftJournalRepository`. Transactional sequence
allocation (counter resumes at `max(seq)+1`), `insert()` with flags, `insertImported()`
with identity dedup producing `JournalImportResult`
(`inserted`/`duplicate`/`conflict`) and `JournalImportConflict` records,
projection-failure recording/query (`recordProjectionFailure`,
`unresolvedProjectionFailures`, `markProjectionHealthy`), maintenance
(`clearEntries` refuses while unresolved failures exist, `deleteSynced`,
`reclaimSpace` = checkpoint + VACUUM + optimize), `watchLastEntryId()` stream.

**[`lib/core/data/json_io.dart`](lib/core/data/json_io.dart)** — Shared JSON file read/write helpers used by local persistence.

last modified: 2026-12-02 17:15.

Compatibility re-export of `atomicWriteJson` for feature repositories.

### `core/domain/`

**[`lib/core/domain/journal_entry.dart`](lib/core/domain/journal_entry.dart)** — Typed in-memory representation of a journal row and its `origin_key.seq` identity.

last modified: 2026-12-03 09:08.

`JournalEntry` — immutable journal row: `id` (SQLite rowid, local order and
object link), `originKey` + `seq` (portable identity), `type`, `body` (JSON
string), `flags`, `createdAt`. `copyWith` changes the body only.

**[`lib/core/domain/journal_types.dart`](lib/core/domain/journal_types.dart)** — Stable journal event type identifiers and entry flags.

last modified: 2026-12-03 09:58.

`JournalType` — stable numeric event IDs (trace 0, routine 1, timer 2, actor 3,
bort 4, fieldNode 5, template 6, importResolution 7) with `active`/`all` lists.
`JournalFlag` — bit flags (`urgent`, `disputable`, `busted`, `synced`,
`correction`, `fromServer`, …) and `serviceMask`. `kJournalOverhead` constant.

### `core/localization/`

**[`lib/core/localization/i18n.dart`](lib/core/localization/i18n.dart)** — Loads dictionaries and resolves localized strings.

last modified: 2026-12-02 17:15.

`I18n` — loads the bundled dictionary (assets) for a language code; `t(key)`
translation lookup with key fallback.

**[`lib/core/localization/providers.dart`](lib/core/localization/providers.dart)** — Riverpod state for the currently loaded localization dictionary.

last modified: 2026-12-02 17:15.

`i18nProvider` — `NotifierProvider<I18nController, I18n?>` holding the live
dictionary; `update()` swaps it on language change.

## `features/`

### `features/days/`

**[`lib/features/days/presentation/days_tab.dart`](lib/features/days/presentation/days_tab.dart)** — Calendar tab: month navigation, routine date/status marks, and opening routines associated with a day.

last modified: 2026-12-02 17:17.

`DaysTab` — calendar tab over routines read through other features' providers
(no own layer): horizontally paged months (`_monthOf`, `_onScroll`), day cells
with `_Mark` status (scheduled/unfinished/completed from `scheduledAt`,
`completedAt`, running blocks), legend sheet, `_openDay` detail sheet,
`_createOnDay` creates a routine scheduled on the cell.

The calendar consumes routine and operational state; it does not define a
separate calendar data repository.

### `features/export_import/`

#### `application/`

**[`lib/features/export_import/application/dlo_archive.dart`](lib/features/export_import/application/dlo_archive.dart)** — Serializes unresolved projection failures and import conflicts into one JSON document.

last modified: 2026-12-03 14:56.

`DloArchive.encode(...)` — serializes unresolved projection failures and import
conflicts into one JSON diagnostic document (hand-off artifact, not a sync
format).

**[`lib/features/export_import/application/export_context.dart`](lib/features/export_import/application/export_context.dart)** — Bundles feature access ports needed by archive export/import.

last modified: 2026-12-03 20:42.

`ExportContext` — bundle of all layers an export needs (journal, routines,
fields, traces, operational); `exportContextProvider` composes it.

**[`lib/features/export_import/application/import_archive_reader.dart`](lib/features/export_import/application/import_archive_reader.dart)** — Port and entry model for reading files from an import archive.

last modified: 2026-12-02 17:15.

`ImportArchiveReader` port + `ImportArchiveEntry(name, bytes)` — read entries of
an archive file.

**[`lib/features/export_import/application/import_media_repository.dart`](lib/features/export_import/application/import_media_repository.dart)** — Port for storing media extracted during import.

last modified: 2026-12-02 17:15.

`ImportMediaRepository` port — `save(fileName, bytes)` → local path, `delete`.

**[`lib/features/export_import/application/import_service.dart`](lib/features/export_import/application/import_service.dart)** — Parses archive data, maps imported objects, applies journal changes, and handles imported media/rollback.

last modified: 2026-12-04 13:53.

`ArchiveImportService` — the import engine. `importArchives()` dispatches per
file: `_importZip` (state ZIP: manifest → routines/fields/traces/series applied
in one journal transaction with media extraction and rollback `_rollback`) and
`_importJournalCopy` (journal.ndjson archive: identity-preserving copy through
`JournalLayer.importEntry`, conflicts recorded for review). `ImportResult`
counters with `merge`. `_applyParsed` writes parsed entities as journal entries.

**[`lib/features/export_import/application/journal_archive_format.dart`](lib/features/export_import/application/journal_archive_format.dart)** — Defines the versioned full-history ZIP manifest and immutable event records.

last modified: 2026-12-03 09:33.

`JournalArchiveFormat` — the journal-copy archive contract: `encodeManifest`,
`encodeEvents` (one JSON per line with position/origin/seq),
`encodeMediaIndex`; strict `decode` with structural validation.
`JournalArchiveData`/`JournalArchiveMedia`.

**[`lib/features/export_import/application/journal_compactor.dart`](lib/features/export_import/application/journal_compactor.dart)** — Rebuilds compact journal state from current feature projections.

last modified: 2026-12-03 20:42.

`JournalCompactor.compact(...)` — user-invoked compaction: snapshots current
state, rebuilds the journal from feature layers, refuses while unresolved DLO
protects source entries; `CompactResult` with sizes and idempotency info.

**[`lib/features/export_import/application/providers.dart`](lib/features/export_import/application/providers.dart)** — Providers for archive import ports/service and the queue of incoming archive paths.

last modified: 2026-12-02 17:15.

`importArchiveReaderProvider` (`ZipImportArchiveReader`),
`importMediaRepositoryProvider` (`LocalImportMediaRepository`),
`archiveImportServiceProvider`, `incomingArchivePathsProvider` (queue fed by the
Android share target).

**[`lib/features/export_import/application/report_json.dart`](lib/features/export_import/application/report_json.dart)** — Converts fields, routines, traces, and time series into the versioned export manifest.

last modified: 2026-12-02 17:15.

`ReportJson` — builds the export manifest body: `buildFields`, `buildSeries`,
`buildRoutine` (blocks, traces with files, field links) from live layers.

#### `data/`

**[`lib/features/export_import/data/local_import_media_repository.dart`](lib/features/export_import/data/local_import_media_repository.dart)** — Saves extracted import media to app-managed local storage.

last modified: 2026-12-02 17:15.

`LocalImportMediaRepository` — writes imported media under the media directory,
collision-safe naming; `delete` for rollback.

**[`lib/features/export_import/data/zip_import_archive_reader.dart`](lib/features/export_import/data/zip_import_archive_reader.dart)** — Reads ZIP entries and exposes them through the archive-reader port.

last modified: 2026-12-02 17:15.

`ZipImportArchiveReader` — unzips and returns all entries in memory.

#### `domain/`

**[`lib/features/export_import/domain/import_manifest.dart`](lib/features/export_import/domain/import_manifest.dart)** — Parses and validates versioned routine and time-series manifest data.

last modified: 2026-12-02 17:15.

Parsing of the exported state manifest into plain records: `ImportManifest` —
`parseRoutine`, `parseSeries`; `ParsedRoutine`/`ParsedBlock`,
`ParsedTrace`/`ParsedItem`/`ParsedFile`, `ParsedMonth`. Validation lives here so
the service stays transport-focused.

#### `presentation/`

**[`lib/features/export_import/presentation/dlo_report.dart`](lib/features/export_import/presentation/dlo_report.dart)** — Builds and shares the DLO/conflict JSON export; called from Rubka's data panel.

last modified: 2026-12-03 20:42.

`buildDloCopy(journal)` — collects unresolved failures/conflicts, encodes via
`DloArchive`, saves to Downloads for hand-off.

**[`lib/features/export_import/presentation/import_conflict_dialog.dart`](lib/features/export_import/presentation/import_conflict_dialog.dart)** — Shows a single import conflict and returns the chosen resolution.

last modified: 2026-12-03 14:59.

`ImportConflictDialog` — shows existing vs incoming entry bodies;
`ImportConflictChoice(resolution)` returns `keep_existing` / `choose_new` /
`merge` / `dead_letter`.

**[`lib/features/export_import/presentation/report.dart`](lib/features/export_import/presentation/report.dart)** — Builds archive/report output and presents export results/actions.

last modified: 2026-12-03 09:33.

`ReportBuilder` — export entry points: `build` (state ZIP), `buildFullCopy`
(journal-copy ZIP), `buildSingle`/`buildSelected` (single routine or selection)
→ `_buildAndShare` (share sheet / Downloads). Heavy work runs in isolates
(`_buildArchiveIsolate`, `_buildJournalCopyIsolate`).

**[`lib/features/export_import/presentation/incoming_archive_handler.dart`](lib/features/export_import/presentation/incoming_archive_handler.dart)** — Consumes incoming archive paths at the app root, confirms acceptance, and runs the shared import flow independently of Rubka's collapsible data section.

last modified: 2026-12-03 09:32.

`IncomingArchiveHandler` — app-root widget that drains
`incomingArchivePathsProvider` (files opened from outside) and runs
`runArchiveImport(context, ref, paths)` — runs the import behind a progress
  dialog (`ProgressDialog`/`ProgressToken`, with indeterminate phases) and then
  bumps `bumpDataRefresh(ref)`, so the Rubka data panel refreshes its sizes
  and its conflict count even when it is off-screen.

**[`lib/features/export_import/presentation/rubka_data.dart`](lib/features/export_import/presentation/rubka_data.dart)** — Rubka data controls: manual import/export, compaction, DLO export, and local storage/media views; listens to `dataRefreshTickProvider` to refresh size and conflict-count views.

last modified: 2026-12-03 15:00.

`RubkaData` — Rubka's data panel: DB/media size, media list, export/import
actions, journal compaction (`_compress` surfaces errors), projection-failure
inspection and retry, import-conflict review. Largest file of the feature.

**[`lib/features/export_import/presentation/rubka_tab.dart`](lib/features/export_import/presentation/rubka_tab.dart)** — Composes the Rubka settings and data sections into the root tab.

last modified: 2026-12-02 17:15.

`RubkaTab` — root tab assembling Rubka panels (control, data, appearance,
columns, permissions) behind `ScreenHeader`.

### `features/fields/`

#### `application/`

**[`lib/features/fields/application/field_access.dart`](lib/features/fields/application/field_access.dart)** — Consumer-facing interface for field state and operations.

last modified: 2026-12-02 17:15.

`FieldAccess` interface — read surface other features use (nodes map, active
field id, root id).

**[`lib/features/fields/application/field_layer.dart`](lib/features/fields/application/field_layer.dart)** — Loads the field graph, applies journal events, manages active field and graph mutations.

last modified: 2026-12-05 06:58.

`FieldLayer extends ChangeNotifier implements FieldAccess` — journal projection
for field nodes (type `fieldNode`). `init()` registers with the journal;
`_applyEntry` replays create/rename/attach/detach/delete. `setActiveField`
tracks the currently browsed field; `createRootIfNeeded` seeds the tree root;
`createField`/`createNode`, `renameNode`, `attachNode`/`detachNode`,
`deleteNode` (reparenting policy), `isDescendant`. Snapshot to
`field_layer.json` with deferred save.

**[`lib/features/fields/application/field_repository.dart`](lib/features/fields/application/field_repository.dart)** — Field snapshot/cache model and persistence interface.

last modified: 2026-12-02 17:15.

`FieldRepository` port + `FieldCache` (nodes + journal position).

**[`lib/features/fields/application/providers.dart`](lib/features/fields/application/providers.dart)** — Providers for field persistence and the field layer.

last modified: 2026-12-02 17:15.

`fieldRepositoryProvider` (`JsonFieldRepository`), `fieldLayerProvider`.

#### `data/`

**[`lib/features/fields/data/json_field_repository.dart`](lib/features/fields/data/json_field_repository.dart)** — Reads and writes the local JSON field snapshot.

last modified: 2026-12-02 17:15.

`JsonFieldRepository` — atomic `field_layer.json` load/save with journal
position; malformed → empty cache + debug log.

#### `domain/`

**[`lib/features/fields/domain/field_node.dart`](lib/features/fields/domain/field_node.dart)** — Field node model, including its parent and child IDs.

last modified: 2026-12-02 17:18.

`FieldNode` — one field-tree node: id, name, parent ids (multi-parent),
`createdAt`, `sourceKey`; JSON round-trip.

**[`lib/features/fields/domain/field_tree.dart`](lib/features/fields/domain/field_tree.dart)** — DAG link operations and cycle/consistency checks.

last modified: 2026-12-02 17:18.

`FieldTree` — pure static tree rules over a `Map<int, FieldNode>`: `canAttach`
(cycle check), `attach`, `detach`, `remove`, `isDescendant`.

### `features/routines/`

#### `application/`

**[`lib/features/routines/application/notification_manager.dart`](lib/features/routines/application/notification_manager.dart)** — Reconciles and schedules routine reminders/overdue notifications.

last modified: 2026-12-02 17:18.

Keeps ongoing notifications in sync with live state: on each ticker tick updates
the shift notification (`_updateShift`) and the running-routine notification
(`_updateRoutine`) with elapsed time and a Stop action; dedupes by signature;
`dispose()` cancels both.

**[`lib/features/routines/application/providers.dart`](lib/features/routines/application/providers.dart)** — Providers for routine persistence and the routine layer.

last modified: 2026-12-02 17:15.

`routineRepositoryProvider` (`JsonRoutineRepository`), `routineLayerProvider` —
builds `RoutineLayer` with the field/trace dependency callbacks resolved from
other feature providers.

**[`lib/features/routines/application/routine_access.dart`](lib/features/routines/application/routine_access.dart)** — Consumer-facing routine state and operation interface.

last modified: 2026-12-03 20:42.

`RoutineAccess` interface (extends `Listenable`) — the read/write contract other
features call: `findRoutine`, `findRoutineBySourceKey`, `createRoutine`,
`duplicateRoutine`, `writeSnapshot`, `renameRoutine`, `deleteRoutine`,
`setFlags`, `setSchedule`, `setNotice`/`clearNotice`, `attachToField` /
`detachFromField`, `setCompleted`, `setBlockTime`, `toggleBlock`, `pauseBlock`.
Every mutator takes the `JournalLayer` and appends its journal entry.

**[`lib/features/routines/application/routine_commands.dart`](lib/features/routines/application/routine_commands.dart)** — Coordinates timer commands and their journal/operational side effects.

last modified: 2026-12-02 17:18.

`RoutineCommands` (`routineCommandsProvider`) — cross-cutting user commands:
`toggleBlockWithShift` (mutex between shift and routine timers per settings),
`toggleShift`.

**[`lib/features/routines/application/routine_dependencies.dart`](lib/features/routines/application/routine_dependencies.dart)** — Typed callbacks/ports for field context, field labels, and trace copying.

last modified: 2026-12-03 20:42.

Typed callbacks wiring RoutineLayer to other features without a feature→feature
import: `RoutineFieldContext(Reader)` (active field/root), `RoutineFieldNameReader`,
`RoutineTraceCopier` (copy trace slots when duplicating a routine).

**[`lib/features/routines/application/routine_layer.dart`](lib/features/routines/application/routine_layer.dart)** — Routine projection, journal event application, routine operations, and list indexes.

last modified: 2026-12-03 20:42.

`RoutineLayer extends ChangeNotifier implements RoutineAccess` — the journal
projection for routines (type `routine`). Registers with `JournalLayer.init`;
`_applyEntry` replays create/rename/flags/schedule/block/field-attach bodies.
Maintains indexes (`_rebuildIndices`, field-parent index) and `migrateFieldParents`.
Snapshot persistence to `routine_layer.json` (deferred `_scheduleSave` /
`saveNow`). `OverdueScheduler` abstract (`refresh`/`cancel`) is invoked on
schedule changes; `duplicateRoutine` copies traces through the injected copier.
Malformed applied entries throw → journal-layer dead letter.

**[`lib/features/routines/application/routine_repository.dart`](lib/features/routines/application/routine_repository.dart)** — Routine snapshot/cache model and persistence interface.

last modified: 2026-12-02 17:15.

`RoutineRepository` port + `RoutineCache` (routines + journal position).

#### `data/`

**[`lib/features/routines/data/json_routine_repository.dart`](lib/features/routines/data/json_routine_repository.dart)** — Reads and writes the local JSON routine snapshot.

last modified: 2026-12-02 17:15.

`JsonRoutineRepository` — loads/saves `routine_layer.json` via atomic write;
records the journal position the snapshot represents; malformed file → empty
cache with a debug log (`_invalidCache`, `_logMalformedRoutine`).

#### `domain/`

**[`lib/features/routines/domain/routine.dart`](lib/features/routines/domain/routine.dart)** — Routine and timer-block models, timer transitions, scheduling, and completion rules.

last modified: 2026-12-02 17:18.

Pure domain model (no Flutter import). `RoutineBlock` — one timer phase
(`prep`/`transit`/`work`/`idle`/`closeout`, `kinds` list): accumulator seconds,
optional `startedAt`, `timeEdited` mark; `secondsNowAt`, `start`, `pause`,
`setEditedTime` (zero clears the mark). `Routine` — id, name, `createdAt`,
blocks, `scheduledAt` due date, notice settings (`noticeBeforeSec`+`noticeSet`),
`flags`, `completed`, `sourceKey` (portable identity for export),
`fieldParents`, `lastBlockKind`; rules: `blockOf`, `startBlockAt`,
`pauseBlockAt`, `pauseRunningBlocksAt`, `completeAt`, `reopenAt`,
`isOverdueAt`, `noticeMoment()`. JSON round-trip both classes.

#### `presentation/`

**[`lib/features/routines/presentation/routines_tab.dart`](lib/features/routines/presentation/routines_tab.dart)** — Field-oriented routine list, tree controls, running-only mode, and create/open actions.

last modified: 2026-12-02 17:20.

`RoutinesTab` — the main tab: builds `_RoutineListModel`/`_RoutineListSection`
grouping routines by field ancestry, filters running routines, orders by recent
action; `_FieldPlate` renders the field navigation pult. Largest presentation
file of the feature.

**[`lib/features/routines/presentation/routine_block_view.dart`](lib/features/routines/presentation/routine_block_view.dart)** — Presentation of one routine block, its timer, trace inputs, and controls.

last modified: 2026-12-02 17:18.

`RoutineBlockView` — one timer block row: live timer text, start/pause control,
editable time, edited-mark.

**[`lib/features/routines/presentation/routine_card.dart`](lib/features/routines/presentation/routine_card.dart)** — Routine detail screen: name, field links, blocks, schedule, summary, and actions.

last modified: 2026-12-02 17:15.

`RoutineCard` — routine detail screen: name edit, flags pult, schedule and
notice pickers, block views, traces section, delete/duplicate actions. Pushed
by `AppActions.openRoutine`.

**[`lib/features/routines/presentation/routine_flags.dart`](lib/features/routines/presentation/routine_flags.dart)** — UI for displaying and changing routine flags.

last modified: 2026-12-02 17:18.

`buildFlagSubs()` — builds the pult sub-controls for routine flags
(urgent/emergency/important…).

**[`lib/features/routines/presentation/routine_plate.dart`](lib/features/routines/presentation/routine_plate.dart)** — Compact routine row/plate used in lists and selection views.

last modified: 2026-12-02 21:35.

`RoutinePlate` — compact routine tile for the routines list (name, running
block, quick start/stop pult). Pointer chips (`_chip`: an icon and a count) —
one for non-empty traces, its icon and color reflecting the checklist state,
and one per media kind, opening `MediaViewer` at the last file of its kind.

**[`lib/features/routines/presentation/timer_text.dart`](lib/features/routines/presentation/timer_text.dart)** — Formats and renders the timer value in routine UI.

last modified: 2026-12-02 17:15.

`TimerText` — self-ticking timer label (hmmss) driven by AppTicker.

### `features/settings/`

#### `application/`

**[`lib/features/settings/application/operational_access.dart`](lib/features/settings/application/operational_access.dart)** — Interface for settings, shift state, and operational preferences.

last modified: 2026-12-02 17:15.

`OperationalAccess` interface — what other features need: `nextMediaIndex`,
`nextExportIndex`, `applySeriesMonth`, `setLastExportId`, `setLastRereadId`.

**[`lib/features/settings/application/operational_layer.dart`](lib/features/settings/application/operational_layer.dart)** — Operational settings/state, including theme/UI preferences and shift timer behavior.

last modified: 2026-12-03 20:42.

`OperationalLayer extends ChangeNotifier implements OperationalAccess` — the
central settings/operational store (`operational_layer.json`). Composes
`BortTime`, `FieldShiftState` per field, `TimeSeries`, `DraftsStore`,
`InstallStore`, `ThemeStore`. Exposes palette getters (`bg`, `fg`, `mid`,
signals), language, scale, left-handed flag, night/auto theme, button-label and
shift settings. Journal-backed parts: `attachJournal` + `_applySeriesEntry`
replay series-month entries (`JournalType.actor/bort`); `tickBort()` per ticker
tick; shift start/stop (`stopShift`, day-boundary recording
`_recordShiftDay`/`_recordBortDay`); `pulseBort`. Not a full projection — most
settings persist outside the journal. First-run layout: `firstRunDone`
(persisted), `wasFirstLaunch` (transient), and `_applyFirstLaunchLayout()` —
called from `init()` and `resetCache()` — expand the control and interface
sections once per installation; a cache reset restores the first-run layout.

**[`lib/features/settings/application/providers.dart`](lib/features/settings/application/providers.dart)** — Provider for the operational layer.

last modified: 2026-12-02 17:15.

`operationalLayerProvider`.

#### `data/`

**[`lib/features/settings/data/bort_file.dart`](lib/features/settings/data/bort_file.dart)** — Persists operational settings and associated Bort state to JSON.

last modified: 2026-12-02 17:15.

`BortFile` — atomic load/save of the operational settings JSON with a deferred
save timer.

**[`lib/features/settings/data/drafts_store.dart`](lib/features/settings/data/drafts_store.dart)** — Persists in-progress text drafts separately from journal records.

last modified: 2026-12-02 17:15.

`DraftsStore` — unfinished text drafts keyed by object/slot, plus sent marks;
persisted separately from journal-backed traces.

**[`lib/features/settings/data/install_store.dart`](lib/features/settings/data/install_store.dart)** — Stores installation identity and first-run metadata used by archive source keys.

last modified: 2026-12-02 17:15.

`InstallStore` — device identity (`deviceId` via device_info_plus, `firstRunUnixSec`)
and monotonic counters (`nextMediaIndex`, `nextExportIndex`) used by export and
attachment naming.

**[`lib/features/settings/data/json_time_series_repository.dart`](lib/features/settings/data/json_time_series_repository.dart)** — JSON persistence adapter for time-series totals.

last modified: 2026-12-02 17:15.

`JsonTimeSeriesRepository` — atomic JSON persistence for the series document.

**[`lib/features/settings/data/theme_store.dart`](lib/features/settings/data/theme_store.dart)** — Loads and stores theme-related preferences.

last modified: 2026-12-02 17:15.

`ThemeStore` — resolves palettes (default/custom, day/night), migrates legacy
color keys, `colorToHex`. Feeds `OperationalLayer` palette getters.

#### `domain/`

**[`lib/features/settings/domain/bort_time.dart`](lib/features/settings/domain/bort_time.dart)** — Operational time-boundary and day calculations.

last modified: 2026-12-02 17:15.

`BortTime` — continuous "bort" (on-duty) clock: `pulse()` marks activity,
`tick()` accumulates an active second, `stopNow()`, `checkDayBoundary()` closes
a day, `dayStartBefore(now)` midnight helper; JSON state, `reset()`.

**[`lib/features/settings/domain/field_shift_state.dart`](lib/features/settings/domain/field_shift_state.dart)** — Shift state associated with a field.

last modified: 2026-12-02 17:15.

`FieldShiftState` — shift state for one field: on/off, started-at, accumulated
seconds, edited mark; JSON round-trip.

**[`lib/features/settings/domain/shift_accounting.dart`](lib/features/settings/domain/shift_accounting.dart)** — Pure calculations for elapsed shift seconds and daily totals.

last modified: 2026-12-02 17:15.

Pure shift math: `ShiftDailyTotal(dayStart, seconds)`; `ShiftAccounting` —
`secondsAt()` live value, `closeDay()` splits running shift at a day boundary
with `_capDay` sanity cap.

**[`lib/features/settings/domain/time_series.dart`](lib/features/settings/domain/time_series.dart)** — Time-series/monthly totals model and aggregation operations.

last modified: 2026-12-02 17:15.

`TimeSeries` — per-field monthly totals history (bort/shift seconds per day):
`addDay`, `daysFor`, `lastMonth`, `pruneBefore`, deferred save; `MonthTotals`.

**[`lib/features/settings/domain/time_series_repository.dart`](lib/features/settings/domain/time_series_repository.dart)** — Persistence interface for time-series data.

last modified: 2026-12-02 17:15.

`TimeSeriesRepository` port — load/save the series document.

#### `presentation/`

**[`lib/features/settings/presentation/action_dialog.dart`](lib/features/settings/presentation/action_dialog.dart)** — Displays and edits operational time-history/series actions.

last modified: 2026-12-02 17:15.

`showTimeHistory()` — dialog of time-accounting history: per-month day grids
from `TimeSeries` (`_SeriesUi`), live shift/bort values.

**[`lib/features/settings/presentation/rubka_appearance.dart`](lib/features/settings/presentation/rubka_appearance.dart)** — Theme and scale controls.

last modified: 2026-12-02 17:18.

`RubkaAppearance` — appearance panel: theme choice, custom colors, scale slider,
night/auto switches, language selection.

**[`lib/features/settings/presentation/rubka_columns.dart`](lib/features/settings/presentation/rubka_columns.dart)** — Shared layout helpers for Rubka settings sections and columns.

last modified: 2026-12-02 17:15.

`RubkaColumns` / `RubkaSectionDivider` — two-column layout scaffold for Rubka
panels.

**[`lib/features/settings/presentation/rubka_control.dart`](lib/features/settings/presentation/rubka_control.dart)** — Timer, shift, and other operational behavior controls.

last modified: 2026-12-02 17:18.

`RubkaControl` — main control panel: shift row, journal actions, links to other
Rubka panels.

**[`lib/features/settings/presentation/rubka_interface.dart`](lib/features/settings/presentation/rubka_interface.dart)** — Language and interface/layout preferences.

last modified: 2026-12-02 20:49.

`RubkaInterface` — a `ConsumerWidget` rendering the interface section of
Rubka; every choice is written back through the `onSet(key, value)`
callback. It contains the language selector (`ru`, `en`), the default-slot
ticks (`prep`, `transit`, `work`, `idle`, `closeout`), the haptic intensity
picker, and one row per interface setting declared by
`OperationalLayer.settingTypes` (a text field for `string` values, a picker
for the rest). Rows use `RubkaColumns`, `HelpLabel`, `Pult`, and `PultTick`
and follow the left-handed layout.

**[`lib/features/settings/presentation/rubka_permissions.dart`](lib/features/settings/presentation/rubka_permissions.dart)** — Permission status and permission-management controls.

last modified: 2026-12-02 17:15.

`RubkaPermissions` — platform permission status and request UI (notifications,
location), `_PermEntry` rows.

**[`lib/features/settings/presentation/shift_row.dart`](lib/features/settings/presentation/shift_row.dart)** — Shift timer row and its start/stop/time controls.

last modified: 2026-12-02 17:15.

`ShiftRow` — live shift timer row with start/stop control and manual edit.

### `features/traces/`

#### `application/`

**[`lib/features/traces/application/providers.dart`](lib/features/traces/application/providers.dart)** — Providers for trace state/persistence and geolocation access.

last modified: 2026-12-02 17:15.

`traceLayerProvider`, `traceRepositoryProvider` (`JsonTraceRepository`),
`geoRepositoryProvider` (`GeolocatorGeoRepository`).

**[`lib/features/traces/application/trace_access.dart`](lib/features/traces/application/trace_access.dart)** — Consumer-facing trace state and operation interface.

last modified: 2026-12-03 20:42.

`TraceAccess` interface — create/update contract: `createText`,
`createChecklist`, `updateItems`, `attachFile` (each appends a journal entry).

**[`lib/features/traces/application/trace_layer.dart`](lib/features/traces/application/trace_layer.dart)** — Trace projection, journal updates, trace/item edits, and object/field links.

last modified: 2026-12-05 21:00.

`TraceLayer extends ChangeNotifier implements TraceAccess` — journal projection
for traces (type `trace`). `_applyEntry` replays create/attach_file/update_items
and rejects unknown actions explicitly (dead letter instead of silent empty
trace). Indexes: by object (`attachedTo`), by field (`attachedToField`,
`traceCountForField`), by slot (`findFirstBySlot`, `findFirstByKindSlot`), media
names (`attachedMediaNames`). Mutators: `createText`, `createChecklist`,
`updateText`, `updateItems`, `attachFile` (media file saved through repository,
mapping registered in journal), `removeFile`, `copyForParent` (used by routine
duplicate). Snapshot `trace_layer.json`; media content itself lives as files,
never in journal payloads.

**[`lib/features/traces/application/trace_repository.dart`](lib/features/traces/application/trace_repository.dart)** — Trace snapshot/cache model and persistence interface.

last modified: 2026-12-02 17:15.

`TraceRepository` port + `TraceCache` (traces + journal position).

#### `data/`

**[`lib/features/traces/data/geo_repository.dart`](lib/features/traces/data/geo_repository.dart)** — Geolocation access interface and platform-backed implementation.

last modified: 2026-12-02 17:15.

`GeoRepository` port — `watchPosition()`, `currentPosition()`,
`searchAddress()`. `GeolocatorGeoRepository` — geolocator-backed, requests
permission lazily, parses placemark results into `GeoAddress`.

**[`lib/features/traces/data/json_trace_repository.dart`](lib/features/traces/data/json_trace_repository.dart)** — Reads and writes the local JSON trace snapshot.

last modified: 2026-12-02 17:15.

`JsonTraceRepository` — atomic `trace_layer.json` load/save with journal
position; malformed → empty cache + log.

#### `domain/`

**[`lib/features/traces/domain/geo_location.dart`](lib/features/traces/domain/geo_location.dart)** — Coordinates/address value models.

last modified: 2026-12-02 17:18.

`GeoCoordinates` (lat/lon), `GeoAddress` (display name + coordinates).

**[`lib/features/traces/domain/trace.dart`](lib/features/traces/domain/trace.dart)** — Trace, checklist item, and media metadata models and kind identifiers.

last modified: 2026-12-02 17:15.

Trace models. `TraceKind` — `text`/`checklist`. `MediaKind` — `audio`, `photo`,
`video`, `geo`, `file` (`all`). `Trace` — id, kind, `slot` (named attachment
point on an object, e.g. a routine block), text, `items` (checklist rows),
`parents`/`children` (object links), `files` (media records), `fieldParents`,
`deleted` tombstone. `TraceItem` — checklist line with done mark and its own
parent/child links. `TraceFile` — one stored media file (path, media kind,
optional geo coordinates/address). JSON round-trip for all.

#### `presentation/`

**[`lib/features/traces/presentation/trace_field.dart`](lib/features/traces/presentation/trace_field.dart)** — Text/checklist/media input area and actions embedded in routine views.

last modified: 2026-12-03 20:42.

`TraceField` — the trace section attached to a routine/card: lists traces by
slot, opens checklist/media/text editors. `TraceFieldActionsController` +
`TraceFieldActions` — the pult cluster for adding traces (photo, video, audio,
geo, file, text, checklist).

**[`lib/features/traces/presentation/trace_media_row.dart`](lib/features/traces/presentation/trace_media_row.dart)** — Inline display and opening of trace attachments.

last modified: 2026-12-02 17:18.

`TraceMediaRow` — horizontal strip of a trace's media thumbnails.

##### `presentation/screens/`

**[`lib/features/traces/presentation/screens/checklist_screen.dart`](lib/features/traces/presentation/screens/checklist_screen.dart)** — Checklist editing screen.

last modified: 2026-12-02 17:15.

`ChecklistScreen` — full-screen checklist editor: add/edit/toggle/delete items,
nested item relations, saves through `updateItems`.

**[`lib/features/traces/presentation/screens/geo_picker.dart`](lib/features/traces/presentation/screens/geo_picker.dart)** — Map-based location selection and geo attachment creation.

last modified: 2026-12-02 17:18.

`showGeoPicker()` — map screen for geo traces: live position via
`GeoRepository`, tile sources (`_TileSource`, switchable), pan/zoom map
(`GeoMapPreview`), address search, saves a `geo` media file.

**[`lib/features/traces/presentation/screens/media_viewer.dart`](lib/features/traces/presentation/screens/media_viewer.dart)** — Viewing or playing trace media.

last modified: 2026-12-02 17:18.

`MediaViewer` — full-screen viewer for trace media (photo/video/audio/geo) with
navigation across a trace's files.

**[`lib/features/traces/presentation/screens/windows_camera_capture.dart`](lib/features/traces/presentation/screens/windows_camera_capture.dart)** — Windows-specific camera capture UI/adapter.

last modified: 2026-12-02 17:18.

`captureWindowsCamera()` — Windows-only camera capture dialog (win32 camera
frame source) returning an `XFile`; fallback path for photo/video capture where
mobile pickers are absent.

##### `presentation/services/`

**[`lib/features/traces/presentation/services/audio_dialog.dart`](lib/features/traces/presentation/services/audio_dialog.dart)** — Audio recording controls used by the media picker.

last modified: 2026-12-02 17:18.

`showAudioDialog()` — record audio (record plugin) with level meter, then attach
as an `audio` trace file.

**[`lib/features/traces/presentation/services/media_picker.dart`](lib/features/traces/presentation/services/media_picker.dart)** — Presents media choices and attaches selected/captured content to a trace.

last modified: 2026-12-02 17:15.

`showMediaPicker()` — unified pick-and-attach entry: photo/video loops
(multi-pick), file pick, camera routing; each picked file goes through
`TraceAccess.attachFile`.

## `shared/`

### `shared/application/`

**[`lib/shared/application/app_actions.dart`](lib/shared/application/app_actions.dart)** — Cross-feature app actions exposed to screens, such as opening/exporting routines and refreshing state.

last modified: 2026-12-02 17:15.

`AppActions` — bundle of app-level callbacks published by `main.dart`:
`refresh`, `reloadI18n`, `openRoutine`, `exportRoutine`, `afterJournalReset`.
`appActionsProvider` — nullable `StateProvider` widgets call through to.

**[`lib/shared/application/downloads.dart`](lib/shared/application/downloads.dart)** — Saves generated files/text to the platform's downloads location.

last modified: 2026-12-02 17:18.

Saves export artifacts to a `Downloads/polyrutina` directory:
`saveFileToDownloads(File)`, `saveTextToDownloads(name, text)`, both returning
`SavedDownload(name, location)`; `_availableTarget` picks a non-colliding name.

**[`lib/shared/application/format.dart`](lib/shared/application/format.dart)** — Shared formatting types/helpers used by presentation code.

last modified: 2026-12-02 17:18.

Locale-aware formatters taking a `Translate` function: `fmtDate`,
`fmtDateFull`, `fmtTime`, `fmtEditable`/`parseEditable` (editable date-time
text), `fmtNoticeTime`/`parseNoticeTime` (reminder lead time), `weekdayKey`.

**[`lib/shared/application/haptics.dart`](lib/shared/application/haptics.dart)** — Triggers the configured haptic feedback intensity through Flutter platform APIs.

last modified: 2026-12-02 19:24.

`triggerHapticFeedback(intensity)` — maps an app intensity level to a platform
haptic.

**[`lib/shared/application/navigation_provider.dart`](lib/shared/application/navigation_provider.dart)** — Holds the selected root tab.

last modified: 2026-12-02 17:18.

`selectedTabProvider` / `SelectedTabController` — the current root tab index.

**[`lib/shared/application/provider_read.dart`](lib/shared/application/provider_read.dart)** — Small helper for reading providers from a build context.

last modified: 2026-12-02 17:15.

`readProvider(context, provider)` — one-shot Riverpod read from a `BuildContext`
for plain callbacks.

### `shared/presentation/`

**[`lib/shared/presentation/app_layout.dart`](lib/shared/presentation/app_layout.dart)** — Shared layout constraints and app-level screen sizing.

last modified: 2026-12-02 17:15.

`appScreenMaxWidth(side)` — caps the root content width on wide screens.

**[`lib/shared/presentation/bort_metrics.dart`](lib/shared/presentation/bort_metrics.dart)** — Scaled UI metrics, text roles, and style sizing derived from Bort settings.

last modified: 2026-12-02 18:11.

Scale system. `BortTextRole` enum (per-role font factor) and `BortMetrics`:
`calculateSide()` derives the base square side from platform and app scale;
`fontSizeForSide()`, `textScaleForSide()`, `unit(factor)`;
`normalizeTextTheme()` rewrites a Material text theme to one font size.

**[`lib/shared/presentation/control_row.dart`](lib/shared/presentation/control_row.dart)** — Layout wrapper for rows of pult controls.

last modified: 2026-12-02 17:15.

`ControlRow` — horizontal row of round pult controls with enlargement;
`ControlRow.reserve()` computes the space a control claims at the screen edge
(used to inset headers).

**[`lib/shared/presentation/frame.dart`](lib/shared/presentation/frame.dart)** — Shared frame/style definitions.

last modified: 2026-12-02 17:15.

`FrameStyle(color, width)` — the shared bordered-frame style resolved from the
current palette.

**[`lib/shared/presentation/help_label.dart`](lib/shared/presentation/help_label.dart)** — Help/information label presentation.

last modified: 2026-12-02 17:18.

`HelpLabel` — inline label that opens a help notice dialog.

**[`lib/shared/presentation/stub_tab.dart`](lib/shared/presentation/stub_tab.dart)** — Placeholder tab widget for incomplete/unused tab surfaces.

last modified: 2026-12-02 17:18.

`StubTab` — placeholder screen for an unimplemented tab.

#### `shared/presentation/pults/`

**[`lib/shared/presentation/pults/pulse.dart`](lib/shared/presentation/pults/pulse.dart)** — Visual pulse/feedback effect for pult interactions.

last modified: 2026-12-02 17:18.

`Pulse` — animated pulsing ring overlay marking the recently touched control.

**[`lib/shared/presentation/pults/pult_core.dart`](lib/shared/presentation/pults/pult_core.dart)** — Pult model, state/scope, and base control widget/behavior.

last modified: 2026-12-02 19:20.

The pult (round radial control) model: `PultSpec` — one control descriptor
(icon, label, tap, optional `subs`/`subsBuilder`/`longSubs` children, selected
state); `PultState extends ChangeNotifier` — shared layout state (base side,
confirming control id via `setConfirming`); `PultScope` InheritedNotifier to
expose it; `PultSheetScope` for sheet-local state.

**[`lib/shared/presentation/pults/pult_sheet.dart`](lib/shared/presentation/pults/pult_sheet.dart)** — Sheet presentation for pult action groups.

last modified: 2026-12-02 17:18.

`showPultSheet()` — presents a set of `PultSpec` controls as a floating sheet
with its own radial layout; guards against double-open.

**[`lib/shared/presentation/pults/pult_tick.dart`](lib/shared/presentation/pults/pult_tick.dart)** — Compact pult control for tick/timer actions.

last modified: 2026-12-02 17:18.

`PultTick` — compact pult control for shift/timer start-stop actions.

**[`lib/shared/presentation/pults/root_pult.dart`](lib/shared/presentation/pults/root_pult.dart)** — Root navigation pult and tab-item model.

last modified: 2026-12-02 17:18.

`RootTabItem` (icon + label key) and `RootPult` — the corner radial button that
opens the root tab sheet.

#### `shared/presentation/widgets/`

**[`lib/shared/presentation/widgets/block.dart`](lib/shared/presentation/widgets/block.dart)** — Collapsible section/block used by feature screens.

last modified: 2026-12-02 17:18.

`Block` — framed titled content block used across screens (header, padding,
palette-aware).

**[`lib/shared/presentation/widgets/bort_field.dart`](lib/shared/presentation/widgets/bort_field.dart)** — Styled editable/read-only text field following Bort metrics.

last modified: 2026-12-02 17:15.

`BortField` — themed text field with deferred commit: `onChanged` live callback,
`onCommit` persists on focus loss/submit, `onSubmitted` for explicit submit;
handles external value updates via `didUpdateWidget`.

**[`lib/shared/presentation/widgets/confirm_dialog.dart`](lib/shared/presentation/widgets/confirm_dialog.dart)** — Shared confirmation dialog helper.

last modified: 2026-12-02 17:18.

`showConfirm()` — yes/no dialog returning `Future<bool>`.

**[`lib/shared/presentation/widgets/dialog_frame.dart`](lib/shared/presentation/widgets/dialog_frame.dart)** — Shared dialog frame, title, and fixed-list viewport.

last modified: 2026-12-02 17:18.

`DialogFrame` — the shared dialog shell (title, framed body, palette);
`DialogTitle` header; `FixedListViewport` for non-scrolling list sizing inside
dialogs.

**[`lib/shared/presentation/widgets/link_text.dart`](lib/shared/presentation/widgets/link_text.dart)** — Styled link text component.

last modified: 2026-12-02 17:18.

`LinkText` — tappable styled text link.

**[`lib/shared/presentation/widgets/notice_dialog.dart`](lib/shared/presentation/widgets/notice_dialog.dart)** — Shared informational notice dialog helper.

last modified: 2026-12-02 18:11.

`showNotice()` — informational dialog.

**[`lib/shared/presentation/widgets/progress_dialog.dart`](lib/shared/presentation/widgets/progress_dialog.dart)** — Progress dialog and progress token/state.

last modified: 2026-12-02 17:18.

`ProgressToken extends ChangeNotifier` — worker reports `report(0..1)` and
`cancel()`; `ProgressDialog` renders it. Used by export/import and compaction.
`setIndeterminate(bool)` switches the dialog to a spinner while the total is
unknown (archive import phases, delete-all).

**[`lib/shared/presentation/widgets/screen_header.dart`](lib/shared/presentation/widgets/screen_header.dart)** — Reusable screen header widget.

last modified: 2026-12-02 17:18.

`ScreenHeader` — screen title row with a pult cluster (including optional
`exitLongSubs`), reserving space for the root pult.

**[`lib/shared/presentation/widgets/wheel_picker.dart`](lib/shared/presentation/widgets/wheel_picker.dart)** — Reusable wheel-based picker, including duration/date-time selection columns.

last modified: 2026-12-02 17:18.

Wheel pickers: `WheelValuePicker` (generic), `WheelColumn` (values + optional
formatter), static `WheelValuePicker.showDurationWheelPicker` and
`showDateWheelPicker` dialogs, plus the dialog scaffolding.

## `tools/`

Developer-only Dart entry points; not shipped with the app. The folder is not
committed, so modification times are its only change history.

**[`tools/pisar/pisar.dart`](tools/pisar/pisar.dart)** — Entry point and pipeline of the pisar test-data generator.

last modified: 2026-12-09 00:12.

Boots the layers, walks the historical cursor through them, injects failures,
records DLO, compacts, exports, and verifies that the exported ZIP imports
cleanly into a fresh database. Run with `flutter test tools/pisar/pisar.dart`;
arguments come from `PISAR_ARGS`.
`runGenerator(args)` — the pipeline; `resolveArgs()` — reads `PISAR_ARGS`.
`_verifyImport({zipPath, originKey, verifyDir, verbose})` — imports the ZIP
through `ArchiveImportService` into a fresh database and fails the run on
import errors, a row count that disagrees with the ZIP, an empty routine
name, or an empty trace projection. `_PisarPathProvider` — per-run documents
directory; `_StubIdentity` — identity stub carrying the shared origin key;
`_ZipReader`, `_TempMediaRepo` — inlined import ports; `_buildGenParams`,
`_buildGolden`, `_buildReport`, `_countZipEntries`, `_looksLikePisarOutput` —
report and output helpers.

**[`tools/pisar/pisar_smoker.dart`](tools/pisar/pisar_smoker.dart)** — Three-pass smoke harness for pisar.

last modified: 2026-12-09 00:13.

Passes: `clean` (no injections; compaction and roundtrip through the app's
`ArchiveImportService`), `raw` (same plan, no compaction, ZIP kept for
inspection; optional via `PISAR_KEEP_RAW`), and `dirty` (with injections;
checks that DLO is produced and compaction does not abort on disputed
failures). Run with `flutter test tools/pisar/pisar_smoker.dart`; parameters
`PISAR_SEED`, `PISAR_K`, `PISAR_ENTRIES`, `PISAR_COMPACTIONS`, `PISAR_OUT`,
`PISAR_KEEP_RAW`. State is shared with `pisar.dart` through
`pisar_state.json`, so passes reserve non-overlapping `seq` windows.
`runSmoke()` — driver; `_boot(root, originKey)` — fixture factory: a fresh
database over a private SQLite file, a stub identity, and the production
layer wiring (`_PisarFixture` keeps the concrete layers; no `journal.start()`,
the plan drives every write synchronously). `_runPass(...)` — boot, reserve
`seq`, plan, save snapshots, optionally inject, optionally compact, export,
write `golden.json`, and optionally verify; `_verifyRoundtrip(...)` — imports
the ZIP into a fresh database and checks that every entry lands as a new row;
`_writePassGolden(...)` — the per-pass reference file.

**[`tools/pisar/pisar_config.dart`](tools/pisar/pisar_config.dart)** — Coefficient configuration for the generator.

last modified: 2026-12-08 23:01.

`PisarConfig` — the scale factor `k` (log-linear over 1, 10, 100, 1000)
drives both the horizon (`timeSpanDays`) and the density quotas (field roots,
branches, and depth; routines; traces by type; injected failures by type;
media; import conflicts; DLO failures; compaction cycles); `journalEntries`,
when positive, caps the total row count. Also carries the time-machine
cadence (`userTapSec`, `userShiftMin`, `userOffMin`), export toggles,
`locale`, and run flags. `estimatePisarEntries(cfg)` — a coarse row estimate;
`scaleConfigToTarget(cfg, target)` — scales the quotas to a target row count
while preserving `k`.

**[`tools/pisar/pisar_state.dart`](tools/pisar/pisar_state.dart)** — Persistent state shared by the generator and the smoke harness.

last modified: 2026-12-08 19:04.

`PisarState` — `originKey`, `seq` (last consumed sequence value),
`coefficients` (the map behind the last generation), and `generation`;
`nextGeneration(...)` advances the sequence, so runs and passes never share a
`seq` window. `stateFile()` — `tools/pisar/pisar_state.json`, resolved against
the current working directory; `loadOrCreateState(...)` — loads it or writes
a fresh one (`PISAR_RESET_STATE=1` forces a fresh state); `saveState(...)` —
atomic write through a temporary file.

**[`tools/pisar/pisar_vocab.dart`](tools/pisar/pisar_vocab.dart)** — Vocabulary for the generator: Roadside Picnic themed and embedded in Dart rather than loaded from JSON.

last modified: 2026-12-08 19:06.

`NoteLength {short, medium, long}` and `PisarVocab` — root zone names
(`roots`), slot-keyed note texts in three length tiers (`slotTextsShort`,
`slotTextsMedium`, `slotTextsLong`), and plot threads that map each slot to a
list of beats; `pickNote(rng, slot, length)` and
`pickPlotNote(rng, plot, slot)` draw from them.

**[`tools/pisar/pisar_cursor.dart`](tools/pisar/pisar_cursor.dart)** — Historical cursor and shift/off state machine.

last modified: 2026-12-09 00:10.

`PisarCursor` — walks the window from `baseTime - spanDays` days to
`baseTime`: `start()` places it at the start and opens the first shift;
`next()` returns a `CursorMoment` (`at`, `phase`, `shiftStarted`,
`shiftEnding`) or null once the horizon is exhausted. Taps are spaced
1..`tapSec` seconds, shifts last up to `shiftMin` minutes, offs up to
`offMin` minutes; timestamps are strictly increasing.
`deterministicBaseTime(seed)` — the horizon end, taken from the current wall
clock so that a generated history ends today.

**[`tools/pisar/pisar_actions.dart`](tools/pisar/pisar_actions.dart)** — Action table: every action kind, its weight, and the predicate that decides whether it is currently applicable.

last modified: 2026-12-08 23:32.

`PisarActionKind` — structural (fields, routines, traces), temporal (blocks,
completion, schedule, notices), and edit actions; `PlanRoutine`, `PlanTrace`,
`PisarPlanState` — the plan snapshot the predicates read; `PisarActionSpec` —
one row (kind, weight, predicate); `PisarActionTable` — weights are relative
and renormalized across applicable kinds; `hasRunningRoutine(state)` —
whether at least one routine is mid-flight.

**[`tools/pisar/pisar_plan.dart`](tools/pisar/pisar_plan.dart)** — Executor: drives one full generation against a set of live layers.

last modified: 2026-12-09 00:12.

`PisarPlan` — `run()` seeds the field roots and walks the cursor to the
horizon end. Each action kind has one executor branch, which calls the
matching application-layer mutator with the historical timestamp and updates
`PisarPlanState`, so the table's preconditions stay accurate. The executor
takes concrete layers because some actions (`startBlock`, `createNode`,
`createChecklist`) live only on the implementations.

**[`tools/pisar/pisar_injections.dart`](tools/pisar/pisar_injections.dart)** — Failure, dead-letter, import-conflict, and DLO injections.

last modified: 2026-12-08 22:53.

`injectFailures(...)` — one disputable journal row per unit of
`errorsByType`; `recordDeadLetters(...)` — dead letters for the first
`dloFailureCount` injected failures (an idempotent upsert);
`injectImportConflicts(...)` — clones an existing row's identity with a
divergent body through `insertImported`, so the repository records a
conflict; `writeDlo(...)` — `dlo.json` with unresolved projection failures
and import conflicts, written before compaction; `runInjections(...)` — the
whole pass, which then resolves the injected conflicts as `keep_existing` so
that compaction is not blocked. `InjectedFailure`, `PisarInjectionReport` —
result types.

**[`tools/pisar/pisar_export.dart`](tools/pisar/pisar_export.dart)** — Export pass of the generator.

last modified: 2026-12-08 23:49.

`PisarExportReport` — paths of the written artifacts, null where skipped;
`exportJournalCopy(...)` — writes the journal-copy ZIP (manifest, NDJSON
events, media index, media files, and `gen-params.json` when present) with
loose copies alongside for inspection, plus the state `data.json` stub when
requested; `readJournalCopy(zipPath)` — reads a ZIP back through the
application's strict decoder: null when missing, throws when malformed.

## Where to start

- For app startup and top-level navigation, start at
  [`lib/main.dart`](lib/main.dart).
- For a domain rule, start in that feature's `domain/`, then follow its layer
  and tests.
- For persistence, follow the feature's repository port from
  `application/` to its `data/` implementation.
- For a user journey, use [`UI_FLOWS.md`](UI_FLOWS.md), then open the linked
  presentation screen.
- For overall boundaries and journal/data flow, use
  [`ARCHITECTURE.md`](ARCHITECTURE.md).
- To generate a test journal for manual validation, run
  [`tools/pisar/pisar_smoker.dart`](tools/pisar/pisar_smoker.dart); see its header for
  parameters.