# 03 Manage mode

Manage mode is for maintaining the current list's items. It shows **Export** and **Import**
buttons at the top (see [04-import-export.md](04-import-export.md)), then the
list of items.

### ITEM-01 Item list
Status: Implemented

All items are shown in loop order as rows. Each row shows a drag handle on
the left, the item title (with a *"Current"* marker on the active item and
its note count), and edit and delete buttons on the right.

When there are no items the list area shows
*"No items yet. Tap Add item to start this list."* Layout: DESIGN-08.

The active item is shown in bold with the *"Current"* marker.

### ITEM-06 Item count
Status: Implemented

Between the Export/Import buttons and the list, Manage mode shows how many
items are in the current list: *"0 items"*, *"1 item"*, *"5 items"*. It updates as
items are added or deleted.

### ITEM-02 Add item
Status: Implemented

The floating **+** button opens an **Add Item** dialog with a single-line text
field (focused) and **Cancel** / **Add** buttons.

Acceptance:
- **Add** with non-blank text trims it and appends a new item to the **end**
  of the loop, with a new ID (DATA-01) and no notes, then saves.
- If the loop was empty, the new item becomes active.
- Otherwise the active item does not change.
- Blank text, **Cancel**, or tapping outside adds nothing.

### ITEM-03 Rename item
Status: Implemented

The edit button opens an **Edit Item** dialog pre-filled with the current
title, with **Cancel** / **Save** buttons.

Acceptance:
- **Save** with non-blank text trims it and replaces the title, then saves.
  Notes and position are unchanged.
- Blank text, **Cancel**, or tapping outside leaves the title unchanged.

### ITEM-04 Delete item
Status: Implemented

The delete button asks *"Delete item?"*, naming the item and how many notes
will go with it, with **Cancel** and **Delete**. Only **Delete** removes the
item and its notes and saves. There is no undo.

Effect on the active item:
- Deleting an item other than the active one leaves the same item active.
- Deleting the active item makes the next item active, wrapping to the first
  if it was last.
- Deleting the only item leaves the loop empty.

### ITEM-05 Reorder items
Status: Implemented

Items are reordered by dragging the handle on the left of each row. The new
order is saved.

The active item stays the same item after a reorder: its index is adjusted to
follow it.

Acceptance:
- Given [A, B, C] with A active, dragging A to the end gives [B, C, A] with A
  still active.
- Given [A, B, C] with C active, dragging A to after B gives [B, A, C] with C
  still active.
