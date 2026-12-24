# Examples

Examples below reflect current serialized contracts and focused tests. They
are illustrative inputs/expected results, not a promise that every UI action
has an identical textual representation. The ZIP archive is the manual
exchange and merge mode; server synchronization is in design
([`SYNC.md`](SYNC.md), [`SYNC_API.md`](SYNC_API.md)). See
[`ARCHITECTURE.md`](ARCHITECTURE.md) for the archive contract and
[`JOURNOPS.md`](JOURNOPS.md) for the journal operations.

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