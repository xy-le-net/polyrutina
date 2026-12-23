# Examples

Examples below reflect current serialized contracts and focused tests. They
are illustrative inputs/expected results, not a promise that every UI action
has an identical textual representation. The ZIP archive is the manual
exchange and merge mode; see `ARCHITECTURE.md` for the archive contract.

## Import one routine with a checklist and geo point

An archive contains a `data.json` entry with routine metadata and may contain
referenced files beneath `media/`:

```json
{
  "routines": [
    {
      "schema": 1,
      "source_device": "device",
      "source_first_run": 12,
      "source_routine_id": 34,
      "name": "Inspect pump",
      "notice_before_sec": 0,
      "notice_set": true,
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