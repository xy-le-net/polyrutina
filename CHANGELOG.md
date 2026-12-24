# Changelog

Notable changes are recorded here in human-readable form. The repository has
no release tags to establish a complete published-version history, so older
releases are not reconstructed from incomplete commit messages. `0.1.2+23` in
`pubspec.yaml` is the current package/build version, not evidence that a
release was published.

Updates are prepended at the top of this file, each block carrying a date and
time mark; older entries are never reordered below newer ones.

## [Unreleased]

### 2026-12-24 12:00 — permission toggles, JournalType renames, pre-release DB drop, onboarding briefs

- permissions: four flags in `OperationalLayer` (`notificationsEnabled`,
  `cameraEnabled`, `microphoneEnabled`, `geolocationEnabled`; default true;
  persisted); gates in `NotificationService` (`enabled`; `cancelAll()` on
  disable, the OS permission is not revoked), `media_picker`, `audio_dialog`,
  `geo_picker`; `RubkaPermissions` two-state checkbox; the UX mechanism
  (request/settings on enabling without an OS permission; long press → system
  settings) is pending.
- `JournalType`: `field` (was `fieldNode`), `import` (was `importResolution`),
  `dispute` (new, 8); `import` covers import and conflict resolution.
- pre-release database compatibility dropped: `onUpgrade` from an old schema
  throws `StateError`; `_upgradeToV7` removed; `database.g.dart` regenerated.
- `icon_contexts.dart` removed; `rubka_tech.dart` is a placeholder; the app
  icon is deferred.
- `tools/nightscribe/NIGHTSCRIBE.md` added (draft); the extractor
  (`extract.json`/`extract.md`); the smoke run passes with the recorded
  numbers and open findings (media shares, `setRepeat`, schedule window,
  `noop` with an empty `action`, `conflict_counts`).
- `MD/TOOLS.md` moved to `tools/TOOLS.md`; links updated across the docs;
  `MD/GTP.md` restored (local path removed).
- onboarding briefs: `MD/_2UI.md`, `MD/_2IO.md` (referenced from `AGENTS.md`
  and both READMEs).
- `MD/SYNC.md` and `MD/SYNC_API.md` drafts; decisions recorded (signature
  string v1, conflict by `(origin_key, origin_seq)`, `dispute` event signed
  with the server key, `resolve_dispute`, `grants` in `roles`, Go with golden
  tests, `N = 0`, per-artel DB, media prefix, limits, errors, client model).
- docs wave: `ARCHITECTURE`, `LIBMAP`, `JOURNOPS`, `GLOSSARY`, `ROADMAP`,
  `AGENTS`, `README`/`README_RU`, `ARTEL`/`ARTEL_RU`, `ADR` (newest-first
  ordering; ADR-010), `EXAMPLES`, `_INBOX` cleared; `links` and `libmap`
  clean; 19/19 tests pass; builds succeed.

### 2026-12-23 12:00 — linkPath, confirmations without a second dialog, icon and pult calibration; docs wave
Documentation is synchronized with the accumulated reports (2026-12-20…23):
rules, artel philosophy, tooling, repeat series, field import, the libmap
rename, and the server synchronization draft.

- `AGENTS.md` — working group xyle/MD/UI/IO and the official address «xyle»;
  required reading extended with `ARTEL.md`, `SYNC.md`, `TOOLS.md`; pre-release
  database compatibility dropped; do mute & dispute; multi-artel operation
  designed in from the start; tools moved to `tools/go.dart`; test quarantine
  section; `routine_plate_test` and `Inventory reviewed` removed; protocols
  updated (one edit per ~400 lines, mandatory mode recommendation, «ок»
  semantics, «всего N» counter, report command, no intermediate solutions).
- `MD/ACP.md` — 300 → ~400 lines; «ок» semantics, mode recommendation,
  «всего N», pre-file warning; xyle; links to `GTP.md` and `AGENTS.md`.
- `MD/CONVENTIONS.md` — scope (sync in design, real-time next); pre-release DB
  compatibility dropped; do mute & dispute; test quarantine with ledger and
  `--repass`; completion conditions aligned.
- `README.md`, `MD/README_RU.md` — rewritten: artel philosophy, repeat series,
  overdue actions, server synchronization draft, `tools/go.dart` and
  quarantine, updated status/follow-ups, and an expanded documentation list
  with a summary for every `.md`.
- `MD/ARTEL.md`, `MD/ARTEL_RU.md` — artel philosophy: transparency and bounded
  editing, roles (`keeper`/`master`/`journeyman`/`apprentice`), device
  signature, do mute & dispute, multi-artel operation, archivist and herald,
  rejected approaches.
- `MD/TOOLS.md` — synchronized with `go.dart` (`check`, `prepare`, `build`,
  `quarantine`, `full`), APK rename, quarantine ledger, `--repass`; build logs
  under `tools/`.
- `MD/ARCHITECTURE.md` — repeat series and ticks; overdue notices with three
  actions; `OverlayEntry` sheet and «sheet → dialog» order; `confirm*`,
  `disabled`, `sign`; inner counter-signal rims; `LinkPath`; days/routines
  tabs; `rubka_tech`/`icon_contexts`; field import; `compactor at:`; drop of
  pre-release compatibility; server synchronization section (draft).
- `MD/UI_FLOWS.md` — root `Pult`, repeat controls and `↻︎`, overdue notices,
  calendar today/grouping, diagnostics pult, technical block, import progress.
- `MD/JOURNOPS.md` — repeat/tick events; `set_schedule` semantics; notice
  events → `noop`; `attach_file` carries a `files` list; field import; do mute &
  dispute; `set_role`; pre-release drop.
- `MD/GLOSSARY.md` — new terms (repeat, missed, draft label, busted, artel,
  roles, archivist, herald, device key, mute & dispute); `_polyx` removed;
  `LIBMAP.md` and `test/_invalid/`.
- `MD/LIBMAP.md` — renamed from `LIBRARY_MAP.md`; `tools/` section removed
  (link to `MD/TOOLS.md`); `Generated:` instead of `Inventory reviewed:`;
  `root_pult.dart` removed; `action_row.dart`, `link_path.dart`,
  `icon_contexts.dart`, `rubka_tech.dart` added; entries updated for repeat,
  ticks, `localEntryAtOffset`, `compactor at:`, `OverlayEntry`, `LinkText`,
  `Block`, `days_tab`, `routines_tab`, `rubka_data`, and the pre-release drop.
- `MD/ROADMAP.md` — state reviewed; Done/In progress updated (repeat, UI
  rework, tools, field import, artel, SYNC draft; tick-lists as the next-commit
  plan; repeat part 2; dictionary wave 2; quarantined tests); obsolete items
  removed.
- `MD/ADR.md` — entries ordered newest first; ADR-010 added (drop pre-release
  database compatibility); ADR-006 consequences corrected; ADR-009 extended
  with mute & dispute; server sync noted in ADR-001/005.
- `MD/EXAMPLES.md` — repeat fields instead of notice; repeat events; DLO
  version 2 example; trace correction with `files`; field import note.
- `MD/_INBOX.md` — cleared after distributing the accumulated entries; header
  gains the newest-first rule.
- `tools/go.dart`, `tools/build.dart`, `tools/audit/libmap.dart`,
  `tools/audit/links.dart`, `tools/audit/test.dart` — the tooling described in
  `MD/TOOLS.md`; APK renamed to `polyx-<version>.apk`; quarantine ledger
  `tools/audit/test.md`; `tools/check.dart` retired.

### 2026-12-22 12:00 — repeat series, field import fixes, nightscribe roots/orphans/determinism

- `routine_layer` — `setRepeat`/`clearRepeat`/`answerTick`/`snoozeTick`; repeat/tick journal events; `set_schedule` past answers tick; notice events → `noop`.
- `report` — notice → repeat fields.
- `import` — field tree restored always; root created as a regular field; journal-copy layer deltas; 5 % row progress.
- `repository` — `localEntryAtOffset`; `insertWithIdentity` allows null `sourceId`.
- `compactor` — `at:` parameter; `time: at`; children omitted in the first trace pass.
- `nightscribe` — roots/branches by formulas; BFS reachability cache; orphans allowed; `onCompaction(int at)`; conflict satellite; trial write; config formulas; weights; coefficients removed.
- `tools/audit/test.dart` — per-file test audit, quarantine to `test/_invalid/`.
- UI: notice → repeat pult in the card and block; repeat mark `↻︎`; checklist chip; overdue actions; calendar today/repeat corners; overlay sub-pult; `ActionRow`; `LinkText`/`LinkPath`; `rubka_tech`/`icon_contexts`; `package_info_plus`.
- tests for the old blocking model removed (to be rewritten).

### 2026-12-21 12:00 — root pult, confirmations, overlay sub-pult, technical block

- `main` — root pult on `smallSide`; `_openTabsSheet` passes the navigator overlay; `_sheetOpen` dropped; `closePultSheet` on back; `calendarTodayTick` on calendar; global scrollbars removed; alpha label via `PackageInfo`.
- `pult_sheet` — `OverlayEntry` with explicit `OverlayState`, translucent barrier, `closePultSheet`; top inset from `smallSide`.
- `pult_core` — `confirmTitle`/`confirmSubtitle`/`confirmLabel`/`cancelLabel` + confirm dialog on second tap; `disabled`; `sign`; external signal border removed.
- `link_text` — `color`/`bgColor`, inner counter-signal border.
- `root_pult` — removed; the root button is a plain `Pult` (`Icons.dashboard`).
- `routines_tab` — `ActionRow` import; path to the first visible routine; icon updates; dead locals removed.
- `days_tab` — flag chips like trace chips; category marks; path without separator; repeat corners via `CustomPaint`; `rootSide`/`markStroke` removed.
- `routine_card`/`routine_block_view`/`screen_header` — `side = smallSide`; repeat pult; description totals via `RichText`; optional `onToggleShowAll`.
- `routine_plate` — repeat mark + `onEditSchedule`; checklist chip to last open.
- `block` — trailing cap measured against natural mosaic height.
- `rubka_tech` + `icon_contexts` — used pairs only.
- `import_service` — 5 % row progress.
- `time_log_dialog` — month spelled out; slot log without repeated names.
- `i18n` — confirm/snooze/missed/repeat keys; short states with periods; condensed confirmations; `common.wait` → «в процессе.».
- `pubspec` — `package_info_plus`.

### 2026-12-20 12:00 — no-block diagnostics, repeat series, year horizon

- flags reordered (`busted` 3, `complex` 4, `disputable` 5, `anchored` 6, `correction` 7, `nightscribe` 8; `fromServer`/`serviceMask` dropped).
- journal layer: no blocking, no health, no `retryProjection`; `disputable` rows skipped on pump; unknown actions → `noop` diagnostic; diagnostics access.
- repository: `insertImported` → `insertWithIdentity` (null `sourceId`); `recordDiagnostic`/`listDiagnostics`/`markDisputable`; self-sufficient import conflicts; `resolvedBy`; `deleteMediaPathMapping`; anchored renames.
- schema v7: `journal_dead_letters(kind, action)`, no `resolved_at`; `projection_health` dropped; `import_conflicts(existing_*)`; regenerate `database.g.dart`.
- projections: unified lenient path; routine repeat/tick events; operational shifts take `at`.
- DLO v2: three sections (`disputable`, `conflicts`, `noop`).
- import: media mapping rollback; layer deltas for journal copy; repeat on import; field tree always restored; imported root as a regular field.
- Rubka: diagnostics counters, no `retryProjection`, DLO export on the pult itself.
- nightscribe: two-mode injections, repeat actions, year horizon, cursor-based schedule window, sticky 3% incompletes, conflict satellite ZIP, conflict-resolution step in verifier, trial write checks the sequence allocator.
- tests for the old blocking model removed (to be rewritten).

### 2026-12-19 12:00 — inbox distributed: no-block diagnostics, schema v7, DLO v2

The `MD/_INBOX.md` entry on the no-block journal rework is applied to the
target documents. The blocking model (`degradedProjections`,
`projectionFailures`, `retryProjection`, `JournalProjectionHealth`,
`resolved_at` in the dead-letter table) is replaced by diagnostics
(`disputable`/`noop`); flags are reordered (`busted` 3, `complex` 4,
`disputable` 5, `anchored` 6, `correction` 7, `nightscribe` 8; `fromServer`
and `serviceMask` dropped); schema is v7; DLO is version 2 with three
sections; all three projections follow the lenient path.

- `AGENTS.md` — projection failures section rewritten; fields and routines no
  longer strict; the no-op task marked done; the `journal_media_mappings`
  follow-up removed.
- `MD/ARCHITECTURE.md` — projection failures and DLO sections rewritten for
  the no-block model and DLO v2.
- `MD/CONVENTIONS.md` — the diagnostic rule and completion conditions
  rewritten.
- `MD/GLOSSARY.md` — dead-letter, disputed, and lenient-path entries
  rewritten.
- `MD/ADR.md` — ADR-006 consequences corrected; ADR-007 marked superseded;
  ADR-009 added.
- `README.md`, `MD/README_RU.md` — projection-failures, current-status, and
  follow-up paragraphs updated; `MD/CONVENTIONS.md` added to the
  documentation list.
- `MD/JOURNOPS.md` — diagnostic records, flag handling, and compaction rules
  rewritten.
- `MD/LIBMAP.md` — database, journal layer/repository, types, DLO, Rubka, and
  projections corrected; the stale audit link fixed (content only; baselines
  await the audit).
- `MD/UI_FLOWS.md` — DLO export and diagnostics counters updated.
- `MD/ROADMAP.md` — no-block diagnostics moved to Done; delivered items
  removed from deferred lists; obsolete verification items dropped.

### 2026-12-17 19:00 — inbox distributed; CI workflow and local check script

The `MD/_INBOX.md` no-op diagnostics task is applied to the target documents
and the inbox is cleared; continuous integration and a local check script are
added; the audit reports stay in the repository.

- `MD/ROADMAP.md` — the no-op diagnostics task added to In progress.
- `MD/ARCHITECTURE.md` — the planned extension of the lenient path recorded in the projection failures section.
- `MD/GLOSSARY.md` — the lenient-path term extended with the planned DLO diagnostics.
- `AGENTS.md` — the no-op diagnostic rule recorded; the audit list consolidated (`tools/audit/libmap.dart`, `tools/audit/links.dart`) without results; the reconciliation rule added: when changes in `lib/` accumulate, check `MD/ARCHITECTURE.md` and `MD/UI_FLOWS.md` against actual behavior; `dart run tools/check.dart` added to the checks.
- `MD/_INBOX.md` — the entry is cleared.
- `.github/workflows/ci.yml` — added: `flutter analyze`, focused tests (excluding the deferred `routine_plate_test.dart`), both documentation audits.
- `tools/check.dart` — added: the same checks run locally; `dart run tools/check.dart`.
- `tools/audit/libmap.md`, `tools/audit/links.md` — kept in the repository as the audit reports.

### 2026-12-17 12:00 — left-handed layout by control clusters; sub-pult stayOpen; UI fixes

The `MD/_INBOX.md` entry on no-op diagnostics is applied to the target
documents; the inbox is empty.

- `MD/ROADMAP.md` — the no-op diagnostics task added to In progress.
- `MD/ARCHITECTURE.md` — the planned extension of the lenient path recorded
  in the projection failures section.
- `MD/GLOSSARY.md` — the lenient-path term extended with the planned DLO
  diagnostics.
- `AGENTS.md` — the no-op diagnostic rule recorded in the projection failures
  and DLO section.
- `MD/_INBOX.md` — the entry is cleared.

### 2026-12-17 12:00 — left-handed layout by control clusters; sub-pult stayOpen; UI fixes

The 16.12 work was followed by corrections and new work in the 17.12 session.

- `pult_sheet.dart` — `closeOnSelect` reverted: the sheet closes on selection
  by default; the filter sub-pult stays on screen via `stayOpen: true` on the
  needed tiles, and closure happens on a tap outside the sub-pult. The sub-pult
  signal updates through `rebuildOn` and `subsBuilder` passed to
  `showPultSheet`.
- `routines_tab.dart` — the routine visibility is four independent toggles
  (running, open, scheduled, completed), checked and classified in one order;
  «open» no longer overrides neighboring toggles.
- `routine_block_view.dart`, `pult_mosaic.dart` — the mosaic is secondary:
  folds by free space, no `stackLimit`, the tiles are divided evenly by columns
  or rows, and the overflow continues the last column or row along the
  orientation; the vertical mosaic height in a slot is capped by the body
  height through the measurement in `Block`.
- left-handed layout — no global `Directionality` flip: the layout is always
  LTR, and only the control clusters (pults, mosaics, dialog buttons, Rubka
  columns) are flipped; `RubkaColumns` follows the same principle and is
  refreshed under the wrapper.
- `action_row.dart` — added `ActionRow`: the dangerous or interrupting action
  is far from the thumb, the obvious action close, the middle in between; only
  the dangerous and irreversible one is signaled; the row wraps (`Wrap`), the
  number of buttons does not matter.
- colors — the neutral pair is `fg`/`bg`, the signal pair `fgsignal`/`bgsignal`;
  `LinkText` gained `color` and `bgColor` parameters.
- signs — `⚒` for `busted`, `¶` for an edited time; `⚠︎` (U+26A0 U+FE0E) for
  `disputable`, deferred until the IO layers return.
- `rubka_interface.dart` / `operational_layer.dart` — the hand switch is named
  «правая рука» and on by default; internally the old `right_handed` is stored
  with inverted display.
- `report.dart` — the copy export encodes the entries and media before the
  isolate, so `Isolate.run` no longer receives `JournalEntry` or
  `JournalArchiveMedia` objects (the «invalid argument» cause).
- `control_row.dart` — the reservation under the root pult uses the full `side`
  instead of `smallSide`, fixed in the routines list, calendar, card, header.
- `media_viewer.dart` — audio duration updates on `setFilePath` through
  `setState`; `trace_media_row.dart` groups by effective kind by extension,
  matching the viewer.
- `rubka_data.dart` — the DLO panel adds the gap before its pult only when the
  counter is present; the Rubka divider is a full-width simple row instead of a
  `RubkaColumns` wrapper.

**Deferred until the IO layers return.** `⚠︎` signs on the body and ancestors
by `affectedByDisputable`; `⚒` propagation to field and trace ancestors; the
«needs attention» filters in the routines list; diagnostic counters and the
three-section DLO in Rubka; `retryProjection` cleanup; the `insertImported` →
`insertWithIdentity` rename; the diagnostics shim; returning
`routine_flags.dart` to `JournalFlag.complex`; mirroring the root pult in
`main.dart` after the left-hand check.

### 2026-12-14 17:00 — scope caveats moved to CONVENTIONS.md; architecture and glossary deduplicated

- `MD/CONVENTIONS.md` — new Scope section: server synchronization out of
  scope; the ZIP archive is the manual exchange and merge mode; local secrets
  and allocator state are never exported.
- `AGENTS.md` — the repeated scope and archive caveats replaced by pointers
  to `MD/CONVENTIONS.md` and `MD/ARCHITECTURE.md`.
- `MD/ARCHITECTURE.md` — the journal row format and the lenient-path wording
  replaced by references to `MD/JOURNOPS.md` and `MD/GLOSSARY.md`; the header
  now points to both.
- `MD/GLOSSARY.md` — the long definitions for journal, dead letter, lenient
  path, projection, and nightscribe shortened to pointers.

### 2026-12-14 16:00 — conventions split out of the roadmap; changelog In progress dropped

- `MD/CONVENTIONS.md` — new: agreed conventions (journal identity and DLO),
  completion conditions, and archive and compaction boundaries moved out of
  `MD/ROADMAP.md`.
- `MD/ROADMAP.md` — the Done section condensed to a summary with a pointer to
  `CHANGELOG.md`; the moved sections replaced by a link to `CONVENTIONS.md`.
- `AGENTS.md` — required reading extended with `MD/CONVENTIONS.md`; `.md`
  mentions turned into links.
- `CHANGELOG.md` — the `In progress` section dropped: current work is kept
  in `MD/ROADMAP.md`, the changelog keeps historical blocks only.

### 2026-12-14 14:00 — documentation moved to MD/; protocols renamed; audit script

Documentation is consolidated under `MD/`; the overview, the operating
instruction, and the change log stay at the root. English-only documents
remain; the only Russian counterpart is `MD/README_RU.md`. The merge-marker
conflicts in `ADR.md`, `GLOSSARY.md`, `ROADMAP.md`, `AGENTS.md`, and
`LIBMAP.md` were resolved in favour of the `ui_wrx` branch (now merged to
main), with the HEAD wording kept for the `trace_layer.dart` entry in
`LIBMAP.md` and for the required-reading block in `AGENTS.md`.

- `AGENTS.md` — required reading rewritten for `MD/`; `TODO.md` and all
  `*_ru.md` except `README_RU.md` removed; ZIP described as the manual exchange
  and merge mode; `TraceLayer` lenient path and the strict field/routine paths
  recorded; documentation-revision rule added (compare `last modified`
  baselines, remind at session start when stale, `MD/_INBOX.md` as the
  register of incoming corrections); `tools/` section reduced.
- `MD/ARCHITECTURE.md` — relative links re-rooted from `MD/` (`../lib`,
  `../test`, `../pubspec.yaml`); archive exchange section rewritten; lenient
  trace path recorded and opposed to strict projections; tick-list recorded as
  a planned trace kind.
- `MD/ROADMAP.md` — `TODO.md` row removed; nightscribe duplicate entries
  merged and the «tools not committed» line dropped; `in progress` reduced to
  «checks passed, tuning continues»; the deferred `trace_layer.dart` decision
  removed; piece 3 second slice and media ghosts added; tick-list added to
  planned work; export of individual fields and branches added to work in
  progress; archive boundaries rewritten.
- `MD/LIBMAP.md` — links re-rooted; `tools/` section reduced; entries for
  the second slice (routines tab, plate, block view, trace field, pult sheet,
  block, Rubka data, report, media viewer, media row, `pult_mosaic.dart`)
  added; `md_audit.dart` mentioned.
- `MD/GLOSSARY.md` — nightscribe row taken from `ui_wrx`; tick-list term
  added; lenient-path term added; ZIP wording changed to manual exchange and
  merge; repository map updated for `MD/`.
- `MD/JOURNOPS.md` — duplicate journal format sections merged; missing
  routine operations block restored; trace operations aligned with the code
  (creation without `action`, corrections with `target`); compaction row
  preservation of `disputable` rows recorded.
- `MD/UI_FLOWS.md` — links re-rooted; archive section rewritten as manual
  exchange; tick-list and field/branch export mentioned.
- `MD/ADR.md`, `MD/EXAMPLES.md` — merge markers cleared; ADR-005 note taken
  from `ui_wrx`; examples unchanged except for the exchange note.
- `MD/ACP.md`, `MD/GTP.md` — renamed from `agent-code-protocol.md` and
  `genprox-text-protocol.md`; content unchanged.
- `MD/README_RU.md` — renamed from `README_ru.md`, links re-rooted; the
  reduced Russian overview follows the English `README.md`.
- `README.md` — reduced to the core: purpose, journal and identity, data flow,
  features, archive exchange, projection failures, status, follow-ups,
  documentation index.
- `tools/md_audit.dart` — added: parses the `last modified` baselines from
  `MD/LIBMAP.md`, walks `lib/`, reports deleted, new, and modified files;
  `--update` rewrites the baselines.
- `MD/_INBOX.md` — replaces the former `inbox.md`; the inbox work item is
  applied to the affected documents (routine list pults, block mosaics, Rubka
  data rows, media viewer fixes, diagnosed causes, deferred media ghosts).
- removed: `TODO.md`, `TODO_ru.md`, `README_ru.md`, `AGENTS_ru.md`,
  `ARCHITECTURE_ru.md`, `ROADMAP_ru.md`, `CHANGELOG_ru.md`,
  `LIBMAP_ru.md`, `inbox.md`, `agent-code-protocol.md`,
  `genprox-text-protocol.md`.

**Consequences.** one documentation root under `MD/`; relative links inside
`MD/` point up one level to the source tree; the root keeps `README.md`,
`AGENTS.md`, and `CHANGELOG.md`; the revision audit is reproducible via
`dart run tools/audit/libmap.dart`.

### 2026-12-14 12:00 — routine list pults, block mosaics, Rubka data rows, media viewer fixes

Ten files were touched across nine editing sessions: six under
`tools/nightscribe/`, one under `lib/features/export_import/application/`, plus
two JSON configuration files and one auxiliary import in the compactor.

- `routines_tab.dart` — basket visibility split into independent toggles; the
  collapse toggle moved to the bottom-right corner; filters became a sub-pult
  on long press with labels; the sub-pult rebuilds on layer notification
  (`rebuildOn`, `subsBuilder`).
- `routine_plate.dart` — trace indicators: one chip per present kind in one
  row; the checklist icon aligned with the slot pult; the ticker time
  repositioned relative to the pult by handedness.
- `assets/i18n.json` — sub-pult label keys in four dictionary languages.
- `routine_block_view.dart` — fixed mosaic assembly order (the cause of
  disappearing slot pults); vertical mosaic in `bodyTrailing`; horizontal
  mosaic of summary pults after the text trace; trace actions laid out as
  separate tiles.
- `trace_field.dart` — removed the now-unnecessary `TraceFieldActions`.
- `pult_mosaic.dart` — rewritten: folding by free space, no `stackLimit`,
  continuation in the orientation direction on overflow.
- `pult_sheet.dart` — `closeOnSelect` parameter; by default the sheet does not
  close on select and closes on tap outside the sub-pult (reverted in the
  17.12 session to closing on select with `stayOpen` on the needed tiles).
- `block.dart` — `bottomStrip` slot; body height measurement and side column
  height limit; the block became a `StatefulWidget`.
- `rubka_data.dart` — «journal» row with the «reread» pult (delete and compress
  are its sub-pults); «media» row in the same form; media list as a grid of
  one to three columns with a `LinkText` «ok» at the bottom.
- `report.dart` — the share call in the copy export is wrapped in `try/catch`,
  as in the slice export.
- `media_viewer.dart` — single-file index limit, audio duration update, file
  name color, correct source index on delete.
- `trace_media_row.dart` — grouping by effective kind (by extension),
  consistent with the viewer.

**Diagnosis.** the cause of disappearing slot pults was found (the mosaic was
built before the tile list was filled); «invalid argument» in the copy export
was traced to a surfaced share error (the same call is wrapped in `try/catch`
in the slice but not in the copy); the media list date stub was investigated
(`trace.id` in the absence of a routine and file gives January 1970).

**Deferred.** media ghosts (replacing the date stub with a «no date» group,
finding the owner among fields, marking a missing file) are postponed.

### 2026-12-13 19:20 — nightscribe rework; disputable rows preserved through compaction

Ten files were touched across nine editing sessions: six under
`tools/nightscribe/`, one under `lib/features/export_import/application/`, plus
two JSON configuration files and one auxiliary import in the compactor.

- `nightscribe_config.json` — the per-key comments were recast as «recommended
  default …, value here …», and a `base_time` key with the value `null` was
  added, meaning «the date of the current day». The divergence of the actual
  `k = 10` from the recommended `3`, and of `d = 2` from `3`, is now explicit.
- `nightscribe_config.dart` — a nullable `baseTime` field is parsed as
  `(json['base_time'] as num?)?.toInt()`, and an absent key leaves the plan to
  compute the date from the current day. `targetRoutines` changed from `2 * d`
  to `20 * d`, without which the raised scheduling weight would have hit a
  ceiling of four routines at `d = 2`; `toString` was extended with `baseTime`
  and the absent-file fallback aligned with the new formula.
- `nightscribe_actions.dart` — the base weight of `scheduleRoutine` was raised
  from fifteen to a hundred fifty. `_grow` gained a named `floor` parameter
  defaulting to `0.1`, with structural creations passing `0.02` so the graph
  does not run ahead of the quota; `_shrink` is capped at one through
  `min(1.0, …)`, having previously grown without bound above the target,
  contrary to its own description.
- `nightscribe_vocab.dart` — a five-value `ThreadArchetype` enum was added
  (inspection, pursuit, interrogation, incident, routine shift); `PlotThread`
  gained a required `archetype`, while `routineName` remains the preferred name
  so the earlier plan keeps working. The thread list grew from six to twelve,
  spread across the archetypes; routine names grew from ten to twenty and are
  split by archetype in `routineNamesByArchetype`, the flat `routineNames`
  remaining their union so `pickName(rng, routineNames)` is unbroken.
  Checklists grew from four sets to eleven; the `pickRoutineName` and
  `pickChecklistItemsForArchetype` pickers were added.
- `nightscribe_injections.dart` — three public entry points were introduced:
  `injectOneFailure` (a random kind of four, with the time `at`),
  `recordDeadLetter` (a wrapper over the private helper), and
  `injectOneConflict` (cloning a row with a divergent body, returning `null` on
  failure). `runInjections` is kept as a batch helper but is marked as unused by
  the plan; the injected conflict `sourceId` became
  `900000 + rng.nextInt(100000)`, so rare in-pass injections do not collide.
- `nightscribe_plan.dart` — the largest block. An `injectionsEnabled`
  constructor flag gates the injection block, leaving clean and raw passes free
  of it; `baseTime` comes from `config.baseTime ?? deterministicBaseTime()`.
  Each moment rolls a failure (0.003) or a conflict (0.0008); trace and template
  write an explicit letter, while the routine and field projections throw
  themselves, and dead letters are not deferred — the model is honest: the
  projection threw, the layer recorded. Routine selection became weighted: the
  maps `_routineLastTouch` and `_routineScheduledAt`, `_pickRoutineWeighted`
  over the five nearest past and five nearest future touches, a contribution of
  `exp(-d/τ)` with τ of a day, a `0.3` multiplier for the future, weights
  `0.1 + prox` for advancing actions and `0.5 + (1 − prox) · 0.5` for edits;
  the `_advanceRoutine` and `_editRoutine` wrappers replaced `_currentRoutine`
  everywhere. `_tryCreateThread` matches by exact name, then by the archetype
  pool, then creates a new routine from the pool, with an optional decorative
  rename at probability `0.1`. `_updateChecklistItems` now decrements at most
  two items instead of all at once; `flagPortalBusted` sets
  `JournalFlag.busted` rather than `complexOp`. The counters
  `actionsExecuted`, `unknownActions`, `blocksAttempted/Succeeded/Failed`, and
  `injectedFailures/DeadLetters/Conflicts` are public; `_execute` gained a
  `default` branch with a counter and a log, and the empty `catch` blocks around
  `startBlock`, `toggleBlockMutex`, and `respondToCall` were replaced by
  counters and stderr logging under `verbose`. Status messages are tied to shift
  endings through `_totalShiftEnds` and `_shiftEndsPerLog`.
- `nightscribe.dart` — `runOnePass` passes `injectionsEnabled: inject`, the
  `runInjections` call and `injectionReport` are gone, and `writeDlo` runs after
  compaction and only under `inject`. `NightscribePassResult` was extended with
  `injectedDeadLetters`, `actionsExecuted`, `unknownActions`, the block
  counters, and `facts`; `facts` is copied, so the report holds no reference
  into the disarmed plan.
- `nightscribe_export.dart` — both export functions return
  `({String path, int media})`, where `media` is the length of the list actually
  added to the archive. `exportBoth` no longer scans the directory by the
  `media_` prefix, an old approach that yielded zeros because inside the ZIP the
  files sit under other names.
- `nightscribe_smoker.dart` — `_withCompactions` threads `baseTime`, removing
  the analyzer error «missing required argument». `PassSummary` was extended
  with the pass result fields, including `factsCounts`, which are diagnostic
  because `_writeReport` clears the categories. Clean and raw verification now
  also requires zero `failures`, `conflicts`, and `injectedDeadLetters`, so the
  disabling of injections is checked by the plan counters and not merely by an
  empty DLO. The `_isInjectionArtifact` filter lets a dirty pass through when it
  fails only on the `__nightscribe_injected_` and `__nightscribe_conflict`
  markers, and a non-zero `unknownActions` count fails the smoke run, since it
  means a desynchronization between the table and the executor.
- `journal_compactor.dart` — `CompactResult` was extended with
  `preservedEntries` and `preserveErrors`, both defaulting to empty so earlier
  calls do not break. Every row flagged `disputable` is collected before
  `clearEntries()` and fed back through `journal.importEntry(e)` at the end of
  the transaction — the only known path that accepts ready-made `originKey` and
  `seq`. A conflict or an exception is written to `preserveErrors` and the
  transaction continues: half preserved is better than the fall of the whole
  compaction. Dead letters are not carried over by hand: a `reread()` after the
  transaction lets the projections throw again on the disputable rows, and
  `recordProjectionFailure` creates fresh letters.

**Consequences.** the number of scheduled routines grows by roughly an order of
magnitude through the `20d` formula and the scheduling weight of 150; injections
are spread across the whole horizon and survive compaction with their
`origin_key` and `seq` intact; routine selection no longer strikes at the first
unfinished routine but distributes by proximity weights with an asymmetry in
favour of the past; twelve threads activate without depending on an exact
routine name; status messages by shift endings give ten progress points across
the horizon; clean and raw passes are guaranteed free of injections at the plan
level, and not merely by an absent DLO.

### Earlier [Unreleased] work

#### Added

- Added immutable `origin_key.seq` journal identities with transactional
  per-database sequence allocation and protected Android/Windows origin
  storage.
- Added durable projection failure records, isolated projection recovery, and
  Rubka controls to inspect and rebuild a failed projection.
- Added `DloArchive` (`lib/features/export_import/application/dlo_archive.dart`)
  and `buildDloCopy`
  (`lib/features/export_import/presentation/dlo_report.dart`) so unresolved
  projection failures and import conflicts can be exported as one JSON
  document from Rubka.
- Added `ImportConflictDialog` and `ImportConflictChoice`
  (`lib/features/export_import/presentation/import_conflict_dialog.dart`),
  completing the import-conflict review flow that was referenced but missing.
- Added an optional `time` parameter to `JournalLayer.log()` and
  `JournalRepository.insert()`, and an optional `createdAt` parameter to
  `RoutineLayer.duplicateRoutine()`; the mutating operations of `FieldLayer`,
  `RoutineLayer`, `TraceLayer`, and `OperationalLayer`, and `ImportService`,
  accept an optional `at` parameter threaded to `journal.log(time: at)`. The
  `RoutineAccess`, `TraceAccess`, and `OperationalAccess` interfaces and their
  test stubs were aligned. These allow test harnesses to replay history without
  distorting wall-clock times.
- Added `dataRefreshTickProvider` with the `bumpDataRefresh` helper. The
  incoming-archive import handler bumps the tick after a root-level import, and
  the Rubka data panel refreshes its size and conflict-count views in response,
  even when off-screen. Import, export, and delete-all operations run behind a
  progress dialog, with indeterminate phases for import and delete-all.
- Added filtering of the routines list to show currently running routines,
  with their field ancestry and ordering by recent action.
- Added left-handed layout support and expanded controls for appearance,
  interface, and timer behavior; a unified media timeline in Rubka and
  language-selection controls.
- Added the test-data generator lineage: `tools/argen.dart` and
  `tools/argen_smoker.dart` replaced the earlier
  `tool/generate_test_journal.dart`; argen was replaced by `tools/pisar/`
  (ten Dart files, an import self-check, and a shared state file) and pisar in
  turn by `tools/nightscribe/`. The per-file details of the current generator
  are in the dated block above.
- Added an import self-check to the pisar pipeline: row counts, non-empty
  routine names, and trace presence are verified against a fresh database;
  injected import conflicts are captured in the `dlo.json` document while
  unresolved and then resolved as `keep_existing`, so compaction is not
  blocked.
- Rebuilt `ROADMAP.md` around pieces 2–5 of the interface plan; the
  `TODO.md` checklist and the `2DO.md` files were later removed.

#### Changed

- Unified routine-slot and Rubka control layouts, including expansion
  behavior.
- Highlighted unfinished routine checklists in the trace indicators and paired
  routine elapsed time with its own control.
- Improved routine trace indicators, calendar labels, media previews, and
  responsive text/control alignment.
- Clarified media sizing and cleanup controls in Rubka.
- Compression (`RubkaData._compress`) now surfaces the compaction error
  instead of silently reporting the journal as already optimal.
- `JournalRepository.clearEntries()` now correctly evaluates only *unresolved*
  import conflicts (`resolved_at IS NULL`) as blocking, allowing compaction
  after conflicts are resolved.
- `TraceLayer` now treats unrecognized trace actions as a no-op (forward
  compatibility) rather than throwing a projection failure; `FieldLayer` and
  `RoutineLayer` remain strict.
- Reduced the root pult by a quarter and consolidated it to a single
  multiplier (`ControlRow.rootSizeFactor`); the plate carries separate
  pointer chips — an icon and a count — for non-empty traces and for each
  media kind, the media chip opening the viewer at the last file of its kind;
  an unclosed checklist signals through the traces chip by both icon and
  color.
- The first launch opens Rubka with the control and interface sections
  expanded, later launches open the calendar, and a cache reset restores the
  first-launch layout; photo series defaults to off.
- Rebalanced the pisar content weights: trace creation raised to 2.50, routine
  completion slowed to 1.00, text and checklist edits raised to 0.30, and the
  checkbox-close probability raised to 95%. The generation horizon is anchored
  to `DateTime.now()`, so events end on the current day, and `baseTime` is
  captured once for all three smoke-harness passes.
- Test harnesses no longer start the journal pump in the background
  (`journal.start()` removed from the fixtures), so the `pump`/`dispose` race
  no longer breaks teardown or leaves dangling futures.
- Compaction goes through the single `JournalCompactor.compact` path.
- Nightscribe routine selection became probabilistic: the five nearest past and
  the five nearest future routines carry decaying weight with a 0.3 multiplier
  on the future, advancing actions favour near routines and edits favour
  distant ones.
- The nightscribe exporters return the number of files actually added to each
  archive, and `exportBoth` no longer scans the output directory by the
  `media_` prefix, which reported zeros.
- `grow` takes a `floor` parameter (default 0.1, 0.02 for structural creations)
  and `shrink` is capped at one, so both match their documented behavior.
- The smoke harness checks zero `failures`, `conflicts`, and
  `injectedDeadLetters` for the clean and raw passes, skips injection artifacts
  in the dirty pass, and fails on a non-zero `unknownActions` counter.

#### Fixed

- Fixed the blocking analyzer errors that prevented release builds:
  `Variable<int?>` in `journal_repository.dart` was replaced with a two-branch
  SQL update that writes `resolved_at = NULL` for `dead_letter` resolutions and
  a concrete timestamp otherwise; `buildDloCopy`, `ImportConflictChoice`, and
  `ImportConflictDialog` are now defined; the ambiguous `buildDloCopy` import
  in `rubka_data.dart` is resolved with explicit `show` clauses.
- Fixed the projection blocking behavior for disputed failures: when
  `journal_layer.pump` encounters a `disputable` failure, it records it in the
  DLO but no longer prevents the projection from processing subsequent
  entries.
- Removed `use_build_context_synchronously` warnings in the import-conflict
  review and merge dialogs by guarding every post-`await` context use with
  `mounted`.
- Preserved manually edited timer state during relevant import/replay paths.
- Removed empty text traces after their last media item is removed.
- Corrected routine and trace duplication behavior.
- Reused existing fields during archive import to prevent field duplication.
- Preserved field parent-child links when compacting the journal.
- Fixed the scale control plateau above 1.4 and shortened cold-start splash
  readiness for incoming archives.
- Process incoming archive paths at the app root, independently of whether
  Rubka's data section is expanded.
- Reworked import confirmation and result summaries for clear counts and
  archive acceptance details.
- Added soft, normal, and strong haptic feedback settings, selectable by
  long-pressing the vibration control.
- Fixed Android notification initialization to use the app's configured icon.
- Improved haptic feedback and input behavior for interface controls.
- Fixed `DriftJournalRepository.insert()` silently dropping its `time`
  argument, which made replayed rows fall back to the wall clock.
- Fixed duplicated media paths on export. The journal copy collects each
  media file once per (`origin_key`, `source_path`) pair; routine copies skip
  repeated paths and suffix colliding file names.
- Replaced the empty `catch` blocks around `startBlock`, `toggleBlockMutex`,
  and `respondToCall` with counters and a verbose log, and added a `default`
  branch to the plan executor.
- `_updateChecklistItems` now decrements `closeCount` by at most two items
  instead of closing the whole list at once, and `flagPortalBusted` sets
  `JournalFlag.busted` rather than `complexOp`.