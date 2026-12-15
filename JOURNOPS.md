Journal Entry Format

Every journal entry has the following schema stored in the SQLite `journal` table:

| Field | Type | Description |
|---|---|---|
| `id` | `INTEGER` | Auto-increment local row ID; the local ordering key and projection cursor |
| `origin_id` | `INTEGER` | Reference to the `journal_origins` row owning this entry |
| `origin_key` | `TEXT` | UUID string identifying the database lineage; rendered as `origin_key.seq` for portable identity |
| `seq` | `INTEGER` | Integer sequence number, rendered as 20 decimal digits with leading zeroes (`seq.toString().padLeft(20, '0')`) |
| `time` | `INTEGER` | Unix timestamp in seconds (overridable via `journal.log(time: at)`) |
| `flags` | `INTEGER` | Bitmask of `JournalFlag` values |
| `type` | `INTEGER` | Event type identifier from `JournalType` |
| `body` | `TEXT` | JSON-encoded operation-specific data |

The immutable event identity is `origin_key.seq` (period separator, 20-digit zero-padded seq). Production code uses the wall-clock timestamp unless a historical `time` is explicitly passed for replay.
# Journal Operations (JOURNOPS.md)

This document lists all operations that write entries to the journal, with their format descriptions and the circumstances under which they are called.

Operations

1. JournalLayer.log()

Description: Appends a generic journal entry. This is the fundamental operation called by all feature layers.

Signature:
```dart
Future<int> log({
  required int type,
  String body = '{}',
  int flags = 0,
  int? time, // optional; overrides wall-clock timestamp
})
```

Circumstances: Called by all mutating operations when they want to record an event. Production callers omit `time` and get `DateTime.now().millisecondsSinceEpoch ~/ 1000`; test harnesses/replay passes their own historical `time`.

Example body:
```json
{"action": "create", "name": "New Routine"}
```
3. Trace Operations (via TraceAccess)

These are called from the trace layer and ultimately invoke journal.log().

| Operation | Body Format | Circumstances |
|---|---|---|
| **createText** | `{"action": "create_text", "slot": "...", "text": "...", "parents": [..], "field_parents": [..]}` | When a text trace is created |
| **createChecklist** | `{"action": "create_checklist", "slot": "...", "items": ["...", ...], "parents": [..], "field_parents": [..]}` | When a checklist trace is created |
| **updateItems** | `{"action": "update_items", "trace_id": ..., "items": [{"text": "...", "done": ...}, ...]}` | When checklist items are updated |
| **attachFile** | `{"action": "attach_file", "object_id": ..., "slot": "...", "file": {"kind": "...", "path": "...", "name": "...", "lat": ..., "lon": ..., "acc": ...}}` | When a media file is attached to a trace |

4. Field Operations (via FieldLayer)

| Operation | Body Format | Circumstances |
|---|---|---|
| **createField / createNode** | `{"action": "create", "name": "...", "parents": [...], "is_root": ...}` | When a new field or node is created |
| **renameNode** | `{"action": "rename", "name": "..."}` | When a field node is renamed |
| **attachNode** | `{"action": "attach", "id": ..., "parent": ...}` | When a node is attached to a parent |
| **detachNode** | `{"action": "detach", "id": ..., "parent": ...}` | When a node is detached from a parent |
| **deleteNode** | `{"action": "delete", "id": ..., "reparent": ...}` | When a node is deleted (reparents children) |

5. Operational Layer (Shift & Series) Entries

These entries are written directly by OperationalLayer when shift or series data changes.

| Operation | Body Format | Circumstances |
|---|---|---|
| **startShift** | `{"action": "shift_start", "field_id": ...}` | When a shift is started |
| **stopShift** | `{"action": "shift_stop", "field_id": ...}` | When a shift is stopped |
| **period_month** (series month) | `{"action": "period_month", "kind": "shift"\|"bort", "field_id": ..., "year": ..., "month": ..., "days": {day: value, ...}}` | When monthly bort/shift series data is recorded; triggered by applySeriesMonth/_logSeriesMonth |
| **first_launch** | `{"action": "first_launch"}` | App operational first launch marker |

6. Import Operations (via ImportService)

These entries are written during archive import.

| Operation | Body Format | Circumstances |
|---|---|---|
| **import_routine** | `{"action": "import_routine", "key": "...", "name": "...", "flags": ..., "scheduled_at": ..., "notice_set": ..., "completed": ..., "field_parents": [...], "blocks": [...]}` | When a routine is imported from an archive |
| **import_field_node** | `{"action": "import_field_node", "name": "...", "is_root": ..., "parents": [...], "attachments": [...]}` | When a field node is imported |
| **import_trace_text** | `{"action": "import_trace_text", "slot": "...", "text": "...", "parents": [...], "field_parents": [...]}` | When a text trace is imported |
| **import_trace_checklist** | `{"action": "import_trace_checklist", "slot": "...", "items": [...], "parents": [...], "field_parents": [...]}` | When a checklist trace is imported |
| **import_trace_file** | `{"action": "import_trace_file", "object_id": ..., "slot": "...", "file": {"kind": "...", "path": "...", "name": "..."}}` | When a media file is imported |
| **import_resolution** | `{"action": "resolve_import_conflict", "resolution": "keep_existing"\|"choose_new"\|"merge"\|"dead_letter", "origin_key": "...", "seq": ..., "source_id": ..., "time": ..., "flags": ..., "body": ...}` | When an import conflict is resolved; written as JournalType.importResolution type |

7. Dead Letter & Conflict Entries

These are special entries recorded by the journal layer when projections fail or import conflicts exist.

| Operation | Body Format | Circumstances |
|---|---|---|
| **projection_failure** | `{"action": "projection_failure", "projection": "...", "stage": "apply", "error": "...", "failed_at": ..., "disputed": ...}` | When applying a journal entry fails; recorded in journal_dead_letters and journal_projection_health |
| **import_conflict** | `{"action": "import_conflict", "existing_body": "...", "incoming_body": "...", "keys": [...], "times": [...], "flags": [...], "types": [...], "created_at": ...}` | When an import conflict is detected; recorded in journal_import_conflicts |

Flag handling:
- Entries marked with JournalFlag.disputable (1 << 3) are recorded in the DLO but do not block or degrade the projection; the cursor advances past the failed row.
- Non-disputed failures mark the projection as degraded and pause it.

8. Journal Compaction

Compaction itself does not write journal entries but rebuilds the journal from feature layer state. It:
- Refuses while unresolved projection failures or import conflicts exist
- Resets the sequence counter only by resuming at max(seq) + 1
- Does not reuse sequence values or reset the origin counter
## Journal Format

Each journal row in the SQLite database contains:

| Column | Type | Description |
|---|---|---|
| `id` | INTEGER | Auto-increment local row ID; the local ordering key and projection cursor. This is the SQLite rowid. |
| `origin_id` | INTEGER | Reference to the `journal_origins` row owning this entry. |
| `origin_key` | TEXT | UUID string identifying the database lineage. Rendered as `origin_key.seq` for portable event identity (period separator, seq is 20 decimal digits with leading zeroes). |
| `seq` | INTEGER | Integer sequence number, portable identity component. Rendered as `seq.toString().padLeft(20, '0')`. |
| `time` | INTEGER | Unix timestamp in seconds. Overridable via `journal.log(time: at)`; production callers get `DateTime.now().millisecondsSinceEpoch ~/ 1000`. |
| `flags` | INTEGER | Bitmask of `JournalFlag` values, persisted with the entry. |
| `type` | INTEGER | Event type identifier from `JournalType` (trace=0, routine=1, actor=3, fieldNode=5, template=6, importResolution=7). |
| `body` | TEXT | JSON-encoded operation-specific data. The body format depends on the event type. |

The immutable event identity is `origin_key.seq` — this is the portable event identity that persists across database migrations. The SQLite `id` remains the local ordering key and projection cursor.

### Body Format by Type

- **trace (0)**: `{"action": "create_text" | "create_checklist" | "update_items" | "attach_file", ...}`
- **routine (1)**: `{"action": "create" | "rename" | "delete" | "restore" | "set_flags" | "set_schedule" | "set_notice" | "clear_notice" | "attach_to_field" | "detach_from_field" | "set_completed" | "set_block_time" | "toggle_block" | "pause_block" | "duplicate_routine", ...}`
- **actor (3)**: `{"action": "shift_start" | "shift_stop" | "period_month" | "first_launch" | ...}`
- **fieldNode (5)**: `{"action": "create" | "rename" | "attach" | "detach" | "delete", ...}`
- **template (6)**: varies by operation
- **importResolution (7)**: `{"action": "resolve_import_conflict", "resolution": "keep_existing" | "choose_new" | "merge" | "dead_letter", "origin_key": "...", "seq": ..., "source_id": ..., "time": ..., "flags": ..., "body": ...}`

## Sequence Allocation

- Sequence values are allocated atomically with the journal insert in a SQLite transaction.
- The allocator resumes at `max(seq) + 1` when the stored counter is exceeded (see `DriftJournalRepository._repairSequenceCounter`).
- No range reservation; each insert gets the next available sequence value.
- On database creation a fresh origin and sequence start at 1 are generated.
- Sequence values are **never** reused — even after compaction, deletion, or schema upgrades.
- Schema upgrades assign existing rows the database's local origin and use their SQLite IDs as sequences without changing event bodies.
- Compaction must not reset the sequence counter or reuse sequence values.