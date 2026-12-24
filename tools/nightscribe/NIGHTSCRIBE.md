# Nightscribe

Status: draft. This document describes the test-data generator currently present
in `tools/nightscribe/`. Related: [`../TOOLS.md`](../TOOLS.md) — developer
tooling; [`../../MD/GLOSSARY.md`](../../MD/GLOSSARY.md) — terms;
[`../../MD/ARCHITECTURE.md`](../../MD/ARCHITECTURE.md) — current implementation.

**purpose.** nightscribe is a generator of deterministic test data for the
Polyrutina application; it lives in `tools/nightscribe/`, is not shipped with
the app, and is for the developer only. Its purpose is to fill the journal,
layers, and media with synthetic data in volume and shapes close to the real
work of a night-watch operator, for subsequent verification of export,
compaction, import, and projections.

**composition.** the directory contains:

- `nightscribe.dart` — single-pass entry point and the shared pass executor
  (`runOnePass`);
- `nightscribe_config.dart` and `nightscribe_config.json` — typed configuration
  and its sample;
- `nightscribe_state.dart` and `nightscribe_state.json` — shared state
  (`origin_key`, `seq`, `generation`);
- `nightscribe_cursor.dart` — historical cursor and the phase machine
  "shift"/"rest";
- `nightscribe_actions.dart` — action table with weights and hard gate
  ceilings;
- `nightscribe_plan.dart` — executor: one full generation cycle against live
  layers;
- `nightscribe_injections.dart` — injections of failures (`noop`,
  `disputable`), conflicts, and DLO export;
- `nightscribe_export.dart` — state-ZIP and journal-copy export;
- `nightscribe_dump.dart` — dump of the field tree, routines, series, facts;
- `nightscribe_vocab.dart` — vocabulary of names and texts (night watch,
  Moscow, the Others);
- `nightscribe_smoker.dart` — three-pass smoke harness (`clean`, `raw`,
  `dirty`);
- `nightscribe_extractor.dart` — extractor of the `extract.json` and
  `extract.md` summary from the output directory.

**running.** from the repository root:

- `flutter test tools/nightscribe/nightscribe_smoker.dart` — three passes with
  a shared `seq` chain, a `smoke_report.json` summary, and checks;
- `flutter test tools/nightscribe/nightscribe.dart` — a single pass (no
  injections), writes `pipeline_result.json`, `tree_pipeline.json`, and a ZIP;
- `dart tools/nightscribe/nightscribe_extractor.dart` — builds
  `extract.json`/`extract.md` from the `out` directory.

**configuration.** parameters are collected in `nightscribe_config.dart`; any
named parameter is overridden in `nightscribe_config.json` by a snake_case
key; a missing key keeps the default. Environment variables are not read. Main
parameters:

- `seed` — seed of the deterministic generator; the whole run is derived from
  it;
- `k` — horizon multiplier: `timeSpanDays = k · kDays`;
- `d` — density: target number of rows per day `d · 10`; multiplies derived
  quotas;
- `k_days` — days per horizon unit (default 32, bounds 16..2048; out of bounds
  — clamp and warn to `stderr`);
- `compactions` — how many compactions per horizon unit; actually
  `compactions · d · k`, plus one final;
- `out`, `keep_raw`, `dump_tree`, `locale`, `base_time` — output directory,
  keeping raw archives, tree dump, locale tag, explicit end of horizon.

**quotas.** targets are ceilings (gates), not attractors:

- fields (roots): `targetFields = (2 + k) · d`;
- branches: `targetBranches = targetFields · (2 + d)`;
- depth: `targetDepth = 1 + d`;
- routines: from the routine-by-day distribution (`routine_share_1..7`,
  decreasing, ×k) for the whole horizon;
- traces: `targetTraces = targetRoutines · average(traces_per_routine_min..max)`;
- media: photo = targetRoutines, audio = targetRoutines / 2, video =
  targetRoutines / 4, geo = targetRoutines / 2, file = targetRoutines / 4;
- others: `targetOthers = d`, `targetThreads = 1 + d ~/ 3`;
- checklists: `checklists_per_routine_min..max` (0.2..3), items
  `checklist_items_min..max` (1..12), picked
  `checklist_items_picked_min_share` (0.7).

**passes.** the harness executes three passes over shared state; `seq` windows
are disjoint.

- `clean` — no injections, with compaction and full verification;
- `raw` — same but without compactions (`compactions = 0`); with
  `keep_raw: false` its ZIPs are deleted;
- `dirty` — with injections (damaged bodies → `disputable`, unknown actions →
  `noop`, import conflicts), with compaction; writes DLO and the conflict
  satellite.

**cursor and time.** the historical cursor moves along the horizon from
`baseTime − timeSpanDays · 86400` to `baseTime`; `baseTime` defaults to
midnight of the next day; the cursor alternates phases "shift" (8 h) and
"rest" (16 h); the step between moments is from `min_step_sec` to
`max_step_sec`; action density is multiplied by an hourly coefficient
(`hour_mult_*`).

**action selection.** the table in `nightscribe_actions.dart` sets base
weights (`weights`) and gate ceilings (`g(ok)` → 1.0/0.0); selection is
proportional to applicable weights with ±20 % random variation;
`startShift`/`stopShift` are excluded from selection (cursor phases).

**routines by day.** the daily routine target is chosen from the
`routine_share_1..7` distribution (by default 40/25/15/10/5/3/2 %) and
multiplied by `k`; at the day boundary the counter resets; the daily limit is
checked everywhere a routine is created.

**traces, checklists, media.** traces are generated up to the `targetTraces`
ceiling (all kinds); checklists per config; media by kind.

**shift and bort.** the `shift` series accumulates only in the "shift" phase;
the `bort` series (active app usage) accumulates in short bursts per action
(3–12 s), not the whole step; at the day boundary both series are merged into
`operational_layer` via `applySeriesMonth`.

**sticky incompletes.** the `sticky_incomplete_share` (default 3 %) of
first-seen routines is marked and never completed — so at the end of the run
there is open work left.

**injections and DLO.** a failure injection is of two kinds: `noop` (valid
JSON with an unknown action — the projection itself calls `reportNoop`) or
`disputable` (a damaged body `{not-json` — the projection throws, the pump
marks the row `disputable`); an import conflict is a clone of a random row
with a divergent body via `importEntry`. DLO (`dlo.json`) has three sections:
`disputable`, `conflicts`, `noop`.

**conflict satellite.** in the dirty pass, next to the journal copy,
`nightscribe_copy_dirty_conflict.zip` is written — `conflict_satellite_rows =
1 + k + d` mutated rows with the same `origin_key.seq`; importing the
satellite after the main copy yields the same number of conflicts for manual
review.

**verifier.** after importing the copy into a fresh DB, a check is performed:
row count, non-emptiness of projections, a trial write (allocator
`seq = max + 1`), and in the dirty pass — the conflict test
(`_testConflictResolution`): eight conflicts, two per resolution method
(`keep_existing`, `choose_new`, `merge`, `dead_letter`), six resolved, two
`dead_letter` remain; the result is printed to the console.

**export and dump.** the state-ZIP is built by `ReportJson`
(fields/series/routines); the journal copy — by `JournalArchiveFormat`
(manifest, events NDJSON, media-index, media); the tree dump
(`tree_<pass>.json`) is written after export and before verification;
`dump_tree` is a flag.

**extractor.** `nightscribe_extractor.dart` reads the `out` directory and
builds a compact summary into `extract.json` (machine-readable) and
`extract.md` (in Russian): passes, trees (summary of roots and deduplicated
routines, series), DLO, satellites, journal copies, sizes.

**state.** `nightscribe_state.json` stores `origin_key`, `seq` (last used),
`generation`; passes reserve `seq` windows in a chain; reset by deleting the
file.

**limitations and caveats.**

- the harness is not part of the app;
- server synchronization is not modeled;
- injections are deterministic by seed; changing `seed` changes everything;
- the `out` directory is cleared at the start of each run;
- DLO and the satellite are diagnostics and material for manual review, not a
  sync format;
- known caveats: possible desynchronization of `targetRoutines` when
  `routine_share_*` is edited manually without recalculation; `noop` with an
  empty `action` for records without `action`; `conflict_counts` in
  `smoke_report.json` is not written (console only).