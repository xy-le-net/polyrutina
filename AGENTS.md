# AGENTS.md

this file is the operating instruction for coding agents working in the Polyrutina repository. it describes the implementation currently present in the repository, not planned features. it is to be read before any change is made.

**project and stack.**

- Polyrutina is a local-first Flutter application for routines, traces, and field work.
- the exercised platforms are Android and Windows; server synchronization and real-time collaboration are out of scope (see [`MD/CONVENTIONS.md`](MD/CONVENTIONS.md)).
- the stack is Flutter and Dart; package constraints are in `pubspec.yaml`.
- Riverpod provides application-wide dependencies and reactive state.
- Drift/SQLite stores the append-oriented journal; JSON files store layer snapshots and operational settings.

**required reading.**

before changing code, the documents describing the touched area are to be read; the documentation lives under `MD/`, the overview and the change log stay at the root:

- [`README.md`](README.md) — project overview and current status; [`MD/README_RU.md`](MD/README_RU.md) — its Russian counterpart.
- [`MD/ARCHITECTURE.md`](MD/ARCHITECTURE.md) — current implementation, state and data flow, journal and persistence, projection failures, DLO.
- [`MD/LIBRARY_MAP.md`](MD/LIBRARY_MAP.md) — file-by-file inventory of `lib/`.
- [`MD/UI_FLOWS.md`](MD/UI_FLOWS.md) — supported user journeys and linked presentation code.
- [`MD/ROADMAP.md`](MD/ROADMAP.md) — project status and active work plan.
- [`MD/CONVENTIONS.md`](MD/CONVENTIONS.md) — agreed conventions, completion conditions, archive boundaries, and scope.
- [`CHANGELOG.md`](CHANGELOG.md) — notable changes; the `[Unreleased]` section lists current work.
- [`MD/ADR.md`](MD/ADR.md) — architecture decision records: retrospective rationale for decisions visible in the current implementation.
- [`MD/EXAMPLES.md`](MD/EXAMPLES.md) — illustrative inputs and expected results reflecting current serialized contracts.
- [`MD/GLOSSARY.md`](MD/GLOSSARY.md) — project glossary; the domain terms listed there are used with the meanings recorded there.
- [`MD/JOURNOPS.md`](MD/JOURNOPS.md) — journal entry format and the operations that write entries.
- [`MD/ACP.md`](MD/ACP.md) — the code-delivery protocol: code is given only on explicit request, one file per message, with the comment discipline described in the conventions.
- [`MD/GTP.md`](MD/GTP.md) — the text-generation protocol applied to all non-code generation and to the house style of the Russian documentation.
- feature-specific documentation when present.

incoming corrections for `.md` files are recorded in [`MD/_INBOX.md`](MD/_INBOX.md) before being applied to their targets.

[`README.md`](README.md) and [`MD/README_RU.md`](MD/README_RU.md) are updated together: a change to one requires the matching update in the other in the same change. no other Russian counterparts are kept.

**source layout.**

- `lib/core/` — shared infrastructure: journal, database, localization, ticker, app-level services.
- `lib/features/<feature>/domain/` — feature-owned models and domain rules.
- `lib/features/<feature>/application/` — feature layers, commands, ports, Riverpod providers.
- `lib/features/<feature>/data/` — implementations of feature-owned persistence and external-service ports.
- `lib/features/<feature>/presentation/` — screens and feature UI.
- `lib/shared/` — reusable UI, layout, formatting, navigation, presentation helpers.
- `tools/` — developer-only Dart entry points; not shipped with the app.
- `test/` — unit and widget tests, organized around source modules; quarantined invalid tests live under `test/_invalid/` (see `tools/audit/test.dart`).
- `MD/` — project documentation; [`MD/_INBOX.md`](MD/_INBOX.md) — the register of incoming corrections for the documentation.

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
- `JournalLayer.log()` accepts an optional `time` parameter; when provided, it overrides the wall-clock timestamp in the journal row. Production code omits it; test harnesses pass their own historical cursor.
- the mutating operations of `FieldLayer`, `RoutineLayer`, `TraceLayer`, and `OperationalLayer`, and `ImportService`, accept an optional `at` parameter threaded to `journal.log(time: at)`; production code omits it, and test harnesses pass historical timestamps through it.
- `RoutineLayer.duplicateRoutine()` accepts an optional `createdAt`; it defaults to the wall clock.
- `JournalLayer` tracks a cursor per registered projection; transactions defer the journal pump until the outer transaction completes.
- snapshots (`routine_layer.json`, `field_layer.json`, `trace_layer.json`, `journal_layer.json`, `operational_layer.json`) record the journal position they represent; missing, invalid, or replay-requiring snapshots are rebuilt from journal entries.
- snapshot writes use atomic JSON file replacement.
- media content is stored as files, not as journal payloads; trace records refer to those files.
- operational settings, shift state, drafts, and time-series history are persisted separately from routine/field/trace projections and are not journal projections, though some operational actions also write journal entries.

**projection failures and DLO.**

- applying a journal entry that throws or carries an unreadable body marks that row with `JournalFlag.disputable` and records a diagnostic in one SQLite transaction; the original journal entry is left unchanged, the row is skipped on pump, and the cursor advances past it.
- an unrecognized action in a projection is recorded as a `noop` diagnostic without touching projection state, the cursor, or compaction; all three projections (`TraceLayer`, `FieldLayer`, `RoutineLayer`) follow this lenient path, while a damaged body still throws and is marked `disputable`.
- nothing blocks: there is no degraded-projection state, no retry operation, and no pause of any projection; independent projections continue regardless.
- diagnostics live in the repurposed `journal_dead_letters` table (`kind` `disputable` or `noop`, optional `action`) and are read through `listDiagnostics`; the table name is historical, individual records are diagnostic.
- `disputable` rows are preserved through compaction: collected before `clearEntries()` and re-inserted through `insertWithIdentity` with their original `origin_key` and `seq`; a conflict or exception is reported in `preserveErrors` and does not abort compaction.
- compaction and deletion of source entries are not blocked by diagnostics; `clearEntries()` no longer refuses on unresolved import conflicts, because conflicts are self-sufficient (`existing_*` columns).
- DLO and import conflicts are exported as one JSON document via `DloArchive` (version 2) with three always-present sections — `disputable`, `conflicts`, `noop` — and `buildDloCopy`; this is a diagnostic and hand-off artifact, not a sync format.
- import conflict resolution offers `keep_existing`, `choose_new`, `merge`, and `dead_letter`; `dead_letter` leaves `resolved_at` NULL so the conflict stays visible; `merge` requires a caller-supplied merged body; `resolveImportConflict` records `resolvedBy` and writes the resolution event with `JournalFlag.correction`.
- Rubka shows three diagnostic counters (`⚠︎ N` disputable, `⇄ N` import conflicts, `∅ N` noop), shown only when non-zero, each opening a list dialog; there is no retry control.

**archive exchange.**

- the ZIP archive is the manual exchange and merge mode; the archive boundaries and the exportable units are recorded in [`MD/CONVENTIONS.md`](MD/CONVENTIONS.md) and [`MD/ARCHITECTURE.md`](MD/ARCHITECTURE.md).

**generated files and tooling.**

- `lib/core/data/database.g.dart` is generated from `database.dart`; it is regenerated, not edited by hand.
- build artifacts and local exports are not committed.
- `tools/` hosts developer-only Dart entry points: `nightscribe/` (the test-data generator; its `.md` is to follow the completion of its rework), `check.dart` (local pre-commit set: analyze, focused tests, both audits), `build.dart` (build-number bump, clean, fetch, Windows and Android builds, logs in `build_win.md` / `build_apk.md`), and `audit/` (`libmap.dart`, `links.dart`, `test.dart`).

**documentation revision.**

- when adding, removing, or renaming files under `lib/`, check [`MD/LIBRARY_MAP.md`](MD/LIBRARY_MAP.md) and the related `.md` files.
- the `last modified` baselines in [`MD/LIBRARY_MAP.md`](MD/LIBRARY_MAP.md) are compared against file mtimes; the audits below are meant for that.
- when changes in `lib/` accumulate, reconcile [`MD/ARCHITECTURE.md`](MD/ARCHITECTURE.md) and [`MD/UI_FLOWS.md`](MD/UI_FLOWS.md) with actual behavior: they fall behind the code faster than the rest.
- at the start of a session, if the `Inventory reviewed:` date is stale or code changes have accumulated without matching `.md` changes, remind the user of the revision.
- [`MD/_INBOX.md`](MD/_INBOX.md) is the register of incoming corrections for `.md`: a correction is recorded there first, then applied to the target file, and its status is updated.

**audits.**

- `dart run tools/audit/libmap.dart` — compares the `last modified` baselines in [`MD/LIBRARY_MAP.md`](MD/LIBRARY_MAP.md) against file mtimes; accumulates the pending updates (modified with their actual mtime, new, deleted) in [`tools/audit/libmap.md`](tools/audit/libmap.md).
- `dart run tools/audit/links.dart` — checks relative links and repository paths in the documentation; writes [`tools/audit/links.md`](tools/audit/links.md).
- `dart run tools/audit/test.dart` — audits the test suite file by file; a file that fails or times out is quarantined into `test/_invalid/` with its name deactivated (`foo_test.dart` → `foo_test_._dart`), which keeps it out of both the `*_test.dart` runner glob and the `*.dart` analyzer glob; `test/_invalid/` is skipped on later runs. a quarantined test is invalid, not deferred: it is to be rewritten or deleted.
- the reports stay in the repository; they are informational, and the corrections are distributed by hand (see the revision rule).

**checks before finishing.**

- `dart format` on touched Dart files.
- `flutter analyze` must pass.
- `flutter test` for affected tests; quarantined files under `test/_invalid/` are not run (see `tools/audit/test.dart`).
- for journal, identity, DLO, or compaction changes, the focused tests named in [`MD/ROADMAP.md`](MD/ROADMAP.md) are run.
- `dart run tools/check.dart` runs the local set: analyze, focused tests, and both audits.
- `dart run tools/build.dart [win|apk|all] [--no-bump]` bumps the build number, cleans the cache, fetches packages, and builds Windows and Android, prepending a dated block to `build_win.md` / `build_apk.md`.
- Android release APK builds are exercised; device verification of cold- and warm-start archive opening remains a follow-up and is not to be claimed as verified.
- `flutter test tools/nightscribe/nightscribe_smoker.dart` is highly recommended for any change affecting journal replay, compaction, or import/export.

**constraints.**

- scope boundaries and the manual exchange mode are recorded in [`MD/CONVENTIONS.md`](MD/CONVENTIONS.md).
- known follow-ups (see [`MD/ROADMAP.md`](MD/ROADMAP.md)): serializing `reclaimSpace` against an active pump and concurrent transaction; feature-memory atomicity on failed journal insert; duplicate `position` rejection in `journal.ndjson`; baseline-name collisions in `_importZip`; `OperationalLayer.applySeriesMonth` rollback. these are open items, not settled behavior.

**conventions.**

- functions, procedures, variables, and parameters: all code is commented concisely in English, and a comment always starts on its own line.
- [`README.md`](README.md) is bilingual: the English half links to [`MD/README_RU.md`](MD/README_RU.md) from under the heading, and the Russian half links back; every other document is English only.
- the Russian text is primary and follows the genprox protocol ([`MD/GTP.md`](MD/GTP.md)); the English text strives to keep stylistic similarity.
- journal-like files ([`CHANGELOG.md`](CHANGELOG.md) and comparable logs) receive updates prepended at the top, each block carrying a date and time mark; older entries are never reordered below newer ones.
- handedness is applied to control clusters only — pults, mosaics, dialog button rows, Rubka columns; the global layout stays LTR.
- dialog button rows follow `ActionRow`: the dangerous or interrupting action is far from the thumb, the obvious one close, the middle in between; only the dangerous and irreversible action is signaled; the row wraps, and the number of buttons does not matter.
- after a commit, a follow-up test-refactoring task is filed.

**agent working protocols.**

- [`MD/ACP.md`](MD/ACP.md) — the code-delivery protocol: code is given only on explicit request or confirmed readiness; the change is discussed before delivery and delivery pauses when a clarifying question arises; one message carries code for exactly one file, with the path and name stated at the beginning and the end; whole files versus find/replace pairs are chosen by the one-edit-per-300-lines rule; comment discipline matches the conventions above. documentation and other non-code files are edited directly in the working tree.
- [`MD/GTP.md`](MD/GTP.md) — the text-generation protocol applied to all non-code generation (chat prose, explanations); it also defines the house style of the Russian documentation.