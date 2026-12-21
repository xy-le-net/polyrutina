# Polyrutina

[русская версия](MD/README_RU.md)

**purpose.** local-first Flutter application for routines, traces, and field
work. Android and Windows are the exercised platforms; server synchronization
and real-time collaboration are not implemented.

**journal and identity.** every journal row has an immutable `origin_key.seq`
identity — the origin key of the database lineage, a period, and a 20-digit
zero-padded sequence. the SQLite row ID remains the local ordering key,
projection cursor, and object link. origin material is protected by Android
Keystore on Android and by Windows Credential Manager on Windows; a lost or
mismatched identity fails visibly and never relabels existing rows silently.
sequence allocation is transactional with the journal insert; compaction never
resets the counter or reuses values.

**data flow.** a user action calls an application-layer operation; the
operation appends a typed JSON entry; `JournalLayer` pumps it to registered
projections; the owning layer applies its types, updates its model, and
notifies listeners; the UI rebuilds. snapshots record their journal position
and are rebuilt from the journal when missing, invalid, or replay-requiring.

**features.**

- routines: named work blocks, timer state, scheduling and completion data,
  flags, and links to field nodes.
- fields: nodes of a directed acyclic graph; a node may have multiple parents.
- traces: text, checklist, media, and geo observations linked to routines and
  fields; media bytes are separate files.
- days: calendar of routine dates, status marks, and signal flags.
- Rubka: appearance, interface, operational controls, local data, archive
  exchange, and DLO export.
- operational settings: appearance, interface options, shift accounting,
  operational time boundaries, drafts, and time-series history.

**archive exchange.** the ZIP archive is the manual exchange and merge mode:
individual routines, individual fields and branches, and the full state are
exportable; repeat import is protected by source key; simultaneous edits are
not merged, and conflicts are reviewed one at a time. import creates local
journal rows with the receiving database's origin and does not transfer the
source installation identity or allocator state.

**projection failures and DLO.** nothing blocks: a throwing row or a damaged
body is marked `disputable` and skipped, an unrecognized action in any of the
three projections is recorded as a `noop` diagnostic; no projection degrades,
pauses, or is retried. diagnostics and unresolved import conflicts are
exported as one JSON document (version 2, three sections: `disputable`,
`conflicts`, `noop`) from Rubka — a diagnostic hand-off, not a sync format.

**current status.** local journal, routine/field/trace projections, timers,
scheduling, traces and media, calendar, shift accounting, ZIP exchange,
compaction, immutable `origin_key.seq` identities, no-block diagnostics
(`disputable`/`noop`), DLO version 2 and conflict export, and import-conflict
review are implemented. `flutter analyze` passes; focused compaction,
trace-replay, field-replay, and journal-rollback tests pass; the Android
release APK builds. device verification of cold- and warm-start archive
opening remains a follow-up.

**known follow-ups.** serializing `reclaimSpace`; feature-memory atomicity on
failed journal insert; duplicate `position` rejection in `journal.ndjson`;
basename collisions in `_importZip`; `OperationalLayer.applySeriesMonth`
rollback; performance baselines; `routine_plate_test.dart` is deferred.

**documentation.** all project documentation lives under `MD/`, except this
overview and the change log:

- [`MD/ARCHITECTURE.md`](MD/ARCHITECTURE.md) — current implementation, state
  and data flow, journal and persistence, projection failures, DLO.
- [`MD/LIBRARY_MAP.md`](MD/LIBRARY_MAP.md) — file-by-file inventory of `lib/`.
- [`MD/UI_FLOWS.md`](MD/UI_FLOWS.md) — supported user journeys and linked
  presentation code.
- [`MD/ROADMAP.md`](MD/ROADMAP.md) — project status, active work plan, agreed
  contracts, verification items.
- [`MD/CONVENTIONS.md`](MD/CONVENTIONS.md) — agreed conventions, completion
  conditions, archive boundaries, and scope.
- [`MD/GLOSSARY.md`](MD/GLOSSARY.md) — domain glossary.
- [`MD/ADR.md`](MD/ADR.md) — architecture decision records.
- [`MD/EXAMPLES.md`](MD/EXAMPLES.md) — current serialized contracts.
- [`MD/JOURNOPS.md`](MD/JOURNOPS.md) — journal entry format and the operations
  that write entries.
- [`MD/ACP.md`](MD/ACP.md) — code-delivery protocol.
- [`MD/GTP.md`](MD/GTP.md) — text-generation protocol.
- [`MD/_INBOX.md`](MD/_INBOX.md) — register of incoming corrections for `.md`
  files.
- [`CHANGELOG.md`](CHANGELOG.md) — notable changes; the `[Unreleased]` section
  lists current work.