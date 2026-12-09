# 00 Overview

## Purpose

LoopNotes is a single-user app for **rotating through a short list of things
and keeping notes against each one**. The user keeps a looped list of items
(for example people to check in with, gym routines, study topics or projects).
One item is "active" at a time. The user steps forward or backward through the
loop and records timestamped notes on whichever item is active.

The app was originally called *cycle list*, which is still the name of the
repository and the Flutter package (`cycle_list`). Every user-visible name
(Android label, web title and manifest, iOS bundle name, desktop window
titles) is **LoopNotes**.

## Core concepts

| Term | Meaning |
| --- | --- |
| **Item** | An entry in the loop. Has a title and its own list of notes. |
| **Loop** | The ordered list of all items. Navigation wraps around at both ends. |
| **Active item** | The single item currently shown in View mode. Persisted across launches. |
| **Note** | A free-text entry attached to one item, stamped with the time it was created. |
| **View mode** | Tab for working through the loop: see the active item, move next/previous, add and delete notes. |
| **Manage mode** | Tab for maintaining the loop: add, rename, delete and reorder items; import and export data. |

The user can keep several loops, called **lists** (06-multiple-lists.md).
There is no sync between devices. Data can be backed up by export and import
or to Google Drive (07-google-drive-backup.md).

## App shell

### APP-01 Single screen with two tabs
Status: Implemented

The app shows one screen whose app bar shows the current list's name
(LIST-02) and a menu of list actions, with a bottom navigation bar
containing two tabs: **View** (eye icon) and **Manage** (list icon).

Acceptance:
- Tapping a tab switches the body between View mode and Manage mode.
- The selected tab is not persisted. The app always opens on **View**.

### APP-02 Floating add button in Manage mode only
Status: Implemented

A floating action button with a **+** icon is shown only while the Manage tab
is selected. Tapping it opens the Add Item dialog (ITEM-02).

### APP-03 Load data on startup
Status: Implemented

On launch the app loads saved data (DATA-04). Until loading completes the
item list is empty, so View mode briefly shows its empty state.

If saved data could not be read (DATA-07), a snackbar tells the user and names
where the unreadable copy was kept.

### APP-04 Theme
Status: Implemented

The app uses the default Material theme with a blue primary swatch. There is
no dark mode or user-selectable theme.

## Platforms

| Platform | State |
| --- | --- |
| Android | Primary target. App label **LoopNotes**, application ID `com.dillon.loopnotes`, launcher icon from `assets/icon/icon.png`. |
| Web | Builds and runs; data stored in browser storage. |
| iOS, macOS, Windows, Linux | Flutter scaffolding present, not customised (no icons, default names). Not known to be tested. |

## Out of scope today

Not supported in the current build: moving items between lists, editing a note, search,
reminders or notifications, cloud sync and undo.

## Code layout and tests

| Path | Contents |
| --- | --- |
| `lib/src/models.dart` | `Note`, `ListItem`, `LoopData`: parsing, validation, JSON |
| `lib/src/storage.dart` | File, browser and in-memory storage (DATA-05) |
| `lib/src/loop_controller.dart` | All state changes; the UI only calls this |
| `lib/src/format.dart` | Timestamp and count formatting |
| `lib/main.dart` | Widgets and dialogs |
| `test/` | Unit and widget tests, named after requirement IDs |
