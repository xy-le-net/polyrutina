# Polyrutina

[русская версия](MD/README_RU.md)

**purpose.** local-first Flutter application for routines, traces, and field
work. Android and Windows are the exercised platforms. the ZIP archive is the
manual exchange and merge mode; server synchronization is in design
([`MD/SYNC.md`](MD/SYNC.md), [`MD/SYNC_API.md`](MD/SYNC_API.md)), and real-time
collaboration is the next stage after it.

**artel philosophy.** Polyrutina is built around the artel idea: a voluntary
association of equals where every member sees the common result and everything
that was done, while editing rights are bounded by role. the guiding formula is
«всё видно, не всё редактируемо»: the journal is the common memory, nothing is
hidden, disputed records stay visible and are resolved in the open, and the
roles — keeper, master, journeyman, apprentice — are measures of
responsibility rather than power. see [`MD/ARTEL.md`](MD/ARTEL.md) and its
Russian counterpart [`MD/ARTEL_RU.md`](MD/ARTEL_RU.md).

**journal and identity.** every journal row has an immutable `origin_key.seq`
identity — the origin key of the database lineage, a period, and a 20-digit
zero-padded sequence. the SQLite row ID remains the local ordering key,
projection cursor, and object link. origin material is protected by Android
Keystore on Android and by Windows Credential Manager on Windows; a lost or
mismatched identity fails visibly and never relabels existing rows silently.
sequence allocation is transactional with the journal insert; compaction never
resets the counter or reuses values. pre-release database compatibility is
dropped: until release the schema changes without migration shims; on
`onUpgrade` from an old schema a `StateError` is thrown.

**data flow.** a user action calls an application-layer operation; the
operation appends a typed JSON entry; `JournalLayer` pumps it to registered
projections; the owning layer applies its types, updates its model, and
notifies listeners; the UI rebuilds. snapshots record their journal position
and are rebuilt from the journal when missing, invalid, or replay-requiring.

**features.**

- routines: named work blocks, timer state, scheduling and completion data,
  flags, repeat series with ticks and snooze, and links to field nodes.
- fields: nodes of a directed acyclic graph; a node may have multiple parents.
- traces: text, checklist, media, and geo observations linked to routines and
  fields; media bytes are separate files.
- days: calendar of routine dates, status marks, repeat corners, and signal
  flags.
- Rubka: appearance, interface, technical icon catalogue, operational controls,
  local data, archive exchange, and DLO export.
- operational settings: appearance, interface options, shift accounting,
  operational time boundaries, drafts, permission toggles, and time-series
  history.
- overdue notifications: acknowledge (ok), snooze for 15 minutes or an hour,
  and a missed-tick counter in the body.

**archive exchange.** the ZIP archive is the manual exchange and merge mode:
individual routines, individual fields and branches, and the full state are
exportable; repeat import is protected by source key; simultaneous edits are
not merged, and conflicts are reviewed one at a time. import creates local
journal rows with the receiving database's origin and does not transfer the
source installation identity or allocator state.

**projection failures and DLO.** nothing blocks: a throwing row or a damaged
body is marked `disputable` and skipped, an unrecognized action in any of the
three projections is recorded as a `noop` diagnostic, and an unauthorized
action (wrong role or target) is muted and disputed; no projection degrades,
pauses, or is retried. diagnostics and unresolved import conflicts are
exported as one JSON document (version 2, three sections: `disputable`,
`conflicts`, `noop`) from Rubka — a diagnostic hand-off, not a sync format.
Rubka shows a diagnostics pult with bracketed counters, each opening a list
dialog.

**server synchronization (in design).** the server is the source of truth for
the shared journal: an append-only event log where the server assigns a global
sequence while keeping each event's `origin_key.seq`, with an archivist for
history and a herald for operational projections and snapshots; device-signed
events (Ed25519), role/grants events in the journal, do mute & dispute, per-artel
isolation, and MinIO for media. the draft whitepaper, requirements, and open
decisions are in [`MD/SYNC.md`](MD/SYNC.md); the contract and schema are in
[`MD/SYNC_API.md`](MD/SYNC_API.md).

**tooling.** `tools/go.dart` is the single starter: `check` (analyze and both
documentation audits), `prepare` (clean, pub get, analyze), `build`
(Windows/Android release builds, APK renamed to `polyx-<version>.apk`),
`quarantine` (isolated test run; failing or timed-out files move to
`test/_invalid/` and are recorded in `tools/audit/test.md`; `--repass`
restores fixed tests), and `full` (the whole sequence with a summary).
`tools/audit/libmap.dart` and `tools/audit/links.dart` produce the
documentation audit reports; `tools/nightscribe/` is the deterministic
test-data generator. details in [`tools/TOOLS.md`](tools/TOOLS.md) and
[`tools/nightscribe/NIGHTSCRIBE.md`](tools/nightscribe/NIGHTSCRIBE.md).

**current status.** local journal, routine/field/trace projections, timers,
scheduling, repeat series, traces and media, calendar, shift accounting, ZIP
exchange, compaction, immutable `origin_key.seq` identities, no-block
diagnostics (`disputable`/`noop`), DLO version 2 and conflict export,
import-conflict review, repeat controls and overdue actions, overlay sub-pult
sheet, permission toggles, and the icon catalogue removed / tech block
placeholder are implemented. `flutter analyze` passes; focused compaction,
trace-replay, field-replay, and journal-rollback tests pass; the Android
release APK builds. tests quarantined under `test/_invalid/` are to be
rewritten. device verification of cold- and warm-start archive opening
remains a follow-up.

**known follow-ups.** serializing `reclaimSpace`; feature-memory atomicity on
failed journal insert; duplicate `position` rejection in `journal.ndjson`;
basename collisions in `_importZip`; `OperationalLayer.applySeriesMonth`
rollback; performance baselines; rewriting quarantined tests; server
synchronization design decisions in [`MD/SYNC.md`](MD/SYNC.md); nightscribe
smoke-run findings.

**documentation.** all project documentation lives under `MD/`, except this
overview, the change log, and the agent operating instruction:

- [`AGENTS.md`](AGENTS.md) — operating instruction for coding agents: working
  group, required reading, boundaries, journal identity, projection
  diagnostics, tools and checks, protocols.
- [`MD/_2UI.md`](MD/_2UI.md) — onboarding brief for a UI agent: the project,
  the rules, UI conventions, the APIs, the current state, what is pending,
  the tools, the reading order.
- [`MD/_2IO.md`](MD/_2IO.md) — onboarding brief for an IO agent: the project,
  the rules, the journal model, the projections, diagnostics/DLO/compaction,
  the server sync drafts, the current state, what is pending, the tools, the
  reading order.
- [`MD/ARCHITECTURE.md`](MD/ARCHITECTURE.md) — current implementation: source
  layout, state and data flow, journal and persistence, projection
  diagnostics, DLO, archive exchange, main projections, domain relationships.
- [`MD/LIBMAP.md`](MD/LIBMAP.md) — file-by-file inventory of `lib/`: per-file
  purpose, main types, key members, and `last modified` baselines compared by
  the libmap audit.
- [`MD/UI_FLOWS.md`](MD/UI_FLOWS.md) — supported user journeys (routines,
  traces, calendar, archive exchange, diagnostics, configuration) with links
  to the presentation code and typical usage scenarios.
- [`MD/ROADMAP.md`](MD/ROADMAP.md) — project state, active work plan, planned
  UI and routine work, verification items, accessibility plan, deferred
  items, and future architecture.
- [`MD/CONVENTIONS.md`](MD/CONVENTIONS.md) — scope, agreed conventions on
  journal identity and DLO, test quarantine, completion conditions, archive
  and compaction boundaries.
- [`MD/ARTEL.md`](MD/ARTEL.md) — artel philosophy: transparency and bounded
  editing, roles (keeper, master, journeyman, apprentice), the journal as
  common memory, what the artel rejects (LWW, CRDT, hidden rules).
- [`MD/ARTEL_RU.md`](MD/ARTEL_RU.md) — the Russian original of the artel
  philosophy.
- [`MD/SYNC.md`](MD/SYNC.md) — server synchronization whitepaper (draft):
  event-sourced exchange, global sequence, archivist and herald, snapshots,
  signatures and roles, per-artel isolation, infrastructure requirements,
  open decisions.
- [`MD/SYNC_API.md`](MD/SYNC_API.md) — server synchronization contract and
  database schema (draft; to be rewritten to the taken decisions).
- [`tools/TOOLS.md`](tools/TOOLS.md) — developer tooling: the `go.dart`
  commands, quarantine and ledger, `--repass`, build and APK rename, audit
  reports, nightscribe, and typical sequences.
- [`tools/nightscribe/NIGHTSCRIBE.md`](tools/nightscribe/NIGHTSCRIBE.md) —
  the deterministic test-data generator (draft): composition, configuration,
  quotas, passes, injections, DLO, satellite, verifier, extractor.
- [`MD/GLOSSARY.md`](MD/GLOSSARY.md) — domain terms (routine, block, field,
  trace, tick-list, slot, shift, flag, journal, diagnostics, artel roles) with
  the meanings used in the project, naming conventions, repository map, and
  important distinctions.
- [`MD/ADR.md`](MD/ADR.md) — architecture decision records: local journal as
  primary record, feature/layer layout, timestamp-derived timers, DAG fields,
  ZIP exchange, `origin_key.seq` identity, superseded blocking model,
  event-time parameter, no-block diagnostics, and pre-release database policy.
- [`MD/EXAMPLES.md`](MD/EXAMPLES.md) — illustrative serialized inputs and
  expected results: routine import manifest, repeat fields, DLO version 2
  sections.
- [`MD/JOURNOPS.md`](MD/JOURNOPS.md) — journal row format, `JournalType` and
  `JournalFlag` bit order, and every operation that writes an entry (routine,
  repeat/tick, trace, field, operational, import, diagnostics), with body
  shapes and compaction rules.
- [`MD/ACP.md`](MD/ACP.md) — code-delivery protocol: consent gating, one file
  per message, path and name at start and end, whole files versus
  find/replace pairs (~400 lines), mode recommendation, «ок» semantics,
  comment discipline.
- [`MD/GTP.md`](MD/GTP.md) — text-generation protocol for all non-code prose
  and the house style of the Russian documentation.
- [`MD/_INBOX.md`](MD/_INBOX.md) — register of incoming corrections for `.md`
  files: recorded first, then applied to the target, status updated.
- [`MD/ACCESSIBILITY.md`](MD/ACCESSIBILITY.md) — accessibility (draft stub).
- [`MD/HANDEDNESS.md`](MD/HANDEDNESS.md) — handedness rules (draft stub).
- [`CHANGELOG.md`](CHANGELOG.md) — notable changes prepended at the top with
  date and time marks; the `[Unreleased]` section lists current work.