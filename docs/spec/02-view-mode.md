# 02 View mode

View mode is the default tab. It shows the current list's active item and
its notes.

### VIEW-01 Empty loop
Status: Implemented

When the current list has no items, View mode shows the empty state in
DESIGN-06.

### VIEW-02 Active item header
Status: Implemented

The active item's title is shown centred at the top in large text (24 pt),
with **Previous** and **Next** buttons beneath it. The two buttons are the
same width and together span the content width, with **Previous** (left
chevron) on the left and **Next** (right chevron, after the label) on the
right.

### VIEW-03 Cycle to next item
Status: Implemented

Tapping **Next** makes the next item in list order active. From the last item
it wraps to the first.

Acceptance:
- Given items [A, B, C] with B active, tapping Next makes C active.
- Given C active, tapping Next makes A active.
- With one item, tapping Next keeps it active.
- The new active index is saved (DATA-06).

### VIEW-04 Cycle to previous item
Status: Implemented

Tapping **Previous** makes the previous item active. From the first item it
wraps to the last. Saved as in VIEW-03.

### VIEW-05 Notes list
Status: Implemented

Below the buttons, a **Notes** heading (with the note count) is shown with an
**Add note** button on the
right. Under it, the active item's notes are listed newest first. Each note
shows:
- its full text, wrapped and selectable (VIEW-09);
- its timestamp in local time as `YYYY-MM-DD HH:MM`, for example
  `2025-02-10 20:40` (no seconds or fractions);
- a copy button and a delete (bin) button.

If the active item has no notes, the notes area shows the hint in DESIGN-06.
Layout and styling: DESIGN-05 and DESIGN-07.

The whole View screen, including the header and buttons, scrolls together.

### VIEW-06 Add note
Status: Implemented

Tapping **Add note** opens an **Add Note** dialog with a multi-line
text field (focused) and **Cancel** / **Add** buttons.

Acceptance:
- **Add** with non-blank text trims it, creates a note stamped with the
  current time, inserts it at the top of the active item's notes, saves, and
  closes the dialog.
- **Add** with blank text closes the dialog and adds nothing.
- **Cancel** or tapping outside the dialog adds nothing.

### VIEW-07 Delete note
Status: Implemented

Tapping a note's delete button asks *"Delete note?"* with **Cancel** and
**Delete**. Only **Delete** removes the note and saves. There is no undo.

### VIEW-08 Notes cannot be edited
Status: Implemented

There is no way to change a note's text or timestamp after creation.

### VIEW-09 Copy note text
Status: Implemented

Note text can be selected (long-press or drag) and copied with the platform's
usual selection menu. Each note also has a copy button that puts the whole
note text on the clipboard and shows *"Note copied"*.
