# Architecture

This document describes the implementation currently present in the repository.
It is not a specification of planned features. Polyrutina is a local-first
Flutter application for routines, traces, and field work. Android and Windows
are the currently exercised platforms. The ZIP archive is the manual exchange
and merge mode; server synchronization is in design (see [`SYNC.md`](SYNC.md)),
and real-time collaboration is the next stage after it. Domain terms are
defined in [`GLOSSARY.md`](GLOSSARY.md); the journal row format is in
[`JOURNOPS.md`](JOURNOPS.md); the artel philosophy is in [`ARTEL.md`](ARTEL.md).

## Technology and entry point

- Flutter and Dart; package constraints are in [`../pubspec.yaml`](../pubspec.yaml).
- Riverpod provides application-wide dependencies and reactive state.
- Drift/SQLite stores the append-oriented journal. JSON files store layer
  snapshots and operational settings.
- `../lib/main.dart` creates the root `ProviderScope` and initializes the app.
  Initialization opens the journal, loads operational settings and traces,
  loads fields and routines, attaches journal projections, then starts journal
  observation and notification scheduling.

## Source layout

| Path | Responsibility |
| --- | --- |
| `lib/core/` | Shared infrastructure: journal, database, localization, ticker, and app-level services. |
| `lib/features/<feature>/domain/` | Feature-owned models and domain rules. |
| `lib/features/<feature>/application/` | Feature layers, commands, ports, and Riverpod providers. |
| `lib/features/<feature>/data/` | Implementations of feature-owned persistence and external-service ports. |
| `lib/features/<feature>/presentation/` | Screens and feature UI. |
| `lib/shared/` | Reusable UI, layout, formatting, navigation, and presentation helpers. |
| `tools/` | Developer-only Dart entry points (e.g., the `nightscribe` test-data generator, the `go.dart` starter); not shipped with the app. |
| `test/` | Unit and widget tests, organized around the source modules; quarantined invalid tests live under `test/_invalid/`. |
| `MD/` | Project documentation; `MD/_INBOX.md` is the register of incoming corrections for `.md` files. |

For a file-by-file inventory of the current `lib/` tree, see
[`LIBMAP.md`](LIBMAP.md).

Features own their domain and data code. A feature's `domain/` and `data/`
layers should not depend on another feature; domain code should not import
Flutter. These boundaries are checked by
[`feature_boundaries_test.dart`](../test/architecture/feature_boundaries_test.dart).

## State and data flow

Riverpod providers construct application services and expose them to widgets.
The main UI observes `ChangeNotifier`-based layers, while feature providers
expose interfaces where a consumer should not depend on a concrete
implementation.

For journal-backed data, the normal flow is:

1. A user action calls an application-layer operation.
2. The operation appends a typed JSON entry to the journal. The `log()` method
   accepts an optional `time` parameter, allowing test harnesses to inject
   historical timestamps; the mutating operations of the feature layers expose
   it through their own optional `at` parameter and pass `time: at`.
   Production UI omits it and defaults to the wall clock.
3. `JournalLayer` pumps new entries to registered projections.
4. The owning feature layer applies entries of its registered types, updates
   its in-memory model and notifies listeners.
5. The UI rebuilds from the updated layer.

`JournalLayer` tracks a cursor for each registered projection. Transactions
defer the journal pump until the outer transaction completes. The periodic
ticker updates time-dependent displays; routine timer values are derived from
timestamps rather than persisted as a stream of per-second updates.

Data changes can also be signaled outside the layer-listener path:
`dataRefreshTickProvider` (`../lib/core/application/providers.dart`) carries a
counter with the `bumpDataRefresh` helper; the incoming-archive import handler
(`../lib/features/export_import/presentation/incoming_archive_handler.dart`)
bumps it after a root-level archive import, and listeners such as the Rubka
data panel refresh their size and conflict-count views when the tick
advances, even when off-screen. `calendarTodayTickProvider` is a similar
signal: it asks the calendar to jump to today's month (back/Escape on the
calendar tab, month title tap).

## Journal and persistence

The journal row format — columns, the immutable `origin_key.seq` event key,
and sequence allocation — is specified in [`JOURNOPS.md`](JOURNOPS.md). Local
SQLite IDs remain the ordering key and projection cursor. `JournalRepository`
is the storage interface; `DriftJournalRepository` assigns sequence values
and inserts rows in the same SQLite transaction. Drift opens the database in
a background isolate and uses SQLite WAL mode.

The local origin is owned by the database lineage. Android protects its UUID
with an Android Keystore key and keeps the encrypted value in the no-backup
app directory; Windows stores it as a per-user Generic Credential in Windows
Credential Manager. The database stores a fingerprint to detect a missing or
changed protected identity, and startup fails explicitly on mismatch rather
than reassigning existing entries. A new empty database receives a fresh
origin, even when Windows retains a credential from a removed database.
Pre-release database compatibility is dropped: the schema is whatever the
current code defines; on `onUpgrade` from an old schema a `StateError` is
thrown with advice to recreate the database. A fresh database starts with the
current schema; there is no migration path from older versions.

The journal is the source of replayable routine, field, and trace changes.
Feature repositories also persist JSON snapshots to speed up startup:

- routines: `routine_layer.json`
- fields: `field_layer.json`
- traces: `trace_layer.json`
- journal projection cursors: `journal_layer.json`
- operational settings and related state: `operational_layer.json`

Snapshots record the journal position they represent. When a snapshot is
missing, invalid, or requires replay, its projection is rebuilt from journal
entries. Snapshot writes use atomic JSON file replacement. Media content is
stored as files rather than as journal payloads; trace records refer to those
files.

Operational settings, shift state, drafts, and time-series history are
persisted separately from routine/field/trace projections. These settings are
not journal projections, though some operational actions also write journal
entries where appropriate.

## Projection failures and diagnostics

Nothing blocks. There is no degraded-projection state, no pause, and no retry
operation: a projection that meets a problem records a diagnostic and
continues.

When applying a journal entry throws or the row body is unreadable, the
journal layer marks that row with `JournalFlag.disputable` in one SQLite
transaction with the diagnostic record, records a diagnostic with
`kind = disputable`, and skips the row on subsequent pumps; the cursor
advances past it. The original journal entry is left unchanged.

An unrecognized action in any of the three projections is recorded as a
diagnostic with `kind = noop` and the action name; projection state is not
changed, the cursor is not paused, and compaction is not blocked. All three
projections — `TraceLayer`, `FieldLayer`, `RoutineLayer` — follow this lenient
path; a damaged body still throws and is marked `disputable`.

An action whose author lacks the role for it, or whose target is not owned by
the confirming party, is muted and disputed: it is not applied and is recorded
as a `disputable` diagnostic with the reason (do mute & dispute). Roles are
applied by the projection from signed role events in the journal; the server
rejects by signature, not by role.

Diagnostics live in the repurposed `journal_dead_letters` table (`kind`,
`action`, source key and flags, projection, stage, error, failed-at); the
table name is historical and individual records are diagnostic. They are read
through `JournalRepository.listDiagnostics` and exposed through
`JournalLayer.diagnostics`, `disputableCount`, `noopCount`, and the
`affectedByDisputable` set parsed from `disputable` bodies by type (routine,
field node, trace); an unreadable body contributes nothing.

Rows marked `disputable` are preserved through compaction: collected before
`clearEntries()` and re-inserted through `insertWithIdentity` with their
original `origin_key` and `seq`; a conflict or exception is reported in
`preserveErrors` and does not abort compaction. Compaction is not blocked by
diagnostics or by unresolved import conflicts, because conflicts are
self-sufficient (`existing_*` columns).

`JournalType` identifiers: trace 0, routine 1, timer 2, actor 3, bort 4,
field 5, template 6, import 7, dispute 8. `field` (was `fieldNode`) and
`import` (was `importResolution`) are renamed; `dispute` is new (server sync
conflicts).

## DLO and conflict export

Diagnostics and unresolved import conflicts are exported together as one JSON
document, DLO version 2, with three sections that are always present and empty
when there is nothing to report:

- `disputable` — diagnostic records of `kind = disputable` (source journal id,
  source key, projection, stage, error, failed-at, attempts, flags, type,
  body);
- `conflicts` — unresolved import conflicts (existing and incoming bodies,
  keys, times, flags, types, created-at);
- `noop` — diagnostic records of `kind = noop` with the unknown `action`;
  `correction` is derived from the source row's flags.

`../lib/features/export_import/application/dlo_archive.dart` defines
`DloArchive.encode`; `../lib/features/export_import/presentation/dlo_report.dart`
defines `buildDloCopy`, which writes the JSON into `exports/` and hands it to
the system share sheet; `RubkaData` calls it from the `journal-dlo` pult. The
JSON is a diagnostic and hand-off artifact, not a sync format.

Import conflicts are reviewed one at a time in
`../lib/features/export_import/presentation/import_conflict_dialog.dart`, which
returns an `ImportConflictChoice` with one of `keep_existing`, `choose_new`,
`merge`, or `dead_letter`. `JournalLayer.resolveImportConflict` writes an
`importResolution` journal event with `resolvedBy` and the `JournalFlag.correction`
flag and reloads resolution overrides; a `dead_letter` resolution leaves
`resolved_at` NULL so the conflict stays visible. The `merge` resolution
requires a caller-supplied merged body.

## Archive exchange

The ZIP archive is the manual exchange and merge mode. Individual routines,
individual fields and branches, and the full state are exported and imported;
repeat import is protected by source key; simultaneous edits are not merged,
and conflicts are reviewed one at a time. The archive does not transfer the
source installation identity or allocator state: import creates local journal
rows with the receiving database's origin. The journal-copy archive preserves
source event keys for diagnostics and hand-off, not for history
synchronization. Local secrets and allocator state are never exported.

Field import restores the field tree always when `fields` are present; an
imported root becomes a regular field, and the application root is neither
reused nor renamed. Journal-copy import reports layer deltas (routines, fields,
traces by kind, media by kind) instead of zeros, and import progress is
reported in 5% sections of the rows.

## Server synchronization (in design)

Server synchronization is in design; the whitepaper, requirements, and open
decisions are in [`SYNC.md`](SYNC.md); the contract and schema are in
[`SYNC_API.md`](SYNC_API.md). In brief: the server is the source of truth for
the shared journal and stores an append-only event log; it assigns a global
sequence while keeping each event's `origin_key.seq`, and clients pull by
cursor and mark a local event synchronized by the presence of the global key.
The server has two roles: the archivist (history from birth, raw events, month
blocks) and the herald (operational projections and snapshots). Devices sign
events with an Ed25519 key; role changes are signed journal events; artels are
isolated by `artel_id`; media lives in MinIO. There is no LWW and no CRDT: both
conflicting facts stay in the journal; a conflicting incoming event is muted
and disputed, and the server writes a `dispute` event signed with the server
key.

## Main domain projections

- **Routines** contain named work blocks, timer state, scheduling/completion
  data, flags, repeat series, and links to field nodes. `Routine` carries
  `repeatPeriodSec`, `repeatUntil`, `lastAnsweredTick`, and `snoozeUntil`;
  ticks are derived from `scheduledAt` and the period (`lastTickAt`,
  `nextPendingTick`, `missedCountAt`, `isOverdueAt`, `noticeMoment`). The
  repeat/tick journal events are `set_repeat`, `clear_repeat`, `answer_tick`,
  and `snooze_tick`; `set_notice`/`clear_notice` are legacy and fall to
  `reportNoop`. `set_schedule` at `null` clears `lastAnsweredTick` and
  `snoozeUntil` while keeping the period; at a past moment it answers the tick
  by `lastTickAt(e.time)`. «Ок» answers the last tick only; snooze re-notifies
  and does not answer. `duplicateRoutine()` copies neither the period nor the
  date, and accepts an optional `createdAt`.
- **Fields** are nodes in a directed acyclic graph. A node may have multiple
  parents; `FieldTree` owns attach/detach and cycle checks. The layer maintains
  the graph and the currently selected field.
- **Traces** represent text, checklist, or media-related observations. Traces
  can link to routines and fields. Media files are referenced by trace metadata
  and stored separately on disk. Like fields and routines, traces follow the
  lenient path: an unrecognized action is a `noop` diagnostic, a damaged body
  marks the row `disputable`. A tick-list (сечки) is a planned trace kind,
  embedded in a routine and attached to slots, including the description; the
  model, editor, block, plate chip, export, and defaults are agreed as the next
  commit's plan (see `ROADMAP.md`).
- **Operational settings** manage appearance, interface options, shift
  accounting, operational time boundaries, and settings persistence. The series
  projection follows the common policy (unknown action → `reportNoop`, damaged
  body throws); known non-series actor actions are silently skipped.

The routines, fields, and traces layers are separate projections over the
journal. Their domain models and application operations belong to their
respective feature.

## Interface infrastructure

- **Root pult and pult sheet.** `RootPult` was removed; the root button is a
  plain `Pult` (`Icons.dashboard`, `selected` while the tab sheet is open) in
  `../lib/main.dart`. The sheet is an `OverlayEntry` in the root overlay with an
  explicit `OverlayState` (`showPultSheet`, `closePultSheet`), a translucent
  barrier, and a top inset from `smallSide`. A confirm pult closes the sheet
  before showing the confirmation dialog; `showConfirm` runs on the root
  navigator context and `onTap` fires only after «ok». `PultSpec` carries
  `confirmTitle`/`confirmSubtitle`/`confirmLabel`/`cancelLabel`, `disabled`,
  and `sign`.
- **Signal borders and glyphs.** A selected or confirming pult takes the
  counter-signal middle ring; `LinkText` takes an inner counter-signal rim
  (1.5×, without growing the plate).
- **Icons and catalogue.** `icon_contexts.dart` was removed (the icon catalogue
  is gone); `rubka_tech.dart` is currently a placeholder («потрачено»). Flag
  icons live in `routine_flags.dart` (`urgent` → `Icons.flag`, `emergency` →
  `Icons.local_fire_department`, `important` → `Icons.star`, `complex` →
  `Icons.fitness_center`); `busted` is not in the routine menu; `disputable` is
  a journal mark and does not enter the pult. App icon choice is deferred;
  tally icon contexts were planned and are to be re-added when the catalogue
  returns.
- **Paths and links.** `LinkText` gained `color`/`bgColor`, `plain`,
  `onLongPress`, and `truncate`; the tap area is the plate body only.
  `LinkPath` wraps plain links with ellipsis and a gap of `caption * 0.1`.
- **Dialog buttons.** `ActionRow` wraps buttons full-width; the dangerous or
  interrupting action is far from the thumb, the obvious one close, the middle
  in between; only the dangerous and irreversible action is signalled.
- **Blocks.** `Block` is a `StatefulWidget` with a `bottomStrip` slot and body
  measurement; the trailing column is capped to header + body only when that
  cap is not less than the natural mosaic height (exact measurement via
  `_trailingKey`/`_trailingNaturalHeight`).
- **Days and routines tabs.** `days_tab.dart` draws the number row through
  `PultMosaic` (category marks and flag counters, no labels), repeat corners
  through `CustomPaint`, flags as `LinkText` chips, the deleted counter as a
  cross last, the legend as a centred `Wrap`, and the «today» section grouped
  by field path with `LinkPath`, full-width outside `calendarWidth`. The
  calendar jumps to today on `calendarTodayTickProvider`.
  `routines_tab.dart` shows the path to the first visible routine
  (`LinkPath`), tracks the first visible routine by scroll keys, renders branch
  plates as plain `LinkText`, and routes «burn» through `PultSpec.confirmTitle`.
- **Notifications.** `NotificationService` defines `actionAck`,
  `actionSnooze15`, and `actionSnooze60`; overdue notices carry labels from
  `i18n`. `main.dart` handles shade actions (`_applyShadeAction`), shows the
  missed-tick count in the body when `N > 1`, shows the alpha label from
  `PackageInfo`, and closes the pult sheet on back/Escape.
- **Permission toggles.** Four flags in `OperationalLayer`:
  `notificationsEnabled`, `cameraEnabled`, `microphoneEnabled`,
  `geolocationEnabled` (default true; persisted in `operational_layer.json`).
  Gates: `NotificationService.enabled` (at disable — `cancelAll()`, the OS
  permission is not revoked; `cancel*` not gated); `media_picker` (camera),
  `audio_dialog` (microphone), `geo_picker` (geolocation). `RubkaPermissions`
  shows a two-state checkbox (`enabled && granted`); a tap toggles the flag;
  the UX mechanism (request/settings on enabling without an OS permission;
  long press → system settings) is not yet applied.
- **Tooling.** `tools/go.dart` is the single starter (`check`, `prepare`,
  `build`, `quarantine`, `full`); audits are under `tools/audit/`; nightscribe
  under `tools/nightscribe/`; see [`../tools/TOOLS.md`](../tools/TOOLS.md) and
  [`../tools/nightscribe/NIGHTSCRIBE.md`](../tools/nightscribe/NIGHTSCRIBE.md).

## Domain model and relationships

The diagram shows logical relationships, not relational database foreign-key
constraints. Cross-object links are stored as IDs in the owning models.

```mermaid
flowchart LR
  Journal[(SQLite journal)] --> RoutineProjection["RoutineLayer projection"]
  Journal --> FieldProjection["FieldLayer projection"]
  Journal --> TraceProjection["TraceLayer projection"]
  RoutineProjection --> Routine["Routine"]
  FieldProjection --> Field["FieldNode"]
  TraceProjection --> Trace["Trace"]

  Routine -->|contains| Blocks["RoutineBlock list"]
  Routine -->|repeat series| Repeat["period / ticks / snooze"]
  Routine -->|fieldParents IDs| Field
  Field -->|parents and children IDs; DAG| Field
  Trace -->|parents IDs| Routine
  Trace -->|parent and child IDs| Trace
  Trace -->|fieldParents IDs| Field
  Trace -->|contains| Items["TraceItem list"]
  Trace -->|contains metadata| Files["TraceFile list"]
  Files -->|path| Media["Media files on disk"]

  Settings["OperationalLayer and JSON state"] --> Shift["Shift state"]
  Settings --> Series["Time-series totals"]
  Journal -. "some operational actions" .-> Settings