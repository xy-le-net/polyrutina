# TODO.md

[Russian version](TODO_ru.md)

# TODO

Actionable checklist derived from `ROADMAP.md`. Completed items are removed, not kept ticked; the history of decisions lives in `CHANGELOG.md` and `INBOX.md`. Items are grouped by area; order within a group is not strict.

## In progress

- [ ] Finish pisar: close out `tools/pisar.dart`, `tools/pisar_smoker.dart`, `tools/pisar_vox.json`.
- [ ] Remove argen files (`tools/argen.dart`, `tools/argen_smoker.dart`, `tools/argen_vox.json`) once pisar is delivered.
- [ ] Reconcile the pisar dirty pass with mid-run compactions (defer one injection past the last compaction, or relax the DLO check per `plan.golden.failuresByProjection`).
- [ ] Install the current release APK and verify cold and warm start of an exported ZIP on a device.

## Verify before changing

- [ ] Inject journal-insert failures into mutating operations: routine rename, flags, delete; field rename, attach/detach; trace edits. Compare live model, indexes, cache, and journal after each.
- [ ] Choose and test one rule — save before publishing, or restore in-memory state on failure — and keep grouped operations atomic.
- [ ] Serialize `reclaimSpace` against the `JournalLayer` pump and concurrent transactions (`_maintenance` flag or operation queue).
- [ ] Ensure checkpoint and VACUUM never run inside a write transaction; surface maintenance failures instead of silent success.
- [ ] Verify compaction does not reuse sequence values and preserves DLO state.
- [ ] Make `JournalCompactor.compact` surface a clear error when `clearEntries` refuses on unresolved DLO.
- [ ] Add `deleteMediaPathMapping` (or `clearMappingsForOrigin`) and call it in `ArchiveImportService._importJournalCopy` rollback.
- [ ] Reject duplicate `position` values in `JournalArchiveFormat.decode`.
- [ ] Move `_importZip` `needed`/`extracted` paths to archive-relative to avoid basename collisions.
- [ ] Defer or roll back `OperationalLayer.applySeriesMonth` around the import transaction.
- [ ] Record performance baselines: cold replay, cache/index rebuild, routine-list rebuild, compaction on small, typical, and large journals.
- [ ] Investigate the `routine_plate_test.dart` `pumpWidget` hang separately.

## UI and routines

Piece 2 — defaults and small items.

- [ ] First launch opens Rubka with control and interface sections expanded; later launches open the calendar.
- [ ] Photo series default off.
- [ ] Long tap on a field name in the divider (all-fields view) opens that field.
- [ ] Refresh the Rubka data tab after an import.

Piece 3 — layout and pults.

- [ ] Left-handed mode fixes.
- [ ] Pult rows in routine slots placed vertically on the right.
- [ ] Pult groups as mosaics tending to a column or row.
- [ ] Checklist edits aligned to slot pults.
- [ ] Completed expander in `mid`; gaps match slot pult spacing.
- [ ] Trace display pults as `LinkText` of the form «icon number».
- [ ] Unclosed checklist shows its icon as a signal.
- [ ] Media indication mirrors the plate pointer but opens the panel as in Rubka.
- [ ] Root pult brought to standard pult size.
- [ ] Check: after collapsing an arbitrary slot, the show-all-slots pult does not respond.

Piece 4 — routine list.

- [ ] Routine view toggles: completed, scheduled, possibly further views.
- [ ] Remove the «disputable» flag from routine flag controls (journal bit stays for DLO and argen).
- [ ] «Running only» pult in the bottom-right when running routines exist: fields (in «all» mode) and parent branches, ordered by last action.
- [ ] Five-group sorting in `routines_tab.dart` with `BortTime.dayStartBefore(now)` and separators between non-empty groups.
- [ ] Decide whether «today» is operational or calendar, and where running-and-overdue belongs.

Piece 5 — notices and calendar.

- [ ] Routine notice pult becomes a periodicity pult: the nearest notification is computed from the interval and shown in the calendar.
- [ ] Fix the crash when showing a notification; make the notification appear at launch.
- [ ] Show «application stopped» instead of the notification when the app is not running or is minimized.
- [ ] Make the «stop» tap actually stop the routine and the shift.
- [ ] Calendar shows the current day's routine list; under the name, the field and branches down to the routine in `caption`.
- [ ] Month name lowercase, `caption` font size, pinned vertically to the year-and-month row; month pults fixed to the width of the longest month name.
- [ ] `wheel_picker` date assignment matched to the general calendar look.

Routine card and checklist.

- [ ] Checklist shows the routine name at the top in `header`, slot name below in `caption`.
- [ ] Merge the description block with the summary block.
- [ ] Turn the checklist into a tick-list (scope to be clarified against `ChecklistScreen`).
- [ ] Delete a routine created and closed without actions.

Text input fields.

- [ ] Unified field behavior: view mode border `mid`, text `fg`, scrolling; edit mode border, text, and cursor `fgsignal`.
- [ ] Filled multiline capped at six lines; empty multiline at two.
- [ ] One focus scheme: tap outside, Back, or right-click removes focus; tap on the body raises the keyboard; no underline.

Auto-start.

- [ ] «Auto-start» check after the default slots in Rubka, with a slot sub-pult, off by default.

## Deferred decisions

- [ ] `trace_layer.dart`: choose soft compatibility or strict throw for unknown actions.
- [ ] `deleteSynced` resolved-conflict count — revisit when synchronization is introduced.
- [ ] `_reloadI18n` recreates `NotificationManager` and `_scheduler` without cancelling queued tasks; check the race under active notifications.
- [ ] Exercise the real `JournalCompactor.compact` with live layers in the test harness (the current CLI path uses only `reclaimSpace`).

## Documentation

- [ ] Create `INBOX.md`: newest on top, with date and a note whether the item was distributed to its `.md`.
- [ ] Reverse chronology in other `.md` files where chronology exists.
- [ ] Add the `AGENTS.md` rule that maintains this order.

## Accessibility

- [ ] Screen-reader semantics review per screen: `label`, `hint`, `sortKey`, `liveRegion`, `MergeSemantics`, focus order, timer-state announcements.
- [ ] Signals not on color alone: shape, size, text; color as reinforcement.
- [ ] Brief sound and haptic feedback for start, pause, stop, errors, import conflicts; no continuous sound.
- [ ] Pre-release checklist for focus, labels, announcements, contrast, haptics, screen-reader use with voice off.
- [ ] Involve blind users after the review and before a voice-command beta.