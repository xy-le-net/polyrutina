# Карта исходников `lib/`

Инвентаризация проверена: 2026-12-02. В этом справочнике описано назначение
текущих файлов в `lib/`; это средство навигации, а не замена чтению
реализации и тестов. При добавлении, удалении или перемещении исходников
обновляйте соответствующий раздел.

## Краткий обзор

| Путь | Назначение |
| --- | --- |
| [`lib/main.dart`](lib/main.dart) | Компоновка приложения, запуск, корневая навигация и действия, связанные с платформой. |
| [`lib/core/`](lib/core) | Инфраструктура для разных функций: журнал/база данных, общие провайдеры, тикер, локализация и уведомления. |
| [`lib/features/`](lib/features) | Возможности приложения, организованные по функциям и слоям. |
| [`lib/shared/`](lib/shared) | Общие вспомогательные средства и элементы интерфейса, не принадлежащие одной функции. |
| [`lib/.gitignore`](lib/.gitignore) | Правила исключения файлов, создаваемых в `lib/`. |

В большинстве каталогов функций используются `domain/` для моделей и правил,
`application/` для операций/состояния/интерфейсов функции, `data/` для
адаптеров хранения или интеграции, `presentation/` для экранов и виджетов.
Функция может не иметь ненужных ей слоёв; например, `days` сейчас содержит
только представление, читающее состояние прикладных слоёв других функций.

## Точка входа приложения

| Файл | Назначение |
| --- | --- |
| [`lib/main.dart`](lib/main.dart) | Запускает Flutter и Riverpod, инициализирует основные и функциональные слои, обрабатывает три корневые вкладки, открывает карточки рутин и координирует уведомления и входящие архивы. |

## `core/`

### `core/application/`

| Файл | Назначение |
| --- | --- |
| [`lib/core/application/notification_service.dart`](lib/core/application/notification_service.dart) | Инициализация платформенных уведомлений, планирование и доступ к действиям/данным уведомления. |
| [`lib/core/application/providers.dart`](lib/core/application/providers.dart) | Общие провайдеры базы данных, репозитория/слоя журнала и тикера. |
| [`lib/core/application/ticker.dart`](lib/core/application/ticker.dart) | Общий источник периодических тиков для интерфейса и рабочего состояния, зависящих от времени. |

### `core/data/`

| Файл | Назначение |
| --- | --- |
| [`lib/core/data/atomic_json.dart`](lib/core/data/atomic_json.dart) | Атомарная запись JSON, предотвращающая появление частично записанных снимков. |
| [`lib/core/data/database.dart`](lib/core/data/database.dart) | Схема Drift и настройка базы данных SQLite для журнала. |
| [`lib/core/data/database.g.dart`](lib/core/data/database.g.dart) | Сгенерированный код Drift для базы данных; пересоздавайте из `database.dart`, не редактируйте вручную. |
| [`lib/core/data/installation_identity_store.dart`](lib/core/data/installation_identity_store.dart) | Платформенный канал к защищённому хранению UUID origin журнала на Android и Windows. |
| [`lib/core/data/journal_layer.dart`](lib/core/data/journal_layer.dart) | Добавляет записи журнала, передаёт их зарегистрированным проекциям, координирует курсоры и обработку в транзакциях. |
| [`lib/core/data/journal_repository.dart`](lib/core/data/journal_repository.dart) | Интерфейс хранения и адаптер Drift; инициализирует origin и атомарно выделяет seq при вставке. |
| [`lib/core/data/json_io.dart`](lib/core/data/json_io.dart) | Общие помощники чтения/записи JSON-файлов для локального хранения. |

### `core/domain/`

| Файл | Назначение |
| --- | --- |
| [`lib/core/domain/journal_entry.dart`](lib/core/domain/journal_entry.dart) | Типизированное представление строки журнала и её идентичности `origin_key.seq`. |
| [`lib/core/domain/journal_types.dart`](lib/core/domain/journal_types.dart) | Стабильные идентификаторы типов событий журнала и флаги записи. |

### `core/localization/`

| Файл | Назначение |
| --- | --- |
| [`lib/core/localization/i18n.dart`](lib/core/localization/i18n.dart) | Загружает словари и возвращает локализованные строки. |
| [`lib/core/localization/providers.dart`](lib/core/localization/providers.dart) | Состояние Riverpod для текущего загруженного словаря локализации. |

## `features/`

### `features/days/`

| Файл | Назначение |
| --- | --- |
| [`lib/features/days/presentation/days_tab.dart`](lib/features/days/presentation/days_tab.dart) | Вкладка календаря: навигация по месяцам, отметки дат/состояния рутин и открытие рутин выбранного дня. |

Календарь использует состояние рутин и настроек; отдельного репозитория
данных календаря нет.

### `features/export_import/`

#### `application/`

| Файл | Назначение |
| --- | --- |
| [`lib/features/export_import/application/export_context.dart`](lib/features/export_import/application/export_context.dart) | Объединяет интерфейсы доступа к функциям, необходимые для импорта/экспорта архивов. |
| [`lib/features/export_import/application/import_archive_reader.dart`](lib/features/export_import/application/import_archive_reader.dart) | Интерфейс и модель записи для чтения файлов из архива импорта. |
| [`lib/features/export_import/application/import_media_repository.dart`](lib/features/export_import/application/import_media_repository.dart) | Интерфейс хранения медиафайлов, извлечённых при импорте. |
| [`lib/features/export_import/application/import_service.dart`](lib/features/export_import/application/import_service.dart) | Разбирает данные архива, сопоставляет импортируемые объекты, применяет изменения журнала и обрабатывает медиа/откат. |
| [`lib/features/export_import/application/journal_compactor.dart`](lib/features/export_import/application/journal_compactor.dart) | Перестраивает компактное состояние журнала по текущим проекциям функций. |
| [`lib/features/export_import/application/providers.dart`](lib/features/export_import/application/providers.dart) | Провайдеры интерфейсов/сервиса импорта и очереди входящих путей архивов. |
| [`lib/features/export_import/application/report_json.dart`](lib/features/export_import/application/report_json.dart) | Преобразует поля, рутины, следы и временные ряды в версионированный манифест экспорта. |

#### `data/`

| Файл | Назначение |
| --- | --- |
| [`lib/features/export_import/data/local_import_media_repository.dart`](lib/features/export_import/data/local_import_media_repository.dart) | Сохраняет извлечённые медиафайлы в управляемое приложением локальное хранилище. |
| [`lib/features/export_import/data/zip_import_archive_reader.dart`](lib/features/export_import/data/zip_import_archive_reader.dart) | Читает записи ZIP и предоставляет их через интерфейс чтения архива. |

#### `domain/`

| Файл | Назначение |
| --- | --- |
| [`lib/features/export_import/domain/import_manifest.dart`](lib/features/export_import/domain/import_manifest.dart) | Разбирает и проверяет версионированные данные манифеста рутин и временных рядов. |

#### `presentation/`

| Файл | Назначение |
| --- | --- |
| [`lib/features/export_import/presentation/report.dart`](lib/features/export_import/presentation/report.dart) | Формирует архив/отчёт и показывает результат экспорта и действия с ним. |
| [`lib/features/export_import/presentation/incoming_archive_handler.dart`](lib/features/export_import/presentation/incoming_archive_handler.dart) | Обрабатывает входящие пути архивов на уровне приложения, подтверждает приём и запускает общий импорт независимо от сворачиваемого раздела данных Рубки. |
| [`lib/features/export_import/presentation/rubka_data.dart`](lib/features/export_import/presentation/rubka_data.dart) | Управление данными Рубки: ручной импорт/экспорт, компакция, просмотр локального хранилища и медиа. |
| [`lib/features/export_import/presentation/rubka_tab.dart`](lib/features/export_import/presentation/rubka_tab.dart) | Объединяет разделы настроек и данных Рубки в корневую вкладку. |

### `features/fields/`

#### `application/`

| Файл | Назначение |
| --- | --- |
| [`lib/features/fields/application/field_access.dart`](lib/features/fields/application/field_access.dart) | Интерфейс состояния и операций с полями для потребителей. |
| [`lib/features/fields/application/field_layer.dart`](lib/features/fields/application/field_layer.dart) | Загружает граф полей, применяет события журнала, управляет активным полем и изменениями графа. |
| [`lib/features/fields/application/field_repository.dart`](lib/features/fields/application/field_repository.dart) | Модель снимка/кэша полей и интерфейс хранения. |
| [`lib/features/fields/application/providers.dart`](lib/features/fields/application/providers.dart) | Провайдеры хранения полей и слоя полей. |

#### `data/`

| Файл | Назначение |
| --- | --- |
| [`lib/features/fields/data/json_field_repository.dart`](lib/features/fields/data/json_field_repository.dart) | Читает и записывает локальный JSON-снимок полей. |

#### `domain/`

| Файл | Назначение |
| --- | --- |
| [`lib/features/fields/domain/field_node.dart`](lib/features/fields/domain/field_node.dart) | Модель узла поля, включая ID родителей и потомков. |
| [`lib/features/fields/domain/field_tree.dart`](lib/features/fields/domain/field_tree.dart) | Операции со связями DAG и проверки циклов/согласованности. |

### `features/routines/`

#### `application/`

| Файл | Назначение |
| --- | --- |
| [`lib/features/routines/application/notification_manager.dart`](lib/features/routines/application/notification_manager.dart) | Согласует и планирует уведомления о напоминаниях и просроченных рутинах. |
| [`lib/features/routines/application/providers.dart`](lib/features/routines/application/providers.dart) | Провайдеры хранения рутин и слоя рутин. |
| [`lib/features/routines/application/routine_access.dart`](lib/features/routines/application/routine_access.dart) | Интерфейс состояния и операций с рутинами для потребителей. |
| [`lib/features/routines/application/routine_commands.dart`](lib/features/routines/application/routine_commands.dart) | Координирует команды таймеров и связанные с ними изменения журнала/настроек. |
| [`lib/features/routines/application/routine_dependencies.dart`](lib/features/routines/application/routine_dependencies.dart) | Типизированные обратные вызовы/интерфейсы для контекста полей, их названий и копирования следов. |
| [`lib/features/routines/application/routine_layer.dart`](lib/features/routines/application/routine_layer.dart) | Проекция рутин, применение событий журнала, операции с рутинами и индексы списка. |
| [`lib/features/routines/application/routine_repository.dart`](lib/features/routines/application/routine_repository.dart) | Модель снимка/кэша рутин и интерфейс хранения. |

#### `data/`

| Файл | Назначение |
| --- | --- |
| [`lib/features/routines/data/json_routine_repository.dart`](lib/features/routines/data/json_routine_repository.dart) | Читает и записывает локальный JSON-снимок рутин. |

#### `domain/`

| Файл | Назначение |
| --- | --- |
| [`lib/features/routines/domain/routine.dart`](lib/features/routines/domain/routine.dart) | Модели рутин и блоков таймера, переходы таймеров, правила расписания и завершения. |

#### `presentation/`

| Файл | Назначение |
| --- | --- |
| [`lib/features/routines/presentation/routines_tab.dart`](lib/features/routines/presentation/routines_tab.dart) | Список рутин по полям, управление деревом, режим выполняющихся рутин и действия создания/открытия. |
| [`lib/features/routines/presentation/routine_block_view.dart`](lib/features/routines/presentation/routine_block_view.dart) | Представление одного блока рутины, его таймера, ввода следов и элементов управления. |
| [`lib/features/routines/presentation/routine_card.dart`](lib/features/routines/presentation/routine_card.dart) | Карточка рутины: название, связи с полями, блоки, расписание, сводка и действия. |
| [`lib/features/routines/presentation/routine_flags.dart`](lib/features/routines/presentation/routine_flags.dart) | Интерфейс отображения и изменения флагов рутины. |
| [`lib/features/routines/presentation/routine_plate.dart`](lib/features/routines/presentation/routine_plate.dart) | Компактная строка/плашка рутины в списках и представлениях выбора. |
| [`lib/features/routines/presentation/timer_text.dart`](lib/features/routines/presentation/timer_text.dart) | Форматирует и отображает значение таймера в интерфейсе рутин. |

### `features/settings/`

#### `application/`

| Файл | Назначение |
| --- | --- |
| [`lib/features/settings/application/operational_access.dart`](lib/features/settings/application/operational_access.dart) | Интерфейс настроек, состояния смены и рабочих параметров. |
| [`lib/features/settings/application/operational_layer.dart`](lib/features/settings/application/operational_layer.dart) | Рабочие настройки/состояние, включая тему, параметры интерфейса и таймер смены. |
| [`lib/features/settings/application/providers.dart`](lib/features/settings/application/providers.dart) | Провайдер рабочего слоя. |

#### `data/`

| Файл | Назначение |
| --- | --- |
| [`lib/features/settings/data/bort_file.dart`](lib/features/settings/data/bort_file.dart) | Сохраняет в JSON рабочие настройки и связанное состояние Борты. |
| [`lib/features/settings/data/drafts_store.dart`](lib/features/settings/data/drafts_store.dart) | Сохраняет незаконченные текстовые черновики отдельно от записей журнала. |
| [`lib/features/settings/data/install_store.dart`](lib/features/settings/data/install_store.dart) | Хранит идентификатор установки и данные первого запуска для ключей источника архивов. |
| [`lib/features/settings/data/json_time_series_repository.dart`](lib/features/settings/data/json_time_series_repository.dart) | JSON-адаптер хранения итогов временных рядов. |
| [`lib/features/settings/data/theme_store.dart`](lib/features/settings/data/theme_store.dart) | Загружает и сохраняет настройки темы. |

#### `domain/`

| Файл | Назначение |
| --- | --- |
| [`lib/features/settings/domain/bort_time.dart`](lib/features/settings/domain/bort_time.dart) | Рабочие границы времени и расчёт дней. |
| [`lib/features/settings/domain/field_shift_state.dart`](lib/features/settings/domain/field_shift_state.dart) | Состояние смены, связанной с полем. |
| [`lib/features/settings/domain/shift_accounting.dart`](lib/features/settings/domain/shift_accounting.dart) | Чистые расчёты прошедших секунд смены и итогов за день. |
| [`lib/features/settings/domain/time_series.dart`](lib/features/settings/domain/time_series.dart) | Модель временных рядов/итогов по месяцам и операции агрегации. |
| [`lib/features/settings/domain/time_series_repository.dart`](lib/features/settings/domain/time_series_repository.dart) | Интерфейс хранения данных временных рядов. |

#### `presentation/`

| Файл | Назначение |
| --- | --- |
| [`lib/features/settings/presentation/action_dialog.dart`](lib/features/settings/presentation/action_dialog.dart) | Показывает и изменяет действия/данные истории рабочего времени. |
| [`lib/features/settings/presentation/rubka_appearance.dart`](lib/features/settings/presentation/rubka_appearance.dart) | Настройки темы и масштаба. |
| [`lib/features/settings/presentation/rubka_columns.dart`](lib/features/settings/presentation/rubka_columns.dart) | Общие помощники компоновки колонок и разделов настроек Рубки. |
| [`lib/features/settings/presentation/rubka_control.dart`](lib/features/settings/presentation/rubka_control.dart) | Настройки таймеров, смен и другого рабочего поведения. |
| [`lib/features/settings/presentation/rubka_interface.dart`](lib/features/settings/presentation/rubka_interface.dart) | Настройки языка, интерфейса и компоновки. |
| [`lib/features/settings/presentation/rubka_permissions.dart`](lib/features/settings/presentation/rubka_permissions.dart) | Состояние разрешений и элементы управления ими. |
| [`lib/features/settings/presentation/shift_row.dart`](lib/features/settings/presentation/shift_row.dart) | Строка таймера смены и элементы управления запуском/остановкой/временем. |

### `features/traces/`

#### `application/`

| Файл | Назначение |
| --- | --- |
| [`lib/features/traces/application/providers.dart`](lib/features/traces/application/providers.dart) | Провайдеры состояния/хранения следов и доступа к геолокации. |
| [`lib/features/traces/application/trace_access.dart`](lib/features/traces/application/trace_access.dart) | Интерфейс состояния и операций со следами для потребителей. |
| [`lib/features/traces/application/trace_layer.dart`](lib/features/traces/application/trace_layer.dart) | Проекция следов, обновления из журнала, изменение следов/пунктов и связи с объектами/полями. |
| [`lib/features/traces/application/trace_repository.dart`](lib/features/traces/application/trace_repository.dart) | Модель снимка/кэша следов и интерфейс хранения. |

#### `data/`

| Файл | Назначение |
| --- | --- |
| [`lib/features/traces/data/geo_repository.dart`](lib/features/traces/data/geo_repository.dart) | Интерфейс доступа к геолокации и реализация на платформенных сервисах. |
| [`lib/features/traces/data/json_trace_repository.dart`](lib/features/traces/data/json_trace_repository.dart) | Читает и записывает локальный JSON-снимок следов. |

#### `domain/`

| Файл | Назначение |
| --- | --- |
| [`lib/features/traces/domain/geo_location.dart`](lib/features/traces/domain/geo_location.dart) | Модели значений координат и адреса. |
| [`lib/features/traces/domain/trace.dart`](lib/features/traces/domain/trace.dart) | Модели следов, пунктов контрольного списка, метаданных медиа и идентификаторы типов. |

#### `presentation/`

| Файл | Назначение |
| --- | --- |
| [`lib/features/traces/presentation/trace_field.dart`](lib/features/traces/presentation/trace_field.dart) | Область ввода текста/списка/медиа и действий, встроенная в представления рутин. |
| [`lib/features/traces/presentation/trace_media_row.dart`](lib/features/traces/presentation/trace_media_row.dart) | Встроенное отображение и открытие вложений следа. |

##### `presentation/screens/`

| Файл | Назначение |
| --- | --- |
| [`lib/features/traces/presentation/screens/checklist_screen.dart`](lib/features/traces/presentation/screens/checklist_screen.dart) | Экран редактирования контрольного списка. |
| [`lib/features/traces/presentation/screens/geo_picker.dart`](lib/features/traces/presentation/screens/geo_picker.dart) | Выбор места на карте и создание геовложения. |
| [`lib/features/traces/presentation/screens/media_viewer.dart`](lib/features/traces/presentation/screens/media_viewer.dart) | Просмотр или воспроизведение медиа следа. |
| [`lib/features/traces/presentation/screens/windows_camera_capture.dart`](lib/features/traces/presentation/screens/windows_camera_capture.dart) | Интерфейс/адаптер съёмки камерой на Windows. |

##### `presentation/services/`

| Файл | Назначение |
| --- | --- |
| [`lib/features/traces/presentation/services/audio_dialog.dart`](lib/features/traces/presentation/services/audio_dialog.dart) | Управление записью аудио, используемое средством выбора медиа. |
| [`lib/features/traces/presentation/services/media_picker.dart`](lib/features/traces/presentation/services/media_picker.dart) | Показывает выбор медиа и прикрепляет выбранное/снятое содержимое к следу. |

## `shared/`

### `shared/application/`

| Файл | Назначение |
| --- | --- |
| [`lib/shared/application/app_actions.dart`](lib/shared/application/app_actions.dart) | Общие действия приложения для экранов, например открытие/экспорт рутин и обновление состояния. |
| [`lib/shared/application/downloads.dart`](lib/shared/application/downloads.dart) | Сохраняет созданные файлы/текст в системную папку загрузок. |
| [`lib/shared/application/format.dart`](lib/shared/application/format.dart) | Общие помощники форматирования для кода представления. |
| [`lib/shared/application/haptics.dart`](lib/shared/application/haptics.dart) | Вызывает выбранную интенсивность виброотклика через платформенные API Flutter. |
| [`lib/shared/application/navigation_provider.dart`](lib/shared/application/navigation_provider.dart) | Хранит выбранную корневую вкладку. |
| [`lib/shared/application/provider_read.dart`](lib/shared/application/provider_read.dart) | Вспомогательный способ чтения провайдера из контекста сборки. |

### `shared/presentation/`

| Файл | Назначение |
| --- | --- |
| [`lib/shared/presentation/app_layout.dart`](lib/shared/presentation/app_layout.dart) | Общие ограничения компоновки и размеры экранов приложения. |
| [`lib/shared/presentation/bort_metrics.dart`](lib/shared/presentation/bort_metrics.dart) | Масштабированные метрики интерфейса, роли текста и размеры стилей на основе настроек Борты. |
| [`lib/shared/presentation/control_row.dart`](lib/shared/presentation/control_row.dart) | Обёртка компоновки для рядов элементов управления-пультов. |
| [`lib/shared/presentation/frame.dart`](lib/shared/presentation/frame.dart) | Общие настройки рамок и стилей. |
| [`lib/shared/presentation/help_label.dart`](lib/shared/presentation/help_label.dart) | Представление справочных/информационных подписей. |
| [`lib/shared/presentation/stub_tab.dart`](lib/shared/presentation/stub_tab.dart) | Заглушка вкладки для незавершённых или неиспользуемых экранов. |

#### `shared/presentation/pults/`

| Файл | Назначение |
| --- | --- |
| [`lib/shared/presentation/pults/pulse.dart`](lib/shared/presentation/pults/pulse.dart) | Визуальный импульс/отклик при взаимодействии с пультом. |
| [`lib/shared/presentation/pults/pult_core.dart`](lib/shared/presentation/pults/pult_core.dart) | Модель пульта, состояние/область и базовый виджет/поведение элемента управления. |
| [`lib/shared/presentation/pults/pult_sheet.dart`](lib/shared/presentation/pults/pult_sheet.dart) | Представление групп действий пульта в листе. |
| [`lib/shared/presentation/pults/pult_tick.dart`](lib/shared/presentation/pults/pult_tick.dart) | Компактный элемент управления для тиков/таймеров. |
| [`lib/shared/presentation/pults/root_pult.dart`](lib/shared/presentation/pults/root_pult.dart) | Корневой навигационный пульт и модель элементов вкладок. |

#### `shared/presentation/widgets/`

| Файл | Назначение |
| --- | --- |
| [`lib/shared/presentation/widgets/block.dart`](lib/shared/presentation/widgets/block.dart) | Сворачиваемый раздел/блок для экранов функций. |
| [`lib/shared/presentation/widgets/bort_field.dart`](lib/shared/presentation/widgets/bort_field.dart) | Стилизованное поле ввода/чтения с метриками Борты. |
| [`lib/shared/presentation/widgets/confirm_dialog.dart`](lib/shared/presentation/widgets/confirm_dialog.dart) | Общий помощник диалога подтверждения. |
| [`lib/shared/presentation/widgets/dialog_frame.dart`](lib/shared/presentation/widgets/dialog_frame.dart) | Общая рамка диалога, заголовок и область фиксированного списка. |
| [`lib/shared/presentation/widgets/link_text.dart`](lib/shared/presentation/widgets/link_text.dart) | Стилизованный текст ссылки. |
| [`lib/shared/presentation/widgets/notice_dialog.dart`](lib/shared/presentation/widgets/notice_dialog.dart) | Общий помощник информационного диалога. |
| [`lib/shared/presentation/widgets/progress_dialog.dart`](lib/shared/presentation/widgets/progress_dialog.dart) | Диалог выполнения и токен/состояние прогресса. |
| [`lib/shared/presentation/widgets/screen_header.dart`](lib/shared/presentation/widgets/screen_header.dart) | Повторно используемый заголовок экрана. |
| [`lib/shared/presentation/widgets/wheel_picker.dart`](lib/shared/presentation/widgets/wheel_picker.dart) | Универсальный колёсный выбор, включая столбцы длительности и даты/времени. |

## С чего начать

- Для запуска приложения и верхнеуровневой навигации начните с
  [`lib/main.dart`](lib/main.dart).
- Для доменного правила начните с `domain/` соответствующей функции, затем
  изучите её слой и тесты.
- Для хранения проследите интерфейс репозитория из `application/` до его
  реализации в `data/`.
- Для пользовательского сценария откройте
  [`UI_FLOWS_ru.md`](UI_FLOWS_ru.md), затем перейдите к указанному экрану.
- Для общих границ архитектуры и потока данных журнала используйте
  [`ARCHITECTURE_ru.md`](ARCHITECTURE_ru.md).
