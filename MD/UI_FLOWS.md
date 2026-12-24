# UI flows

This document describes user journeys supported by the current interface. It
is a navigation guide, not a pixel-level specification; exact labels and
layouts are localized and may change. The ZIP archive is the manual exchange
and merge mode; server synchronization is in design
([`SYNC.md`](SYNC.md), [`SYNC_API.md`](SYNC_API.md)); real-time collaboration
is the next stage after it. Agreed boundaries are in
[`CONVENTIONS.md`](CONVENTIONS.md); the data flow behind these screens is in
[`ARCHITECTURE.md`](ARCHITECTURE.md).

## App entry and navigation

1. The app initializes the local journal, operational settings, traces,
   fields, routines, localization, and notifications.
2. After initialization, the main content appears. If initialization fails, the
   app shows an error state rather than the normal tabs.
3. Use the root pult — a plain `Pult` (`Icons.dashboard`) in the corner — to
   open the tab selector (an overlay sheet in the root overlay, not a route):
   - **Routines** — browse and operate routines.
   - **Days** — browse routine dates in a calendar.
   - **Rubka** — configure the interface and manage data.
4. Opening a routine or a routine from the calendar pushes its detail card.
   Back returns to the previous tab; from another tab, the app's back action
   returns to Routines. A pult sheet sits in the overlay, not in a route: back
   and Escape close the sheet first.

Relevant code: [`../lib/main.dart`](../lib/main.dart),
[`../lib/shared/application/navigation_provider.dart`](../lib/shared/application/navigation_provider.dart),
[`../lib/shared/presentation/pults/pult_sheet.dart`](../lib/shared/presentation/pults/pult_sheet.dart).

## Find, create, and operate a routine

1. Open **Routines**. The list is organized by the selected field and its
   descendants, with incomplete/overdue and completed routines displayed in
   separate sections. Expand/collapse controls affect the relevant branches;
   the tree expansion state is persisted in operational settings. Above the
   list, the path to the first visible routine is shown; branch plates are
   plain links.
2. To create a routine, use the create pult. The app creates a routine under
   the current field context and opens its detail card with the name ready for
   entry.
3. Select a routine to open its card. Edit the name, inspect or expand its
   note, timer blocks, and summary, and assign or detach field relationships
   through the field controls. The name field matches the root pult in height.
4. Start or pause a timer block from its controls. Its displayed duration
   continues from the accumulated time and start timestamp. Depending on
   operational timer-lock settings, starting a block may pause other running
   blocks.
5. Use the summary controls to mark the routine complete or reopen it.
   Completing pauses any running blocks. Schedule controls are available in
   the note area; the repeat pult sets a period (a wheel) and an end date (a
   second wheel); a zero period clears the repeat.
6. To focus on work in progress, use the running-routines pult when it is
   available. The highlighted mode filters to running routines, includes
   their field ancestry, and orders them by most recent action. Toggle it again
   to return to the full list.
7. The plate shows a repeat mark `↻︎` before the date when a repeat is set;
   tapping it opens the card with the schedule field focused. A checklist chip
   opens the last open checklist, otherwise the card; media chips open the
   viewer at the last file of their kind.

Relevant code: [`../lib/features/routines/presentation/routines_tab.dart`](../lib/features/routines/presentation/routines_tab.dart),
[`../lib/features/routines/presentation/routine_card.dart`](../lib/features/routines/presentation/routine_card.dart),
[`../lib/features/routines/presentation/routine_plate.dart`](../lib/features/routines/presentation/routine_plate.dart),
[`../lib/shared/presentation/widgets/link_path.dart`](../lib/shared/presentation/widgets/link_path.dart).

## Overdue notices and ticks

1. A routine with a schedule and a repeat series has ticks derived from
   `scheduledAt` and the period. When a tick is due, an overdue notification is
   shown; its body reads «срочно: дата» and, when more than one tick was
   missed, «пропущено: N.».
2. On Android the notice carries three actions: «ок» (answers the last tick
   only), «15 мин», and «час» (snooze: re-notify later, do not answer).
3. On Windows the notice is not persistent; tapping it opens the routine.
4. The missed-tick count and the next pending tick are derived on read
   (`missedCountAt`, `nextPendingTick`); no per-tick journal entry is written
   until the user answers or snoozes.

Relevant code: [`../lib/core/application/notification_service.dart`](../lib/core/application/notification_service.dart),
[`../lib/features/routines/application/routine_layer.dart`](../lib/features/routines/application/routine_layer.dart),
[`../lib/main.dart`](../lib/main.dart).

## Add a note, checklist, or media to a routine

1. Open a routine card and locate the note or timer-block area for the
   intended context.
2. Enter text and use the send action to save it as a trace. Use the checklist
   control to create or edit checklist items.
3. If there is no text ready to send, use the attachment action to choose a
   supported media type (for example photo, audio, video, file, or location).
4. Existing attachments appear with the trace and can be opened in the media
   viewer. The trace metadata is stored with app data; media content remains
   in separate files. A slot log shows the collapsed start/stop intervals
   without repeating the slot name; the description block shows totals
   (`слот: 46м.`, with the number highlighted).
5. A tick-list (сечки) — a new trace kind planned for the routine card — will
   be attached to slots, including the description, and will allow several
   named and commentable time-point lists (see [`ROADMAP.md`](ROADMAP.md)).

Relevant code: [`../lib/features/traces/presentation/trace_field.dart`](../lib/features/traces/presentation/trace_field.dart),
[`../lib/features/traces/presentation/services/media_picker.dart`](../lib/features/traces/presentation/services/media_picker.dart),
[`../lib/features/routines/presentation/routine_card.dart`](../lib/features/routines/presentation/routine_card.dart).

## Browse routines by date

1. Open **Days** and move between months with the month controls. Tapping the
   month title jumps to today's month (a `calendarTodayTickProvider` signal;
   back and Escape on the calendar tab also jump to today).
2. Days with routine activity or scheduled/completed routines show marks;
   signal flags are visually distinguished; repeating routines show repeat
   corners around the scheduled day square up to the end of the month.
3. Below the grid, a number row shows category marks and flag counters through
   a `PultMosaic` without labels; a tap opens the list for that category or
   flag. The legend is a centred `Wrap`; the deleted counter is a cross last.
4. The «today» section is full-width outside the calendar width, grouped by
   field path (a `LinkPath` to the routine's field and branches) and opens the
   routine card.

Relevant code: [`../lib/features/days/presentation/days_tab.dart`](../lib/features/days/presentation/days_tab.dart).

## Exchange an archive manually

### Export

1. Open **Rubka** and expand the data section.
2. Choose export. The app builds a ZIP archive with structured data, a
   human-readable report, and media referenced by the exported routines.
   Individual routines, the full state, and — in progress — individual fields
   and branches are exportable. A separate journal-copy export preserves
   source event keys and referenced media for diagnostics and hand-off.
3. Use the generated archive for manual exchange with another device; this is
   the manual exchange and merge mode. Repeat import is protected by source
   key; simultaneous edits are not merged, and conflicts are reviewed one at a
   time.

### Import from inside the app

1. In **Rubka** → data, choose import and select one or more ZIP files. Import
   progress is reported in 5 % sections of the rows; a layer diff is shown for
   the journal-copy import instead of zeros.
2. The app processes the archives and shows progress. Routines already seen
   by source key are skipped; new routines and their referenced media are
   imported. The field tree is restored always when `fields` are present; an
   imported root becomes a regular field.
3. Review the result notice for imported routines/media and skipped entries.
4. If the import reported conflicts, open the conflict controls next to the
   journal entry size. Each conflict shows the existing and incoming bodies;
   choose `keep existing`, `choose new`, `merge`, or `dead letter`. A dead
   letter keeps the conflict visible for later review. A merge requires a
   caller-supplied merged body, chosen key by key in the merge dialog.

### Open a ZIP from another app (Android)

Android intent handling and the Dart import handoff are present in the current
worktree. Incoming paths are consumed by a root-level handler, independently
of whether the Rubka data section is expanded. A release APK builds
successfully and is renamed to `polyx-<version>.apk`. Cold- and warm-start
opening on a device remain to be checked before the flow is claimed verified.

### Diagnostics and DLO export

1. Open **Rubka** → data. The diagnostics row is a single `journal-dlo` pult
   with a sub-pult of four entries; the counters are shown in brackets, only
   when non-zero, and the pult is disabled at zero:
   - `⚠︎ N` — rows marked `disputable` (a throwing projection or an unreadable
     body was isolated and skipped; an unauthorized action is muted and
     disputed);
   - `⇄ N` — unresolved import conflicts;
   - `∅ N` — records of unrecognized actions (`noop` diagnostics);
   - `export` — write the DLO document.
2. Choose export. The app writes a `polyrutina_dlo_<stamp>.json` document
   into `exports/` and hands it to the system share sheet. The document
   (version 2) has three sections — `disputable`, `conflicts`, `noop` —
   always present and empty when there is nothing to report.
3. Diagnostics never block the interface, the projections, or compaction:
   there is no retry control, and the source journal rows are preserved as they
   are.

Relevant code:
[`../lib/features/export_import/application/dlo_archive.dart`](../lib/features/export_import/application/dlo_archive.dart),
[`../lib/features/export_import/presentation/dlo_report.dart`](../lib/features/export_import/presentation/dlo_report.dart),
[`../lib/features/export_import/presentation/import_conflict_dialog.dart`](../lib/features/export_import/presentation/import_conflict_dialog.dart),
[`../lib/features/export_import/presentation/incoming_archive_handler.dart`](../lib/features/export_import/presentation/incoming_archive_handler.dart),
[`../lib/features/export_import/presentation/rubka_data.dart`](../lib/features/export_import/presentation/rubka_data.dart),
[`../lib/features/export_import/presentation/report.dart`](../lib/features/export_import/presentation/report.dart),
[`../lib/features/export_import/application/import_service.dart`](../lib/features/export_import/application/import_service.dart).

## Configure the app

1. Open **Rubka**.
2. Use the appearance section for theme and scale; the interface section for
   layout/language options; and the control section for operational behavior.
3. Use the data section for archive exchange, diagnostics/DLO export, and
   local-data tools. Permission controls are presented separately: four flags
   (notifications, camera, microphone, geolocation) with a two-state checkbox
   (`enabled && granted`); a tap toggles the flag; the API is gated when the
   flag is off; the OS permission is never revoked. The technical block is a
   placeholder (`rubka_tech.dart`) — the icon catalogue was removed.
4. Settings are persisted as operational state; routine, field, and trace
   changes follow their feature data flows described in
   [`ARCHITECTURE.md`](ARCHITECTURE.md).

Relevant code: [`../lib/features/export_import/presentation/rubka_tab.dart`](../lib/features/export_import/presentation/rubka_tab.dart),
[`../lib/features/settings/presentation/rubka_interface.dart`](../lib/features/settings/presentation/rubka_interface.dart),
[`../lib/features/settings/presentation/rubka_control.dart`](../lib/features/settings/presentation/rubka_control.dart),
[`../lib/features/settings/presentation/rubka_appearance.dart`](../lib/features/settings/presentation/rubka_appearance.dart),
[`../lib/features/settings/presentation/rubka_permissions.dart`](../lib/features/settings/presentation/rubka_permissions.dart),
[`../lib/features/settings/presentation/rubka_tech.dart`](../lib/features/settings/presentation/rubka_tech.dart).

## Typical usage by activity type

The scenarios below are collected from working notes and describe ordinary use
of the current interface; they promise no new controls.

- The supports of every scenario: a field is the context and may have several
  parents; a routine is the unit of work with a timer, not a category; blocks
  are independent phase counters rather than a mandatory route; a trace is the
  evidence and the memory; a due date with a repeat series is external memory;
  flags carry priority; the shift is counted apart from routine timers; and an
  evening review completes, clears flags, and moves unfinished work forward.
- Low-voltage installer: fields for sites, shifts, and tools; one routine per
  site with preparation, travel, execution, idle, and completion blocks; a
  checklist for line testing, marking, and before/after photos; a panel photo, a
  cable-route video, and a geotag at the entrance; idle time caused by the
  client is written down as a later argument.
- Estate gardener: an estate root with zone branches and a separate seasons
  root, so the same work hangs by zone and by season; repeating work is set as
  a repeat series with a period and an end date; weather windows are set as a
  date.
- Household planning: home, school, and people fields; shopping lives as a
  checklist with a due date, school lives on dates and repeats, and gifts are
  long routines without a timer, carrying only traces and a checklist.
- Courier: a routine is a shift or a route; the checklist is the address list;
  a geotag and a photo at the door are the delivery proof; the travel block
  shows the total distance.
- Plumber or repair worker: order, service, and parts fields; a routine is a
  request; before/after photos and a geotag are mandatory; the disputed flag
  covers disputed volumes and non-payment.
- Tutor or student: student, subject, and group fields, or courses and
  projects; a routine is a lesson or a chapter; traces are notes, handouts, and
  audio; due dates carry tests and exams.
- Event organizer: an events field with venue, contractors, guests, budget, and
  program branches; a routine is a preparation stage; checklists are contractor
  and item lists.
- Home and pets: short feeding, walking, and watering routines with a checklist
  of what was done; recurring care (vaccination, maintenance) is set as a
  repeat series.

Limitations to keep in mind: server synchronization is in design and
real-time collaboration is the next stage after it; routine state is derived
from timers, the due date, repeat ticks, and flags rather than an explicit
«in progress» status; the ZIP archive remains the manual exchange mode.