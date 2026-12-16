# Journal Operations (JOURNOPS.md)

This document lists the journal row format and every operation that writes
an entry to the journal, with body formats and the circumstances under which
they are called.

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
historical `time` is explicitly passed for replay.

`JournalType` identifiers: trace 0, routine 1, timer 2, actor 3, bort 4,
fieldNode 5, template 6, importResolution 7.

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
test harnesses and replay passes supply their own historical `time`.

Example body: `{"action": "create", "name": "New Routine"}`.

### 2. Routine operations (RoutineAccess)

Routine entries carry `action` and the state fields belonging to that action.

| Operation | Action | Circumstances |
|---|---|---|
| createRoutine | `create` | A routine is created; body carries the name, optional `scheduled_at`, notice settings, field parents |
| renameRoutine | `rename` | A routine is renamed |
| deleteRoutine / restoreRoutine | `delete`, `restore` | A routine is deleted or restored |
| setFlags | `set_flags` | Routine flags change |
| setSchedule | `set_schedule` | The due date or notice settings change |
| setNotice / clearNotice | `set_notice`, `clear_notice` | A reminder lead time is set or cleared |
| attachToField / detachFromField | `attach_to_field`, `detach_from_field` | A field link is added or removed |
| setCompleted | `set_completed` | A routine is completed or reopened |
| setBlockTime / toggleBlock / pauseBlock | `set_block_time`, `toggle_block`, `pause_block` | Block timer transitions |
| duplicateRoutine | `duplicate_routine` | A routine is duplicated; optional `created_at` |

### 3. Trace operations (TraceAccess)

A trace creation entry carries no `action` key: its body is identified by
`kind` (`text` or `checklist`) together with the trace fields. A trace update
is a correction entry — the `JournalFlag.correction` flag is set and the body
carries `target` pointing at the trace row. Legacy action names `create`,
`attach_file`, and `update_items` are accepted by the projection as well;
other action names are a no-op (forward compatibility).

| Operation | Body shape | Circumstances |
|---|---|---|
| createText | `{"kind": "text", "slot": "...", "text": "...", "items": [], "parents": [..], "children": [], "files": [], "field_parents": [..]}` | A text trace is created |
| createChecklist | `{"kind": "checklist", "slot": "...", "text": "", "items": [{"text": "...", "done": false}, ...], "parents": [..], "children": [], "files": [], "field_parents": [..]}` | A checklist trace is created |
| updateText / updateItems / attachFile | correction entry: `{"target": trace_id, "kind": ..., "slot": ..., "text": ..., "items": [...], "parents": [...], "children": [...], "files": [...], "field_parents": [...], "deleted": ...}` with `JournalFlag.correction` | The trace body changes; `attachFile` creates a text trace first when none exists at the slot |
| remove / removeFile | correction entry with `deleted: true` | A trace or one of its files is removed |

### 4. Field operations (FieldLayer)

| Operation | Body format | Circumstances |
|---|---|---|
| createField / createNode | `{"action": "create", "name": "...", "parents": [...], "is_root": ...}` | A new field or node is created |
| renameNode | `{"action": "rename", "name": "..."}` | A field node is renamed |
| attachNode | `{"action": "attach", "id": ..., "parent": ...}` | A node is attached to a parent |
| detachNode | `{"action": "detach", "id": ..., "parent": ...}` | A node is detached from a parent |
| deleteNode | `{"action": "delete", "id": ..., "reparent": ...}` | A node is deleted (reparents children) |

### 5. Operational layer entries (OperationalLayer)

These entries are written directly by the operational layer when shift or
series data changes.

| Operation | Body format | Circumstances |
|---|---|---|
| startShift | `{"action": "shift_start", "field_id": ...}` | A shift is started |
| stopShift | `{"action": "shift_stop", "field_id": ...}` | A shift is stopped |
| period_month | `{"action": "period_month", "kind": "shift" or "bort", "field_id": ..., "year": ..., "month": ..., "days": {day: value, ...}}` | Monthly bort or shift series data is recorded; triggered by `applySeriesMonth` / `_logSeriesMonth` |
| first_launch | `{"action": "first_launch"}` | App operational first-launch marker |

### 6. Import operations (ImportService)

These entries are written during archive import.

| Operation | Body format | Circumstances |
|---|---|---|
| import_routine | `{"action": "import_routine", "key": "...", "name": "...", "flags": ..., "scheduled_at": ..., "notice_set": ..., "completed": ..., "field_parents": [...], "blocks": [...]}` | A routine is imported from an archive |
| import_field_node | `{"action": "import_field_node", "name": "...", "is_root": ..., "parents": [...], "attachments": [...]}` | A field node is imported |
| import_trace_text | `{"action": "import_trace_text", "slot": "...", "text": "...", "parents": [...], "field_parents": [...]}` | A text trace is imported |
| import_trace_checklist | `{"action": "import_trace_checklist", "slot": "...", "items": [...], "parents": [...], "field_parents": [...]}` | A checklist trace is imported |
| import_trace_file | `{"action": "import_trace_file", "object_id": ..., "slot": "...", "file": {"kind": "...", "path": "...", "name": "..."}}` | A media file is imported |
| import_resolution | `{"action": "resolve_import_conflict", "resolution": "keep_existing" or "choose_new" or "merge" or "dead_letter", "origin_key": "...", "seq": ..., "source_id": ..., "time": ..., "flags": ..., "body": ...}` | An import conflict is resolved; written with type `importResolution` |

### 7. Dead letter and conflict entries

Recorded by the journal layer when projections fail or import conflicts
exist.

| Operation | Body format | Circumstances |
|---|---|---|
| projection_failure | `{"action": "projection_failure", "projection": "...", "stage": "apply", "error": "...", "failed_at": ..., "disputed": ...}` | Applying a journal entry failed; recorded in `journal_dead_letters` and `journal_projection_health` |
| import_conflict | `{"action": "import_conflict", "existing_body": "...", "incoming_body": "...", "keys": [...], "times": [...], "flags": [...], "types": [...], "created_at": ...}` | An import conflict is detected; recorded in `journal_import_conflicts` |

Flag handling:

- entries marked with `JournalFlag.disputable` (1 << 3) are recorded in the
  DLO but do not block or degrade the projection; the cursor advances past
  the failed row.
- non-disputed failures mark the projection as degraded and pause it.

## Journal compaction

Compaction does not write journal entries; it rebuilds the journal from
feature layer state. It:

- refuses while unresolved projection failures or import conflicts exist;
- resets the sequence counter only by resuming at `max(seq) + 1`;
- does not reuse sequence values or reset the origin counter;
- preserves rows flagged `disputable`: they are collected before
  `clearEntries()` and re-inserted through `journal.importEntry` with their
  original `origin_key` and `seq`; a conflict or exception is written to
  `preserveErrors` and does not abort the compaction.

## Body format by type

- **trace (0)**: either a creation body with no `action` key and a `kind`
  (`text` or `checklist`), or a correction body with `target` and the
  `JournalFlag.correction` flag; legacy actions `create`, `attach_file`,
  `update_items` are accepted, unknown actions are a no-op.
- **routine (1)**: `{"action": "create" | "rename" | "delete" | "restore" | "set_flags" | "set_schedule" | "set_notice" | "clear_notice" | "attach_to_field" | "detach_from_field" | "set_completed" | "set_block_time" | "toggle_block" | "pause_block" | "duplicate_routine", ...}`.
- **actor (3)**: `{"action": "shift_start" | "shift_stop" | "period_month" | "first_launch" | ...}`.
- **fieldNode (5)**: `{"action": "create" | "rename" | "attach" | "detach" | "delete", ...}`.
- **template (6)**: varies by operation.
- **importResolution (7)**: `{"action": "resolve_import_conflict", "resolution": "keep_existing" | "choose_new" | "merge" | "dead_letter", "origin_key": "...", "seq": ..., "source_id": ..., "time": ..., "flags": ..., "body": ...}`.

## Sequence allocation

- Sequence values are allocated atomically with the journal insert in a
  SQLite transaction.
- The allocator resumes at `max(seq) + 1` when the stored counter is exceeded
  (see `DriftJournalRepository._repairSequenceCounter`).
- No range reservation; each insert gets the next available sequence value.
- On database creation a fresh origin and sequence start at 1 are generated.
- Sequence values are **never** reused — even after compaction, deletion, or
  schema upgrades.
- Schema upgrades assign existing rows the database's local origin and use
  their SQLite IDs as sequences without changing event bodies.
- Compaction must not reset the sequence counter or reuse sequence values.
```