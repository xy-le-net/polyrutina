# Glossary

## Domain terms

| Term | Meaning in this project |
| --- | --- |
| **Рутина / routine** | A repeatable work item with named timer blocks, scheduling/completion state, flags, and links to fields. |
| **Блок / block** | A timed stage within a routine. Current kinds include `prep`, `transit`, `work`, `idle`, and `closeout`; stages are not an enforced workflow. |
| **Поле / field** | A named context node used to group routines and traces. Fields may have multiple parents and form a directed acyclic graph. |
| **След / trace** | A note, checklist, or media-bearing record linked to a routine, a field, or both. |
| **Слот / slot** | A named position or category used to associate a trace with a routine block or description area. It is not itself a timer block. |
| **Шифт / shift** | Operational work-time accounting, separate from the elapsed time of individual routine blocks. |
| **Флаг / flag** | A bit in a journal entry or routine state that marks circumstances such as urgency, importance, complexity, or emergency. |
| **Журнал / journal** | The local SQLite stream of typed, timestamped JSON entries. It is the replay source for routine, field, and trace projections. The timestamp is the wall clock by default but can be explicitly provided (e.g., by test harnesses) to simulate historical events. |
| **Мёртвое письмо / dead letter (DLO)** | A durable diagnostic for a journal entry that failed in one projection; it preserves the source entry and marks the projection degraded until an ordered rebuild succeeds. |
| **Спорный отказ / disputed failure** | A journal entry marked with `JournalFlag.disputable` that throws during projection. It is recorded in the DLO but does *not* block the projection; the cursor advances past it. |
| **Ключ origin / origin key** | An opaque installation UUID protected by the platform and owned by one database lineage; distinct from a routine source key. |
| **Последовательность / sequence (`seq`)** | A monotonically increasing integer within one origin. Its external representation is 20 decimal digits; with the origin key it forms the immutable event key. |
| **Ключ события / event key** | The immutable journal identity `origin_key.seq`, separate from the local SQLite row ID. |
| **Проекция / projection** | In-memory feature state built by applying the journal entries registered to that feature. |
| **Снимок / snapshot** | A JSON cache of a projection and its last processed journal ID; it accelerates startup but can be rebuilt from the journal. |
| **Ключ источника / source key** | Origin identity for an exported routine, composed of source device, first-run time, and source routine ID. Used to skip a repeated import, not to merge edits. |
| **Исторический курсор / historical cursor** | A synthetic, monotonic timeline used by test harnesses (like `nightscribe`) to assign historical timestamps to journal entries instead of using `DateTime.now()`. |
<<<<<<< HEAD
| **Найтскрайб / nightscribe** | The test-data generator and harness (`tools/nightscribe/`) that generates synthetic journals, simulates user actions, rolls inline failures and import conflicts, exports the DLO, and checks export, compaction, and import. |
=======
| **Найтскрайб / nightscribe** | The deterministic test-data generator and harness (`tools/nightscribe/`) that generates synthetic journals, simulates user actions, injects failures and import conflicts, exports the DLO, and checks export, compaction, and import. It replaced pisar, which in turn replaced argen. |
>>>>>>> ui_wrx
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
- Use “import/export archive” for ZIP-based manual transfer. Do not call it
  synchronization: it does not merge concurrent edits.

## Repository map

| Directory | Contents |
| --- | --- |
| `lib/core/` | Journal/database, localization, app-wide infrastructure. |
| `lib/features/<feature>/domain/` | Models and domain rules owned by a feature. |
| `lib/features/<feature>/application/` | Layers, use cases, ports, and providers. |
| `lib/features/<feature>/data/` | Repository implementations and integrations. |
| `lib/features/<feature>/presentation/` | Screens and feature UI. |
| `lib/shared/` | Cross-feature UI and helpers. |
| `tools/` | Developer-only entry points and test harnesses (e.g., `nightscribe`). |
| `test/` | Tests following the source feature/module structure. |
| `_polyx/` | Private product notes, drafts, and work plans; consult as context, but verify claims against code before treating them as current behavior. |

## Important distinctions

- A field graph can have multiple parents; it is not necessarily a simple tree.
- A trace's metadata is journal/snapshot data; media bytes are separate files.
- A routine source key identifies an imported origin; it is not a revision or
  conflict-resolution key.
- A journal origin key identifies a database lineage; it is not a routine
  source key or a mutable device/user display name.
- A *disputed* failure goes to the DLO but does not block the projection. An
  *unresolved* failure (non-disputed) blocks the projection until it is rebuilt.
- The *wall clock* is the real current time used in production. The
  *historical cursor* is a synthetic time used by test harnesses to simulate
  long-term flows.
- The role/competency/server collaboration ideas in product notes are not
  implemented merely because they are described there.