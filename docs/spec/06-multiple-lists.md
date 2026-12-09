# 06 Multiple lists

## Summary

The user can keep several separate loops ("lists"), for example one for
people to call and one for gym routines, and switch between them. Each list
has its own items, notes and active item.

## Changes to existing behaviour

- DATA-03, DATA-04: the stored document holds several lists (format version 2).
- VIEW-*, ITEM-*: View and Manage work on the **current list** only.
- ITEM-06: the count is for the current list.
- IO-05: import can add lists instead of replacing everything (IO-07).
- APP-01: the app bar shows the current list's name instead of "LoopNotes".

## Requirements

### LIST-01 Lists
Status: Implemented

A list has an ID, a name (non-blank after trimming), an ordered set of items
and its own active item. There is always at least one list. Exactly one list
is current; View and Manage show only the current list. The current list is
saved, so the app reopens on it.

### LIST-02 Switch list
Status: Implemented

The app bar title shows the current list's name with a drop-down arrow.
Tapping it opens a sheet titled **Lists** with the list count, every list in
order (name, item count, a marker on the current one) and a **New list** row.

Acceptance:
- Tapping a list makes it current and closes the sheet.
- The new current list shows its own active item, exactly as it was last left.

### LIST-03 Create list
Status: Implemented

**New list** (in the sheet or the app bar menu) asks for a name. A non-blank
name creates an empty list at the end and makes it current. Blank or Cancel
does nothing.

### LIST-04 Rename list
Status: Implemented

**Rename list** in the app bar menu renames the current list. Blank or Cancel
does nothing.

### LIST-05 Delete list
Status: Implemented

**Delete list** in the app bar menu asks *"Delete list?"*, naming the list and
how many items will go with it. **Delete** removes the list with all its items
and notes and makes the next list current (or the previous one if it was
last).

Acceptance:
- When only one list exists, **Delete list** is disabled; the last list can't
  be deleted.

### LIST-06 Reorder lists
Status: Implemented

In the Lists sheet, lists can be dragged by their handle to change their
order. The order is saved. The current list doesn't change.

## Data changes

### DATA-11 Version 2 document
Status: Implemented

```json
{
  "version": 2,
  "activeListId": "1765281600000",
  "lists": [
    {
      "id": "1765281600000",
      "name": "My list",
      "activeIndex": 0,
      "items": [ { "id": "...", "title": "...", "notes": [] } ]
    }
  ]
}
```

- Each list object uses the same `activeIndex` and `items` rules as a version
  1 document (DATA-04, DATA-08, DATA-10). `id` and `name` are required.
- `lists` must contain at least one list.
- An `activeListId` that is missing or matches no list selects the first list.
- Duplicate list IDs are made unique the same way as item IDs (DATA-10).

Migration: a version 1 document (or one with no `version`) is read as a single
list named **My list** with ID `list-1`. It is written back as version 2 on
the next change. First-run seed data is the same: one list, **My list**, with
Item 1 to Item 3.

## Import

### IO-07 Import as new lists
Status: Implemented

After a document parses (IO-05), the import dialog says how many lists and
items it holds and offers **Cancel**, **Replace everything** and
**Add as new**.

Acceptance:
- **Add as new** appends every imported list after the existing ones, gives
  any list whose ID is already taken a new ID, makes the first imported list
  current, and leaves existing lists untouched.
- **Replace everything** behaves as IO-05 did: all lists are replaced.
- A version 1 export (one loop) imports as one list named **My list**.

## Open questions

- Moving or copying an item between lists is not supported yet.
