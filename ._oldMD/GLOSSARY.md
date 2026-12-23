# Glossary

## Domain terms

| Term | Meaning in this project |
| --- | --- |
| **Рутина / routine** | A repeatable work item with named timer blocks, scheduling/completion state, flags, and links to fields. |
| **Блок / block** | A timed stage within a routine. Current kinds include `prep`, `transit`, `work`, `idle`, and `closeout`; stages are not an enforced workflow. |
| **Поле / field** | A named context node used to group routines and traces. Fields may have multiple parents and form a directed acyclic graph. |
| **След / trace** | A note, checklist, or media-bearing record linked to a routine, a field, or both. |
| **Тик-лист / tick-list** | A planned trace kind embedded in a routine and attached to slots, including the description; it allows several named and commentable time-point lists (stumbles, smoke breaks, anomalous noise, and other uses). |
| **Слот / slot** | A named position or category used to associate a trace with a routine block or description area. It is not itself a timer block. |
| **Шифт / shift** | Operational work-time accounting, separate from the elapsed time of individual routine blocks. |
| **Флаг / flag** | A bit in a journal entry or routine state that marks circumstances such as urgency, importance, complexity, emergency, or maintenance need. |
| **Журнал / journal** | The local SQLite stream of typed, timestamped JSON entries; the replay source for routine, field, and trace projections. See [`JOURNOPS.md`](JOURNOPS.md) for the row format and [`ARCHITECTURE.md`](ARCHITECTURE.md) for the flow. |
| **Диагностика / dead letter (DLO)** | A durable diagnostic record in the repurposed `journal_dead_letters` table for a journal entry that failed in one projection (`kind = disputable`) or carried an unrecognized action (`kind = noop`); the source entry is preserved, and nothing is degraded, paused, or blocked. The table name is historical; individual records are diagnostic. See [`ARCHITECTURE.md`](ARCHITECTURE.md). |
| **Спорная строка / disputed row** | A journal row marked with `JournalFlag.disputable` because its body is unreadable or its projection threw. It is recorded as a diagnostic and skipped on pump; the cursor advances past it. Nothing blocks. |
| **Мягкий путь / no-op** | The policy, applied to all three projections (`TraceLayer`, `FieldLayer`, `RoutineLayer`), of recording an unrecognized action as a `noop` diagnostic instead of throwing; a damaged body still throws and is marked `disputable`. Nothing is degraded, paused, or blocked. See [`ARCHITECTURE.md`](ARCHITECTURE.md). |
| **Ключ origin / origin key** | An opaque installation UUID protected by the platform and owned by one database lineage; distinct from a routine source key. |
| **Последовательность / sequence (`seq`)** | A monotonically increasing integer within one origin. Its external representation is 20 decimal digits; with the origin key it forms the immutable event key. |
| **Ключ события / event key** | The immutable journal identity `origin_key.seq`, separate from the local SQLite row ID. |
| **Проекция / projection** | In-memory feature state built by applying the journal entries registered to that feature. See [`ARCHITECTURE.md`](ARCHITECTURE.md). |
| **Снимок / snapshot** | A JSON cache of a projection and its last processed journal ID; it accelerates startup but can be rebuilt from the journal. |
| **Ключ источника / source key** | Origin identity for an exported routine, composed of source device, first-run time, and source routine ID. Used to skip a repeated import, not to merge edits. |
| **Исторический курсор / historical cursor** | A synthetic, monotonic timeline used by test harnesses (like `nightscribe`) to assign historical timestamps to journal entries instead of using `DateTime.now()`. |
| **Найтскрайб / nightscribe** | The deterministic test-data generator and harness under `tools/nightscribe/`; it replaced pisar, which replaced argen. See [`ROADMAP.md`](ROADMAP.md) and `CHANGELOG.md`. |
| **Рубка / Rubka** | The settings and data interface, including appearance/interface controls and export/import functions. |
| **Борт / Bort** | The operational-settings layer and its persisted preferences/state. This is an implementation term, not a separate user account or server. |

## Naming conventions

- Use `routine`, `field`, and `trace` for domain entities; use `*Layer` for
  application-layer state/projections and `*Repository` for persistence
  boundaries or implementations.
- Keep serialized JSON keys stable and explicit. Existing payloads use
  `snake_case` keys such as `field_parents`, `source_device`, and
  `last_journal_id`.
- Keep timer block kinds and trace/media kinds as stable identifiers. Localized
  labels belong in the UI localization files, not in persisted identifiers.
- Use «import/export archive» for ZIP-based manual exchange: individual
  routines, individual fields and branches, and the full state are exported
  and imported, and conflicts are reviewed one at a time. This is the manual
  exchange and merge mode; it is not server synchronization and does not merge
  simultaneous edits.
- Keep documentation under `MD/`; the overview and the change log stay at the
  root; incoming corrections for `.md` files are recorded in `MD/_INBOX.md`.

## Repository map

| Directory | Contents |
| --- | --- |
| `lib/core/` | Journal/database, localization, app-wide infrastructure. |
| `lib/features/<feature>/domain/` | Models and domain rules owned by a feature. |
| `lib/features/<feature>/application/` | Layers, use cases, ports, and providers. |
| `lib/features/<feature>/data/` | Repository implementations and integrations. |
| `lib/features/<feature>/presentation/` | Screens and feature UI. |
| `lib/shared/` | Cross-feature UI and helpers. |
| `tools/` | Developer-only entry points and test harnesses (e.g., `nightscribe`); not shipped with the app. |
| `test/` | Tests following the source feature/module structure. |
| `MD/` | Project documentation; `MD/_INBOX.md` is the register of incoming corrections for `.md` files. |
| `_polyx/` | Private product notes, drafts, and work plans; consult as context, but verify claims against code before treating them as current behavior. |

## Important distinctions

- A field graph can have multiple parents; it is not necessarily a simple tree.
- A trace's metadata is journal/snapshot data; media bytes are separate files.
- A routine source key identifies an imported origin; it is not a revision or
  conflict-resolution key.
- A journal origin key identifies a database lineage; it is not a routine
  source key or a mutable device/user display name.
- A *disputed* row is marked and skipped; a `noop` action is recorded and
  ignored. Nothing blocks, degrades, or pauses a projection.
- All three projections follow the lenient path: an unrecognized action is a
  `noop` diagnostic, and a damaged body marks the row `disputable`.
- The *wall clock* is the real current time used in production. The
  *historical cursor* is a synthetic time used by test harnesses to simulate
  long-term flows.
- The ZIP archive is the manual exchange and merge mode, not server
  synchronization: it does not transfer installation identity or merge
  simultaneous edits.
- The role/competency/server collaboration ideas in product notes are not
  implemented merely because they are described there.