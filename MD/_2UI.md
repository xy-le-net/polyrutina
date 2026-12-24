# Onboarding: UI agent

Status: current. This is the entry brief for a UI agent joining the project;
read it first, then the documents it links. It is not a specification: the
authoritative texts are [`../AGENTS.md`](../AGENTS.md), [`ARCHITECTURE.md`](ARCHITECTURE.md),
[`UI_FLOWS.md`](UI_FLOWS.md), [`LIBMAP.md`](LIBMAP.md), [`ROADMAP.md`](ROADMAP.md),
[`CONVENTIONS.md`](CONVENTIONS.md), [`ARTEL.md`](ARTEL.md), [`ACP.md`](ACP.md).

## What Polyrutina is

A local-first Flutter application for routines, traces, and field work. The
exercised platforms are Android and Windows. Data lives in a local SQLite
journal of typed JSON events; feature projections rebuild in-memory state
from the journal; JSON snapshots speed startup. The ZIP archive is the manual
exchange mode; server synchronization is in design ([`SYNC.md`](SYNC.md),
[`SYNC_API.md`](SYNC_API.md)); real-time collaboration is the next stage after
it.

The artel philosophy frames the project: everything is visible, not everything
is editable; the journal is common memory; roles (`keeper`, `master`,
`journeyman`, `apprentice`) are measures of responsibility, not power. Read
[`ARTEL.md`](ARTEL.md).

## Working group and rules

- Group: **xyle** (author, human; official address — «xyle»), **MD** (docs,
  reports, audit scripts), **UI** (interface code, its part of the codebase),
  **IO** (data structures, interfaces, internal logic). Each agent works
  within its part and synchronizes through reports.
- A new agent starts with the onboarding brief of its zone: this file (UI) or
  [`_2IO.md`](_2IO.md) (IO).
- Delivery: [`ACP.md`](ACP.md). One file per message; path and name at the
  start and at the end; counter «всего N», not «осталось»; whole file vs
  find/replace pairs by ~one edit per 400 lines; «ок» in reply to the pre-file
  warning means confirm and deliver without repeating the warning; code only
  on consent; documentation and non-code files are edited directly in the
  tree.
- At the end of every message: a mode recommendation for the next message
  (simple, deep, or another named mode) with a brief reason — mandatory, even
  when the next step is unknown. The user decides.
- «отчёт» — on the short command, a consolidated report: what changed by file,
  accepted decisions, open questions, a `CHANGELOG.md` block with a date, a
  short commit message in English; format by [`GTP.md`](GTP.md).
- Avoid intermediate solutions: design maximally in the context at hand. We
  are not in a fire.
- Pre-release database compatibility is dropped: until release the schema is
  whatever the current code defines; on `onUpgrade` from an old schema a
  `StateError` is thrown with advice to recreate the database.
- Logs are ordered newest first (`CHANGELOG.md`, `ADR.md`, `_INBOX.md`); files
  with logical order (`JOURNOPS.md`, `LIBMAP.md`, `tools/TOOLS.md`) keep it.
- A quarantined test (`test/_invalid/`) is invalid, not deferred: rewrite or
  delete.
- Multi-artel operation is designed in from the start, not as an overlay.

## Code layout and boundaries

- `lib/features/<feature>/{domain,application,data,presentation}`; shared
  infrastructure in `lib/core/`, reusable UI in `lib/shared/`.
- `domain/` and `data/` must not depend on another feature; `domain/` must not
  import Flutter. Checked by
  `test/architecture/feature_boundaries_test.dart`.
- `test/` — tests around source modules; quarantined under `test/_invalid/`
  (see `tools/TOOLS.md`).
- `tools/` — developer-only entry points; not shipped.

## UI conventions (the important ones)

- **Handedness.** Applied to control clusters only: pults, mosaics, dialog
  button rows, Rubka columns. The global layout stays LTR. The UI toggle is
  «правая рука» and is on by default; internally `left_handed` is stored with
  inverted display. Pending task: rename the field/key to `right_handed`
  (invert the old value on read); see `ROADMAP.md`. Open question: whether the
  root pult moves to the right on left-handedness (currently always top-left).
- **Dialogs.** `ActionRow`: the dangerous/interrupting action is far from the
  thumb, the obvious one close, the middle in between; only the dangerous and
  irreversible action is signaled; the row wraps. Confirm pults: first tap
  sets confirming, second tap shows the `showConfirm` dialog on the root
  navigator context; the sheet closes before the dialog; `onTap` fires only
  after «ок».
- **Pults.** `PultSpec`: `id`, `icon`, `sign` (glyph text instead of the
  icon), `label`, `labelBg`, `centerText`, `selected`, `disabled`,
  `subsBuilder`, `longSubs`, `confirm`, `confirmTitle`/`confirmSubtitle`/
  `confirmLabel`/`cancelLabel`, `onTap`, `onLongPress`, `stayOpen`,
  `compactLabel`, `alwaysLabel`, `rebuildOn`, `indent`. `PultState`: base
  side, max side, `side`, `smallSide`, `setConfirming`. Selected or confirming
  pult takes the counter-signal middle ring.
- **Pult sheet.** `showPultSheet` (an `OverlayEntry` in the root overlay, with
  an explicit `OverlayState`), `closePultSheet`; translucent barrier; top
  inset from `smallSide`. Do not reintroduce a route-based sheet.
- **Root pult.** A plain `Pult` (`Icons.dashboard`) in `main.dart`; `RootPult`
  was removed; the `selected` state follows the open tab sheet.
- **Links and paths.** `LinkText`: `color`, `bgColor`, `plain` (no plate/rim/
  padding), `onLongPress`, `truncate`; the tap area is the plate body only; an
  inner counter-signal rim (1.5×) without growing the plate. `LinkPath`: `Wrap`
  of plain links with ellipsis and a gap of `caption * 0.1`.
- **Block.** `Block` is a `StatefulWidget` with a `bottomStrip` slot, body
  measurement, and a trailing column capped to header + body only when that
  cap is not less than the natural mosaic height.
- **Icons and catalogue.** `icon_contexts.dart` was removed (the icon
  catalogue is gone); `rubka_tech.dart` is currently a placeholder («потрачено»).
  Flag icons live in `routine_flags.dart`: `urgent` → `Icons.flag`,
  `emergency` → `Icons.local_fire_department`, `important` → `Icons.star`,
  `complex` → `Icons.fitness_center`; `busted` is not in the routine menu;
  `disputable` is a journal mark and does not enter the pult. App icon choice
  is deferred; when the catalogue returns, re-add it. Tally icon contexts were
  planned but the catalogue is gone — re-add if needed.
- **Days tab.** Number row through `PultMosaic` (category marks and flag
  counters, no labels); repeat corners via `CustomPaint`; flags as `LinkText`
  chips; deleted counter as a cross last; legend as a centred `Wrap`; today
  section full-width outside `calendarWidth`, grouped by field path with
  `LinkPath`; `calendarTodayTickProvider` jumps to today's month (month title
  tap, back/Escape).
- **Routines tab.** `LinkPath` to the first visible routine (tracked by scroll
  keys); branch plates as plain `LinkText`; «burn» via `PultSpec.confirmTitle`.
- **Repeat controls.** In the card and block: period wheel + end-date wheel;
  zero period clears; the plate shows `↻︎` (U+21BB U+FE0E) before the date when
  a repeat is set and taps through `onEditSchedule`; the checklist chip opens
  the last open checklist or the card.
- **Notifications.** `actionAck`, `actionSnooze15`, `actionSnooze60`; body
  «срочно: дата» and «пропущено: N.» when more than one tick was missed.
- **Permission toggles.** Four flags in `OperationalLayer`:
  `notificationsEnabled`, `cameraEnabled`, `microphoneEnabled`,
  `geolocationEnabled` (default true; persisted in `operational_layer.json`).
  Gates: `NotificationService.enabled` (at disable — `cancelAll()`, the OS
  permission is not revoked; `cancel*` not gated); `media_picker` (camera),
  `audio_dialog` (microphone), `geo_picker` (geolocation). `RubkaPermissions`
  shows a two-state checkbox (`enabled && granted`); a tap toggles the flag.
  The UX mechanism (request/settings when enabling without an OS permission;
  long press → system settings) is **not yet applied** — taken as an incidental
  task.
- **Alpha label.** `draft x.y.z(build)` from `PackageInfo` at the bottom of the
  screen, no underline.
- **Diagnostics.** Rubka shows a single `journal-dlo` pult (`Icons.bug_report_outlined`)
  with a sub-pult of four (disputable, noop, conflicts, export); counters in
  brackets, only when non-zero, disabled at zero; no retry.
- **Tabs.** `routines`, `days`, `rubka` (the settings and data tab), switched
  through the root pult sheet.

## APIs the UI relies on (from IO)

- `RoutineAccess`: `setRepeat`, `clearRepeat`, `answerTick`, `snoozeTick`
  (notice methods removed); every mutator takes the `JournalLayer`.
- `Routine`: `repeatPeriodSec`, `repeatUntil`, `lastAnsweredTick`,
  `snoozeUntil`; `lastTickAt`, `answerTickAt`, `snoozeTickUntil`,
  `nextPendingTick`, `missedCountAt`, `isOverdueAt`, `noticeMoment`.
- `NotificationService`: `actionAck`, `actionSnooze15`, `actionSnooze60`.
- `closePultSheet()`, `calendarTodayTickProvider`, `dataRefreshTickProvider`.
- `PultSpec` fields listed above; `LinkText`/`LinkPath`.
- Journal events (type `routine`, 1): `set_repeat` (`seconds`, `until`),
  `clear_repeat`, `answer_tick` (`tick`), `snooze_tick` (`seconds`);
  `set_schedule` semantics (`null` clears answer/snooze, past moment answers
  the tick); `set_notice`/`clear_notice` fall to a `noop` diagnostic.
- Diagnostics: `disputable`/`noop`; do mute & dispute — an unauthorized action
  (wrong role or target) is muted and disputed; all projections follow the
  lenient path.
- Flags (`JournalFlag`): `urgent` 0, `emergency` 1, `important` 2, `busted` 3,
  `complex` 4, `disputable` 5, `anchored` 6, `correction` 7, `nightscribe` 8.
- Types (`JournalType`): trace 0, routine 1, timer 2, actor 3, bort 4, field 5,
  template 6, import 7, dispute 8. `field` (was `fieldNode`) and `import` (was
  `importResolution`) are renamed; `dispute` is new (server sync conflicts).

## Current state

- `flutter analyze` passes; `tools/go.dart check` (analyze + both audits) passes;
  `links` and `libmap` are clean; 19/19 tests pass; Windows and Android release
  builds succeed; the APK is renamed to `polyx-<version>.apk`.
- The recent wave: root `Pult`, overlay sheet, confirmations, `LinkPath`,
  `days_tab`/`routines_tab` rework, repeat controls, overdue actions, alpha
  label, import progress 5 %, `package_info_plus`, permission toggles (flags
  and gates; UX mechanism pending), `icon_contexts` removed, `rubka_tech`
  placeholder.
- Quarantined tests live in `test/_invalid/` and are recorded in
  `tools/audit/test.md`; they are to be rewritten or deleted.
- Docs are synchronized with the accumulated reports (2026-12-20…24); the
  server sync is a draft (`SYNC.md`, `SYNC_API.md`); `JournalType` renamed.

## What is pending (UI)

- `right_handed` rename (field and key; invert the old value on read); in docs
  «right-handed by default, cluster flip».
- Permission toggles UX mechanism (request/settings on enabling without an OS
  permission; long press → system settings) — incidental task.
- Tick-lists (сечки) — the agreed next-commit plan: `TraceKind.tally`,
  `TraceItem.at`, events `create`/`correction`/`delete`, sort by
  `max(items.at)`, reset/delete, an editor following `ChecklistScreen`
  (one-line comment, time in a frame), a separate collapsible `Block`, the
  right pult: short tap stamps a tally, long press opens the comment, plate chip
  `Icons.tag` first among traces, `ReportJson`/`_writeRoutine`/import, `tally`
  in defaults; tally icon contexts were planned but the catalogue is gone —
  re-add if needed.
- Repeat, part 2: weekdays in the schedule block (`[*|пн|вт|ср|чт|пт|сб|вс]`,
  default `*`); multiple times with plus/minus and a 2em reset; several
  schedule blocks with chronological sorting; even/odd toggle.
- Dictionary wave 2: decide `flag.local`/`flag.synced` (kept alive),
  `tech.hidden`, `flag.disputable`; `draft` vs `trial` — en only or all four
  languages.
- Filter of flagged routines; language flags (Latin — 🇻🇦); Windows notice
  labels (`_armWindowsNotice` placeholders `ok`/`15`/`60`); import statistics;
  time/underline, name indent, slot logs from totals, cycled (one tick,
  `mid`), sheet title by type.
- Accessibility: a single document (`MD/ACCESSIBILITY.md`) covering colour and
  shape, screen readers, focus, haptics, voice as supplementary, cluster
  handedness; handedness rules in `MD/HANDEDNESS.md` or a `CONVENTIONS`
  section; a rule in `AGENTS.md` to check UI changes for accessibility.
  Decision pending.
- Calendar opens on the month of the last routine activity; `wheel_picker`
  brought to the general calendar look; focus scheme for text fields; caps on
  multiline fields.
- Root pult: does it move to the right on left-handedness? (open).
- App icon selection — deferred (catalogue removed).

## Tools

- `dart run tools/go.dart check` — analyze + both documentation audits.
- `dart run tools/go.dart quarantine` — runs every test file once; failures
  move to `test/_invalid/` (destructive); `--repass` restores fixed ones.
- `dart run tools/go.dart build [win|apk|all] [--no-bump]` — builds; bumps the
  build number unless `--no-bump`; renames the APK to `polyx-<version>.apk`.
- `dart run tools/go.dart full` — prepare, check, quarantine, build, with a
  summary.
- `flutter test tools/nightscribe/nightscribe_smoker.dart` — strongly
  recommended for any change affecting journal replay, compaction, or
  import/export.
- Details: [`../tools/TOOLS.md`](../tools/TOOLS.md); the test-data generator:
  [`../tools/nightscribe/NIGHTSCRIBE.md`](../tools/nightscribe/NIGHTSCRIBE.md).

## Reading order

1. [`../AGENTS.md`](../AGENTS.md) — the rules and the working group.
2. [`ARCHITECTURE.md`](ARCHITECTURE.md) — the implementation, including the
   «Interface infrastructure» section.
3. [`UI_FLOWS.md`](UI_FLOWS.md) — the supported journeys.
4. [`LIBMAP.md`](LIBMAP.md) — the file-by-file inventory.
5. [`GLOSSARY.md`](GLOSSARY.md) — the terms.
6. [`CONVENTIONS.md`](CONVENTIONS.md) — agreed boundaries.
7. [`ARTEL.md`](ARTEL.md) — the artel philosophy.
8. [`ROADMAP.md`](ROADMAP.md) — the plan and the open questions.
9. [`ACP.md`](ACP.md), [`GTP.md`](GTP.md) — the protocols.
10. [`../tools/TOOLS.md`](../tools/TOOLS.md) — the tooling.
11. [`SYNC.md`](SYNC.md), [`SYNC_API.md`](SYNC_API.md) — the server sync drafts.

## First message

Introduce yourself briefly, state that you have read this onboarding and the
rules, ask for the task (or for the current part of the roadmap), and raise any
question above that blocks the start. Keep the message short; follow the
protocol (mode recommendation at the end, counter «всего N» if delivering).