# Журнальные операции (JOURNOPS.md)

## Формат записи в журнале

## Операции

### 2. Операции Routine (через RoutineAccess)

### 3. Операции Trace (через TraceAccess)

### 4. Field Operations (через FieldLayer)

### 5. Operational Layer (Shift & Series) Entries

### 6. Import Operations (через ImportService)

### 7. Dead Letter & Conflict Entries

Специальные записи, сделанные journal layer при сбое projections или конфликтах импорта.

| Операция | Формат тела | Обстоятельства |
|---|---|---|
| **projection_failure** | `{"action": "projection_failure", "projection": "...", "stage": "apply", "error": "...", "failed_at": ..., "disputed": ...}` | При применении записи журнала завершается неудачей; записывается в `journal_dead_letters` и `journal_projection_health` |
| **import_conflict** | `{"action": "import_conflict", "existing_body": "...", "incoming_body": "...", "keys": [...], "times": [...], "flags": [...], "types": [...], "created_at": ...}` | При обнаружении конфликта импорта; записывается в `journal_import_conflicts` |

**Флаговый режим**:
- Записи, помеченные `JournalFlag.disputable` (`1 << 3`), записываются в DLO (Dead Letter Office), но не блокируют и не деградируют projection; курсор переходит через пропущенную строку.
- Неопровержимыеfailures помечают projection как деградированный и приостанавливают его.

### 8. Journal Compaction

Сама по себе compaction не пишет записи в журнал, но перестраивает журнал из состояния layer'ов. Она:
- Отказывается, пока не решены projection failures или import conflicts
- Сбрасывает счетчик последовательностей только с `max(seq) + 1`
- Не повторно использует значения последовательностей и не сбрасывает счетчик origin

---
*Это русский перевод файла JOURNOPS.md. Английская версия содержит ссылку на этот файл под заголовочным текстом.*
Эти записи пишутся во время импорта архива.

| Операция | Формат тела | Обстоятельства |
|---|---|---|
| **import_routine** | `{"action": "import_routine", "key": "...", "name": "...", "flags": ..., "scheduled_at": ..., "notice_set": ..., "completed": ..., "field_parents": [...], "blocks": [...]}` | При импорте рутины из архива |
| **import_field_node** | `{"action": "import_field_node", "name": "...", "is_root": ..., "parents": [...], "attachments": [...]}` | При импорте field node |
| **import_trace_text** | `{"action": "import_trace_text", "slot": "...", "text": "...", "parents": [...], "field_parents": [...]}` | При импорте текстовой трассы |
| **import_trace_checklist** | `{"action": "import_trace_checklist", "slot": "...", "items": [...], "parents": [...], "field_parents": [...]}` | При импорте чек-листа трассы |
| **import_trace_file** | `{"action": "import_trace_file", "object_id": ..., "slot": "...", "file": {"kind": "...", "path": "...", "name": "..."}}` | При импорте медиа-файла |
| **import_resolution** | `{"action": "resolve_import_conflict", "resolution": "keep_existing"\|"choose_new"\|"merge"\|"dead_letter", "origin_key": "...", "seq": ..., "source_id": ..., "time": ..., "flags": ..., "body": ...}` | При разрешении конфликта импорта; записывается как `JournalType.importResolution` |
Эти записи напрямую пишутся OperationalLayer при изменении данных shift или series.

| Операция | Формат тела | Обстоятельства |
|---|---|---|
| **startShift** | `{"action": "shift_start", "field_id": ...}` | При запуске shift |
| **stopShift** | `{"action": "shift_stop", "field_id": ...}` | При остановке shift |
| **period_month** (series month) | `{"action": "period_month", "kind": "shift"\|"bort", "field_id": ..., "year": ..., "month": ..., "days": {day: value, ...}}` | При записи месячных данных series shift/bort;triggered by applySeriesMonth/_logSeriesMonth |
| **first_launch** | `{"action": "first_launch"}` | Маркер первого запуска приложения |
| Операция | Формат тела | Обстоятельства |
|---|---|---|
| **createField / createNode** | `{"action": "create", "name": "...", "parents": [...], "is_root": ...}` | При создании нового поля или узла |
| **renameNode** | `{"action": "rename", "name": "..."}` | При переименовании field node |
| **attachNode** | `{"action": "attach", "id": ..., "parent": ...}` | При.attach узла к родителю |
| **detachNode** | `{"action": "detach", "id": ..., "parent": ...}` | При.detach узла от родителя |
| **deleteNode** | `{"action": "delete", "id": ..., "reparent": ...}` | При удалении узла (reparents children) |
Вызываются из trace layer и в конечном счете вызывают `journal.log()`.

| Операция | Формат тела | Обстоятельства |
|---|---|---|
| **createText** | `{"action": "create_text", "slot": "...", "text": "...", "parents": [..], "field_parents": [..]}` | При создании текстовой трассы |
| **createChecklist** | `{"action": "create_checklist", "slot": "...", "items": ["...", ...], "parents": [..], "field_parents": [..]}` | При создании чек-листа трассы |
| **updateItems** | `{"action": "update_items", "trace_id": ..., "items": [{"text": "...", "done": ...}, ...]}` | При обновлении пунктов чек-листа |
| **attachFile** | `{"action": "attach_file", "object_id": ..., "slot": "...", "file": {"kind": "...", "path": "...", "name": "...", "lat": ..., "lon": ..., "acc": ...}}` | При прикреплении медиа-файла к трассе |
Вызываются из routine layer и в конечном счете вызывают `journal.log()`.

| Операция | Формат тела | Обстоятельства |
|---|---|---|
| **createRoutine** | `{"action": "create", "source_key": "...", "field_parents": [..], "flags": .., "scheduled_at": .., "notice_before_sec": ...}` | При создании новой рутины |
| **renameRoutine** | `{"action": "rename", "name": "..."}` | При изменении названия рутины |
| **deleteRoutine** | `{"action": "delete", "id": ...}` | При удалении рутины (отмечает tombstone) |
| **restoreRoutine** | `{"action": "restore", "id": ...}` | При восстановлении удаленной рутины |
| **setFlags** | `{"action": "set_flags", "flags": ...}` | При изменении флагов рутины |
| **setSchedule** | `{"action": "set_schedule", "scheduled_at": ...}` | При установке/изменении графика рутины |
| **setNotice** | `{"action": "set_notice", "seconds": ...}` | При установке таймаута уведомления |
| **clearNotice** | `{"action": "clear_notice"}` | При сбросе уведомления |
| **attachToField** | `{"action": "attach_to_field", "field_id": ...}` | При привязке рутины к полю узла |
| **detachFromField** | `{"action": "detach_from_field"}` | При откреплении рутины от поля |
| **setCompleted** | `{"action": "set_completed", "completed": ...}` | При изменении статуса завершения рутины |
| **setBlockTime** | `{"action": "set_block_time", "kind": "...", "seconds": ..., "time_edited": ...}` | При редактировании таймера блока |
| **toggleBlock** | `{"action": "toggle_block", "kind": "...", "mutex": ..., "mutex_slots": ...}` | При запуске/паузе блока |
| **pauseBlock** | `{"action": "pause_block", "kind": ...}` | При паузе блока |
| **duplicateRoutine** | `{"action": "duplicate_routine", "copy_prefix": "...", "created_at": ...}` | При дублировании рутины (по умолчанию системное время для `created_at`) |
### 1. `JournalLayer.log()`

**Описание**: Добавляет общую запись в журнал. Это фундаментальная операция, вызываемая всеми feature layer'ами.

**Сигнатура**:
```dart
Future<int> log({
  required int type,
  String body = '{}',
  int flags = 0,
  int? time, // опционально; переопределяет системный таймстамп
})
```

**Обстоятельства**: Вызывается всеми мутирующими операциями при необходимости записать событие. Производственные вызовы оставляют `time` пустым и получают текущее время; тестовые верстки/replay передают свое историческое `time`.

**Пример тела**:
```json
{"action": "create", "name": "Новая Рутина"}
```
Каждая запись журнала хранится в таблице SQLite `journal` со следующей схемой:

| Поле | Тип | Описание |
|---|---|---|
| `id` | `INTEGER` | Автоинкрементный локальный идентификатор строки; ключевая точка локального порядка и курсор projections |
| `origin_id` | `INTEGER` | Ссылка на строку `journal_origins`, владеющую этой записью |
| `origin_key` | `TEXT` | UUID-строка, идентифицирующая линию базы данных; рендерится как `origin_key.seq` для портативной идентичности события |
| `seq` | `INTEGER` | Целочисленное номер последовательности, отображается как 20 десятичных цифр с ведущими нулями (`seq.toString().padLeft(20, '0')`) |
| `time` | `INTEGER` | Unix-таймстамп в секундах. Может быть переопределен через `journal.log(time: at)`; производственный код оставляет его пустым и получает `DateTime.now().millisecondsSinceEpoch ~/ 1000` |
| `flags` | `INTEGER` | Битовая маска значений `JournalFlag`, сохраняется с записью |
| `type` | `INTEGER` | Идентификатор типа события из `JournalType` (trace=0, routine=1, actor=3, fieldNode=5, template=6, importResolution=7) |
| `body` | `TEXT` | JSON-encoded данные, специфичные для операции |

Немедкая идентичность события — `origin_key.seq` (разделитель точка, seq — 20-значный нулевой последовательности). Производственный код использует системное время по умолчанию, если historical timestamp не передается явно для replay.
Этот документ перечисляет все операции записи записей в журнал с описанием формата и обстоятельств.
# Журнальные операции (JOURNOPS.md)
## Формат записи в журнале

## Операции

### 1. `JournalLayer.log()`

**Описание**: Добавляет общую запись в журнал. Это фундаментальная операция, вызываемая всеми feature layer'ами.

**Сигнатура**:
```dart
Future<int> log({
  required int type,
  String body = '{}',
  int flags = 0,
  int? time, // опционально; переопределяет системный таймстамп
})
```

**Обстоятельства**: Вызывается всеми мутирующими операциями при необходимости записать событие. Производственные вызовы оставляют `time` пустым и получают текущее время; тестовые верстки/replay передают свое историческое `time`.

**Пример тела**:
```json
{"action": "create", "name": "Новая Рутина"}
```
Каждая запись журнала хранится в таблице SQLite `journal` со следующей схемой:

| Поле | Тип | Описание |
|---|---|---|
| `id` | `INTEGER` | Автоинкрементный локальный идентификатор строки; ключевая точка локального порядка и курсор projections |
| `origin_id` | `INTEGER` | Ссылка на строку `journal_origins`, владеющую этой записью |
| `origin_key` | `TEXT` | UUID-строка, идентифицирующая линию базы данных; рендерится как `origin_key.seq` для портативной идентичности события |
| `seq` | `INTEGER` | Целочисленное номер последовательности, отображается как 20 десятичных цифр с ведущими нулями (`seq.toString().padLeft(20, '0')`) |
| `time` | `INTEGER` | Unix-таймстамп в секундах. Может быть переопределен через `journal.log(time: at)`; производственный код оставляет его пустым и получает `DateTime.now().millisecondsSinceEpoch ~/ 1000` |
| `flags` | `INTEGER` | Битовая маска значений `JournalFlag`, сохраняется с записью |
| `type` | `INTEGER` | Идентификатор типа события из `JournalType` (trace=0, routine=1, actor=3, fieldNode=5, template=6, importResolution=7) |
| `body` | `TEXT` | JSON-encoded данные, специфичные для операции |

Немедкая идентичность события — `origin_key.seq` (разделитель точка, seq — 20-значный нулевой последовательности). Производственный код использует системное время по умолчанию, если historical timestamp не передается явно для replay.

Этот документ перечисляет все операции записи записей в журнал с описанием формата и обстоятельств.