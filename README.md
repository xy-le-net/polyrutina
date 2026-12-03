**Polyrutina** ([полирутина](README_ru.md)) is a local-first Flutter application for routines, traces, and field work. Android and Windows are the currently exercised platforms; server synchronization and real-time collaboration are not implemented.

**purpose.** the application keeps a field journal of work: routines with timers and scheduling, field nodes, traces (text, checklists, media, geo observations), calendar views, and operational settings. the journal is append-oriented and is stored in SQLite; feature snapshots and operational settings are stored as JSON files.

**journal and identity.** every journal row has an immutable `origin_key.seq` identity; the delimiter is a period, and `seq` is rendered as 20 decimal digits with leading zeroes. the SQLite row ID remains the local ordering key, projection cursor, and object link. the database lineage owns its local origin; Android protects origin material with Android Keystore, Windows uses a per-user Generic Credential in Windows Credential Manager. a lost or mismatched identity fails visibly and never relabels existing rows silently. sequence allocation is transactional with the journal insert; compaction does not reset the counter or reuse values.

**data flow.** a user action calls an application-layer operation; the operation appends a typed JSON entry; `JournalLayer` pumps new entries to registered projections; the owning feature layer applies its registered types, updates its in-memory model, and notifies listeners; the UI rebuilds. snapshots record the journal position they represent and are rebuilt from journal entries when missing, invalid, or requiring replay.

**feature areas.**

- routines: named work blocks, timer state, scheduling and completion data, flags, and links to field nodes.
- fields: nodes in a directed acyclic graph; a node may have multiple parents; attach/detach and cycle checks are owned by the field tree.
- traces: text, checklist, and media-related observations; traces can link to routines, fields, and other traces; media content is stored as files and referenced by trace metadata.
- days: a calendar view of routine dates, status marks, and signal flags.
- Rubka: appearance, interface, operational controls, permissions, local-data tools, archive exchange, and DLO export.
- operational settings: appearance, interface options, shift accounting, operational time boundaries, drafts, and time-series history.

**projection failures and DLO.** when applying a journal entry fails, a dead letter is recorded and the affected projection is marked degraded in one SQLite transaction; the source entry is left unchanged. only the affected projection pauses; independent projections continue. recovery rebuilds the projection from an empty state by replaying the journal in source order, and failure state is cleared only after replay reaches the latest entry. unresolved failures prevent compaction or deletion of their source entries. unresolved projection failures and unresolved import conflicts are exported together as one JSON document (`DloArchive`, `buildDloCopy`) from Rubka; this is a diagnostic and hand-off artifact, not a sync format.

**import and export.** manual ZIP export/import transfers state and referenced media. the state ZIP is a state transfer, not event-history sync; import creates local journal events with the receiving database's origin and does not carry the source installation identity or allocator. repeat import is protected by source key. import conflicts are reviewed one at a time with `keep_existing`, `choose_new`, `merge`, or `dead_letter`; `dead_letter` keeps the conflict visible, and `merge` requires a caller-supplied merged body.

**current status.** local journal, routine/field/trace projections, timers, scheduling, traces and media, calendar, shift accounting, ZIP export/import, journal compaction, immutable `origin_key.seq` identities, durable projection failures, isolated recovery, DLO/conflict export, and the import-conflict review dialog are implemented. `flutter analyze` passes; focused compaction, trace replay, field replay, and journal rollback tests pass. Android release APK builds successfully. device verification of cold- and warm-start archive opening remains a follow-up.

**known follow-ups.** serializing `reclaimSpace` against an active `JournalLayer` pump and concurrent transaction; feature-memory atomicity when a journal insert fails after in-memory mutation; rolling back `journal_media_mappings` on failed journal-copy import; rejecting duplicate `position` values in `journal.ndjson`; baseline-name collisions in `_importZip`; `OperationalLayer.applySeriesMonth` rollback outside the journal transaction; performance baselines for small, typical, and large journals. `routine_plate_test.dart` has a known file-level stall and is deliberately deferred; its existing tests are retained.

**documentation.**

- `ARCHITECTURE.md` — current implementation, state and data flow, journal and persistence, projection failures, DLO.
- `LIBRARY_MAP.md` — file-by-file inventory of `lib/`.
- `UI_FLOWS.md` — supported user journeys and linked presentation code.
- `TODO.md` — project-wide status, in-progress work, verification items.
- `2DO.md` — active work plan for journal identity and DLO, agreed contracts, completion criteria.
- `CHANGELOG.md` — notable changes; the `[Unreleased]` section lists current work.
- `tool/generate_test_journal.dart` — deterministic generator of test journals for manual validation; not shipped with the app.