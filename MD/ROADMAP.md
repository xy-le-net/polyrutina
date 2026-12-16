# Roadmap

Current work plan and overall project state. State reviewed: 2026-12-14.

## Done

- Local journal with routine, field, and trace projections and JSON snapshots.
- Routine timers, scheduling, completion, fields, traces, media, calendar, and separate shift accounting.
- Manual ZIP export and import with referenced media and re-import protection by source key.
- Journal compaction restores field links in a second pass, preserving edges regardless of node creation order.
- Trace replay from an empty cache and corrections with missing targets have focused regression coverage.
- Immutable `origin_key.seq` journal identities with transactional sequence allocation within a database and protected origin storage on Android and Windows (schema v6, origin registry, Android Keystore and Windows Credential Manager adapters, identity-mismatch handling, restart checks, and release platform builds).
- Durable projection-failure records (DLO), isolated projection recovery, and Rubka tools to inspect and recover a failed projection.
- Ordered retry rebuilds the affected projection from empty by replaying the journal in source order; DLO and degraded state are cleared only after successful recovery through the last journal entry.
- JSON export of DLO and import conflicts (`DloArchive`, `buildDloCopy`).
- Import-conflict resolution dialog (`ImportConflictDialog`, `ImportConflictChoice`) wired to the Rubka data panel.
- `resolveImportConflict` writes `resolved_at = NULL` for `dead_letter` resolutions and a concrete timestamp otherwise.
- `RubkaData._compress` surfaces compaction errors instead of declaring the journal already optimal.
- Recent UI work: left-handed layout, routine expansion controls, running-routine filter, Rubka and media presentation, and haptic and input refinements.
- nightscribe, the current test-data generator: ten files under `tools/nightscribe/`; it replaced pisar, which in turn replaced argen. The number of scheduled routines was raised by roughly an order of magnitude through the `20d` formula and a scheduling weight of 150; routine selection distributes by proximity weights with an asymmetry in favour of the past; twelve threads activate independently of an exact routine name; injections are spread across the whole horizon and survive compaction with their `origin_key` and `seq` intact; clean and raw passes are free of injections at the plan level, verified by counters. Compaction preserves disputable rows by feeding them through `journal.importEntry` before the transaction ends. The per-file breakdown is in `CHANGELOG.md`.
- Piece 3, first slice: the root pult reduced by a quarter and consolidated to a single multiplier (`ControlRow.rootSizeFactor`); the plate carries separate pointer chips — an icon and a count — for non-empty traces and for each media kind, the media chip opening the viewer at the last file of its kind; an unclosed checklist signals through the traces chip by both icon and color; the first launch opens Rubka with the control and interface sections expanded while later launches open the calendar, and a cache reset restores the first-launch layout; photo series defaults to off; `dataRefreshTickProvider` introduced with the `bumpDataRefresh` helper — the incoming-archive import handler bumps it after a root-level import and the Rubka data panel refreshes its size and conflict-count views; import, export, and delete-all run behind a progress dialog.
- Piece 3, second slice: basket visibility split into independent toggles; the collapse toggle moved to the bottom-right corner; filters became a sub-pult on long press with labels and rebuild on layer notification; trace indicators reduced to one chip per present kind; the mosaic rewritten to fold by free space with continuation along the orientation; `PultSheet.closeOnSelect`; `Block.bottomStrip` and body-height measurement; Rubka data rows for journal and media with a one-to-three-column media grid; the copy-export share call wrapped in `try/catch`; media viewer and media row corrections.
- Media ghosts deferred: replacing the date stub with a «no date» group, finding the owner among fields, marking a missing file.

## In progress

- nightscribe: checks passed; tuning and elaboration continue.
- Export of individual fields and branches: planned alongside the existing export of individual routines and the full state; the ZIP archive is the manual exchange and merge mode.
- Android: opening an exported ZIP from a file provider or share target and routing it into the current import flow. Incoming paths are consumed by the app-root handler regardless of whether Rubka's data section is expanded. Cold-start opening was confirmed on an earlier build; the release APK now builds successfully. The current APK still needs to be installed and checked for both cold and warm start on a device.
- Serializing `reclaimSpace` against an active `JournalLayer` pump and a concurrent transaction. `DriftJournalRepository.reclaimSpace` runs `wal_checkpoint(TRUNCATE)`, `VACUUM`, and `PRAGMA optimize` directly; `JournalLayer.reclaimSpace` delegates without a maintenance lock. A `_maintenance` flag or an operation queue in `JournalLayer` is intended.
- `JournalCompactor.compact` should surface a clear error instead of returning to `_compress` with `result == null` when `clearEntries` refuses due to unresolved DLO. `_compress` now surfaces the error through `showNotice`, but the guard inside `compact` remains open.
- Reverse chronology in other `.md` files where chronology exists.

## Planned UI and routine work

Combined from working notes: 2026-12-06; wording expresses intent, not specification. Piece 2 is partly delivered; pieces 3 first and second slices are delivered; pieces 4–5 are unstarted.

**Routine card and checklist.**

- In the checklist, show the routine name at the top in `header` font size, and below it the slot name in `caption` font size.
- Merge the description block with the summary block.
- Turn the checklist into a tick-list; scope still to be clarified, since editing currently goes through the separate `ChecklistScreen`.
- When a routine is created and then closed without actions, delete it.

**Text input fields.**

- Unify the appearance and behavior of text input fields: in view mode the border is `mid`, text is `fg`, and content scrolls; in edit mode the border, text, and cursor are `fgsignal`.
- Cap a filled multiline field at six lines; an empty multiline field at two lines.
- Single focus scheme: focus is removed by tapping outside (or system Back, or right-click), the keyboard is shown by tapping the body; underlining is excluded.

**Root pult.**

- Bring the root pult size to the standard pult size.

**Piece 2 — defaults and small items (partly delivered).**

- Long tap on a field name in the divider when all fields are shown opens that field.
- Refresh the Rubka data tab after an import.
- The journal-copy import dialog shows zeros for routines and traces; compute the layer diff before and after the import and show the real counts.

**Piece 3 — layout and pults (first and second slices delivered).**

- Left-handed mode fixes.
- Pult rows in routine slots are placed vertically on the right.
- Pult groups become mosaics tending to a column or row.
- Checklist edits align to the slot pults.
- Completed expander in `mid`; gaps between routine-creation pults and expanders match the gaps between pults in slots.
- Trace display pults become `LinkText` of the form «icon number».
- Media indication on the plate mirrors the plate pointer but opens the panel as when viewing media in Rubka.

**Piece 4 — routine list (unstarted).**

- Routine view toggles: completed, scheduled, possibly further views.
- Remove the «disputable» flag from routine flag controls; the journal bit remains for DLO and nightscribe.
- A «running only» pult in the bottom-right corner when running routines exist: shows fields (in «all» mode) and parent branches of running routines, ordered by last action.
- Five-group sorting in `routines_tab.dart` — running, scheduled for today, overdue, other, completed — with `BortTime.dayStartBefore(now)` as the operational day boundary and separators between non-empty groups.
- Open questions: whether «today» is operational or calendar, and where running-and-overdue belongs.

**Piece 5 — notices and calendar (unstarted).**

- The routine notice pult becomes a periodicity pult: the nearest notification is computed from the configured interval and shown in the calendar.
- Crash when showing a notification; the notification appears at launch.
- When the app is not running or is minimized, «application stopped» appears instead of the notification.
- Tapping «stop» stops neither the routine nor the shift.

**Calendar.**

- The calendar shows the current day's routine list.
- The calendar in `DaysTab` opens on the current month, so historical data stays invisible without manual scrolling; anchor it to the month of the last routine activity.
- Under the routine name, show the field and branches down to the routine in `caption` font size.
- Month name lowercase, `caption` font size, vertically pinned to the year-and-month row; month-switch pults fixed to the width of the longest month name.
- Date assignment in `wheel_picker` brought to the general calendar look: one `caption` font size, smooth scrolling, fixed cells, fixed pult, pinned month name.

**Tick-lists (planned).**

- A tick-list is a new trace kind, embedded in a routine and attached to slots, including the description; it allows several named and commentable time-point lists (stumbles, smoke breaks, anomalous noise, and other uses).
- Open questions: storage (a separate journal type or a trace kind), the link to blocks and slots, the timestamp and comment, participation in export and compaction.

**Other prior notes.**

- Auto-start: after the default slots in Rubka, add an «auto-start» check with a sub-pult from the slot list to choose the target, off by default. When enabled, creating a routine starts the chosen slot.
- Check: after collapsing an arbitrary slot, the show-all-slots pult does not respond.

**Suggested by the usage scenarios.**

- A «repeat» flag with an interval, replacing the manual duplication-plus-uncheck workaround.
- A routine template preset: one set of blocks and checklists for installer, gardener, and tutor work.
- Grouped checklist items: shopping lists and installation checklists have no sub-category grouping.
- A routine-to-trace link in the calendar: days show routines but not traces, while photo dating needs the day of the shot.
- A pinned field or a quick field switch for field workers; the active field is currently chosen by tapping the header.

## Next: verify before changing

- `deleteSynced` in `journal_repository.dart` counts resolved conflicts (without `resolved_at IS NULL`); the path is currently dead, and the fix is deferred until synchronization is introduced.
- `_reloadI18n` recreates `NotificationManager` and `_scheduler` without cancelling queued tasks; check the race under active notifications.
- Exercise the real `JournalCompactor.compact` with live layers in the test harness (the current CLI path uses only `reclaimSpace`).
- `_wasFirstLaunch` in `OperationalLayer`: the transient flag selects the initial tab (Rubka on the first launch, the calendar afterwards); decide whether the rule is final, whether a cache reset should also re-select the tab, and whether the transient getter stays or the choice derives from `firstRunDone`.
- Verify function memory state on save failure:
  - inject journal-insert failures into operations that mutate first, including routine rename, flags, and delete, field rename and link changes, and trace edits.
  - after each failure, compare the live model, indexes, cache, and journal.
  - choose and test one consistent rule: save before publishing the change, or restore the previous in-memory state on failure. Grouped operations must also remain atomic.
- Verify journal maintenance against replay:
  - ensure checkpoint and VACUUM never run inside a write transaction and that compaction cannot lose or skip an entry arriving during rebuild.
  - surface maintenance failures instead of silently declaring success.
  - verify compaction does not reuse sequence values and preserves DLO state.
- Roll back `journal_media_mappings` on failed journal-copy import: the current rollback deletes saved media files but leaves mapping rows. Add `deleteMediaPathMapping` (or `clearMappingsForOrigin`) and use it in `_rollback` from `ArchiveImportService._importJournalCopy`.
- Duplicate `position` values in a `journal.ndjson` archive are not rejected by `JournalArchiveFormat.decode`; add a `positions` set check.
- Basename collisions in `_importZip` (`data.json` path) allow two media files with the same basename in different archive subdirectories to collide; move `needed` and `extracted` to archive-relative paths.
- `OperationalLayer.applySeriesMonth` is called inside the `ArchiveImportService._importZip` transaction but saves the series outside it; on rollback the series remain changed. Defer `saveNow` until the journal transaction completes or roll back the series on failure.
- Establish performance baselines before optimization:
  - measure cold replay, cache and index rebuild, routine-list rebuild, and compaction on repeatable small, typical, and large journals.
  - record entry and object counts and elapsed time; determine an acceptable startup and interaction budget before setting thresholds.
- Investigate the deferred `routine_plate_test.dart` hang as a separate follow-up; it is deliberately excluded from focused runs, but its existing tests are preserved.

## Archive and compaction boundaries

- The ZIP archive is the manual exchange and merge mode: individual routines, individual fields and branches, and the full state are exported and imported; repeated imports are protected by source key; simultaneous edits are not merged, and conflicts are reviewed one at a time.
- The archive does not preserve event origin and does not deliver history synchronization: import creates local journal rows with the receiving database's origin and does not transfer the source installation identity or its allocator.
- If portable journal history is introduced later, version its archive contract, preserve source event keys, and assign new local keys only to new local events. Never export local secrets or allocator state.

## Accessibility plan

- Review screen-reader semantics screen by screen: `label`, `hint`, `sortKey`, `liveRegion`, `MergeSemantics`, focus order, and timer-state announcements. Test routine start, pause, and stop, naming, media attachment, and stage editing in the field with TalkBack on Android and VoiceOver on iOS; track defects separately. Involve blind users after the review and before a voice-command beta.
- Ensure signals do not rely on color alone: use shape, size, and text, with color as reinforcement. Add brief, distinguishable sound and haptic feedback for start, pause, stop, errors, and import conflicts; avoid continuous sound. Add a pre-release checklist for focus, labels, announcements, contrast, haptics, and screen-reader use with voice commands disabled.
- Consider voice only after the single core is stable and manual import-conflict resolution is in place. Keep it optional and supplementary: press-and-hold, local recognition, contextual intents, reconfirmation of destructive actions, and two or three likely choices under ambiguity. Screen-reader access remains primary; hardware controls and the keyboard remain fallbacks. Voice is not assigned to precise editing of routine names, numbers, or stages.

## Deferred by product decision

- Additional timer beat and slot kinds.
- Geotracks and richer text notes attached to geo traces.
- Media ghosts: replacing the date stub with a «no date» group, finding the owner among fields, marking a missing file.

## Future architecture, not commitments

- Server synchronization and real-time collaboration.
- Universal identifiers, delivery, retry, and idempotency rules, conflict resolution, tombstones, identity and permissions, and compatibility rules for compacted journals.
- Server-side dead-letter handling for entries that cannot be replayed.
- Offline map caching as a separate concern from journal synchronization.

## Agreed conventions (journal identity and DLO)

- Every journal row has an immutable `origin_key.seq` identity. The separator is a dot, and `seq` is rendered as twenty decimal digits with leading zeros.
- The SQLite row identifier remains the local ordering key, projection cursor, and object link. It is not a portable event identity.
- Local origin belongs to the database lineage. A normal app update preserves origin and sequence counter. A database without local origin starts a new origin, even if Windows Credential Manager still holds an old credential.
- Android stores origin material through Android Keystore; Windows uses a per-user generic credential in Windows Credential Manager. Neither is included in a state ZIP. Lost or mismatched identity must fail visibly; it never silently reassigns existing journal rows.
- The registry stores each origin key once; journal rows reference its compact local identifier and store an integer `seq`. The uniqueness scope is `(origin_id, seq)`.
- Sequence allocation happens in the SQLite transaction that inserts the journal row. `seq` is an integer; its external form is twenty digits. The allocator resumes at `max(seq) + 1` when that exceeds the stored counter. It does not reserve ranges.
- Event identity is envelope metadata, not part of event bodies in JSON. `Routine.sourceKey` remains separate from journal identity.
- The current state ZIP remains a state transfer and manual exchange; import creates local journal rows with the receiving database's origin. It does not transfer the source installation identity or its allocator.
- Existing schema rows are upgraded in place with the current database origin and `seq = SQLite id`; synthetic origin or universal history backfill is not required. The agreed test-data order is: export state, install clean, import state, and produce a fresh export.
- Replay failures are stored in DLO without changing source rows. A DLO record also marks the affected projection degraded before processing continues; failure to save this diagnostic information stops processing visibly.

## Completion conditions (journal identity and DLO)

- New entries receive unique, immutable `origin_key.seq` identities; values are not reused after restart, failed appends, or compaction.
- Upgrades of an existing database preserve rows and bodies; identity mismatch never silently reassigns origin.
- Projection failures are stored durably and visibly degrade the affected projection, leaving source rows unchanged and independent processing available.
- Retry restores in source order and clears DLO and health state only after verified success.
- Rubka shows unresolved projection failures and provides an explicit recovery action.
- DLO and import conflicts export as one JSON document; the conflict dialog offers `keep_existing`, `choose_new`, `merge`, and `dead_letter`, with `dead_letter` leaving the conflict visible.
- State ZIP import and export are described accurately and never transfer local installation identity.
- Focused tests, `flutter analyze`, and all test files except the deliberately deferred `routine_plate_test.dart` pass. Android and Windows release builds passed during implementation; device-level checks and performance baselines remain follow-up work.

## Estimate and scope

Initial estimate: **7–13 engineering days** for local identity, DLO, recovery, tests, and archive-boundary work. The estimate is revised if portable journal history or collaborative synchronization is added. Server synchronization, concurrent-edit merging, and collaborative conflict resolution are out of scope.

## Verification note

- `flutter analyze` passes after the DLO and conflict-dialog additions.
- Focused compaction, trace-replay, field-replay, and journal-rollback tests passed.
- The trace-strip test in `routine_plate_test.dart` passes separately in about four seconds. The whole file, and the run that pairs it with the preceding timer-state test, hang at `pumpWidget`; the cause is not yet known, and the file is deliberately deferred.
- A full `flutter test` run also hung in that suite after more than three minutes without progress and was stopped.
- The Android release APK now builds successfully with the app-root archive handler. Cold- and warm-start opening checks on a device remain.