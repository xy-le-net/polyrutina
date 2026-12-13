# AGENTS.md

[русская версия](AGENTS_ru.md)

this file is the operating instruction for coding agents working in the Polyrutina repository. it describes the implementation currently present in the repository, not planned features. it is to be read before any change is made.

**project and stack.**

- Polyrutina is a local-first Flutter application for routines, traces, and field work.
- the exercised platforms are Android and Windows; server synchronization and real-time collaboration are not implemented.
- the stack is Flutter and Dart; package constraints are in `pubspec.yaml`.
- Riverpod provides application-wide dependencies and reactive state.
- Drift/SQLite stores the append-oriented journal; JSON files store layer snapshots and operational settings.

**required reading.**

before changing code, the documents describing the touched area are to be read:

- `README.md` — project overview and current status.
- `ARCHITECTURE.md` — current implementation, state and data flow, journal and persistence, projection failures, DLO.
- `LIBRARY_MAP.md` — file-by-file inventory of `lib/`.
- `UI_FLOWS.md` — supported user journeys and linked presentation code.
- `ROADMAP.md` — project status, active work plan for journal identity and DLO, agreed contracts, completion criteria.
- `TODO.md` — actionable checklist derived from `ROADMAP.md`.
- `CHANGELOG.md` — notable changes; the `[Unreleased]` section lists current work.
- `ADR.md` — architecture decision records: retrospective rationale for decisions visible in the current implementation.
- `EXAMPLES.md` — illustrative inputs and expected results reflecting current serialized contracts.
- `GLOSSARY.md` — project glossary; the domain terms listed there are used with the meanings recorded there.
<<<<<<< HEAD
- `agent-code-protocol.md` — the code-delivery protocol: code is given only on explicit request, one file per message, with the comment discipline described in the conventions.
- `genprox-text-protocol.md` — the text-generation protocol applied to all non-code generation and to the house style of the Russian documentation.
=======
- `README.md` — the bilingual overview of the product, the journal, and the feature layout.
>>>>>>> ui_wrx
- feature-specific documentation when present.

documents that have a Russian counterpart (`*_ru.md`) are updated together: a change to the primary file requires the matching `_ru.md` update in the same change.

**source layout.**

- `lib/core/` — shared infrastructure: journal, database, localization, ticker, app-level services.
- `lib/features/<feature>/domain/` — feature-owned models and domain rules.
- `lib/features/<feature>/application/` — feature layers, commands, ports, Riverpod providers.
- `lib/features/<feature>/data/` — implementations of feature-owned persistence and external-service ports.
- `lib/features/<feature>/presentation/` — screens and feature UI.
- `lib/shared/` — reusable UI, layout, formatting, navigation, presentation helpers.
- `tools/` — developer-only Dart entry points; not shipped with the app.
- `test/` — unit and widget tests, organized around source modules.

**boundaries.**

- a feature's `domain/` and `data/` layers must not depend on another feature.
- domain code must not import Flutter.
- these boundaries are checked by `test/architecture/feature_boundaries_test.dart`; the test is not to be weakened to accommodate a violation.

**journal and identity rules.**

- every journal row has an immutable `origin_key.seq` identity; the delimiter is a period, and `seq` is rendered as 20 decimal digits with leading zeroes.
- the SQLite row ID remains the local ordering key, projection cursor, and object link; it is not the portable event identity.
- the database lineage owns its local origin; a normal app update keeps the origin and sequence counter, while a database with no local origin starts a new origin.
- Android stores origin material using Android Keystore; Windows uses a per-user Generic Credential in Windows Credential Manager; neither is included in the state ZIP.
- a lost or mismatched identity must fail visibly; existing journal rows are never relabeled silently.
- sequence allocation is a SQLite transaction with the journal insert; `seq` is an integer; the allocator resumes at `max(seq) + 1` when that exceeds its stored counter and does not reserve ranges.
- event identity is envelope metadata, not part of event JSON bodies; `Routine.sourceKey` remains separate from journal identity.
- existing schema rows are upgraded in place with their current database origin and `seq = SQLite id`; no synthetic legacy origin or history backfill is required.
- compaction must not reset the sequence counter or reuse sequence values.

**persistence and data flow.**

- for journal-backed data the normal flow is: a user action calls an application-layer operation; the operation appends a typed JSON entry; `JournalLayer` pumps new entries to registered projections; the owning feature layer applies its registered types, updates its in-memory model, and notifies listeners; the UI rebuilds.
- `JournalLayer.log()` accepts an optional `time` parameter; when provided, it overrides the wall-clock timestamp in the journal row. Production code omits it; test harnesses (like nightscribe) pass their own historical cursor.
- the mutating operations of `FieldLayer`, `RoutineLayer`, `TraceLayer`, and `OperationalLayer`, and `ImportService`, accept an optional `at` parameter threaded to `journal.log(time: at)`; production code omits it, and test harnesses pass historical timestamps through it.
- `RoutineLayer.duplicateRoutine()` accepts an optional `createdAt`; it defaults to the wall clock.
- `JournalLayer` tracks a cursor per registered projection; transactions defer the journal pump until the outer transaction completes.
- snapshots (`routine_layer.json`, `field_layer.json`, `trace_layer.json`, `journal_layer.json`, `operational_layer.json`) record the journal position they represent; missing, invalid, or replay-requiring snapshots are rebuilt from journal entries.
- snapshot writes use atomic JSON file replacement.
- media content is stored as files, not as journal payloads; trace records refer to those files.
- operational settings, shift state, drafts, and time-series history are persisted separately from routine/field/trace projections and are not journal projections, though some operational actions also write journal entries.

**projection failures and DLO.**

- when applying a journal entry fails, the repository records a dead letter and, for non-disputed failures, marks that projection degraded in one SQLite transaction; the original journal entry is left unchanged.
- failures marked with `JournalFlag.disputable` are recorded in the DLO but do *not* block or degrade the projection; the cursor advances past the failed row.
- only the affected projection pauses; independent projections continue.
- failure state is cleared only after replay reaches the latest journal entry.
- unresolved failures prevent compaction or deletion of their source entries.
- the affected projection is rebuilt from an empty state by replaying the journal in source order; an old failed event is never applied on top of later projected state.
- DLO and unresolved import conflicts are exported as one JSON document via `DloArchive` and `buildDloCopy`; this is a diagnostic and hand-off artifact, not a sync format.
- import conflict resolution offers `keep_existing`, `choose_new`, `merge`, and `dead_letter`; `dead_letter` leaves `resolved_at` NULL so the conflict stays visible; `merge` requires a caller-supplied merged body.

**generated files and tooling.**

- `lib/core/data/database.g.dart` is generated from `database.dart`; it is regenerated, not edited by hand.
- build artifacts and local exports are not committed.
<<<<<<< HEAD
- `tools/nightscribe/` hosts the `nightscribe` test-data generator: configuration, state, vocabulary, cursor, action table, executor, injections, export, the pipeline (`nightscribe.dart`), and the smoke harness (`nightscribe_smoker.dart`; clean, raw, and dirty passes). Every run parameter lives in `tools/nightscribe/nightscribe_config.json` — `seed`, `k` (horizon in months), `d` (density, target rows per day is `d * 10`), `compactions`, `out`, `keep_raw`, `locale`, and `base_time`; no environment variables are read. The generator and the smoke harness share `tools/nightscribe/nightscribe_state.json`, which stores `origin_key` and `seq`; deleting that file resets the state. The vocabulary is embedded in `nightscribe_vocab.dart`.
=======
- `tools/` hosts nightscribe, the deterministic test-data generator that replaced pisar (which in turn replaced argen): configuration, state, vocabulary, cursor, action table, executor, injections, export, the pipeline, and the smoke harness. The folder is not committed, so its file-by-file inventory is not kept here; the file list, action weights, and fill rebalance are recorded in `CHANGELOG.md`, and the open caveats in `ROADMAP.md`.
>>>>>>> ui_wrx

**checks before finishing.**

- `dart format` on touched Dart files.
- `flutter analyze` must pass.
- `flutter test` for affected tests; `routine_plate_test.dart` has a known file-level stall and is deliberately deferred, so its stall is not treated as a new regression, but its existing tests are retained.
- for journal, identity, DLO, or compaction changes, the focused tests named in `ROADMAP.md` are run.
- Android release APK builds are exercised; device verification of cold- and warm-start archive opening remains a follow-up and is not to be claimed as verified.
- `flutter test tools/nightscribe/nightscribe_smoker.dart` is highly recommended for any change affecting journal replay, compaction, or import/export.

**constraints.**

- server synchronization, concurrent edit merging, and collaborative conflict resolution are out of scope.
- the state ZIP is a state transfer, not event-history sync; it is not to be claimed as preserving event provenance or providing history synchronization.
- local secrets and allocator state are not exported.
- known follow-ups (see `ROADMAP.md`): serializing `reclaimSpace` against an active pump and concurrent transaction; feature-memory atomicity on failed journal insert; rolling back `journal_media_mappings` on failed journal-copy import; duplicate `position` rejection in `journal.ndjson`; baseline-name collisions in `_importZip`; `OperationalLayer.applySeriesMonth` rollback. these are open items, not settled behavior.

**conventions.**

- functions, procedures, variables, and parameters: all code is commented concisely in English, and a comment always starts on its own line.
- `README.md` is bilingual (the English half links to the Russian half from under the heading); every other English file carries a link to its Russian version under the heading and is duplicated into the matching `*_ru.md` file.
- the Russian text is primary and follows the genprox protocol (`genprox-text-protocol.md`); the English text strives to keep stylistic similarity.
- journal-like files (`CHANGELOG.md` and comparable logs) receive updates prepended at the top, each block carrying a date and time mark; older entries are never reordered below newer ones.

**agent working protocols.**

- `agent-code-protocol.md` — the code-delivery protocol: code is given only on explicit request or confirmed readiness; one message carries code for exactly one file, with the path and name stated at the beginning and the end; whole files versus find/replace pairs are chosen by the three-edit rule; comment discipline matches the conventions above. These rules govern code; documentation and other non-code files are edited directly in the working tree.
- `genprox-text-protocol.md` — the text-generation protocol applied to all non-code generation (chat prose, explanations); it also defines the house style of the Russian documentation.