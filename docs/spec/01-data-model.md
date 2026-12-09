# 01 Data model and persistence

## Entities

### DATA-01 Item
Status: Implemented

An item has:

| Field | Type | Notes |
| --- | --- | --- |
| `id` | string | Unique within the loop (DATA-10). New items use the creation time in milliseconds since epoch, bumped if needed to stay unique. Seed items use `"1"`, `"2"`, `"3"`. Used as the widget key when reordering. |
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

The persisted state is the ordered set of lists and which list is current.
Each list holds its items plus `activeIndex`, the zero-based position of its
active item. See LIST-01 and DATA-11.

## Stored format

### DATA-04 JSON document
Status: Implemented

All state is stored as one JSON document. The same shape is used for local
storage, export and import. The current format is version 2, described in
DATA-11. Version 1, below, is still read: it describes a single list, and
its rules apply to each list in version 2.

```json
{
  "version": 1,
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
- `version` is described in DATA-09.

### DATA-05 Where data is stored
Status: Implemented

- **Android, iOS and desktop:** a file named `loopnotes_data.json` in the
  app's documents directory. It is written to `loopnotes_data.json.tmp`
  first and then renamed, so an interrupted save cannot leave a half-written
  file.
- **Web:** browser storage via `shared_preferences`, under the key
  `loopnotes_data`.

### DATA-06 Save after every change
Status: Implemented

The whole document is rewritten after every state change: cycling, adding,
editing, deleting or reordering items, adding or deleting notes, and import.
There is no explicit save action and no debouncing. Saves run one at a time
in the order the changes happened.

### DATA-07 First run and unreadable data
Status: Implemented

On startup, if there is no saved data, the app starts with one list named
**My list** holding three seed items, **Item 1**, **Item 2** and **Item 3**,
with no notes and the first one active.

If saved data exists but cannot be parsed, the app first keeps an untouched
copy of it (`loopnotes_data.unreadable-<millis>.json` next to the data file,
or the browser storage key `loopnotes_data.unreadable-<millis>` on web), then
starts with the seed items and tells the user where the copy is (APP-03). The
copy can be restored with Import.

### DATA-08 Active index on load
Status: Implemented

Whenever a document is read (startup or import), an `activeIndex` that is
missing, not a number or outside the list is replaced with `0`.

### DATA-09 Schema version
Status: Implemented

Documents are written with `"version": 2`. Documents with no `version` are
treated as version 1 (they come from older builds) and migrated (DATA-11). A document with a higher
version than the app supports is rejected as unreadable, so an older app never
silently drops fields it does not understand.

When the format changes, bump the version and add a migration from each older
version.

### DATA-10 Unique item IDs
Status: Implemented

When a document is read, any item whose `id` repeats an earlier item's gets a
suffix (`-1`, `-2`, …) until it is unique. The first occurrence keeps its ID.
