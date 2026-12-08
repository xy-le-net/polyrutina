# INBOX

[Russian version](INBOX_ru.md)

Running log of additions and edits across the project. Fresh on top, with the date and a note whether the item has been distributed to the corresponding `.md`. An item marked «pending» is due in the next documentation pass. Detailed rationale lives in `CHANGELOG.md`; this file is a work surface, not a substitute.

- **2026-12-06** — «first INBOX introduced». The log starts at `c57b21a` on `main`. Distributed: this file. Pending: the `AGENTS.md` rule that keeps such order.

- **2026-12-06** — «documentation refresh». `ROADMAP.md` and `ROADMAP_ru.md` restructured into pieces 2–5 of the UI plan; `TODO.md` and `TODO_ru.md` introduced; `2DO.md` and `2DO_ru.md` removed. Distributed: `ROADMAP.md`, `TODO.md`. Pending: `CHANGELOG.md` entry.

- **2026-12-06** — «UI slice 3, first cut». Root pult reduced by a quarter to one factor; the plate carries separate chips for non-empty traces and per media kind; trace media shown as `LinkText` chips; an incomplete checklist signalled by icon and color. First-run layout opens Rubka with control and interface expanded, later launches open the calendar; photo series off by default. `dataRefreshTickProvider` added; indeterminate progress in import, export, and delete-all; reset cache returns to a first-run layout. Distributed: `CHANGELOG.md`, `ROADMAP.md`, `TODO.md`, `LIBRARY_MAP.md`. Pending: optional `ARCHITECTURE.md` note on `dataRefreshTickProvider`; decision on `_wasFirstLaunch`.