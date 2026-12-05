# FILEMAP — `lib/` file map

[русская версия](FILEMAP_ru.md)

Map reviewed: 2026-12-05. This file describes what each Dart file under `lib/`
contains: its role, main types, and key members. It is a navigation aid, not a
substitute for reading the implementation. Unlike `LIBRARY_MAP.md`, which lists
one-line purposes, this map goes a level deeper. When adding, removing, or
restructuring a file, update the matching entry.

## `lib/main.dart`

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

## `lib/core/`

### `lib/core/application/notification_service.dart`

Static bridge to platform notifications (`flutter_local_notifications` on
Android, `win_toast` on Windows). Two channels: silent `ongoing` (running
routine/shift) and audible `overdue`. Key members: `init()`,
`showOverdue`/`scheduleOverdueNotice`/`cancelOverdueNotice` (per-routine, ID
range `200000+`), ongoing routine/shift notifications, `payloadNotifier` (tap
payload for the app to consume), `consumePendingAction()` (notification action
buttons, e.g. `stop_shift`/`stop_routine`), `cancelShift`/`cancelRoutine`.
Windows uses timers and signature dedup because toasts are not persistent.

### `lib/core/application/providers.dart`

Core Riverpod providers: `appDbProvider` (Drift `AppDb`),
`journalRepositoryProvider` (`DriftJournalRepository`),
`journalLayerProvider` (`JournalLayer`), `tickerProvider` (`AppTicker`).

### `lib/core/application/ticker.dart`

`AppTicker extends ChangeNotifier` — a single periodic timer whose ticks notify
listeners; `pause()`/`resume()` follow app lifecycle. Drives shift/timer
accounting in the operational layer.

### `lib/core/data/atomic_json.dart`

`atomicWriteJson(File, Map)` — writes JSON via a temp file plus rename, so a
crash never leaves a half-written snapshot. Serializes concurrent writers per
target file through a per-path future tail.

### `lib/core/data/database.dart`

Drift schema (`schemaVersion` 6): tables `Journal` (append-only entries with
immutable `originKey` + zero-padded `seq` identity, `type`, `body`, `flags`,
optional `sourceId`), `JournalOrigins` (local origin registry),
`JournalDeadLetters` (durable projection-failure records),
`JournalProjectionHealth` (degraded projections), `JournalImportConflicts`
(import conflicts with optional `resolvedAt`), `JournalMediaMappings` (source
media path → local path per origin). `AppDb` opens SQLite lazily, creates type
and identity indexes, and runs in-place migrations. `database.g.dart` is the
generated companion, not edited by hand.

### `lib/core/data/installation_identity_store.dart`

`InstallationIdentityStore` interface — `getOrCreateOriginKey()`,
`replaceOriginKey()` for the durable local origin.
`MethodChannelInstallationIdentityStore` bridges to platform storage: Android
Keystore, Windows Credential Manager.

### `lib/core/data/journal_layer.dart`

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

### `lib/core/data/journal_repository.dart`

`JournalRepository` port + `DriftJournalRepository`. Transactional sequence
allocation (counter resumes at `max(seq)+1`), `insert()` with flags, `insertImported()`
with identity dedup producing `JournalImportResult`
(`inserted`/`duplicate`/`conflict`) and `JournalImportConflict` records,
projection-failure recording/query (`recordProjectionFailure`,
`unresolvedProjectionFailures`, `markProjectionHealthy`), maintenance
(`clearEntries` refuses while unresolved failures exist, `deleteSynced`,
`reclaimSpace` = checkpoint + VACUUM + optimize), `watchLastEntryId()` stream.

### `lib/core/data/json_io.dart`

Compatibility re-export of `atomicWriteJson` for feature repositories.

### `lib/core/domain/journal_entry.dart`

`JournalEntry` — immutable journal row: `id` (SQLite rowid, local order and
object link), `originKey` + `seq` (portable identity), `type`, `body` (JSON
string), `flags`, `createdAt`. `copyWith` changes the body only.

### `lib/core/domain/journal_types.dart`

`JournalType` — stable numeric event IDs (trace 0, routine 1, timer 2, actor 3,
bort 4, fieldNode 5, template 6, importResolution 7) with `active`/`all` lists.
`JournalFlag` — bit flags (`urgent`, `disputable`, `busted`, `synced`,
`correction`, `fromServer`, …) and `serviceMask`. `kJournalOverhead` constant.

### `lib/core/localization/i18n.dart`

`I18n` — loads the bundled dictionary (assets) for a language code; `t(key)`
translation lookup with key fallback.

### `lib/core/localization/providers.dart`

`i18nProvider` — `NotifierProvider<I18nController, I18n?>` holding the live
dictionary; `update()` swaps it on language change.

## `lib/shared/`

### `lib/shared/application/app_actions.dart`

`AppActions` — bundle of app-level callbacks published by `main.dart`:
`refresh`, `reloadI18n`, `openRoutine`, `exportRoutine`, `afterJournalReset`.
`appActionsProvider` — nullable `StateProvider` widgets call through to.

### `lib/shared/application/downloads.dart`

Saves export artifacts to a `Downloads/polyrutina` directory:
`saveFileToDownloads(File)`, `saveTextToDownloads(name, text)`, both returning
`SavedDownload(name, location)`; `_availableTarget` picks a non-colliding name.

### `lib/shared/application/format.dart`

Locale-aware formatters taking a `Translate` function: `fmtDate`,
`fmtDateFull`, `fmtTime`, `fmtEditable`/`parseEditable` (editable date-time
text), `fmtNoticeTime`/`parseNoticeTime` (reminder lead time), `weekdayKey`.

### `lib/shared/application/haptics.dart`

`triggerHapticFeedback(intensity)` — maps an app intensity level to a platform
haptic.

### `lib/shared/application/navigation_provider.dart`

`selectedTabProvider` / `SelectedTabController` — the current root tab index.

### `lib/shared/application/provider_read.dart`

`readProvider(context, provider)` — one-shot Riverpod read from a `BuildContext`
for plain callbacks.

### `lib/shared/presentation/app_layout.dart`

`appScreenMaxWidth(side)` — caps the root content width on wide screens.

### `lib/shared/presentation/bort_metrics.dart`

Scale system. `BortTextRole` enum (per-role font factor) and `BortMetrics`:
`calculateSide()` derives the base square side from platform and app scale;
`fontSizeForSide()`, `textScaleForSide()`, `unit(factor)`;
`normalizeTextTheme()` rewrites a Material text theme to one font size.

### `lib/shared/presentation/control_row.dart`

`ControlRow` — horizontal row of round pult controls with enlargement;
`ControlRow.reserve()` computes the space a control claims at the screen edge
(used to inset headers).

### `lib/shared/presentation/frame.dart`

`FrameStyle(color, width)` — the shared bordered-frame style resolved from the
current palette.

### `lib/shared/presentation/help_label.dart`

`HelpLabel` — inline label that opens a help notice dialog.

### `lib/shared/presentation/pults/pulse.dart`

`Pulse` — animated pulsing ring overlay marking the recently touched control.

### `lib/shared/presentation/pults/pult_core.dart`

The pult (round radial control) model: `PultSpec` — one control descriptor
(icon, label, tap, optional `subs`/`subsBuilder`/`longSubs` children, selected
state); `PultState extends ChangeNotifier` — shared layout state (base side,
confirming control id via `setConfirming`); `PultScope` InheritedNotifier to
expose it; `PultSheetScope` for sheet-local state.

### `lib/shared/presentation/pults/pult_sheet.dart`

`showPultSheet()` — presents a set of `PultSpec` controls as a floating sheet
with its own radial layout; guards against double-open.

### `lib/shared/presentation/pults/pult_tick.dart`

`PultTick` — compact pult control for shift/timer start-stop actions.

### `lib/shared/presentation/pults/root_pult.dart`

`RootTabItem` (icon + label key) and `RootPult` — the corner radial button that
opens the root tab sheet.

### `lib/shared/presentation/stub_tab.dart`

`StubTab` — placeholder screen for an unimplemented tab.

### `lib/shared/presentation/widgets/block.dart`

`Block` — framed titled content block used across screens (header, padding,
palette-aware).

### `lib/shared/presentation/widgets/bort_field.dart`

`BortField` — themed text field with deferred commit: `onChanged` live callback,
`onCommit` persists on focus loss/submit, `onSubmitted` for explicit submit;
handles external value updates via `didUpdateWidget`.

### `lib/shared/presentation/widgets/confirm_dialog.dart`

`showConfirm()` — yes/no dialog returning `Future<bool>`.

### `lib/shared/presentation/widgets/dialog_frame.dart`

`DialogFrame` — the shared dialog shell (title, framed body, palette);
`DialogTitle` header; `FixedListViewport` for non-scrolling list sizing inside
dialogs.

### `lib/shared/presentation/widgets/link_text.dart`

`LinkText` — tappable styled text link.

### `lib/shared/presentation/widgets/notice_dialog.dart`

`showNotice()` — informational dialog.

### `lib/shared/presentation/widgets/progress_dialog.dart`

`ProgressToken extends ChangeNotifier` — worker reports `report(0..1)` and
`cancel()`; `ProgressDialog` renders it. Used by export/import and compaction.

### `lib/shared/presentation/widgets/screen_header.dart`

`ScreenHeader` — screen title row with a pult cluster (including optional
`exitLongSubs`), reserving space for the root pult.

### `lib/shared/presentation/widgets/wheel_picker.dart`

Wheel pickers: `WheelValuePicker` (generic), `WheelColumn` (values + optional
formatter), static `WheelValuePicker.showDurationWheelPicker` and
`showDateWheelPicker` dialogs, plus the dialog scaffolding.

## `lib/features/routines/`

### `lib/features/routines/domain/routine.dart`

Pure domain model (no Flutter import). `RoutineBlock` — one timer phase
(`prep`/`transit`/`work`/`idle`/`closeout`, `kinds` list): accumulator seconds,
optional `startedAt`, `timeEdited` mark; `secondsNowAt`, `start`, `pause`,
`setEditedTime` (zero clears the mark). `Routine` — id, name, `createdAt`,
blocks, `scheduledAt` due date, notice settings (`noticeBeforeSec`+`noticeSet`),
`flags`, `completed`, `sourceKey` (portable identity for export),
`fieldParents`, `lastBlockKind`; rules: `blockOf`, `startBlockAt`,
`pauseBlockAt`, `pauseRunningBlocksAt`, `completeAt`, `reopenAt`,
`isOverdueAt`, `noticeMoment()`. JSON round-trip both classes.

### `lib/features/routines/application/routine_access.dart`

`RoutineAccess` interface (extends `Listenable`) — the read/write contract other
features call: `findRoutine`, `findRoutineBySourceKey`, `createRoutine`,
`duplicateRoutine`, `writeSnapshot`, `renameRoutine`, `deleteRoutine`,
`setFlags`, `setSchedule`, `setNotice`/`clearNotice`, `attachToField` /
`detachFromField`, `setCompleted`, `setBlockTime`, `toggleBlock`, `pauseBlock`.
Every mutator takes the `JournalLayer` and appends its journal entry.

### `lib/features/routines/application/routine_commands.dart`

`RoutineCommands` (`routineCommandsProvider`) — cross-cutting user commands:
`toggleBlockWithShift` (mutex between shift and routine timers per settings),
`toggleShift`.

### `lib/features/routines/application/routine_dependencies.dart`

Typed callbacks wiring RoutineLayer to other features without a feature→feature
import: `RoutineFieldContext(Reader)` (active field/root), `RoutineFieldNameReader`,
`RoutineTraceCopier` (copy trace slots when duplicating a routine).

### `lib/features/routines/application/routine_layer.dart`

`RoutineLayer extends ChangeNotifier implements RoutineAccess` — the journal
projection for routines (type `routine`). Registers with `JournalLayer.init`;
`_applyEntry` replays create/rename/flags/schedule/block/field-attach bodies.
Maintains indexes (`_rebuildIndices`, field-parent index) and `migrateFieldParents`.
Snapshot persistence to `routine_layer.json` (deferred `_scheduleSave` /
`saveNow`). `OverdueScheduler` abstract (`refresh`/`cancel`) is invoked on
schedule changes; `duplicateRoutine` copies traces through the injected copier.
Malformed applied entries throw → journal-layer dead letter.

### `lib/features/routines/application/routine_repository.dart`

`RoutineRepository` port + `RoutineCache` (routines + journal position).

### `lib/features/routines/application/notification_manager.dart`

Keeps ongoing notifications in sync with live state: on each ticker tick updates
the shift notification (`_updateShift`) and the running-routine notification
(`_updateRoutine`) with elapsed time and a Stop action; dedupes by signature;
`dispose()` cancels both.

### `lib/features/routines/application/providers.dart`

`routineRepositoryProvider` (`JsonRoutineRepository`), `routineLayerProvider` —
builds `RoutineLayer` with the field/trace dependency callbacks resolved from
other feature providers.

### `lib/features/routines/data/json_routine_repository.dart`

`JsonRoutineRepository` — loads/saves `routine_layer.json` via atomic write;
records the journal position the snapshot represents; malformed file → empty
cache with a debug log (`_invalidCache`, `_logMalformedRoutine`).

### `lib/features/routines/presentation/routine_block_view.dart`

`RoutineBlockView` — one timer block row: live timer text, start/pause control,
editable time, edited-mark.

### `lib/features/routines/presentation/routine_card.dart`

`RoutineCard` — routine detail screen: name edit, flags pult, schedule and
notice pickers, block views, traces section, delete/duplicate actions. Pushed
by `AppActions.openRoutine`.

### `lib/features/routines/presentation/routine_flags.dart`

`buildFlagSubs()` — builds the pult sub-controls for routine flags
(urgent/emergency/important…).

### `lib/features/routines/presentation/routine_plate.dart`

`RoutinePlate` — compact routine tile for the routines list (name, running
block, quick start/stop pult).

### `lib/features/routines/presentation/routines_tab.dart`

`RoutinesTab` — the main tab: builds `_RoutineListModel`/`_RoutineListSection`
grouping routines by field ancestry, filters running routines, orders by recent
action; `_FieldPlate` renders the field navigation pult. Largest presentation
file of the feature.

### `lib/features/routines/presentation/timer_text.dart`

`TimerText` — self-ticking timer label (hmmss) driven by AppTicker.

## `lib/features/fields/`

### `lib/features/fields/domain/field_node.dart`

`FieldNode` — one field-tree node: id, name, parent ids (multi-parent),
`createdAt`, `sourceKey`; JSON round-trip.

### `lib/features/fields/domain/field_tree.dart`

`FieldTree` — pure static tree rules over a `Map<int, FieldNode>`: `canAttach`
(cycle check), `attach`, `detach`, `remove`, `isDescendant`.

### `lib/features/fields/application/field_access.dart`

`FieldAccess` interface — read surface other features use (nodes map, active
field id, root id).

### `lib/features/fields/application/field_layer.dart`

`FieldLayer extends ChangeNotifier implements FieldAccess` — journal projection
for field nodes (type `fieldNode`). `init()` registers with the journal;
`_applyEntry` replays create/rename/attach/detach/delete. `setActiveField`
tracks the currently browsed field; `createRootIfNeeded` seeds the tree root;
`createField`/`createNode`, `renameNode`, `attachNode`/`detachNode`,
`deleteNode` (reparenting policy), `isDescendant`. Snapshot to
`field_layer.json` with deferred save.

### `lib/features/fields/application/field_repository.dart`

`FieldRepository` port + `FieldCache` (nodes + journal position).

### `lib/features/fields/application/providers.dart`

`fieldRepositoryProvider` (`JsonFieldRepository`), `fieldLayerProvider`.

### `lib/features/fields/data/json_field_repository.dart`

`JsonFieldRepository` — atomic `field_layer.json` load/save with journal
position; malformed → empty cache + debug log.

## `lib/features/days/`

### `lib/features/days/presentation/days_tab.dart`

`DaysTab` — calendar tab over routines read through other features' providers
(no own layer): horizontally paged months (`_monthOf`, `_onScroll`), day cells
with `_Mark` status (scheduled/unfinished/completed from `scheduledAt`,
`completedAt`, running blocks), legend sheet, `_openDay` detail sheet,
`_createOnDay` creates a routine scheduled on the cell.

## `lib/features/traces/`

### `lib/features/traces/domain/trace.dart`

Trace models. `TraceKind` — `text`/`checklist`. `MediaKind` — `audio`, `photo`,
`video`, `geo`, `file` (`all`). `Trace` — id, kind, `slot` (named attachment
point on an object, e.g. a routine block), text, `items` (checklist rows),
`parents`/`children` (object links), `files` (media records), `fieldParents`,
`deleted` tombstone. `TraceItem` — checklist line with done mark and its own
parent/child links. `TraceFile` — one stored media file (path, media kind,
optional geo coordinates/address). JSON round-trip for all.

### `lib/features/traces/domain/geo_location.dart`

`GeoCoordinates` (lat/lon), `GeoAddress` (display name + coordinates).

### `lib/features/traces/application/trace_access.dart`

`TraceAccess` interface — create/update contract: `createText`,
`createChecklist`, `updateItems`, `attachFile` (each appends a journal entry).

### `lib/features/traces/application/trace_layer.dart`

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

### `lib/features/traces/application/trace_repository.dart`

`TraceRepository` port + `TraceCache` (traces + journal position).

### `lib/features/traces/application/providers.dart`

`traceLayerProvider`, `traceRepositoryProvider` (`JsonTraceRepository`),
`geoRepositoryProvider` (`GeolocatorGeoRepository`).

### `lib/features/traces/data/geo_repository.dart`

`GeoRepository` port — `watchPosition()`, `currentPosition()`,
`searchAddress()`. `GeolocatorGeoRepository` — geolocator-backed, requests
permission lazily, parses placemark results into `GeoAddress`.

### `lib/features/traces/data/json_trace_repository.dart`

`JsonTraceRepository` — atomic `trace_layer.json` load/save with journal
position; malformed → empty cache + log.

### `lib/features/traces/presentation/trace_field.dart`

`TraceField` — the trace section attached to a routine/card: lists traces by
slot, opens checklist/media/text editors. `TraceFieldActionsController` +
`TraceFieldActions` — the pult cluster for adding traces (photo, video, audio,
geo, file, text, checklist).

### `lib/features/traces/presentation/trace_media_row.dart`

`TraceMediaRow` — horizontal strip of a trace's media thumbnails.

### `lib/features/traces/presentation/screens/checklist_screen.dart`

`ChecklistScreen` — full-screen checklist editor: add/edit/toggle/delete items,
nested item relations, saves through `updateItems`.

### `lib/features/traces/presentation/screens/geo_picker.dart`

`showGeoPicker()` — map screen for geo traces: live position via
`GeoRepository`, tile sources (`_TileSource`, switchable), pan/zoom map
(`GeoMapPreview`), address search, saves a `geo` media file.

### `lib/features/traces/presentation/screens/media_viewer.dart`

`MediaViewer` — full-screen viewer for trace media (photo/video/audio/geo) with
navigation across a trace's files.

### `lib/features/traces/presentation/screens/windows_camera_capture.dart`

`captureWindowsCamera()` — Windows-only camera capture dialog (win32 camera
frame source) returning an `XFile`; fallback path for photo/video capture where
mobile pickers are absent.

### `lib/features/traces/presentation/services/audio_dialog.dart`

`showAudioDialog()` — record audio (record plugin) with level meter, then attach
as an `audio` trace file.

### `lib/features/traces/presentation/services/media_picker.dart`

`showMediaPicker()` — unified pick-and-attach entry: photo/video loops
(multi-pick), file pick, camera routing; each picked file goes through
`TraceAccess.attachFile`.

## `lib/features/settings/`

The settings feature owns the "bort" — the operational layer: shift and
bort-time accounting, theme/language/scale settings, drafts, install counters.

### `lib/features/settings/domain/bort_time.dart`

`BortTime` — continuous "bort" (on-duty) clock: `pulse()` marks activity,
`tick()` accumulates an active second, `stopNow()`, `checkDayBoundary()` closes
a day, `dayStartBefore(now)` midnight helper; JSON state, `reset()`.

### `lib/features/settings/domain/field_shift_state.dart`

`FieldShiftState` — shift state for one field: on/off, started-at, accumulated
seconds, edited mark; JSON round-trip.

### `lib/features/settings/domain/shift_accounting.dart`

Pure shift math: `ShiftDailyTotal(dayStart, seconds)`; `ShiftAccounting` —
`secondsAt()` live value, `closeDay()` splits running shift at a day boundary
with `_capDay` sanity cap.

### `lib/features/settings/domain/time_series.dart`

`TimeSeries` — per-field monthly totals history (bort/shift seconds per day):
`addDay`, `daysFor`, `lastMonth`, `pruneBefore`, deferred save; `MonthTotals`.

### `lib/features/settings/domain/time_series_repository.dart`

`TimeSeriesRepository` port — load/save the series document.

### `lib/features/settings/application/operational_access.dart`

`OperationalAccess` interface — what other features need: `nextMediaIndex`,
`nextExportIndex`, `applySeriesMonth`, `setLastExportId`, `setLastRereadId`.

### `lib/features/settings/application/operational_layer.dart`

`OperationalLayer extends ChangeNotifier implements OperationalAccess` — the
central settings/operational store (`operational_layer.json`). Composes
`BortTime`, `FieldShiftState` per field, `TimeSeries`, `DraftsStore`,
`InstallStore`, `ThemeStore`. Exposes palette getters (`bg`, `fg`, `mid`,
signals), language, scale, left-handed flag, night/auto theme, button-label and
shift settings. Journal-backed parts: `attachJournal` + `_applySeriesEntry`
replay series-month entries (`JournalType.actor/bort`); `tickBort()` per ticker
tick; shift start/stop (`stopShift`, day-boundary recording
`_recordShiftDay`/`_recordBortDay`); `pulseBort`. Not a full projection — most
settings persist outside the journal.

### `lib/features/settings/application/providers.dart`

`operationalLayerProvider`.

### `lib/features/settings/data/bort_file.dart`

`BortFile` — atomic load/save of the operational settings JSON with a deferred
save timer.

### `lib/features/settings/data/drafts_store.dart`

`DraftsStore` — unfinished text drafts keyed by object/slot, plus sent marks;
persisted separately from journal-backed traces.

### `lib/features/settings/data/install_store.dart`

`InstallStore` — device identity (`deviceId` via device_info_plus, `firstRunUnixSec`)
and monotonic counters (`nextMediaIndex`, `nextExportIndex`) used by export and
attachment naming.

### `lib/features/settings/data/json_time_series_repository.dart`

`JsonTimeSeriesRepository` — atomic JSON persistence for the series document.

### `lib/features/settings/data/theme_store.dart`

`ThemeStore` — resolves palettes (default/custom, day/night), migrates legacy
color keys, `colorToHex`. Feeds `OperationalLayer` palette getters.

### `lib/features/settings/presentation/action_dialog.dart`

`showTimeHistory()` — dialog of time-accounting history: per-month day grids
from `TimeSeries` (`_SeriesUi`), live shift/bort values.

### `lib/features/settings/presentation/rubka_appearance.dart`

`RubkaAppearance` — appearance panel: theme choice, custom colors, scale slider,
night/auto switches, language selection.

### `lib/features/settings/presentation/rubka_columns.dart`

`RubkaColumns` / `RubkaSectionDivider` — two-column layout scaffold for Rubka
panels.

### `lib/features/settings/presentation/rubka_control.dart`

`RubkaControl` — main control panel: shift row, journal actions, links to other
Rubka panels.

### `lib/features/settings/presentation/rubka_permissions.dart`

`RubkaPermissions` — platform permission status and request UI (notifications,
location), `_PermEntry` rows.

### `lib/features/settings/presentation/shift_row.dart`

`ShiftRow` — live shift timer row with start/stop control and manual edit.

## `lib/features/export_import/`

### `lib/features/export_import/domain/import_manifest.dart`

Parsing of the exported state manifest into plain records: `ImportManifest` —
`parseRoutine`, `parseSeries`; `ParsedRoutine`/`ParsedBlock`,
`ParsedTrace`/`ParsedItem`/`ParsedFile`, `ParsedMonth`. Validation lives here so
the service stays transport-focused.

### `lib/features/export_import/application/dlo_archive.dart`

`DloArchive.encode(...)` — serializes unresolved projection failures and import
conflicts into one JSON diagnostic document (hand-off artifact, not a sync
format).

### `lib/features/export_import/application/export_context.dart`

`ExportContext` — bundle of all layers an export needs (journal, routines,
fields, traces, operational); `exportContextProvider` composes it.

### `lib/features/export_import/application/import_archive_reader.dart`

`ImportArchiveReader` port + `ImportArchiveEntry(name, bytes)` — read entries of
an archive file.

### `lib/features/export_import/application/import_media_repository.dart`

`ImportMediaRepository` port — `save(fileName, bytes)` → local path, `delete`.

### `lib/features/export_import/application/import_service.dart`

`ArchiveImportService` — the import engine. `importArchives()` dispatches per
file: `_importZip` (state ZIP: manifest → routines/fields/traces/series applied
in one journal transaction with media extraction and rollback `_rollback`) and
`_importJournalCopy` (journal.ndjson archive: identity-preserving copy through
`JournalLayer.importEntry`, conflicts recorded for review). `ImportResult`
counters with `merge`. `_applyParsed` writes parsed entities as journal entries.

### `lib/features/export_import/application/journal_archive_format.dart`

`JournalArchiveFormat` — the journal-copy archive contract: `encodeManifest`,
`encodeEvents` (one JSON per line with position/origin/seq),
`encodeMediaIndex`; strict `decode` with structural validation.
`JournalArchiveData`/`JournalArchiveMedia`.

### `lib/features/export_import/application/journal_compactor.dart`

`JournalCompactor.compact(...)` — user-invoked compaction: snapshots current
state, rebuilds the journal from feature layers, refuses while unresolved DLO
protects source entries; `CompactResult` with sizes and idempotency info.

### `lib/features/export_import/application/providers.dart`

`importArchiveReaderProvider` (`ZipImportArchiveReader`),
`importMediaRepositoryProvider` (`LocalImportMediaRepository`),
`archiveImportServiceProvider`, `incomingArchivePathsProvider` (queue fed by the
Android share target).

### `lib/features/export_import/application/report_json.dart`

`ReportJson` — builds the export manifest body: `buildFields`, `buildSeries`,
`buildRoutine` (blocks, traces with files, field links) from live layers.

### `lib/features/export_import/data/local_import_media_repository.dart`

`LocalImportMediaRepository` — writes imported media under the media directory,
collision-safe naming; `delete` for rollback.

### `lib/features/export_import/data/zip_import_archive_reader.dart`

`ZipImportArchiveReader` — unzips and returns all entries in memory.

### `lib/features/export_import/presentation/dlo_report.dart`

`buildDloCopy(journal)` — collects unresolved failures/conflicts, encodes via
`DloArchive`, saves to Downloads for hand-off.

### `lib/features/export_import/presentation/import_conflict_dialog.dart`

`ImportConflictDialog` — shows existing vs incoming entry bodies;
`ImportConflictChoice(resolution)` returns `keep_existing` / `choose_new` /
`merge` / `dead_letter`.

### `lib/features/export_import/presentation/incoming_archive_handler.dart`

`IncomingArchiveHandler` — app-root widget that drains
`incomingArchivePathsProvider` (files opened from outside) and runs
`runArchiveImport()` with progress and conflict dialogs.

### `lib/features/export_import/presentation/report.dart`

`ReportBuilder` — export entry points: `build` (state ZIP), `buildFullCopy`
(journal-copy ZIP), `buildSingle`/`buildSelected` (single routine or selection)
→ `_buildAndShare` (share sheet / Downloads). Heavy work runs in isolates
(`_buildArchiveIsolate`, `_buildJournalCopyIsolate`).

### `lib/features/export_import/presentation/rubka_data.dart`

`RubkaData` — Rubka's data panel: DB/media size, media list, export/import
actions, journal compaction (`_compress` surfaces errors), projection-failure
inspection and retry, import-conflict review. Largest file of the feature.

### `lib/features/export_import/presentation/rubka_tab.dart`

`RubkaTab` — root tab assembling Rubka panels (control, data, appearance,
columns, permissions) behind `ScreenHeader`.
