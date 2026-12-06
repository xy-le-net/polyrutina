# Примеры

Примеры отражают текущие сериализованные контракты и целевые тесты. Это
иллюстративные входные данные и ожидаемые результаты, а не обещание, что
каждое действие интерфейса имеет такое же текстовое представление.

## Импорт одной рутины с контрольным списком и геоточкой

Архив содержит запись `data.json` с метаданными рутины и может содержать
связанные файлы в каталоге `media/`:

```json
{
  "routines": [
    {
      "schema": 1,
      "source_device": "device",
      "source_first_run": 12,
      "source_routine_id": 34,
      "name": "Inspect pump",
      "notice_before_sec": 0,
      "notice_set": true,
      "field_parents": [5],
      "traces": [
        {
          "kind": "checklist",
          "slot": "prep",
          "items": [
            {"text": "Inspect connections", "done": true}
          ],
          "files": [
            {"kind": "geo", "name": "", "lat": 10.5, "lon": -20.25}
          ]
        }
      ]
    }
  ]
}