# `lib/` source map

[английская версия](LIBRARY_MAP.md)

опись рассмотрена 2026-12-06. руководство описывает каждый нынешний файл
под `lib/`: его назначение, затем его роль, главные типы и ключевых членов.
сие есть пособие для навигации, а не замена чтению осуществления и
испытаний. при добавлении, удалении либо перемещении исходных файлов
надлежит обновлять соответственный раздел.

каждая статья несёт метку `last modified` — рабочее время изменения файла,
записанное при рассмотрении. смена отметок совершается чрез сравнение сих
величин с текущими; выгрузка либо клонирование сбрасывают времена, посему
метка имеет силу лишь в пределах одного рабочего дерева.

## общий взгляд

| Путь | Роль |
| --- | --- |
| [`lib/main.dart`](lib/main.dart) | устроение приложения, начальное устроение, корневая навигация и обращённые к платформе действия приложения. |
| [`lib/core/`](lib/core) | общая инфраструктура: журнал и база данных, общие провайдеры, тикер, локализация и оповещения. |
| [`lib/features/`](lib/features) | возможности изделия, устроенные по функциям и слоям. |
| [`lib/shared/`](lib/shared) | многократно используемые средства приложения и средства интерфейса, не принадлежащие одной функции. |
| [`tools/`](tools) | точки входа на Dart единственно разработчику и испытательные оснастки; с приложением не поставляются. |
| [`lib/.gitignore`](lib/.gitignore) | правила исключения для файлов, созидаемых под `lib/`. |

большинство каталогов функций употребляют `domain/` для моделей и правил,
`application/` для операций, состояния и портов функции, `data/` для
осуществлений сохранения либо сопряжения, `presentation/` для экранов и
виджетов. функция может опускать ненужные ей слои; например, `days` ныне
содержит представление, читающее прикладное состояние иных функций.

## точка входа приложения

**[`lib/main.dart`](lib/main.dart)** — начинает Flutter и Riverpod, устрояет ядро и слои функций, ведёт три коренные закладки, направляет в карточки рутин и согласует оповещения и поступающие архивы.

last modified: 2026-12-03 20:42.

устроение приложения и корневая оболочка.

- `PolyRutinaApp` — корневой виджет. `_init()` устрояет слои по порядку
  зависимостей: журнал → операционный слой → следы → поля (созидает
  коренное поле) → рутины (исполняет `migrateFieldParents`) → присоединяет
  операционный слой к журналу и начинает перекачку журнала. при неудаче
  являет видимый экран ошибки.
- владеет сроком жизни: при паузе сохраняет все слои и приостанавливает
  тикер; при возобновлении восстанавливает тикер, яркость системы и
  отложенные действия оповещений.
- ведёт коренные закладки (рутины / дни / Rubka), выдвигает `RoutineCard`
  на вложенный навигатор и сопрягает возврат/Escape/правую кнопку с одним
  обработчиком возврата.
- прилагает тему из операционного слоя посредством подписи палитры
  (`_computeBortSignature`), перезагружает `I18n` при смене языка и
  поддерживает леворучную раскладку чрез глобальную инверсию
  `Directionality`.
- слушает EventChannel `polyrutina/incoming_archives` (цель общего доступа
  Android) и направляет пути в `incomingArchivePathsProvider`.
- `RootPult` + `showPultSheet` являют переключатель коренных закладок;
  `_waitingScreen` показывает иконку и случайный локализованный девиз во
  время начального устроения.
- `_OverdueSchedulerImpl` — осуществляет `OverdueScheduler` поверх
  `NotificationService`; сериализует обновления оповещений чрез хвост
  будущего, дабы устаревшие тревоги не вклинивались.
- начальное устроение завершается избранием коренной закладки: Rubka при
  первом запуске (`OperationalLayer.wasFirstLaunch`), календарь при
  последующих.

## `core/`

### `core/application/`

**[`lib/core/application/notification_service.dart`](lib/core/application/notification_service.dart)** — устроение, расписание и доступ к оповещениям платформы, их действиям и нагрузке.

last modified: 2026-12-02 21:16.

статический мост к оповещениям платформы (`flutter_local_notifications` на
Android, `win_toast` на Windows). два канала: беззвучный `ongoing`
(текущая рутина либо смена) и звуковой `overdue`. ключевые члены:
`init()`, `showOverdue`/`scheduleOverdueNotice`/`cancelOverdueNotice`
(поручно для рутины, диапазон ID `200000+`), текущие оповещения рутины и
смены, `payloadNotifier` (нагрузка касания для потребления приложением),
`consumePendingAction()` (кнопки действия оповещений, например
`stop_shift`/`stop_routine`), `cancelShift`/`cancelRoutine`. Windows
употребляет таймеры и дедупликацию по подписи, ибо тосты непостоянны.

**[`lib/core/application/providers.dart`](lib/core/application/providers.dart)** — общеприкладные провайдеры базы данных, журнального хранилища и слоя, а также тикера; вместе с `dataRefreshTickProvider` и `bumpDataRefresh`, возвещающим изменения опирающихся на журнал данных вне пути слушателей слоёв.

last modified: 2026-12-03 20:42.

коренные провайдеры Riverpod: `appDbProvider` (Drift `AppDb`),
`journalRepositoryProvider` (`DriftJournalRepository`),
`journalLayerProvider` (`JournalLayer`), `tickerProvider` (`AppTicker`).

**[`lib/core/application/ticker.dart`](lib/core/application/ticker.dart)** — общий источник периодических тиков для зависимого от времени интерфейса и операционного состояния.

last modified: 2026-12-02 17:15.

`AppTicker extends ChangeNotifier` — единый периодический таймер, чьи тики
оповещают слушателей; `pause()`/`resume()` следуют сроку жизни приложения.
приводит учёт смены и таймеров в операционном слое.

### `core/data/`

**[`lib/core/data/atomic_json.dart`](lib/core/data/atomic_json.dart)** — пишет JSON чрез атомарную замену, дабы снимки не оставались полузаписанными.

last modified: 2026-12-03 20:42.

`atomicWriteJson(File, Map)` — пишет JSON чрез временный файл и переименование,
так что сбой не оставляет полузаписанного снимка. сериализует
одновременных писателей на один целевой файл чрез хвост будущего для
каждого пути.

**[`lib/core/data/database.dart`](lib/core/data/database.dart)** — схема Drift и устроение базы данных для журнала SQLite.

last modified: 2026-12-03 09:15.

схема Drift (`schemaVersion` 6): таблицы `Journal` (дописываемые строки с
неизменяемым `originKey` + `seq` с ведущими нулями, `type`, `body`, `flags`,
необязательный `sourceId`), `JournalOrigins` (реестр местных происхождений),
`JournalDeadLetters` (устойчивые записи отказов проекций),
`JournalProjectionHealth` (повреждённые проекции), `JournalImportConflicts`
(конфликты импорта с необязательным `resolvedAt`), `JournalMediaMappings`
(исходный путь медиа → местный путь для каждого происхождения). `AppDb`
отверзает SQLite лениво, созидает индексы типа и идентичности и исполняет
повышения схемы на месте. `database.g.dart` есть порождённый спутник, а не
правимый рукою.

**[`lib/core/data/database.g.dart`](lib/core/data/database.g.dart)** — порождённый код Drift; порождается заново из `database.dart`, не правится рукою.

last modified: 2026-12-03 09:17.

порождён Drift из `database.dart` (`schemaVersion` 6): базовый класс
`_$AppDb`, классы таблиц (`Journal`, `JournalOrigins`,
`JournalDeadLetters`, `JournalProjectionHealth`, `JournalImportConflicts`,
`JournalMediaMappings`), их классы строк и сопутствующих и запросы,
употребляемые хранилищем. порождается заново `build_runner`; никогда не
правится рукою.

**[`lib/core/data/installation_identity_store.dart`](lib/core/data/installation_identity_store.dart)** — канал платформы для защищённого хранения UUID происхождения журнала на Android и Windows.

last modified: 2026-12-03 20:42.

интерфейс `InstallationIdentityStore` — `getOrCreateOriginKey()`,
`replaceOriginKey()` для долговечного местного происхождения.
`MethodChannelInstallationIdentityStore` соединяет с хранилищем платформы:
Android Keystore, Windows Credential Manager.

**[`lib/core/data/journal_layer.dart`](lib/core/data/journal_layer.dart)** — дописывает записи журнала, рассылает их зарегистрированным проекциям и согласует курсоры и перекачку во время транзакций.

last modified: 2026-12-05 21:25.

`JournalLayer extends ChangeNotifier` — насос журнала и реестр проекций.
`log()` размещает `seq` в одной транзакции и дописывает; `pump()` доставляет
новые записи зарегистрированным проекциям (`register()` связывает имя
проекции с набором типов и обратным вызовом применения) и ведёт курсор для
каждой проекции; внутри транзакций насос отлагает до завершения внешней
транзакции. отказ проекции: записывает мёртвое письмо и помечает проекцию
повреждённой в одной транзакции; `retryProjection()` воссоздаёт проекцию из
пустого состояния воспроизведением в порядке источников и очищает отказ
лишь после достижения последней записи. поддержка импорта: `importEntry()`
(вставлено/повтор/конфликт), переассоциирование исходных идентификаторов и
путей медиа, `resolveImportConflict()`. также `reread()`, `clearAll()`,
`reclaimSpace()`, сохранение состояния снимка (`journal_layer.json`) с
отложенным расписанием.

**[`lib/core/data/journal_repository.dart`](lib/core/data/journal_repository.dart)** — интерфейс хранения журнала и адаптер Drift; устрояет происхождение и размещает значения последовательности атомарно со вставками.

last modified: 2026-12-05 20:51.

`JournalRepository` порт + `DriftJournalRepository`. транзакционное
размещение последовательности (счётчик возобновляется с `max(seq)+1`),
`insert()` с флагами, `insertImported()` с дедупликацией идентичности,
порождающий `JournalImportResult` (`inserted`/`duplicate`/`conflict`) и
записи `JournalImportConflict`, запись и запрос отказов проекций
(`recordProjectionFailure`, `unresolvedProjectionFailures`,
`markProjectionHealthy`), поддержание (`clearEntries` отказывает лишь пока
есть неразрешённые отказы, `deleteSynced`, `reclaimSpace` = контрольная
точка + VACUUM + оптимизация), `watchLastEntryId()` поток.

**[`lib/core/data/json_io.dart`](lib/core/data/json_io.dart)** — общие средства чтения и записи JSON, употребляемые местным сохранением.

last modified: 2026-12-02 17:15.

совместимый реэкспорт `atomicWriteJson` для хранилищ функций.

### `core/domain/`

**[`lib/core/domain/journal_entry.dart`](lib/core/domain/journal_entry.dart)** — типизированное представление строки журнала в памяти и её идентичности `origin_key.seq`.

last modified: 2026-12-03 09:08.

`JournalEntry` — неизменяемая строка журнала: `id` (SQLite rowid, местный
порядок и связь объекта), `originKey` + `seq` (переносимая идентичность),
`type`, `body` (строка JSON), `flags`, `createdAt`. `copyWith` изменяет
лишь тело.

**[`lib/core/domain/journal_types.dart`](lib/core/domain/journal_types.dart)** — стабильные числовые идентификаторы типов событий журнала и флаги записей.

last modified: 2026-12-03 09:58.

`JournalType` — стабильные числовые идентификаторы событий (trace 0, routine
1, timer 2, actor 3, bort 4, fieldNode 5, template 6, importResolution 7) со
списками `active`/`all`. `JournalFlag` — битовые флаги (`urgent`,
`disputable`, `busted`, `synced`, `correction`, `fromServer`, …) и
`serviceMask`. константа `kJournalOverhead`.

### `core/localization/`

**[`lib/core/localization/i18n.dart`](lib/core/localization/i18n.dart)** — загружает словари и разрешает локализованные строки.

last modified: 2026-12-02 17:15.

`I18n` — загружает встроенный словарь (assets) для языкового кода; `t(key)`
есть поиск перевода с запасным значением ключа.

**[`lib/core/localization/providers.dart`](lib/core/localization/providers.dart)** — состояние Riverpod для текущего загруженного словаря локализации.

last modified: 2026-12-02 17:15.

`i18nProvider` — `NotifierProvider<I18nController, I18n?>`, держащий живой
словарь; `update()` подменяет его при смене языка.

## `features/`

### `features/days/`

**[`lib/features/days/presentation/days_tab.dart`](lib/features/days/presentation/days_tab.dart)** — закладка календаря: навигация по месяцам, отметки дат и состояний рутин и отверзание рутин, сопряжённых с днём.

last modified: 2026-12-02 17:17.

`DaysTab` — календарная закладка над рутинами, читаемыми чрез провайдеры
иных функций (своего слоя нет): горизонтально перелистываемые месяцы
(`_monthOf`, `_onScroll`), ячейки дней с состоянием `_Mark`
(назначенные/незавершённые/завершённые по `scheduledAt`, `completedAt`,
текущим блокам), лист легенды, лист подробностей `_openDay`, `_createOnDay`
созидает рутину, назначенную на ячейку.

календарь потребляет состояние рутин и операционное; своего отдельного
хранилища данных он не определяет.

### `features/export_import/`

#### `application/`

**[`lib/features/export_import/application/dlo_archive.dart`](lib/features/export_import/application/dlo_archive.dart)** — сериализует неразрешённые отказы проекций и конфликты импорта в один документ JSON.

last modified: 2026-12-03 14:56.

`DloArchive.encode(...)` — сериализует неразрешённые отказы проекций и
конфликты импорта в один документ диагностики JSON (передаточное изделие, а
не формат синхронизации).

**[`lib/features/export_import/application/export_context.dart`](lib/features/export_import/application/export_context.dart)** — связывает порты доступа функций, нужные для вывоза и ввоза архивов.

last modified: 2026-12-03 20:42.

`ExportContext` — связка всех слоёв, нужных вывозу (журнал, рутины, поля,
следы, операционные); `exportContextProvider` слагает её.

**[`lib/features/export_import/application/import_archive_reader.dart`](lib/features/export_import/application/import_archive_reader.dart)** — порт и модель записи для чтения файлов из ввозимого архива.

last modified: 2026-12-02 17:15.

порт `ImportArchiveReader` + `ImportArchiveEntry(name, bytes)` — читает
записи файла архива.

**[`lib/features/export_import/application/import_media_repository.dart`](lib/features/export_import/application/import_media_repository.dart)** — порт сохранения медиа, извлекаемого при ввозе.

last modified: 2026-12-02 17:15.

порт `ImportMediaRepository` — `save(fileName, bytes)` → местный путь,
`delete`.

**[`lib/features/export_import/application/import_service.dart`](lib/features/export_import/application/import_service.dart)** — разбирает данные архива, отображает ввозимые объекты, прилагает изменения журнала и ведёт ввозимое медиа и откат.

last modified: 2026-12-04 13:53.

`ArchiveImportService` — двигатель ввоза. `importArchives()` распределяет по
файлам: `_importZip` (state ZIP: манифест → рутины/поля/следы/серии,
прилагаемые в одной транзакции журнала, с извлечением медиа и откатом
`_rollback`) и `_importJournalCopy` (архив journal.ndjson:
идентичность-сохраняющая копия чрез `JournalLayer.importEntry`, конфликты
записываются на разбор). счётчики `ImportResult` с `merge`. `_applyParsed`
пишет разобранные сущности записями журнала.

**[`lib/features/export_import/application/journal_archive_format.dart`](lib/features/export_import/application/journal_archive_format.dart)** — определяет версионный манифест ZIP полной истории и неизменяемые записи событий.

last modified: 2026-12-03 09:33.

`JournalArchiveFormat` — устав архива-копии журнала: `encodeManifest`,
`encodeEvents` (один JSON на строку с position/origin/seq),
`encodeMediaIndex`; строгий `decode` со структурной проверкой.
`JournalArchiveData`/`JournalArchiveMedia`.

**[`lib/features/export_import/application/journal_compactor.dart`](lib/features/export_import/application/journal_compactor.dart)** — воссоздаёт компактное состояние журнала из текущих проекций функций.

last modified: 2026-12-03 20:42.

`JournalCompactor.compact(...)` — уплотнение по вызову пользователя: снимает
текущее состояние, воссоздаёт журнал из слоёв функций, отказывает, пока
неразрешённые DLO защищают исходные записи; `CompactResult` с размерами и
сведениями идемпотентности.

**[`lib/features/export_import/application/providers.dart`](lib/features/export_import/application/providers.dart)** — провайдеры портов и службы ввоза архивов, а также очереди поступающих путей архивов.

last modified: 2026-12-02 17:15.

`importArchiveReaderProvider` (`ZipImportArchiveReader`),
`importMediaRepositoryProvider` (`LocalImportMediaRepository`),
`archiveImportServiceProvider`, `incomingArchivePathsProvider` (очередь,
питаемая целью общего доступа Android).

**[`lib/features/export_import/application/report_json.dart`](lib/features/export_import/application/report_json.dart)** — превращает поля, рутины, следы и временные ряды в версионный манифест вывоза.

last modified: 2026-12-02 17:15.

`ReportJson` — слагает тело манифеста вывоза: `buildFields`, `buildSeries`,
`buildRoutine` (блоки, следы с файлами, связи с полями) из живых слоёв.

#### `data/`

**[`lib/features/export_import/data/local_import_media_repository.dart`](lib/features/export_import/data/local_import_media_repository.dart)** — сохраняет извлечённое при ввозе медиа в управляемое приложением местное хранилище.

last modified: 2026-12-02 17:15.

`LocalImportMediaRepository` — пишет ввозимое медиа под каталог медиа с
именами, защищёнными от столкновений; `delete` для отката.

**[`lib/features/export_import/data/zip_import_archive_reader.dart`](lib/features/export_import/data/zip_import_archive_reader.dart)** — читает записи ZIP и являет их чрез порт чтения архивов.

last modified: 2026-12-02 17:15.

`ZipImportArchiveReader` — распаковывает и возвращает все записи в памяти.

#### `domain/`

**[`lib/features/export_import/domain/import_manifest.dart`](lib/features/export_import/domain/import_manifest.dart)** — разбирает и проверяет версионные данные манифеста рутин и временных рядов.

last modified: 2026-12-02 17:15.

разбор вывезенного манифеста состояния в простые записи: `ImportManifest` —
`parseRoutine`, `parseSeries`; `ParsedRoutine`/`ParsedBlock`,
`ParsedTrace`/`ParsedItem`/`ParsedFile`, `ParsedMonth`. проверки живут
здесь, дабы служба оставалась сосредоточена на транспорте.

#### `presentation/`

**[`lib/features/export_import/presentation/dlo_report.dart`](lib/features/export_import/presentation/dlo_report.dart)** — слагает и передаёт JSON-выгруз DLO и конфликтов; вызывается из панели данных Rubka.

last modified: 2026-12-03 20:42.

`buildDloCopy(journal)` — собирает неразрешённые отказы и конфликты,
кодирует чрез `DloArchive`, сохраняет в Downloads для передачи.

**[`lib/features/export_import/presentation/import_conflict_dialog.dart`](lib/features/export_import/presentation/import_conflict_dialog.dart)** — являет один конфликт импорта и возвращает избранное разрешение.

last modified: 2026-12-03 14:59.

`ImportConflictDialog` — являет существующее и поступающее тела записи;
`ImportConflictChoice(resolution)` возвращает `keep_existing` /
`choose_new` / `merge` / `dead_letter`.

**[`lib/features/export_import/presentation/report.dart`](lib/features/export_import/presentation/report.dart)** — слагает выход архива либо отчёта и являет результаты и действия вывоза.

last modified: 2026-12-03 09:33.

`ReportBuilder` — точки входа вывоза: `build` (state ZIP), `buildFullCopy`
(ZIP-копия журнала), `buildSingle`/`buildSelected` (одна рутина либо
избрание) → `_buildAndShare` (лист общего доступа либо Downloads). тяжёлая
работа идёт в изолятах (`_buildArchiveIsolate`, `_buildJournalCopyIsolate`).

**[`lib/features/export_import/presentation/incoming_archive_handler.dart`](lib/features/export_import/presentation/incoming_archive_handler.dart)** — потребляет поступающие пути архивов в корне приложения, подтверждает принятие и исполняет общий поток ввоза независимо от складного раздела данных Rubka.

last modified: 2026-12-03 09:32.

`IncomingArchiveHandler` — виджет корня приложения, вычерпывающий
`incomingArchivePathsProvider` (файлы, отверзаемые извне) и исполняющий
`runArchiveImport(context, ref, paths)` — ввоз за диалогом хода работы
(`ProgressDialog`/`ProgressToken` с неопределёнными фазами) и затем
`bumpDataRefresh(ref)`, дабы панель данных Rubka освежала свои размеры и
счёт конфликтов, хотя бы и была за экраном.

**[`lib/features/export_import/presentation/rubka_data.dart`](lib/features/export_import/presentation/rubka_data.dart)** — средства данных Rubka: ручной ввоз и вывоз, уплотнение, выгрузка DLO, виды местного хранилища и медиа; слушает `dataRefreshTickProvider` для освежения видов размера и счёта конфликтов.

last modified: 2026-12-03 15:00.

`RubkaData` — панель данных Rubka: размер базы и медиа, список медиа, действия
вывоза и ввоза, уплотнение журнала (`_compress` являет ошибки), осмотр и
повтор отказов проекций, разбор конфликтов импорта. наибольший файл
функции.

**[`lib/features/export_import/presentation/rubka_tab.dart`](lib/features/export_import/presentation/rubka_tab.dart)** — слагает разделы настроек и данных Rubka в коренную закладку.

last modified: 2026-12-02 17:15.

`RubkaTab` — коренная закладка, слагающая панели Rubka (управление, данные,
внешний вид, столбцы, разрешения) за `ScreenHeader`.

### `features/fields/`

#### `application/`

**[`lib/features/fields/application/field_access.dart`](lib/features/fields/application/field_access.dart)** — обращённый к потребителям интерфейс состояния и операций полей.

last modified: 2026-12-02 17:15.

интерфейс `FieldAccess` — поверхность чтения, употребляемая иными функциями
(карта узлов, идентификатор избранного поля, идентификатор корня).

**[`lib/features/fields/application/field_layer.dart`](lib/features/fields/application/field_layer.dart)** — загружает граф полей, прилагает события журнала, ведёт избранное поле и изменения графа.

last modified: 2026-12-05 06:58.

`FieldLayer extends ChangeNotifier implements FieldAccess` — проекция
журнала для узлов полей (тип `fieldNode`). `init()` регистрируется у
журнала; `_applyEntry` воспроизводит create/rename/attach/detach/delete.
`setActiveField` ведёт текущее обозреваемое поле; `createRootIfNeeded`
полагает корень дерева; `createField`/`createNode`, `renameNode`,
`attachNode`/`detachNode`, `deleteNode` (правило переприсоединения),
`isDescendant`. снимок в `field_layer.json` с отложенным сохранением.

**[`lib/features/fields/application/field_repository.dart`](lib/features/fields/application/field_repository.dart)** — модель снимка и кэша полей и интерфейс хранения.

last modified: 2026-12-02 17:15.

порт `FieldRepository` + `FieldCache` (узлы + положение журнала).

**[`lib/features/fields/application/providers.dart`](lib/features/fields/application/providers.dart)** — провайдеры сохранения полей и слоя полей.

last modified: 2026-12-02 17:15.

`fieldRepositoryProvider` (`JsonFieldRepository`), `fieldLayerProvider`.

#### `data/`

**[`lib/features/fields/data/json_field_repository.dart`](lib/features/fields/data/json_field_repository.dart)** — читает и пишет местный JSON-снимок полей.

last modified: 2026-12-02 17:15.

`JsonFieldRepository` — атомарная загрузка и сохранение `field_layer.json` с
положением журнала; повреждение → пустой кэш + отладочный лог.

#### `domain/`

**[`lib/features/fields/domain/field_node.dart`](lib/features/fields/domain/field_node.dart)** — модель узла поля с идентификаторами родителей и потомков.

last modified: 2026-12-02 17:18.

`FieldNode` — один узел дерева полей: id, имя, идентификаторы родителей
(множественные), `createdAt`, `sourceKey`; круговой обмен JSON.

**[`lib/features/fields/domain/field_tree.dart`](lib/features/fields/domain/field_tree.dart)** — операции связывания DAG и проверки циклов и согласованности.

last modified: 2026-12-02 17:18.

`FieldTree` — чистые статические правила дерева над `Map<int, FieldNode>`:
`canAttach` (проверка циклов), `attach`, `detach`, `remove`, `isDescendant`.

### `features/routines/`

#### `application/`

**[`lib/features/routines/application/notification_manager.dart`](lib/features/routines/application/notification_manager.dart)** — согласует и расписывает напоминания и просроченные оповещения рутин.

last modified: 2026-12-02 17:18.

держит текущие оповещения в ладу с живым состоянием: на каждом тике тикера
обновляет оповещение смены (`_updateShift`) и текущей рутины
(`_updateRoutine`) с прошедшим временем и действием остановки; дедуплицирует
по подписи; `dispose()` отменяет оба.

**[`lib/features/routines/application/providers.dart`](lib/features/routines/application/providers.dart)** — провайдеры сохранения рутин и слоя рутин.

last modified: 2026-12-02 17:15.

`routineRepositoryProvider` (`JsonRoutineRepository`), `routineLayerProvider` —
созидает `RoutineLayer` с обратными вызовами зависимостей полей и следов,
разрешёнными из провайдеров иных функций.

**[`lib/features/routines/application/routine_access.dart`](lib/features/routines/application/routine_access.dart)** — обращённый к потребителям интерфейс состояния и операций рутин.

last modified: 2026-12-03 20:42.

интерфейс `RoutineAccess` (расширяет `Listenable`) — договор чтения и записи,
которым пользуются иные функции: `findRoutine`, `findRoutineBySourceKey`,
`createRoutine`, `duplicateRoutine({..., int? createdAt})`, `writeSnapshot`,
`renameRoutine`, `deleteRoutine`, `setFlags`, `setSchedule`,
`setNotice`/`clearNotice`, `attachToField` / `detachFromField`, `setCompleted`,
`setBlockTime`, `toggleBlock`, `pauseBlock`. каждый изменяющий метод
принимает `JournalLayer` и дописывает свою запись журнала.

**[`lib/features/routines/application/routine_commands.dart`](lib/features/routines/application/routine_commands.dart)** — согласует команды таймеров и их побочные следствия в журнале и операционном слое.

last modified: 2026-12-02 17:18.

`RoutineCommands` (`routineCommandsProvider`) — сквозные пользовательские
команды: `toggleBlockWithShift` (взаимное исключение смены и таймеров рутин
по настройкам), `toggleShift`.

**[`lib/features/routines/application/routine_dependencies.dart`](lib/features/routines/application/routine_dependencies.dart)** — типизированные обратные вызовы и порты для контекста полей, ярлыков полей и копирования следов.

last modified: 2026-12-03 20:42.

типизированные обратные вызовы, соединяющие RoutineLayer с иными функциями
без импорта функция-в-функцию: `RoutineFieldContext(Reader)` (избранное поле
и корень), `RoutineFieldNameReader`, `RoutineTraceCopier` (копирует следы
при дублировании рутины).

**[`lib/features/routines/application/routine_layer.dart`](lib/features/routines/application/routine_layer.dart)** — проекция рутин, приложение событий журнала, операции рутин и индексы списка.

last modified: 2026-12-03 20:42.

`RoutineLayer extends ChangeNotifier implements RoutineAccess` — проекция
журнала для рутин (тип `routine`). регистрируется у `JournalLayer.init`;
`_applyEntry` воспроизводит тела create/rename/flags/schedule/block/
field-attach. ведёт индексы (`_rebuildIndices`, индекс по родительским
полям) и `migrateFieldParents`. сохранение снимка в `routine_layer.json`
(отложенное `_scheduleSave` / `saveNow`). `OverdueScheduler` абстрактный
(`refresh`/`cancel`) призывается при изменениях расписания; `duplicateRoutine`
копирует следы чрез внедрённый копировщик и приемлет необязательный
`createdAt`. некорректные применённые записи бросают исключение → мёртвое
письмо журнального слоя.

**[`lib/features/routines/application/routine_repository.dart`](lib/features/routines/application/routine_repository.dart)** — модель снимка и кэша рутин и интерфейс хранения.

last modified: 2026-12-02 17:15.

порт `RoutineRepository` + `RoutineCache` (рутины + положение журнала).

#### `data/`

**[`lib/features/routines/data/json_routine_repository.dart`](lib/features/routines/data/json_routine_repository.dart)** — читает и пишет местный JSON-снимок рутин.

last modified: 2026-12-02 17:15.

`JsonRoutineRepository` — загружает и сохраняет `routine_layer.json` чрез
атомарную запись; записывает положение журнала, коему снимок соответствует;
повреждённый файл → пустой кэш с отладочным логом (`_invalidCache`,
`_logMalformedRoutine`).

#### `domain/`

**[`lib/features/routines/domain/routine.dart`](lib/features/routines/domain/routine.dart)** — модели рутины и блока таймера, переходы таймера, расписание и правила завершения.

last modified: 2026-12-02 17:18.

чистая доменная модель (без ввоза Flutter). `RoutineBlock` — одна фаза
таймера (`prep`/`transit`/`work`/`idle`/`closeout`, список `kinds`):
накопленные секунды, необязательный `startedAt`, отметка `timeEdited`;
`secondsNowAt`, `start`, `pause`, `setEditedTime` (нуль очищает отметку).
`Routine` — id, имя, `createdAt`, блоки, `scheduledAt` срок, настройки
напоминания (`noticeBeforeSec`+`noticeSet`), `flags`, `completed`,
`sourceKey` (переносимая идентичность для вывоза), `fieldParents`,
`lastBlockKind`; правила: `blockOf`, `startBlockAt`, `pauseBlockAt`,
`pauseRunningBlocksAt`, `completeAt`, `reopenAt`, `isOverdueAt`,
`noticeMoment()`. круговой обмен JSON у обоих классов.

#### `presentation/`

**[`lib/features/routines/presentation/routines_tab.dart`](lib/features/routines/presentation/routines_tab.dart)** — список рутин, устроенный по полям, средства дерева, режим текущих и действия созидания и отверзания.

last modified: 2026-12-02 17:20.

`RoutinesTab` — главная закладка: созидает
`_RoutineListModel`/`_RoutineListSection`, группируя рутины по родословной
полей, отбирает текущие рутины, упорядочивает по последнему действию;
`_FieldPlate` являет пульт навигации по полям. наибольший файл представления
функции.

**[`lib/features/routines/presentation/routine_block_view.dart`](lib/features/routines/presentation/routine_block_view.dart)** — представление одного блока рутины, его таймера, входов следов и управления.

last modified: 2026-12-02 17:18.

`RoutineBlockView` — одна строка блока таймера: живой текст таймера,
управление пуском и паузой, правимое время, отметка правки.

**[`lib/features/routines/presentation/routine_card.dart`](lib/features/routines/presentation/routine_card.dart)** — экран подробностей рутины: имя, связи с полями, блоки, расписание, сводка и действия.

last modified: 2026-12-02 17:15.

`RoutineCard` — экран подробностей рутины: правка имени, пульт флагов,
выбор расписания и напоминания, виды блоков, раздел следов, действия
удаления и дублирования. выдвигается `AppActions.openRoutine`.

**[`lib/features/routines/presentation/routine_flags.dart`](lib/features/routines/presentation/routine_flags.dart)** — интерфейс изображения и смены флагов рутины.

last modified: 2026-12-02 17:18.

`buildFlagSubs()` — созидает подчинённое управление пульта для флагов рутины
(срочность/авария/важность…).

**[`lib/features/routines/presentation/routine_plate.dart`](lib/features/routines/presentation/routine_plate.dart)** — компактная строка и плита рутины, употребляемая в списках и избрании.

last modified: 2026-12-02 21:35.

`RoutinePlate` — компактная плитка рутины для списка (имя, текущий блок,
быстрый пуск и стоп). указательные чипы (`_chip`: иконка и счёт) — один для
непустых следов, чья иконка и цвет отражают состояние чек-листа, и по
одному на каждый вид медиа, отверзающий `MediaViewer` на последнем файле
своего вида.

**[`lib/features/routines/presentation/timer_text.dart`](lib/features/routines/presentation/timer_text.dart)** — форматирует и являет значение таймера в интерфейсе рутины.

last modified: 2026-12-02 17:15.

`TimerText` — самоперерисовывающаяся подпись таймера (ччммсс), приводимая
AppTicker.

### `features/settings/`

#### `application/`

**[`lib/features/settings/application/operational_access.dart`](lib/features/settings/application/operational_access.dart)** — интерфейс настроек, состояния смены и операционных предпочтений.

last modified: 2026-12-02 17:15.

интерфейс `OperationalAccess` — что нужно иным функциям: `nextMediaIndex`,
`nextExportIndex`, `applySeriesMonth`, `setLastExportId`, `setLastRereadId`.

**[`lib/features/settings/application/operational_layer.dart`](lib/features/settings/application/operational_layer.dart)** — операционные настройки и состояние, включая тему, предпочтения интерфейса и поведение сменного таймера.

last modified: 2026-12-03 20:42.

`OperationalLayer extends ChangeNotifier implements OperationalAccess` —
центральное хранилище настроек и операционного состояния
(`operational_layer.json`). слагает `BortTime`, `FieldShiftState` для
каждого поля, `TimeSeries`, `DraftsStore`, `InstallStore`, `ThemeStore`.
являет геттеры палитры (`bg`, `fg`, `mid`, сигналы), язык, масштаб, флаг
леворучности, ночную/авто тему, ярлыки кнопок и настройки смены. опирающиеся
на журнал части: `attachJournal` + `_applySeriesEntry` воспроизводят записи
месяцев серий (`JournalType.actor/bort`); `tickBort()` на каждом тике
тикера; пуск и остановка смены (`stopShift`, запись границы дня
`_recordShiftDay`/`_recordBortDay`); `pulseBort`. не полная проекция —
большинство настроек сохраняются вне журнала. раскладка первого запуска:
`firstRunDone` (постоянный), `wasFirstLaunch` (преходящий) и
`_applyFirstLaunchLayout()` — вызываемый из `init()` и `resetCache()` —
развёртывают разделы управления и интерфейса единожды на установку; сброс
кэша восстанавливает раскладку первого запуска.

**[`lib/features/settings/application/providers.dart`](lib/features/settings/application/providers.dart)** — провайдер операционного слоя.

last modified: 2026-12-02 17:15.

`operationalLayerProvider`.

#### `data/`

**[`lib/features/settings/data/bort_file.dart`](lib/features/settings/data/bort_file.dart)** — сохраняет операционные настройки и сопряжённое состояние Bort в JSON.

last modified: 2026-12-02 17:15.

`BortFile` — атомарная загрузка и сохранение JSON операционных настроек с
отложенным таймером сохранения.

**[`lib/features/settings/data/drafts_store.dart`](lib/features/settings/data/drafts_store.dart)** — сохраняет незавершённые текстовые черновики отдельно от записей журнала.

last modified: 2026-12-02 17:15.

`DraftsStore` — незаконченные текстовые черновики, ключуемые объектом и
слотом, плюс отметки отправки; сохраняются отдельно от опирающихся на
журнал следов.

**[`lib/features/settings/data/install_store.dart`](lib/features/settings/data/install_store.dart)** — хранит идентичность установки и метаданные первого запуска, употребляемые исходными ключами архивов.

last modified: 2026-12-02 17:15.

`InstallStore` — идентичность устройства (`deviceId` чрез
device_info_plus, `firstRunUnixSec`) и монотонные счётчики
(`nextMediaIndex`, `nextExportIndex`), употребляемые при вывозе и наречении
вложений.

**[`lib/features/settings/data/json_time_series_repository.dart`](lib/features/settings/data/json_time_series_repository.dart)** — JSON-адаптер сохранения итогов временных рядов.

last modified: 2026-12-02 17:15.

`JsonTimeSeriesRepository` — атомарное сохранение JSON для документа серий.

**[`lib/features/settings/data/theme_store.dart`](lib/features/settings/data/theme_store.dart)** — загружает и хранит предпочтения темы.

last modified: 2026-12-02 17:15.

`ThemeStore` — разрешает палитры (по умолчанию и свои, день и ночь),
переносит устаревшие цветовые ключи, `colorToHex`. питает геттеры палитры
`OperationalLayer`.

#### `domain/`

**[`lib/features/settings/domain/bort_time.dart`](lib/features/settings/domain/bort_time.dart)** — операционные расчёты границ времени и дней.

last modified: 2026-12-02 17:15.

`BortTime` — непрерывные «бортовые» (на дежурстве) часы: `pulse()` отмечает
деятельность, `tick()` накапливает активную секунду, `stopNow()`,
`checkDayBoundary()` закрывает день, `dayStartBefore(now)` помощник
полуночи; состояние JSON, `reset()`.

**[`lib/features/settings/domain/field_shift_state.dart`](lib/features/settings/domain/field_shift_state.dart)** — состояние смены, сопряжённое с полем.

last modified: 2026-12-02 17:15.

`FieldShiftState` — состояние смены для одного поля: включение/выключение,
время начала, накопленные секунды, отметка правки; круговой обмен JSON.

**[`lib/features/settings/domain/shift_accounting.dart`](lib/features/settings/domain/shift_accounting.dart)** — чистые расчёты прошедших секунд смены и суточных итогов.

last modified: 2026-12-02 17:15.

чистая математика смены: `ShiftDailyTotal(dayStart, seconds)`;
`ShiftAccounting` — `secondsAt()` живое значение, `closeDay()` рассекает
текущую смену на границе дня с предохранителем `_capDay`.

**[`lib/features/settings/domain/time_series.dart`](lib/features/settings/domain/time_series.dart)** — модель временных рядов и месячных итогов и операции сложения.

last modified: 2026-12-02 17:15.

`TimeSeries` — история месячных итогов по полям (секунды борт и смены за
день): `addDay`, `daysFor`, `lastMonth`, `pruneBefore`, отложенное
сохранение; `MonthTotals`.

**[`lib/features/settings/domain/time_series_repository.dart`](lib/features/settings/domain/time_series_repository.dart)** — интерфейс хранения данных временных рядов.

last modified: 2026-12-02 17:15.

порт `TimeSeriesRepository` — загрузка и сохранение документа серий.

#### `presentation/`

**[`lib/features/settings/presentation/action_dialog.dart`](lib/features/settings/presentation/action_dialog.dart)** — являет и правит операционные действия истории времени и серий.

last modified: 2026-12-02 17:15.

`showTimeHistory()` — диалог истории учёта времени: сетки дней по месяцам из
`TimeSeries` (`_SeriesUi`), живые значения смены и борта.

**[`lib/features/settings/presentation/rubka_appearance.dart`](lib/features/settings/presentation/rubka_appearance.dart)** — управление темой и масштабом.

last modified: 2026-12-02 17:18.

`RubkaAppearance` — панель внешнего вида: выбор темы, свои цвета, ползунок
масштаба, переключатели ночи и авто, выбор языка.

**[`lib/features/settings/presentation/rubka_columns.dart`](lib/features/settings/presentation/rubka_columns.dart)** — общие средства раскладки для разделов и столбцов Rubka.

last modified: 2026-12-02 17:15.

`RubkaColumns` / `RubkaSectionDivider` — каркас двухколоночной раскладки для
панелей Rubka.

**[`lib/features/settings/presentation/rubka_control.dart`](lib/features/settings/presentation/rubka_control.dart)** — управление таймером, сменой и иным операционным поведением.

last modified: 2026-12-02 17:18.

`RubkaControl` — панель управления: строка смены, действия журнала, ссылки на
иные панели Rubka.

**[`lib/features/settings/presentation/rubka_interface.dart`](lib/features/settings/presentation/rubka_interface.dart)** — язык и предпочтения интерфейса и раскладки.

last modified: 2026-12-02 20:49.

`RubkaInterface` — `ConsumerWidget`, являющий раздел интерфейса Rubka; каждый
выбор пишется обратно чрез обратный вызов `onSet(key, value)`. содержит
выбор языка (`ru`, `en`), тики слотов по умолчанию (`prep`, `transit`,
`work`, `idle`, `closeout`), выбор силы гаптики и по строке на каждую
настройку интерфейса, объявленную `OperationalLayer.settingTypes` (текстовое
поле для значений `string`, выбор для прочих). строки употребляют
`RubkaColumns`, `HelpLabel`, `Pult` и `PultTick` и следуют леворучной
раскладке.

**[`lib/features/settings/presentation/rubka_permissions.dart`](lib/features/settings/presentation/rubka_permissions.dart)** — состояние разрешений и средства управления ими.

last modified: 2026-12-02 17:15.

`RubkaPermissions` — состояние разрешений платформы и запрос (оповещения,
местоположение), строки `_PermEntry`.

**[`lib/features/settings/presentation/shift_row.dart`](lib/features/settings/presentation/shift_row.dart)** — строка сменного таймера и её управление пуском, остановкой и временем.

last modified: 2026-12-02 17:15.

`ShiftRow` — живая строка сменного таймера с управлением пуском и остановкой
и ручной правкой.

### `features/traces/`

#### `application/`

**[`lib/features/traces/application/providers.dart`](lib/features/traces/application/providers.dart)** — провайдеры состояния и сохранения следов и доступа к геолокации.

last modified: 2026-12-02 17:15.

`traceLayerProvider`, `traceRepositoryProvider` (`JsonTraceRepository`),
`geoRepositoryProvider` (`GeolocatorGeoRepository`).

**[`lib/features/traces/application/trace_access.dart`](lib/features/traces/application/trace_access.dart)** — обращённый к потребителям интерфейс состояния и операций следов.

last modified: 2026-12-03 20:42.

интерфейс `TraceAccess` — договор созидания и правки: `createText`,
`createChecklist`, `updateItems`, `attachFile` (каждый дописывает запись
журнала).

**[`lib/features/traces/application/trace_layer.dart`](lib/features/traces/application/trace_layer.dart)** — проекция следов, обновления журнала, правка следов и пунктов и связи с объектами и полями.

last modified: 2026-12-05 21:00.

`TraceLayer extends ChangeNotifier implements TraceAccess` — проекция журнала
для следов (тип `trace`). `_applyEntry` воспроизводит
create/attach_file/update_items и отвергает неведомые действия явно
(мёртвое письмо вместо молчаливого пустого следа). индексы: по объекту
(`attachedTo`), по полю (`attachedToField`, `traceCountForField`), по слоту
(`findFirstBySlot`, `findFirstByKindSlot`), имена медиа
(`attachedMediaNames`). изменяющие методы: `createText`, `createChecklist`,
`updateText`, `updateItems`, `attachFile` (медиафайл сохраняется чрез
хранилище, соответствие регистрируется в журнале), `removeFile`,
`copyForParent` (употребляется при дублировании рутины). снимок
`trace_layer.json`; содержимое медиа живёт файлами, никогда в телах журнала.

**[`lib/features/traces/application/trace_repository.dart`](lib/features/traces/application/trace_repository.dart)** — модель снимка и кэша следов и интерфейс хранения.

last modified: 2026-12-02 17:15.

порт `TraceRepository` + `TraceCache` (следы + положение журнала).

#### `data/`

**[`lib/features/traces/data/geo_repository.dart`](lib/features/traces/data/geo_repository.dart)** — интерфейс доступа к геолокации и опирающееся на платформу осуществление.

last modified: 2026-12-02 17:15.

порт `GeoRepository` — `watchPosition()`, `currentPosition()`,
`searchAddress()`. `GeolocatorGeoRepository` — на geolocator, лениво
запрашивает разрешение, разбирает результаты placemark в `GeoAddress`.

**[`lib/features/traces/data/json_trace_repository.dart`](lib/features/traces/data/json_trace_repository.dart)** — читает и пишет местный JSON-снимок следов.

last modified: 2026-12-02 17:15.

`JsonTraceRepository` — атомарная загрузка и сохранение `trace_layer.json` с
положением журнала; повреждение → пустой кэш + лог.

#### `domain/`

**[`lib/features/traces/domain/geo_location.dart`](lib/features/traces/domain/geo_location.dart)** — модели значений координат и адреса.

last modified: 2026-12-02 17:18.

`GeoCoordinates` (широта/долгота), `GeoAddress` (имя для отображения +
координаты).

**[`lib/features/traces/domain/trace.dart`](lib/features/traces/domain/trace.dart)** — модели следа, пункта чек-листа и метаданных медиа, а также идентификаторы видов.

last modified: 2026-12-02 17:15.

модели следов. `TraceKind` — `text`/`checklist`. `MediaKind` — `audio`,
`photo`, `video`, `geo`, `file` (`all`). `Trace` — id, kind, `slot`
(поименованная точка прикрепления на объекте, например блок рутины), текст,
`items` (строки чек-листа), `parents`/`children` (связи объектов), `files`
(записи медиа), `fieldParents`, `deleted` надгробие. `TraceItem` — строка
чек-листа с отметкой выполнения и собственными связями родитель/потомок.
`TraceFile` — один сохранённый медиафайл (путь, вид медиа, необязательные
геокоординаты и адрес). круговой обмен JSON у всех.

#### `presentation/`

**[`lib/features/traces/presentation/trace_field.dart`](lib/features/traces/presentation/trace_field.dart)** — область ввода текста, чек-листа и медиа и действия, встраиваемые в виды рутины.

last modified: 2026-12-03 20:42.

`TraceField` — раздел следов, прикреплённый к рутине либо карточке:
перечисляет следы по слоту, отверзает чек-лист, медиа и текстовые редакторы.
`TraceFieldActionsController` + `TraceFieldActions` — пультовый кластер для
добавления следов (фото, видео, звук, место, файл, текст, чек-лист).

**[`lib/features/traces/presentation/trace_media_row.dart`](lib/features/traces/presentation/trace_media_row.dart)** — встроенное изображение и отверзание вложений следа.

last modified: 2026-12-02 17:18.

`TraceMediaRow` — горизонтальная полоса миниатюр медиа следа.

##### `presentation/screens/`

**[`lib/features/traces/presentation/screens/checklist_screen.dart`](lib/features/traces/presentation/screens/checklist_screen.dart)** — экран правки чек-листа.

last modified: 2026-12-02 17:15.

`ChecklistScreen` — полноэкранный редактор чек-листа: добавление, правка,
переключение и удаление пунктов, вложенные отношения пунктов, сохраняется
чрез `updateItems`.

**[`lib/features/traces/presentation/screens/geo_picker.dart`](lib/features/traces/presentation/screens/geo_picker.dart)** — выбор места на карте и созидание геоприложения.

last modified: 2026-12-02 17:18.

`showGeoPicker()` — экран карты для геоследов: живое положение чрез
`GeoRepository`, источники плиток (`_TileSource`, переключаемые), карта с
панорамированием и масштабом (`GeoMapPreview`), поиск адреса, сохраняет
медиафайл `geo`.

**[`lib/features/traces/presentation/screens/media_viewer.dart`](lib/features/traces/presentation/screens/media_viewer.dart)** — просмотр и проигрывание медиа следа.

last modified: 2026-12-02 17:18.

`MediaViewer` — полноэкранный просмотрщик медиа следа (фото, видео, звук,
место) с навигацией по файлам следа.

**[`lib/features/traces/presentation/screens/windows_camera_capture.dart`](lib/features/traces/presentation/screens/windows_camera_capture.dart)** — специфичный для Windows снимок с камеры и адаптер.

last modified: 2026-12-02 17:18.

`captureWindowsCamera()` — диалог снимка с камеры только для Windows
(источник кадров камеры win32), возвращающий `XFile`; запасной путь для
фото- и видеосъёмки там, где мобильные выборщики отсутствуют.

##### `presentation/services/`

**[`lib/features/traces/presentation/services/audio_dialog.dart`](lib/features/traces/presentation/services/audio_dialog.dart)** — управление записью звука, употребляемое выборщиком медиа.

last modified: 2026-12-02 17:18.

`showAudioDialog()` — запись звука (плагин record) с уровнемером, затем
приложение как файл следа `audio`.

**[`lib/features/traces/presentation/services/media_picker.dart`](lib/features/traces/presentation/services/media_picker.dart)** — является выбор медиа и прилагает избранное либо снятое к следу.

last modified: 2026-12-02 17:15.

`showMediaPicker()` — единая точка выбора и приложения: циклы фото и видео
(множественный выбор), выбор файла, направление к камере; каждый избранный
файл идёт чрез `TraceAccess.attachFile`.

## `shared/`

### `shared/application/`

**[`lib/shared/application/app_actions.dart`](lib/shared/application/app_actions.dart)** — сквозные действия приложения, являемые экранам, вроде отверзания и вывоза рутин и освежения состояния.

last modified: 2026-12-02 17:15.

`AppActions` — связка обратных вызовов уровня приложения, публикуемых
`main.dart`: `refresh`, `reloadI18n`, `openRoutine`, `exportRoutine`,
`afterJournalReset`. `appActionsProvider` — обнуляемый `StateProvider`,
к которому обращаются виджеты.

**[`lib/shared/application/downloads.dart`](lib/shared/application/downloads.dart)** — сохраняет порождённые файлы и текст в место выгрузок платформы.

last modified: 2026-12-02 17:18.

сохраняет изделия вывоза в каталог `Downloads/polyrutina`:
`saveFileToDownloads(File)`, `saveTextToDownloads(name, text)`, оба
возвращают `SavedDownload(name, location)`; `_availableTarget` избирает
бесстолкновительное имя.

**[`lib/shared/application/format.dart`](lib/shared/application/format.dart)** — общие типы и средства форматирования, употребляемые представлением.

last modified: 2026-12-02 17:18.

форматировщики, осведомлённые о локали и принимающие функцию `Translate`:
`fmtDate`, `fmtDateFull`, `fmtTime`, `fmtEditable`/`parseEditable`
(правимый текст даты и времени), `fmtNoticeTime`/`parseNoticeTime`
(упреждение напоминания), `weekdayKey`.

**[`lib/shared/application/haptics.dart`](lib/shared/application/haptics.dart)** — приводит настроенную силу гаптического отклика чрез платформенные API Flutter.

last modified: 2026-12-02 19:24.

`triggerHapticFeedback(intensity)` — отображает уровень силы приложения в
гаптический отклик платформы.

**[`lib/shared/application/navigation_provider.dart`](lib/shared/application/navigation_provider.dart)** — держит избранную коренную закладку.

last modified: 2026-12-02 17:18.

`selectedTabProvider` / `SelectedTabController` — текущий индекс коренной
закладки.

**[`lib/shared/application/provider_read.dart`](lib/shared/application/provider_read.dart)** — малое средство чтения провайдеров из контекста сборки.

last modified: 2026-12-02 17:15.

`readProvider(context, provider)` — однократное чтение Riverpod из
`BuildContext` для простых обратных вызовов.

### `shared/presentation/`

**[`lib/shared/presentation/app_layout.dart`](lib/shared/presentation/app_layout.dart)** — общие ограничения раскладки и размеры экрана уровня приложения.

last modified: 2026-12-02 17:15.

`appScreenMaxWidth(side)` — ограничивает ширину коренного содержимого на
широких экранах.

**[`lib/shared/presentation/bort_metrics.dart`](lib/shared/presentation/bort_metrics.dart)** — масштабируемые метрики интерфейса, текстовые роли и размеры стилей, производные от настроек Bort.

last modified: 2026-12-02 18:11.

масштабная система. перечисление `BortTextRole` (коэффициент шрифта для
роли) и `BortMetrics`: `calculateSide()` выводит базовую сторону квадрата из
платформы и масштаба приложения; `fontSizeForSide()`, `textScaleForSide()`,
`unit(factor)`; `normalizeTextTheme()` переписывает текстовую тему Material
в один размер шрифта.

**[`lib/shared/presentation/control_row.dart`](lib/shared/presentation/control_row.dart)** — обёртка раскладки для рядов пультовых средств управления.

last modified: 2026-12-02 17:15.

`ControlRow` — горизонтальный ряд круглых пультовых средств управления с
увеличением; `ControlRow.reserve()` вычисляет место, занимаемое средством
у края экрана (употребляется при врезе заголовков); `PultScope` проводит
размер стороны вниз по дереву; `_enlarge` временно увеличивает средство
для отклика.

**[`lib/shared/presentation/frame.dart`](lib/shared/presentation/frame.dart)** — общие определения рамки и стиля.

last modified: 2026-12-02 17:15.

`FrameStyle(color, width)` — общий стиль рамки с обводкой, разрешаемый из
текущей палитры.

**[`lib/shared/presentation/help_label.dart`](lib/shared/presentation/help_label.dart)** — представление ярлыка справки и сведений.

last modified: 2026-12-02 17:18.

`HelpLabel` — встроенный ярлык, отверзающий диалог справки.

**[`lib/shared/presentation/stub_tab.dart`](lib/shared/presentation/stub_tab.dart)** — виджет-заполнитель для неполных либо неупотребляемых закладок.

last modified: 2026-12-02 17:18.

`StubTab` — заменитель экрана для неосуществлённой закладки.

#### `shared/presentation/pults/`

**[`lib/shared/presentation/pults/pulse.dart`](lib/shared/presentation/pults/pulse.dart)** — визуальный пульс и отклик взаимодействия с пультом.

last modified: 2026-12-02 17:18.

`Pulse` — анимированное пульсирующее кольцо поверх недавно затронутого
средства управления.

**[`lib/shared/presentation/pults/pult_core.dart`](lib/shared/presentation/pults/pult_core.dart)** — модель пульта, состояние и область, базовый виджет и поведение средства управления.

last modified: 2026-12-02 19:20.

модель пульта (круглое радиальное средство управления): `PultSpec` —
описание одного средства (иконка, ярлык, касание, необязательные потомки
`subs`/`subsBuilder`/`longSubs`, избранное состояние); `PultState extends
ChangeNotifier` — общее состояние раскладки (базовая сторона, подтверждение
средства чрез `setConfirming`); `PultScope` InheritedNotifier для проведения
его вниз; `PultSheetScope` для местного состояния листа.

**[`lib/shared/presentation/pults/pult_sheet.dart`](lib/shared/presentation/pults/pult_sheet.dart)** — листовое представление групп пультовых действий.

last modified: 2026-12-02 17:18.

`showPultSheet()` — являет набор средств `PultSpec` плавучим листом с
собственной радиальной раскладкой; защищает от двойного отверзания.

**[`lib/shared/presentation/pults/pult_tick.dart`](lib/shared/presentation/pults/pult_tick.dart)** — компактное пультовое средство для действий тика и таймера.

last modified: 2026-12-02 17:18.

`PultTick` — компактное пультовое средство пуска и остановки смены и
таймера.

**[`lib/shared/presentation/pults/root_pult.dart`](lib/shared/presentation/pults/root_pult.dart)** — коренной навигационный пульт и модель закладки.

last modified: 2026-12-02 17:18.

`RootTabItem` (иконка + ключ ярлыка) и `RootPult` — угловая радиальная
кнопка, отверзающая лист коренных закладок.

#### `shared/presentation/widgets/`

**[`lib/shared/presentation/widgets/block.dart`](lib/shared/presentation/widgets/block.dart)** — складной раздел и блок, употребляемый экранами функций.

last modified: 2026-12-02 17:18.

`Block` — озаглавленный блок содержимого в рамке, употребляемый по всем
экранам (заголовок, отступы, осведомлённость о палитре).

**[`lib/shared/presentation/widgets/bort_field.dart`](lib/shared/presentation/widgets/bort_field.dart)** — оформленное правимое либо только для чтения текстовое поле по метрикам Bort.

last modified: 2026-12-02 17:15.

`BortField` — тематизированное текстовое поле с отложенным приложением:
`onChanged` живого обратного вызова, `onCommit` сохраняет при потере фокуса
и подаче, `onSubmitted` для явной подачи; обрабатывает внешние обновления
значения чрез `didUpdateWidget`.

**[`lib/shared/presentation/widgets/confirm_dialog.dart`](lib/shared/presentation/widgets/confirm_dialog.dart)** — общий диалог подтверждения.

last modified: 2026-12-02 17:18.

`showConfirm()` — диалог да/нет, возвращающий `Future<bool>`.

**[`lib/shared/presentation/widgets/dialog_frame.dart`](lib/shared/presentation/widgets/dialog_frame.dart)** — общий каркас диалога, заголовка и окна фиксированного списка.

last modified: 2026-12-02 17:18.

`DialogFrame` — общая оболочка диалога (заголовок, обрамлённое тело,
палитра); `DialogTitle` — заголовок; `FixedListViewport` для непрокручиваемого
размера списка внутри диалогов.

**[`lib/shared/presentation/widgets/link_text.dart`](lib/shared/presentation/widgets/link_text.dart)** — оформленный компонент текстовой ссылки.

last modified: 2026-12-02 17:18.

`LinkText` — нажимаемая оформленная текстовая ссылка.

**[`lib/shared/presentation/widgets/notice_dialog.dart`](lib/shared/presentation/widgets/notice_dialog.dart)** — общий диалог сведений.

last modified: 2026-12-02 18:11.

`showNotice()` — диалог сведений.

**[`lib/shared/presentation/widgets/progress_dialog.dart`](lib/shared/presentation/widgets/progress_dialog.dart)** — диалог хода работы и маркер и состояние хода.

last modified: 2026-12-02 17:18.

`ProgressToken extends ChangeNotifier` — работник сообщает `report(0..1)` и
`cancel()`; `ProgressDialog` являет его. употребляется вывозом, ввозом и
уплотнением. `setIndeterminate(bool)` переключает диалог в крутилку, пока
итог неведом (фазы ввоза архива, удаление всего).

**[`lib/shared/presentation/widgets/screen_header.dart`](lib/shared/presentation/widgets/screen_header.dart)** — многократно используемый заголовок экрана.

last modified: 2026-12-02 17:18.

`ScreenHeader` — строка заголовка экрана с пультовым кластером (включая
необязательный `exitLongSubs`), резервирующая место под коренной пульт.

**[`lib/shared/presentation/widgets/wheel_picker.dart`](lib/shared/presentation/widgets/wheel_picker.dart)** — многократно используемый колесовый выборщик, включая столбцы выбора длительности и даты и времени.

last modified: 2026-12-02 17:18.

колесовые выборщики: `WheelValuePicker` (общий), `WheelColumn` (значения +
необязательный форматер), статические `WheelValuePicker.showDurationWheelPicker`
и `showDateWheelPicker` диалоги, а также каркас диалога.

## `tools/`

точки входа на Dart единственно разработчику; с приложением не поставляются.
каталог не предан закреплению, посему времена изменения суть единственная
его история.

**[`tools/pisar/pisar.dart`](tools/pisar/pisar.dart)** — точка входа и конвейер породителя испытательных данных pisar.

last modified: 2026-12-09 00:12.

устрояет слои, проводит исторический курсор сквозь них, внедряет отказы,
записывает DLO, уплотняет, вывозит и проверяет, что вывезенный ZIP ввозится
чисто в свежую базу. запускается `flutter test tools/pisar/pisar.dart`;
доводы приходят из `PISAR_ARGS`. `runGenerator(args)` — конвейер;
`resolveArgs()` — читает `PISAR_ARGS`. `_verifyImport({zipPath, originKey,
verifyDir, verbose})` — ввозит ZIP чрез `ArchiveImportService` в свежую базу
и терпит неудачу при ошибках ввоза, несовпадении числа строк с ZIP, пустом
имени рутины либо пустой проекции следов. `_PisarPathProvider` — каталог
документов на прогон; `_StubIdentity` — заглушка идентичности с общим ключом
происхождения; `_ZipReader`, `_TempMediaRepo` — встроенные порты ввоза;
`_buildGenParams`, `_buildGolden`, `_buildReport`, `_countZipEntries`,
`_looksLikePisarOutput` — средства отчёта и выхода.

**[`tools/pisar/pisar_smoker.dart`](tools/pisar/pisar_smoker.dart)** — трёхпроходная дымовая оснастка для pisar.

last modified: 2026-12-09 00:13.

проходы: `clean` (без внедрений; уплотнение и круговой прогон чрез
`ArchiveImportService` приложения), `raw` (тот же план без уплотнения, ZIP
сохраняется для осмотра; по желанию чрез `PISAR_KEEP_RAW`), `dirty` (с
внедрениями; проверяет, что DLO порождается и уплотнение не срывается на
спорных отказах). запускается `flutter test tools/pisar/pisar_smoker.dart`;
параметры `PISAR_SEED`, `PISAR_K`, `PISAR_ENTRIES`, `PISAR_COMPACTIONS`,
`PISAR_OUT`, `PISAR_KEEP_RAW`. состояние делится с `pisar.dart` чрез
`pisar_state.json`, посему проходы резервируют непересекающиеся окна `seq`.
`runSmoke()` — ведущий; `_boot(root, originKey)` — фабрика оснастки: свежая
база над частным файлом SQLite, заглушка идентичности и производное
соединение слоёв (`_PisarFixture` держит конкретные слои; без
`journal.start()`, план ведёт каждую запись синхронно). `_runPass(...)` —
устроение, резерв `seq`, план, сохранение снимков, необязательное внедрение,
необязательное уплотнение, вывоз, запись `golden.json` и необязательная
проверка; `_verifyRoundtrip(...)` — ввозит ZIP в свежую базу и проверяет,
что каждая запись ложится новой строкой; `_writePassGolden(...)` — опорный
файл для прохода.

**[`tools/pisar/pisar_config.dart`](tools/pisar/pisar_config.dart)** — коэффициентная настройка породителя.

last modified: 2026-12-08 23:01.

`PisarConfig` — масштабный коэффициент `k` (лог-линейно по 1, 10, 100, 1000)
приводит как горизонт (`timeSpanDays`), так и плотностные квоты (корни
полей, ветви и глубина; рутины; следы по видам; внедряемые отказы по видам;
медиа; конфликты импорта; отказы DLO; циклы уплотнения); `journalEntries`,
коли положительно, ограничивает общее число строк. также несёт темп машины
времени (`userTapSec`, `userShiftMin`, `userOffMin`), переключатели вывоза,
`locale` и флаги прогона. `estimatePisarEntries(cfg)` — грубая оценка числа
строк; `scaleConfigToTarget(cfg, target)` — масштабирует квоты к целевому
числу строк, сохраняя `k`.

**[`tools/pisar/pisar_state.dart`](tools/pisar/pisar_state.dart)** — постоянное состояние, разделяемое породителем и дымовой оснасткой.

last modified: 2026-12-08 19:04.

`PisarState` — `originKey`, `seq` (последнее потреблённое значение
последовательности), `coefficients` (карта за последним порождением) и
`generation`; `nextGeneration(...)` продвигает последовательность, посему
прогоны и проходы никогда не делят окно `seq`. `stateFile()` —
`tools/pisar/pisar_state.json`, разрешаемый относительно текущего рабочего
каталога; `loadOrCreateState(...)` — загружает его либо пишет свежее
(`PISAR_RESET_STATE=1` принуждает к свежему); `saveState(...)` — атомарная
запись чрез временный файл.

**[`tools/pisar/pisar_vocab.dart`](tools/pisar/pisar_vocab.dart)** — словарь породителя: по мотивам «Пикника на обочине», встроен в Dart, а не загружается из JSON.

last modified: 2026-12-08 19:06.

`NoteLength {short, medium, long}` и `PisarVocab` — имена коренных зон
(`roots`), ключуемые слотом тексты заметок в трёх ярусах длины
(`slotTextsShort`, `slotTextsMedium`, `slotTextsLong`) и сюжетные нити,
отображающие каждый слот в список событий; `pickNote(rng, slot, length)` и
`pickPlotNote(rng, plot, slot)` черпают из них.

**[`tools/pisar/pisar_cursor.dart`](tools/pisar/pisar_cursor.dart)** — исторический курсор и машина состояний смены и отдыха.

last modified: 2026-12-09 00:10.

`PisarCursor` — проводит окно от `baseTime - spanDays` дней до `baseTime`:
`start()` ставит его в начало и отверзает первую смену; `next()` возвращает
`CursorMoment` (`at`, `phase`, `shiftStarted`, `shiftEnding`) либо null по
исчерпании горизонта. касания разнесены на 1..`tapSec` секунд, смены длятся
до `shiftMin` минут, отдых — до `offMin` минут; метки времени строго
возрастают. `deterministicBaseTime(seed)` — конец горизонта, взятый с
текущих стенных часов, дабы порождённая история заканчивалась сегодня.

**[`tools/pisar/pisar_actions.dart`](tools/pisar/pisar_actions.dart)** — таблица действий: каждый вид действия, его вес и предикат, решающий, применимо ли оно ныне.

last modified: 2026-12-08 23:32.

`PisarActionKind` — структурные (поля, рутины, следы), временные (блоки,
завершение, расписание, напоминания) и правительные действия; `PlanRoutine`,
`PlanTrace`, `PisarPlanState` — снимок плана, который читают предикаты;
`PisarActionSpec` — одна строка (вид, вес, предикат); `PisarActionTable` —
веса относительны и перенормируются по применимым видам;
`hasRunningRoutine(state)` — есть ли хотя бы одна рутина в движении.

**[`tools/pisar/pisar_plan.dart`](tools/pisar/pisar_plan.dart)** — исполнитель: проводит одно полное порождение против набора живых слоёв.

last modified: 2026-12-09 00:12.

`PisarPlan` — `run()` сеет корни полей и проводит курсор до конца горизонта.
каждый вид действия имеет одну ветвь исполнителя, вызывающую соответственный
изменяющий метод прикладного слоя с исторической меткой времени и
обновляющую `PisarPlanState`, дабы предусловия таблицы оставались точными.
исполнитель берёт конкретные слои, ибо некоторые действия (`startBlock`,
`createNode`, `createChecklist`) живут лишь на осуществлениях.

**[`tools/pisar/pisar_injections.dart`](tools/pisar/pisar_injections.dart)** — внедрения отказов, мёртвых писем, конфликтов импорта и DLO.

last modified: 2026-12-08 22:53.

`injectFailures(...)` — одна спорная строка журнала на единицу `errorsByType`;
`recordDeadLetters(...)` — мёртвые письма для первых `dloFailureCount`
внедрённых отказов (идемпотентный upsert); `injectImportConflicts(...)` —
клонирует идентичность существующей строки с расходящимся телом чрез
`insertImported`, так что хранилище фиксирует конфликт; `writeDlo(...)` —
`dlo.json` с неразрешёнными отказами проекций и конфликтами импорта,
записанный до уплотнения; `runInjections(...)` — весь проход, который затем
разрешает внедрённые конфликты как `keep_existing`, дабы уплотнение не было
заблокировано. `InjectedFailure`, `PisarInjectionReport` — типы результатов.

**[`tools/pisar/pisar_export.dart`](tools/pisar/pisar_export.dart)** — вывозной проход породителя.

last modified: 2026-12-08 23:49.

`PisarExportReport` — пути записанных изделий, null где пропущено;
`exportJournalCopy(...)` — пишет ZIP-копию журнала (манифест, события NDJSON,
индекс медиа, файлы медиа и `gen-params.json`, когда есть) с рыхлыми
копиями рядом для осмотра, плюс заготовку состояния `data.json`, когда
запрошено; `readJournalCopy(zipPath)` — читает ZIP обратно чрез строгий
декодер приложения: null при отсутствии, бросает при повреждении.

## с чего начать

- для начального устроения приложения и навигации верхнего уровня начинать с
  [`lib/main.dart`](lib/main.dart).
- для доменного правила начинать с `domain/` той функции, затем следовать её
  слою и испытаниям.
- для сохранения идти от порта хранилища функции в `application/` к его
  осуществлению в `data/`.
- для пути пользователя употреблять [`UI_FLOWS.md`](UI_FLOWS.md), затем
  отверзать связанный экран представления.
- для общих границ и потока данных и журнала употреблять
  [`ARCHITECTURE.md`](ARCHITECTURE.md).
- для порождения испытательного журнала вручную запускать
  [`tools/pisar/pisar_smoker.dart`](tools/pisar/pisar_smoker.dart); параметры
  см. в его шапке.