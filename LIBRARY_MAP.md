# `lib/` source map

Inventory reviewed: 2026-12-05. This guide describes the purpose of the
current files under `lib/`; it is a navigation aid, not a substitute for
reading implementation and tests. When adding, removing, or moving source
files, update the relevant section.

## At a glance

| Path | Role |
| --- | --- |
| [`lib/main.dart`](lib/main.dart) | Application composition, startup, root navigation, and platform-facing app actions. |
| [`lib/core/`](lib/core) | Infrastructure used across features: journal/database, shared providers, ticker, localization, and notifications. |
| [`lib/features/`](lib/features) | Product capabilities organized by feature and layer. |
| [`lib/shared/`](lib/shared) | Reusable application helpers and UI components that are not owned by one feature. |
| [`tools/`](tools) | Developer-only Dart entry points; not shipped with the app. |
| [`lib/.gitignore`](lib/.gitignore) | Ignore rules for files created under `lib/`. |

Most feature directories use `domain/` for models and rules, `application/`
for feature operations/state/ports, `data/` for persistence or integration
adapters, and `presentation/` for screens and widgets. A feature may omit
layers it does not need; for example, `days` currently has presentation code
that reads other features' application state.

## App entry point

| File | Purpose |
| --- | --- |
| [`lib/main.dart`](lib/main.dart) | Starts Flutter and Riverpod, initializes core and feature layers, handles the three root tabs, routes into routine cards, and coordinates notifications and incoming archives. |

## `core/`

### `core/application/`

| File | Purpose |
| --- | --- |
| [`lib/core/application/notification_service.dart`](lib/core/application/notification_service.dart) | Platform notification initialization, scheduling, and notification action/payload access. |
| [`lib/core/application/providers.dart`](lib/core/application/providers.dart) | App-wide providers for the database, journal repository/layer, and ticker. |
| [`lib/core/application/ticker.dart`](lib/core/application/ticker.dart) | Shared periodic tick source for time-dependent UI and operational state. |

### `core/data/`

| File | Purpose |
| --- | --- |
| [`lib/core/data/atomic_json.dart`](lib/core/data/atomic_json.dart) | Writes JSON through an atomic replacement so snapshots are not left half-written. |
| [`lib/core/data/database.dart`](lib/core/data/database.dart) | Drift schema and database setup for the SQLite journal. |
| [`lib/core/data/database.g.dart`](lib/core/data/database.g.dart) | Generated Drift database code; regenerate from `database.dart`, do not edit by hand. |
| [`lib/core/data/installation_identity_store.dart`](lib/core/data/installation_identity_store.dart) | Platform channel port for protected journal-origin UUID storage on Android and Windows. |
| [`lib/core/data/journal_layer.dart`](lib/core/data/journal_layer.dart) | Appends journal entries, dispatches them to registered projections, and coordinates cursors and transaction-time pumping. |
| [`lib/core/data/journal_repository.dart`](lib/core/data/journal_repository.dart) | Journal persistence interface and Drift adapter; initializes origin identity and allocates sequence values atomically with inserts. |
| [`lib/core/data/json_io.dart`](lib/core/data/json_io.dart) | Shared JSON file read/write helpers used by local persistence. |

### `core/domain/`

| File | Purpose |
| --- | --- |
| [`lib/core/domain/journal_entry.dart`](lib/core/domain/journal_entry.dart) | Typed in-memory representation of a journal row and its `origin_key.seq` identity. |
| [`lib/core/domain/journal_types.dart`](lib/core/domain/journal_types.dart) | Stable journal event type identifiers and entry flags. |

### `core/localization/`

| File | Purpose |
| --- | --- |
| [`lib/core/localization/i18n.dart`](lib/core/localization/i18n.dart) | Loads dictionaries and resolves localized strings. |
| [`lib/core/localization/providers.dart`](lib/core/localization/providers.dart) | Riverpod state for the currently loaded localization dictionary. |

## `features/`

### `features/days/`

| File | Purpose |
| --- | --- |
| [`lib/features/days/presentation/days_tab.dart`](lib/features/days/presentation/days_tab.dart) | Calendar tab: month navigation, routine date/status marks, and opening routines associated with a day. |

The calendar consumes routine and operational state; it does not define a
separate calendar data repository.

### `features/export_import/`

#### `application/`

| File | Purpose |
| --- | --- |
| [`lib/features/export_import/application/dlo_archive.dart`](lib/features/export_import/application/dlo_archive.dart) | Serializes unresolved projection failures and import conflicts into one JSON document. |
| [`lib/features/export_import/application/export_context.dart`](lib/features/export_import/application/export_context.dart) | Bundles feature access ports needed by archive export/import. |
| [`lib/features/export_import/application/import_archive_reader.dart`](lib/features/export_import/application/import_archive_reader.dart) | Port and entry model for reading files from an import archive. |
| [`lib/features/export_import/application/import_media_repository.dart`](lib/features/export_import/application/import_media_repository.dart) | Port for storing media extracted during import. |
| [`lib/features/export_import/application/import_service.dart`](lib/features/export_import/application/import_service.dart) | Parses archive data, maps imported objects, applies journal changes, and handles imported media/rollback. |
| [`lib/features/export_import/application/journal_archive_format.dart`](lib/features/export_import/application/journal_archive_format.dart) | Defines the versioned full-history ZIP manifest and immutable event records. |
| [`lib/features/export_import/application/journal_compactor.dart`](lib/features/export_import/application/journal_compactor.dart) | Rebuilds compact journal state from current feature projections. |
| [`lib/features/export_import/application/providers.dart`](lib/features/export_import/application/providers.dart) | Providers for archive import ports/service and the queue of incoming archive paths. |
| [`lib/features/export_import/application/report_json.dart`](lib/features/export_import/application/report_json.dart) | Converts fields, routines, traces, and time series into the versioned export manifest. |

#### `data/`

| File | Purpose |
| --- | --- |
| [`lib/features/export_import/data/local_import_media_repository.dart`](lib/features/export_import/data/local_import_media_repository.dart) | Saves extracted import media to app-managed local storage. |
| [`lib/features/export_import/data/zip_import_archive_reader.dart`](lib/features/export_import/data/zip_import_archive_reader.dart) | Reads ZIP entries and exposes them through the archive-reader port. |

#### `domain/`

| File | Purpose |
| --- | --- |
| [`lib/features/export_import/domain/import_manifest.dart`](lib/features/export_import/domain/import_manifest.dart) | Parses and validates versioned routine and time-series manifest data. |

#### `presentation/`

| File | Purpose |
| --- | --- |
| [`lib/features/export_import/presentation/dlo_report.dart`](lib/features/export_import/presentation/dlo_report.dart) | Builds and shares the DLO/conflict JSON export; called from Rubka's data panel. |
| [`lib/features/export_import/presentation/import_conflict_dialog.dart`](lib/features/export_import/presentation/import_conflict_dialog.dart) | Shows a single import conflict and returns the chosen resolution. |
| [`lib/features/export_import/presentation/report.dart`](lib/features/export_import/presentation/report.dart) | Builds archive/report output and presents export results/actions. |
| [`lib/features/export_import/presentation/incoming_archive_handler.dart`](lib/features/export_import/presentation/incoming_archive_handler.dart) | Consumes incoming archive paths at the app root, confirms acceptance, and runs the shared import flow independently of Rubka's collapsible data section. |
| [`lib/features/export_import/presentation/rubka_data.dart`](lib/features/export_import/presentation/rubka_data.dart) | Rubka data controls: manual import/export, compaction, DLO export, and local storage/media views. |
| [`lib/features/export_import/presentation/rubka_tab.dart`](lib/features/export_import/presentation/rubka_tab.dart) | Composes the Rubka settings and data sections into the root tab. |

### `features/fields/`

#### `application/`

| File | Purpose |
| --- | --- |
| [`lib/features/fields/application/field_access.dart`](lib/features/fields/application/field_access.dart) | Consumer-facing interface for field state and operations. |
| [`lib/features/fields/application/field_layer.dart`](lib/features/fields/application/field_layer.dart) | Loads the field graph, applies journal events, manages active field and graph mutations. |
| [`lib/features/fields/application/field_repository.dart`](lib/features/fields/application/field_repository.dart) | Field snapshot/cache model and persistence interface. |
| [`lib/features/fields/application/providers.dart`](lib/features/fields/application/providers.dart) | Providers for field persistence and the field layer. |

#### `data/`

| File | Purpose |
| --- | --- |
| [`lib/features/fields/data/json_field_repository.dart`](lib/features/fields/data/json_field_repository.dart) | Reads and writes the local JSON field snapshot. |

#### `domain/`

| File | Purpose |
| --- | --- |
| [`lib/features/fields/domain/field_node.dart`](lib/features/fields/domain/field_node.dart) | Field node model, including its parent and child IDs. |
| [`lib/features/fields/domain/field_tree.dart`](lib/features/fields/domain/field_tree.dart) | DAG link operations and cycle/consistency checks. |

### `features/routines/`

#### `application/`

| File | Purpose |
| --- | --- |
| [`lib/features/routines/application/notification_manager.dart`](lib/features/routines/application/notification_manager.dart) | Reconciles and schedules routine reminders/overdue notifications. |
| [`lib/features/routines/application/providers.dart`](lib/features/routines/application/providers.dart) | Providers for routine persistence and the routine layer. |
| [`lib/features/routines/application/routine_access.dart`](lib/features/routines/application/routine_access.dart) | Consumer-facing routine state and operation interface. |
| [`lib/features/routines/application/routine_commands.dart`](lib/features/routines/application/routine_commands.dart) | Coordinates timer commands and their journal/operational side effects. |
| [`lib/features/routines/application/routine_dependencies.dart`](lib/features/routines/application/routine_dependencies.dart) | Typed callbacks/ports for field context, field labels, and trace copying. |
| [`lib/features/routines/application/routine_layer.dart`](lib/features/routines/application/routine_layer.dart) | Routine projection, journal event application, routine operations, and list indexes. |
| [`lib/features/routines/application/routine_repository.dart`](lib/features/routines/application/routine_repository.dart) | Routine snapshot/cache model and persistence interface. |

#### `data/`

| File | Purpose |
| --- | --- |
| [`lib/features/routines/data/json_routine_repository.dart`](lib/features/routines/data/json_routine_repository.dart) | Reads and writes the local JSON routine snapshot. |

#### `domain/`

| File | Purpose |
| --- | --- |
| [`lib/features/routines/domain/routine.dart`](lib/features/routines/domain/routine.dart) | Routine and timer-block models, timer transitions, scheduling, and completion rules. |

#### `presentation/`

| File | Purpose |
| --- | --- |
| [`lib/features/routines/presentation/routines_tab.dart`](lib/features/routines/presentation/routines_tab.dart) | Field-oriented routine list, tree controls, running-only mode, and create/open actions. |
| [`lib/features/routines/presentation/routine_block_view.dart`](lib/features/routines/presentation/routine_block_view.dart) | Presentation of one routine block, its timer, trace inputs, and controls. |
| [`lib/features/routines/presentation/routine_card.dart`](lib/features/routines/presentation/routine_card.dart) | Routine detail screen: name, field links, blocks, schedule, summary, and actions. |
| [`lib/features/routines/presentation/routine_flags.dart`](lib/features/routines/presentation/routine_flags.dart) | UI for displaying and changing routine flags. |
| [`lib/features/routines/presentation/routine_plate.dart`](lib/features/routines/presentation/routine_plate.dart) | Compact routine row/plate used in lists and selection views. |
| [`lib/features/routines/presentation/timer_text.dart`](lib/features/routines/presentation/timer_text.dart) | Formats and renders the timer value in routine UI. |

### `features/settings/`

#### `application/`

| File | Purpose |
| --- | --- |
| [`lib/features/settings/application/operational_access.dart`](lib/features/settings/application/operational_access.dart) | Interface for settings, shift state, and operational preferences. |
| [`lib/features/settings/application/operational_layer.dart`](lib/features/settings/application/operational_layer.dart) | Operational settings/state, including theme/UI preferences and shift timer behavior. |
| [`lib/features/settings/application/providers.dart`](lib/features/settings/application/providers.dart) | Provider for the operational layer. |

#### `data/`

| File | Purpose |
| --- | --- |
| [`lib/features/settings/data/bort_file.dart`](lib/features/settings/data/bort_file.dart) | Persists operational settings and associated Bort state to JSON. |
| [`lib/features/settings/data/drafts_store.dart`](lib/features/settings/data/drafts_store.dart) | Persists in-progress text drafts separately from journal records. |
| [`lib/features/settings/data/install_store.dart`](lib/features/settings/data/install_store.dart) | Stores installation identity and first-run metadata used by archive source keys. |
| [`lib/features/settings/data/json_time_series_repository.dart`](lib/features/settings/data/json_time_series_repository.dart) | JSON persistence adapter for time-series totals. |
| [`lib/features/settings/data/theme_store.dart`](lib/features/settings/data/theme_store.dart) | Loads and stores theme-related preferences. |

#### `domain/`

| File | Purpose |
| --- | --- |
| [`lib/features/settings/domain/bort_time.dart`](lib/features/settings/domain/bort_time.dart) | Operational time-boundary and day calculations. |
| [`lib/features/settings/domain/field_shift_state.dart`](lib/features/settings/domain/field_shift_state.dart) | Shift state associated with a field. |
| [`lib/features/settings/domain/shift_accounting.dart`](lib/features/settings/domain/shift_accounting.dart) | Pure calculations for elapsed shift seconds and daily totals. |
| [`lib/features/settings/domain/time_series.dart`](lib/features/settings/domain/time_series.dart) | Time-series/monthly totals model and aggregation operations. |
| [`lib/features/settings/domain/time_series_repository.dart`](lib/features/settings/domain/time_series_repository.dart) | Persistence interface for time-series data. |

#### `presentation/`

| File | Purpose |
| --- | --- |
| [`lib/features/settings/presentation/action_dialog.dart`](lib/features/settings/presentation/action_dialog.dart) | Displays and edits operational time-history/series actions. |
| [`lib/features/settings/presentation/rubka_appearance.dart`](lib/features/settings/presentation/rubka_appearance.dart) | Theme and scale controls. |
| [`lib/features/settings/presentation/rubka_columns.dart`](lib/features/settings/presentation/rubka_columns.dart) | Shared layout helpers for Rubka settings sections and columns. |
| [`lib/features/settings/presentation/rubka_control.dart`](lib/features/settings/presentation/rubka_control.dart) | Timer, shift, and other operational behavior controls. |
| [`lib/features/settings/presentation/rubka_interface.dart`](lib/features/settings/presentation/rubka_interface.dart) | Language and interface/layout preferences. |
| [`lib/features/settings/presentation/rubka_permissions.dart`](lib/features/settings/presentation/rubka_permissions.dart) | Permission status and permission-management controls. |
| [`lib/features/settings/presentation/shift_row.dart`](lib/features/settings/presentation/shift_row.dart) | Shift timer row and its start/stop/time controls. |

### `features/traces/`

#### `application/`

| File | Purpose |
| --- | --- |
| [`lib/features/traces/application/providers.dart`](lib/features/traces/application/providers.dart) | Providers for trace state/persistence and geolocation access. |
| [`lib/features/traces/application/trace_access.dart`](lib/features/traces/application/trace_access.dart) | Consumer-facing trace state and operation interface. |
| [`lib/features/traces/application/trace_layer.dart`](lib/features/traces/application/trace_layer.dart) | Trace projection, journal updates, trace/item edits, and object/field links. |
| [`lib/features/traces/application/trace_repository.dart`](lib/features/traces/application/trace_repository.dart) | Trace snapshot/cache model and persistence interface. |

#### `data/`

| File | Purpose |
| --- | --- |
| [`lib/features/traces/data/geo_repository.dart`](lib/features/traces/data/geo_repository.dart) | Geolocation access interface and platform-backed implementation. |
| [`lib/features/traces/data/json_trace_repository.dart`](lib/features/traces/data/json_trace_repository.dart) | Reads and writes the local JSON trace snapshot. |

#### `domain/`

| File | Purpose |
| --- | --- |
| [`lib/features/traces/domain/geo_location.dart`](lib/features/traces/domain/geo_location.dart) | Coordinates/address value models. |
| [`lib/features/traces/domain/trace.dart`](lib/features/traces/domain/trace.dart) | Trace, checklist item, and media metadata models and kind identifiers. |

#### `presentation/`

| File | Purpose |
| --- | --- |
| [`lib/features/traces/presentation/trace_field.dart`](lib/features/traces/presentation/trace_field.dart) | Text/checklist/media input area and actions embedded in routine views. |
| [`lib/features/traces/presentation/trace_media_row.dart`](lib/features/traces/presentation/trace_media_row.dart) | Inline display and opening of trace attachments. |

##### `presentation/screens/`

| File | Purpose |
| --- | --- |
| [`lib/features/traces/presentation/screens/checklist_screen.dart`](lib/features/traces/presentation/screens/checklist_screen.dart) | Checklist editing screen. |
| [`lib/features/traces/presentation/screens/geo_picker.dart`](lib/features/traces/presentation/screens/geo_picker.dart) | Map-based location selection and geo attachment creation. |
| [`lib/features/traces/presentation/screens/media_viewer.dart`](lib/features/traces/presentation/screens/media_viewer.dart) | Viewing or playing trace media. |
| [`lib/features/traces/presentation/screens/windows_camera_capture.dart`](lib/features/traces/presentation/screens/windows_camera_capture.dart) | Windows-specific camera capture UI/adapter. |

##### `presentation/services/`

| File | Purpose |
| --- | --- |
| [`lib/features/traces/presentation/services/audio_dialog.dart`](lib/features/traces/presentation/services/audio_dialog.dart) | Audio recording controls used by the media picker. |
| [`lib/features/traces/presentation/services/media_picker.dart`](lib/features/traces/presentation/services/media_picker.dart) | Presents media choices and attaches selected/captured content to a trace. |

## `shared/`

### `shared/application/`

| File | Purpose |
| --- | --- |
| [`lib/shared/application/app_actions.dart`](lib/shared/application/app_actions.dart) | Cross-feature app actions exposed to screens, such as opening/exporting routines and refreshing state. |
| [`lib/shared/application/downloads.dart`](lib/shared/application/downloads.dart) | Saves generated files/text to the platform's downloads location. |
| [`lib/shared/application/format.dart`](lib/shared/application/format.dart) | Shared formatting types/helpers used by presentation code. |
| [`lib/shared/application/haptics.dart`](lib/shared/application/haptics.dart) | Triggers the configured haptic feedback intensity through Flutter platform APIs. |
| [`lib/shared/application/navigation_provider.dart`](lib/shared/application/navigation_provider.dart) | Holds the selected root tab. |
| [`lib/shared/application/provider_read.dart`](lib/shared/application/provider_read.dart) | Small helper for reading providers from a build context. |

### `shared/presentation/`

| File | Purpose |
| --- | --- |
| [`lib/shared/presentation/app_layout.dart`](lib/shared/presentation/app_layout.dart) | Shared layout constraints and app-level screen sizing. |
| [`lib/shared/presentation/bort_metrics.dart`](lib/shared/presentation/bort_metrics.dart) | Scaled UI metrics, text roles, and style sizing derived from Bort settings. |
| [`lib/shared/presentation/control_row.dart`](lib/shared/presentation/control_row.dart) | Layout wrapper for rows of pult controls. |
| [`lib/shared/presentation/frame.dart`](lib/shared/presentation/frame.dart) | Shared frame/style definitions. |
| [`lib/shared/presentation/help_label.dart`](lib/shared/presentation/help_label.dart) | Help/information label presentation. |
| [`lib/shared/presentation/stub_tab.dart`](lib/shared/presentation/stub_tab.dart) | Placeholder tab widget for incomplete/unused tab surfaces. |

#### `shared/presentation/pults/`

| File | Purpose |
| --- | --- |
| [`lib/shared/presentation/pults/pulse.dart`](lib/shared/presentation/pults/pulse.dart) | Visual pulse/feedback effect for pult interactions. |
| [`lib/shared/presentation/pults/pult_core.dart`](lib/shared/presentation/pults/pult_core.dart) | Pult model, state/scope, and base control widget/behavior. |
| [`lib/shared/presentation/pults/pult_sheet.dart`](lib/shared/presentation/pults/pult_sheet.dart) | Sheet presentation for pult action groups. |
| [`lib/shared/presentation/pults/pult_tick.dart`](lib/shared/presentation/pults/pult_tick.dart) | Compact pult control for tick/timer actions. |
| [`lib/shared/presentation/pults/root_pult.dart`](lib/shared/presentation/pults/root_pult.dart) | Root navigation pult and tab-item model. |

#### `shared/presentation/widgets/`

| File | Purpose |
| --- | --- |
| [`lib/shared/presentation/widgets/block.dart`](lib/shared/presentation/widgets/block.dart) | Collapsible section/block used by feature screens. |
| [`lib/shared/presentation/widgets/bort_field.dart`](lib/shared/presentation/widgets/bort_field.dart) | Styled editable/read-only text field following Bort metrics. |
| [`lib/shared/presentation/widgets/confirm_dialog.dart`](lib/shared/presentation/widgets/confirm_dialog.dart) | Shared confirmation dialog helper. |
| [`lib/shared/presentation/widgets/dialog_frame.dart`](lib/shared/presentation/widgets/dialog_frame.dart) | Shared dialog frame, title, and fixed-list viewport. |
| [`lib/shared/presentation/widgets/link_text.dart`](lib/shared/presentation/widgets/link_text.dart) | Styled link text component. |
| [`lib/shared/presentation/widgets/notice_dialog.dart`](lib/shared/presentation/widgets/notice_dialog.dart) | Shared informational notice dialog helper. |
| [`lib/shared/presentation/widgets/progress_dialog.dart`](lib/shared/presentation/widgets/progress_dialog.dart) | Progress dialog and progress token/state. |
| [`lib/shared/presentation/widgets/screen_header.dart`](lib/shared/presentation/widgets/screen_header.dart) | Reusable screen header widget. |
| [`lib/shared/presentation/widgets/wheel_picker.dart`](lib/shared/presentation/widgets/wheel_picker.dart) | Reusable wheel-based picker, including duration/date-time selection columns. |

## `tools/`

| File | Purpose |
| --- | --- |
| [`tools/argen.dart`](tools/argen.dart) | Pipeline runner for the argen regression fixture: captures defects, exports a DLO document or a full ZIP, isolates defects, and runs compaction repeatedly with idempotency checks. |
| [`tools/argen_smoker.dart`](tools/argen_smoker.dart) | Argen smoke harness: session-based deterministic test-journal generation plus a two-pass (clean/dirty) pipeline check. Run with `flutter test tools/argen_smoker.dart` and `ARGEN_SEED`/`ARGEN_K`/`ARGEN_COMPACTIONS` parameters. |

## Where to start

- For app startup and top-level navigation, start at
  [`lib/main.dart`](lib/main.dart).
- For a domain rule, start in that feature's `domain/`, then follow its layer
  and tests.
- For persistence, follow the feature's repository port from
  `application/` to its `data/` implementation.
- For a user journey, use [`UI_FLOWS.md`](UI_FLOWS.md), then open the linked
  presentation screen.
- For overall boundaries and journal/data flow, use
  [`ARCHITECTURE.md`](ARCHITECTURE.md).
- To generate a test journal for manual validation, run
  [`tools/argen_smoker.dart`](tools/argen_smoker.dart); see its header for
  parameters.