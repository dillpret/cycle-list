# 01 Data model and persistence

## Entities

### DATA-01 Item
Status: Implemented

An item has:

| Field | Type | Notes |
| --- | --- | --- |
| `id` | string | Unique within the loop. New items use the creation time in milliseconds since epoch. Seed items use `"1"`, `"2"`, `"3"`. Used as the widget key when reordering. |
| `title` | string | Non-empty after trimming whitespace. |
| `notes` | list of Note | Newest first. May be empty. |

### DATA-02 Note
Status: Implemented

A note has:

| Field | Type | Notes |
| --- | --- | --- |
| `text` | string | Non-empty after trimming. May contain line breaks. |
| `timestamp` | date-time | Set to the device's current time when the note is created. Never changed afterwards. |

Notes have no ID of their own. They are identified by position within their
item.

### DATA-03 App state
Status: Implemented

The persisted state is the ordered list of items plus `activeIndex`, the
zero-based position of the active item in that list.

## Stored format

### DATA-04 JSON document
Status: Implemented

All state is stored as one JSON document. The same shape is used for local
storage, export and import.

```json
{
  "activeIndex": 0,
  "items": [
    {
      "id": "1739212345678",
      "title": "Call Mum",
      "notes": [
        { "text": "Talked about the trip", "timestamp": "2025-02-10T20:40:32.000" }
      ]
    }
  ]
}
```

Rules:
- `timestamp` is written with Dart's `toIso8601String()` on a local time, so
  it has no time zone suffix.
- When reading, `activeIndex` defaults to `0` if absent and `notes` defaults
  to an empty list if absent.
- `id`, `title`, `text` and `timestamp` are required. If any is missing or
  malformed, the whole document fails to parse.
- There is no schema version field. Adding one is recommended before the
  format changes (see known-issues.md, KI-10).

### DATA-05 Where data is stored
Status: Implemented

- **Android, iOS and desktop:** a file named `loopnotes_data.json` in the
  app's documents directory.
- **Web:** browser storage via `shared_preferences`, under the key
  `loopnotes_data`.

### DATA-06 Save after every change
Status: Implemented

The whole document is rewritten after every state change: cycling, adding,
editing, deleting or reordering items, adding or deleting notes, and import.
There is no explicit save action and no debouncing.

### DATA-07 First run and unreadable data
Status: Implemented

On startup, if there is no saved data, or the saved data cannot be parsed, the
app starts with three seed items, **Item 1**, **Item 2** and **Item 3**, with
no notes and the first one active. The seed state is not saved until the next
change, at which point it overwrites whatever was stored (KI-06).

### DATA-08 Active index on load
Status: Implemented

On startup `activeIndex` is taken from saved data as-is, without checking that
it is within the list (KI-07). On import it is checked (IO-05).
