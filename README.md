## polyrutina
[russian version](#полирутина)

> [!NOTE]
> the project is at an early functional stage: it is presently fit for solo work and for **manual synchronization** — carrying the journal between devices as whole archives or as separate routines, traces and the shift log; server synchronization is not yet implemented, and the artel workflow of joint work is still being designed.

polyrutina,— a «field journal» for artel work,— any joint work of a craft, from a workshop to an expedition. it keeps routines with stages and timers, traces (notes, checklists, media, geolocation points) and circumstance flags,— from urgency to breakage and shortage. implemented in Flutter (a cross-platform development framework), presently obtested on Android and Windows.

**the intent.** the application arose from the need to preserve details during group work in a two-century garden: for oneself in the future and for those who will come later. circumstances, unexpected details, outcomes, as well as the tools and materials used there are captured, which is meant to ease the preparation and execution of future tasks, to help novices in learning and to guard against repetition of errors already committed. in this sense the application is akin to naturalists' field notes and engineering journals, and its value grows as data accumulate.

**the journal.** at the base of storage lies the journal,— not a set of tables for entities, but a sequence of immutable entries. the decision is dictated by the diversity of content: timers, media, geolocation points, checklists and documents do not fit a single relational schema without a multitude of empty columns, wherefore the body of an entry is stored in JSON (JavaScript Object Notation, a textual data interchange format), and every object handles its own rows itself. an entry carries a local integer row ID and an immutable `origin_key.seq` identity, a time, a flags field, a numeric kind code and a body; the 20-digit sequence is allocated transactionally with insertion, while local IDs continue to order replay and projection cursors. selection by kind is accelerated by an index.

**the foundation and the ways of reading.** presently only two kinds exist in the foundation: **routines** and **traces** (notes, checklists, media files, geolocation points). everything else,— repertoires, tools, objects (a bush, a bed, a clearing, a pond, able to intersect and branch),— is conceived not as tables but as ways of reading the same stream: one entry is seen as an event upon a tool, as a fact in a repertoire, as the history of a place. the criterion of a natural kind is its own character of life: an object possesses place and history, a tool possesses state and wear, a material possesses remainder, a repertoire possesses vouching; should a new entity be describable merely as «an object, but…», it is not a layer but an attribute. a boundary is hereby sketched: that which changes by itself (wear, remainder) leans toward the attribute, that which is written by a hand,— toward the layer; the boundary is to be refined as the layers are worked out.

**flags.** the flags field is a bitmask of the circumstances of an entry:

- urgency (urgent),— the matter calls for a response now.
- emergency,— a threat to integrity: everything else is to be dropped.
- importance (important),— the core of a line; omission is inadmissible.
- disputability (disputable),— the method is unapproved and is to be discussed.
- complexity (complexOp),— the operation demands experience, perhaps of a senior.
- breakage (busted),— the state of a thing: the tool does not work and is not to be taken.
- shortage (empty),— the state of a stock: the remainder is at the edge, replenishment is due.
- synchronization (synced) and correction (correction),— technical marks of the journal itself.

breakage and shortage belong to things rather than to tasks: they are pinned upon tools and materials and yield instant filters of «all that is broken» and «all that is empty». circumstances of insurmountable nature (a downpour, fog, a failed delivery) are fixed as traces with flags and explain why routines remain unexecuted: not an excuse, but a fixation of reality, valuable in retrospect. no separate layer of «needs» is introduced: a need is either the state of a thing (breakage, shortage) or an open trace asking for response.

**routine options** are all optional: from application launch to the start of the first timer two clicks are intended, and the routine's name may be given later. redundancy thus does not burden, being progressively disclosed.

**the ladder of roles.** four steps are conceived in artel usage: the **pupil**, the **journeyman**, the **master** and the **keeper**. the journeyman receives the first zone of his own voice: entries falling within the circle of his vouched competencies are read with his weight, those outside it,— as a hint until vouched. the circle is widened by decisions of seniors, wherefore the widening of a competency is an act of trust, not an accumulated automaticity.

**transparency and continuity.** every repertoire possesses three classes of depth: **to operate**, **to service**, **to repair**. the logic of confirmation follows the competence: an operation matching a competence present in the author's own repertoire is self-confirmed,— the record is read with his weight at once; an operation beyond the circle demands confirmation by a senior, and until confirmed it lives as a hint. competencies of the junior level are delegated downward by bearers of the class above: one may vouch only for a class below one's own, for one vouches for what one has oneself passed through. transparency is thereby achieved not by a supervising mechanism but by the very structure of the stream: the genealogy of every competency, the delegation of every junior class and the history of every confirmation are read in the journal entries; the chain «pupil — journeyman — master — keeper» is legible in the same stream where the work itself is recorded, and continuity rests not upon certificates but upon the witness of joint work.

**repertoires.** a repertoire is a list of skills (handling a chainsaw, servicing an access control system) vouched for by a senior, the vouching proceeding from observation and joint work; a repertoire is not a certificate of skills but a senior's guarantee for another's hands. the pupil learns by himself: the system neither teaches nor arranges examinations, but merely remembers that the learning has taken place in real joint work.

**the keeper.** the keeper is the creator of the artel and the root definer of repertoires' competencies: at the beginning he is the sole source of vouching, since there is yet nobody above to vouch; as soon as bearers of higher classes appear, the chain works by itself, and the keeper sows only the roots. a repertoire without bearers remains dormant until the keeper sows it personally, or until a bearer of external experience arrives and declares its origin. the keeper is also the creator-keeper of the artel key and disposes of the masters' seals, while the master acts in his name within rights assigned personally or by class; the timeout is abolished, a direct living vertical operates, and the keeper may also abolish the need for confirmation wherever he decides. the server issues personal keys to each artel member, by which he connects to the artel and the journal; an entry is signed with the artel key on the server, the same by which boards are admitted into the artel, and the author's key of the entry is kept on the server alongside the global identifier, whereby personal accountability of authorship survives the common signature. revocation of a key halts admission, and further proceedings are left to people.

**disputed entries and signature revocation.** conflicts between entries are not systematized automatically: the competent members are notified of a discrepancy and resolve the case manually, since a significant part of the circumstances is human in nature and resists formalization. signature revocation is implemented by setting a moment after which the records of the artel member are deemed invalid; the criterion is simple, verifiable and requires no complex infrastructure.

**synchronization** presently remains at the design stage: the solo mode is being finished up, upon whose completion work on synchronization through a server is planned. the intent is as follows: the local number is not transmitted during transfer, the server assigns to each entry an absolute incremental number, and a new field stores the global identifier, which is likewise assigned to local entries upon synchronization for global linking; during upload entries receive temporary numbers for the coherence of transfer. device and user identifiers are transmitted at the start of a session, not in each entry. upon conflict the **last delivered entry** is deemed correct, and the remaining discrepancies are resolved by the competent ones manually; new entries do not replace former ones but update the final state of the object, and the server replays the journal and stores final states for transmission.

the unconfirmed appears as a **hint** within the body of the confirmed, with a description and a reference to the global entry; the essence of the hint consists in confirmed information about the presence of unconfirmed information and constitutes a parameter of the actual information. the body of the hint is likewise carried along upon transfer, so that the chain «entry — hint — global entry» survives without the server and does not dangle upon a reference to the shortest-lived entity of the project.

**exchange** between boards is executed in whole archives; large media files bear unique names and are transferred separately, which does not affect the integrity of the journal. presently this very path is the working method of carrying the journal between boards: general and point export-import are implemented, and whole archives are transferred, for instance, through a messenger (Telegram). at point import coinciding monthly summaries of the shift do not sum automatically: the rule of the last delivered entry applies. when an entry cannot be read, its global identifier is placed into a separate journal, local and server, with one-way upload; only the global identifier of the entry and the identifier of the device-member are sent, and the user is notified with the possibility of viewing the contents; for this the designations СМП (стол мёртвых писем) and DLO (dead letters office) are proposed.

**compaction and the cold dump.** the journal grows with the years; a **compactor** is provided, which collects the current states, links and monthly rows, rewrites them into the journal and frees the space of SQLite. before compaction a **cold dump** is planned: the full journal is unloaded, prior to compression, into an immutable archive laid aside in separate storage, whereby the board remains light and the memory of the place remains integral for those who come later.

**reading and versioning.** the journal is read by a single reader layer: it assembles final states and distributes them to other layers by ownership, which reduces the risk of divergence among consumers. versioning requires no separate superstructure: a version label in the record envelope (a wrapper with metadata), support for old forms in the reader and point migration as needed are sufficient. evolution follows the motto «solve problems as they arise and do what can be done»: local decisions are made on the spot, without premature complication and without stalling on tasks that will be resolved later or by other means.

competition with **existing tools** (Notion, Evernote, specialized trackers) is not envisaged: the application occupies a niche oriented toward binding to place and repeated work cycles, which the aforementioned tools do not fully offer.

**inclusiveness.** the application is originally trusted to a user with limited sight: the scale is enlarged by default (1,2), the system text scale of Android is honored, the palette is reduced to five colors with a separate signal one, night inversion and an editable scheme are built in, and signal elements remain distinguishable in monochrome and under anomalies of color perception (protanopia included), for signalness is guaranteed by size and shape rather than by color. destructive actions require a second press: the button enlarges, a vibration response follows, and the second press confirms.

architecture, data structure and user scenarios are developed by a human, which is confirmed by the commit history and the organization of the repository: the use of neural networks does not diminish the value of the result, since the author understands and controls the codebase.

at present field work is obtested on Android and Windows; general and point export-import are implemented, and the carrying of the journal between devices is executed by archives through a messenger. further steps are connected with finishing the solo mode, with introducing the cold dump before compaction, with testing server interaction, with working out the ways of reading the journal (repertoires, tools, objects) and with determining scenarios of joint work, which remain at the stage of comprehending the artel approach.

**architecture.** the application is executed in Dart using Flutter. the code is organized feature-first under `lib/features`, where each feature owns the domain models, application logic, data code and presentation it needs; `core` contains cross-feature infrastructure, including the Drift (an object-relational mapping tool) journal database and localization; `shared` contains reusable helpers and interface elements.

access to Drift is isolated behind `JournalRepository`, geolocation behind `GeoRepository`. dependencies are resolved through Riverpod rather than a global object, the root widget is wrapped in `ProviderScope`. pure rules are placed in domain modules of features, wherefore architectural boundaries are verified by a test. storage is carried out locally in SQLite (an embedded database); the database is opened in a background isolate with write-ahead logging (WAL, write-ahead log), which protects the interface from input-output delays.

the flow of data is uniform: a user action turns into a journal entry, the entry reaches the local base, layer-projections apply it to their own state, and the interface receives an update. each projection keeps a cursor of the last processed entry; snapshots in local JSON files accelerate the start, and upon a damaged or outdated snapshot the state is reassembled from the journal. timer time is computed from timestamps rather than from second ticks: the ticker updates only the display, the model computes the duration from the current time. the field nodes form a directed acyclic graph (DAG) with a cycle check upon linking. media files are stored in the file system apart from the journal; correction and deletion of a trace are written as journal entries over the target records. transfer between devices uses a versioned ZIP archive with a JSON manifest and the origin key of a routine (device identifier, first-launch time, source identifier), which lets a re-imported routine be recognized without creating a copy; the import is applied transactionally, with field identifiers matched to local ones.

geolocation binding is implemented through flutter_map with OpenStreetMap tiles that do not require access keys; for media, image_picker, file_picker, record, video_player and just_audio are employed; notifications and permissions are handled by flutter_local_notifications and permission_handler; texts and defaults are moved into external files. tests live under `test/`; `flutter analyze` and `flutter test` are run locally, and GitHub Actions runs both checks on pushes and pull requests.

## Project documentation

The root documentation covers agent guidance, architecture, decisions,
terminology, project status, examples, UI flows, and the `lib/` source map.
Each document in this list has a Russian counterpart with `_ru` before `.md`.
`README.md` itself contains both English and Russian versions.

- [Agent instructions](AGENTS.md) — [Russian](AGENTS_ru.md)
- [Architecture](ARCHITECTURE.md) — [Russian](ARCHITECTURE_ru.md)
- [Architecture decisions](ADR.md) — [Russian](ADR_ru.md)
- [Changelog](CHANGELOG.md) — [Russian](CHANGELOG_ru.md)
- [Glossary](GLOSSARY.md) — [Russian](GLOSSARY_ru.md)
- [Project status](TODO.md) — [Russian](TODO_ru.md)
- [Examples](EXAMPLES.md) — [Russian](EXAMPLES_ru.md)
- [UI flows](UI_FLOWS.md) — [Russian](UI_FLOWS_ru.md)
- [`lib/` source map](LIBRARY_MAP.md) — [Russian](LIBRARY_MAP_ru.md)

---

## полирутина
[english version](#polyrutina)

> [!NOTE]
> проект пребывает в ранней функциональной стадии: ныне он пригоден к работе в одиночку и к **ручной синхронизации** — переносу журнала между устройствами цельными архивами либо отдельными рутинами, следами и логом шифтов; серверная синхронизация покуда не реализована, а артельный обиход совместной работы лишь проектируется.

полирутина,— «бортовой журнал» артельной работы,— всякого совместного труда ремесла, от мастерской до экспедиции. в нём ведутся рутины с этапами и таймерами, следы (заметки, контрольные списки, медиафайлы, геоточки) и флаги обстоятельств,— от срочности до поломки и нехватки. исполнено на Flutter (фреймворк кроссплатформенной разработки), обкатывается на Android и Windows.

**замысел.** приложение возникло из потребности сохранять детали при групповой работе в двухвековом саду: для себя в будущем и для тех, кто придёт позже. запечатлеваются обстоятельства, неожиданные подробности, исходы, а также инструменты и материалы, там использованные, что призвано облегчить подготовку и исполнение будущих задач, помочь новичкам в обучении и уберечь от повторения уже совершённых ошибок. в этом смысле приложение сродни полевым записям натуралистов и инженерным журналам, а ценность его возрастает по мере накопления данных.

**журнал.** в основании хранения лежит журнал,— не набор таблиц для сущностей, но последовательность неизменяемых записей. решение продиктовано разнотипностью содержимого: таймеры, медиа, геоточки, списки и документы не укладываются в единую реляционную схему без множества пустых столбцов, отчего тело записи хранится в JSON (JavaScript Object Notation, текстовый формат обмена данными), а каждый объект обрабатывает свои строки сам. запись несёт локальный целочисленный ID строки и неизменяемую идентичность `origin_key.seq`, время, поле флагов, числовой код рода и тело; 20-значная последовательность выделяется транзакционно вместе со вставкой, а локальные ID по-прежнему задают порядок воспроизведения и курсоры проекций. выборка по роду ускорена индексом.

**фундамент и слои чтения.** ныне в фундаменте существуют лишь два рода: **рутины** и **следы** (заметки, контрольные списки, медиафайлы, геоточки). всё прочее,— репертуары, инструменты, объекты (куст, грядка, поляна, пруд, могущие пересекаться и ветвиться),— мыслится не таблицами, а способами чтения того же потока: одна запись видится как событие на инструменте, как факт в репертуаре, как история места. критерием естественности рода служит собственный характер его жизни: у объекта есть место и история, у инструмента — состояние и износ, у материала — остаток, у репертуара — поручительство; ежели новая сущность описывается лишь как «объект, но…», она не слой, а атрибут. сим намечена граница: то, что меняется само (износ, остаток), тяготеет к атрибуту, то, что пишется рукой, — к слою; граница подлежит уточнению по мере проработки слоёв.

**флаги.** поле флагов есть битовая маска обстоятельств записи:

- срочность (urgent),— дело просит отклика ныне.
- авария (emergency),— угроза целостности: бросить всё прочее.
- значимость (important),— ядро линии; пропуск недопустим.
- спорность (disputable),— метод не утверждён и подлежит обсуждению.
- сложность (complexOp),— операция требует опыта, быть может, старшего.
- поломка (busted),— состояние вещи: инструмент не работает, брать не следует.
- нехватка (empty),— состояние запаса: остаток на грани, пора пополнять.
- синхронизация (synced) и исправление (correction),— технические пометы самого журнала.

поломка и нехватка принадлежат вещам, а не задачам: вешаются они на инструменты и материалы и дают мгновенные фильтры «всё сломанное» и «всё пустое». обстоятельства непреодолимой природы (ливень, туман, срыв поставки) фиксируются следами с флагами и объясняют, отчего рутины не исполнены: не оправдание, а фиксация реальности, ценная при ретроспективе. отдельный слой «нужд» не вводится: нужда есть либо состояние вещи (поломка, нехватка), либо открытый след, просящий отклика.

**опции рутин** все необязательны: от запуска приложения до запуска первого таймера задумано два клика, а имя рутины дозволено задать позже. избыточность, таким образом, не обременяет, ибо прогрессивно раскрывается.

**лестница ролей.** в артельном обиходе мыслятся четыре ступени: **ученик**, **подмастерье**, **мастер** и **хранитель**. подмастерье получает первую собственную зону голоса: записи, входящие в круг его заверенных компетенций, читаются с его весом, вне круга — хинтом до заверения. круг расширяется решениями старших, отчего расширение компетенции есть акт доверия, а не накопленная автоматика.

**прозрачность и преемственность.** каждый репертуар обладает тремя классами глубины: **работать**, **обслуживать**, **чинить**. логика подтверждения следует за компетенцией: операция, отвечающая компетенции, наличествующей в собственном репертуаре автора, подтверждается им самим (самоподтверждение),— запись читается с его весом сразу; операция вне круга требует подтверждения старшим, и до подтверждения живёт хинтом. компетенции младшего уровня делегируются вниз носителями класса выше: поручиться возможно лишь на класс ниже собственного, ибо поручаются за то, через что сам прошёл. прозрачность достигается сим не надзорным механизмом, но самой структурой потока: родословная каждой компетенции, делегирование каждого младшего класса и история каждого подтверждения читаются по записям журнала; цепочка «ученик — подмастерье — мастер — хранитель» читаема в том же потоке, где записан сам труд, а преемственность опирается не на справки, но на свидетельство совместной работы.

**репертуары.** репертуар — перечень умений (обращение с бензопилой, обслуживание системы контроля доступа), заверяемых поручительством старшего, проистекающим из наблюдения и совместной работы; репертуар — не справка о навыках, а ручательство старшего за чужие руки. учится ученик сам: система не преподаёт и не устраивает зачётов, а лишь помнит, что обучение состоялось в реальной совместной работе.

**хранитель.** хранитель — создатель артели и корневой определитель компетенций репертуаров: в начале он единственный источник поручительства, коль скоро поручиться более некому; как только в артели являются носители высших классов, цепочка работает сама, и хранитель раздаёт лишь корни. репертуар, не имеющий носителей, пребывает мёртвым, покуда хранитель не заронит его лично либо пока не придёт носитель внешнего опыта, указавший происхождение умения. хранитель же есть создатель-хранитель ключа артели и распоряжается печатями мастеров, а мастер действует от его имени в правах, кои персонально или классово назначены; таймаут упразднён, действует прямая живая вертикаль, а хранитель может и упразднить необходимость подтверждения там, где решит. сервер выдаёт персональные ключи каждому артельщику, коими тот соединяется с артелью и журналом; запись подписывается ключом артели на сервере, тем же, коим борты включаются в артель, а ключ автора записи хранится на сервере наравне с глобальным идентификатором, отчего персональная ответственность авторства переживает общую подпись. отзыв ключа означает остановку приёма, дальнейшее оставляется людям.

**спорные записи и отзыв подписи.** конфликты записей не систематизируются автоматически: о расхождении уведомляются компетентные, и случай разбирается ими вручную, ибо значимая часть обстоятельств имеет человеческую природу и плохо формализуется. отзыв подписи реализуется выставлением момента, после которого записи артельщика считаются невалидными; критерий прост, проверяем и не требует сложной инфраструктуры.

**синхронизация** покуда пребывает в стадии проектирования: дотачивается сольный режим, по завершении коего планируется работа над синхронизацией через сервер. замысел её таков: локальный номер при передаче не передаётся, сервер присваивает каждой записи абсолютный инкрементный номер, а новое поле хранит глобальный идентификатор, он же присваивается локальным записям при синхронизации для глобального линкования; при выгрузке записи получают временные номера для связности передачи. идентификаторы устройства и пользователя передаются в начале сеанса, а не в каждой записи. при конфликте верной считается **последняя долетевшая запись**, а прочие расхождения разбираются компетентными вручную; новые записи не заменяют прежних, а обновляют конечное состояние объекта, и сервер проигрывает журнал, храня конечные состояния для передачи.

неподтверждённое является **хинтом** в теле подтверждённого, с описанием и ссылкой на глобальную запись; сущность хинта состоит в подтверждённой информации о наличии неподтверждённой и составляет параметр актуальной информации. тело хинта при переносе также увозится с собой, дабы цепочка «запись — хинт — глобальная запись» жила без сервера и не повисала на отсылке к самому недолговечному существу проекта.

**обмен** между бортами исполняется цельными архивами; крупные медиафайлы имеют уникальные имена и передаются раздельно, что на целостность журнала не влияет. ныне таковой обмен и есть работающий способ переноса журнала между бортами: общий и точечный экспорт-импорт реализованы, а цельные архивы передаются, например, через мессенджер (Telegram). при точечном импорте совпадающие месячные сводки смены не складываются автоматически: действует правило последней долетевшей записи. при невозможности прочесть запись её глобальный идентификатор кладётся в отдельный журнал, локальный и серверный, с выгрузкой в одну сторону; отправляются лишь глобальный идентификатор записи и идентификатор устройства участника, а пользователь уведомляется с возможностью просмотреть содержимое; для сего предложены обозначения СМП (стол мёртвых писем) и DLO (dead letters office).

**компакция и холодный дамп.** журнал растёт годами; предусмотрен **компактор**, собирающий текущие состояния, связи и месячные ряды, переписывающий их в журнал и освобождающий место SQLite. перед компакцией задуман **холодный дамп**: полный журнал перед сжатием выгружается в неизменяемый архив, откладываемый в отдельное хранилище, отчего борт остаётся лёгок, а память места — целостна для тех, кто придёт позже.

**чтение и версионирование.** журнал читает единственный слой-читатель: он собирает конечные состояния и раздаёт их иным слоям по принадлежности, что снижает риск расхождений между потребителями. версионирование не требует отдельной надстройки: достаточно метки версии в конверте записи (обёртке с метаданными), поддержки старых форм в читателе и точечной миграции по мере необходимости. развитие следует девизу «решай проблемы по мере поступления и делай то, что делается»: локальные решения принимаются на месте, без преждевременных усложнений и без остановки на задачах, которые разрешатся позже или иными средствами.

конкуренции с **существующими инструментами** (Notion, Evernote, специализированные трекеры) не предполагается: приложение занимает нишу, ориентированную на привязку к месту и повторяемые рабочие циклы, чего означенные инструменты в полной мере не предлагают.

**инклюзивность.** приложение изначально поверено на пользователе с ограниченным зрением: увеличение по умолчанию заведомо превышает единицу (1,2), системный масштаб текста Android чтим, палитра сведена к пяти цветам с отдельным сигнальным, ночная инверсия и редактируемая схема штатны, а сигнальные элементы различимы в монохроме и при аномалиях цветовосприятия (протанопия включительно), ибо сигнальность гарантируется размером и формой, а не цветом. деструктивные действия требуют второго нажатия: кнопка увеличивается, виброотклик отвечает, повторное нажатие подтверждает.

архитектура, структура данных и пользовательские сценарии разработаны человеком, что подтверждается историей коммитов и организацией репозитория: применение нейросетей не умаляет ценности результата, ибо автор понимает и контролирует кодовую базу.

ныне полевая работа обкатывается на Android и Windows; общий и точечный экспорт-импорт реализованы, а перенос журнала между устройствами исполняется архивами через мессенджер. дальнейшие шаги связаны с дотачиванием сольного режима, с введением холодного дампа перед компакцией, с обкаткой серверного взаимодействия, с проработкой слоёв чтения журнала (репертуары, инструменты, объекты) и с определением сценариев совместной работы, кои пребывают в стадии осмысления артельного подхода.

**архитектура.** приложение исполнено на Dart с использованием Flutter. код организован по признакам в `lib/features`, где каждый признак владеет нужными ему доменными моделями, прикладной логикой, кодом данных и представлением; `core` содержит межпризнаковую инфраструктуру, включая базу журнала на Drift (инструмент объектно-реляционного отображения) и локализацию; `shared` содержит переиспользуемые вспомогательные средства и элементы интерфейса.

доступ к Drift изолирован за `JournalRepository`, геолокация — за `GeoRepository`. зависимости разрешаются через Riverpod, а не глобальный объект, корневой виджет обёрнут в `ProviderScope`. чистые правила помещены в доменные модули признаков, отчего архитектурные границы проверяются тестом. хранение исполняется локально в SQLite (встроенная база данных); база открывается в фоновом изоляте с журналированием опережающей записи (WAL, write-ahead log), что оберегает интерфейс от задержек ввода-вывода.

поток данных единообразен: пользовательское действие превращается в запись журнала, запись достигает локальной базы, слои-проекции применяют её к собственному состоянию, и интерфейс получает обновление. каждая проекция хранит курсор последней обработанной записи; снимки в локальных JSON-файлах ускоряют запуск, а при повреждённом или устаревшем снимке состояние собирается заново из журнала. время таймеров вычисляется по временным меткам, а не посекундными тиками: тикер обновляет лишь отображение, модель вычисляет длительность по текущему времени. узлы полей образуют ориентированный ациклический граф (DAG) с проверкой цикла при связывании. медиафайлы хранятся в файловой системе врозь от журнала; исправление и удаление следа записываются журнальными записями поверх целевых. перенос между устройствами использует версионированный ZIP-архив с JSON-манифестом и ключом происхождения рутины (идентификатор устройства, время первого запуска, исходный идентификатор), что позволяет распознать повторно импортируемую рутину без создания копии; импорт применяется транзакционно, с сопоставлением идентификаторов полей локальным.

привязка к геолокации исполнена через flutter_map с плитками OpenStreetMap, не требующими ключей доступа; для медиа применяются image_picker, file_picker, record, video_player и just_audio; уведомления и разрешения обслуживаются flutter_local_notifications и permission_handler; тексты и значения по умолчанию вынесены во внешние файлы. тесты живут под `test/`; `flutter analyze` и `flutter test` исполняются локально, а GitHub Actions гоняет обе проверки на пушах и пулл-реквестах.

## Документация проекта

В корневых документах описаны правила для агента, архитектура, решения,
термины, статус проекта, примеры, сценарии интерфейса и карта исходников
`lib/`. У каждого английского документа есть русская копия с суффиксом
`_ru` перед `.md`; сам `README.md` содержит английскую и русскую версии.

- [Правила для агента](AGENTS_ru.md) — [английская версия](AGENTS.md)
- [Архитектура](ARCHITECTURE_ru.md) — [английская версия](ARCHITECTURE.md)
- [Архитектурные решения](ADR_ru.md) — [английская версия](ADR.md)
- [История изменений](CHANGELOG_ru.md) — [английская версия](CHANGELOG.md)
- [Глоссарий](GLOSSARY_ru.md) — [английская версия](GLOSSARY.md)
- [Статус проекта](TODO_ru.md) — [английская версия](TODO.md)
- [Примеры](EXAMPLES_ru.md) — [английская версия](EXAMPLES.md)
- [Сценарии интерфейса](UI_FLOWS_ru.md) — [английская версия](UI_FLOWS.md)
- [Карта исходников `lib/`](LIBRARY_MAP_ru.md) — [английская версия](LIBRARY_MAP.md)
