# Examples

Examples below reflect current serialized contracts and focused tests. They
are illustrative inputs/expected results, not a promise that every UI action
has an identical textual representation.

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
```

The importer derives the origin key `device/12/34`. It preserves an explicitly
enabled notice even when its lead time is zero, reads the checklist state and
geo coordinates, and maps the imported field reference to a local field. A
second import with the same source key is skipped rather than creating a
duplicate.

Representative tests:

- [`import_manifest_test.dart`](test/features/export_import/domain/import_manifest_test.dart)
- [`import_service_test.dart`](test/features/export_import/application/import_service_test.dart)

## Timer transitions use explicit time

Equivalent model-level example:

```dart
final routine = Routine.create(1, at: 100);
routine.startBlockAt(RoutineBlock.work, 120);
routine.pauseBlockAt(RoutineBlock.work, 155);
```

Expected state: the work block has accumulated `35` seconds, the routine's
last action is at Unix second `155`, and no block is running. The timer display
derives its current value from timestamps; tests pass explicit times to avoid
wall-clock timing.

Representative test:
[`routine_transitions_test.dart`](test/features/routines/domain/routine_transitions_test.dart).

## Attach fields without creating a cycle

Given nodes `1` and `2`, attaching `2` under `1` adds `1` to node `2`'s parents
and `2` to node `1`'s children. Attempting to attach `1` under `2` is rejected
because it would create a cycle. Detaching removes both sides of the link.

Representative test:
[`field_tree_test.dart`](test/features/fields/domain/field_tree_test.dart).

## Monthly shift data in an archive

Series data is grouped by kind, then month, with day numbers encoded as JSON
object keys:

```json
{
  "series": {
    "shift": [
      {
        "field_id": 0,
        "year": 2026,
        "month": 11,
        "days": {"28": 120, "29": 0}
      }
    ]
  }
}
```

The parser keeps positive day totals and ignores zero or malformed day values.
See the month parsing case in
[`import_manifest_test.dart`](test/features/export_import/domain/import_manifest_test.dart).

