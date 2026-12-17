16.12 UI-wrx agent.
**итог.** работа шла по списку рутин, блоку рутины, мозаикам и пультам, попутно — по рубке и просмотру медиа; ниже перечень изменённых файлов и что именно в них сделано.

- `lib/features/routines/presentation/routines_tab.dart` — видимость корзин разведена на независимые переключатели, тумблер сворачивания перенесён в правый нижний угол, фильтры стали подпультом на долгом нажатии с подписями, подпульт пересобирается по уведомлению слоя (`rebuildOn`, `subsBuilder`).
- `lib/features/routines/presentation/routine_plate.dart` — индикаторы следов: по одному чипу на каждый присутствующий вид в одну строку; иконка чек-листа приведена к пульту слота; время у тикера переставлено относительно пульта по режиму руки.
- `assets/i18n.json` — ключи подписей подпульта в четырёх языках словаря.
- `lib/features/routines/presentation/routine_block_view.dart` — исправлен порядок сборки мозаик (из-за него пропадали пульты слотов), вертикальная мозаика в `bodyTrailing`, горизонтальная мозаика сводных пультов после текстового следа, действия следов разложены на отдельные плитки.
- `lib/features/routines/presentation/trace_field.dart` — удалён ставший ненужным `TraceFieldActions`.
- `lib/shared/presentation/pults/pult_mosaic.dart` — переписан: складывание по свободному месту, без `stackLimit`, при переполнении продолжение в направлении ориентации.
- `lib/shared/presentation/pults/pult_sheet.dart` — параметр `closeOnSelect`; по умолчанию лист не закрывается по выбору, закрытие — по касанию вне подпульта.
- `lib/shared/presentation/widgets/block.dart` — слот `bottomStrip`, замер высоты тела и ограничение высоты боковой колонки; блок стал `StatefulWidget`.
- `lib/features/export_import/presentation/rubka_data.dart` — строка «журнал» с пультом «перечитать» (удалить и сжать — его подпульты), строка «медиа» в том же виде, список медиа сеткой от одной до трёх колонок с `LinkText` «ок» внизу.
- `lib/features/export_import/presentation/report.dart` — рассылка в экспорте копии обёрнута в `try/catch`, как в экспорте среза.
- `lib/features/traces/presentation/screens/media_viewer.dart` — ограничение индекса одиночного файла, обновление длительности аудио, цвет имени файла, верный исходный индекс при удалении.
- `lib/features/traces/presentation/trace_media_row.dart` — группировка по эффективному виду (по расширению), согласованная с просмотрщиком.

**диагностика.** найдена причина пропажи пультов слотов (мозаика строилась до наполнения списка плиток); выяснено, что «invalid argument» в экспорте копии — всплывшая ошибка рассылки, поскольку в срезе тот же вызов обёрнут в `try/catch`, а в копии — нет; расследована дата-заглушка списка медиа (`trace.id` при отсутствии рутины и файла — даёт январь 1970).

**не сделано.** призраки в медиа (замена даты-заглушки на группу «без даты», поиск владельца среди полей, пометка отсутствующего файла) отложены по вашему слову. замечу также, что в `ADR.md` и `LIBRARY_MAP.md` из исходного контекста остались маркеры конфликта слияния (`<<<<<<< HEAD` / `=======` / `>>>>>>> ui_wrx`); их не трогали.

**комментарий для коммита.**

```
Routine list and slot UI overhaul; media and export fixes

- routines list: independent visibility filters, collapse toggle in the
  bottom-right corner, labeled filter sub-pult on long press, live
  rebuild on selection
- routine plate: one chip per present trace/media kind, checklist icon
  from the slot pult, timer time placed by handedness
- routine block: vertical pult mosaic in the trailing column, horizontal
  summary mosaic under the trace field, trace actions split into tiles,
  mosaic build order fixed
- pult mosaic: folds by available space, no stackLimit, overflow
  continues along the axis
- pult sheet: stays open on selection until an outside tap
- block: bottomStrip slot, trailing column capped to body height
- rubka data: journal row with reload pult (delete/compress as
  sub-pults), media row in the same form, media list grid with OK
- export copy: share failure is non-fatal
- media viewer and media row: index clamp, audio duration refresh,
  file name color, effective kind by extension
- i18n: filter labels in ru/en/la/zh
```