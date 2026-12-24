# Roadmap

Current work plan and overall project state. State reviewed: 2026-12-24.

## Done

A condensed summary; the per-change history lives in `CHANGELOG.md`, and the
detail of the current state is in `ARCHITECTURE.md` and `LIBMAP.md`.

- Local journal with routine, field, and trace projections, JSON snapshots, timers, scheduling, completion, media, calendar, and separate shift accounting.
- Manual ZIP exchange with referenced media and re-import protection by source key; journal compaction preserving field links and disputable rows.
- Immutable `origin_key.seq` identities with protected origin storage (Android Keystore, Windows Credential Manager) and transactional sequence allocation.
- No-block diagnostics (`disputable`/`noop`/`busted`): blocking model replaced; `disputable` rows marked and skipped; unknown actions in all three projections are `noop` diagnostics; unauthorized actions muted and disputed; flags reordered (`busted` 3, `complex` 4, `disputable` 5, `anchored` 6, `correction` 7, `nightscribe` 8; `fromServer` and `serviceMask` dropped); schema v7; DLO version 2 (three sections); Rubka diagnostics pult; `insertWithIdentity`; self-sufficient import conflicts.
- Repeat series: `set_repeat`, `clear_repeat`, `answer_tick`, `snooze_tick`; `set_schedule` in the past answers the tick; notice events fall to `noop`; overdue notifications with three actions (ok / 15 min / hour) and a missed-tick counter.
- Piece 3, first and second slices; 17.12 rework (four visibility toggles, `stayOpen`, mosaic rework, cluster-handedness, `ActionRow`, neutral/signal colours, `⚒` and `¶` signs).
- UI rework: root pult is a plain `Pult` (`Icons.dashboard`); `root_pult.dart` removed; pult sheet on `OverlayEntry` with an explicit `OverlayState` and `closePultSheet`; confirmation dialog on the second tap (`confirm*`), sheet closes before the dialog; `disabled`/`sign`; inner counter-signal rims; `LinkText` (`plain`, `onLongPress`, `truncate`, tap area = plate body); `LinkPath`; `Block` exact measurement; `days_tab` number row via `PultMosaic`, repeat corners (`CustomPaint`), flags as `LinkText`, deleted counter last, today grouped by field path; `routines_tab` path to the first visible routine and branch plates; `time_log_dialog` month spelled out; `media_viewer` on `LinkText`; import progress 5 %; `package_info_plus` alpha label (`draft`).
- Field import fixed: the field tree is restored always; an imported root becomes a regular field; journal-copy layer deltas instead of zeros.
- Permission toggles: four flags in `OperationalLayer` (`notificationsEnabled`, `cameraEnabled`, `microphoneEnabled`, `geolocationEnabled`; default true; persisted), gates in `NotificationService` (`enabled`; `cancelAll()` on disable, OS permission not revoked), `media_picker`, `audio_dialog`, `geo_picker`; `RubkaPermissions` two-state checkbox.
- `JournalType` renamed: `field` (was `fieldNode`), `import` (was `importResolution`), `dispute` (new, 8).
- Pre-release database compatibility dropped: `database.dart` throws `StateError` on `onUpgrade` from an old schema; `_upgradeToV7` removed.
- `tools/go.dart` single starter (`check`, `prepare`, `build`, `quarantine`, `full`), APK rename (`polyx-<version>.apk`), test quarantine with ledger (`tools/audit/test.md`), `--repass`; `tools/TOOLS.md` (moved from `MD/`); `tools/nightscribe/NIGHTSCRIBE.md`; `MD/LIBMAP.md` renamed from `LIBRARY_MAP.md`.
- nightscribe, the current test-data generator (under `tools/nightscribe/`): roots/branches/depth formulas, routines-per-day distribution, `kDays`, sticky incompletes, `onCompaction(at)`, conflict satellite (`1+k+d`), conflict test in the verifier, `extract.json`/`extract.md`, `NIGHTSCRIBE.md`; the smoke run passes (clean 314/48 days, raw 2057, dirty 321; 89 routines; DLO 6/11/8; conflict test 2/2/2/2).
- Artel philosophy recorded (`MD/ARTEL.md`, `MD/ARTEL_RU.md`); server synchronization draft (`MD/SYNC.md`) and API draft (`MD/SYNC_API.md`).
- Icon catalogue (`icon_contexts.dart`) removed; `rubka_tech.dart` is a placeholder; the app icon is deferred.
- Media ghosts deferred: replacing the date stub with a «no date» group, finding the owner among fields, marking a missing file.

## In progress

- **Server synchronization (design).** The server is the source of truth for the shared journal: append-only event log, server-assigned global sequence while keeping `origin_key.seq`, archivist + herald, full projections and snapshots (midnight or threshold), Ed25519 device signatures, role/grants events in the journal, do mute & dispute, per-artel isolation, MinIO for media. Decisions taken: `grants` in `roles`; `users.roles` for reference; `dispute` event (type 8) signed with the server key; resolution by `resolve_dispute` (`keep_existing`/`dead_letter`); signature string v1 (fixed string, `sha256(body)`); Go with golden tests (go/den); `N = 0` for snapshots; keeper one, may delegate grants; media shared bucket with `artel/<id>/<hash>` prefix; separate DB/schema per artel. Open: final wording of `SYNC_API.md` (to be rewritten to these decisions). Infrastructure: Synology `noch-server`, `polyx.home-ass.space` DNS-only (Cloudflare proxying off), Container Manager, reverse proxy + TLS, MinIO; deployment steps are to be written.
- **Tick-lists (сечки) — agreed plan, next commit.** Model `TraceKind.tally` and `TraceItem.at`; events `create`/`correction`/`delete`; sorting by `max(items.at)`; reset/delete; editor following `ChecklistScreen` with a one-line comment and time in a frame; a separate collapsible `Block`; the right pult: a short tap stamps a tally, a long press opens the comment; plate chip `Icons.tag` first among traces; `ReportJson`/`_writeRoutine`/import; `tally` in defaults for an empty block; tally icon contexts were planned, but the catalogue is gone — re-add if needed.
- **Repeat, part 2.** Weekdays in the schedule block (`[*|пн|вт|ср|чт|пт|сб|вс]`, default `*`); multiple times with plus/minus and a 2em reset; several schedule blocks with chronological sorting; even/odd toggle.
- **Dictionary, wave 2.** Decide on `flag.local`/`flag.synced` (kept alive); multi-word labels; `tech.hidden`; `flag.disputable` lives; `draft` vs `trial` — en only or all four languages.
- **Permission toggles UX.** The flags and gates are in place; the UX mechanism (request/settings on enabling without an OS permission; long press → system settings) is not yet applied.
- **Smoke-run findings (nightscribe).** media shares from routines are large (photo 86 for 89 routines) — lower or tie to traces; `setRepeat` 6 — too few repeats; `scheduleWindowDepthDays = timeSpanDays` — almost no overdue, narrow (e.g. 12) or give a share of past dates; `noop` with an empty `action` — the source is not identified; `conflict_counts` is not written into `smoke_report.json` (console only).
- **Filter of flagged routines** in the routines list; **language flags** (Latin — 🇻🇦); **Windows notice labels** (`_armWindowsNotice` placeholders `ok`/`15`/`60`); **import statistics**; **time/underline**, **name indent**, **slot logs from totals**, **cycled** (one tick, `mid`), **sheet title by type**.
- Export of individual fields and branches: planned alongside the existing export of individual routines and the full state; the ZIP archive is the manual exchange and merge mode.
- Android: opening an exported ZIP from a file provider or share target and routing it into the current import flow. Cold-start opening was confirmed on an earlier build; the release APK now builds successfully and is renamed. The current APK still needs to be installed and checked for both cold and warm start on a device.
- Serializing `reclaimSpace` against an active `JournalLayer` pump and a concurrent transaction. `DriftJournalRepository.reclaimSpace` runs `wal_checkpoint(TRUNCATE)`, `VACUUM`, and `PRAGMA optimize` directly; `JournalLayer.reclaimSpace` delegates without a maintenance lock. A `_maintenance` flag or an operation queue in `JournalLayer` is intended.
- nightscribe: checks passed; tuning and elaboration continue.
- Quarantined tests (`test/_invalid/`, ledger `tools/audit/test.md`): to be rewritten or deleted; the `--repass` command restores fixed ones.

## Planned UI and routine work

Combined from working notes: 2026-12-06; wording expresses intent, not specification. Piece 2 is partly delivered; pieces 3 first and second slices are delivered; pieces 4–5 are partly delivered.

**Routine card and checklist.**

- In the checklist, show the routine name at the top in `header` font size, and below it the slot name in `caption` font size.
- Merge the description block with the summary block.
- Turn the checklist into a tick-list; scope is now the agreed plan above.
- When a routine is created and then closed without actions, delete it.

**Text input fields.**

- Unify the appearance and behavior of text input fields: in view mode the border is `mid`, text is `fg`, and content scrolls; in edit mode the border, text, and cursor are `fgsignal`.
- Cap a filled multiline field at six lines; an empty multiline field at two lines.
- Single focus scheme: focus is removed by tapping outside (or system Back, or right-click), the keyboard is shown by tapping the body; underlining is excluded.

**Root pult.**

- Bring the root pult size to the standard pult size — done as a plain `Pult`; size decisions on the sheet tiles remain open.
- Does the root pult move to the right on left-handedness? (open).

**Piece 2 — defaults and small items (partly delivered).**

- Long tap on a field name in the divider when all fields are shown opens that field.
- Refresh the Rubka data tab after an import.
- The journal-copy import dialog shows zeros for routines and traces — fixed (layer deltas).

**Piece 3 — layout and pults (first and second slices delivered).**

- Left-handed mode fixes — cluster-only flip with global LTR; `RubkaColumns` refreshed under the wrapper.
- Pult rows in routine slots are placed vertically on the right.
- Pult groups become mosaics tending to a column or row.
- Checklist edits align to the slot pults.
- Completed expander in `mid`; gaps between routine-creation pults and expanders match the gaps between pults in slots.
- Trace display pults become `LinkText` of the form «icon number».
- Media indication on the plate mirrors the plate pointer but opens the panel as when viewing media in Rubka.

**Piece 4 — routine list (partly delivered).**

- Routine view toggles: completed, scheduled, possibly further views.
- Remove the «disputable» flag from routine flag controls; the journal bit remains for DLO and nightscribe — done.
- A «running only» pult in the bottom-right corner when running routines exist: shows fields (in «all» mode) and parent branches of running routines, ordered by last action.
- Five-group sorting in `routines_tab.dart` — running, scheduled for today, overdue, other, completed — with `BortTime.dayStartBefore(now)` as the operational day boundary and separators between non-empty groups.
- Open questions: whether «today» is operational or calendar, and where running-and-overdue belongs.

**Piece 5 — notices and calendar (partly delivered).**

- The routine notice pult became a repeat pult (period + end date) — done.
- Crash when showing a notification; the notification appears at launch.
- When the app is not running or is minimized, «application stopped» appears instead of the notification.
- Tapping «stop» stops neither the routine nor the shift.

**Calendar.**

- The calendar shows the current day's routine list — done (today section grouped by field path).
- The calendar in `DaysTab` opens on the current month; anchor it to the month of the last routine activity.
- Under the routine name, show the field and branches down to the routine in `caption` font size — done.
- Month name lowercase, `caption` font size, vertically pinned to the year-and-month row; month-switch pults fixed to the width of the longest month name.
- Date assignment in `wheel_picker` brought to the general calendar look: one `caption` font size, smooth scrolling, fixed cells, fixed pult, pinned month name.

**Other prior notes.**

- Auto-start: after the default slots in Rubka, add an «auto-start» check with a sub-pult from the slot list to choose the target, off by default. When enabled, creating a routine starts the chosen slot.
- Check: after collapsing an arbitrary slot, the show-all-slots pult does not respond.

**Suggested by the usage scenarios.**

- A routine template preset: one set of blocks and checklists for installer, gardener, and tutor work.
- Grouped checklist items: shopping lists and installation checklists have no sub-category grouping.
- A routine-to-trace link in the calendar: days show routines but not traces, while photo dating needs the day of the shot.
- A pinned field or a quick field switch for field workers; the active field is currently chosen by tapping the header.

## Deferred until the IO layers return

- `⚠︎` signs on the body and ancestors by `affectedByDisputable`.
- `⚒` propagation to field and trace ancestors.
- «Needs attention» filters in the routines list.
- Mirroring the root pult in `main.dart` after the left-hand check.

## Next: verify before changing

- `deleteAnchored` in `journal_repository.dart` counts resolved conflicts (without `resolved_at IS NULL`); the path is currently dead, and the fix is deferred until synchronization is introduced.
- `_reloadI18n` recreates `NotificationManager` and `_scheduler` without cancelling queued tasks; check the race under active notifications.
- Exercise the real `JournalCompactor.compact` with live layers in the test harness (the current CLI path uses only `reclaimSpace`).
- `_wasFirstLaunch` in `OperationalLayer`: the transient flag selects the initial tab; decide whether the rule is final, whether a cache reset should also re-select the tab, and whether the transient getter stays or the choice derives from `firstRunDone`.
- Verify function memory state on save failure:
  - inject journal-insert failures into operations that mutate first, including routine rename, flags, and delete, field rename and link changes, and trace edits.
  - after each failure, compare the live model, indexes, cache, and journal.
  - choose and test one consistent rule: save before publishing the change, or restore the previous in-memory state on failure. Grouped operations must also remain atomic.
- Verify journal maintenance against replay:
  - ensure checkpoint and VACUUM never run inside a write transaction and that compaction cannot lose or skip an entry arriving during rebuild.
  - surface maintenance failures instead of silently declaring success.
  - verify compaction does not reuse sequence values and preserves DLO state.
- Duplicate `position` values in a `journal.ndjson` archive are not rejected by `JournalArchiveFormat.decode`; add a `positions` set check.
- Basename collisions in `_importZip` (`data.json` path) allow two media files with the same basename in different archive subdirectories to collide; move `needed` and `extracted` to archive-relative paths.
- `OperationalLayer.applySeriesMonth` is called inside the `ArchiveImportService._importZip` transaction but saves the series outside it; on rollback the series remain changed. Defer `saveNow` until the journal transaction completes or roll back the series on failure.
- Establish performance baselines before optimization:
  - measure cold replay, cache and index rebuild, routine-list rebuild, and compaction on repeatable small, typical, and large journals.
  - record entry and object counts and elapsed time; determine an acceptable startup and interaction budget before setting thresholds.
- Rewrite the quarantined tests (`tools/audit/test.md`); `--repass` restores fixed ones.

## Accessibility plan

- Review screen-reader semantics screen by screen: `label`, `hint`, `sortKey`, `liveRegion`, `MergeSemantics`, focus order, and timer-state announcements. Test routine start, pause, and stop, naming, media attachment, and stage editing in the field with TalkBack on Android and VoiceOver on iOS; track defects separately. Involve blind users after the review and before a voice-command beta.
- Ensure signals do not rely on color alone: use shape, size, and text, with color as reinforcement. Add brief, distinguishable sound and haptic feedback for start, pause, stop, errors, and import conflicts; avoid continuous sound. Add a pre-release checklist for focus, labels, announcements, contrast, haptics, and screen-reader use with voice commands disabled.
- Consider voice only after the single core is stable and manual import-conflict resolution is in place. Keep it optional and supplementary: press-and-hold, local recognition, contextual intents, reconfirmation of destructive actions, and two or three likely choices under ambiguity. Screen-reader access remains primary; hardware controls and the keyboard remain fallbacks. Voice is not assigned to precise editing of routine names, numbers, or stages.
- A single document (`MD/ACCESSIBILITY.md`) covering colour and shape, screen readers, focus, haptics, voice as supplementary, cluster handedness; handedness rules in `MD/HANDEDNESS.md` or a `CONVENTIONS` section; a rule in `AGENTS.md` to check UI changes for accessibility. Decision pending.

## Deferred by product decision

- Additional timer beat and slot kinds.
- Geotracks and richer text notes attached to geo traces.
- Media ghosts: replacing the date stub with a «no date» group, finding the owner among fields, marking a missing file.
- App icon selection (the icon catalogue was removed; deferred).

## Future architecture, not commitments

- Real-time collaboration — the next stage after synchronization.
- Universal identifiers, delivery, retry, and idempotency rules, conflict resolution, tombstones, identity and permissions, and compatibility rules for compacted journals.
- Server-side dead-letter handling for entries that cannot be replayed.
- Offline map caching as a separate concern from journal synchronization.

## Conventions and boundaries

Agreed conventions, completion conditions, and archive boundaries live in
[`CONVENTIONS.md`](CONVENTIONS.md). The artel philosophy is in
[`ARTEL.md`](ARTEL.md); server synchronization design is in
[`SYNC.md`](SYNC.md); developer tooling is in
[`../tools/TOOLS.md`](../tools/TOOLS.md); the test-data generator is in
[`../tools/nightscribe/NIGHTSCRIBE.md`](../tools/nightscribe/NIGHTSCRIBE.md).

## Estimate and scope

Initial estimate: **7–13 engineering days** for local identity, DLO, recovery, tests, and archive-boundary work. The estimate is revised if portable journal history or collaborative synchronization is added. Server synchronization is in design ([`SYNC.md`](SYNC.md)); real-time collaboration is the next stage after it.

## Verification note

- `flutter analyze` passes.
- Focused compaction, trace-replay, field-replay, and journal-rollback tests passed.
- Quarantined tests live under `test/_invalid/` and are recorded in `tools/audit/test.md`; they are to be rewritten or deleted; `dart run tools/go.dart quarantine --repass` restores fixed ones.
- The Android release APK builds successfully and is renamed to `polyx-<version>.apk`. Cold- and warm-start opening checks on a device remain.
- The nightscribe smoke run passes; the latest numbers and open findings are above.