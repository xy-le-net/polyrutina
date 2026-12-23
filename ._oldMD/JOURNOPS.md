# Journal Operations (JOURNOPS.md)

This document lists the journal row format and every operation that writes
an entry to the journal, with body formats and the circumstances under which
they are called. The row format and sequence allocation follow the agreed
conventions in [`CONVENTIONS.md`](CONVENTIONS.md); the projection and
diagnostic flow is in [`ARCHITECTURE.md`](ARCHITECTURE.md); the terms are in
[`GLOSSARY.md`](GLOSSARY.md).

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
fieldNode 5, template 6, importResolution 7.

`JournalFlag` bit order: `urgent` 0, `emergency` 1, `important` 2, `busted` 3,
`complex` 4, `disputable` 5, `anchored` 6, `correction` 7, `nightscribe` 8.
The `fromServer` bit and `serviceMask` are gone; `synced` is merged into
`anchored`, `complexOp` is renamed to `complex`. `busted` is an object mark
(⛏ U+2692), `disputable` is a row mark (⚠︎ U+26A0 U+FE0E).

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