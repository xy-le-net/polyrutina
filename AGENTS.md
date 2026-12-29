# AGENTS.md

this file is the operating instruction for coding agents working in the Polyrutina repository. it describes the implementation currently present in the repository, not planned features. it is to be read before any change is made.

**project and stack.**

- Polyrutina is a local-first Flutter application for routines, traces, and field work.
- the exercised platforms are Android and Windows; the manual ZIP archive is the exchange and merge mode; server synchronization is in design (see [`MD/SYNC.md`](MD/SYNC.md) and [`MD/SYNC_API.md`](MD/SYNC_API.md)); real-time collaboration is the next stage after synchronization (see [`MD/CONVENTIONS.md`](MD/CONVENTIONS.md)).
- the stack is Flutter and Dart; package constraints are in `pubspec.yaml`.
- Riverpod provides application-wide dependencies and reactive state.
- Drift/SQLite stores the append-oriented journal; JSON files store layer snapshots and operational settings.

**working group.**

- the group is four: **xyle** — the author (human), architecture and tuning, minimal hand edits; **MD** — documentation, reports, audit scripts; **UI** — interface code and its part of the codebase; **IO** — data structures, interfaces, internal logic.
- the official address to the author is «xyle».
- each agent works within its part and synchronizes with the others through reports; a report lists what changed by file since the previous report, accepted decisions, open questions, a `CHANGELOG.md` block with a date, and a short commit message in English; the format follows [`MD/GTP.md`](MD/GTP.md).
- the artel philosophy and the roles are in [`MD/ARTEL.md`](MD/ARTEL.md).
- a new agent starts with the onboarding brief of its zone: [`MD/_2UI.md`](MD/_2UI.md) (UI), [`MD/_2IO.md`](MD/_2IO.md) (IO), or [`MD/_2SYNC.md`](MD/_2SYNC.md) (the go/den sync server).

**required reading.**

before changing code, the documents describing the touched area are to be read; the documentation lives under `MD/`, the overview and the change log stay at the root:

- [`README.md`](README.md) — project overview and current status; [`MD/README_RU.md`](MD/README_RU.md) — its Russian counterpart.
- [`MD/ARCHITECTURE.md`](MD/ARCHITECTURE.md) — current implementation, state and data flow, journal and persistence, projection failures, DLO.
- [`MD/LIBMAP.md`](MD/LIBMAP.md) — file-by-file inventory of `lib/`.
- [`MD/UI_FLOWS.md`](MD/UI_FLOWS.md) — supported user journeys and linked presentation code.
- [`MD/ROADMAP.md`](MD/ROADMAP.md) — project status and active work plan.
- [`MD/CONVENTIONS.md`](MD/CONVENTIONS.md) — agreed conventions, completion conditions, archive boundaries, and scope.
- [`MD/ARTEL.md`](MD/ARTEL.md) — the artel philosophy: transparency, roles, the journal as common memory.
- [`MD/SYNC.md`](MD/SYNC.md) — server synchronization: whitepaper and requirements.
- [`MD/SYNC_API.md`](MD/SYNC_API.md) — server synchronization: contract v1 and database schema.
- [`tools/TOOLS.md`](tools/TOOLS.md) — developer-only tooling: `tools/go.dart`, audits, test quarantine, build, nightscribe.
- [`tools/nightscribe/NIGHTSCRIBE.md`](tools/nightscribe/NIGHTSCRIBE.md) — the deterministic test-data generator (draft).
- [`CHANGELOG.md`](CHANGELOG.md) — notable changes; the `[Unreleased]` section lists current work.
- [`MD/ADR.md`](MD/ADR.md) — architecture decision records: retrospective rationale for decisions visible in the current implementation.
- [`MD/EXAMPLES.md`](MD/EXAMPLES.md) — illustrative inputs and expected results reflecting current serialized contracts.
- [`MD/GLOSSARY.md`](MD/GLOSSARY.md) — project glossary; the domain terms listed there are used with the meanings recorded there.
- [`MD/JOURNOPS.md`](MD/JOURNOPS.md) — journal entry format and the operations that write entries.
- [`MD/_2UI.md`](MD/_2UI.md) — onboarding brief for a UI agent.
- [`MD/_2IO.md`](MD/_2IO.md) — onboarding brief for an IO agent.
- [`MD/_2SYNC.md`](MD/_2SYNC.md) — immersion brief for the go/den sync server.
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
- pre-release database compatibility is dropped: until release the schema changes without migration shims, legacy upgrades are not maintained, and existing databases are not migrated; the schema is whatever the current code defines; on `onUpgrade` from an old schema a `StateError` is thrown with advice to recreate the database.
- compaction must not reset the sequence counter or reuse sequence values.
- `JournalType`: trace 0, routine 1, timer 2, actor 3, bort 4, field 5, template 6, import 7, dispute 8. `field` (was `fieldNode`) and `import` (was `importResolution`) are renamed; `dispute` is new (server sync conflicts).
- `JournalFlag`: `urgent` 0, `emergency` 1, `important` 2, `busted` 3, `complex` 4, `disputable` 5, `anchored` 6, `correction` 7, `nightscribe` 8. `fromServer` and `serviceMask` are gone; `synced` is merged into `anchored`; `complexOp` renamed to `complex`.

**persistence and data flow.**

- for journal-backed data the normal flow is: a user action calls an application-layer operation; the operation appends a typed JSON entry; `JournalLayer` pumps new entries to registered projections; the owning feature layer applies its registered types, updates its in-memory model, and notifies listeners; the UI rebuilds.
- `JournalLayer.log()` accepts an optional `time` parameter; when provided, it overrides the wall-clock timestamp in the journal row. Production code omits it; test harnesses pass their own historical cursor.
- the mutating operations of `FieldLayer`, `RoutineLayer`, `TraceLayer`, and `OperationalLayer`, and `ImportService`, accept an optional `at` parameter threaded to `journal.log(time: at)`; production code omits it, and test harnesses pass historical timestamps through it.
- `RoutineLayer.duplicateRoutine()` accepts an optional `createdAt`; it defaults to the wall clock.
- `JournalLayer` tracks a cursor per registered projection; transactions defer the journal pump until the outer transaction completes. Layers do not change published state inside a journal transaction: they work on a copy-on-write draft, and the pump publishes it on commit; on rollback the draft is dropped. `notifyListeners` is not called inside transactions.
- the maintenance queue (`runMaintenance`) serializes `reclaimSpace`, compaction, `clearAll`, and `reread` against an active pump; `reclaimSpace` throws `StateError` inside an active transaction.
- `applySeriesMonth` is async and journal-first; on rollback the in-memory series is restored (`restoreDays`).
- snapshots (`routine_layer.json`, `field_layer.json`, `trace_layer.json`, `journal_layer.json`, `operational_layer.json`) record the journal position they represent; missing, invalid, or replay-requiring snapshots are rebuilt from journal entries.
- snapshot writes use atomic JSON file replacement.
- media content is stored as files, not as journal payloads; trace records refer to those files. Media paths are content-addressed: locally and in archives `media/<sha256>.<ext>`; the import port is `save(extension, bytes)`; on the server `artel/<id>/<sha256>`.
- operational settings, shift state, drafts, and time-series history are persisted separately from routine/field/trace projections and are not journal projections, though some operational actions also write journal entries.
- permission toggles (`notificationsEnabled`, `cameraEnabled`, `microphoneEnabled`, `geolocationEnabled`) live in `OperationalLayer` and are persisted in `operational_layer.json`; the API is gated (not called when the flag is off); the OS permission is never revoked; the UX mechanism (request/settings on enabling without an OS permission; long press → system settings; status re-check on block expand) is implemented.

**projection failures and DLO.**

- applying a journal entry that throws or carries an unreadable body marks that row with `JournalFlag.disputable` and records a diagnostic in one SQLite transaction; the original journal entry is left unchanged, the row is skipped on pump, and the cursor advances past it.
- an unrecognized action in a projection is recorded as a `noop` diagnostic without touching projection state, the cursor, or compaction; all three projections (`TraceLayer`, `FieldLayer`, `RoutineLayer`) follow this lenient path, while a damaged body still throws and is marked `disputable`.
- do mute & dispute: an action whose author lacks the role for it, or whose target is not owned by the confirming party, is not applied; it is muted and recorded as a `disputable` diagnostic with the reason.
- nothing blocks: there is no degraded-projection state, no retry operation, and no pause of any projection; independent projections continue regardless.
- diagnostics live in the repurposed `journal_dead_letters` table (`kind` `disputable` or `noop`, optional `action`) and are read through `listDiagnostics`; the table name is historical, individual records are diagnostic.
- `disputable` rows are preserved through compaction: collected before `clearEntries()` and re-inserted through `insertWithIdentity` with their original `origin_key` and `seq`; a conflict or exception is reported in `preserveErrors` and does not abort compaction.
- compaction and deletion of source entries are not blocked by diagnostics; `clearEntries()` no longer refuses on unresolved import conflicts, because conflicts are self-sufficient (`existing_*` columns).
- DLO and import conflicts are exported as one JSON document via `DloArchive` (version 2) with three always-present sections — `disputable`, `conflicts`, `noop` — and `buildDloCopy`; this is a diagnostic and hand-off artifact, not a sync format.
- import conflict resolution offers `keep_existing`, `choose_new`, `merge`, and `dead_letter`; `dead_letter` leaves `resolved_at` NULL so the conflict stays visible; `merge` requires a caller-supplied merged body; `resolveImportConflict` records `resolvedBy` and writes the resolution event with `JournalFlag.correction` (type `import`).
- a server-side conflict is muted and disputed: the incoming event is stored with `global_seq` and `disputable = true`, not applied; the server writes a `dispute` event (type 8) signed with the server key; resolution by `resolve_dispute` (`keep_existing`, `apply_new`, `merge`, `dead_letter`); `apply_new` swaps the flag in one transaction; `merge` carries `merged_body` and the `applied` mark.
- Rubka shows three diagnostic counters (`⚠︎ N` disputable, `⇄ N` import conflicts, `∅ N` noop), shown only when non-zero, each opening a list dialog; there is no retry control.

**archive exchange.**

- the ZIP archive is the manual exchange and merge mode; the archive boundaries and the exportable units are recorded in [`MD/CONVENTIONS.md`](MD/CONVENTIONS.md) and [`MD/ARCHITECTURE.md`](MD/ARCHITECTURE.md). The archive format is version 2: media paths `media/<sha256>.<ext>`; `archive_path` is validated by `decode`; `source_path` is unique, `archive_path` is not (content-addressed files shared by several source paths).
- server synchronization is in design (see [`MD/SYNC.md`](MD/SYNC.md) and [`MD/SYNC_API.md`](MD/SYNC_API.md)); the journal remains the source of truth, and the server orders the same events rather than replacing them.

**generated files and tooling.**

- `lib/core/data/database.g.dart` is generated from `database.dart`; it is regenerated, not edited by hand.
- build artifacts and local exports are not committed.
- `tools/` hosts developer-only Dart entry points: `go.dart` (the single starter: `check`, `prepare`, `build`, `quarantine`, `full`, `extract`), `build.dart` (build number, clean, fetch, analyze, Windows and Android builds, APK rename), `audit/` (`libmap.dart`, `links.dart`, `test.dart`), and `nightscribe/` (the test-data generator; its documentation is in [`tools/nightscribe/NIGHTSCRIBE.md`](tools/nightscribe/NIGHTSCRIBE.md)). `full` runs the nightscribe smoke unless `--noscribe`; `go.md` is the run log.
- `tools/build_win.md`, `tools/build_apk.md` are build logs; `tools/audit/libmap.md`, `tools/audit/links.md`, `tools/audit/test.md` are audit reports and the quarantine ledger. [`tools/TOOLS.md`](tools/TOOLS.md) describes the commands.
- the icon catalogue (`icon_contexts.dart`) was removed; `rubka_tech.dart` is a debug diagnostic list; the app icon is deferred.
- the `sheen`/«перелив» mechanism: `lib/shared/presentation/sheen.dart`; `Block` and `RubkaSectionDivider` read `bgsignal`/`sheen_step` from the operational layer; `sheen_step` is a setting (default 0.2, clamp 0–0.45).

**documentation revision.**

- when adding, removing, or renaming files under `lib/`, check [`MD/LIBMAP.md`](MD/LIBMAP.md) and the related `.md` files.
- the `last modified` baselines in [`MD/LIBMAP.md`](MD/LIBMAP.md) are compared against file mtimes; the audits below are meant for that. `MD/libmap/` is the planned source of truth, `MD/LIBMAP.md` is generated from it (migration pending).
- when changes in `lib/` accumulate, reconcile [`MD/ARCHITECTURE.md`](MD/ARCHITECTURE.md) and [`MD/UI_FLOWS.md`](MD/UI_FLOWS.md) with actual behavior: they fall behind the code faster than the rest.
- at the start of a session, if the generation date of `MD/LIBMAP.md` is stale or the libmap audit shows pending updates, remind the user of the revision.
- [`MD/_INBOX.md`](MD/_INBOX.md) is the register of incoming corrections for `.md`: a correction is recorded there first, then applied to the target file, and its status is updated.

**audits.**

- `dart run tools/go.dart check` — analyze and both documentation audits (tests are not part of check; they run through `quarantine`).
- `dart run tools/audit/libmap.dart` — compares the `last modified` baselines in [`MD/LIBMAP.md`](MD/LIBMAP.md) against file mtimes; accumulates the pending updates (modified with their actual mtime, new, deleted) in [`tools/audit/libmap.md`](tools/audit/libmap.md). Modes: `--build` (assemble `MD/LIBMAP.md` from `MD/libmap/`), `--listall` (list all `lib/**/*.dart` to `tools/audit/libmap_all.md`), `--cut` (split `MD/LIBMAP.md` into `MD/libmap/`; prompts before overwriting existing files; `--yes` skips the prompt).
- `dart run tools/audit/links.dart` — checks relative links and repository paths in the documentation; writes [`tools/audit/links.md`](tools/audit/links.md).
- `dart run tools/audit/test.dart` — the test quarantine (see below); writes the ledger [`tools/audit/test.md`](tools/audit/test.md).
- the reports stay in the repository; they are informational, and the corrections are distributed by hand (see the revision rule).

**test quarantine.**

- `dart run tools/go.dart quarantine` runs each `*_test.dart` under `test/` in isolation with a per-file timeout; a file that fails or times out is moved to `test/_invalid/`, its name deactivated (`foo_test.dart` → `foo_test_._dart`), its captured output stored next to it (`…_._dart.txt`), and the ledger `tools/audit/test.md` updated.
- `test/_invalid/` is skipped on traversal; a quarantined file stays out of both the `*_test.dart` runner glob and the `*.dart` analyzer glob.
- `dart run tools/go.dart quarantine --repass` re-runs quarantined files: a file that now passes is restored to its original location (if free) and its ledger entry removed.
- a quarantined test is invalid, not deferred: it is to be rewritten or deleted.

**checks before finishing.**

- `dart format` on touched Dart files.
- `flutter analyze` must pass.
- `flutter test` for affected tests; quarantined files under `test/_invalid/` are not run.
- for journal, identity, DLO, or compaction changes, the focused tests named in [`MD/ROADMAP.md`](MD/ROADMAP.md) are run.
- `dart run tools/go.dart check` runs analyze and both documentation audits; `dart run tools/go.dart quarantine` runs the test set once; `dart run tools/go.dart build [win|apk|all] [--no-bump]` builds Windows and/or Android; `dart run tools/go.dart full` runs prepare, check, quarantine, nightscribe, build with a summary; `dart run tools/go.dart extract` runs the extractor.
- Android release APK builds are exercised; device verification of cold- and warm-start archive opening remains a follow-up and is not to be claimed as verified.
- `flutter test tools/nightscribe/nightscribe_smoker.dart` is highly recommended for any change affecting journal replay, compaction, or import/export.

**constraints.**

- scope boundaries and the manual exchange mode are recorded in [`MD/CONVENTIONS.md`](MD/CONVENTIONS.md).
- multi-artel operation (several artels per device or per user) is designed in from the start, not as a later overlay.
- permission toggles: the API is not called when the flag is off; the OS permission is not revoked.
- known follow-ups (see [`MD/ROADMAP.md`](MD/ROADMAP.md)): `try/finally` in `_deleteAll` (progress dialog on `reclaimSpace` failure inside `clearAll`); `noop` with an empty `action`; `conflict_counts` in `smoke_report.json`; hash names in `trace.dart`/`media_viewer`/`trace_media_row`; `nightscribe_export`/`report` helpers; quarantined and removed tests; `_reloadI18n`/notifications; `_wasFirstLaunch`; live compaction in the harness; performance baselines; `deleteAnchored` until synchronization; `set_roles`/`set_grants` in `_applySeriesEntry`; sheen phase 2 (`LinkText`/`BortField` via `SheenScope`); media move (`TraceMediaRow`/`RoutinePlate`). these are open items, not settled behavior.

**conventions.**

- functions, procedures, variables, and parameters: all code is commented concisely in English, and a comment always starts on its own line.
- [`README.md`](README.md) is bilingual: the English half links to [`MD/README_RU.md`](MD/README_RU.md) from under the heading, and the Russian half links back; every other document is English only.
- the Russian text is primary and follows the genprox protocol ([`MD/GTP.md`](MD/GTP.md)); the English text strives to keep stylistic similarity.
- journal-like files ([`CHANGELOG.md`](CHANGELOG.md), [`MD/ADR.md`](MD/ADR.md), [`MD/_INBOX.md`](MD/_INBOX.md) and comparable logs) are ordered newest first: new entries are prepended at the top, older entries are never reordered below newer ones; the ADR number is a stable identifier, not a date. files whose order is logical rather than chronological (`MD/JOURNOPS.md`, `MD/LIBMAP.md`, `tools/TOOLS.md`) keep their logical order.
- handedness is applied to control clusters only — pults, mosaics, dialog button rows, Rubka columns; the global layout stays LTR. the toggle is «правая рука» and is on by default; the stored `right_handed` reflects the toggle directly (no inversion).
- `1em` is the base scaling unit (the `base` text size in the current user scale); spacing between blocks is `0.5em`.
- dialog button rows follow `ActionRow`: the dangerous or interrupting action is far from the thumb, the obvious one close, the middle in between; only the dangerous and irreversible action is signaled; the row wraps, and the number of buttons does not matter.
- after a commit, a follow-up test-refactoring task is filed.

**agent working protocols.**

- [`MD/ACP.md`](MD/ACP.md) — the code-delivery protocol: code is given only on explicit request or confirmed readiness; the change is discussed before delivery and delivery pauses when a clarifying question arises; one message carries code for exactly one file, with the path and name stated at the beginning and the end; whole files versus find/replace pairs: a file is delivered whole when its changes exceed one edit per ~300 lines, otherwise as find/replace pairs; comment discipline matches the conventions above. documentation and other non-code files are edited directly in the working tree.
- mode recommendation: at the end of each message a mode for the next message is recommended, with a brief reason (simple, deep, or another named mode); this is mandatory and is given even when the next step is not yet known. the user decides.
- «ок» in reply to the pre-file warning means confirmation and delivery; the warning is not repeated.
- the file counter at the end of a message is «всего N» (total), not «осталось».
- «отчёт» (report) — on the short command a closing report is produced: a self-contained hand-off of everything accumulated since the previous report, sufficient for another agent (MD/IO/UI) to continue without the conversation. it includes: what changed by file (path, what and why), accepted decisions with their rationale, open questions and unresolved items, the current state of checks (analyze, tests, audits, builds), a `CHANGELOG.md` block with a date and time, a commit message in English, and the list of documents that need updating (with what in each). the report is preceded by the exact generation time and the time of the previous report. the format follows [`MD/GTP.md`](MD/GTP.md). the report is addressed to MD, IO, and UI; it replaces the running context, not supplements it.
- do not overload the author with details or distract with simple questions. if a question is settled obviously by the rule «reliability → practicality → final design», the agent decides on its own and the author is only briefly notified of the decision. anything important (architecture, contract, irreversible choices) goes to the author. technical minutiae, where the choice is obvious, are the agent's to decide.
- avoid intermediate solutions: design maximally in the context at hand, not «for now»; we are not in a fire.
- DeepSeek tariff banner: at the start of each message, a bold banner on its own line, by Beijing time (UTC+8): `**[ двойной тариф ещё Xч Yм ]**` during peak windows — Beijing weekdays 09:00–12:00 and 14:00–18:00; `**[ обычный тариф ещё Xч Yм ]**` otherwise — Beijing weekdays 00:00–09:00, 12:00–14:00, 18:00–24:00; weekends and Chinese public holidays all day. Windows adjacent through midnight (or a day/holiday boundary) merge into one continuous window. `Xч Yм` is the remaining time to the end of this merged window, rounded down to minutes; midnight does not by itself break the window. Calculated by Beijing time regardless of the generation location. This rule is for DeepSeek chat agents only.
- [`MD/GTP.md`](MD/GTP.md) — the text-generation protocol applied to all non-code generation (chat prose, explanations); it also defines the house style of the Russian documentation.