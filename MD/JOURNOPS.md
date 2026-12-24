# Journal Operations (JOURNOPS.md)

This document lists the journal row format and every operation that writes
an entry to the journal, with body formats and the circumstances under which
they are called. The row format and sequence allocation follow the agreed
conventions in [`CONVENTIONS.md`](CONVENTIONS.md); the projection and
diagnostic flow is in [`ARCHITECTURE.md`](ARCHITECTURE.md); the terms are in
[`GLOSSARY.md`](GLOSSARY.md); the server-side event log design is in
[`SYNC.md`](SYNC.md); tooling is in [`../tools/TOOLS.md`](../tools/TOOLS.md).

## Journal row format

Every row of the SQLite `journal` table has the following columns:

| Column | Type | Description |
|---|---|---|
| `id` | `INTEGER` | Auto-increment local row ID; the local ordering key and projection cursor |
| `origin_id` | `INTEGER` | Reference to the `journal_origins` row owning this entry |
| `origin_key` | `TEXT` | UUID string identifying the database lineage; rendered as `origin_key.seq` for portable identity |
| `seq` | `INTEGER` | Integer sequence number, rendered as 20 decimal digits with leading zeroes (`seq.toString().padLeft(20, '0')`) |
| `time` | `INTEGER` | Unix timestamp in seconds (overridable via `journal.log(time: at)`) |
| `flags` | `INTEGER` | Bitmask of `JournalFlag` values |
| `type` | `INTEGER` | Event type identifier from `JournalType` |
| `body` | `TEXT` | JSON-encoded operation-specific data |

The immutable event identity is `origin_key.seq` — a period separator and a
20-digit zero-padded sequence. The SQLite `id` remains the local ordering key
and projection cursor. Production code uses the wall-clock timestamp unless a
historical `time` is explicitly passed for replay; a passed `time` also sets
`JournalFlag.nightscribe` on the row.

`JournalType` identifiers: trace 0, routine 1, timer 2, actor 3, bort 4,
field 5, template 6, import 7, dispute 8. `field` (was `fieldNode`) and
`import` (was `importResolution`) are renamed; `dispute` is new (server sync
conflicts).

`JournalFlag` bit order: `urgent` 0, `emergency` 1, `important` 2, `busted` 3,
`complex` 4, `disputable` 5, `anchored` 6, `correction` 7, `nightscribe` 8.
The `fromServer` bit and `serviceMask` are gone; `synced` is merged into
`anchored`, `complexOp` is renamed to `complex`. `busted` is an object mark
(⚒ U+2692), `disputable` is a row mark (⚠︎ U+26A0 U+FE0E).

Pre-release database compatibility is dropped: the schema is whatever the
current code defines; on `onUpgrade` from an old schema a `StateError` is
thrown with advice to recreate the database. Legacy upgrade branches and
pre-v7 fallbacks are not maintained.

## Operations

### 1. JournalLayer.log()

Appends a generic journal entry; the fundamental operation called by all
feature layers.

```dart
Future<int> log({
  required int type,
  String body = '{}',
  int flags = 0,
  int? time, // optional; overrides the wall-clock timestamp
})
```

Called by all mutating operations when an event is to be recorded. Production
callers omit `time` and get `DateTime.now().millisecondsSinceEpoch ~/ 1000`;
test harnesses and replay passes supply their own historical `time`, which is
also recorded as `JournalFlag.nightscribe`.

Example body: `{"action": "create", "name": "New Routine"}`.

### 2. Routine operations (RoutineAccess)

Routine entries carry `action` and the state fields belonging to that action.

| Operation | Action | Circumstances |
|---|---|---|
| createRoutine | `create` | A routine is created; body carries the name, optional `scheduled_at`, repeat fields, field parents |
| renameRoutine | `rename` | A routine is renamed |
| deleteRoutine / restoreRoutine | `delete`, `restore` | A routine is deleted or restored |
| setFlags | `set_flags` | Routine flags change |
| setSchedule | `set_schedule` | The due date changes; at `null` it clears the schedule (and `lastAnsweredTick`/`snoozeUntil`, keeping the period); at a past moment it answers the tick by `lastTickAt(e.time)` |
| setRepeat / clearRepeat | `set_repeat`, `clear_repeat` | A repeat series is set or cleared; `set_repeat` carries `seconds` and optional `until`; `clear_repeat` clears the period, keeping the date |
| answerTick / snoozeTick | `answer_tick`, `snooze_tick` | A tick is answered (the last tick only) or snoozed (`seconds`); snooze re-notifies and does not answer |
| attachToField / detachFromField | `attach_to_field`, `detach_from_field` | A field link is added or removed |
| setCompleted | `set_completed` | A routine is completed or reopened (reopen answers the tick by the grid) |
| setBlockTime / toggleBlock / pauseBlock | `set_block_time`, `toggle_block`, `pause_block` | Block timer transitions |
| duplicateRoutine | `duplicate_routine` | A routine is duplicated; optional `created_at`; the period and date are not copied |

Legacy notice actions `set_notice` and `clear_notice` are no longer written;
the projection does not know them and falls to `reportNoop` (a `noop`
diagnostic). An unrecognized routine action is a `noop` diagnostic: the
projection calls `reportNoop`, the row is left untouched, and nothing blocks.

### 3. Trace operations (TraceAccess)

A trace creation entry carries no `action` key: its body is identified by
`kind` (`text` or `checklist`) together with the trace fields. A trace update
is a correction entry — the `JournalFlag.correction` flag is set and the body
carries `target` pointing at the trace row. Legacy action names `create`,
`attach_file`, and `update_items` are accepted by the projection as well;
other action names are a `noop` diagnostic (forward compatibility).

| Operation | Body shape | Circumstances |
|---|---|---|
| createText | `{"kind": "text", "slot": "...", "text": "...", "items": [], "parents": [..], "children": [], "files": [], "field_parents": [..]}` | A text trace is created |
| createChecklist | `{"kind": "checklist", "slot": "...", "text": "", "items": [{"text": "...", "done": false}, ...], "parents": [..], "children": [], "files": [], "field_parents": [..]}` | A checklist trace is created |
| updateText / updateItems / attachFile | correction entry: `{"target": trace_id, "kind": ..., "slot": ..., "text": ..., "items": [...], "parents": [...], "children": [...], "files": [...], "field_parents": [...], "deleted": ...}` with `JournalFlag.correction` | The trace body changes; `attachFile` creates a text trace first when none exists at the slot; files are carried as a list in `files` |
| remove / removeFile | correction entry with `deleted: true` | A trace or one of its files is removed |

### 4. Field operations (FieldLayer)

| Operation | Body format | Circumstances |
|---|---|---|
| createField / createNode | `{"action": "create", "name": "...", "parents": [...], "is_root": ...}` | A new field or node is created |
| renameNode | `{"action": "rename", "name": "..."}` | A field node is renamed |
| attachNode | `{"action": "attach", "id": ..., "parent": ...}` | A node is attached to a parent |
| detachNode | `{"action": "detach", "id": ..., "parent": ...}` | A node is detached from a parent |
| deleteNode | `{"action": "delete", "id": ..., "reparent": ...}` | A node is deleted (reparents children) |

An unrecognized field action is a `noop` diagnostic, as for routines and
traces. The layer is registered for type `field` (5).

### 5. Operational layer entries (OperationalLayer)

These entries are written directly by the operational layer when shift or
series data changes.

| Operation | Body format | Circumstances |
|---|---|---|
| startShift | `{"action": "shift_start", "field_id": ...}` | A shift is started; optional `at` threaded as `time: at` |
| stopShift | `{"action": "shift_stop", "field_id": ...}` | A shift is stopped; optional `at` threaded as `time: at` |
| period_month | `{"action": "period_month", "kind": "shift" or "bort", "field_id": ..., "year": ..., "month": ..., "days": {day: value, ...}}` | Monthly bort or shift series data is recorded; triggered by `applySeriesMonth` / `_logSeriesMonth` |
| first_launch | `{"action": "first_launch"}` | App operational first-launch marker |
| set_roles / set_grants | `{"action": "set_roles" \| "set_grants", ...}` | Role or grant changes (signed `actor` events; the keeper writes); applied by the projection over time |

Known non-series actor actions (`shift_start`, `shift_stop`, `first_launch`)
are silently skipped by the series projection; an unrecognized action is a
`noop` diagnostic; a damaged body throws and the journal marks the row
`disputable`.

### 6. Import operations (ImportService)

These entries are written during archive import. The type is `import` (7); it
covers both import of external data and resolution of import conflicts (the
latter with `JournalFlag.correction` and action `resolve_import_conflict`).

| Operation | Body format | Circumstances |
|---|---|---|
| import_routine | `{"action": "import_routine", "key": "...", "name": "...", "flags": ..., "scheduled_at": ..., "repeat_period_sec": ..., "repeat_until": ..., "completed": ..., "field_parents": [...], "blocks": [...]}` | A routine is imported from an archive |
| import_field_node | `{"action": "import_field_node", "name": "...", "is_root": ..., "parents": [...], "attachments": [...]}` | A field node is imported (the field tree is restored always) |
| import_trace_text | `{"action": "import_trace_text", "slot": "...", "text": "...", "parents": [...], "field_parents": [...]}` | A text trace is imported |
| import_trace_checklist | `{"action": "import_trace_checklist", "slot": "...", "items": [...], "parents": [...], "field_parents": [...]}` | A checklist trace is imported |
| import_trace_file | `{"action": "import_trace_file", "object_id": ..., "slot": "...", "file": {"kind": "...", "path": "...", "name": "..."}}` | A media file is imported |
| import_resolution | `{"action": "resolve_import_conflict", "resolution": "keep_existing" or "choose_new" or "merge" or "dead_letter", "origin_key": "...", "seq": ..., "source_id": ..., "time": ..., "flags": ..., "body": ...}` | An import conflict is resolved; written with type `import` and `JournalFlag.correction` |

An imported entry with an existing source identity is inserted through
`insertWithIdentity`; a conflict is recorded in `journal_import_conflicts`
with self-sufficient `existing_*` columns. A failed journal-copy import rolls
back saved media mappings through `deleteImportedMediaMapping`. An imported
root becomes a regular field; the application root is neither reused nor
renamed.

### 7. Diagnostic and conflict records; dispute events

Recorded by the journal layer when a projection fails, or by the server when
an event conflicts with an existing one.

| Record | Fields | Circumstances |
|---|---|---|
| diagnostic | `kind` (`disputable` or `noop`), `projection`, `stage`, `error`, `failed_at`, `action` (for `noop` only), plus source key and flags | A journal entry throws or carries an unreadable body (`disputable`), an action is unrecognized (`noop`), or an action is unauthorized by role or target (muted and disputed); stored in the repurposed `journal_dead_letters` table through `recordDiagnostic` |
| import conflict | `existing_body`, `existing_type`, `existing_time`, `existing_flags`, `existing_source_id`, incoming body, keys, times, flags, types, `created_at` | An import conflict is detected; recorded in `journal_import_conflicts`; `resolved_at` stays in this table |
| dispute event | `{"action": "disputable", "target": {"origin_key": "…", "origin_seq": 123, "global_id": 4711}, "conflict": {"origin_key": "…", "origin_seq": 124, "global_id": 4712}, "reason": "…"?}` | The server detects an incoming conflict and writes a `dispute` event (type `dispute`, 8) signed with the server key; the conflicting incoming event is muted and disputed (stored with `global_seq` and `disputable=true`, not applied) |
| dispute resolution | `{"action": "resolve_dispute", ...}` | The keeper resolves a dispute; outcomes `keep_existing` or `dead_letter`; type `dispute` |

Flag handling:

- a row whose body is unreadable or whose projection threw is marked with
  `JournalFlag.disputable` (bit 5) in the same transaction as the diagnostic;
  it is skipped on pump and the cursor advances past it.
- an unrecognized action in any of the three projections is recorded as a
  `noop` diagnostic; projection state is not changed and the cursor is not
  paused.
- an unauthorized action (wrong role or target) is muted and disputed: not
  applied, recorded as `disputable` with the reason.
- nothing blocks: there is no projection health state and no retry. The
  `journal_dead_letters` table name is historical; individual records are
  diagnostic.
- `listDiagnostics` reads the `kind`, optional `action`, and source flags;
  `markDisputable` sets the row bit; diagnostics are exported in DLO version 2
  (three sections: `disputable`, `conflicts`, `noop`) as described in
  [`ARCHITECTURE.md`](ARCHITECTURE.md).

## Journal compaction

Compaction does not write journal entries; it rebuilds the journal from
feature layer state. It:

- is not blocked by diagnostics or by unresolved import conflicts
  (`clearEntries()` no longer refuses);
- preserves rows flagged `disputable`: they are collected before
  `clearEntries()` and re-inserted through `journal.importEntry` (backed by
  `insertWithIdentity`) with their original `origin_key` and `seq`; a conflict
  or exception is written to `preserveErrors` and does not abort compaction;
- resets the sequence counter only by resuming at `max(seq) + 1`;
- does not reuse sequence values or reset the origin counter.

## Body format by type

- **trace (0)**: either a creation body with no `action` key and a `kind`
  (`text` or `checklist`), or a correction body with `target` and the
  `JournalFlag.correction` flag; legacy actions `create`, `attach_file`,
  `update_items` are accepted, unknown actions are a `noop` diagnostic.
- **routine (1)**: `{"action": "create" | "rename" | "delete" | "restore" | "set_flags" | "set_schedule" | "set_repeat" | "clear_repeat" | "answer_tick" | "snooze_tick" | "attach_to_field" | "detach_from_field" | "set_completed" | "set_block_time" | "toggle_block" | "pause_block" | "duplicate_routine", ...}`; legacy `set_notice`/`clear_notice` are `noop`; an unrecognized action is a `noop` diagnostic.
- **actor (3)**: `{"action": "shift_start" | "shift_stop" | "period_month" | "first_launch" | "set_roles" | "set_grants" | ...}`.
- **field (5)**: `{"action": "create" | "rename" | "attach" | "detach" | "delete", ...}`; an unrecognized action is a `noop` diagnostic.
- **template (6)**: varies by operation.
- **import (7)**: `{"action": "import_routine" | "import_field_node" | "import_trace_text" | "import_trace_checklist" | "import_trace_file" | "resolve_import_conflict", ...}`; the resolution carries `JournalFlag.correction`.
- **dispute (8)**: `{"action": "disputable" | "resolve_dispute", "target": {...}, "conflict": {...}, "reason": "…"?}` (server-signed conflict marker and the keeper's resolution).

## Sequence allocation

- Sequence values are allocated atomically with the journal insert in a
  SQLite transaction.
- The allocator resumes at `max(seq) + 1` when the stored counter is exceeded
  (see `DriftJournalRepository._repairSequenceCounter`).
- No range reservation; each insert gets the next available sequence value.
- On database creation a fresh origin and sequence start at 1 are generated.
- Sequence values are **never** reused — even after compaction, deletion, or
  schema changes.
- Compaction must not reset the sequence counter or reuse sequence values.