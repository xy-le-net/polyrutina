# Architecture

This document describes the implementation currently present in the repository.
It is not a specification of planned features. Polyrutina is a local-first
Flutter application for routines, traces, and field work. Android and Windows
are the currently exercised platforms; server synchronization is not
implemented.

## Technology and entry point

- Flutter and Dart; package constraints are in [`pubspec.yaml`](pubspec.yaml).
- Riverpod provides application-wide dependencies and reactive state.
- Drift/SQLite stores the append-oriented journal. JSON files store layer
  snapshots and operational settings.
- `lib/main.dart` creates the root `ProviderScope` and initializes the app.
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
| `test/` | Unit and widget tests, organized around the source modules. |

For a file-by-file inventory of the current `lib/` tree, see
[`LIBRARY_MAP.md`](LIBRARY_MAP.md).

Features own their domain and data code. A feature's `domain/` and `data/`
layers should not depend on another feature; domain code should not import
Flutter. These boundaries are checked by
[`feature_boundaries_test.dart`](test/architecture/feature_boundaries_test.dart).

## State and data flow

Riverpod providers construct application services and expose them to widgets.
The main UI observes `ChangeNotifier`-based layers, while feature providers
expose interfaces where a consumer should not depend on a concrete
implementation.

For journal-backed data, the normal flow is:

1. A user action calls an application-layer operation.
2. The operation appends a typed JSON entry to the journal.
3. `JournalLayer` pumps new entries to registered projections.
4. The owning feature layer applies entries of its registered types, updates
   its in-memory model and notifies listeners.
5. The UI rebuilds from the updated layer.

`JournalLayer` tracks a cursor for each registered projection. Transactions
defer the journal pump until the outer transaction completes. The periodic
ticker updates time-dependent displays; routine timer values are derived from
timestamps rather than persisted as a stream of per-second updates.

## Journal and persistence

The SQLite `journal` table has an auto-increment local ID, origin-registry
reference, per-origin integer sequence, Unix timestamp, integer type, flags
bitmask, and JSON body. The immutable event key is `origin_key.seq`, with a
period separator and a 20-digit zero-padded sequence. Local SQLite IDs remain
the ordering key and projection cursor. `JournalRepository` is the storage
interface; `DriftJournalRepository` assigns sequence values and inserts rows
in the same SQLite transaction. Drift opens the database in a background
isolate and uses SQLite WAL mode.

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

When applying a journal entry fails, the repository records a dead letter and
marks that projection degraded in one SQLite transaction. The original journal
entry is left unchanged. Only the affected projection pauses; independent
projections continue. Rubka's data panel displays the event key and failure
reason and offers an ordered rebuild of that projection from the journal.
Failure state is cleared only after replay reaches the latest journal entry.
Unresolved failures prevent compaction or deletion of their source entries.

## Main domain projections

- **Routines** contain named work blocks, timer state, scheduling/completion
  data, flags, and links to field nodes. `RoutineLayer` maintains lookup
  indexes, applies routine journal entries, and coordinates notifications.
- **Fields** are nodes in a directed acyclic graph. A node may have multiple
  parents; `FieldTree` owns attach/detach and cycle checks. The layer maintains
  the graph and the currently selected field.
- **Traces** represent text, checklist, or media-related observations. Traces
  can link to routines and fields. Media files are referenced by trace metadata
  and stored separately on disk.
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
```

| Model | Important state and links |
| --- | --- |
| `Routine` | Integer ID, name, flags, schedule/notice and completion state, `sourceKey`, field-parent IDs, and a list of timer blocks. |
| `RoutineBlock` | Kind (`prep`, `transit`, `work`, `idle`, or `closeout`), accumulated seconds, optional start timestamp, and edited-time state. A non-null start timestamp means the block is running. |
| `FieldNode` | Integer ID, name, parent IDs, child IDs, and root marker. Links are maintained in both directions and must remain acyclic. |
| `Trace` | Kind (`text` or `checklist`), slot, text, checklist items, parent/child IDs, field-parent IDs, file metadata, and deleted state. |
| `TraceItem` | Checklist text and completion state, with optional parent/child links. |
| `TraceFile` | Media kind, local path and display name; geo entries may also contain coordinates and accuracy. The media bytes are stored separately. |
| Shift and time series | Operational state and daily/monthly totals stored by the settings layer rather than as routine/field/trace projections. Some operational actions also have journal entries. |

Routine block values are calculated from accumulated seconds and the start
timestamp; there is no per-second journal update. Completing a routine pauses
its running blocks. Field relationships may have multiple parents, but cycles
are rejected. Trace parent IDs are object links used by the trace layer, while
`fieldParents` explicitly refer to field nodes.

For task-oriented navigation through the visible app, see
[`UI_FLOWS.md`](UI_FLOWS.md).

## Export and import

Export builds a ZIP archive containing:

- `data.json` — versioned structured data for routines, fields, and supported
  series;
- `report.txt` — a human-readable report;
- `media/` — media files referenced by exported data.

Archive creation runs off the UI isolate. Import reads the manifest and
structured data, skips routines already present by source key, extracts media
needed by new routines, and applies journal changes in a transaction. If
import fails, extracted media is rolled back. This archive workflow is the
implemented manual transfer mechanism; it is not background or server sync.
Incoming archive paths are queued by the app and consumed by a root-level
handler, so opening the archive does not depend on the Rubka data section being
expanded or mounted.

## Platform integrations

Platform-specific code lives under the corresponding platform directory.
Flutter plugins provide capabilities such as media selection, camera, audio,
location, notifications, and permissions. Android-specific activity behavior
is implemented in `android/app/src/main`; Windows runner code is under
`windows/`.

When changing platform integration, update native configuration and Dart
callers together, and validate on the target platform where possible.

## Localization and presentation

The app's Russian and English strings are maintained in
[`assets/i18n.json`](assets/i18n.json). Add or update both translations when
introducing user-visible text. Defaults and initial appearance values are in
[`assets/defaults.json`](assets/defaults.json).

The interface uses shared layout metrics and custom controls from `lib/shared/`
alongside the configured UI packages. Prefer existing widgets and layout
helpers to one-off implementations.

## Build and verification

The CI workflow runs:

```powershell
flutter pub get
flutter analyze
flutter test
```

Release builds:

```powershell
flutter build apk --release
flutter build windows --release
```

For Dart changes, format the touched files with `dart format`, run
`flutter analyze`, and run the narrowest relevant tests before broader suites.
For native or plugin changes, run the relevant platform build when the
environment permits it; report clearly when a build was not completed.
