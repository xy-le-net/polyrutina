## polyrutina
[русская версия](#полирутина)

polyrutina,— an application for keeping a «field journal», implemented in Flutter (a cross-platform development framework) and adapted for operation in Android, Windows, Linux, macOS, iOS and web.

it serves both for collecting notes with task planning and for coordinating repeated sequences of actions called **routines**, understood as ordered sets of stages, each of which can be timed with a timer and supplied with a comment, a checklist, media files, geolocation points and attached documents.

the **intent** arose from the need to preserve details during group work in a two-century garden: for oneself in the future and for those who will come later. circumstances, unexpected details, outcomes, and also the tools and materials used there are captured, which is intended to facilitate the preparation and execution of future tasks, to help novices in learning and to protect against repetition of errors already committed. in this sense the application is akin to naturalists' field notes or engineering journals, and its value increases as data accumulate.

at the base of storage lies the **journal**,— not a set of tables for entities, but a sequence of immutable entries. such a decision is dictated by the diversity of content: timers, media, geolocation points, checklists and documents do not fit into a single relational schema without a multitude of empty columns, wherefore the body of an entry is stored in JSON (JavaScript Object Notation, a textual data interchange format), and each object handles its own rows itself. an entry carries an integer identifier, a time, a flags field, a numeric kind code and a body; selection by kind is accelerated by an index.

the journal is disposed of by the single **journal layer** (`JournalLayer`): it issues to other layers what they need, while direct access to the journal is denied to the rest. when a new layer is born, the journal layer is modified synchronously, whereby integrity is maintained; the position of reading is stored separately and reset if a layer's cache is rejected, whereafter the layer replays the journal from the beginning.

the **synchronization flag** is written upon reception from the server and is in essence a keeper's signature, of the server or of another artel member; it likewise permits the board to free space, wherefore local compaction is possible in any volume, since everything is recoverable from the artel journal. local compaction is executed by deleting what has already been replayed by all layers, followed by the return of space; the artel journal stores everything, and no option of compaction exists within it, while compaction available to the keeper preserves final states and is applied at his discretion, for instance only to entries of the past year.

**routine options** are all optional: from application launch to the start of the first timer two clicks are intended, and the routine's name may be given later. redundancy thus does not burden, being progressively disclosed.

**synchronization** presently remains at the design stage, its testing was expected by Christmas. the intent is as follows: the local number is not transmitted during transfer, the server assigns to each entry an absolute incremental number, and a new field stores the global identifier, which is likewise assigned to local entries upon synchronization for global linking; during upload entries receive temporary numbers for the coherence of transfer. device and user identifiers are transmitted at the start of a session, not in each entry. upon conflict the last by global creation time is deemed correct, and new entries do not replace former ones but update the final state of the object; the server replays the journal and stores final states for transmission.

the unconfirmed appears as a **hint** within the body of the confirmed, with a description and a reference to the global entry; the essence of the hint consists in confirmed information about the presence of unconfirmed information and constitutes a parameter of the actual information.

in artel usage two roles are conceived: the **keeper**, who is also the creator-keeper of the artel key and disposes of the masters' seals, and the **master**, acting in his name within rights assigned personally or by class. the timeout is abolished, a direct living vertical operates, and the keeper may also abolish the need for confirmation wherever he decides. the server issues personal keys to each artel member, by which he connects to the artel and the journal; an entry is signed with the artel key on the server, the same by which boards are admitted into the artel. revocation of a key halts admission, and further proceedings are left to people.

**disputed entries and signature revocation.** conflicts between entries are not systematized automatically: the keeper is notified of a discrepancy and decides the case manually, since a significant part of the circumstances is human in nature and resists formalization. signature revocation is implemented by the keeper setting a moment after which the records of the artel member are deemed invalid; the criterion is simple, verifiable and requires no complex infrastructure.

**exchange** between boards is executed in whole archives; large media files bear unique names and are transferred separately, which does not affect the integrity of the journal. when an entry cannot be read, its global identifier is placed into a separate journal, local and server, with one-way upload; only the global identifier of the entry and the identifier of the device-member are sent, and the user is notified with the possibility of viewing the contents; for this the designations СМП (стол мёртвых писем) and DLO (dead letters office) are proposed.

**reading and versioning.** the journal is read by a single reader layer: it assembles final states and distributes them to other layers by ownership, which reduces the risk of divergence among consumers. versioning requires no separate superstructure: a version label in the record envelope (a wrapper with metadata), support for old forms in the reader and point migration as needed are sufficient. evolution follows the motto «solve problems as they arise and do what can be done»: local decisions are made on the spot, without premature complication and without stalling on tasks that will be resolved later or by other means.

competition with **existing tools** (Notion, Evernote, specialized trackers) is not envisaged: the application occupies a niche oriented toward binding to place and repeated work cycles, which the aforementioned tools do not fully offer.

the architecture, data structure and user scenarios are developed by a human, which is confirmed by the commit history and the organization of the repository: the use of neural networks does not diminish the value of the result, since the author understands and controls the codebase.

at present field work is being tested on Android and Windows; export and import of routines are implemented. further steps are connected with testing server interaction and with determining scenarios of joint work, which remain at the stage of comprehending the artel approach.

## Architecture

the application is executed in Dart using Flutter. the code is organized feature-first under `lib/features`, where each feature owns the domain models, application logic, data code and presentation it needs; `core` contains cross-feature infrastructure, including the Drift (an object-relational mapping tool) journal database and localization; `shared` contains reusable helpers and interface elements.

access to Drift is isolated behind `JournalRepository`, geolocation behind `GeoRepository`. dependencies are resolved through Riverpod rather than a global object, the root widget is wrapped in `ProviderScope`. pure rules are placed in domain modules of features, wherefore architectural boundaries are verified by a test. storage is carried out locally in SQLite (an embedded database); the database is opened in a background isolate with write-ahead logging, which protects the interface from input-output delays. geolocation binding is implemented through flutter_map with OpenStreetMap tiles that do not require access keys; for media, image_picker, file_picker, record, video_player and just_audio are employed; notifications and permissions are handled by flutter_local_notifications and permission_handler; texts and defaults are moved into external files.

tests live under `test/`; `flutter analyze` and `flutter test` are run locally, and GitHub Actions runs both checks on pushes and pull requests.

---

## полирутина
[english version](#polyrutina)

polyrutina,— приложение для ведения «бортового журнала», исполненное на Flutter (фреймворк кроссплатформенной разработки) и приспособленное к работе в Android, Windows, Linux, macOS, iOS и web.

оно служит и для сбора заметок с планированием задач, и для согласования повторяемых последовательностей действий, именуемых **рутинами**, кои понимаются как упорядоченные совокупности этапов, каждый из которых может быть замерен таймером и снабжён комментарием, контрольным списком, медиафайлами, точками геолокации и прикреплёнными документами.

**замысел** возник из потребности сохранять детали при групповой работе в двухвековом саду: для себя в будущем и для тех, кто придёт позже. запечатлеваются обстоятельства, неожиданные подробности, исходы, а также инструменты и материалы, там использованные, что призвано облегчить подготовку и исполнение будущих задач, помочь новичкам в обучении и уберечь от повторения уже совершённых ошибок. в этом смысле приложение сродни полевым записям натуралистов или инженерным журналам, а ценность его возрастает по мере накопления данных.

в основании хранения лежит **журнал**,— не набор таблиц для сущностей, но последовательность неизменяемых записей. решение сие продиктовано разнотипностью содержимого: таймеры, медиа, геоточки, списки и документы не укладываются в единую реляционную схему без множества пустых столбцов, отчего тело записи хранится в JSON (JavaScript Object Notation, текстовый формат обмена данными), а каждый объект обрабатывает свои строки сам. запись несёт целочисленный идентификатор, время, поле флагов, числовой код рода и тело; выборка по роду ускорена индексом.

распоряжается журналом единственный **журнальный слой** (`JournalLayer`): он выдаёт иным слоям потребное, а прямого доступа к журналу прочие слои не имеют. при рождении нового слоя журнальный модифицируется синхронно, чем удерживается целостность; позиция просмотра хранится отдельно и сбрасывается, ежели кэш слоя отвергнут, после чего слой проигрывает журнал с начала.

**флаг синхронизации** записывается при получении от сервера и по существу является подписью хранителя, сервера ли, или иного артельщика; он же разрешает борту освобождать место, отчего локальное уплотнение возможно в любом объёме, ибо всё восстановимо из артельного журнала. локальное уплотнение исполняется удалением уже проигранного всеми слоями с последующим возвратом места; артельный журнал хранит всё, и опции уплотнения в нём не существует, а уплотнение, доступное хранителю, сохраняет конечные состояния и применяется по его усмотрению, например лишь к записям минувшего года.

**опции рутин** все необязательны: от запуска приложения до запуска первого таймера задумано два клика, а имя рутины дозволено задать позже. избыточность, таким образом, не обременяет, ибо прогрессивно раскрывается.

**синхронизация** покуда пребывает в стадии проектирования, её обкатка предполагалась к Рождеству. замысел её таков: локальный номер при передаче не передаётся, сервер присваивает каждой записи абсолютный инкрементный номер, а новое поле хранит глобальный идентификатор, он же присваивается локальным записям при синхронизации для глобального линкования; при выгрузке записи получают временные номера для связности передачи. идентификаторы устройства и пользователя передаются в начале сеанса, а не в каждой записи. при конфликте верной считается последняя по глобальному времени создания, причём новые записи не заменяют прежние, а обновляют конечное состояние объекта; сервер проигрывает журнал и хранит конечные состояния для передачи.

неподтверждённое является **хинтом** в теле подтверждённого, с описанием и ссылкой на глобальную запись; сущность хинта состоит в подтверждённой информации о наличии неподтверждённой и составляет параметр актуальной информации.

в артельном обиходе мыслятся две роли: **хранитель**, он же создатель-хранитель ключа артели, распоряжающийся печатями мастеров, и **мастер**, действующий от его имени в правах, кои персонально или классово назначены. таймаут упразднён, действует прямая живая вертикаль, а хранитель может и упразднить необходимость подтверждения там, где решит. сервер выдаёт персональные ключи каждому артельщику, коими тот соединяется с артелью и журналом; запись подписывается ключом артели на сервере, тем же, коим борты включаются в артель. отзыв ключа означает остановку приёма, дальнейшее оставляется людям.

**спорные записи и отзыв подписи.** конфликты записей не систематизируются автоматически: хранитель уведомляется о расхождении и решает случай вручную, ибо значимая часть обстоятельств имеет человеческую природу и плохо формализуется. отзыв подписи реализуется выставлением хранителем момента, после которого записи артельщика считаются невалидными; критерий прост, проверяем и не требует сложной инфраструктуры.

**обмен** между бортами исполняется цельными архивами; крупные медиафайлы имеют уникальные имена и передаются раздельно, что на целостность журнала не влияет. при невозможности прочесть запись её глобальный идентификатор кладётся в отдельный журнал, локальный и серверный, с выгрузкой в одну сторону; отправляются лишь глобальный идентификатор записи и идентификатор устройства участника, а пользователь уведомляется с возможностью просмотреть содержимое; для сего предложены обозначения СМП (стол мёртвых писем) и DLO (dead letters office).

**чтение и версионирование.** журнал читает единственный слой-читатель: он собирает конечные состояния и раздаёт их иным слоям по принадлежности, что снижает риск расхождений между потребителями. версионирование не требует отдельной надстройки: достаточно метки версии в конверте записи (обёртке с метаданными), поддержки старых форм в читателе и точечной миграции по мере необходимости. развитие следует девизу «решай проблемы по мере поступления и делай то, что делается»: локальные решения принимаются на месте, без преждевременных усложнений и без остановки на задачах, которые разрешатся позже или иными средствами.

конкуренции с **существующими инструментами** (Notion, Evernote, специализированные трекеры) не предполагается: приложение занимает нишу, ориентированную на привязку к месту и повторяемые рабочие циклы, чего означенные инструменты в полной мере не предлагают.

архитектура, структура данных и пользовательские сценарии разработаны человеком, что подтверждается историей коммитов и организацией репозитория: применение нейросетей не умаляет ценности результата, ибо автор понимает и контролирует кодовую базу.

ныне полевая работа обкатывается на Android и Windows; экспорт и импорт рутин реализованы. дальнейшие шаги связаны с обкаткой серверного взаимодействия и с определением сценариев совместной работы, кои пребывают в стадии осмысления артельного подхода.

## Архитектура

приложение исполнено на Dart с использованием Flutter. код организован по признакам в `lib/features`, где каждый признак владеет доменными моделями, прикладной логикой, кодом данных и представлением; в `core` находится общая инфраструктура, включая базу журнала на Drift (средство объектно-реляционного отображения) и локализацию; в `shared` — повторно используемые помощники и элементы интерфейса.

доступ к Drift изолирован за `JournalRepository`, геолокация за `GeoRepository`. зависимости разрешаются через Riverpod, а не через глобальный объект, корневой виджет обёрнут в `ProviderScope`. чистые правила вынесены в доменные модули признаков, отчего архитектурные границы проверяются тестом. хранение осуществляется локально в SQLite (встраиваемая база данных); база открывается в фоновом изоляте с журналом предварительной записи, что предохраняет интерфейс от задержек ввода-вывода. геолокационная привязка исполнена через flutter_map с тайлами OpenStreetMap, не требующими ключей доступа; для медиа задействованы image_picker, file_picker, record, video_player и just_audio; уведомления и разрешения обрабатываются flutter_local_notifications и permission_handler; тексты и умолчания вынесены во внешние файлы.

тесты находятся в `test/`; `flutter analyze` и `flutter test` выполняются локально, а GitHub Actions запускает обе проверки при push и создании pull request.
