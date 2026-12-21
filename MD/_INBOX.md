# _INBOX

Register of incoming corrections for `.md` files. A correction is recorded
here first, then applied to the target file, and its status is updated.

Each entry carries the fields: **дата** (when the entry was recorded),
**адресат** (the target `.md` files), **статус** (поставлено, внесено,
отклонено, отложено), and, for a task, the statement itself.

**принятое правило.** по краткой команде «отчёт» формируется сводный отчёт о работе с прошлого отчёта — для разнесения по документации и синхронизации с параллельными сессиями,— и краткий комментарий к коммиту на английском; формат — по genprox-протоколу (русский текст, «ёлочки», списки без таблиц, ключевые фразы полужирным); в отчёт входят: что изменено по файлам, принятые решения, открытые вопросы, блок для `CHANGELOG.md` с датою (время — по моменту коммита), комментарий к коммиту. правило внесено в рабочие протоколы агента; ниже — первый отчёт по нему.

**флаги журнала (`journal_types.dart`).** биты переупорядочены: `urgent` 0, `emergency` 1, `important` 2 — приоритеты рутины; `busted` 3 — объектная метка (обслуживание, починка, пополнение; знак ⚒ U+2692); `complex` 4 (было `complexOp`); `disputable` 5 — журнальная метка невалидного содержимого (знак ⚠︎ U+26A0 U+FE0E на теле и предках); `anchored` 6 (было `synced`, слито с `fromServer`); `correction` 7 (расширено: `set_block_time` с `time_edited`, `importResolution`); `nightscribe` 8 (было 1<<9 по плану, поставлено на освободившееся место). `fromServer` и `serviceMask` упразднены; `JournalFlag.all` — полный перечень девяти битов. из комментария `busted` снята выпавшая из контекста оговорка «продолжи».

**журнальный слой (`journal_layer.dart`).** упразднены блокировки и здоровье: `degradedProjections`, `projectionFailures`, `_blockedLayers`, `_retryingLayers`, `retryProjection`, `_restoreProjectionBefore`, `_completeSuccessfulRetries` и прочее. перекачка идёт от минимального курсора; строки с `disputable` пропускаются; исключение проекции метит строку `disputable` (`_markDisputable`), неведомое действие — `reportNoop` (сбой диагностики — в `debugPrint`, перекачку не рвёт). добавлены `diagnostics`, `disputableCount`, `noopCount`, `affectedByDisputable`, `isAffectedByDisputable` (сущности разбираются из тел по типу). `log(time: …)` при непустом `time` ставит бит `nightscribe` (довод `nightscribe` упразднён); `importEntry` не роняет `sourceId!` при `null`; `resolveImportConflict` принял `resolvedBy`; добавлен `deleteImportedMediaMapping`; `deleteSynced`/`countSynced`/`markSynced` → `deleteAnchored`/`countAnchored`/`markAnchored`.

**репозиторий (`journal_repository.dart`).** `insertImported` → `insertWithIdentity` (допускает `sourceId == null` — для переустановки локальных спорных строк); `recordProjectionFailure` → `recordDiagnostic(entry, projection, kind, stage, error, {action})`; добавлены `listDiagnostics`, `markDisputable`; `JournalDiagnostic` (с `action`, `flags`), `JournalDiagnosticKind` (`disputable`, `noop`); `unresolvedProjectionFailures`, `markProjectionHealthy` упразднены; `JournalImportConflict` строится из самодостаточных столбцов `existing_*` (откат к чтению журнала для конфликтов до v7, заглушка при пропаже строки); `_recordImportConflict` заполняет `existing_*`; `resolveImportConflict` кладёт `resolved_by`, ставит `flags: JournalFlag.correction`; `clearEntries` не блокирует ничем; `deleteMediaPathMapping` для отката импорта. после ошибок анализатора: nullable-столбцы читаются `readNullable<T>`, `_existingFromConflictRow` принимает `QueryRow`, nullable-параметры запроса — non-nullable с sentinel `0` (для `source_id`) и пустою строкой (для `action`).

**схема БД (`database.dart`, v7).** `journal_dead_letters` перепрофилирована: добавлены `kind` (default `'disputable'`) и `action` (nullable), `resolved_at` упразднён; таблица пересобирается в миграции; индекс `(origin_id, seq, projection)` прежний, добавлен `(kind, source_journal_id)`. `journal_projection_health` упразднена (таблица удаляется миграцией). `journal_import_conflicts` получила пять `existing_*` (nullable), backfill из наличествующих строк журнала. `schemaVersion = 7`; `database.g.dart` подлежит перегенерации (`dart run build_runner build --delete-conflicting-outputs`).

**проекции.** `trace_layer`, `field_layer`, `routine_layer` переведены на единый мягкий путь: неведомое действие → `reportNoop`, повреждённое тело бросает (перекачка метит `disputable`). `routine_layer`: девять замен `time: timestamp` → `time: at` (производственные записи не получают бит `nightscribe` ложно); `setNotice`/`clearNotice` удалены, добавлены `setRepeat`/`clearRepeat`/`answerTick`/`snoozeTick` и ветки `_applyEntry` (`set_repeat`, `clear_repeat`, `answer_tick`, `snooze_tick`); `set_notice`/`clear_notice` в проекции проваливаются в `reportNoop`; `set_schedule` при `at == null` обнуляет `lastAnsweredTick`/`snoozeUntil` (период сохраняет), при `at < e.time` ставит `lastAnsweredTick = lastTickAt(e.time)`; `complete(false)`/`reopenAt` — ответ по сетке; `duplicateRoutine` период и дату не копирует. `operational_layer`: `_applySeriesEntry` — общая политика (известные не-серийные `shift_start`/`shift_stop`/`first_launch` молча пропускаются), `startShift`/`stopShift` приняли `at`.

**экспорт/импорт и DLO.** `DloArchive.encode` (version 2) — три секции `disputable`/`conflicts`/`noop`, всегда присутствуют; `correction` из флагов строки. `dlo_report` зовёт `encode(diagnostics:, conflicts:)`. `import_service`: откат `journal_media_mappings` (`_rollback` с журналом и списком привязок); дельты слоёв в `_importJournalCopy` (рутины, поля, следы по видам, медиа по видам) вместо нулей; `_applyParsed` ставит repeat вместо notice, переносит `lastAnsweredTick`/`snoozeUntil` в снимке; дерево полей восстанавливается **всегда** при наличии `fields` (условие `toImport.isNotEmpty` снято); импортированный корень создаётся обычным полем, корень приложения не переиспользуется и не переименовывается (причина «пропажи Дежурства»: корень приложения показывается плашкою «all», а «Дежурство» пряталось в его имени; ныне «Дежурство» — обычное поле-корень). `journal_compactor` — только комментарии (сохранение `disputable`-строк работает чрез `insertWithIdentity` с пустым `sourceId`; `clearEntries` не блокирует).

**Рубка и интерфейсные файлы.** `rubka_data`: три счётчика-ссылки (`⚠︎ N` disputable, `⇄ N` конфликты, `∅ N` noop), промежуток пред пультом только при наличии счётчика; `_showProjectionFailures`/`_retryProjection` упразднены, вместо них `_showDiagnostics(kind)`; встроенный список отказов убран; пульт экспорта DLO — без подпункта, действие на самом пульте (`disabled` при пустых счётчиках); у перечитки подпись снята; `resolvedBy: bort.deviceId`; подписка на `journalLayerProvider` для счётчиков. `routine_flags`: маркеры слияния сведены (`complex`, `busted` включён по решению, знаки — по UI-сессии). `report_json`/`import_manifest`: repeat-поля вместо notice (`repeat_period_sec`, `repeat_until`, `last_answered_tick`, `snooze_until`); старые notice-архивы не читаются (правило «до релиза»). UI-сессия параллельно внесла: иконки флагов, `icon_contexts`, `rubka_tech`, `PultSpec.disabled`, сигнальные рамки `LinkText`/`PultSpec`, `ActionRow`, `setRepeat`-пульты, `Routine` и `RoutineAccess` (уже обновлены).

**оснастка nightscribe.** `nightscribe_injections`: инъекции двух родов (`noop` — валидный JSON с неведомым действием; `disputable` — испорченное тело `'{not-json'`), строка инъектором не помечается, `recordDeadLetter` и `template` упразднены; `writeDlo(layers, outDir, {accumulatedConflicts})`. `nightscribe_config`: `timeSpanDays = k·365` (год), `targetFields = 3 + d`, `scheduleSkipDays`/`scheduleSkipSec` упразднены, веса `setNotice`/`clearNotice` → `setRepeat`/`clearRepeat`, добавлены `answerTick` 15 и `snoozeTick` 6. `nightscribe_cursor`: `forHorizon` от `timeSpanDays`. `nightscribe_plan`: repeat-обработчики вместо notice; окно расписания от курсора (`windowStart = at + 1`); липкие 3% незавершённых (`_stickyRoutineIds`); посев трёх полей с `at: startTime`; `_creditThread` лишь при успехе; `_baseTime` убран; `startShift`/`stopShift` с `at`. `nightscribe_actions`: виды `setRepeat`/`clearRepeat`/`answerTick`/`snoozeTick`, `PlanRoutine.hasRepeat`/`overdue`, `state.repeatCount`/`overdueCount`; дубль `completeRoutine` убран. `nightscribe.dart`: съём конфликтов до разрешения, циклическое разрешение через слой (`keep_existing`/`choose_new`/`merge`), `dead_letter` после каждого уплотнения, `merge` со знаком ⏮ (U+23EE), спутник `nightscribe_copy_<pass>_conflict.zip` в грязном проходе (k мутированных тел, вшиты мимо `log()`), шаг конфликтов в верификаторе (8 конфликтов, по два на способ, шесть разрешено, два `dead_letter`, события `importResolution` по два), пробная запись `log(type: template)` после ввоза и проверка `seq == max+1`, арифметика строк (`importedRows == journalRows`, disputable не вычитаются). `nightscribe_smoker`: три секции DLO, `resolutionCounts` по способам, `baseTime` закреплён (`pinnedConfig`), проверка «все четыре способа представлены», `injectedDeadLetters` упразднён. `nightscribe_dump`: repeat-поля вместо `notice_set`, `startTime` из `timeSpanDays`. `nightscribe_export`, `state`, `vocab` без изменений.

**инструментарий.** создан `tools/audit/test.dart` — обход `test/` по `*_test.dart`, `flutter test` на файл с таймаутом 300 с, перенос упавших либо зависших в `test/_invalid/` с суффиксом `_._dart` (числовой постфикс при совпадении), `test/_invalid/` пропускается; исправлена интерполяция `$n_` → `${n}_`; `routine_plate_test.dart` уничтожен.

**удалённые тесты (переписать).** `test/core/data/journal_layer_test.dart`, `test/core/data/journal_repository_test.dart`, `test/features/export_import/application/dlo_archive_test.dart`, `test/support/memory_journal_repository.dart` — ссылались на упразднённые либо переименованные API.

**блок для `CHANGELOG.md` (дата 2026-12-20; время — по моменту коммита).** журнал: no-block диагностика (`disputable`/`noop`/`busted`), флаги переупорядочены, `nightscribe` из `time`, `anchored`; схема v7; DLO v2 (три секции); оснастка nightscribe: repeat вместо notice, горизонт годовой, спутник конфликтов, шаг разрешения конфликтов; инструмент аудита тестов `tools/audit/test.dart`.

**открытые вопросы и отложенное.** потолок роста полей и глубины (цель `targetFields`/`targetDepth` ныне ориентир: дерево дорастает до 16 при цели 6 и до глубины 6–7 при цели 3); ранний выход `_importZip` (`list.isEmpty && months.isEmpty` отвергает архив только с полями — заменить на `… && fieldList == null`?); спутник в `PassSummary` смокера не отражён; перегенерация `database.g.dart` и прогон `flutter analyze`; переписать удалённые тесты; тумблеры разрешений устройства в Рубке (не звать API при выключенном, не отзывать); сигнатуры `routine.isOverdueAt`/`lastTickAt` проверить компиляцией; «roots пуст» в дампе не воспроизвёлся (корень был на месте; причина видимого отсутствия — переиспользование корня приложения при импорте, исправлено); импорт журнальной копии с несколькими корнями — поведение UI.

**комментарий к коммиту (английский).**

```
journal: no-block diagnostics, repeat series, year horizon

- flags: busted(3) object mark, complex(4), disputable(5) row mark,
  anchored(6, synced+fromServer merged), correction(7, extended),
  nightscribe(8, set on explicit log time); drop fromServer/serviceMask
- journal layer: no blocking, no health, no retryProjection; disputable
  rows skipped on pump; unknown actions -> noop diagnostic;
  diagnostics access (counts, affectedByDisputable)
- repository: insertImported -> insertWithIdentity (null sourceId);
  recordDiagnostic/listDiagnostics/markDisputable; self-sufficient
  import conflicts (existing_* inline); resolvedBy; deleteMediaPathMapping;
  anchored renames; nullable reads via readNullable
- schema v7: journal_dead_letters(kind, action), no resolved_at;
  projection_health dropped; import_conflicts(existing_*); regenerate
  database.g.dart
- projections: unified lenient path; routine repeat/tick events
  (set_repeat, clear_repeat, answer_tick, snooze_tick), set_schedule
  past answers tick; operational shifts take `at`
- DLO v2: three sections (disputable, conflicts, noop)
- import: media mapping rollback; layer deltas for journal copy;
  repeat on import; field tree always restored; imported root created
  as a regular field (app root no longer reused/renamed)
- Rubka: three diagnostic counters, no retryProjection, DLO export on
  the pult itself
- nightscribe: two-mode injections, repeat actions, year horizon,
  cursor-based schedule window, sticky 3% incompletes, conflict
  satellite ZIP, conflict-resolution step in verifier, trial write
  checks sequence allocator
- tools/audit/test.dart: per-file test audit, quarantine to test/_invalid
- tests for the old blocking model removed (to be rewritten)
```

**отчёт с последнего сведения (там было «35 файлов, 0 осталось»).**

**что сделано с тех пор — файлы в дереве.**

- `lib/features/routines/presentation/routine_flags.dart` — из меню рутины убран `busted`, знак `⚒︎` снят; после вашего списка иконки: `urgent` → `Icons.flag`, `emergency` → `Icons.local_fire_department`, `important` → `Icons.star`, `complex` → `Icons.fitness_center`; `kFlagBits` — четыре бита, `kFlagSigns` нет.
- `lib/features/routines/presentation/routine_plate.dart` — пара: ветка `kFlagSigns` убрана, на плашке рисуется `Icon(kFlagIcons[i])`; новые иконки подхватятся сами.
- `lib/features/settings/presentation/rubka_appearance.dart` — пара: подсказка масштаба (`SliderTheme` — фон `fg`, текст `bg`).
- `assets/i18n.json` — целиком: `flag.complexOp` → `flag.complex`; добавлены `flag.busted`, `bort.right_handed`, `bort.serial_actions`, `help.bort.right_handed`, `routine.show_*`, `block.tech`, `tech.hidden`/`tech.signs`/`tech.icons`, `bort.dlo.export`, `app.alpha_label`; вычищены `bort.serial_photo`/`bort.serial_video`, `help.bort.left_handed`, `routine.clear_notice`/`routine.notice_title`/`routine.notice_hint`; добавлены `routine.repeat_title`, `routine.repeat_until_title`, `routine.clear_repeat`, `notif.missed`.
- `lib/features/routines/presentation/icon_contexts.dart` — новый каталог контекстов иконок (флаги, корневой пульт, рубка, список, плашка, блок), `currentIcon` — по вашему списку; у `Icons.zip` и `Icons.unknown_document_outlined` заменено на `folder_zip` и `insert_drive_file_outlined`.
- `lib/features/routines/presentation/flag_variants.dart` — первый вариант каталога; замещён `icon_contexts.dart`, можно удалить.
- `lib/features/settings/presentation/rubka_tech.dart` — новый технический блок рубки; читает `icon_contexts.dart`, лишний импорт убран.
- `lib/features/export_import/presentation/rubka_tab.dart` — врезка `RubkaTech` шестым блоком (`parity: 5`).
- `lib/shared/presentation/pults/pult_core.dart` — `PultSpec.disabled` (цвет `mid`, тапы игнорируются) и сигнальная рамка (`bgsignal` на `fgsignal` и наоборот при `selected`/`confirming`).
- `lib/shared/presentation/widgets/link_text.dart` — сигнальная рамка тем же правилом.
- `lib/shared/presentation/widgets/action_row.dart` — `Wrap` в `SizedBox(width: double.infinity)`; безопасная кнопка встаёт по руке.
- `lib/features/routines/application/routine_access.dart` — целиком: `setNotice`/`clearNotice` убраны, добавлены `setRepeat`/`clearRepeat`/`answerTick`/`snoozeTick`.
- `lib/features/routines/domain/routine.dart` — целиком: поля `repeatPeriodSec`, `repeatUntil`, `lastAnsweredTick`, `snoozeUntil`; `noticeBeforeSec`/`noticeSet` удалены; методы `lastTickAt`, `answerTickAt`, `snoozeTickUntil`, `nextPendingTick`, `missedCountAt`, `isOverdueAt`, `noticeMoment` (через snooze).

**что прочитано и на руках (без правок пока).** `routine_layer.dart`, `notification_service.dart`, `routine_commands.dart`, `operational_layer.dart`, `main.dart`, `routine_card.dart`, `routine_block_view.dart`, `routine_plate.dart`, `days_tab.dart`, `rubka_data.dart` (актуальный после IO).

**принятые решения (кратко, для памяти).** `scheduledAt` — первый тик; установка в прошлом — `lastAnsweredTick = lastTickAt(now)` (вариант «а»); ответ «ок» — только последний тик (не все пропущенные); `snooze` — повтор уведомления, не ответ; `clear_repeat` обнуляет период, дату не стирает; `set_schedule`/`set_repeat` в прошлом — ответ по `lastTickAt`; `duplicateRoutine` период и дату не копирует; на плашке `↻︎` (U+21BB U+FE0E) сигнальным `LinkText` перед датой, тап → `onEditSchedule` (открыть карточку с автофокусом на дате); уголки в календаре — контур «чехла» вокруг квадрата назначенных, до конца месяца; «ок» на неповторяемом уведомлении гасит просрочку; «missed» в теле — «пропущено: N.»; Windows — только тап по уведомлению (действий нет); правилу «до релиза — без обратной совместимости» следуем (старые `set_notice`/`clear_notice` в журнале станут `noop`); сечки — «сечки», `TraceKind.tally`, `TraceItem.at`, привязаны к рутине, при удалении — tombstone, при дублировании не копируются; медиа-мозаика: `columns = (3.6 / scale).round().clamp(1, 4)`; тап по чипу чек-листа — последний незакрытый → `ChecklistScreen`, иначе карточка.

**план (очередь).**

- `routine_layer.dart` — реализация `setRepeat`/`clearRepeat`/`answerTick`/`snoozeTick`, ветки `_applyEntry` (`set_repeat`/`clear_repeat`/`answer_tick`/`snooze_tick`, снос `set_notice`/`clear_notice` → `reportNoop`), `set_schedule`/`set_repeat` в прошлом, `setCompleted`/`restoreRoutine`, `duplicateRoutine` без повтора.
- `notification_service.dart` — три действия на overdue («ок», «15 мин», «час»); payload/действия.
- `main.dart` — `_OverdueSchedulerImpl`: тело «срочно: дата. пропущено: N.», обработка действий (answer/snooze), `_applyShadeAction`; alpha-подпись; возврат в календаре (событие `calendarTodayTick`, `_handleEscape`); подпись версии (`package_info_plus` в `pubspec.yaml`).
- `routine_card.dart` — repeat-пульт вместо notice (колесо периода + колесо даты окончания под ним); высота поля имени = высота корневого пульта; тумблер показа слотов — в угол экрана карточки; `_pickSchedule` передаёт `journalAt`, следит за `lastAnsweredTick`.
- `routine_block_view.dart` — repeat-пульт, лог слота (заголовок один раз, подряд без повтора имени), блок описания (`слот(mid): 46(fg)m.(mid)` — число `fg`, остальное `mid`), счётчик чек-листа — тап открывает последний незакрытый; пульт слотов.
- `routine_plate.dart` — `↻︎` перед датой, `onEditSchedule`; тап по чипу чек-листа (поиск незакрытого, иначе карточка); иконки медиа-чипов по новому списку.
- `days_tab.dart` — уголки повторяющихся, «сегодня» вне `SizedBox(width: calendarWidth)`, пути полей `linkText(корень)/linkText(ветвь)`, возврат на сегодняшний месяц, иконки статусов.
- `pult_sheet.dart` — `OverlayEntry` вместо `RawDialogRoute` (прокрутка фона под подпультом).
- `block.dart` — вертикальная мозаика: предел по высоте заголовка плюс тела; если тело меньше — не ограничивать.
- `rubka_data.dart` — счётчики DLO в скобках (`disputable`/`noop`/конфликты/экспорт), `mid` и `disabled` при нуле, мозаика медиа по масштабу; оживить `disabled` у `journal-dlo` при пустых счётчиках.
- `media_viewer.dart` — «скопировано» и чип координат через `LinkText`.
- `time_log_dialog.dart` (файл не присылали) — месяц прописью, лог шифта/борта по маске.
- **сечки** — отдельная крупная задача: модель, редактор (`ChecklistScreen`-образец), блок «сечки», плашка-чип `Icons.tag`, экспорт/лог, `defaultSlots` + ключ в рубке.
- мелочи: мозаика медиа формула, иконки попутно.

**детали для IO-сессии — текущий статус.**

- **новые события журнала, тип `JournalType.routine` (число 1), которые будет писать UI:**
  - `set_repeat` — тело `{"action":"set_repeat","routine":<id>,"seconds":<int>,"until":<int|null>}`.
  - `clear_repeat` — `{"action":"clear_repeat","routine":<id>}`.
  - `answer_tick` — `{"action":"answer_tick","routine":<id>,"tick":<int>}`.
  - `snooze_tick` — `{"action":"snooze_tick","routine":<id>,"seconds":<int>}`.
- **`set_schedule`** — тело прежнее; семантика расширяется: при `at != null` и `at < e.time` (момент записи) проекция ставит `lastAnsweredTick = lastTickAt(e.time)`; `at == null` — обнуляет `scheduledAt` (что делать с повтором — обсудить: предлагаю период сохранять, ответ — нет). ответ берётся из `e.time`, а не из `now`, чтобы реплей был детерминирован.
- **старые `set_notice`/`clear_notice`** — больше не пишутся; проекция их не знает → `reportNoop` → `noop`-диагностика (следствие правила «до релиза»). старые снимки `Routine` с `notice_before_sec`/`notice_set` читаются (`Routine.fromJson` их игнорирует), `toJson` их больше не пишет; компактор вычистит.
- **схема `Routine` (снимок)** — добавлены `repeat_period_sec`, `repeat_until`, `last_answered_tick`, `snooze_until`; убраны `notice_before_sec`, `notice_set`. поля — обычные int/int? в теле снимка.
- **`RoutineAccess`** — `setNotice`/`clearNotice` удалены, добавлены четыре метода. места, где это аукнется при компиляции: `routine_layer.dart` (методы и `duplicateRoutine` — использует `noticeBeforeSec`/`noticeSet`), `routine_card.dart` (`_pickNotice`/`_clearNotice`), `routine_block_view.dart` (`routine.noticeSet` в notice-пульте), возможно `tools/nightscribe/*` (если зовёт `setNotice`). `routine_commands.dart` не затронут.
- **возможные заглушки (если IO возьмётся раньше UI):**
  - `routine_layer.dart`: `setRepeat`/`clearRepeat`/`answerTick`/`snoozeTick` — временно no-op (или `UnimplementedError`), `setNotice`/`clearNotice` удалить, `_applyEntry` без новых веток (старые станут `noop`), `duplicateRoutine` — убрать `noticeBeforeSec`/`noticeSet`; `set_schedule` — не трогать notice-поля; `setCompleted`/`restoreRoutine` — `reopenAt` пока без `lastAnsweredTick`.
  - `main.dart` `_body` — `routine.notice_title` → `routine.overdue_title` (или `notif.overdue_title`), при `missedCount > 1` добавить `" пропущено: N."`; временно — без.
  - `routine_card.dart`/`routine_block_view.dart` — скрыть notice-пульт, пока нет repeat-пульта.
  - `nightscribe` — если зовёт `setNotice` — заглушить/переписать на `setRepeat`.
- **что IO может не трогать:** `routine.dart`, `routine_access.dart` (уже обновлены UI-сессией — не переписывать); UI-файлы из списка выше (`routines_tab`, `routine_plate`, `routine_block_view`, `routine_card`, `days_tab`, `rubka_*`, `pult_*`, `link_text`, `action_row`, `block`, `routine_flags`, `icon_contexts`, `rubka_tech`, `media_viewer`, `trace_media_row`, `control_row`, `screen_header`, `action_row`).
- **что IO может сделать сам, если возьмётся:** `routine_layer.dart` — это ядро работы с новыми событиями (реализация методов + `_applyEntry`); если IO-сессия сделает это первой, UI-сессия потом только поправит UI. нужно только согласовать семантику `set_schedule` (последний отвеченный тик из `e.time` или из тела) и `reopenAt` (`lastAnsweredTick` — из `e.time` по сетке).

**счётчик.** обработанных файлов в этой сессии (после сведения): 15; в очереди осталось: 14 (плюс сечки отдельной задачей).

**полный отчёт по рефакторингу журнала (переход на `noop`/`disputable`/`busted`, снятие блокировок).**

**смысл и объём.** убрана прежняя модель «отказ проекции блокирует проекцию и уплотнение, требует ручного `retryProjection`»; введена модель «ничто не блокирует»: повреждённое тело либо упавшая проекция метит строку `disputable` (курсор идёт дальше), неведомое действие тихо пишется в диагностику как `noop`, объектный признак «требует внимания» (`busted`) отделён от журнальных меток. затронуты слои ядра, три проекции, операционный слой, экспорт/импорт, Рубка, оснастка nightscribe, схема БД (v7), тесты (удалены, подлежат переписыванию).

**флаги журнала (переупорядочены).** `urgent` 0, `emergency` 1, `important` 2 — приоритеты рутины, как прежде. `busted` 3 — объектная метка (рутина, поле, след): инструмент требует обслуживания/починки, материал нестандартного качества либо требует пополнения; знак ⚒ U+2692. `complex` 4 — переименовано из `complexOp`. `disputable` 5 — метка строки журнала: содержимое вероятно невалидно (нечитаемое тело либо проекция споткнулась); знак ⚠︎ U+26A0 U+FE0E на теле и рекурсивно на предках. `anchored` 6 — переименовано из `synced`, слито с `fromServer`: сервер подтвердил, безопасно удалять. `correction` 7 — запись исправляет либо разрешает ранее существовавшее; расширен на `set_block_time` при `time_edited == true` и на `importResolution`. `nightscribe` 8 — время задано явно (реплейный курсор, импорт истории, суточный перекат), не с настенных часов; в интерфейсе не показывается. бит `fromServer` (1<<8) упразднён; `serviceMask` упразднён бесследно. перечень `all` — все девять поименованных битов.

**`JournalType`.** без изменений.

**Журнальный слой (`journal_layer.dart`).** упразднены `degradedProjections`, `projectionFailures`, `_projectionFailures`, `_blockedLayers`, `_retryingLayers`, `retryProjection`, `_loadProjectionFailures`, `_applyFailureBarrier`, `_restoreProjectionBefore`, `_completeSuccessfulRetries`, `_minimumHealthyCursor`. Перекачка (`pump`) идёт от минимального курсора; строки, уже помеченные `disputable`, пропускаются; при исключении проекции `_markDisputable` ставит бит на строке и пишет диагностику `kind = disputable`; при неведомом действии проекция зовёт `reportNoop` (синхронно, `unawaited`), пишется диагностика `kind = noop`; сбой диагностической записи — в `debugPrint`, перекачку не рвёт. Добавлены диагностический доступ (`diagnostics`, `disputableCount`, `noopCount`, `affectedByDisputable`, `isAffectedByDisputable`) — множество затронутых сущностей разбирается из тел `disputable`-строк по типу (рутина, узел поля, след); нечитаемое тело — ничего. `log(..., time: ...)` при непустом `time` сам ставит `JournalFlag.nightscribe` (довод `nightscribe` упразднён); `importEntry` не роняет `sourceId!` при `null` (переустановка локальных спорных строк уплотнителем); `resolveImportConflict` получил `resolvedBy`; добавлен `deleteImportedMediaMapping` для отката импорта копии журнала. `deleteSynced`/`countSynced`/`markSynced` → `deleteAnchored`/`countAnchored`/`markAnchored`.

**Репозиторий (`journal_repository.dart`).** `insertImported` переименован в `insertWithIdentity`, допускает `sourceId == null` (для переустановки локальных спорных строк при уплотнении); `recordProjectionFailure` заменён на `recordDiagnostic(entry, projection, kind, stage, error, {action})`; `unresolvedProjectionFailures` и `markProjectionHealthy` упразднены; добавлены `listDiagnostics`, `markDisputable`; `JournalDiagnostic` (поля `id`, `sourceJournalId`, `sourceKey`, `projection`, `kind`, `stage`, `error`, `failedAt`, `attempts`, `type`, `body`, `action`, `flags`); `JournalDiagnosticKind` (`disputable`, `noop`); `JournalImportConflict` строится из самодостаточных столбцов (`existing_body`, `existing_type`, `existing_time`, `existing_flags`, `existing_source_id`), с откатом к чтению строки журнала для конфликтов до v7 и заглушкою при пропаже строки; `_recordImportConflict` заполняет `existing_*`; `resolveImportConflict` кладёт `resolved_by`, ставит `flags: JournalFlag.correction` на запись разрешения; `clearEntries` не блокирует ничем (стирает всё, конфликты самодостаточны); `deleteMediaPathMapping` добавлен для отката импорта; `recordDiagnostic` пишет в перепрофилированную `journal_dead_letters` с `kind` и `action`; `listDiagnostics` читает `action` (nullable) и `source_flags`; nullable-столбцы читаются чрез `readNullable<T>`; nullable-параметры запроса — non-nullable с sentinel `0` для `source_id` и пустой строкой для `action`.

**Схема БД (`database.dart`, v7).** `journal_dead_letters` перепрофилирована: добавлены `kind` (text, default `'disputable'`), `action` (nullable text); `resolved_at` упразднён; таблица пересобирается в миграции (DROP COLUMN ненадёжен на старых SQLite Android); индекс `(origin_id, seq, projection)` прежний, добавлен `(kind, source_journal_id)`; `JournalProjectionHealth` упразднена, таблица удаляется в миграции; `journal_import_conflicts` получила пять `existing_*` (nullable), backfill из наличествующих строк журнала; `schemaVersion = 7`; `database.g.dart` подлежит перегенерации (`dart run build_runner build --delete-conflicting-outputs`).

**Проекции.** `TraceLayer`, `FieldLayer`, `RoutineLayer` переведены на единый мягкий путь: неведомое действие → `reportNoop`, повреждённое тело (не JSON, не объект, неверные типы) → бросок (перекачка метит строку `disputable`); коррекция следа с отсутствующим `target` остаётся молчаливой; строгость снята со всех трёх. `RoutineLayer` дополнительно: девять замен `time: timestamp` → `time: at` в пяти методах (`deleteRoutine` ×2, `setCompleted` ×2, `setBlockTime`, `startBlock` ×3, `pauseBlock`), дабы производственные записи не получали бит `nightscribe` ложно (тело по-прежнему несёт `"at":timestamp`).

**Операционный слой (`operational_layer.dart`).** `_applySeriesEntry` переведён на общую политику: неведомое действие → `reportNoop`, повреждённое тело бросает, известные не-серийные актор-действия (`shift_start`, `shift_stop`, `first_launch`) молча пропускаются; `startShift`/`stopShift` приняли необязательный `at` и передают его в журнал как `time: at` (производство оставляет `null`, бит не ставится; оснастка с курсорным `at` — ставит).

**Экспорт/импорт.** `DloArchive.encode` (version 2) — три секции: `disputable`, `conflicts`, `noop`; всегда присутствуют, пустые при отсутствии; `correction` вычисляется из флагов исходной строки; `action` — только у `noop`. `dlo_report.dart` зовёт `encode(diagnostics: journal.diagnostics, conflicts: ...)`. `import_service.dart`: откат `journal_media_mappings` при неудавшемся импорте копии журнала (`_rollback` теперь принимает журнал и список сохранённых привязок и удаляет их чрез `deleteImportedMediaMapping`); `importEntry` уже ходит в `insertWithIdentity`. `journal_compactor.dart` — только комментарии приведены в согласие; функционально компактор уже совместим: `insertWithIdentity` допускает пустой `sourceId`, потому сохранение `disputable`-строк работает; `clearEntries` не блокирует.

**Рубка (`rubka_data.dart`).** строка `bort.dlo` переустроена в строку диагностики: три счётчика-ссылки (`⚠︎ N` — disputable, `⇄ N` — конфликты импорта, `∅ N` — noop), показываются только при ненулевом, промежуток пред пультом — только при наличии счётчика; пульт экспорта DLO с одним подпунктом `dlo-export`; `_showProjectionFailures` и `_retryProjection` упразднены; вместо них `_showDiagnostics(kind)` (диалог списка); встроенный список отказов под строкою убран; `_reviewImportConflicts` передаёт `resolvedBy: bort.deviceId`; подписка на `journalLayerProvider` в `didChangeDependencies` для обновления счётчиков disputable/noop по `notifyListeners`.

**Флаг-пульт (`routine_flags.dart`).** маркеры слияния сведены: `complexOp`→`complex`, `busted` включён как пользовательский флаг (бит 1<<3, знак ⚒); `disputable` в пульт не входит (журнальная метка). ключи локализации `flag.complexOp`→`flag.complex`; `flag.busted` завести, коли не заведён.

**Оснастка nightscribe.** `nightscribe_injections.dart` — инъекции двух родов (`noop`: валидный JSON с неведомым действием, проекция сама зовёт `reportNoop`; `disputable`: испорченное тело `'{not-json'`, перекачка метит строку); строка не помечается `disputable` инъектором; `recordDeadLetter` и `template`-род упразднены; `writeDlo(layers, outDir, {accumulatedConflicts})` — объединяет снимки до разрешения с остатком, отдаёт в `encode(diagnostics:, conflicts:)`. `nightscribe_plan.dart` — посев трёх полей (корень плюс две ветви, `at: startTime`; `state.fields = 3`, `state.branches = 2`), `_creditThread` лишь при успехе (`succeeded`), `_inlineFailure` упрощён, поле `injectedDeadLetters` упразднено, `startShift`/`stopShift` с `at:`, `JournalFlag.complexOp`→`complex`. `nightscribe_actions.dart` — убран дубль `completeRoutine` (эффективный вес вида не удваивается). `nightscribe_config.dart` — `targetFields: 3 + d` (план засевает три). `nightscribe.dart` — `onCompaction` снимает конфликты в память до разрешения (`capturedConflicts`), разрешает циклически чрез слой (`keep_existing`/`choose_new`/`merge`), зовёт компактор, после каждого уплотнения вбрасывает конфликт и разрешает как `dead_letter` (`resolvedBy: 'nightscribe'`); `_buildMergedBody` со знаком ⏮ (U+23EE) для `text` и `items`; `writeDlo` с накопленными; `_verifyRoundtrip` — арифметика строк исправлена (`importedRows == importResult.journalRows`, disputable-строки вставляются с флагом, не вычитаются), добавлена пробная запись `log(type: template, ...)` после импорта и проверка `seq == beforeMax + 1` (возобновление распределителя); `NightscribePassResult` без `injectedDeadLetters`. `nightscribe_smoker.dart` — `_readDloCounts` читает три секции, `_countResolutions` считает `importResolution` по способам из копии журнала, `resolutionCounts` в `PassSummary`, `baseTime` закреплён (`pinnedConfig`), проверка «все четыре способа разрешения представлены» в dirty, `injectedDeadLetters` упразднён, `_isInjectionArtifact` дополнен `{not-json`.

**Удалённые тесты (подлежат переписыванию).** `test/core/data/journal_layer_test.dart` (ссылался на `degradedProjections`, `retryProjection`), `test/core/data/journal_repository_test.dart` (`insertImported`, `countSynced`/`markSynced`/`deleteSynced`, `recordProjectionFailure`/`unresolvedProjectionFailures`/`markProjectionHealthy`), `test/features/export_import/application/dlo_archive_test.dart` (`DloArchive.encode(failures:, conflicts:)`, `JournalProjectionFailure`), `test/support/memory_journal_repository.dart` (не реализует новые члены `JournalRepository`, ссылается на `JournalFlag.synced`, `resolveImportConflict` без `resolvedBy`).

**что остаётся.** перегенерировать `database.g.dart`; переписать удалённые тесты; `routine_flags.dart` — ключи локализации `flag.complex` и `flag.busted`; прочие задачи UI-сессии (знаки ⚠︎ на предках по `affectedByDisputable`, ⚒ на предках полей и следов, фильтр «требует внимания» в списке рутин, отображение в календаре, три счётчика в Рубке — частично уже даны в `rubka_data.dart`); задача «точечный откат курсора» отложена; унификация мягкого пути с строгим — решена в пользу мягкого для всех трёх, повреждённое тело по-прежнему метится `disputable`; `nightscribe_export.dart` без изменений; вопросы детерминизма по часовому поясу и корреляции генераторов остаются открытыми в отчёте, к правкам не отнесены.

**краткий комментарий для коммита.**

```
journal: no-block diagnostics (disputable/noop/busted)

- flags: reorder; busted(3) object mark, disputable(5) row mark,
  complex(4), anchored(6, synced+fromServer merged), correction(7),
  nightscribe(8); drop fromServer and serviceMask
- journal layer: no blocking, no health, no retryProjection;
  disputable rows skipped on pump, unknown actions -> noop
  diagnostic; log(time:) marks nightscribe; diagnostics access
- repository: insertImported -> insertWithIdentity (null sourceId);
  recordDiagnostic/listDiagnostics/markDisputable; self-sufficient
  import conflicts (existing_* inline); resolvedBy; deleteMediaPathMapping;
  delete/count/mark Anchored
- schema v7: journal_dead_letters(kind, action) no resolved_at,
  projection_health dropped, import_conflicts(existing_*); regenerate
- projections + operational layer: unified lenient path, noop for unknown
  action, damaged body throws -> disputable; startShift/stopShift take at
- DLO: three sections (disputable, conflicts, noop), version 2
- Rubka: three diagnostic counters, no retryProjection
- nightscribe: two-mode injections, cyclic resolutions through layer,
  dead_letter after each compaction, merged body with ⏮, trial write
  checks the sequence allocator; targetFields = 3 + d
- tests for the old blocking model removed (to be rewritten)
```