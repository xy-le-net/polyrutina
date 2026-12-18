# Roadmap

Current work plan and overall project state. State reviewed: 2026-12-17.

## Done

A condensed summary; the per-change history lives in `CHANGELOG.md`, and the
detail of the current state is in `ARCHITECTURE.md` and `LIBRARY_MAP.md`.

- Local journal with routine, field, and trace projections, JSON snapshots, timers, scheduling, completion, media, calendar, and separate shift accounting.
- Manual ZIP exchange with referenced media and re-import protection by source key; journal compaction preserving field links and disputable rows.
- Immutable `origin_key.seq` identities with protected origin storage (Android Keystore, Windows Credential Manager) and transactional sequence allocation.
- Durable projection failures (DLO), isolated recovery, DLO and conflict export, and the import-conflict review dialog.
- Trace replay from an empty cache; corrections with missing targets; lenient unrecognized trace actions.
- Piece 3, first and second slices: root pult consolidation and plate pointer chips; basket toggles, filter sub-pult, pult mosaics, `Block.bottomStrip`, Rubka data rows, media viewer and media row corrections.
- 17.12 rework: four independent routine visibility toggles; sub-pult `stayOpen` instead of global close-on-select; mosaic rework; left-handed layout by control clusters with global LTR; `ActionRow` for dialog buttons; neutral and signal color pairs; `⚒` and `¶` signs; share-failure fix in the copy export.
- nightscribe, the current test-data generator (ten files under `tools/nightscribe/`): replaced pisar, which replaced argen; inline injections, weighted routine selection, thread archetypes, compaction-preserved disputable rows.
- Recent UI work: left-handed layout, routine expansion controls, running-routine filter, Rubka and media presentation, haptic and input refinements.
- Media ghosts deferred: replacing the date stub with a «no date» group, finding the owner among fields, marking a missing file.

## In progress

- No-op diagnostics: an unknown trace action is to be recorded as a diagnostic entry (projection, source row id, `origin_key.seq`, action, times, stage `noop`) without degrading the projection, without pausing the cursor, and without blocking compaction; deduplication by projection + source row + action; a separate DLO section and a Rubka counter; retention and cleanup at compaction; old clients unaffected. Open questions: retention and cleanup, a health counter, an always-on vs non-empty DLO section, extending the lenient path to `FieldLayer`/`RoutineLayer`. Oriented files: `trace_layer.dart`, `journal_layer.dart`, `journal_repository.dart`, `database.dart` (and the generated companion), `dlo_archive.dart`, `rubka_data.dart`, related docs.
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

- Left-handed mode fixes — delivered as a cluster-only flip with global LTR; `RubkaColumns` is to be refreshed under the wrapper.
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

## Deferred until the IO layers return

- `⚠︎` signs on the body and ancestors by `affectedByDisputable`.
- `⚒` propagation to field and trace ancestors.
- «Needs attention» filters in the routines list.
- Diagnostic counters and the three-section DLO in Rubka.
- `retryProjection` cleanup.
- The `insertImported` → `insertWithIdentity` rename.
- The diagnostics shim.
- Returning `routine_flags.dart` to `JournalFlag.complex`.
- Mirroring the root pult in `main.dart` after the left-hand check.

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

## Conventions and boundaries

Agreed conventions, completion conditions, and archive boundaries live in
[`CONVENTIONS.md`](CONVENTIONS.md).

## Estimate and scope

Initial estimate: **7–13 engineering days** for local identity, DLO, recovery, tests, and archive-boundary work. The estimate is revised if portable journal history or collaborative synchronization is added. Server synchronization, concurrent-edit merging, and collaborative conflict resolution are out of scope.

## Verification note

- `flutter analyze` passes after the DLO and conflict-dialog additions.
- Focused compaction, trace-replay, field-replay, and journal-rollback tests passed.
- The trace-strip test in `routine_plate_test.dart` passes separately in about four seconds. The whole file, and the run that pairs it with the preceding timer-state test, hang at `pumpWidget`; the cause is not yet known, and the file is deliberately deferred.
- A full `flutter test` run also hung in that suite after more than three minutes without progress and was stopped.
- The Android release APK now builds successfully with the app-root archive handler. Cold- and warm-start opening checks on a device remain.