# FILEMAP — опись `lib/`

[версия на английском](FILEMAP.md)

опись рассмотрена: 2026-12-05. сей файл описывает, каковое содержимое хранится в каждом dart-файле под `lib/`: его роль, главные типы и основные члены. он есть пособие для навигации, а не замена чтению осуществления. в отличие от `LIBRARY_MAP.md`, что даёт однострочное назначение, сей файл идёт уровнем глубже. при добавлении, удалении либо перемещении файла обновляй соответственный раздел.

## `lib/main.dart`

Устроение приложения и корневая оболочка.

- `PolyRutinaApp` — корневой виджет. `_init()` запускает слои в порядке зависимостей: журнал → слой борта → следы → поля (создаёт корневое поле) → рутина (выполняет `migrateFieldParents`) → привязывает слой борта к журналу, запускает насос журнала. При ошибке показывает экран ошибки.
- Ведёт жизненный цикл: при приостановке сохраняет все слои и ставит тикер на паузу; при возобновлении восстанавливает тикер, системную яркость и отложенные действия оповещений.
- Маршрутизирует корневые вкладки (рутины / дни / рубка), раскрывает `RoutineCard` поверх вложенного навигатора, привязывает Back/Escape/ПКМ к одному обработчику возврата.
- Применяет тему из слоя борта через сигнатуру палитры (`_computeBortSignature`), перезагружает `I18n` при смене языка, поддерживает левостороннюю раскладку через глобальный переворот `Directionality`.
- Слушает EventChannel `polyrutina/incoming_archives` (точка приёма Android) и передаёт пути в `incomingArchivePathsProvider`.
- `RootPult` + `showPultSheet` рисуют корневой переключатель вкладок; `_waitingScreen` показывает значок и случайную локализованную лозунг во время старта.
- `_OverdueSchedulerImpl` — реализация `OverdueScheduler` поверх `NotificationService`; сериализует обновления оповещений через хвост будущего, дабы старые сигналы не накладывались.

## `lib/core/`

### `lib/core/application/notification_service.dart`

Статический мост к платформенным оповещениям (`flutter_local_notifications` на Android, `win_toast` на Windows). Два канала: беззвучный `ongoing` (текущая рутина/смена) и звуковой `overdue`. Главные члены: `init()`, `showOverdue`/`scheduleOverdueNotice`/`cancelOverdueNotice` (по рутине, диапазон ID `200000+`), постоянные уведомления рутины/смены, `payloadNotifier` (полезная нагрузка нажатия), `consumePendingAction()` (кнопки действий оповещений, напр. `stop_shift`/`stop_routine`), `cancelShift`/`cancelRoutine`. На Windows используются таймеры и вычитание по сигнатуре, так как тосты не постоянны.

### `lib/core/application/providers.dart`

Ядровые Riverpod-провайдеры: `appDbProvider` (Drift `AppDb`),
`journalRepositoryProvider` (`DriftJournalRepository`),
`journalLayerProvider` (`JournalLayer`), `tickerProvider` (`AppTicker`).

### `lib/core/application/ticker.dart`

`AppTicker extends ChangeNotifier` — единственный периодический таймер, тики которого уведомляют слушателей; `pause()`/`resume()` следуют за жизненным циклом приложения. Движет учёт смены/таймера в слое борта.

### `lib/core/data/atomic_json.dart`

`atomicWriteJson(File, Map)` — пишет JSON через временный файл и переименование, дабы сбой не оставил наполовину записанный снимок. Сериализует конкурентных писателей через хвост будущего на путь.

### `lib/core/data/database.dart`

Схема Drift (`schemaVersion` 6): таблицы `Journal` (прилагаемые записи с неизменным `originKey` + нуль-заполненным `seq`, `type`, `body`, `flags`, опциональным `sourceId`), `JournalOrigins` (реестр локальных происхождений), `JournalDeadLetters` (устойчивые записи об отказах проекций), `JournalProjectionHealth` (повреждённые проекции), `JournalImportConflicts` (конфликты импорта с опциональным `resolvedAt`), `JournalMediaMappings` (путь медиа к локальному пути по происхождению). `AppDb` открывает SQLite лениво, создаёт индексы типов и идентичностей, производит миграции на месте. `database.g.dart` — сгенерированный компаньон, не правится вручную.

### `lib/core/data/installation_identity_store.dart`

Интерфейс `InstallationIdentityStore` — `getOrCreateOriginKey()`,
`replaceOriginKey()` для прочного локального происхождения.
`MethodChannelInstallationIdentityStore` — мост к платформенному хранению: Android Keystore, Windows Credential Manager.

### `lib/core/data/journal_layer.dart`

`JournalLayer extends ChangeNotifier` — насос журнала и реестр проекций. `log()` выделяет `seq` в одной транзакции и прикладает запись; `pump()` передаёт новые записи зарегистрированным проекциям (`register()` привязывает имя проекции к набору типов и коллбеку применения) и ведёт курсор по проекциям; внутри транзакций насос откладывается до завершения внешней транзакции. Отказ проекции: записывает мёртвое письмо и помечает проекцию повреждённой в одной транзакции; `retryProjection()` воссоздаёт проекцию из пустого воспроизведением в порядке источников и очищает отказ лишь после достижения последней записи. Поддержка импорта: `importEntry()` (вставлено/дубликат/конфликт), переназначение source-id и путей медиа, `resolveImportConflict()`. Также `reread()`, `clearAll()`, `reclaimSpace()`, сохранение состояния снимка (`journal_layer.json`) с отложенным планированием.

### `lib/core/data/journal_repository.dart`

Порт `JournalRepository` + `DriftJournalRepository`. Транзакционное выделение последовательности (счётчик возобновляется на `max(seq)+1`), `insert()` с флагами, `insertImported()` с вычитанием идентичностей, производящий `JournalImportResult`
(`inserted`/`duplicate`/`conflict`) и записи `JournalImportConflict`, фиксация/запрос отказа проекции (`recordProjectionFailure`,
`unresolvedProjectionFailures`, `markProjectionHealthy`), обслуживание (`clearEntries` отказывает, пока существуют неразрешённые отказы, `deleteSynced`, `reclaimSpace` = checkpoint + VACUUM + optimize), поток `watchLastEntryId()`.

### `lib/core/data/json_io.dart`

Совместимый реэкспорт `atomicWriteJson` для репозиториев функций.

### `lib/core/domain/journal_entry.dart`

`JournalEntry` — неизменная строка журнала: `id` (rowid SQLite, локальный порядок и связь объекта), `originKey` + `seq` (переносимая идентичность), `type`, `body` (JSON-строка), `flags`, `createdAt`. `copyWith` меняет лишь тело.

### `lib/core/domain/journal_types.dart`

`JournalType` — стабильные числовые идентификаторы событий (след 0, рутина 1, таймер 2, актёр 3, борт 4, узел поля 5, шаблон 6, разрешение импорта 7) с списками `active`/`all`. `JournalFlag` — битовые флаги (`urgent`, `disputable`, `busted`, `synced`, `correction`, `fromServer`, …) и `serviceMask`. Константа `kJournalOverhead`.

### `lib/core/localization/i18n.dart`

`I18n` — загружает встроенный словарь (assets) для кода языка; `t(key)` — поиск перевода с возвратом к ключу.

### `lib/core/localization/providers.dart`

`i18nProvider` — `NotifierProvider<I18nController, I18n?>` хранит живой словарь; `update()` заменяет его при смене языка.

## `lib/shared/`

### `lib/shared/application/app_actions.dart`

`AppActions` — связка общеприкладных обратных вызовов, явленные `main.dart`:
`refresh`, `reloadI18n`, `openRoutine`, `exportRoutine`, `afterJournalReset`.
`appActionsProvider` — необязательный `StateProvider`, через коей взывают виджеты.

### `lib/shared/application/downloads.dart`

Сохраняет плоды выгруза в каталог `Downloads/polyrutina`:
`saveFileToDownloads(File)`, `saveTextToDownloads(name, text)`, оба возвращают
`SavedDownload(name, location)`; `_availableTarget` подбирает не сталкивающееся имя.

### `lib/shared/application/format.dart`

Учетные форматеры, принимающие `Translate`: `fmtDate`,
`fmtDateFull`, `fmtTime`, `fmtEditable`/`parseEditable` (правимый текст даты и времени),
`fmtNoticeTime`/`parseNoticeTime` (упреждение напоминания), `weekdayKey`.

### `lib/shared/application/haptics.dart`

`triggerHapticFeedback(intensity)` — отображает уровень отдаче приложения на платформенную тактильную отдачу.

### `lib/shared/application/navigation_provider.dart`

`selectedTabProvider` / `SelectedTabController` — нынешний индекс корневой вкладки.

### `lib/shared/application/provider_read.dart`

`readProvider(context, provider)` — единократное чтение Riverpod из `BuildContext` для простых обратных вызовов.

### `lib/shared/presentation/app_layout.dart`

`appScreenMaxWidth(side)` — ограничивает ширину корневого содержимого на широких экранах.

### `lib/shared/presentation/bort_metrics.dart`

Система масштаба. Перечисление `BortTextRole` (множитель шрифта по роли) и `BortMetrics`:
`calculateSide()` выводит сторону базового квадрата из платформенного и прикладного масштаба;
`fontSizeForSide()`, `textScaleForSide()`, `unit(factor)`;
`normalizeTextTheme()` приводит текстовую тему Material к одному размеру шрифта.

### `lib/shared/presentation/control_row.dart`

`ControlRow` — рядовая лента круглых пультовых виджетов с увеличением;
`ControlRow.reserve()` вычисляет место, какое виджет занимает у края экрана (употребляется для отступа заголовков).

### `lib/shared/presentation/frame.dart`

`FrameStyle(color, width)` — общая стиля рамки, выводимая из нынешней палитры.

### `lib/shared/presentation/help_label.dart`

`HelpLabel` — встроенная метка, открывающая диалог сведения о справке.

### `lib/shared/presentation/pults/pulse.dart`

`Pulse` — анимированное пульсирующее кольцо, отмечающее недавне затронутый виджет.

### `lib/shared/presentation/pults/pult_core.dart`

Модель пульта (кругового радиального виджета): `PultSpec` — описатель одного виджета
(значок, метка, нажатие, необязательные `subs`/`subsBuilder`/`longSubs` порождения, состояние выбранности);
`PultState extends ChangeNotifier` — общее состояние раскладки (базовая сторона, подтверждаемый виджет через `setConfirming`);
`PultScope` InheritedNotifier для его явления; `PultSheetScope` для состояния листа.

### `lib/shared/presentation/pults/pult_sheet.dart`

`showPultSheet()` — представляет набор виджетов `PultSpec` плавающим листом
с собственной радиальной раскладкой; сторожит от двойного раскрытия.

### `lib/shared/presentation/pults/pult_tick.dart`

`PultTick` — сжатый пультовый виджет действий пуска и остановки смены и таймера.

### `lib/shared/presentation/pults/root_pult.dart`

`RootTabItem` (значок + ключ метки) и `RootPult` — угловая радиальная кнопка, открывающая лист корневых вкладок.

### `lib/shared/presentation/stub_tab.dart`

`StubTab` — заглушка экрана для неосуществлённой вкладки.

### `lib/shared/presentation/widgets/block.dart`

`Block` — рамочный озаглавленный блок содержимого, многократно употребляемый по экранам (заголовок, отступы, учет палитры).

### `lib/shared/presentation/widgets/bort_field.dart`

`BortField` — формованное текстовое поле с отложенным завершением: `onChanged` — живой обратный вызов,
`onCommit` сохраняет при потере фокуса и отправке, `onSubmitted` для явной отправки;
воспринимает внешние изменения значения через `didUpdateWidget`.

### `lib/shared/presentation/widgets/confirm_dialog.dart`

`showConfirm()` — диалог да и нет, возвращающий `Future<bool>`.

### `lib/shared/presentation/widgets/dialog_frame.dart`

`DialogFrame` — общая оболочка диалога (заголовок, рамочное тело, палитра);
`DialogTitle` — заголовок; `FixedListViewport` — sizing не прокручиваемого списка в диалоге.

### `lib/shared/presentation/widgets/link_text.dart`

`LinkText` — нажимаемый формованный текст-ссылка.

### `lib/shared/presentation/widgets/notice_dialog.dart`

`showNotice()` — информационный диалог.

### `lib/shared/presentation/widgets/progress_dialog.dart`

`ProgressToken extends ChangeNotifier` — работник доносит `report(0..1)` и
`cancel()`; `ProgressDialog` сие являет. Употребляется выгрузом, ввозом и уплотнением.

### `lib/shared/presentation/widgets/screen_header.dart`

`ScreenHeader` — рядовая лента заголовка экрана с пультовым гнездом (включая необязательные
`exitLongSubs`), выделяющая место под корневой пульт.

### `lib/shared/presentation/widgets/wheel_picker.dart`

Колесные избиратели: `WheelValuePicker` (общий), `WheelColumn` (значения с необязательным форматером), статические диалоги `WheelValuePicker.showDurationWheelPicker` и
`showDateWheelPicker`, а также построение диалога.

## `lib/features/routines/`

### `lib/features/routines/domain/routine.dart`

Чистая доменная модель (без импорта Flutter). `RoutineBlock` — одна фаза таймера
(`prep`/`transit`/`work`/`idle`/`closeout`, список `kinds`): накопленные секунды,
необязательный `startedAt`, метка `timeEdited`; `secondsNowAt`, `start`, `pause`,
`setEditedTime` (ноль очищает метку). `Routine` — id, имя, `createdAt`,
блоки, срок `scheduledAt`, настройки напоминания (`noticeBeforeSec`+`noticeSet`),
`flags`, `completed`, `sourceKey` (переносимая идентичность для выгруза),
`fieldParents`, `lastBlockKind`; правила: `blockOf`, `startBlockAt`,
`pauseBlockAt`, `pauseRunningBlocksAt`, `completeAt`, `reopenAt`,
`isOverdueAt`, `noticeMoment()`. Оба класса имеют JSON-преобразование.

### `lib/features/routines/application/routine_access.dart`

Интерфейс `RoutineAccess` (расширяет `Listenable`) — договор чтения и записи, через коей взывают иные функции: `findRoutine`, `findRoutineBySourceKey`, `createRoutine`,
`duplicateRoutine`, `writeSnapshot`, `renameRoutine`, `deleteRoutine`,
`setFlags`, `setSchedule`, `setNotice`/`clearNotice`, `attachToField` /
`detachFromField`, `setCompleted`, `setBlockTime`, `toggleBlock`, `pauseBlock`.
Всякий изменитель принимает `JournalLayer` и прикладает свою запись журнала.

### `lib/features/routines/application/routine_commands.dart`

`RoutineCommands` (`routineCommandsProvider`) — сквозные пользовательские команды:
`toggleBlockWithShift` (взаимная блокировка смены и таймеров рутины по настройкам),
`toggleShift`.

### `lib/features/routines/application/routine_dependencies.dart`

Типизированные обратные вызовы, сопрягающие RoutineLayer с иными функциями без импорта функция→функция: `RoutineFieldContext(Reader)` (деятельное поле/корень), `RoutineFieldNameReader`,
`RoutineTraceCopier` (перенос слотов следов при удвоении рутины).

### `lib/features/routines/application/routine_layer.dart`

`RoutineLayer extends ChangeNotifier implements RoutineAccess` — проекция журнала рутин (тип `routine`). Регистрируется при `JournalLayer.init`;
`_applyEntry` воспроизводит тела создания, переименования, флагов, расписания, блока и привязки поля.
Ведёт индексы (`_rebuildIndices`, индекс родительских полей) и `migrateFieldParents`.
Сохранение снимка в `routine_layer.json` (отложенные `_scheduleSave` /
`saveNow`). Абстракция `OverdueScheduler` (`refresh`/`cancel`) взывается при изменении расписания; `duplicateRoutine` переносит следы через внедрённый переносчик.
Искажённая применённая запись бросает исключение → мёртвое письмо слоя журнала.

### `lib/features/routines/application/routine_repository.dart`

Порт `RoutineRepository` + `RoutineCache` (рутины и позиция журнала).

### `lib/features/routines/application/notification_manager.dart`

Согласует постоянные оповещения с живым состоянием: на каждом тике обновляет оповещение смены (`_updateShift`) и оповещение текущей рутины
(`_updateRoutine`) с истёкшим временем и кнопкой остановки; вычитает по сигнатуре;
`dispose()` отменяет оба.

### `lib/features/routines/application/providers.dart`

`routineRepositoryProvider` (`JsonRoutineRepository`), `routineLayerProvider` —
создают `RoutineLayer` с обратными вызовами зависимостей поля и следов, разрешаемыми из провайдеров иных функций.

### `lib/features/routines/data/json_routine_repository.dart`

`JsonRoutineRepository` — читает и пишет `routine_layer.json` атомично;
записывает позицию журнала, коей снимок представляет; искажённый файл → пустой кэш с журналом отладки (`_invalidCache`, `_logMalformedRoutine`).

### `lib/features/routines/presentation/routine_block_view.dart`

`RoutineBlockView` — рядовая лента одного блока таймера: живая текстовка таймера, пуск и остановка,
правимое время, метка правки.

### `lib/features/routines/presentation/routine_card.dart`

`RoutineCard` — экран подробностей рутины: правка имени, пульт флагов, избиратели расписания и
напоминания, блоки следов, раздел следов, удаление и удвоение. Раскрывается через `AppActions.openRoutine`.

### `lib/features/routines/presentation/routine_flags.dart`

`buildFlagSubs()` — создаёт подвиджеты пульта флагов рутины
(срочно, аварийно, важно…).

### `lib/features/routines/presentation/routine_plate.dart`

`RoutinePlate` — сжатая плитка рутины для списка (имя, текущий блок, пульт быстрого пуска и остановки).

### `lib/features/routines/presentation/routines_tab.dart`

`RoutinesTab` — главная вкладка: строит `_RoutineListModel`/`_RoutineListSection`,
группируя рутины по происхождению полей, отфильтровывает текущие, упорядочивает по недавнему действию;
`_FieldPlate` рисует пульт навигации по полям. Крупнейший файл представления функции.

### `lib/features/routines/presentation/timer_text.dart`

`TimerText` — самостоятельно тикающая текстовка таймера (hmmss) на AppTicker.

## `lib/features/fields/`

### `lib/features/fields/domain/field_node.dart`

`FieldNode` — один узел дерева полей: id, имя, идентификаторы родительских узлов (множественное родительство),
`createdAt`, `sourceKey`; преобразование JSON.

### `lib/features/fields/domain/field_tree.dart`

`FieldTree` — чистые статические правила дерева над `Map<int, FieldNode>`: `canAttach`
(проверка цикла), `attach`, `detach`, `remove`, `isDescendant`.

### `lib/features/fields/application/field_access.dart`

Интерфейс `FieldAccess` — поверхность чтения, через коей взывают иные функции (карта узлов, id деятельного поля, корень).

### `lib/features/fields/application/field_layer.dart`

`FieldLayer extends ChangeNotifier implements FieldAccess` — проекция журнала узлов полей (тип `fieldNode`). `init()` регистрируется в журнале;
`_applyEntry` воспроизводит создание, переименование, привязку, отцепку и удаление. `setActiveField`
ведёт текущее обозреваемое поле; `createRootIfNeeded` создаёт корень дерева;
`createField`/`createNode`, `renameNode`, `attachNode`/`detachNode`,
`deleteNode` (правило переназначения родителей), `isDescendant`. Снимок в
`field_layer.json` с отложенным сохранением.

### `lib/features/fields/application/field_repository.dart`

Порт `FieldRepository` + `FieldCache` (узлы и позиция журнала).

### `lib/features/fields/application/providers.dart`

`fieldRepositoryProvider` (`JsonFieldRepository`), `fieldLayerProvider`.

### `lib/features/fields/data/json_field_repository.dart`

`JsonFieldRepository` — атомарное чтение/запись `field_layer.json` с позицией
журнала; искажённый файл → пустой кэш и журнал отладки.

## `lib/features/days/`

### `lib/features/days/presentation/days_tab.dart`

`DaysTab` — календарная вкладка над рутинами через провайдеры иных функций (без собственного слоя): горизонтально прокручиваемые месяцы (`_monthOf`, `_onScroll`), ячейки дней
со статусом `_Mark` (запланировано/незавершено/завершено по `scheduledAt`, `completedAt`, текущим блокам), лист легенды, `_openDay` — экран дня,
`_createOnDay` создаёт рутину, запланированную на ячейку.

## `lib/features/traces/`

### `lib/features/traces/domain/trace.dart`

Модели следов. `TraceKind` — `text`/`checklist`. `MediaKind` — `audio`, `photo`,
`video`, `geo`, `file` (`all`). `Trace` — id, род, `slot` (именованная точка прикрепления на объекте, напр. блоке рутины), текст, `items` (строки списка),
`parents`/`children` (связи объектов), `files` (записи медиа), `fieldParents`,
надгробие `deleted`. `TraceItem` — строка списка с отметкой завершения и собственными связями родителей и детей. `TraceFile` — одно хранимое медиа (путь, род медиа, необязательные гео-координаты и адрес). Для всех — преобразование JSON.

### `lib/features/traces/domain/geo_location.dart`

`GeoCoordinates` (широта/долгота), `GeoAddress` (отображаемое имя + координаты).

### `lib/features/traces/application/trace_access.dart`

Интерфейс `TraceAccess` — договор создания и правки: `createText`,
`createChecklist`, `updateItems`, `attachFile` (каждый прикладает запись журнала).

### `lib/features/traces/application/trace_layer.dart`

`TraceLayer extends ChangeNotifier implements TraceAccess` — проекция журнала следов (тип `trace`). `_applyEntry` воспроизводит create/attach_file/update_items
и явно отвергает неизвестные действия (мёртвое письмо вместо безмолвной пустой записи). Индексы: по объекту (`attachedTo`), по полю (`attachedToField`,
`traceCountForField`), по слоту (`findFirstBySlot`, `findFirstByKindSlot`), имена медиа (`attachedMediaNames`). Изменители: `createText`, `createChecklist`,
`updateText`, `updateItems`, `attachFile` (медиа сохраняется через репозиторий,
отображение записывается в журнал), `removeFile`, `copyForParent` (употребляется удвоением рутины). Снимок `trace_layer.json`; само содержимое медиа живёт файлами,
никогда не в теле записей журнала.

### `lib/features/traces/application/trace_repository.dart`

Порт `TraceRepository` + `TraceCache` (следы и позиция журнала).

### `lib/features/traces/application/providers.dart`

`traceLayerProvider`, `traceRepositoryProvider` (`JsonTraceRepository`),
`geoRepositoryProvider` (`GeolocatorGeoRepository`).

### `lib/features/traces/data/geo_repository.dart`

Порт `GeoRepository` — `watchPosition()`, `currentPosition()`,
`searchAddress()`. `GeolocatorGeoRepository` — на geolocator, запрашивает разрешение лениво,
разбирает результаты меток в `GeoAddress`.

### `lib/features/traces/data/json_trace_repository.dart`

`JsonTraceRepository` — атомарные чтение/запись `trace_layer.json` с позицией
журнала; искажённый файл → пустой кэш и журнал отладки.

### `lib/features/traces/presentation/trace_field.dart`

`TraceField` — раздел следов, прикрепляемый к рутине и карте: перечисляет следы по слотам,
открывает редакторы списка, медиа и текста. `TraceFieldActionsController` +
`TraceFieldActions` — гнездо пульта добавления следов (фото, видео, аудио, гео, файл, текст, список).

### `lib/features/traces/presentation/trace_media_row.dart`

`TraceMediaRow` — ленточная полоса значков медиа следа.

### `lib/features/traces/presentation/screens/checklist_screen.dart`

`ChecklistScreen` — полноэкранный редактор списка: добавление, правка, переключение и удаление строк,
вложенные связи строк, сохранение через `updateItems`.

### `lib/features/traces/presentation/screens/geo_picker.dart`

`showGeoPicker()` — экран карты для гео-следов: живое местоположение через
`GeoRepository`, источники плиток (`_TileSource`, переключаемые), карта с движением и масштабом (`GeoMapPreview`), поиск адреса, сохраняет медиа `geo`.

### `lib/features/traces/presentation/screens/media_viewer.dart`

`MediaViewer` — полноэкранный просмотрщик медиа следов (фото/видео/аудио/гео) с переходом по файлам следа.

### `lib/features/traces/presentation/screens/windows_camera_capture.dart`

`captureWindowsCamera()` — экран съёмки камеры лишь для Windows (кадровый источник win32), возвращающий `XFile`; запасный путь съёмки фото и видео, где мобильные избиратели отсутствуют.

### `lib/features/traces/presentation/services/audio_dialog.dart`

`showAudioDialog()` — запись звука (плагин record) с измерителем уровня, затем прикрепление как медиа `audio`.

### `lib/features/traces/presentation/services/media_picker.dart`

`showMediaPicker()` — единая точка выбора и прикрепления: циклы фото и видео (множественный выбор), выбор файла, маршрутизация камеры; всякий выбранный файл проходит через
`TraceAccess.attachFile`.

## `lib/features/settings/`

Функция настройки владеет бортом — операционным слоем: учёт смены и борт-времени, настройки темы, языка и масштаба, черновики, счётчики установки.

### `lib/features/settings/domain/bort_time.dart`

`BortTime` — непрерывные часы борта (дежурства): `pulse()` отмечает деятельность,
`tick()` накапливает активную секунду, `stopNow()`, `checkDayBoundary()` закрывает день, `dayStartBefore(now)` — пособие полуночи; состояние JSON, `reset()`.

### `lib/features/settings/domain/field_shift_state.dart`

`FieldShiftState` — состояние смены одного поля: вкл и выкл, время начала,
накопленные секунды, метка правки; преобразование JSON.

### `lib/features/settings/domain/shift_accounting.dart`

Чистая арифметика смены: `ShiftDailyTotal(dayStart, seconds)`; `ShiftAccounting` —
живое значение `secondsAt()`, `closeDay()` рассекает текущую смену на границе дня с
ограничением правдоподобия `_capDay`.

### `lib/features/settings/domain/time_series.dart`

`TimeSeries` — история месячных итогов по полям (секунды борта и смены по дням):
`addDay`, `daysFor`, `lastMonth`, `pruneBefore`, отложенное сохранение; `MonthTotals`.

### `lib/features/settings/domain/time_series_repository.dart`

Порт `TimeSeriesRepository` — чтение и сохранение документа рядов.

### `lib/features/settings/application/operational_access.dart`

Интерфейс `OperationalAccess` — потребное иным функциям: `nextMediaIndex`,
`nextExportIndex`, `applySeriesMonth`, `setLastExportId`, `setLastRereadId`.

### `lib/features/settings/application/operational_layer.dart`

`OperationalLayer extends ChangeNotifier implements OperationalAccess` — средоточие настроек и операционного состояния (`operational_layer.json`). Слагает
`BortTime`, `FieldShiftState` по полям, `TimeSeries`, `DraftsStore`,
`InstallStore`, `ThemeStore`. Являет средства палитры (`bg`, `fg`, `mid`,
сигнальные), язык, масштаб, левосторонность, ночную и автоматическую тему, настройки меток кнопок и
смены. Журналиемые части: `attachJournal` + `_applySeriesEntry` воспроизводят записи месяцев рядов (`JournalType.actor/bort`); `tickBort()` на каждом тике;
пуск и остановка смены (`stopShift`, запись границы дня
`_recordShiftDay`/`_recordBortDay`); `pulseBort`. Не вполне проекция — большинство настроек сохраняется вне журнала.

### `lib/features/settings/application/providers.dart`

`operationalLayerProvider`.

### `lib/features/settings/data/bort_file.dart`

`BortFile` — атомарное чтение и сохранение JSON настроек борта с отложенным таймером записи.

### `lib/features/settings/data/drafts_store.dart`

`DraftsStore` — незавершённые текстовые черновики по ключу объекта и слота и отметки об отправке;
хранятся отдельно от журналиемых следов.

### `lib/features/settings/data/install_store.dart`

`InstallStore` — идентичность устройства (`deviceId` через device_info_plus, `firstRunUnixSec`)
и монотонные счётчики (`nextMediaIndex`, `nextExportIndex`) для именовании выгрузов и вложений.

### `lib/features/settings/data/json_time_series_repository.dart`

`JsonTimeSeriesRepository` — атомарное JSON-сохранение документа рядов.

### `lib/features/settings/data/theme_store.dart`

`ThemeStore` — разрешает палитры (обычную и самобытную, дневную и ночную), переселяет старые ключи цветов, `colorToHex`. Питает средства палитры `OperationalLayer`.

### `lib/features/settings/presentation/action_dialog.dart`

`showTimeHistory()` — диалог истории учёта времени: помесячные сетки дней из `TimeSeries` (`_SeriesUi`), живые значения смены и борта.

### `lib/features/settings/presentation/rubka_appearance.dart`

`RubkaAppearance` — панель внешнего вида: избрание темы, самобытные цвета, ползунок масштаба,
ночная и автоматическая темы, избрание языка.

### `lib/features/settings/presentation/rubka_columns.dart`

`RubkaColumns` / `RubkaSectionDivider` — двухстолбцовая подпорка панелей Рубки.

### `lib/features/settings/presentation/rubka_control.dart`

`RubkaControl` — главная панель управления: ряд смены, действия журнала, ссылки на иные панели Рубки.

### `lib/features/settings/presentation/rubka_permissions.dart`

`RubkaPermissions` — состояние и запрос платформенных разрешений (оповещения, местоположение), строки `_PermEntry`.

### `lib/features/settings/presentation/shift_row.dart`

`ShiftRow` — рядовая лента живого таймера смены с пуском и остановкой и ручной правкой.

## `lib/features/export_import/`

### `lib/features/export_import/domain/import_manifest.dart`

Разбор выгружаемого манифеста состояния в простые записи: `ImportManifest` —
`parseRoutine`, `parseSeries`; `ParsedRoutine`/`ParsedBlock`,
`ParsedTrace`/`ParsedItem`/`ParsedFile`, `ParsedMonth`. Проверка живёт здесь, дабы служба занималась переносом.

### `lib/features/export_import/application/dlo_archive.dart`

`DloArchive.encode(...)` — сводит неразрешённые отказы проекций и конфликты импорта в один диагностический документ JSON (переходящий артефакт, а не формат сопряжения).

### `lib/features/export_import/application/export_context.dart`

`ExportContext` — связка всех слоёв, потребных выгрузу (журнал, рутины, поля, следы, борт); `exportContextProvider` слагает её.

### `lib/features/export_import/application/import_archive_reader.dart`

Порт `ImportArchiveReader` + `ImportArchiveEntry(name, bytes)` — чтение записей файла архива.

### `lib/features/export_import/application/import_media_repository.dart`

Порт `ImportMediaRepository` — `save(fileName, bytes)` → локальный путь, `delete`.

### `lib/features/export_import/application/import_service.dart`

`ArchiveImportService` — движок ввоза. `importArchives()` распределяет по файлам: `_importZip` (ZIP состояния: манифест → рутины, поля, следы и ряды применяются в одной транзакции журнала с извлечением медиа и откатом `_rollback`) и `_importJournalCopy` (архив journal.ndjson: копия с сохранением идентичностей через
`JournalLayer.importEntry`, конфликты заносятся на разбор). Счётчики `ImportResult`
с `merge`. `_applyParsed` пишет разобраные сущности записями журнала.

### `lib/features/export_import/application/journal_archive_format.dart`

`JournalArchiveFormat` — договор архива копии журнала: `encodeManifest`,
`encodeEvents` (по JSON на строку с позицией, происхождением и seq),
`encodeMediaIndex`; строгий `decode` со структурной проверкой.
`JournalArchiveData`/`JournalArchiveMedia`.

### `lib/features/export_import/application/journal_compactor.dart`

`JournalCompactor.compact(...)` — уплотнение по воле пользователя: снимает нынешнее состояние, воссоздаёт журнал из слоёв функций, отказывает, пока неразрешённые DLO охраняют исходные записи; `CompactResult` с размерами и сведениями об идемпотентности.

### `lib/features/export_import/application/providers.dart`

`importArchiveReaderProvider` (`ZipImportArchiveReader`),
`importMediaRepositoryProvider` (`LocalImportMediaRepository`),
`archiveImportServiceProvider`, `incomingArchivePathsProvider` (очередь из точки приёма Android).

### `lib/features/export_import/application/report_json.dart`

`ReportJson` — строит тело манифеста выгруза: `buildFields`, `buildSeries`,
`buildRoutine` (блоки, следы с файлами, связи полей) из живых слоёв.

### `lib/features/export_import/data/local_import_media_repository.dart`

`LocalImportMediaRepository` — пишет ввозимые медиа под каталог медиа с безопасным от столкновений именованием; `delete` для отката.

### `lib/features/export_import/data/zip_import_archive_reader.dart`

`ZipImportArchiveReader` — разворачивает ZIP и возвращает все записи в памяти.

### `lib/features/export_import/presentation/dlo_report.dart`

`buildDloCopy(journal)` — собирает неразрешённые отказы и конфликты, кодирует через
`DloArchive`, сохраняет в Загрузки для передачи.

### `lib/features/export_import/presentation/import_conflict_dialog.dart`

`ImportConflictDialog` — показывает существующее и входящее тела записей;
`ImportConflictChoice(resolution)` возвращает `keep_existing` / `choose_new` /
`merge` / `dead_letter`.

### `lib/features/export_import/presentation/incoming_archive_handler.dart`

`IncomingArchiveHandler` — корневой виджет приложения, разбирающий
`incomingArchivePathsProvider` (файлы, открытые извне) и запускающий
`runArchiveImport()` с ходом работы и диалогами конфликтов.

### `lib/features/export_import/presentation/report.dart`

`ReportBuilder` — точки входа выгруза: `build` (ZIP состояния), `buildFullCopy`
(ZIP копии журнала), `buildSingle`/`buildSelected` (одна рутина либо выбор)
→ `_buildAndShare` (лист передачи и Загрузки). Тяжёлую работу ведут изоляторы
(`_buildArchiveIsolate`, `_buildJournalCopyIsolate`).

### `lib/features/export_import/presentation/rubka_data.dart`

`RubkaData` — панель данных Рубки: размер базы и медиа, список медиа, действия выгруза и ввоза,
уплотнение журнала (`_compress` являет ошибки), осмотр отказов проекций и повтор, разбор конфликтов импорта. Крупнейший файл функции.

### `lib/features/export_import/presentation/rubka_tab.dart`

`RubkaTab` — корневая вкладка, собирающая панели Рубки (управление, данные, внешний вид, столбцы, разрешения) за `ScreenHeader`.