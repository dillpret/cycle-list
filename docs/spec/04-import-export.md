# 04 Import and export

Both actions sit at the top of Manage mode. They use the JSON document from
DATA-04.

## Export

### IO-01 Export via share sheet
Status: Implemented

Tapping **Export** builds the full JSON document (every list with its items,
notes and active item, and the current list) and opens the platform share sheet with that JSON as **plain
text**, with the subject *"Exported LoopNotes Data"*. The user chooses where
to send it (email, notes app, clipboard and so on).

No file is written. If sharing fails, a snackbar shows
*"Failed to export data."*

## Import

### IO-02 Choose import source
Status: Implemented

Tapping **Import** opens an **Import Data** dialog with three options:
**From File**, **From Clipboard** and **Cancel**. Cancel (or tapping outside)
does nothing.

### IO-03 Import from file
Status: Implemented

**From File** opens the system file picker filtered to `.json` files and reads
the chosen file's contents as UTF-8 text. This works on every platform,
including web. If the user cancels the picker, the import stops with
*"No valid data found to import."*

### IO-04 Import from clipboard
Status: Implemented

**From Clipboard** reads plain text from the clipboard. If there is no text
or it is blank, the import stops with *"No valid data found to import."*

### IO-05 Apply imported data
Status: Implemented

The text is parsed as the JSON document from DATA-04.

Acceptance:
- If parsing fails for any reason, nothing changes and a snackbar shows
  *"Failed to import data."*
- If it parses, the app shows an import dialog (IO-07) saying what was found,
  with **Cancel**, **Replace everything** and **Add as new**. **Cancel**
  changes nothing.
- On **Replace everything**, **all** current lists, items and notes are
  replaced by the imported ones (no merge), using the rules in DATA-08 and DATA-10, the data
  is saved, and a snackbar shows *"Import successful!"*

### IO-06 Round trip
Status: Implemented

Text produced by Export, imported via clipboard or as a `.json` file, restores
the same items, notes, order and active item.
