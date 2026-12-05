опись рассмотрена: 2026-12-05. сей путеводитель описывает назначение нынешних файлов под `lib/`; он есть пособие для навигации, а не замена чтению осуществления и испытаний. при добавлении, удалении либо перемещении исходных файлов соответственный раздел подлежит обновлению.

**общий обзор.**

- `lib/main.dart` — устроение приложения, начальное устроение, корневая навигация и обращённые к платформе действия приложения.
- `lib/core/` — инфраструктура, общая для функций: журнал и база данных, общие провайдеры, тикер, локализация и оповещения.
- `lib/features/` — возможности изделия, устроенные по функциям и слоям.
- `lib/shared/` — многократно используемые пособия и средства интерфейса, не принадлежащие одной функции.
- `tools/` — точки входа на Dart, назначенные единственно разработчику; с приложением не поставляются.
- `lib/.gitignore` — правила исключения для файлов, созидаемых под `lib/`.

большинство каталогов функций пользуются `domain/` для моделей и правил, `application/` для операций, состояния и портов функции, `data/` для осуществлений сохранения либо сопряжения, `presentation/` для экранов и виджетов. функция может опускать слои, коих не требует; например, `days` ныне имеет код представления, читающий прикладное состояние иных функций.

**точка входа приложения.**

- `lib/main.dart` — запускает Flutter и Riverpod, совершает начальное устроение ядра и слоёв функций, ведёт три корневые закладки, направляет в карточки рутин и согласует оповещения и поступающие архивы.

**`core/`.**

**`core/application/`.**

- `lib/core/application/notification_service.dart` — начальное устроение платформенных оповещений, расписание и доступ к действиям и полезной нагрузке оповещений.
- `lib/core/application/providers.dart` — общеприкладные провайдеры базы данных, хранилища и слоя журнала, а также тикера.
- `lib/core/application/ticker.dart` — общий периодический источник такта для зависимого от времени интерфейса и операционного состояния.

**`core/data/`.**

- `lib/core/data/atomic_json.dart` — пишет JSON посредством атомарной замены, дабы снимки не оставались написанными вполовину.
- `lib/core/data/database.dart` — схема Drift и устроение базы для журнала SQLite.
- `lib/core/data/database.g.dart` — порождённый код базы Drift; порождается из `database.dart`, рукою не правится.
- `lib/core/data/installation_identity_store.dart` — платформенный канал-порт для защищённого хранения UUID происхождения журнала на Android и Windows.
- `lib/core/data/journal_layer.dart` — дописывает записи журнала, рассылает их зарегистрированным проекциям и согласует курсоры и перекачку во время транзакций.
- `lib/core/data/journal_repository.dart` — интерфейс сохранения журнала и адаптер Drift; совершает начальное устроение идентичности происхождения и назначает значения последовательности атомарно со вставками.
- `lib/core/data/json_io.dart` — общие пособия чтения и записи файлов JSON, употребляемые местным сохранением.

**`core/domain/`.**

- `lib/core/domain/journal_entry.dart` — типизированное представление строки журнала в памяти и её идентичности `origin_key.seq`.
- `lib/core/domain/journal_types.dart` — устойчивые определители типов событий журнала и флаги записей.

**`core/localization/`.**

- `lib/core/localization/i18n.dart` — загружает словари и разрешает локализованные строки.
- `lib/core/localization/providers.dart` — состояние Riverpod для ныне загруженного словаря локализации.

**`features/`.**

**`features/days/`.**

- `lib/features/days/presentation/days_tab.dart` — закладка календаря: переход по месяцам, отметки дат и состояний рутин и отверзание рутин, сопряжённых с днём.

календарь потребляет состояние рутин и операционное состояние; отдельного хранилища календарных данных он не определяет.

**`features/export_import/`.**

**`application/`.**

- `lib/features/export_import/application/dlo_archive.dart` — сериализует неразрешённые отказы проекций и конфликты импорта в один документ JSON.
- `lib/features/export_import/application/export_context.dart` — связывает порты доступа к функциям, потребные выгрузке и ввозу архивов.
- `lib/features/export_import/application/import_archive_reader.dart` — порт и модель записи для чтения файлов из ввозимого архива.
- `lib/features/export_import/application/import_media_repository.dart` — порт для сохранения медиа, извлечённого при ввозе.
- `lib/features/export_import/application/import_service.dart` — разбирает данные архива, отображает ввозимые объекты, применяет изменения журнала и ведёт ввозимое медиа и откат.
- `lib/features/export_import/application/journal_archive_format.dart` — определяет версионированный манифест ZIP полной истории и неизменные записи событий.
- `lib/features/export_import/application/journal_compactor.dart` — воссоздаёт уплотнённое состояние журнала по нынешним проекциям функций.
- `lib/features/export_import/application/providers.dart` — провайдеры портов и службы ввоза архивов и очереди поступающих путей архивов.
- `lib/features/export_import/application/report_json.dart` — преобразует поля, рутины, следы и временные ряды в версионированный манифест выгрузки.

**`data/`.**

- `lib/features/export_import/data/local_import_media_repository.dart` — сохраняет извлечённое при ввозе медиа в местное хранилище, управляемое приложением.
- `lib/features/export_import/data/zip_import_archive_reader.dart` — читает записи ZIP и являет их чрез порт чтения архива.

**`domain/`.**

- `lib/features/export_import/domain/import_manifest.dart` — разбирает и проверяет версионированные данные манифеста рутин и временных рядов.

**`presentation/`.**

- `lib/features/export_import/presentation/dlo_report.dart` — созидает и передаёт выгрузку JSON DLO и конфликтов; вызывается из панели данных Rubka.
- `lib/features/export_import/presentation/import_conflict_dialog.dart` — являет один конфликт импорта и возвращает избранное разрешение.
- `lib/features/export_import/presentation/report.dart` — созидает вывод архива и отчёта и являет результаты и действия выгрузки.
- `lib/features/export_import/presentation/incoming_archive_handler.dart` — потребляет поступающие пути архивов в корне приложения, подтверждает принятие и ведёт общий поток ввоза независимо от сворачиваемого раздела данных Rubka.
- `lib/features/export_import/presentation/rubka_data.dart` — средства данных Rubka: ручной ввоз и выгруз, уплотнение, выгрузка DLO и виды местного хранилища и медиа.
- `lib/features/export_import/presentation/rubka_tab.dart` — слагает разделы настроек и данных Rubka в корневую закладку.

**`features/fields/`.**

**`application/`.**

- `lib/features/fields/application/field_access.dart` — обращённый к потребителю интерфейс состояния и операций полей.
- `lib/features/fields/application/field_layer.dart` — загружает граф полей, применяет события журнала, ведёт действующее поле и изменения графа.
- `lib/features/fields/application/field_repository.dart` — модель снимка и кэша полей и интерфейс сохранения.
- `lib/features/fields/application/providers.dart` — провайдеры сохранения полей и слоя полей.

**`data/`.**

- `lib/features/fields/data/json_field_repository.dart` — читает и пишет местный снимок полей JSON.

**`domain/`.**

- `lib/features/fields/domain/field_node.dart` — модель узла поля, включая идентификаторы его родителей и детей.
- `lib/features/fields/domain/field_tree.dart` — операции связей в DAG и проверки циклов и согласованности.

**`features/routines/`.**

**`application/`.**

- `lib/features/routines/application/notification_manager.dart` — согласует и назначает напоминания и оповещения о просрочке рутин.
- `lib/features/routines/application/providers.dart` — провайдеры сохранения рутин и слоя рутин.
- `lib/features/routines/application/routine_access.dart` — обращённый к потребителю интерфейс состояния и операций рутин.
- `lib/features/routines/application/routine_commands.dart` — согласует команды таймера и их побочные действия в журнале и операционном состоянии.
- `lib/features/routines/application/routine_dependencies.dart` — типизированные обратные вызовы и порты для контекста полей, меток полей и копирования следов.
- `lib/features/routines/application/routine_layer.dart` — проекция рутин, применение событий журнала, операции рутин и индексы списков.
- `lib/features/routines/application/routine_repository.dart` — модель снимка и кэша рутин и интерфейс сохранения.

**`data/`.**

- `lib/features/routines/data/json_routine_repository.dart` — читает и пишет местный снимок рутин JSON.

**`domain/`.**

- `lib/features/routines/domain/routine.dart` — модели рутины и блоков таймера, переходы таймера, расписание и правила завершения.

**`presentation/`.**

- `lib/features/routines/presentation/routines_tab.dart` — список рутин, ориентированный на поля, средства дерева, режим только текущих и действия создания и отверзания.
- `lib/features/routines/presentation/routine_block_view.dart` — представление одного блока рутины, его таймера, вводов следов и средств управления.
- `lib/features/routines/presentation/routine_card.dart` — экран подробностей рутины: имя, связи с полями, блоки, расписание, сводка и действия.
- `lib/features/routines/presentation/routine_flags.dart` — интерфейс показа и изменения флагов рутины.
- `lib/features/routines/presentation/routine_plate.dart` — компактная строка либо плита рутины, употребляемая в списках и видах выбора.
- `lib/features/routines/presentation/timer_text.dart` — форматирует и изображает значение таймера в интерфейсе рутин.

**`features/settings/`.**

**`application/`.**

- `lib/features/settings/application/operational_access.dart` — интерфейс настроек, состояния смены и операционных предпочтений.
- `lib/features/settings/application/operational_layer.dart` — операционные настройки и состояние, включая предпочтения темы и интерфейса и поведение таймера смены.
- `lib/features/settings/application/providers.dart` — провайдер операционного слоя.

**`data/`.**

- `lib/features/settings/data/bort_file.dart` — сохраняет операционные настройки и сопряжённое состояние Bort в JSON.
- `lib/features/settings/data/drafts_store.dart` — сохраняет незавершённые текстовые черновики отдельно от записей журнала.
- `lib/features/settings/data/install_store.dart` — хранит идентичность установки и метаданные первого запуска, употребляемые исходными ключами архивов.
- `lib/features/settings/data/json_time_series_repository.dart` — адаптер сохранения JSON для итогов временных рядов.
- `lib/features/settings/data/theme_store.dart` — загружает и хранит предпочтения, относящиеся к теме.

**`domain/`.**

- `lib/features/settings/domain/bort_time.dart` — операционные границы времени и исчисления дня.
- `lib/features/settings/domain/field_shift_state.dart` — состояние смены, сопряжённое с полем.
- `lib/features/settings/domain/shift_accounting.dart` — чистые исчисления истекших секунд смены и дневных итогов.
- `lib/features/settings/domain/time_series.dart` — модель временных рядов и месячных итогов и операции свёртки.
- `lib/features/settings/domain/time_series_repository.dart` — интерфейс сохранения данных временных рядов.

**`presentation/`.**

- `lib/features/settings/presentation/action_dialog.dart` — являет и правит действия операционной истории и временных рядов.
- `lib/features/settings/presentation/rubka_appearance.dart` — средства темы и масштаба.
- `lib/features/settings/presentation/rubka_columns.dart` — общие пособия раскладки для разделов и столбцов настроек Rubka.
- `lib/features/settings/presentation/rubka_control.dart` — средства управления таймером, сменой и иным операционным поведением.
- `lib/features/settings/presentation/rubka_interface.dart` — язык и предпочтения интерфейса и раскладки.
- `lib/features/settings/presentation/rubka_permissions.dart` — состояние разрешений и средства управления разрешениями.
- `lib/features/settings/presentation/shift_row.dart` — строка таймера смены и средства её пуска, остановки и установки времени.

**`features/traces/`.**

**`application/`.**

- `lib/features/traces/application/providers.dart` — провайдеры состояния и сохранения следов и доступа к геолокации.
- `lib/features/traces/application/trace_access.dart` — обращённый к потребителю интерфейс состояния и операций следов.
- `lib/features/traces/application/trace_layer.dart` — проекция следов, обновления журнала, правки следов и их пунктов и связи объектов и полей.
- `lib/features/traces/application/trace_repository.dart` — модель снимка и кэша следов и интерфейс сохранения.

**`data/`.**

- `lib/features/traces/data/geo_repository.dart` — интерфейс доступа к геолокации и осуществление на платформе.
- `lib/features/traces/data/json_trace_repository.dart` — читает и пишет местный снимок следов JSON.

**`domain/`.**

- `lib/features/traces/domain/geo_location.dart` — модели значений координат и адреса.
- `lib/features/traces/domain/trace.dart` — модели следа, пункта чек-листа и метаданных медиа и определители видов.

**`presentation/`.**

- `lib/features/traces/presentation/trace_field.dart` — область ввода текста, чек-листа и медиа и действия, встроенные в виды рутин.
- `lib/features/traces/presentation/trace_media_row.dart` — встроенный показ и отверзание вложений следа.

**`presentation/screens/`.**

- `lib/features/traces/presentation/screens/checklist_screen.dart` — экран правки чек-листа.
- `lib/features/traces/presentation/screens/geo_picker.dart` — выбор места на карте и созидание геоприложения.
- `lib/features/traces/presentation/screens/media_viewer.dart` — просмотр либо проигрывание медиа следа.
- `lib/features/traces/presentation/screens/windows_camera_capture.dart` — интерфейс и адаптер съёмки камерою, свойственные Windows.

**`presentation/services/`.**

- `lib/features/traces/presentation/services/audio_dialog.dart` — средства звукозаписи, употребляемые средством выбора медиа.
- `lib/features/traces/presentation/services/media_picker.dart` — являет выбор медиа и прикрепляет избранное либо снятое содержимое к следу.

**`shared/`.**

**`shared/application/`.**

- `lib/shared/application/app_actions.dart` — межфункциональные действия приложения, являемые экранам, как то отверзание и выгруз рутин и обновление состояния.
- `lib/shared/application/downloads.dart` — сохраняет порождённые файлы и текст в платформенное место загрузок.
- `lib/shared/application/format.dart` — общие типы и пособия форматирования, употребляемые кодом представления.
- `lib/shared/application/haptics.dart` — вызывает настроенную силу тактильной отдачи посредством платформенных средств Flutter.
- `lib/shared/application/navigation_provider.dart` — держит избранную корневую закладку.
- `lib/shared/application/provider_read.dart` — малое пособие для чтения провайдеров из контекста построения.

**`shared/presentation/`.**

- `lib/shared/presentation/app_layout.dart` — общие ограничения раскладки и размеры экрана прикладного уровня.
- `lib/shared/presentation/bort_metrics.dart` — масштабированные метрики интерфейса, роли текста и размеры стилей, выводимые из настроек Bort.
- `lib/shared/presentation/control_row.dart` — обёртка раскладки для рядов средств управления пульта.
- `lib/shared/presentation/frame.dart` — общие определения рамы и стиля.
- `lib/shared/presentation/help_label.dart` — представление метки помощи и сведения.
- `lib/shared/presentation/stub_tab.dart` — заменитель закладки для недовершённых либо неупотребляемых поверхностей.

**`shared/presentation/pults/`.**

- `lib/shared/presentation/pults/pulse.dart` — зрительный эффект пульса и отдачи для взаимодействий с пультом.
- `lib/shared/presentation/pults/pult_core.dart` — модель пульта, состояние и область действия и основа средства управления и поведения.
- `lib/shared/presentation/pults/pult_sheet.dart` — представление листа для групп действий пульта.
- `lib/shared/presentation/pults/pult_tick.dart` — компактное средство управления пульта для действий такта и таймера.
- `lib/shared/presentation/pults/root_pult.dart` — корневой навигационный пульт и модель пункта закладки.

**`shared/presentation/widgets/`.**

- `lib/shared/presentation/widgets/block.dart` — сворачиваемый раздел либо блок, употребляемый экранами функций.
- `lib/shared/presentation/widgets/bort_field.dart` — стилизованное правимое либо доступное только для чтения текстовое поле по метрикам Bort.
- `lib/shared/presentation/widgets/confirm_dialog.dart` — общее пособие диалога подтверждения.
- `lib/shared/presentation/widgets/dialog_frame.dart` — общая рама диалога, заглавие и область списка с закреплённым размером.
- `lib/shared/presentation/widgets/link_text.dart` — стилизованный составной элемент текста-ссылки.
- `lib/shared/presentation/widgets/notice_dialog.dart` — общее пособие диалога сведения.
- `lib/shared/presentation/widgets/progress_dialog.dart` — диалог хода работы и знак и состояние хода.
- `lib/shared/presentation/widgets/screen_header.dart` — многократно используемый заголовок экрана.
- `lib/shared/presentation/widgets/wheel_picker.dart` — многократно используемый выбор колесом, включая столбцы выбора длительности и даты и времени.

**`tools/`.**

- `tools/argen.dart` — прогонщик конвейера для регрессионной оснастки argen: снимает пороки, выгружает документ DLO либо полный ZIP, изолирует пороки и повторно прогоняет уплотнение с проверками идемпотентности.
- `tools/argen_smoker.dart` — испытательная оснастка argen: детерминированное порождение испытательных журналов по сессиям и двукратная проверка конвейера (чистый и с пороками). запускается так: `flutter test tools/argen_smoker.dart` с параметрами `ARGEN_SEED`/`ARGEN_K`/`ARGEN_COMPACTIONS`.

**с чего начать.**

- для начального устроения приложения и навигации верхнего уровня — с `lib/main.dart`.
- для доменного правила — с `domain/` соответственной функции, затем с её слоя и испытаний.
- для сохранения — по порту хранилища функции из `application/` к его осуществлению в `data/`.
- для пути пользователя — по `UI_FLOWS.md`, затем открыть связанный экран представления.
- для общих границ и потока журнала и данных — по `ARCHITECTURE.md`.
- для порождения испытательного журнала ради ручной проверки — запустить `tools/argen_smoker.dart`; параметры описаны в его заголовке.