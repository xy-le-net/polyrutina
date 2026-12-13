# Опись источников `lib/`

<<<<<<< HEAD
[версия на английском](LIBRARY_MAP.md)

Опись рассмотрена 2026-12-06. Пособие описывает всякий текущий файл под `lib/`: его назначение, затем роль, главные типы и ключевые члены. Оно есть подмога для навигации, а не замена чтению осуществления и испытаний. При добавлении, изъятии либо перемещении исходных файлов соответственный раздел обновляется.

Всякая статья несёт отметку `last modified` — время изменения файла в рабочем дереве, запечатлённое при рассмотрении. Прогон слежения за изменениями сравнивает сии отметки с нынешними временами изменения; выписка либо клон сбрасывают времена, посему отметка значима лишь в пределах одного рабочего дерева.

## Краткий обзор

| Путь | Роль |
| --- | --- |
| [`lib/main.dart`](lib/main.dart) | Сборка приложения, начальное устроение, корневая навигация и обращённые к платформе действия. |
| [`lib/core/`](lib/core) | Инфраструктура, общая для функций: журнал и база, общие провайдеры, тикер, локализация и оповещения. |
| [`lib/features/`](lib/features) | Возможности изделия, устроенные по функциям и слоям. |
| [`lib/shared/`](lib/shared) | Многократно используемые вспомогательные средства и средства интерфейса, не принадлежащие одной функции. |
| [`tools/`](tools) | Точки входа на Dart, назначенные единственно разработчику; с приложением не поставляются. |
| [`lib/.gitignore`](lib/.gitignore) | Правила исключения для файлов, созидаемых под `lib/`. |

Большинство папок функций употребляют `domain/` для моделей и правил, `application/` для операций, состояния и портов функции, `data/` для осуществлений сохранения либо сопряжения, а `presentation/` для экранов и виджетов. Функция может опускать ненужные слои; например, `days` ныне имеет лишь код представления, читающий состояние прикладного слоя иных функций.

## Точка входа приложения

**[`lib/main.dart`](lib/main.dart)** — запускает Flutter и Riverpod, совершает начальное устроение слоёв ядра и функций, ведёт три корневые закладки, отверзает карточки рутин и согласует оповещения и поступающие архивы.

last modified: 2026-12-03 20:42.

Сборка приложения и корневая оболочка.

- `PolyRutinaApp` — корневой виджет. `_init()` поднимает слои в порядке зависимостей: журнал → операционный слой → следы → поля (создаёт корневое поле) → рутины (запускает `migrateFieldParents`) → присоединяет операционный слой к журналу, начинает перекачку журнала. При неудаче являет видимый экран ошибки.
- Владеет жизненным циклом: при паузе сохраняет все слои и приостанавливает тикер; при возобновлении восстанавливает тикер, яркость системы и ожидающие действия оповещений.
- Ведёт корневые закладки (рутины / дни / рубка), выдвигает `RoutineCard` на вложенном навигаторе и связывает «назад», Escape и правую кнопку с одним и тем же обработчиком.
- Применяет тему из операционного слоя чрез подпись палитры (`_computeBortSignature`), перезагружает `I18n` при смене языка и поддерживает левостороннюю раскладку глобальным переворотом `Directionality`.
- Слушает EventChannel `polyrutina/incoming_archives` (приёмник общего доступа Android) и направляет пути в `incomingArchivePathsProvider`.
- `RootPult` + `showPultSheet` являют переключатель корневых закладок; `_waitingScreen` показывает значок и случайный локализованный девиз при запуске.
- `_OverdueSchedulerImpl` — осуществляет `OverdueScheduler` поверх `NotificationService`; сериализует обновления оповещений через хвост футур, дабы устаревшие будильники не перемешивались.
- Завершение устроения избирает корневую закладку: Rubka при первом запуске (`OperationalLayer.wasFirstLaunch`), календарь при последующих.
=======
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
>>>>>>> ui_wrx

## `core/`

### `core/application/`

<<<<<<< HEAD
**[`lib/core/application/notification_service.dart`](lib/core/application/notification_service.dart)** — начальное устроение, расписание и доступ к действиям и телам оповещений платформы.

last modified: 2026-12-02 21:16.

Статический мост к оповещениям платформы (`flutter_local_notifications` на Android, `win_toast` на Windows). Два канала: беззвучный `ongoing` (текущая рутина и смена) и звуковой `overdue`. Ключевые члены: `init()`, `showOverdue`/`scheduleOverdueNotice`/`cancelOverdueNotice` (по рутине, диапазон ID `200000+`), оповещения текущей рутины и смены, `payloadNotifier` (тело касания для потребления приложением), `consumePendingAction()` (кнопки действий оповещений, например `stop_shift`/`stop_routine`), `cancelShift`/`cancelRoutine`. Windows употребляет таймеры и дедупликацию по подписи, ибо всплывающие сообщения непостоянны.

**[`lib/core/application/providers.dart`](lib/core/application/providers.dart)** — общеприкладные провайдеры базы, хранилища и слоя журнала, а также тикера; сверх того `dataRefreshTickProvider` с `bumpDataRefresh`, возвещающий изменения данных, опирающихся на журнал, вне пути слушателей слоёв.

last modified: 2026-12-03 20:42.

Провайдеры Riverpod ядра: `appDbProvider` (Drift `AppDb`), `journalRepositoryProvider` (`DriftJournalRepository`), `journalLayerProvider` (`JournalLayer`), `tickerProvider` (`AppTicker`).

**[`lib/core/application/ticker.dart`](lib/core/application/ticker.dart)** — общий периодический источник тиков для зависимого от времени интерфейса и операционного состояния.

last modified: 2026-12-02 17:15.

`AppTicker extends ChangeNotifier` — единый периодический таймер, чьи тики оповещают слушателей; `pause()`/`resume()` следуют жизненному циклу приложения. Ведёт учёт смены и таймеров в операционном слое.

### `core/data/`

**[`lib/core/data/atomic_json.dart`](lib/core/data/atomic_json.dart)** — пишет JSON чрез атомарную замену, дабы снимки не оставались недописанными.

last modified: 2026-12-03 20:42.

`atomicWriteJson(File, Map)` — пишет JSON чрез временный файл с переименованием, отчего падение не оставляет недописанного снимка. Сериализует одновременных писателей для каждого целевого файла чрез хвост футур по пути.

**[`lib/core/data/database.dart`](lib/core/data/database.dart)** — схема Drift и устроение базы для журнала SQLite.

last modified: 2026-12-03 09:15.

Схема Drift (`schemaVersion` 6): таблицы `Journal` (дописываемые записи с неизменной идентичностью `originKey` + дополненный нулями `seq`, `type`, `body`, `flags`, необязательный `sourceId`), `JournalOrigins` (реестр местных происхождений), `JournalDeadLetters` (устойчивые записи отказов проекций), `JournalProjectionHealth` (повреждённые проекции), `JournalImportConflicts` (конфликты импорта с необязательным `resolvedAt`), `JournalMediaMappings` (исходный путь медиа → местный путь в пределах происхождения). `AppDb` отверзает SQLite лениво, созидает индексы типов и идентичности и совершает повышения на месте. `database.g.dart` — порождённый спутник, рукою не правится.

**[`lib/core/data/database.g.dart`](lib/core/data/database.g.dart)** — порождённый код Drift; порождается из `database.dart`, рукою не правится.

last modified: 2026-12-03 09:17.

Порождён Drift из `database.dart` (`schemaVersion` 6): базовый класс `_$AppDb`, классы таблиц (`Journal`, `JournalOrigins`, `JournalDeadLetters`, `JournalProjectionHealth`, `JournalImportConflicts`, `JournalMediaMappings`), их строковые и спутниковые классы, а также запросы, употребляемые хранилищем. Порождается заново `build_runner`; рукою не правится.

**[`lib/core/data/installation_identity_store.dart`](lib/core/data/installation_identity_store.dart)** — порт канала платформы для защищённого хранения UUID происхождения журнала на Android и Windows.

last modified: 2026-12-03 20:42.

Интерфейс `InstallationIdentityStore` — `getOrCreateOriginKey()`, `replaceOriginKey()` для долговечного местного происхождения. `MethodChannelInstallationIdentityStore` соединяется с хранилищем платформы: Android Keystore, Windows Credential Manager.

**[`lib/core/data/journal_layer.dart`](lib/core/data/journal_layer.dart)** — дописывает записи журнала, доставляет их зарегистрированным проекциям и согласует курсоры и перекачку во время транзакций.

last modified: 2026-12-05 21:25.

`JournalLayer extends ChangeNotifier` — перекачка журнала и реестр проекций. `log()` выдаёт `seq` в одной транзакции и дописывает; `pump()` доставляет новые записи зарегистрированным проекциям (`register()` связывает имя проекции с набором типов и обратным вызовом применения) и ведёт курсор для каждой проекции; внутри транзакций перекачка отлагается до завершения внешней транзакции. Отказ проекции: записывает мёртвое письмо и в одной транзакции помечает проекцию повреждённою; `retryProjection()` восстанавливает проекцию из пустого состояния воспроизведением в порядке источников и очищает отказ лишь по достижении последней записи. Поддержка ввоза: `importEntry()` (inserted/duplicate/conflict), сопоставление исходных ID и путей медиа, `resolveImportConflict()`. Также `reread()`, `clearAll()`, `reclaimSpace()`, сохранение снимка состояния (`journal_layer.json`) с отложенным расписанием.

**[`lib/core/data/journal_repository.dart`](lib/core/data/journal_repository.dart)** — интерфейс хранения журнала и адаптер Drift; начальное устроение идентичности происхождения и выдача значений последовательности атомарно со вставками.

last modified: 2026-12-05 20:51.

Порт `JournalRepository` + `DriftJournalRepository`. Транзакционная выдача последовательности (счётчик возобновляется с `max(seq)+1`), `insert()` с флагами, `insertImported()` с дедупликацией идентичности, порождающий `JournalImportResult` (`inserted`/`duplicate`/`conflict`) и записи `JournalImportConflict`, запись и запрос отказов проекций (`recordProjectionFailure`, `unresolvedProjectionFailures`, `markProjectionHealthy`), обслуживание (`clearEntries` отказывает, доколе есть неразрешённые отказы, `deleteSynced`, `reclaimSpace` = checkpoint + VACUUM + optimize), поток `watchLastEntryId()`.

**[`lib/core/data/json_io.dart`](lib/core/data/json_io.dart)** — общие вспомогательные средства чтения и записи файлов JSON, употребляемые местным сохранением.

last modified: 2026-12-02 17:15.

Совместимый реэкспорт `atomicWriteJson` для хранилищ функций.
=======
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
>>>>>>> ui_wrx

### `core/domain/`

**[`lib/core/domain/journal_entry.dart`](lib/core/domain/journal_entry.dart)** — типизированное представление строки журнала в памяти и её идентичности `origin_key.seq`.

last modified: 2026-12-03 09:08.

<<<<<<< HEAD
`JournalEntry` — неизменяемая строка журнала: `id` (rowid SQLite, местный порядок и связь объектов), `originKey` + `seq` (переносимая идентичность), `type`, `body` (строка JSON), `flags`, `createdAt`. `copyWith` изменяет лишь тело.
=======
`JournalEntry` — неизменяемая строка журнала: `id` (SQLite rowid, местный
порядок и связь объекта), `originKey` + `seq` (переносимая идентичность),
`type`, `body` (строка JSON), `flags`, `createdAt`. `copyWith` изменяет
лишь тело.
>>>>>>> ui_wrx

**[`lib/core/domain/journal_types.dart`](lib/core/domain/journal_types.dart)** — стабильные числовые идентификаторы типов событий журнала и флаги записей.

last modified: 2026-12-03 09:58.

<<<<<<< HEAD
`JournalType` — стабильные числовые ID событий (trace 0, routine 1, timer 2, actor 3, bort 4, fieldNode 5, template 6, importResolution 7) со списками `active`/`all`. `JournalFlag` — битовые флаги (`urgent`, `disputable`, `busted`, `synced`, `correction`, `fromServer`, …) и `serviceMask`. Константа `kJournalOverhead`.
=======
`JournalType` — стабильные числовые идентификаторы событий (trace 0, routine
1, timer 2, actor 3, bort 4, fieldNode 5, template 6, importResolution 7) со
списками `active`/`all`. `JournalFlag` — битовые флаги (`urgent`,
`disputable`, `busted`, `synced`, `correction`, `fromServer`, …) и
`serviceMask`. константа `kJournalOverhead`.
>>>>>>> ui_wrx

### `core/localization/`

**[`lib/core/localization/i18n.dart`](lib/core/localization/i18n.dart)** — загружает словари и разрешает локализованные строки.

last modified: 2026-12-02 17:15.

<<<<<<< HEAD
`I18n` — загружает встроенный словарь (ресурсы) для языка; `t(key)` — поиск перевода с откатом к ключу.

**[`lib/core/localization/providers.dart`](lib/core/localization/providers.dart)** — состояние Riverpod для ныне загруженного словаря локализации.

last modified: 2026-12-02 17:15.

`i18nProvider` — `NotifierProvider<I18nController, I18n?>`, держащий живой словарь; `update()` заменяет его при смене языка.
=======
`I18n` — загружает встроенный словарь (assets) для языкового кода; `t(key)`
есть поиск перевода с запасным значением ключа.

**[`lib/core/localization/providers.dart`](lib/core/localization/providers.dart)** — состояние Riverpod для текущего загруженного словаря локализации.

last modified: 2026-12-02 17:15.

`i18nProvider` — `NotifierProvider<I18nController, I18n?>`, держащий живой
словарь; `update()` подменяет его при смене языка.
>>>>>>> ui_wrx

## `features/`

### `features/days/`

<<<<<<< HEAD
**[`lib/features/days/presentation/days_tab.dart`](lib/features/days/presentation/days_tab.dart)** — закладка календаря: переход по месяцам, отметки дат и состояний рутин, отверзание рутин, сопряжённых с днём.

last modified: 2026-12-02 17:17.

`DaysTab` — закладка календаря над рутинами, читаемыми чрез провайдеры иных функций (своего слоя нет): горизонтально листаемые месяцы (`_monthOf`, `_onScroll`), ячейки дней со статусом `_Mark` (назначено/незавершено/завершено из `scheduledAt`, `completedAt`, текущих блоков), лист легенды, лист подробностей дня `_openDay`, `_createOnDay` созидает рутину со сроком на ячейке.

Календарь потребляет состояние рутин и операционное; отдельного хранилища календарных данных он не вводит.
=======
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
>>>>>>> ui_wrx

### `features/export_import/`

#### `application/`

**[`lib/features/export_import/application/dlo_archive.dart`](lib/features/export_import/application/dlo_archive.dart)** — сериализует неразрешённые отказы проекций и конфликты импорта в один документ JSON.

last modified: 2026-12-03 14:56.

<<<<<<< HEAD
`DloArchive.encode(...)` — сериализует неразрешённые отказы проекций и конфликты импорта в один документ диагностики JSON (передаточное снадобье, а не формат синхронизации).

**[`lib/features/export_import/application/export_context.dart`](lib/features/export_import/application/export_context.dart)** — собирает порты доступа к функциям, нужные для вывоза и ввоза архивов.

last modified: 2026-12-03 20:42.

`ExportContext` — связка всех слоёв, нужных вывозу (журнал, рутины, поля, следы, операционный); `exportContextProvider` собирает её.
=======
`DloArchive.encode(...)` — сериализует неразрешённые отказы проекций и
конфликты импорта в один документ диагностики JSON (передаточное изделие, а
не формат синхронизации).

**[`lib/features/export_import/application/export_context.dart`](lib/features/export_import/application/export_context.dart)** — связывает порты доступа функций, нужные для вывоза и ввоза архивов.

last modified: 2026-12-03 20:42.

`ExportContext` — связка всех слоёв, нужных вывозу (журнал, рутины, поля,
следы, операционные); `exportContextProvider` слагает её.
>>>>>>> ui_wrx

**[`lib/features/export_import/application/import_archive_reader.dart`](lib/features/export_import/application/import_archive_reader.dart)** — порт и модель записи для чтения файлов из ввозимого архива.

last modified: 2026-12-02 17:15.

<<<<<<< HEAD
Порт `ImportArchiveReader` + `ImportArchiveEntry(name, bytes)` — чтение записей файла архива.

**[`lib/features/export_import/application/import_media_repository.dart`](lib/features/export_import/application/import_media_repository.dart)** — порт сохранения медиа, извлечённого при ввозе.

last modified: 2026-12-02 17:15.

Порт `ImportMediaRepository` — `save(fileName, bytes)` → местный путь, `delete`.

**[`lib/features/export_import/application/import_service.dart`](lib/features/export_import/application/import_service.dart)** — разбирает данные архива, сопоставляет ввозимые объекты, применяет изменения журнала и распоряжается ввезённым медиа и откатом.

last modified: 2026-12-04 13:53.

`ArchiveImportService` — двигатель ввоза. `importArchives()` направляет по файлу: `_importZip` (state ZIP: манифест → рутины/поля/следы/серии, применяемые в одной транзакции журнала с извлечением медиа и откатом `_rollback`) и `_importJournalCopy` (архив `journal.ndjson`: сохраняющая идентичность копия чрез `JournalLayer.importEntry`, конфликты записываются для разбора). `ImportResult` — счётчики со слиянием. `_applyParsed` пишет разобранные сущности как записи журнала.

**[`lib/features/export_import/application/journal_archive_format.dart`](lib/features/export_import/application/journal_archive_format.dart)** — определяет версионированный манифест ZIP полной истории и неизменяемые записи событий.

last modified: 2026-12-03 09:33.

`JournalArchiveFormat` — договор архива копии журнала: `encodeManifest`, `encodeEvents` (один JSON на строку с position/origin/seq), `encodeMediaIndex`; строгий `decode` со структурной поверкой. `JournalArchiveData`/`JournalArchiveMedia`.

**[`lib/features/export_import/application/journal_compactor.dart`](lib/features/export_import/application/journal_compactor.dart)** — пересозидает компактное состояние журнала из текущих проекций функций.

last modified: 2026-12-03 20:42.

`JournalCompactor.compact(...)` — вызываемое пользователем уплотнение: снимает текущее состояние, пересозидает журнал из слоёв функций, отказывает, доколе неразрешённые DLO защищают исходные записи; `CompactResult` с размерами и сведениями об идемпотентности.
=======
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
>>>>>>> ui_wrx

**[`lib/features/export_import/application/providers.dart`](lib/features/export_import/application/providers.dart)** — провайдеры портов и службы ввоза архивов, а также очереди поступающих путей архивов.

last modified: 2026-12-02 17:15.

<<<<<<< HEAD
`importArchiveReaderProvider` (`ZipImportArchiveReader`), `importMediaRepositoryProvider` (`LocalImportMediaRepository`), `archiveImportServiceProvider`, `incomingArchivePathsProvider` (очередь, питаемая приёмником общего доступа Android).

**[`lib/features/export_import/application/report_json.dart`](lib/features/export_import/application/report_json.dart)** — превращает поля, рутины, следы и временные ряды в версионированный манифест вывоза.

last modified: 2026-12-02 17:15.

`ReportJson` — созидает тело манифеста вывоза: `buildFields`, `buildSeries`, `buildRoutine` (блоки, следы с файлами, связи полей) из живых слоёв.
=======
`importArchiveReaderProvider` (`ZipImportArchiveReader`),
`importMediaRepositoryProvider` (`LocalImportMediaRepository`),
`archiveImportServiceProvider`, `incomingArchivePathsProvider` (очередь,
питаемая целью общего доступа Android).

**[`lib/features/export_import/application/report_json.dart`](lib/features/export_import/application/report_json.dart)** — превращает поля, рутины, следы и временные ряды в версионный манифест вывоза.

last modified: 2026-12-02 17:15.

`ReportJson` — слагает тело манифеста вывоза: `buildFields`, `buildSeries`,
`buildRoutine` (блоки, следы с файлами, связи с полями) из живых слоёв.
>>>>>>> ui_wrx

#### `data/`

**[`lib/features/export_import/data/local_import_media_repository.dart`](lib/features/export_import/data/local_import_media_repository.dart)** — сохраняет извлечённое при ввозе медиа в управляемое приложением местное хранилище.

last modified: 2026-12-02 17:15.

<<<<<<< HEAD
`LocalImportMediaRepository` — пишет ввезённое медиа в каталог медиа с безопасными от столкновений именами; `delete` для отката.

**[`lib/features/export_import/data/zip_import_archive_reader.dart`](lib/features/export_import/data/zip_import_archive_reader.dart)** — читает записи ZIP и являет их чрез порт чтения архива.
=======
`LocalImportMediaRepository` — пишет ввозимое медиа под каталог медиа с
именами, защищёнными от столкновений; `delete` для отката.

**[`lib/features/export_import/data/zip_import_archive_reader.dart`](lib/features/export_import/data/zip_import_archive_reader.dart)** — читает записи ZIP и являет их чрез порт чтения архивов.
>>>>>>> ui_wrx

last modified: 2026-12-02 17:15.

`ZipImportArchiveReader` — распаковывает и возвращает все записи в памяти.

#### `domain/`

<<<<<<< HEAD
**[`lib/features/export_import/domain/import_manifest.dart`](lib/features/export_import/domain/import_manifest.dart)** — разбирает и поверяет версионированные данные манифеста рутин и временных рядов.

last modified: 2026-12-02 17:15.

Разбор вывезенного манифеста состояния в простые записи: `ImportManifest` — `parseRoutine`, `parseSeries`; `ParsedRoutine`/`ParsedBlock`, `ParsedTrace`/`ParsedItem`/`ParsedFile`, `ParsedMonth`. Поверка живёт здесь, дабы служба оставалась сосредоточена на переносе.

#### `presentation/`

**[`lib/features/export_import/presentation/dlo_report.dart`](lib/features/export_import/presentation/dlo_report.dart)** — созидает и передаёт выгрузку JSON DLO и конфликтов; вызывается из панели данных Rubka.

last modified: 2026-12-03 20:42.

`buildDloCopy(journal)` — собирает неразрешённые отказы и конфликты, сериализует чрез `DloArchive`, сохраняет в «Загрузки» для передачи.
=======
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
>>>>>>> ui_wrx

**[`lib/features/export_import/presentation/import_conflict_dialog.dart`](lib/features/export_import/presentation/import_conflict_dialog.dart)** — являет один конфликт импорта и возвращает избранное разрешение.

last modified: 2026-12-03 14:59.

<<<<<<< HEAD
`ImportConflictDialog` — являет существующее и поступающее тела записей; `ImportConflictChoice(resolution)` возвращает `keep_existing` / `choose_new` / `merge` / `dead_letter`.

**[`lib/features/export_import/presentation/report.dart`](lib/features/export_import/presentation/report.dart)** — созидает вывод архива и отчёта, представляет результаты и действия вывоза.

last modified: 2026-12-03 09:33.

`ReportBuilder` — точки входа вывоза: `build` (state ZIP), `buildFullCopy` (ZIP копии журнала), `buildSingle`/`buildSelected` (одна рутина либо выборка) → `_buildAndShare` (лист общего доступа / «Загрузки»). Тяжёлая работа идёт в изолятах (`_buildArchiveIsolate`, `_buildJournalCopyIsolate`).

**[`lib/features/export_import/presentation/incoming_archive_handler.dart`](lib/features/export_import/presentation/incoming_archive_handler.dart)** — потребляет поступающие пути архивов в корне приложения, подтверждает принятие и ведёт общий поток ввоза независимо от сворачиваемого раздела данных Rubka.

last modified: 2026-12-03 09:32.

`IncomingArchiveHandler` — виджет корневого уровня, что осушает `incomingArchivePathsProvider` (файлы, отверзнутые извне) и запускает `runArchiveImport(context, ref, paths)` — ввоз за диалогом прогресса (`ProgressDialog`/`ProgressToken` с индетерминированными фазами), после чего наращивает `bumpDataRefresh(ref)`, дабы панель данных Rubka освежила размеры и счёт конфликтов, хотя бы и была за экраном.

**[`lib/features/export_import/presentation/rubka_data.dart`](lib/features/export_import/presentation/rubka_data.dart)** — средства управления данными в Rubka: ручной ввоз и вывоз, уплотнение, выгрузка DLO и виды местного хранилища и медиа; слушает `dataRefreshTickProvider` для освежения размеров и счёта конфликтов.

last modified: 2026-12-03 15:00.

`RubkaData` — панель данных Rubka: размер базы и медиа, список медиа, действия вывоза и ввоза, уплотнение журнала (`_compress` являет ошибки), осмотр и повтор отказов проекций, разбор конфликтов импорта. Наибольший файл функции.

**[`lib/features/export_import/presentation/rubka_tab.dart`](lib/features/export_import/presentation/rubka_tab.dart)** — собирает разделы настроек и данных Rubka в корневую закладку.

last modified: 2026-12-02 17:15.

`RubkaTab` — корневая закладка, собирающая панели Rubka (управление, данные, внешний вид, столбцы, разрешения) за `ScreenHeader`.
=======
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
>>>>>>> ui_wrx

### `features/fields/`

#### `application/`

**[`lib/features/fields/application/field_access.dart`](lib/features/fields/application/field_access.dart)** — обращённый к потребителям интерфейс состояния и операций полей.

last modified: 2026-12-02 17:15.

<<<<<<< HEAD
Интерфейс `FieldAccess` — поверхность чтения, употребляемая иными функциями (карта узлов, ID текущего поля, ID корня).

**[`lib/features/fields/application/field_layer.dart`](lib/features/fields/application/field_layer.dart)** — загружает граф полей, применяет события журнала, ведёт текущее поле и изменения графа.

last modified: 2026-12-05 06:58.

`FieldLayer extends ChangeNotifier implements FieldAccess` — проекция журнала для узлов полей (тип `fieldNode`). `init()` регистрируется в журнале; `_applyEntry` воспроизводит create/rename/attach/detach/delete. `setActiveField` ведёт текущее обозреваемое поле; `createRootIfNeeded` сеет корень дерева; `createField`/`createNode`, `renameNode`, `attachNode`/`detachNode`, `deleteNode` (политика переподчинения), `isDescendant`. Снимок в `field_layer.json` с отложенным сохранением.

**[`lib/features/fields/application/field_repository.dart`](lib/features/fields/application/field_repository.dart)** — модель снимка и кэша полей и интерфейс сохранения.

last modified: 2026-12-02 17:15.

Порт `FieldRepository` + `FieldCache` (узлы + положение журнала).
=======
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
>>>>>>> ui_wrx

**[`lib/features/fields/application/providers.dart`](lib/features/fields/application/providers.dart)** — провайдеры сохранения полей и слоя полей.

last modified: 2026-12-02 17:15.

`fieldRepositoryProvider` (`JsonFieldRepository`), `fieldLayerProvider`.

#### `data/`

<<<<<<< HEAD
**[`lib/features/fields/data/json_field_repository.dart`](lib/features/fields/data/json_field_repository.dart)** — читает и пишет местный снимок полей JSON.

last modified: 2026-12-02 17:15.

`JsonFieldRepository` — атомарная загрузка и сохранение `field_layer.json` с положением журнала; повреждённый файл → пустой кэш и запись в лог.

#### `domain/`

**[`lib/features/fields/domain/field_node.dart`](lib/features/fields/domain/field_node.dart)** — модель узла поля, включая ID родителей и потомков.

last modified: 2026-12-02 17:18.

`FieldNode` — один узел дерева полей: id, имя, ID родителей (несколько родителей), `createdAt`, `sourceKey`; круговой оборот JSON.

**[`lib/features/fields/domain/field_tree.dart`](lib/features/fields/domain/field_tree.dart)** — операции связей DAG и поверки циклов и согласованности.

last modified: 2026-12-02 17:18.

`FieldTree` — чистые статические правила дерева над `Map<int, FieldNode>`: `canAttach` (поверка цикла), `attach`, `detach`, `remove`, `isDescendant`.
=======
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
>>>>>>> ui_wrx

### `features/routines/`

#### `application/`

<<<<<<< HEAD
**[`lib/features/routines/application/notification_manager.dart`](lib/features/routines/application/notification_manager.dart)** — согласует и расписывает напоминания и оповещения о просрочке рутин.

last modified: 2026-12-02 17:18.

Держит текущие оповещения в ладу с живым состоянием: на каждом тике тикера обновляет оповещение смены (`_updateShift`) и текущей рутины (`_updateRoutine`) со временем и действием «Стоп»; дедуплицирует по подписи; `dispose()` отменяет оба.
=======
**[`lib/features/routines/application/notification_manager.dart`](lib/features/routines/application/notification_manager.dart)** — согласует и расписывает напоминания и просроченные оповещения рутин.

last modified: 2026-12-02 17:18.

держит текущие оповещения в ладу с живым состоянием: на каждом тике тикера
обновляет оповещение смены (`_updateShift`) и текущей рутины
(`_updateRoutine`) с прошедшим временем и действием остановки; дедуплицирует
по подписи; `dispose()` отменяет оба.
>>>>>>> ui_wrx

**[`lib/features/routines/application/providers.dart`](lib/features/routines/application/providers.dart)** — провайдеры сохранения рутин и слоя рутин.

last modified: 2026-12-02 17:15.

<<<<<<< HEAD
`routineRepositoryProvider` (`JsonRoutineRepository`), `routineLayerProvider` — созидает `RoutineLayer` с обратными вызовами зависимостей полей и следов, разрешёнными из провайдеров иных функций.
=======
`routineRepositoryProvider` (`JsonRoutineRepository`), `routineLayerProvider` —
созидает `RoutineLayer` с обратными вызовами зависимостей полей и следов,
разрешёнными из провайдеров иных функций.
>>>>>>> ui_wrx

**[`lib/features/routines/application/routine_access.dart`](lib/features/routines/application/routine_access.dart)** — обращённый к потребителям интерфейс состояния и операций рутин.

last modified: 2026-12-03 20:42.

<<<<<<< HEAD
Интерфейс `RoutineAccess` (наследует `Listenable`) — договор чтения и записи, каковой зовут иные функции: `findRoutine`, `findRoutineBySourceKey`, `createRoutine`, `duplicateRoutine`, `writeSnapshot`, `renameRoutine`, `deleteRoutine`, `setFlags`, `setSchedule`, `setNotice`/`clearNotice`, `attachToField`/`detachFromField`, `setCompleted`, `setBlockTime`, `toggleBlock`, `pauseBlock`. Всякий мутатор приемлет `JournalLayer` и дописывает свою запись журнала.

**[`lib/features/routines/application/routine_commands.dart`](lib/features/routines/application/routine_commands.dart)** — согласует команды таймеров и их побочные действия в журнале и операционном слое.

last modified: 2026-12-02 17:18.

`RoutineCommands` (`routineCommandsProvider`) — сквозные пользовательские команды: `toggleBlockWithShift` (взаимоисключение смены и таймеров рутин по настройкам), `toggleShift`.

**[`lib/features/routines/application/routine_dependencies.dart`](lib/features/routines/application/routine_dependencies.dart)** — типизированные обратные вызовы и порты для контекста поля, меток поля и копирования следов.

last modified: 2026-12-03 20:42.

Типизированные обратные вызовы, связывающие RoutineLayer с иными функциями без ввоза функции в функцию: `RoutineFieldContext(Reader)` (текущее поле и корень), `RoutineFieldNameReader`, `RoutineTraceCopier` (копирование слотов следов при дублировании рутины).

**[`lib/features/routines/application/routine_layer.dart`](lib/features/routines/application/routine_layer.dart)** — проекция рутин, применение событий журнала, операции рутин и индексы списка.

last modified: 2026-12-03 20:42.

`RoutineLayer extends ChangeNotifier implements RoutineAccess` — проекция журнала для рутин (тип `routine`). Регистрируется чрез `JournalLayer.init`; `_applyEntry` воспроизводит тела create/rename/flags/schedule/block/field-attach. Ведёт индексы (`_rebuildIndices`, индекс по родителям полей) и `migrateFieldParents`. Сохранение снимка в `routine_layer.json` (отложенная `_scheduleSave`/`saveNow`). Абстракция `OverdueScheduler` (`refresh`/`cancel`) зовётся при изменениях расписания; `duplicateRoutine` копирует следы чрез внедрённого копировщика. Повреждённые применённые записи бросают исключение → мёртвое письмо слоя журнала.

**[`lib/features/routines/application/routine_repository.dart`](lib/features/routines/application/routine_repository.dart)** — модель снимка и кэша рутин и интерфейс сохранения.

last modified: 2026-12-02 17:15.

Порт `RoutineRepository` + `RoutineCache` (рутины + положение журнала).

#### `data/`

**[`lib/features/routines/data/json_routine_repository.dart`](lib/features/routines/data/json_routine_repository.dart)** — читает и пишет местный снимок рутин JSON.

last modified: 2026-12-02 17:15.

`JsonRoutineRepository` — загружает и сохраняет `routine_layer.json` чрез атомарную запись; запечатлевает то положение журнала, коему снимок соответствует; повреждённый файл → пустой кэш с записью в лог (`_invalidCache`, `_logMalformedRoutine`).
=======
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
>>>>>>> ui_wrx

#### `domain/`

**[`lib/features/routines/domain/routine.dart`](lib/features/routines/domain/routine.dart)** — модели рутины и блока таймера, переходы таймера, расписание и правила завершения.

last modified: 2026-12-02 17:18.

<<<<<<< HEAD
Чистая доменная модель (без ввоза Flutter). `RoutineBlock` — одна фаза таймера (`prep`/`transit`/`work`/`idle`/`closeout`, список `kinds`): накопленные секунды, необязательный `startedAt`, отметка `timeEdited`; `secondsNowAt`, `start`, `pause`, `setEditedTime` (ноль очищает отметку). `Routine` — id, имя, `createdAt`, блоки, срок `scheduledAt`, настройки предуведомления (`noticeBeforeSec`+`noticeSet`), `flags`, `completed`, `sourceKey` (переносимая идентичность для вывоза), `fieldParents`, `lastBlockKind`; правила: `blockOf`, `startBlockAt`, `pauseBlockAt`, `pauseRunningBlocksAt`, `completeAt`, `reopenAt`, `isOverdueAt`, `noticeMoment()`. Круговой оборот JSON у обоих классов.

#### `presentation/`

**[`lib/features/routines/presentation/routines_tab.dart`](lib/features/routines/presentation/routines_tab.dart)** — устроенный по полям список рутин, средства дерева, режим «в работе» и действия создания и отверзания.

last modified: 2026-12-02 17:20.

`RoutinesTab` — главная закладка: созидает `_RoutineListModel`/`_RoutineListSection`, группируя рутины по происхождению полей, отбирает текущие рутины, упорядочивает по недавнему действию; `_FieldPlate` являет пульт навигации по полям. Наибольший файл представления функции.

**[`lib/features/routines/presentation/routine_block_view.dart`](lib/features/routines/presentation/routine_block_view.dart)** — представление одного блока рутины, его таймера, вводов следов и средств управления.

last modified: 2026-12-02 17:18.

`RoutineBlockView` — одна строка блока таймера: живой текст таймера, средство пуска и паузы, правимое время, отметка правки.

**[`lib/features/routines/presentation/routine_card.dart`](lib/features/routines/presentation/routine_card.dart)** — экран подробностей рутины: имя, связи полей, блоки, расписание, сводка и действия.

last modified: 2026-12-02 17:15.

`RoutineCard` — экран подробностей рутины: правка имени, пульт флагов, средства выбора срока и предуведомления, виды блоков, раздел следов, действия удаления и дублирования. Выдвигается `AppActions.openRoutine`.

**[`lib/features/routines/presentation/routine_flags.dart`](lib/features/routines/presentation/routine_flags.dart)** — интерфейс показа и изменения флагов рутины.

last modified: 2026-12-02 17:18.

`buildFlagSubs()` — созидает подчинённые средства пульта для флагов рутины (срочно/аварийно/важно…).

**[`lib/features/routines/presentation/routine_plate.dart`](lib/features/routines/presentation/routine_plate.dart)** — компактная строка или плашка рутины, употребляемая в списках и видах выбора.

last modified: 2026-12-02 21:35.

`RoutinePlate` — компактная плитка рутины для списка (имя, текущий блок, быстрый пуск и останов). Чипы-указатели (`_chip`: значок и счёт) — один для непустых следов, чей значок и цвет отражают состояние чек-листа, и по одному на каждый вид медиа, отверзающий `MediaViewer` на последнем файле своего вида.

**[`lib/features/routines/presentation/timer_text.dart`](lib/features/routines/presentation/timer_text.dart)** — форматирует и являет значение таймера в интерфейсе рутин.

last modified: 2026-12-02 17:15.

`TimerText` — самовращающаяся метка таймера (ччммсс), ведомая AppTicker.
=======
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
>>>>>>> ui_wrx

### `features/settings/`

#### `application/`

**[`lib/features/settings/application/operational_access.dart`](lib/features/settings/application/operational_access.dart)** — интерфейс настроек, состояния смены и операционных предпочтений.

last modified: 2026-12-02 17:15.

<<<<<<< HEAD
Интерфейс `OperationalAccess` — что нужно иным функциям: `nextMediaIndex`, `nextExportIndex`, `applySeriesMonth`, `setLastExportId`, `setLastRereadId`.

**[`lib/features/settings/application/operational_layer.dart`](lib/features/settings/application/operational_layer.dart)** — операционные настройки и состояние, включая предпочтения темы и интерфейса и поведение таймера смены.

last modified: 2026-12-03 20:42.

`OperationalLayer extends ChangeNotifier implements OperationalAccess` — центральное хранилище настроек и операционного состояния (`operational_layer.json`). Составляет `BortTime`, `FieldShiftState` для каждого поля, `TimeSeries`, `DraftsStore`, `InstallStore`, `ThemeStore`. Являет геттеры палитры (`bg`, `fg`, `mid`, сигналы), язык, масштаб, признак левши, ночную и автотему, подписи кнопок и настройки смены. Опирающиеся на журнал части: `attachJournal` + `_applySeriesEntry` воспроизводят записи серий по месяцам (`JournalType.actor/bort`); `tickBort()` на тик тикера; пуск и останов смены (`stopShift`, запись границ дня `_recordShiftDay`/`_recordBortDay`); `pulseBort`. Не полная проекция — большинство настроек живёт вне журнала. Раскладка первого запуска: `firstRunDone` (сохраняется), `wasFirstLaunch` (переходное), и `_applyFirstLaunchLayout()` — зовётся из `init()` и `resetCache()` — развёртывают разделы управления и интерфейса единожды за установку; сброс кэша возвращает раскладку первого запуска.
=======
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
>>>>>>> ui_wrx

**[`lib/features/settings/application/providers.dart`](lib/features/settings/application/providers.dart)** — провайдер операционного слоя.

last modified: 2026-12-02 17:15.

`operationalLayerProvider`.

#### `data/`

**[`lib/features/settings/data/bort_file.dart`](lib/features/settings/data/bort_file.dart)** — сохраняет операционные настройки и сопряжённое состояние Bort в JSON.

last modified: 2026-12-02 17:15.

<<<<<<< HEAD
`BortFile` — атомарная загрузка и сохранение JSON операционных настроек с отложенным таймером записи.
=======
`BortFile` — атомарная загрузка и сохранение JSON операционных настроек с
отложенным таймером сохранения.
>>>>>>> ui_wrx

**[`lib/features/settings/data/drafts_store.dart`](lib/features/settings/data/drafts_store.dart)** — сохраняет незавершённые текстовые черновики отдельно от записей журнала.

last modified: 2026-12-02 17:15.

<<<<<<< HEAD
`DraftsStore` — незавершённые черновики текста с ключом объект/слот и отметки отправки; хранится отдельно от опирающихся на журнал следов.

**[`lib/features/settings/data/install_store.dart`](lib/features/settings/data/install_store.dart)** — хранит идентичность установки и сведения первого запуска, употребляемые исходными ключами архивов.

last modified: 2026-12-02 17:15.

`InstallStore` — идентичность устройства (`deviceId` чрез device_info_plus, `firstRunUnixSec`) и монотонные счётчики (`nextMediaIndex`, `nextExportIndex`), употребляемые вывозом и наименованием приложений.

**[`lib/features/settings/data/json_time_series_repository.dart`](lib/features/settings/data/json_time_series_repository.dart)** — адаптер сохранения JSON для итогов временных рядов.

last modified: 2026-12-02 17:15.

`JsonTimeSeriesRepository` — атомарное сохранение JSON документа серий.
=======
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
>>>>>>> ui_wrx

**[`lib/features/settings/data/theme_store.dart`](lib/features/settings/data/theme_store.dart)** — загружает и хранит предпочтения темы.

last modified: 2026-12-02 17:15.

<<<<<<< HEAD
`ThemeStore` — разрешает палитры (умолчание/своё, день/ночь), переселяет старые цветовые ключи, `colorToHex`. Питает геттеры палитры `OperationalLayer`.

#### `domain/`

**[`lib/features/settings/domain/bort_time.dart`](lib/features/settings/domain/bort_time.dart)** — операционные границы времени и вычисления дня.

last modified: 2026-12-02 17:15.

`BortTime` — непрерывные часы «борт» (на дежурстве): `pulse()` метит деятельность, `tick()` накапливает активную секунду, `stopNow()`, `checkDayBoundary()` закрывает день, `dayStartBefore(now)` вспомогательное средство для полуночи; состояние JSON, `reset()`.
=======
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
>>>>>>> ui_wrx

**[`lib/features/settings/domain/field_shift_state.dart`](lib/features/settings/domain/field_shift_state.dart)** — состояние смены, сопряжённое с полем.

last modified: 2026-12-02 17:15.

<<<<<<< HEAD
`FieldShiftState` — состояние смены для одного поля: вкл/выкл, время пуска, накопленные секунды, отметка правки; круговой оборот JSON.

**[`lib/features/settings/domain/shift_accounting.dart`](lib/features/settings/domain/shift_accounting.dart)** — чистые вычисления прошедших секунд смены и суточных итогов.

last modified: 2026-12-02 17:15.

Чистая арифметика смены: `ShiftDailyTotal(dayStart, seconds)`; `ShiftAccounting` — живое значение `secondsAt()`, `closeDay()` разделяет текущую смену на границе дня с предохранительною `_capDay`.

**[`lib/features/settings/domain/time_series.dart`](lib/features/settings/domain/time_series.dart)** — модель временных рядов и месячных итогов и операции свёртки.

last modified: 2026-12-02 17:15.

`TimeSeries` — история месячных итогов по полям (секунды борт и смены за день): `addDay`, `daysFor`, `lastMonth`, `pruneBefore`, отложенное сохранение; `MonthTotals`.

**[`lib/features/settings/domain/time_series_repository.dart`](lib/features/settings/domain/time_series_repository.dart)** — интерфейс сохранения временных рядов.

last modified: 2026-12-02 17:15.

Порт `TimeSeriesRepository` — загрузка и сохранение документа серий.

#### `presentation/`

**[`lib/features/settings/presentation/action_dialog.dart`](lib/features/settings/presentation/action_dialog.dart)** — являет и правит действия временной истории и серий.

last modified: 2026-12-02 17:15.

`showTimeHistory()` — диалог истории учёта времени: помесячные сетки дней из `TimeSeries` (`_SeriesUi`), живые значения смены и борта.

**[`lib/features/settings/presentation/rubka_appearance.dart`](lib/features/settings/presentation/rubka_appearance.dart)** — средства управления темой и масштабом.

last modified: 2026-12-02 17:18.

`RubkaAppearance` — панель внешнего вида: выбор темы, свои цвета, ползунок масштаба, переключатели ночи и авто, выбор языка.

**[`lib/features/settings/presentation/rubka_columns.dart`](lib/features/settings/presentation/rubka_columns.dart)** — общие средства раскладки разделов и столбцов Rubka.

last modified: 2026-12-02 17:15.

`RubkaColumns` / `RubkaSectionDivider` — двухколоночная основа раскладки панелей Rubka.

**[`lib/features/settings/presentation/rubka_control.dart`](lib/features/settings/presentation/rubka_control.dart)** — средства управления таймером, сменою и иным операционным поведением.

last modified: 2026-12-02 17:18.

`RubkaControl` — главная панель управления: строка смены, действия журнала, ссылки на иные панели Rubka.
=======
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
>>>>>>> ui_wrx

**[`lib/features/settings/presentation/rubka_interface.dart`](lib/features/settings/presentation/rubka_interface.dart)** — язык и предпочтения интерфейса и раскладки.

last modified: 2026-12-02 20:49.

<<<<<<< HEAD
`RubkaInterface` — `ConsumerWidget`, являющий раздел интерфейса Rubka; всякий выбор пишется обратно чрез обратный вызов `onSet(key, value)`. Содержит выбор языка (`ru`, `en`), отметки слотов по умолчанию (`prep`, `transit`, `work`, `idle`, `closeout`), выбор силы тактильной отдачи и по строке на всякую настройку интерфейса, объявленную `OperationalLayer.settingTypes` (текстовое поле для значений `string`, выбор для прочих). Строки употребляют `RubkaColumns`, `HelpLabel`, `Pult` и `PultTick` и следуют левосторонней раскладке.
=======
`RubkaInterface` — `ConsumerWidget`, являющий раздел интерфейса Rubka; каждый
выбор пишется обратно чрез обратный вызов `onSet(key, value)`. содержит
выбор языка (`ru`, `en`), тики слотов по умолчанию (`prep`, `transit`,
`work`, `idle`, `closeout`), выбор силы гаптики и по строке на каждую
настройку интерфейса, объявленную `OperationalLayer.settingTypes` (текстовое
поле для значений `string`, выбор для прочих). строки употребляют
`RubkaColumns`, `HelpLabel`, `Pult` и `PultTick` и следуют леворучной
раскладке.
>>>>>>> ui_wrx

**[`lib/features/settings/presentation/rubka_permissions.dart`](lib/features/settings/presentation/rubka_permissions.dart)** — состояние разрешений и средства управления ими.

last modified: 2026-12-02 17:15.

<<<<<<< HEAD
`RubkaPermissions` — состояние разрешений платформы и запрос (оповещения, местоположение), строки `_PermEntry`.

**[`lib/features/settings/presentation/shift_row.dart`](lib/features/settings/presentation/shift_row.dart)** — строка таймера смены и средства пуска, останова и времени.

last modified: 2026-12-02 17:15.

`ShiftRow` — живая строка таймера смены со средствами пуска, останова и ручной правки.
=======
`RubkaPermissions` — состояние разрешений платформы и запрос (оповещения,
местоположение), строки `_PermEntry`.

**[`lib/features/settings/presentation/shift_row.dart`](lib/features/settings/presentation/shift_row.dart)** — строка сменного таймера и её управление пуском, остановкой и временем.

last modified: 2026-12-02 17:15.

`ShiftRow` — живая строка сменного таймера с управлением пуском и остановкой
и ручной правкой.
>>>>>>> ui_wrx

### `features/traces/`

#### `application/`

**[`lib/features/traces/application/providers.dart`](lib/features/traces/application/providers.dart)** — провайдеры состояния и сохранения следов и доступа к геолокации.

last modified: 2026-12-02 17:15.

`traceLayerProvider`, `traceRepositoryProvider` (`JsonTraceRepository`), `geoRepositoryProvider` (`GeolocatorGeoRepository`).

**[`lib/features/traces/application/trace_access.dart`](lib/features/traces/application/trace_access.dart)** — обращённый к потребителям интерфейс состояния и операций следов.

last modified: 2026-12-03 20:42.

<<<<<<< HEAD
Интерфейс `TraceAccess` — договор создания и правки: `createText`, `createChecklist`, `updateItems`, `attachFile` (всякий дописывает запись журнала).

**[`lib/features/traces/application/trace_layer.dart`](lib/features/traces/application/trace_layer.dart)** — проекция следов, обновления журнала, правки следов и пунктов, связи объектов и полей.

last modified: 2026-12-05 21:00.

`TraceLayer extends ChangeNotifier implements TraceAccess` — проекция журнала для следов (тип `trace`). `_applyEntry` воспроизводит create/attach_file/update_items и трактует неведомые действия как no-op (прямая совместимость), а не бросает мёртвое письмо. Индексы: по объекту (`attachedTo`), по полю (`attachedToField`, `traceCountForField`), по слоту (`findFirstBySlot`, `findFirstByKindSlot`), имена медиа (`attachedMediaNames`). Мутаторы: `createText`, `createChecklist`, `updateText`, `updateItems`, `attachFile` (медиафайл сохраняется чрез хранилище, отображение регистрируется в журнале), `removeFile`, `copyForParent` (употребляется при дублировании рутины). Снимок `trace_layer.json`; само содержимое медиа живёт файлами, но не в телах журнала.

**[`lib/features/traces/application/trace_repository.dart`](lib/features/traces/application/trace_repository.dart)** — модель снимка и кэша следов и интерфейс сохранения.

last modified: 2026-12-02 17:15.

Порт `TraceRepository` + `TraceCache` (следы + положение журнала).

#### `data/`

**[`lib/features/traces/data/geo_repository.dart`](lib/features/traces/data/geo_repository.dart)** — интерфейс доступа к геолокации и осуществление поверх платформы.

last modified: 2026-12-02 17:15.

Порт `GeoRepository` — `watchPosition()`, `currentPosition()`, `searchAddress()`. `GeolocatorGeoRepository` — поверх geolocator, лениво просит разрешение, разбирает результаты placemark в `GeoAddress`.

**[`lib/features/traces/data/json_trace_repository.dart`](lib/features/traces/data/json_trace_repository.dart)** — читает и пишет местный снимок следов JSON.

last modified: 2026-12-02 17:15.

`JsonTraceRepository` — атомарная загрузка и сохранение `trace_layer.json` с положением журнала; повреждённый файл → пустой кэш и запись в лог.
=======
интерфейс `TraceAccess` — договор созидания и правки: `createText`,
`createChecklist`, `updateItems`, `attachFile` (каждый дописывает запись
журнала).

**[`lib/features/traces/application/trace_layer.dart`](lib/features/traces/application/trace_layer.dart)** — проекция следов, обновления журнала, правка следов и пунктов и связи с объектами и полями.

last modified: 2026-12-05 21:00.

`TraceLayer extends ChangeNotifier implements TraceAccess` — проекция журнала
для следов (тип `trace`). `_applyEntry` воспроизводит
create/attach_file/update_items; неведомые действия трактуются как no-op
(прямая совместимость, сообразно `ARCHITECTURE.md`). индексы: по объекту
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
>>>>>>> ui_wrx

#### `domain/`

**[`lib/features/traces/domain/geo_location.dart`](lib/features/traces/domain/geo_location.dart)** — модели значений координат и адреса.

last modified: 2026-12-02 17:18.

<<<<<<< HEAD
`GeoCoordinates` (широта/долгота), `GeoAddress` (отображаемое имя и координаты).

**[`lib/features/traces/domain/trace.dart`](lib/features/traces/domain/trace.dart)** — модели следа, пункта чек-листа и метаданных медиа и идентификаторы видов.

last modified: 2026-12-02 17:15.

Модели следов. `TraceKind` — `text`/`checklist`. `MediaKind` — `audio`, `photo`, `video`, `geo`, `file` (`all`). `Trace` — id, kind, `slot` (именованная точка приложения к объекту, например блок рутины), текст, `items` (строки чек-листа), `parents`/`children` (связи объектов), `files` (записи медиа), `fieldParents`, надгробие `deleted`. `TraceItem` — строка чек-листа с отметкой сделанного и собственными связями родителя и потомков. `TraceFile` — один сохранённый файл медиа (путь, вид медиа, необязательные координаты и адрес). Круговой оборот JSON у всех.

#### `presentation/`

**[`lib/features/traces/presentation/trace_field.dart`](lib/features/traces/presentation/trace_field.dart)** — область ввода текста, чек-листа и медиа и действия, встроенные в виды рутин.

last modified: 2026-12-03 20:42.

`TraceField` — раздел следов, приложенный к рутине или карточке: перечисляет следы по слоту, отверзает редакторы чек-листа, медиа и текста. `TraceFieldActionsController` + `TraceFieldActions` — пульт для добавления следов (снимок, видео, звук, гео, файл, текст, чек-лист).

**[`lib/features/traces/presentation/trace_media_row.dart`](lib/features/traces/presentation/trace_media_row.dart)** — встроенный показ и отверзание приложений следа.
=======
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
>>>>>>> ui_wrx

last modified: 2026-12-02 17:18.

`TraceMediaRow` — горизонтальная полоса миниатюр медиа следа.

##### `presentation/screens/`

**[`lib/features/traces/presentation/screens/checklist_screen.dart`](lib/features/traces/presentation/screens/checklist_screen.dart)** — экран правки чек-листа.

last modified: 2026-12-02 17:15.

<<<<<<< HEAD
`ChecklistScreen` — полноэкранный редактор чек-листа: добавление, правка, переключение и удаление пунктов, вложенные связи пунктов, сохранение чрез `updateItems`.
=======
`ChecklistScreen` — полноэкранный редактор чек-листа: добавление, правка,
переключение и удаление пунктов, вложенные отношения пунктов, сохраняется
чрез `updateItems`.
>>>>>>> ui_wrx

**[`lib/features/traces/presentation/screens/geo_picker.dart`](lib/features/traces/presentation/screens/geo_picker.dart)** — выбор места на карте и созидание геоприложения.

last modified: 2026-12-02 17:18.

<<<<<<< HEAD
`showGeoPicker()` — картографический экран геоследов: живое положение чрез `GeoRepository`, источники плиток (`_TileSource`, переключаемые), панорамирование и масштабирование карты (`GeoMapPreview`), поиск адреса, сохранение файла медиа `geo`.

**[`lib/features/traces/presentation/screens/media_viewer.dart`](lib/features/traces/presentation/screens/media_viewer.dart)** — показ или проигрывание медиа следа.

last modified: 2026-12-02 17:18.

`MediaViewer` — полноэкранный просмотрщик медиа следа (снимок, видео, звук, гео) с переходом по файлам следа.

**[`lib/features/traces/presentation/screens/windows_camera_capture.dart`](lib/features/traces/presentation/screens/windows_camera_capture.dart)** — свойственный Windows интерфейс и адаптер съёмки.

last modified: 2026-12-02 17:18.

`captureWindowsCamera()` — диалог съёмки только для Windows (источник кадров win32) с возвратом `XFile`; запасной путь для съёмки снимка и видео там, где мобильные средства выбора отсутствуют.

##### `presentation/services/`

**[`lib/features/traces/presentation/services/audio_dialog.dart`](lib/features/traces/presentation/services/audio_dialog.dart)** — средства записи звука, употребляемые средством выбора медиа.

last modified: 2026-12-02 17:18.

`showAudioDialog()` — запись звука (плагин record) с индикатором уровня, после чего приложение идёт как файл следа `audio`.

**[`lib/features/traces/presentation/services/media_picker.dart`](lib/features/traces/presentation/services/media_picker.dart)** — являет выбор медиа и прилагает избранное или снятое к следу.

last modified: 2026-12-02 17:15.

`showMediaPicker()` — единая точка выбора и приложения: циклы снимка и видео (множественный выбор), выбор файла, направление к камере; всякий избранный файл идёт чрез `TraceAccess.attachFile`.
=======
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
>>>>>>> ui_wrx

## `shared/`

### `shared/application/`

<<<<<<< HEAD
**[`lib/shared/application/app_actions.dart`](lib/shared/application/app_actions.dart)** — общеприкладные действия, доступные экранам: отверзание и вывоз рутины, освежение состояния.

last modified: 2026-12-02 17:15.

`AppActions` — связка прикладных обратных вызовов, изданных `main.dart`: `refresh`, `reloadI18n`, `openRoutine`, `exportRoutine`, `afterJournalReset`. `appActionsProvider` — нулевой `StateProvider`, к коему виджеты взывают.

**[`lib/shared/application/downloads.dart`](lib/shared/application/downloads.dart)** — сохраняет порождённые файлы и тексты в место загрузок платформы.

last modified: 2026-12-02 17:18.

Сохраняет изделия вывоза в каталог `Downloads/polyrutina`: `saveFileToDownloads(File)`, `saveTextToDownloads(name, text)`, оба возвращают `SavedDownload(name, location)`; `_availableTarget` избирает не сталкивающееся имя.

**[`lib/shared/application/format.dart`](lib/shared/application/format.dart)** — общие типы и вспомогательные средства форматирования, употребляемые представлением.

last modified: 2026-12-02 17:18.

Локализованные форматировщики, приемлющие функцию `Translate`: `fmtDate`, `fmtDateFull`, `fmtTime`, `fmtEditable`/`parseEditable` (правимый текст даты и времени), `fmtNoticeTime`/`parseNoticeTime` (время предуведомления), `weekdayKey`.

**[`lib/shared/application/haptics.dart`](lib/shared/application/haptics.dart)** — запускает настроенную силу тактильной отдачи чрез платформенные API Flutter.

last modified: 2026-12-02 19:24.

`triggerHapticFeedback(intensity)` — сопоставляет уровень силы приложения платформенной тактильной отдаче.

**[`lib/shared/application/navigation_provider.dart`](lib/shared/application/navigation_provider.dart)** — держит избранную корневую закладку.

last modified: 2026-12-02 17:18.

`selectedTabProvider` / `SelectedTabController` — нынешний индекс корневой закладки.

**[`lib/shared/application/provider_read.dart`](lib/shared/application/provider_read.dart)** — малое вспомогательное средство для чтения провайдеров из контекста сборки.

last modified: 2026-12-02 17:15.

`readProvider(context, provider)` — однократное чтение Riverpod из `BuildContext` для простых обратных вызовов.

### `shared/presentation/`

**[`lib/shared/presentation/app_layout.dart`](lib/shared/presentation/app_layout.dart)** — общие ограничения раскладки и размеры экрана приложения.

last modified: 2026-12-02 17:15.

`appScreenMaxWidth(side)` — ограничивает ширину корневого содержимого на широких экранах.

**[`lib/shared/presentation/bort_metrics.dart`](lib/shared/presentation/bort_metrics.dart)** — масштабированные меры интерфейса, роли текста и размеры начертаний, выведенные из настроек Bort.

last modified: 2026-12-02 18:11.

Система масштаба. Перечисление `BortTextRole` (множитель шрифта для роли) и `BortMetrics`: `calculateSide()` выводит сторону базового квадрата из платформы и масштаба приложения; `fontSizeForSide()`, `textScaleForSide()`, `unit(factor)`; `normalizeTextTheme()` переписывает текстовую тему Material к одному размеру шрифта.
=======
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
>>>>>>> ui_wrx

**[`lib/shared/presentation/control_row.dart`](lib/shared/presentation/control_row.dart)** — обёртка раскладки для рядов пультовых средств управления.

last modified: 2026-12-02 17:15.

<<<<<<< HEAD
`ControlRow` — горизонтальный ряд круглых средств пульта с увеличением; `ControlRow.reserve()` вычисляет место, что средство занимает у края экрана (употребляется для отступа заголовков).

**[`lib/shared/presentation/frame.dart`](lib/shared/presentation/frame.dart)** — общие определения рамки и начертания.

last modified: 2026-12-02 17:15.

`FrameStyle(color, width)` — общий начертанный стиль рамки, разрешаемый из нынешней палитры.

**[`lib/shared/presentation/help_label.dart`](lib/shared/presentation/help_label.dart)** — представление метки помощи и сведений.

last modified: 2026-12-02 17:18.

`HelpLabel` — встроенная метка, отверзающая диалог-справку.

**[`lib/shared/presentation/stub_tab.dart`](lib/shared/presentation/stub_tab.dart)** — замещающий виджет закладки для незавершённых и неупотребляемых поверхностей.

last modified: 2026-12-02 17:18.

`StubTab` — замещающий экран для неосуществлённой закладки.

#### `shared/presentation/pults/`

**[`lib/shared/presentation/pults/pulse.dart`](lib/shared/presentation/pults/pulse.dart)** — зрительный пульс и отклик при касании пульта.

last modified: 2026-12-02 17:18.

`Pulse` — анимированное пульсирующее кольцо, отмечающее недавно тронутое средство управления.

**[`lib/shared/presentation/pults/pult_core.dart`](lib/shared/presentation/pults/pult_core.dart)** — модель пульта, состояние и область, а также базовое средство управления и его поведение.

last modified: 2026-12-02 19:20.

Модель пульта (круглое радиальное средство управления): `PultSpec` — описание одного средства (значок, метка, касание, необязательные дочерние `subs`/`subsBuilder`/`longSubs`, состояние избранного); `PultState extends ChangeNotifier` — общее состояние раскладки (базовая сторона, подтверждающий ID средства чрез `setConfirming`); `PultScope` InheritedNotifier для явления его; `PultSheetScope` для состояния в пределах листа.

**[`lib/shared/presentation/pults/pult_sheet.dart`](lib/shared/presentation/pults/pult_sheet.dart)** — представление листа для групп действий пульта.

last modified: 2026-12-02 17:18.

`showPultSheet()` — являет набор средств `PultSpec` как плавающий лист с собственною радиальною раскладкой; бережётся от двойного отверзания.

**[`lib/shared/presentation/pults/pult_tick.dart`](lib/shared/presentation/pults/pult_tick.dart)** — компактное пультовое средство для тиков и таймеров.

last modified: 2026-12-02 17:18.

`PultTick` — компактное пультовое средство для действий пуска и останова смены и таймера.

**[`lib/shared/presentation/pults/root_pult.dart`](lib/shared/presentation/pults/root_pult.dart)** — корневой пульт навигации и модель закладки.

last modified: 2026-12-02 17:18.

`RootTabItem` (значок + ключ метки) и `RootPult` — угловая радиальная кнопка, отверзающая лист корневых закладок.

#### `shared/presentation/widgets/`

**[`lib/shared/presentation/widgets/block.dart`](lib/shared/presentation/widgets/block.dart)** — сворачиваемый раздел и блок, употребляемый экранами функций.

last modified: 2026-12-02 17:18.

`Block` — обрамлённый именованный блок содержимого, употребляемый на экранах (заголовок, отступ, с учётом палитры).

**[`lib/shared/presentation/widgets/bort_field.dart`](lib/shared/presentation/widgets/bort_field.dart)** — начертанное правимое или только читаемое текстовое поле по мерам Bort.

last modified: 2026-12-02 17:15.

`BortField` — тематическое текстовое поле с отложенною записью: `onChanged` живой обратный вызов, `onCommit` сохраняет при потере фокуса и подаче, `onSubmitted` для явной подачи; внешние изменения значения обрабатываются чрез `didUpdateWidget`.

**[`lib/shared/presentation/widgets/confirm_dialog.dart`](lib/shared/presentation/widgets/confirm_dialog.dart)** — общий помощник диалога подтверждения.

last modified: 2026-12-02 17:18.

`showConfirm()` — диалог «да/нет» с возвратом `Future<bool>`.

**[`lib/shared/presentation/widgets/dialog_frame.dart`](lib/shared/presentation/widgets/dialog_frame.dart)** — общая рамка диалога, заголовок и окно списка фиксированной величины.

last modified: 2026-12-02 17:18.

`DialogFrame` — общая оболочка диалога (заголовок, обрамлённое тело, палитра); заголовок `DialogTitle`; `FixedListViewport` для размеров нелистающегося списка внутри диалогов.

**[`lib/shared/presentation/widgets/link_text.dart`](lib/shared/presentation/widgets/link_text.dart)** — начертанный компонент текста-ссылки.

last modified: 2026-12-02 17:18.

`LinkText` — касаемый начертанный текстовый переход.

**[`lib/shared/presentation/widgets/notice_dialog.dart`](lib/shared/presentation/widgets/notice_dialog.dart)** — общий помощник информационного диалога.

last modified: 2026-12-02 18:11.

`showNotice()` — информационный диалог.

**[`lib/shared/presentation/widgets/progress_dialog.dart`](lib/shared/presentation/widgets/progress_dialog.dart)** — диалог прогресса и токен прогресса.

last modified: 2026-12-02 17:18.

`ProgressToken extends ChangeNotifier` — работник сообщает `report(0..1)` и `cancel()`; `ProgressDialog` являет его. Употребляется вывозом, ввозом и уплотнением. `setIndeterminate(bool)` переключает диалог на индикатор ожидания, покуда общий объём неведом (фазы ввоза архива, удаление всех записей).

**[`lib/shared/presentation/widgets/screen_header.dart`](lib/shared/presentation/widgets/screen_header.dart)** — многократно используемый виджет заголовка экрана.

last modified: 2026-12-02 17:18.

`ScreenHeader` — строка заголовка экрана с пультовым сгустком (включая необязательные `exitLongSubs`), оставляющая место для корневого пульта.

**[`lib/shared/presentation/widgets/wheel_picker.dart`](lib/shared/presentation/widgets/wheel_picker.dart)** — многократно используемый колесный выборщик, включая столбцы выбора длительности и даты и времени.

last modified: 2026-12-02 17:18.

Колесные выборщики: `WheelValuePicker` (общий), `WheelColumn` (значения и необязательный форматировщик), статические диалоги `WheelValuePicker.showDurationWheelPicker` и `showDateWheelPicker`, а также основа диалогов.

## `tools/`

Точки входа на Dart, назначенные единственно разработчику; с приложением не поставляются. Папка вмещает nightscribe, породителя испытательных данных; всякий довод прогона живёт в `tools/nightscribe/nightscribe_config.json`, переменные окружения не читаются. Десять файлов делятся по роли: `nightscribe.dart` (точка входа конвейера и исполнитель одного прохода), `nightscribe_smoker.dart` (смокер прогонов clean, raw и dirty), `nightscribe_config.dart` (типизированная конфигурация), `nightscribe_state.dart` (общее состояние `origin_key` и `seq` в `nightscribe_state.json`), `nightscribe_cursor.dart` (исторический курсор и машина смены), `nightscribe_actions.dart` (веса действий и адаптивные множители), `nightscribe_plan.dart` (исполнитель: одна полная генерация против живых слоёв), `nightscribe_injections.dart` (построчные внедрения отказов, мёртвых писем и конфликтов), `nightscribe_vocab.dart` (словарь «Ночного дозора», встроенный в Dart) и `nightscribe_export.dart` (вывоз ZIP состояния и копии журнала).

last modified: 2026-12-12.

## С чего начать

- Для начального устроения приложения и корневой навигации — с [`lib/main.dart`](lib/main.dart).
- Для доменного правила — с `domain/` той функции, затем по её слою и испытаниям.
- Для сохранения — по порту хранилища функции из `application/` к его осуществлению в `data/`.
- Для пути пользователя — [`UI_FLOWS.md`](UI_FLOWS.md), затем связанный экран представления.
- Для общих границ и потока журнала и данных — [`ARCHITECTURE.md`](ARCHITECTURE.md).
- Для порождения испытательного журнала вручную — запустить [`tools/nightscribe/nightscribe_smoker.dart`](tools/nightscribe/nightscribe_smoker.dart); см. его заголовок для доводов.
=======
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

ныне здесь nightscribe — породитель детерминированных испытательных данных,
заместивший pisar (тот, в свою очередь, argen). конвейер устраивает слои,
ведёт исторический курсор сквозь них, внедряет отказы и конфликты импорта,
уплотняет, вывозит и поверяет, что вывезенный ZIP ввозится чисто в свежую
базу; дымовая оснастка прогоняет три пасса — clean, raw и dirty.

постатейная опись каталога здесь не держится: опись файлов, вес действий и
пересмотр наполнения суть в `CHANGELOG.md`, открытые оговорки — в
`ROADMAP.md`.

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
- для порождения испытательного журнала вручную запускать дымовую оснастку
  породителя из `tools/`; параметры см. в её шапке.
>>>>>>> ui_wrx
