# Tools

Developer-only Dart entry points under `tools/`. They are not shipped with the
app. Everything runs from the repository root; on Windows the Flutter tools
resolve to their `.bat` shims through the shell. Related:
[`nightscribe/NIGHTSCRIBE.md`](nightscribe/NIGHTSCRIBE.md) — the test-data
generator; [`../MD/ARCHITECTURE.md`](../MD/ARCHITECTURE.md) — the
implementation; [`../MD/LIBMAP.md`](../MD/LIBMAP.md) — the `lib/` inventory;
[`../MD/ROADMAP.md`](../MD/ROADMAP.md) — the work plan.

## Single starter

`tools/go.dart` — the one entry point for the routine tooling. Every other
script in `tools/` remains an independent entry point and is called by the
starter through `dart run`.

    dart run tools/go.dart <command> [args]

Commands:

- `check` — quality gate: `flutter analyze` and both documentation audits
  (`tools/audit/libmap.dart`, `tools/audit/links.dart`). tests are not part of
  check: they run once, through `quarantine`.
- `prepare` — preparation: `flutter clean`, `flutter pub get`,
  `flutter analyze`.
- `build [win|apk|all] [--no-bump]` — preparation, then Windows and/or Android
  release builds. bumps the build number in `pubspec.yaml` unless `--no-bump`.
  after a successful apk build the APK is renamed to `polyx-<version>.apk`
  (build number joined with a dot: `1.2.3+4` → `polyx-1.2.3.4.apk`). delegates
  to `tools/build.dart`.
- `quarantine` — the single test run: delegates to `tools/audit/test.dart`.
  runs every test file in isolation; failing or timed-out files are moved to
  `test/_invalid/`. accepts `--repass` (below). destructive.
- `full` — `prepare`, `check`, `quarantine`, `build` in order, with a summary
  at the end. a failing tool does not stop the sequence. quarantine is
  destructive: failing tests are quarantined as a side effect of `full`.

Three levels (`check`, `prepare`, `build`) plus the quarantine pass inside
`full`.

## Quarantine

A test file that fails or exceeds the per-file timeout is moved to
`test/_invalid/`, preserving its relative path, and its name is deactivated:
`foo_test.dart` becomes `foo_test_._dart`. The trailing `_` keeps the file out
of both the test runner's `*_test.dart` glob and the analyzer's `*.dart` glob.
On a name collision a numeric postfix is inserted (`foo_test_2_._dart`, then
`_3`, and so on). `test/_invalid/` is skipped on traversal, so a second run does
not touch what has already been quarantined.

A quarantined test is invalid, not deferred: it is to be rewritten or deleted,
not left to rot. The quarantine is a holding pen, not an archive.

### The ledger

`tools/audit/test.md` is the durable quarantine ledger, kept in sync with
`test/_invalid/` before every run and repass. One line per quarantined file:
the original path, the reason recorded once at the moment of the move, the
date, and the quarantined path. Files quarantined before the ledger existed get
a `(reason not recorded)` placeholder. The full captured output of an invalid
run is stored next to the quarantined file as `foo_test_._dart.txt`.

### `--repass`

`dart run tools/go.dart quarantine --repass` re-runs every quarantined file:

- a file that now passes is restored to its original location and its ledger
  entry is removed; if the original path is occupied, the file stays
  quarantined;
- a file that still fails stays quarantined, its reason, date and captured
  output refreshed.

## The reports

- `tools/audit/libmap.md` — pending `LIBMAP.md` updates (modified, new,
  deleted), merged with the previous result; informational, baselines are
  updated by hand or applied separately.
- `tools/audit/links.md` — broken links and missing paths.
- `tools/audit/test.md` — the quarantine ledger (above).
- `tools/build_win.md`, `tools/build_apk.md` — build logs, a dated block
  prepended per run.

They stay in the repository; they are informational, and the corrections are
distributed by hand.

## The scripts

- `tools/go.dart` — single starter (above).
- `tools/build.dart` — bumps the build number, cleans the cache, fetches
  packages, runs analyze, builds Windows and Android, prepending a dated block
  to `tools/build_win.md` and `tools/build_apk.md`, and renames the release APK
  (`polyx-<version>.apk`). a failed preparation skips the build but still
  writes the log block (`(skipped: prep step failed)`).
- `tools/audit/libmap.dart` — compares the `last modified` baselines in
  `MD/LIBMAP.md` against file mtimes; merges findings with the previous result
  into `tools/audit/libmap.md` (modified with actual mtime, new, deleted).
- `tools/audit/links.dart` — checks relative links and backticked repository
  paths in `README.md`, `AGENTS.md`, `MD/*.md`; writes `tools/audit/links.md`
  with broken links and missing paths.
- `tools/audit/test.dart` — test runner and quarantine auditor (see Quarantine,
  The ledger, `--repass`).

## Nightscribe

`tools/nightscribe/` — the deterministic test-data generator and smoke harness
(it replaced pisar, which replaced argen). It is not shipped with the app and
is for the developer only: it fills the journal, layers, and media with
synthetic data in volume and shapes close to real field work, for verifying
export, compaction, import, and projections. Runs:

    flutter test tools/nightscribe/nightscribe_smoker.dart
    flutter test tools/nightscribe/nightscribe.dart
    dart tools/nightscribe/nightscribe_extractor.dart

Configuration is in `nightscribe_config.dart` / `nightscribe_config.json`;
state in `nightscribe_state.json`; the three smoke passes are `clean`, `raw`,
and `dirty`; injections are `noop`/`disputable` and import conflicts; DLO has
three sections; the dirty pass writes a conflict satellite and the verifier
tests all four resolution methods. The full description is in
[`nightscribe/NIGHTSCRIBE.md`](nightscribe/NIGHTSCRIBE.md) (draft).

## Typical sequences

    # local pre-commit gate
    dart run tools/go.dart check

    # clean, fetch, analyze
    dart run tools/go.dart prepare

    # clean, fetch, analyze, quarantine tests, build both targets (bumps the build number)
    dart run tools/go.dart full

    # build one target without a version bump
    dart run tools/go.dart build apk --no-bump

    # run every test once; failures are quarantined
    dart run tools/go.dart quarantine

    # re-run the quarantine: restore fixed tests, refresh the ledger
    dart run tools/go.dart quarantine --repass

    # independent entry points, if the starter is not used
    dart run tools/audit/libmap.dart
    dart run tools/audit/links.dart
    dart run tools/audit/test.dart [--repass]
    dart run tools/build.dart win --no-bump