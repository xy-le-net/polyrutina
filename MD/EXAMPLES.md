# Examples

Examples below reflect current serialized contracts and focused tests. They
are illustrative inputs/expected results, not a promise that every UI action
has an identical textual representation. The ZIP archive is the manual
exchange and merge mode; server synchronization is in design
([`SYNC.md`](SYNC.md)). See [`ARCHITECTURE.md`](ARCHITECTURE.md) for the
archive contract and [`JOURNOPS.md`](JOURNOPS.md) for the journal operations.

## Import one routine with a checklist and geo point

An archive contains a `data.json` entry with routine metadata and may contain
referenced files beneath `media/`. Notice fields are no longer written; a
routine carries repeat fields instead:

```json
{
  "routines": [
    {
      "schema": 1,
      "source_device": "device",
      "source_first_run": 12,
      "source_routine_id": 34,
      "name": "Inspect pump",
      "repeat_period_sec": 86400,
      "repeat_until": 1700000000,
      "last_answered_tick": 1699900000,
      "snooze_until": null,
      "field_parents": [5],
      "traces": [
        {
          "kind": "checklist",
          "slot": "prep",
          "items": [
            {"text": "Inspect connections", "done": true}
          ],
          "files": [
            {"kind": "geo", "name": "", "lat": 10.5, "lon": -20.25}
          ]
        }
      ]
    }
  ]
}
```

An imported root becomes a regular field; the application root is neither
reused nor renamed. The field tree is restored always when `fields` are
present.

## Repeat events

The routine journal carries these actions (type `routine`, 1):

```json
{"action": "set_repeat", "routine": 34, "seconds": 86400, "until": 1700000000}
{"action": "clear_repeat", "routine": 34}
{"action": "answer_tick", "routine": 34, "tick": 1699900000}
{"action": "snooze_tick", "routine": 34, "seconds": 900}
```

`set_schedule` keeps its body; at `null` it clears `lastAnsweredTick` and
`snoozeUntil` (the period is kept); at a past moment it answers the tick by
`lastTickAt(e.time)`. Legacy `set_notice` and `clear_notice` are no longer
written and fall to a `noop` diagnostic.

## DLO version 2

Diagnostics and unresolved import conflicts are exported as one JSON document
with three always-present sections, empty when there is nothing to report:

```json
{
  "version": 2,
  "disputable": [
    {
      "source_journal_id": 42,
      "source_key": "…0123456789abcdef.00000000000000000042",
      "projection": "routine",
      "stage": "apply",
      "error": "role not allowed",
      "failed_at": 1700000000,
      "attempts": 1,
      "flags": 32,
      "type": 1,
      "body": "…"
    }
  ],
  "conflicts": [
    {
      "existing_body": "…",
      "existing_type": 1,
      "existing_time": 1699990000,
      "existing_flags": 0,
      "existing_source_id": 7,
      "candidate_body": "…",
      "candidate_time": 1700000000,
      "candidate_flags": 0,
      "candidate_type": 1,
      "created_at": 1700000001
    }
  ],
  "noop": [
    {
      "source_journal_id": 43,
      "source_key": "…0123456789abcdef.00000000000000000043",
      "projection": "fieldNode",
      "action": "rename_typo",
      "type": 5,
      "flags": 0,
      "body": "…"
    }
  ]
}
```

A `disputable` record may carry the reason (wrong role or target) in its
diagnostic fields; a `noop` record carries the unknown `action`. The document
is a diagnostic and hand-off artifact, not a sync format.

## Trace file correction

A trace update is a correction entry: `JournalFlag.correction` is set and the
body carries `target`; files are carried as a list in `files`:

```json
{
  "target": 17,
  "kind": "text",
  "slot": "prep",
  "text": "Inspect pump",
  "items": [],
  "parents": [34],
  "children": [],
  "files": [
    {"kind": "photo", "path": "media/…", "name": "panel.jpg"}
  ],
  "field_parents": [5],
  "deleted": false
}
```

## Archive with media: repeat import protection

A repeated import of the same archive is protected by the routine source key
(`source_device`, `source_first_run`, `source_routine_id`): an already-seen
routine is skipped, while new routines and their referenced media are
imported. Conflicting imported rows are recorded in
`journal_import_conflicts` and reviewed one at a time.
