# Architecture

This document describes the implementation currently present in the repository.
It is not a specification of planned features. Polyrutina is a local-first
Flutter application for routines, traces, and field work. Android and Windows
are the currently exercised platforms; server synchronization is not
implemented. The ZIP archive is the manual exchange and merge mode. Domain
terms are defined in [`GLOSSARY.md`](GLOSSARY.md); the journal row format is
in [`JOURNOPS.md`](JOURNOPS.md).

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
| `tools/` | Developer-only Dart entry points (e.g., the `nightscribe` test-data generator); not shipped with the app. |
| `test/` | Unit and widget tests, organized around the source modules. |
| `MD/` | Project documentation; `MD/_INBOX.md` is the register of incoming corrections for `.md` files. |

For a file-by-file inventory of the current `lib/` tree, see
[`LIBRARY_MAP.md`](LIBRARY_MAP.md).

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
advances, even when off-screen.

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
Schema upgrades assign existing rows the database's local origin and use
their SQLite IDs as sequences without changing event bodies.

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

## Projection failures and recovery

When applying a journal entry fails, the repository records a dead letter.
If the failing entry is **not** marked as `JournalFlag.disputable`, the
projection is marked degraded and pauses in one SQLite transaction. If it
**is** disputed, the dead letter is recorded for the DLO, but the projection
neither degrades nor pauses; its cursor advances past the failed row.

For blocked (non-disputed) projections, the original journal entry is left
unchanged. Only the affected projection pauses; independent projections
continue. Rubka's data panel displays the event key and failure reason and
offers an ordered rebuild of that projection from the journal. Failure state
is cleared only after replay reaches the latest journal entry. Unresolved
failures prevent compaction or deletion of their source entries.

The trace projection is lenient: an unrecognized trace action is a no-op (see
[`GLOSSARY.md`](GLOSSARY.md) for the lenient-path term). `FieldLayer` and
`RoutineLayer` remain strict; an unrecognized field or routine action throws
and yields a dead letter.

A planned extension records each no-op as a diagnostic entry (projection,
source row id, `origin_key.seq`, action, event and recording times, stage
`noop`) without changing the projection health: no degradation, no cursor
pause, no compaction block; entries are deduplicated by projection, source
row, and action, and are exported in a separate DLO section. The task is in
progress (see `ROADMAP.md`).

## DLO and conflict export

Unresolved projection failures and unresolved import conflicts are exported
together as one JSON document:

- `../lib/features/export_import/application/dlo_archive.dart` defines
  `DloArchive.encode`, which serializes failures (source journal id, source
  key, projection, stage, error, failed-at, attempts) and conflicts (existing
  and incoming bodies, keys, times, flags, types, created-at).
- `../lib/features/export_import/presentation/dlo_report.dart` defines
  `buildDloCopy`, which writes the JSON into `exports/` and hands it to the
  system share sheet.
- `RubkaData._exportDlo` calls `buildDloCopy`; the JSON is a diagnostic and
  hand-off artifact, not a sync format.

Import conflicts are reviewed one at a time in
`../lib/features/export_import/presentation/import_conflict_dialog.dart`, which
returns an `ImportConflictChoice` with one of `keep_existing`, `choose_new`,
`merge`, or `dead_letter`. `JournalLayer.resolveImportConflict` writes an
`importResolution` journal event and reloads resolution overrides; a
`dead_letter` resolution leaves `resolved_at` NULL so the conflict stays
visible. The `merge` resolution requires a caller-supplied merged body.

## Archive exchange

The ZIP archive is the manual exchange and merge mode. Individual routines,
individual fields and branches, and the full state are exported and imported;
repeat import is protected by source key; simultaneous edits are not merged,
and conflicts are reviewed one at a time. The archive does not transfer the
source installation identity or allocator state: import creates local journal
rows with the receiving database's origin. The journal-copy archive preserves
source event keys for diagnostics and hand-off, not for history
synchronization. Local secrets and allocator state are never exported.

## Main domain projections

- **Routines** contain named work blocks, timer state, scheduling/completion
  data, flags, and links to field nodes. `RoutineLayer` maintains lookup
  indexes, applies routine journal entries, and coordinates notifications.
  `duplicateRoutine()` accepts an optional `createdAt` to facilitate
  historical test data generation.
- **Fields** are nodes in a directed acyclic graph. A node may have multiple
  parents; `FieldTree` owns attach/detach and cycle checks. The layer maintains
  the graph and the currently selected field.
- **Traces** represent text, checklist, or media-related observations. Traces
  can link to routines and fields. Media files are referenced by trace metadata
  and stored separately on disk. `TraceLayer` treats unrecognized trace actions
  as no-ops (forward compatibility) rather than throwing projection failures.
  A tick-list is planned as a new trace kind, embedded in a routine and
  attached to slots, including the description; it is to allow several named
  and commentable time-point lists (see `ROADMAP.md`).
- **Operational settings** manage appearance, interface options, shift
  accounting, operational time boundaries, and settings persistence.

The routines, fields, and traces layers are separate projections over the
journal. Their domain models and application operations belong to their
respective feature.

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