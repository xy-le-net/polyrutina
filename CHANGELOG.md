# Changelog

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

### Fixed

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

