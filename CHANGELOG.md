# Changelog

[русская версия](CHANGELOG_ru.md)

Notable changes are recorded here in human-readable form. The repository has
no release tags to establish a complete published-version history, so older
releases are not reconstructed from incomplete commit messages. `0.1.2+23` in
`pubspec.yaml` is the current package/build version, not evidence that a
release was published.

## [Unreleased]

### Added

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
  `RoutineLayer.duplicateRoutine()`. These allow test harnesses to simulate
  historical event flows without altering production behavior.
- Added `tools/argen.dart`, `tools/argen_smoker.dart`, and
  `tools/argen_vox.json` (the argen test-data generator, its smoke harness, and
  a Roadside Picnic themed vocabulary). The generator uses a single historical
  cursor, event-driven field operations, and configurable density and trace
  multipliers. They replace the earlier `tool/generate_test_journal.dart`.
- Added filtering of the routines list to show currently running routines,
  with their field ancestry and ordering by recent action.
- Added left-handed layout support and expanded controls for appearance,
  interface, and timer behavior.
- Added a unified media timeline in Rubka and language-selection controls.

### Changed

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
  compatibility) rather than throwing a projection failure.

### Fixed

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

### In progress

- Android file-opening support for exported ZIP archives is being integrated.
  Incoming archives are now handled outside the collapsible Rubka data panel,
  and the release APK builds; cold- and warm-start device verification remains.
- Serializing `reclaimSpace` against an active `JournalLayer` pump and a
  concurrent transaction. The current repository `reclaimSpace` runs
  `wal_checkpoint(TRUNCATE)`, `VACUUM`, and `PRAGMA optimize` directly; the
  coordination flag is planned.
- Persisting feature memory atomically with the journal: rename, flags,
  delete, field link changes, and trace edits mutate the in-memory model
  before `journal.log` succeeds, and a failed insert leaves the model ahead
  of the journal. A consistent rule (persist before publish, or roll back on
  failure) is being chosen.
- Rolling back `journal_media_mappings` on a failed journal-copy import; the
  current rollback deletes saved media files but leaves the mapping rows.