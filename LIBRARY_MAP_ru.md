[версия на английском](LIBRARY_MAP.md)

опись рассмотрена: 2026-12-06. сей путеводитель описывает каждый нынешний файл под `lib/` и папку `tools/`: его назначение, затем роль, главные типы и основные члены. он есть пособие для навигации, а не замена чтению осуществления и испытаний. при добавлении, удалении либо перемещении исходных файлов соответственный раздел подлежит обновлению.

всякая статья несёт базу `последнее изменение`,— время файла в рабочем дереве, записанное при описи. прогон изменений сверяет сии базы с нынешними временами файла; выгрузка либо клон сбрасывают времена, посему база значима лишь в пределах одного рабочего дерева.

**общий обзор.**

- `lib/main.dart` — устроение приложения, начальное устроение, корневая навигация и обращённые к платформе действия приложения.
- `lib/core/` — инфраструктура, общая для функций: журнал и база данных, общие провайдеры, тикер, локализация и оповещения.
- `lib/features/` — возможности изделия, устроенные по функциям и слоям.
- `lib/shared/` — многократно используемые пособия и средства интерфейса, не принадлежащие одной функции.
- `tools/` — точки входа на Dart, назначенные единственно разработчику; с приложением не поставляются.
- `lib/.gitignore` — правила исключения для файлов, созидаемых под `lib/`.

большинство каталогов функций пользуются `domain/` для моделей и правил, `application/` для операций, состояния и портов функции, `data/` для осуществлений сохранения либо сопряжения, `presentation/` для экранов и виджетов. функция может опускать слои, коих не требует; например, `days` ныне имеет код представления, читающий прикладное состояние иных функций.

**точка входа приложения.**

**`lib/main.dart`** — запускает Flutter и Riverpod, совершает начальное устроение ядра и слоёв функций, ведёт три корневые закладки, направляет в карточки рутин и согласует оповещения и поступающие архивы.

последнее изменение: 2026-12-03 20:42.

Устроение приложения и корневая оболочка.

- `PolyRutinaApp` — корневой виджет. `_init()` запускает слои в порядке зависимостей: журнал → слой борта → следы → поля (создаёт корневое поле) → рутина (выполняет `migrateFieldParents`) → привязывает слой борта к журналу, запускает насос журнала. При ошибке показывает экран ошибки.
- Ведёт жизненный цикл: при приостановке сохраняет все слои и ставит тикер на паузу; при возобновлении восстанавливает тикер, системную яркость и отложенные действия оповещений.
- Маршрутизирует корневые вкладки (рутины / дни / рубка), раскрывает `RoutineCard` поверх вложенного навигатора, привязывает Back/Escape/ПКМ к одному обработчику возврата.
- Применяет тему из слоя борта через сигнатуру палитры (`_computeBortSignature`), перезагружает `I18n` при смене языка, поддерживает левостороннюю раскладку через глобальный переворот `Directionality`.
- Слушает EventChannel `polyrutina/incoming_archives` (точка приёма Android) и передаёт пути в `incomingArchivePathsProvider`.
- `RootPult` + `showPultSheet` рисуют корневой переключатель вкладок; `_waitingScreen` показывает значок и случайную локализованную лозунг во время старта.
- `_OverdueSchedulerImpl` — реализация `OverdueScheduler` поверх `NotificationService`; сериализует обновления оповещений через хвост будущего, дабы старые сигналы не накладывались.

**`core/`.**

**`core/application/`.**

**`lib/core/application/notification_service.dart`** — начальное устроение платформенных оповещений, расписание и доступ к действиям и полезной нагрузке оповещений.

последнее изменение: 2026-12-02 21:16.

Статический мост к платформенным оповещениям (`flutter_local_notifications` на Android, `win_toast` на Windows). Два канала: беззвучный `ongoing` (текущая рутина/смена) и звуковой `overdue`. Главные члены: `init()`, `showOverdue`/`scheduleOverdueNotice`/`cancelOverdueNotice` (по рутине, диапазон ID `200000+`), постоянные уведомления рутины/смены, `payloadNotifier` (полезная нагрузка нажатия), `consumePendingAction()` (кнопки действий оповещений, напр. `stop_shift`/`stop_routine`), `cancelShift`/`cancelRoutine`. На Windows используются таймеры и вычитание по сигнатуре, так как тосты не постоянны.

**`lib/core/application/providers.dart`** — общеприкладные провайдеры базы данных, хранилища и слоя журнала, а также тикера.

последнее изменение: 2026-12-03 20:42.

Ядровые Riverpod-провайдеры: `appDbProvider` (Drift `AppDb`),
`journalRepositoryProvider` (`DriftJournalRepository`),
`journalLayerProvider` (`JournalLayer`), `tickerProvider` (`AppTicker`).

**`lib/core/application/ticker.dart`** — общий периодический источник такта для зависимого от времени интерфейса и операционного состояния.

последнее изменение: 2026-12-02 17:15.

`AppTicker extends ChangeNotifier` — единственный периодический таймер, тики которого уведомляют слушателей; `pause()`/`resume()` следуют за жизненным циклом приложения. Движет учёт смены/таймера в слое борта.

**`core/data/`.**

**`lib/core/data/atomic_json.dart`** — пишет JSON посредством атомарной замены, дабы снимки не оставались написанными вполовину.

последнее изменение: 2026-12-03 20:42.

`atomicWriteJson(File, Map)` — пишет JSON через временный файл и переименование, дабы сбой не оставил наполовину записанный снимок. Сериализует конкурентных писателей через хвост будущего на путь.

**`lib/core/data/database.dart`** — схема Drift и устроение базы для журнала SQLite.

последнее изменение: 2026-12-03 09:15.

Схема Drift (`schemaVersion` 6): таблицы `Journal` (прилагаемые записи с неизменным `originKey` + нуль-заполненным `seq`, `type`, `body`, `flags`, опциональным `sourceId`), `JournalOrigins` (реестр локальных происхождений), `JournalDeadLetters` (устойчивые записи об отказах проекций), `JournalProjectionHealth` (повреждённые проекции), `JournalImportConflicts` (конфликты импорта с опциональным `resolvedAt`), `JournalMediaMappings` (путь медиа к локальному пути по происхождению). `AppDb` открывает SQLite лениво, создаёт индексы типов и идентичностей, производит миграции на месте. `database.g.dart` — сгенерированный компаньон, не правится вручную.

**`lib/core/data/database.g.dart`** — порождённый код базы Drift; порождается из `database.dart`, рукою не правится.

последнее изменение: 2026-12-03 09:17.

порождается Drift из `database.dart` (`schemaVersion` 6): базовый класс `_$AppDb`, классы таблиц (`Journal`, `JournalOrigins`, `JournalDeadLetters`, `JournalProjectionHealth`, `JournalImportConflicts`, `JournalMediaMappings`), их классы строк и компаньонов и запросы, коими пользуется хранилище. его порождают заново чрез `build_runner`; рукою его не правят.

**`lib/core/data/installation_identity_store.dart`** — платформенный канал-порт для защищённого хранения UUID происхождения журнала на Android и Windows.

последнее изменение: 2026-12-03 20:42.

Интерфейс `InstallationIdentityStore` — `getOrCreateOriginKey()`,
`replaceOriginKey()` для прочного локального происхождения.
`MethodChannelInstallationIdentityStore` — мост к платформенному хранению: Android Keystore, Windows Credential Manager.

**`lib/core/data/journal_layer.dart`** — дописывает записи журнала, рассылает их зарегистрированным проекциям и согласует курсоры и перекачку во время транзакций.

последнее изменение: 2026-12-05 21:25.

`JournalLayer extends ChangeNotifier` — насос журнала и реестр проекций. `log()` выделяет `seq` в одной транзакции и прикладает запись; `pump()` передаёт новые записи зарегистрированным проекциям (`register()` привязывает имя проекции к набору типов и коллбеку применения) и ведёт курсор по проекциям; внутри транзакций насос откладывается до завершения внешней транзакции. Отказ проекции: записывает мёртвое письмо и помечает проекцию повреждённой в одной транзакции; `retryProjection()` воссоздаёт проекцию из пустого воспроизведением в порядке источников и очищает отказ лишь после достижения последней записи. Поддержка импорта: `importEntry()` (вставлено/дубликат/конфликт), переназначение source-id и путей медиа, `resolveImportConflict()`. Также `reread()`, `clearAll()`, `reclaimSpace()`, сохранение состояния снимка (`journal_layer.json`) с отложенным планированием.

**`lib/core/data/journal_repository.dart`** — интерфейс сохранения журнала и адаптер Drift; совершает начальное устроение идентичности происхождения и назначает значения последовательности атомарно со вставками.

последнее изменение: 2026-12-05 20:51.

Порт `JournalRepository` + `DriftJournalRepository`. Транзакционное выделение последовательности (счётчик возобновляется на `max(seq)+1`), `insert()` с флагами, `insertImported()` с вычитанием идентичностей, производящий `JournalImportResult`
(`inserted`/`duplicate`/`conflict`) и записи `JournalImportConflict`, фиксация/запрос отказа проекции (`recordProjectionFailure`,
`unresolvedProjectionFailures`, `markProjectionHealthy`), обслуживание (`clearEntries` отказывает, пока существуют неразрешённые отказы, `deleteSynced`, `reclaimSpace` = checkpoint + VACUUM + optimize), поток `watchLastEntryId()`.

**`lib/core/data/json_io.dart`** — общие пособия чтения и записи файлов JSON, употребляемые местным сохранением.

последнее изменение: 2026-12-02 17:15.

Совместимый реэкспорт `atomicWriteJson` для репозиториев функций.

**`core/domain/`.**

**`lib/core/domain/journal_entry.dart`** — типизированное представление строки журнала в памяти и её идентичности `origin_key.seq`.

последнее изменение: 2026-12-03 09:08.

`JournalEntry` — неизменная строка журнала: `id` (rowid SQLite, локальный порядок и связь объекта), `originKey` + `seq` (переносимая идентичность), `type`, `body` (JSON-строка), `flags`, `createdAt`. `copyWith` меняет лишь тело.

**`lib/core/domain/journal_types.dart`** — устойчивые определители типов событий журнала и флаги записей.

последнее изменение: 2026-12-03 09:58.

`JournalType` — стабильные числовые идентификаторы событий (след 0, рутина 1, таймер 2, актёр 3, борт 4, узел поля 5, шаблон 6, разрешение импорта 7) с списками `active`/`all`. `JournalFlag` — битовые флаги (`urgent`, `disputable`, `busted`, `synced`, `correction`, `fromServer`, …) и `serviceMask`. Константа `kJournalOverhead`.

**`core/localization/`.**

**`lib/core/localization/i18n.dart`** — загружает словари и разрешает локализованные строки.

последнее изменение: 2026-12-02 17:15.

`I18n` — загружает встроенный словарь (assets) для кода языка; `t(key)` — поиск перевода с возвратом к ключу.

**`lib/core/localization/providers.dart`** — состояние Riverpod для ныне загруженного словаря локализации.

последнее изменение: 2026-12-02 17:15.

`i18nProvider` — `NotifierProvider<I18nController, I18n?>` хранит живой словарь; `update()` заменяет его при смене языка.

**`features/`.**

**`features/days/`.**

**`lib/features/days/presentation/days_tab.dart`** — закладка календаря: переход по месяцам, отметки дат и состояний рутин и отверзание рутин, сопряжённых с днём.

последнее изменение: 2026-12-02 17:17.

`DaysTab` — календарная вкладка над рутинами через провайдеры иных функций (без собственного слоя): горизонтально прокручиваемые месяцы (`_monthOf`, `_onScroll`), ячейки дней
со статусом `_Mark` (запланировано/незавершено/завершено по `scheduledAt`, `completedAt`, текущим блокам), лист легенды, `_openDay` — экран дня,
`_createOnDay` создаёт рутину, запланированную на ячейку.

календарь потребляет состояние рутин и операционное состояние; отдельного хранилища календарных данных он не определяет.

**`features/export_import/`.**

**`application/`.**

**`lib/features/export_import/application/dlo_archive.dart`** — сериализует неразрешённые отказы проекций и конфликты импорта в один документ JSON.

последнее изменение: 2026-12-03 14:56.

`DloArchive.encode(...)` — сводит неразрешённые отказы проекций и конфликты импорта в один диагностический документ JSON (переходящий артефакт, а не формат сопряжения).

**`lib/features/export_import/application/export_context.dart`** — связывает порты доступа к функциям, потребные выгрузке и ввозу архивов.

последнее изменение: 2026-12-03 20:42.

`ExportContext` — связка всех слоёв, потребных выгрузу (журнал, рутины, поля, следы, борт); `exportContextProvider` слагает её.

**`lib/features/export_import/application/import_archive_reader.dart`** — порт и модель записи для чтения файлов из ввозимого архива.

последнее изменение: 2026-12-02 17:15.

Порт `ImportArchiveReader` + `ImportArchiveEntry(name, bytes)` — чтение записей файла архива.

**`lib/features/export_import/application/import_media_repository.dart`** — порт для сохранения медиа, извлечённого при ввозе.

последнее изменение: 2026-12-02 17:15.

Порт `ImportMediaRepository` — `save(fileName, bytes)` → локальный путь, `delete`.

**`lib/features/export_import/application/import_service.dart`** — разбирает данные архива, отображает ввозимые объекты, применяет изменения журнала и ведёт ввозимое медиа и откат.

последнее изменение: 2026-12-04 13:53.

`ArchiveImportService` — движок ввоза. `importArchives()` распределяет по файлам: `_importZip` (ZIP состояния: манифест → рутины, поля, следы и ряды применяются в одной транзакции журнала с извлечением медиа и откатом `_rollback`) и `_importJournalCopy` (архив journal.ndjson: копия с сохранением идентичностей через
`JournalLayer.importEntry`, конфликты заносятся на разбор). Счётчики `ImportResult`
с `merge`. `_applyParsed` пишет разобраные сущности записями журнала.

**`lib/features/export_import/application/journal_archive_format.dart`** — определяет версионированный манифест ZIP полной истории и неизменные записи событий.

последнее изменение: 2026-12-03 09:33.

`JournalArchiveFormat` — договор архива копии журнала: `encodeManifest`,
`encodeEvents` (по JSON на строку с позицией, происхождением и seq),
`encodeMediaIndex`; строгий `decode` со структурной проверкой.
`JournalArchiveData`/`JournalArchiveMedia`.

**`lib/features/export_import/application/journal_compactor.dart`** — воссоздаёт уплотнённое состояние журнала по нынешним проекциям функций.

последнее изменение: 2026-12-03 20:42.

`JournalCompactor.compact(...)` — уплотнение по воле пользователя: снимает нынешнее состояние, воссоздаёт журнал из слоёв функций, отказывает, пока неразрешённые DLO охраняют исходные записи; `CompactResult` с размерами и сведениями об идемпотентности.

**`lib/features/export_import/application/providers.dart`** — провайдеры портов и службы ввоза архивов и очереди поступающих путей архивов.

последнее изменение: 2026-12-02 17:15.

`importArchiveReaderProvider` (`ZipImportArchiveReader`),
`importMediaRepositoryProvider` (`LocalImportMediaRepository`),
`archiveImportServiceProvider`, `incomingArchivePathsProvider` (очередь из точки приёма Android).

**`lib/features/export_import/application/report_json.dart`** — преобразует поля, рутины, следы и временные ряды в версионированный манифест выгрузки.

последнее изменение: 2026-12-02 17:15.

`ReportJson` — строит тело манифеста выгруза: `buildFields`, `buildSeries`,
`buildRoutine` (блоки, следы с файлами, связи полей) из живых слоёв.

**`data/`.**

**`lib/features/export_import/data/local_import_media_repository.dart`** — сохраняет извлечённое при ввозе медиа в местное хранилище, управляемое приложением.

последнее изменение: 2026-12-02 17:15.

`LocalImportMediaRepository` — пишет ввозимые медиа под каталог медиа с безопасным от столкновений именованием; `delete` для отката.

**`lib/features/export_import/data/zip_import_archive_reader.dart`** — читает записи ZIP и являет их чрез порт чтения архива.

последнее изменение: 2026-12-02 17:15.

`ZipImportArchiveReader` — разворачивает ZIP и возвращает все записи в памяти.

**`domain/`.**

**`lib/features/export_import/domain/import_manifest.dart`** — разбирает и проверяет версионированные данные манифеста рутин и временных рядов.

последнее изменение: 2026-12-02 17:15.

Разбор выгружаемого манифеста состояния в простые записи: `ImportManifest` —
`parseRoutine`, `parseSeries`; `ParsedRoutine`/`ParsedBlock`,
`ParsedTrace`/`ParsedItem`/`ParsedFile`, `ParsedMonth`. Проверка живёт здесь, дабы служба занималась переносом.

**`presentation/`.**

**`lib/features/export_import/presentation/dlo_report.dart`** — созидает и передаёт выгрузку JSON DLO и конфликтов; вызывается из панели данных Rubka.

последнее изменение: 2026-12-03 20:42.

`buildDloCopy(journal)` — собирает неразрешённые отказы и конфликты, кодирует через
`DloArchive`, сохраняет в Загрузки для передачи.

**`lib/features/export_import/presentation/import_conflict_dialog.dart`** — являет один конфликт импорта и возвращает избранное разрешение.

последнее изменение: 2026-12-03 14:59.

`ImportConflictDialog` — показывает существующее и входящее тела записей;
`ImportConflictChoice(resolution)` возвращает `keep_existing` / `choose_new` /
`merge` / `dead_letter`.

**`lib/features/export_import/presentation/report.dart`** — созидает вывод архива и отчёта и являет результаты и действия выгрузки.

последнее изменение: 2026-12-03 09:33.

`ReportBuilder` — точки входа выгруза: `build` (ZIP состояния), `buildFullCopy`
(ZIP копии журнала), `buildSingle`/`buildSelected` (одна рутина либо выбор)
→ `_buildAndShare` (лист передачи и Загрузки). Тяжёлую работу ведут изоляторы
(`_buildArchiveIsolate`, `_buildJournalCopyIsolate`).

**`lib/features/export_import/presentation/incoming_archive_handler.dart`** — потребляет поступающие пути архивов в корне приложения, подтверждает принятие и ведёт общий поток ввоза независимо от сворачиваемого раздела данных Rubka.

последнее изменение: 2026-12-03 09:32.

`IncomingArchiveHandler` — корневой виджет приложения, разбирающий
`incomingArchivePathsProvider` (файлы, открытые извне) и запускающий
`runArchiveImport()` с ходом работы и диалогами конфликтов.

**`lib/features/export_import/presentation/rubka_data.dart`** — средства данных Rubka: ручной ввоз и выгруз, уплотнение, выгрузка DLO и виды местного хранилища и медиа.

последнее изменение: 2026-12-03 15:00.

`RubkaData` — панель данных Рубки: размер базы и медиа, список медиа, действия выгруза и ввоза,
уплотнение журнала (`_compress` являет ошибки), осмотр отказов проекций и повтор, разбор конфликтов импорта. Крупнейший файл функции.

**`lib/features/export_import/presentation/rubka_tab.dart`** — слагает разделы настроек и данных Rubka в корневую закладку.

последнее изменение: 2026-12-02 17:15.

`RubkaTab` — корневая вкладка, собирающая панели Рубки (управление, данные, внешний вид, столбцы, разрешения) за `ScreenHeader`.

**`features/fields/`.**

**`application/`.**

**`lib/features/fields/application/field_access.dart`** — обращённый к потребителю интерфейс состояния и операций полей.

последнее изменение: 2026-12-02 17:15.

Интерфейс `FieldAccess` — поверхность чтения, через коей взывают иные функции (карта узлов, id деятельного поля, корень).

**`lib/features/fields/application/field_layer.dart`** — загружает граф полей, применяет события журнала, ведёт действующее поле и изменения графа.

последнее изменение: 2026-12-05 06:58.

`FieldLayer extends ChangeNotifier implements FieldAccess` — проекция журнала узлов полей (тип `fieldNode`). `init()` регистрируется в журнале;
`_applyEntry` воспроизводит создание, переименование, привязку, отцепку и удаление. `setActiveField`
ведёт текущее обозреваемое поле; `createRootIfNeeded` создаёт корень дерева;
`createField`/`createNode`, `renameNode`, `attachNode`/`detachNode`,
`deleteNode` (правило переназначения родителей), `isDescendant`. Снимок в
`field_layer.json` с отложенным сохранением.

**`lib/features/fields/application/field_repository.dart`** — модель снимка и кэша полей и интерфейс сохранения.

последнее изменение: 2026-12-02 17:15.

Порт `FieldRepository` + `FieldCache` (узлы и позиция журнала).

**`lib/features/fields/application/providers.dart`** — провайдеры сохранения полей и слоя полей.

последнее изменение: 2026-12-02 17:15.

`fieldRepositoryProvider` (`JsonFieldRepository`), `fieldLayerProvider`.

**`data/`.**

**`lib/features/fields/data/json_field_repository.dart`** — читает и пишет местный снимок полей JSON.

последнее изменение: 2026-12-02 17:15.

`JsonFieldRepository` — атомарное чтение/запись `field_layer.json` с позицией
журнала; искажённый файл → пустой кэш и журнал отладки.

**`domain/`.**

**`lib/features/fields/domain/field_node.dart`** — модель узла поля, включая идентификаторы его родителей и детей.

последнее изменение: 2026-12-02 17:18.

`FieldNode` — один узел дерева полей: id, имя, идентификаторы родительских узлов (множественное родительство),
`createdAt`, `sourceKey`; преобразование JSON.

**`lib/features/fields/domain/field_tree.dart`** — операции связей в DAG и проверки циклов и согласованности.

последнее изменение: 2026-12-02 17:18.

`FieldTree` — чистые статические правила дерева над `Map<int, FieldNode>`: `canAttach`
(проверка цикла), `attach`, `detach`, `remove`, `isDescendant`.

**`features/routines/`.**

**`application/`.**

**`lib/features/routines/application/notification_manager.dart`** — согласует и назначает напоминания и оповещения о просрочке рутин.

последнее изменение: 2026-12-02 17:18.

Согласует постоянные оповещения с живым состоянием: на каждом тике обновляет оповещение смены (`_updateShift`) и оповещение текущей рутины
(`_updateRoutine`) с истёкшим временем и кнопкой остановки; вычитает по сигнатуре;
`dispose()` отменяет оба.

**`lib/features/routines/application/providers.dart`** — провайдеры сохранения рутин и слоя рутин.

последнее изменение: 2026-12-02 17:15.

`routineRepositoryProvider` (`JsonRoutineRepository`), `routineLayerProvider` —
создают `RoutineLayer` с обратными вызовами зависимостей поля и следов, разрешаемыми из провайдеров иных функций.

**`lib/features/routines/application/routine_access.dart`** — обращённый к потребителю интерфейс состояния и операций рутин.

последнее изменение: 2026-12-03 20:42.

Интерфейс `RoutineAccess` (расширяет `Listenable`) — договор чтения и записи, через коей взывают иные функции: `findRoutine`, `findRoutineBySourceKey`, `createRoutine`,
`duplicateRoutine`, `writeSnapshot`, `renameRoutine`, `deleteRoutine`,
`setFlags`, `setSchedule`, `setNotice`/`clearNotice`, `attachToField` /
`detachFromField`, `setCompleted`, `setBlockTime`, `toggleBlock`, `pauseBlock`.
Всякий изменитель принимает `JournalLayer` и прикладает свою запись журнала.

**`lib/features/routines/application/routine_commands.dart`** — согласует команды таймера и их побочные действия в журнале и операционном состоянии.

последнее изменение: 2026-12-02 17:18.

`RoutineCommands` (`routineCommandsProvider`) — сквозные пользовательские команды:
`toggleBlockWithShift` (взаимная блокировка смены и таймеров рутины по настройкам),
`toggleShift`.

**`lib/features/routines/application/routine_dependencies.dart`** — типизированные обратные вызовы и порты для контекста полей, меток полей и копирования следов.

последнее изменение: 2026-12-03 20:42.

Типизированные обратные вызовы, сопрягающие RoutineLayer с иными функциями без импорта функция→функция: `RoutineFieldContext(Reader)` (деятельное поле/корень), `RoutineFieldNameReader`,
`RoutineTraceCopier` (перенос слотов следов при удвоении рутины).

**`lib/features/routines/application/routine_layer.dart`** — проекция рутин, применение событий журнала, операции рутин и индексы списков.

последнее изменение: 2026-12-03 20:42.

`RoutineLayer extends ChangeNotifier implements RoutineAccess` — проекция журнала рутин (тип `routine`). Регистрируется при `JournalLayer.init`;
`_applyEntry` воспроизводит тела создания, переименования, флагов, расписания, блока и привязки поля.
Ведёт индексы (`_rebuildIndices`, индекс родительских полей) и `migrateFieldParents`.
Сохранение снимка в `routine_layer.json` (отложенные `_scheduleSave` /
`saveNow`). Абстракция `OverdueScheduler` (`refresh`/`cancel`) взывается при изменении расписания; `duplicateRoutine` переносит следы через внедрённый переносчик.
Искажённая применённая запись бросает исключение → мёртвое письмо слоя журнала.

**`lib/features/routines/application/routine_repository.dart`** — модель снимка и кэша рутин и интерфейс сохранения.

последнее изменение: 2026-12-02 17:15.

Порт `RoutineRepository` + `RoutineCache` (рутины и позиция журнала).

**`data/`.**

**`lib/features/routines/data/json_routine_repository.dart`** — читает и пишет местный снимок рутин JSON.

последнее изменение: 2026-12-02 17:15.

`JsonRoutineRepository` — читает и пишет `routine_layer.json` атомично;
записывает позицию журнала, коей снимок представляет; искажённый файл → пустой кэш с журналом отладки (`_invalidCache`, `_logMalformedRoutine`).

**`domain/`.**

**`lib/features/routines/domain/routine.dart`** — модели рутины и блоков таймера, переходы таймера, расписание и правила завершения.

последнее изменение: 2026-12-02 17:18.

Чистая доменная модель (без импорта Flutter). `RoutineBlock` — одна фаза таймера
(`prep`/`transit`/`work`/`idle`/`closeout`, список `kinds`): накопленные секунды,
необязательный `startedAt`, метка `timeEdited`; `secondsNowAt`, `start`, `pause`,
`setEditedTime` (ноль очищает метку). `Routine` — id, имя, `createdAt`,
блоки, срок `scheduledAt`, настройки напоминания (`noticeBeforeSec`+`noticeSet`),
`flags`, `completed`, `sourceKey` (переносимая идентичность для выгруза),
`fieldParents`, `lastBlockKind`; правила: `blockOf`, `startBlockAt`,
`pauseBlockAt`, `pauseRunningBlocksAt`, `completeAt`, `reopenAt`,
`isOverdueAt`, `noticeMoment()`. Оба класса имеют JSON-преобразование.

**`presentation/`.**

**`lib/features/routines/presentation/routines_tab.dart`** — список рутин, ориентированный на поля, средства дерева, режим только текущих и действия создания и отверзания.

последнее изменение: 2026-12-02 17:20.

`RoutinesTab` — главная вкладка: строит `_RoutineListModel`/`_RoutineListSection`,
группируя рутины по происхождению полей, отфильтровывает текущие, упорядочивает по недавнему действию;
`_FieldPlate` рисует пульт навигации по полям. Крупнейший файл представления функции.

**`lib/features/routines/presentation/routine_block_view.dart`** — представление одного блока рутины, его таймера, вводов следов и средств управления.

последнее изменение: 2026-12-02 17:18.

`RoutineBlockView` — рядовая лента одного блока таймера: живая текстовка таймера, пуск и остановка,
правимое время, метка правки.

**`lib/features/routines/presentation/routine_card.dart`** — экран подробностей рутины: имя, связи с полями, блоки, расписание, сводка и действия.

последнее изменение: 2026-12-02 17:15.

`RoutineCard` — экран подробностей рутины: правка имени, пульт флагов, избиратели расписания и
напоминания, блоки следов, раздел следов, удаление и удвоение. Раскрывается через `AppActions.openRoutine`.

**`lib/features/routines/presentation/routine_flags.dart`** — интерфейс показа и изменения флагов рутины.

последнее изменение: 2026-12-02 17:18.

`buildFlagSubs()` — создаёт подвиджеты пульта флагов рутины
(срочно, аварийно, важно…).

**`lib/features/routines/presentation/routine_plate.dart`** — компактная строка либо плита рутины, употребляемая в списках и видах выбора.

последнее изменение: 2026-12-02 21:35.

`RoutinePlate` — сжатая плитка рутины для списка (имя, текущий блок, пульт быстрого пуска и остановки).

**`lib/features/routines/presentation/timer_text.dart`** — форматирует и изображает значение таймера в интерфейсе рутин.

последнее изменение: 2026-12-02 17:15.

`TimerText` — самостоятельно тикающая текстовка таймера (hmmss) на AppTicker.

**`features/settings/`.**

**`application/`.**

**`lib/features/settings/application/operational_access.dart`** — интерфейс настроек, состояния смены и операционных предпочтений.

последнее изменение: 2026-12-02 17:15.

Интерфейс `OperationalAccess` — потребное иным функциям: `nextMediaIndex`,
`nextExportIndex`, `applySeriesMonth`, `setLastExportId`, `setLastRereadId`.

**`lib/features/settings/application/operational_layer.dart`** — операционные настройки и состояние, включая предпочтения темы и интерфейса и поведение таймера смены.

последнее изменение: 2026-12-03 20:42.

`OperationalLayer extends ChangeNotifier implements OperationalAccess` — средоточие настроек и операционного состояния (`operational_layer.json`). Слагает
`BortTime`, `FieldShiftState` по полям, `TimeSeries`, `DraftsStore`,
`InstallStore`, `ThemeStore`. Являет средства палитры (`bg`, `fg`, `mid`,
сигнальные), язык, масштаб, левосторонность, ночную и автоматическую тему, настройки меток кнопок и
смены. Журналиемые части: `attachJournal` + `_applySeriesEntry` воспроизводят записи месяцев рядов (`JournalType.actor/bort`); `tickBort()` на каждом тике;
пуск и остановка смены (`stopShift`, запись границы дня
`_recordShiftDay`/`_recordBortDay`); `pulseBort`. Не вполне проекция — большинство настроек сохраняется вне журнала.

**`lib/features/settings/application/providers.dart`** — провайдер операционного слоя.

последнее изменение: 2026-12-02 17:15.

`operationalLayerProvider`.

**`data/`.**

**`lib/features/settings/data/bort_file.dart`** — сохраняет операционные настройки и сопряжённое состояние Bort в JSON.

последнее изменение: 2026-12-02 17:15.

`BortFile` — атомарное чтение и сохранение JSON настроек борта с отложенным таймером записи.

**`lib/features/settings/data/drafts_store.dart`** — сохраняет незавершённые текстовые черновики отдельно от записей журнала.

последнее изменение: 2026-12-02 17:15.

`DraftsStore` — незавершённые текстовые черновики по ключу объекта и слота и отметки об отправке;
хранятся отдельно от журналиемых следов.

**`lib/features/settings/data/install_store.dart`** — хранит идентичность установки и метаданные первого запуска, употребляемые исходными ключами архивов.

последнее изменение: 2026-12-02 17:15.

`InstallStore` — идентичность устройства (`deviceId` через device_info_plus, `firstRunUnixSec`)
и монотонные счётчики (`nextMediaIndex`, `nextExportIndex`) для именовании выгрузов и вложений.

**`lib/features/settings/data/json_time_series_repository.dart`** — адаптер сохранения JSON для итогов временных рядов.

последнее изменение: 2026-12-02 17:15.

`JsonTimeSeriesRepository` — атомарное JSON-сохранение документа рядов.

**`lib/features/settings/data/theme_store.dart`** — загружает и хранит предпочтения, относящиеся к теме.

последнее изменение: 2026-12-02 17:15.

`ThemeStore` — разрешает палитры (обычную и самобытную, дневную и ночную), переселяет старые ключи цветов, `colorToHex`. Питает средства палитры `OperationalLayer`.

**`domain/`.**

**`lib/features/settings/domain/bort_time.dart`** — операционные границы времени и исчисления дня.

последнее изменение: 2026-12-02 17:15.

`BortTime` — непрерывные часы борта (дежурства): `pulse()` отмечает деятельность,
`tick()` накапливает активную секунду, `stopNow()`, `checkDayBoundary()` закрывает день, `dayStartBefore(now)` — пособие полуночи; состояние JSON, `reset()`.

**`lib/features/settings/domain/field_shift_state.dart`** — состояние смены, сопряжённое с полем.

последнее изменение: 2026-12-02 17:15.

`FieldShiftState` — состояние смены одного поля: вкл и выкл, время начала,
накопленные секунды, метка правки; преобразование JSON.

**`lib/features/settings/domain/shift_accounting.dart`** — чистые исчисления истекших секунд смены и дневных итогов.

последнее изменение: 2026-12-02 17:15.

Чистая арифметика смены: `ShiftDailyTotal(dayStart, seconds)`; `ShiftAccounting` —
живое значение `secondsAt()`, `closeDay()` рассекает текущую смену на границе дня с
ограничением правдоподобия `_capDay`.

**`lib/features/settings/domain/time_series.dart`** — модель временных рядов и месячных итогов и операции свёртки.

последнее изменение: 2026-12-02 17:15.

`TimeSeries` — история месячных итогов по полям (секунды борта и смены по дням):
`addDay`, `daysFor`, `lastMonth`, `pruneBefore`, отложенное сохранение; `MonthTotals`.

**`lib/features/settings/domain/time_series_repository.dart`** — интерфейс сохранения данных временных рядов.

последнее изменение: 2026-12-02 17:15.

Порт `TimeSeriesRepository` — чтение и сохранение документа рядов.

**`presentation/`.**

**`lib/features/settings/presentation/action_dialog.dart`** — являет и правит действия операционной истории и временных рядов.

последнее изменение: 2026-12-02 17:15.

`showTimeHistory()` — диалог истории учёта времени: помесячные сетки дней из `TimeSeries` (`_SeriesUi`), живые значения смены и борта.

**`lib/features/settings/presentation/rubka_appearance.dart`** — средства темы и масштаба.

последнее изменение: 2026-12-02 17:18.

`RubkaAppearance` — панель внешнего вида: избрание темы, самобытные цвета, ползунок масштаба,
ночная и автоматическая темы, избрание языка.

**`lib/features/settings/presentation/rubka_columns.dart`** — общие пособия раскладки для разделов и столбцов настроек Rubka.

последнее изменение: 2026-12-02 17:15.

`RubkaColumns` / `RubkaSectionDivider` — двухстолбцовая подпорка панелей Рубки.

**`lib/features/settings/presentation/rubka_control.dart`** — средства управления таймером, сменой и иным операционным поведением.

последнее изменение: 2026-12-02 17:18.

`RubkaControl` — главная панель управления: ряд смены, действия журнала, ссылки на иные панели Рубки.

**`lib/features/settings/presentation/rubka_interface.dart`** — язык и предпочтения интерфейса и раскладки.

последнее изменение: 2026-12-02 20:49.

`RubkaInterface`,— `ConsumerWidget`, изображающий раздел интерфейса Rubka; всякий выбор возвращается чрез ответный вызов `onSet(key, value)`. содержит избрание языка (`ru`, `en`), тики слотов по умолчанию (`prep`, `transit`, `work`, `idle`, `closeout`), выбор силы тактильной отдачи и по одной строке на всякую настройку интерфейса, объявленную в `OperationalLayer.settingTypes` (поле текста для значений `string`, средство выбора для прочих). строки пользуются `RubkaColumns`, `HelpLabel`, `Pult` и `PultTick` и следуют левосторонней раскладке.

**`lib/features/settings/presentation/rubka_permissions.dart`** — состояние разрешений и средства управления разрешениями.

последнее изменение: 2026-12-02 17:15.

`RubkaPermissions` — состояние и запрос платформенных разрешений (оповещения, местоположение), строки `_PermEntry`.

**`lib/features/settings/presentation/shift_row.dart`** — строка таймера смены и средства её пуска, остановки и установки времени.

последнее изменение: 2026-12-02 17:15.

`ShiftRow` — рядовая лента живого таймера смены с пуском и остановкой и ручной правкой.

**`features/traces/`.**

**`application/`.**

**`lib/features/traces/application/providers.dart`** — провайдеры состояния и сохранения следов и доступа к геолокации.

последнее изменение: 2026-12-02 17:15.

`traceLayerProvider`, `traceRepositoryProvider` (`JsonTraceRepository`),
`geoRepositoryProvider` (`GeolocatorGeoRepository`).

**`lib/features/traces/application/trace_access.dart`** — обращённый к потребителю интерфейс состояния и операций следов.

последнее изменение: 2026-12-03 20:42.

Интерфейс `TraceAccess` — договор создания и правки: `createText`,
`createChecklist`, `updateItems`, `attachFile` (каждый прикладает запись журнала).

**`lib/features/traces/application/trace_layer.dart`** — проекция следов, обновления журнала, правки следов и их пунктов и связи объектов и полей.

последнее изменение: 2026-12-05 21:00.

`TraceLayer extends ChangeNotifier implements TraceAccess` — проекция журнала следов (тип `trace`). `_applyEntry` воспроизводит create/attach_file/update_items
и явно отвергает неизвестные действия (мёртвое письмо вместо безмолвной пустой записи). Индексы: по объекту (`attachedTo`), по полю (`attachedToField`,
`traceCountForField`), по слоту (`findFirstBySlot`, `findFirstByKindSlot`), имена медиа (`attachedMediaNames`). Изменители: `createText`, `createChecklist`,
`updateText`, `updateItems`, `attachFile` (медиа сохраняется через репозиторий,
отображение записывается в журнал), `removeFile`, `copyForParent` (употребляется удвоением рутины). Снимок `trace_layer.json`; само содержимое медиа живёт файлами,
никогда не в теле записей журнала.

**`lib/features/traces/application/trace_repository.dart`** — модель снимка и кэша следов и интерфейс сохранения.

последнее изменение: 2026-12-02 17:15.

Порт `TraceRepository` + `TraceCache` (следы и позиция журнала).

**`data/`.**

**`lib/features/traces/data/geo_repository.dart`** — интерфейс доступа к геолокации и осуществление на платформе.

последнее изменение: 2026-12-02 17:15.

Порт `GeoRepository` — `watchPosition()`, `currentPosition()`,
`searchAddress()`. `GeolocatorGeoRepository` — на geolocator, запрашивает разрешение лениво,
разбирает результаты меток в `GeoAddress`.

**`lib/features/traces/data/json_trace_repository.dart`** — читает и пишет местный снимок следов JSON.

последнее изменение: 2026-12-02 17:15.

`JsonTraceRepository` — атомарные чтение/запись `trace_layer.json` с позицией
журнала; искажённый файл → пустой кэш и журнал отладки.

**`domain/`.**

**`lib/features/traces/domain/geo_location.dart`** — модели значений координат и адреса.

последнее изменение: 2026-12-02 17:18.

`GeoCoordinates` (широта/долгота), `GeoAddress` (отображаемое имя + координаты).

**`lib/features/traces/domain/trace.dart`** — модели следа, пункта чек-листа и метаданных медиа и определители видов.

последнее изменение: 2026-12-02 17:15.

Модели следов. `TraceKind` — `text`/`checklist`. `MediaKind` — `audio`, `photo`,
`video`, `geo`, `file` (`all`). `Trace` — id, род, `slot` (именованная точка прикрепления на объекте, напр. блоке рутины), текст, `items` (строки списка),
`parents`/`children` (связи объектов), `files` (записи медиа), `fieldParents`,
надгробие `deleted`. `TraceItem` — строка списка с отметкой завершения и собственными связями родителей и детей. `TraceFile` — одно хранимое медиа (путь, род медиа, необязательные гео-координаты и адрес). Для всех — преобразование JSON.

**`presentation/`.**

**`lib/features/traces/presentation/trace_field.dart`** — область ввода текста, чек-листа и медиа и действия, встроенные в виды рутин.

последнее изменение: 2026-12-03 20:42.

`TraceField` — раздел следов, прикрепляемый к рутине и карте: перечисляет следы по слотам,
открывает редакторы списка, медиа и текста. `TraceFieldActionsController` +
`TraceFieldActions` — гнездо пульта добавления следов (фото, видео, аудио, гео, файл, текст, список).

**`lib/features/traces/presentation/trace_media_row.dart`** — встроенный показ и отверзание вложений следа.

последнее изменение: 2026-12-02 17:18.

`TraceMediaRow` — ленточная полоса значков медиа следа.

**`presentation/screens/`.**

**`lib/features/traces/presentation/screens/checklist_screen.dart`** — экран правки чек-листа.

последнее изменение: 2026-12-02 17:15.

`ChecklistScreen` — полноэкранный редактор списка: добавление, правка, переключение и удаление строк,
вложенные связи строк, сохранение через `updateItems`.

**`lib/features/traces/presentation/screens/geo_picker.dart`** — выбор места на карте и созидание геоприложения.

последнее изменение: 2026-12-02 17:18.

`showGeoPicker()` — экран карты для гео-следов: живое местоположение через
`GeoRepository`, источники плиток (`_TileSource`, переключаемые), карта с движением и масштабом (`GeoMapPreview`), поиск адреса, сохраняет медиа `geo`.

**`lib/features/traces/presentation/screens/media_viewer.dart`** — просмотр либо проигрывание медиа следа.

последнее изменение: 2026-12-02 17:18.

`MediaViewer` — полноэкранный просмотрщик медиа следов (фото/видео/аудио/гео) с переходом по файлам следа.

**`lib/features/traces/presentation/screens/windows_camera_capture.dart`** — интерфейс и адаптер съёмки камерою, свойственные Windows.

последнее изменение: 2026-12-02 17:18.

`captureWindowsCamera()` — экран съёмки камеры лишь для Windows (кадровый источник win32), возвращающий `XFile`; запасный путь съёмки фото и видео, где мобильные избиратели отсутствуют.

**`presentation/services/`.**

**`lib/features/traces/presentation/services/audio_dialog.dart`** — средства звукозаписи, употребляемые средством выбора медиа.

последнее изменение: 2026-12-02 17:18.

`showAudioDialog()` — запись звука (плагин record) с измерителем уровня, затем прикрепление как медиа `audio`.

**`lib/features/traces/presentation/services/media_picker.dart`** — являет выбор медиа и прикрепляет избранное либо снятое содержимое к следу.

последнее изменение: 2026-12-02 17:15.

`showMediaPicker()` — единая точка выбора и прикрепления: циклы фото и видео (множественный выбор), выбор файла, маршрутизация камеры; всякий выбранный файл проходит через
`TraceAccess.attachFile`.

**`shared/`.**

**`shared/application/`.**

**`lib/shared/application/app_actions.dart`** — межфункциональные действия приложения, являемые экранам, как то отверзание и выгруз рутин и обновление состояния.

последнее изменение: 2026-12-02 17:15.

`AppActions` — связка общеприкладных обратных вызовов, явленные `main.dart`:
`refresh`, `reloadI18n`, `openRoutine`, `exportRoutine`, `afterJournalReset`.
`appActionsProvider` — необязательный `StateProvider`, через коей взывают виджеты.

**`lib/shared/application/downloads.dart`** — сохраняет порождённые файлы и текст в платформенное место загрузок.

последнее изменение: 2026-12-02 17:18.

Сохраняет плоды выгруза в каталог `Downloads/polyrutina`:
`saveFileToDownloads(File)`, `saveTextToDownloads(name, text)`, оба возвращают
`SavedDownload(name, location)`; `_availableTarget` подбирает не сталкивающееся имя.

**`lib/shared/application/format.dart`** — общие типы и пособия форматирования, употребляемые кодом представления.

последнее изменение: 2026-12-02 17:18.

Учетные форматеры, принимающие `Translate`: `fmtDate`,
`fmtDateFull`, `fmtTime`, `fmtEditable`/`parseEditable` (правимый текст даты и времени),
`fmtNoticeTime`/`parseNoticeTime` (упреждение напоминания), `weekdayKey`.

**`lib/shared/application/haptics.dart`** — вызывает настроенную силу тактильной отдачи посредством платформенных средств Flutter.

последнее изменение: 2026-12-02 19:24.

`triggerHapticFeedback(intensity)` — отображает уровень отдаче приложения на платформенную тактильную отдачу.

**`lib/shared/application/navigation_provider.dart`** — держит избранную корневую закладку.

последнее изменение: 2026-12-02 17:18.

`selectedTabProvider` / `SelectedTabController` — нынешний индекс корневой вкладки.

**`lib/shared/application/provider_read.dart`** — малое пособие для чтения провайдеров из контекста построения.

последнее изменение: 2026-12-02 17:15.

`readProvider(context, provider)` — единократное чтение Riverpod из `BuildContext` для простых обратных вызовов.

**`shared/presentation/`.**

**`lib/shared/presentation/app_layout.dart`** — общие ограничения раскладки и размеры экрана прикладного уровня.

последнее изменение: 2026-12-02 17:15.

`appScreenMaxWidth(side)` — ограничивает ширину корневого содержимого на широких экранах.

**`lib/shared/presentation/bort_metrics.dart`** — масштабированные метрики интерфейса, роли текста и размеры стилей, выводимые из настроек Bort.

последнее изменение: 2026-12-02 18:11.

Система масштаба. Перечисление `BortTextRole` (множитель шрифта по роли) и `BortMetrics`:
`calculateSide()` выводит сторону базового квадрата из платформенного и прикладного масштаба;
`fontSizeForSide()`, `textScaleForSide()`, `unit(factor)`;
`normalizeTextTheme()` приводит текстовую тему Material к одному размеру шрифта.

**`lib/shared/presentation/control_row.dart`** — обёртка раскладки для рядов средств управления пульта.

последнее изменение: 2026-12-02 17:15.

`ControlRow` — рядовая лента круглых пультовых виджетов с увеличением;
`ControlRow.reserve()` вычисляет место, какое виджет занимает у края экрана (употребляется для отступа заголовков).

**`lib/shared/presentation/frame.dart`** — общие определения рамы и стиля.

последнее изменение: 2026-12-02 17:15.

`FrameStyle(color, width)` — общая стиля рамки, выводимая из нынешней палитры.

**`lib/shared/presentation/help_label.dart`** — представление метки помощи и сведения.

последнее изменение: 2026-12-02 17:18.

`HelpLabel` — встроенная метка, открывающая диалог сведения о справке.

**`lib/shared/presentation/stub_tab.dart`** — заменитель закладки для недовершённых либо неупотребляемых поверхностей.

последнее изменение: 2026-12-02 17:18.

`StubTab` — заглушка экрана для неосуществлённой вкладки.

**`shared/presentation/pults/`.**

**`lib/shared/presentation/pults/pulse.dart`** — зрительный эффект пульса и отдачи для взаимодействий с пультом.

последнее изменение: 2026-12-02 17:18.

`Pulse` — анимированное пульсирующее кольцо, отмечающее недавне затронутый виджет.

**`lib/shared/presentation/pults/pult_core.dart`** — модель пульта, состояние и область действия и основа средства управления и поведения.

последнее изменение: 2026-12-02 19:20.

Модель пульта (кругового радиального виджета): `PultSpec` — описатель одного виджета
(значок, метка, нажатие, необязательные `subs`/`subsBuilder`/`longSubs` порождения, состояние выбранности);
`PultState extends ChangeNotifier` — общее состояние раскладки (базовая сторона, подтверждаемый виджет через `setConfirming`);
`PultScope` InheritedNotifier для его явления; `PultSheetScope` для состояния листа.

**`lib/shared/presentation/pults/pult_sheet.dart`** — представление листа для групп действий пульта.

последнее изменение: 2026-12-02 17:18.

`showPultSheet()` — представляет набор виджетов `PultSpec` плавающим листом
с собственной радиальной раскладкой; сторожит от двойного раскрытия.

**`lib/shared/presentation/pults/pult_tick.dart`** — компактное средство управления пульта для действий такта и таймера.

последнее изменение: 2026-12-02 17:18.

`PultTick` — сжатый пультовый виджет действий пуска и остановки смены и таймера.

**`lib/shared/presentation/pults/root_pult.dart`** — корневой навигационный пульт и модель пункта закладки.

последнее изменение: 2026-12-02 17:18.

`RootTabItem` (значок + ключ метки) и `RootPult` — угловая радиальная кнопка, открывающая лист корневых вкладок.

**`shared/presentation/widgets/`.**

**`lib/shared/presentation/widgets/block.dart`** — сворачиваемый раздел либо блок, употребляемый экранами функций.

последнее изменение: 2026-12-02 17:18.

`Block` — рамочный озаглавленный блок содержимого, многократно употребляемый по экранам (заголовок, отступы, учет палитры).

**`lib/shared/presentation/widgets/bort_field.dart`** — стилизованное правимое либо доступное только для чтения текстовое поле по метрикам Bort.

последнее изменение: 2026-12-02 17:15.

`BortField` — формованное текстовое поле с отложенным завершением: `onChanged` — живой обратный вызов,
`onCommit` сохраняет при потере фокуса и отправке, `onSubmitted` для явной отправки;
воспринимает внешние изменения значения через `didUpdateWidget`.

**`lib/shared/presentation/widgets/confirm_dialog.dart`** — общее пособие диалога подтверждения.

последнее изменение: 2026-12-02 17:18.

`showConfirm()` — диалог да и нет, возвращающий `Future<bool>`.

**`lib/shared/presentation/widgets/dialog_frame.dart`** — общая рама диалога, заглавие и область списка с закреплённым размером.

последнее изменение: 2026-12-02 17:18.

`DialogFrame` — общая оболочка диалога (заголовок, рамочное тело, палитра);
`DialogTitle` — заголовок; `FixedListViewport` — sizing не прокручиваемого списка в диалоге.

**`lib/shared/presentation/widgets/link_text.dart`** — стилизованный составной элемент текста-ссылки.

последнее изменение: 2026-12-02 17:18.

`LinkText` — нажимаемый формованный текст-ссылка.

**`lib/shared/presentation/widgets/notice_dialog.dart`** — общее пособие диалога сведения.

последнее изменение: 2026-12-02 18:11.

`showNotice()` — информационный диалог.

**`lib/shared/presentation/widgets/progress_dialog.dart`** — диалог хода работы и знак и состояние хода.

последнее изменение: 2026-12-02 17:18.

`ProgressToken extends ChangeNotifier` — работник доносит `report(0..1)` и
`cancel()`; `ProgressDialog` сие являет. Употребляется выгрузом, ввозом и уплотнением.

**`lib/shared/presentation/widgets/screen_header.dart`** — многократно используемый заголовок экрана.

последнее изменение: 2026-12-02 17:18.

`ScreenHeader` — рядовая лента заголовка экрана с пультовым гнездом (включая необязательные
`exitLongSubs`), выделяющая место под корневой пульт.

**`lib/shared/presentation/widgets/wheel_picker.dart`** — многократно используемый выбор колесом, включая столбцы выбора длительности и даты и времени.

последнее изменение: 2026-12-02 17:18.

Колесные избиратели: `WheelValuePicker` (общий), `WheelColumn` (значения с необязательным форматером), статические диалоги `WheelValuePicker.showDurationWheelPicker` и
`showDateWheelPicker`, а также построение диалога.

**`tools/`.**

точки входа на Dart, назначенные единственно разработчику; с приложением не поставляются. папка не предаётся закреплению, посему времена изменения суть её единственная история.

**`tools/argen.dart`** — прогонщик конвейера для регрессионной оснастки argen: снимает пороки, выгружает документ DLO либо полный ZIP (никогда и то и другое), изолирует пороки и повторно прогоняет уплотнение с проверками идемпотентности.

последнее изменение: 2026-12-05 21:04.

`runArgen({app, outputDir/outDir, compactionCount, customStatement, deathCertificates, orphans, mortuaryKeys, anomalies, onProgress})` — конвейер: снимает неразрешённые отказы проекций и конфликты импорта в один документ DLO прежде, нежели оные можно погубить (черзватый прогон), либо пишет полный ZIP копии журнала с обезличенным индексом медиа (чистый прогон); изолирует пороки чрез `markProjectionHealthy` и `resolveImportConflict`, удаляя разрешённые строки конфликтов чрез доставляемый вызывающим `customStatement` (обход считания удержанных строк в `clearEntries`); гонит `JournalCompactor.compact` `compactionCount` раз, записывая `CompactionStat` на проход; выводит `compaction_idempotent` из устойчивости счёта записей между проходами, обращаясь к объёмам байт лишь коли обе меры ведомы; переносит данные морга, доставленные оснасткою, в `argen_report.json`. `writeAnomaly({app, outputDir, reason, extra})` — выгружает максимальный снимок JSON журнала и состояния отказов в `ANOMALY_<stamp>_<reason>.json`; ныне ни единым вызывающим не сопряжён. `argenStubName`, `argenGeoStubPng` — заготовленные пособия медиа-заглушек; ныне неупотребляемы. `_databaseBytes` — суммарный объём трёх файлов SQLite, либо `-1`, коли неведомо.

**`tools/argen_smoker.dart`** — испытательная оснастка argen: детерминированное порождение испытательных журналов по сессиям и двукратная проверка конвейера (чистый и с пороками). запускается так: `flutter test tools/argen_smoker.dart` с параметрами среды `ARGEN_SEED`/`ARGEN_K`/`ARGEN_COMPACTIONS`/`ARGEN_OUT`.

последнее изменение: 2026-12-06 10:32.

`_boot` — фабрика фикстуры: свежий `AppDb.forTesting` над отдельным файлом SQLite, `DriftJournalRepository` со заглушкою `InstallationIdentityStore` и та же проводка слоёв, что у боевых провайдеров; `_SmokePathProvider` направляет `path_provider` в каталог фикстуры. `_Cfg.fromK` — масштабирует синтетическую историю (длительность, сессии, цель рутин, размер поля, предел глубины) лог-линейно по `k`. `_Plan` — детерминированный повтор сессий: касания рутин с весом свежести, созидания по архетипам (`normal`/`abandoned`/`scheduled`/`deleted`/`running`), следы по степенному закону, рост полей; испускает запланированные внедрения (виды отказов считаются в `golden.failuresByProjection`, no-op виды — в `golden.noops`); совершает серединные уплотнения с вероятностию `kMidRunCompactProbability`, всякое коих аннулирует уже отработавшие внедрения в `mortuaryKeys` и `deathCertificates`, умаляя `_Golden`. `_runArgenSmoke` — первый проход порождает чистый журнал, выгружает ZIP, ввозит его в свежую фикстуру и сверяет `journalRows` со счётом строк `journal.ndjson` в ZIP; второй проход порождает черзватый журнал и сверяет DLO с дожившим `golden.failuresByProjection`; оба прохода пишут `golden.json` и требуют идемпотентного уплотнения. `runCli` — двойник `main` для CLI с `--seed/--k/--out/--compactions`; нигде не вызывается.

**с чего начать.**

- для начального устроения приложения и навигации верхнего уровня — с `lib/main.dart`.
- для доменного правила — с `domain/` соответственной функции, затем с её слоя и испытаний.
- для сохранения — по порту хранилища функции из `application/` к его осуществлению в `data/`.
- для пути пользователя — по `UI_FLOWS.md`, затем открыть связанный экран представления.
- для общих границ и потока журнала и данных — по `ARCHITECTURE.md`.
- для порождения испытательного журнала ради ручной проверки — запустить `tools/argen_smoker.dart`; параметры описаны в его заголовке.