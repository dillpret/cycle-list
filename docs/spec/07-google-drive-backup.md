# 07 Google Drive backup

## Summary

The user links **one backup file in Google Drive** once, using Android's
system file picker. LoopNotes then keeps that file up to date automatically
with a full backup. There is no Google sign-in and no Google Cloud project:
the Drive app does the uploading, and Drive keeps the file's version history.

This follows the approach used in Glossanotum (its spec 05). Nothing in the
code is Drive specific: any document provider in the picker works (a folder
on the phone, Dropbox), but the UI names Google Drive.

It is a backup, not sync: one phone writes the file; any phone can restore
from it.

## Changes to existing behaviour

- Manage mode gains a backup panel between the Export/Import buttons and the
  item list.
- Restore and linking an existing file reuse the import dialog (IO-05, IO-07).

## Requirements

### DRIVE-01 Availability and status
Status: Implemented

The backup panel appears on **Android** only; elsewhere it is hidden and
Export/Import still work.

When no file is linked it says *"Back up to Google Drive"* with a short
explanation and two buttons: **Create backup file** and **Use existing file**.

When a file is linked it shows *"<file name> in <provider>"* ("Google Drive"
for Drive's document provider, "This device", "Downloads", or the provider's
ID) and one status line:

| State | Status line |
| --- | --- |
| Up to date | *"Backed up YYYY-MM-DD HH:MM"* (or *"Not backed up yet"*) |
| Changes not yet written | *"Changes waiting to back up"* |
| Writing | *"Backing up…"* |
| Failed | *"Backup file not reachable"* or *"Could not write the backup file"* |

Buttons: **Back up now** (or **Choose file again** when the file is not
reachable) and **Restore**; a menu with **Choose another file** and
**Stop backing up**.

### DRIVE-02 Link a file
Status: Implemented

- **Create backup file** opens the system *create document* picker with the
  name `LoopNotes backup.json`. The user chooses Google Drive and a folder.
  The app keeps a persistent read/write permission for that file and writes a
  first backup straight away.
- **Use existing file** (and **Choose another file** / **Choose file again**)
  opens the *open document* picker and reads the file before linking it:
  - If it holds LoopNotes data, the app asks *"Restore from this backup?"*
    with **Cancel**, **Keep my data**, **Replace everything** and
    **Add as new**. **Keep my data** links the file and overwrites it with the
    current data; the other two apply the backup (IO-07) and then link and
    write. **Cancel** links nothing.
  - Otherwise the app asks *"Use this file?"*, warning that it will be
    replaced. Confirming links it and writes a backup.
- Linking a different file releases the permission for the old one.

### DRIVE-03 Automatic backup
Status: Implemented

Every saved change marks the backup as pending. A backup runs **2 minutes
after the last change** (each change restarts the wait), and **straight away
when the app goes to the background** if anything is pending. Only one backup
runs at a time. Automatic backups never show prompts.

The link, last backup time and pending flag are kept on the device
(`shared_preferences` key `drive_backup`), so a pending backup survives the
app being closed.

### DRIVE-04 Back up now and write safety
Status: Implemented

**Back up now** writes immediately. Every backup writes the full JSON document
(DATA-11, the same as Export), replacing the file's contents, then reads the
file back and compares it with what was written. Any mismatch or I/O error
marks the backup as failed, keeps it pending, and shows the error; the next
change, app pause or **Back up now** tries again. Local data is never affected
by a failed backup.

### DRIVE-05 Restore
Status: Implemented

**Restore** reads the linked file and goes through the import dialog (IO-07):
**Cancel**, **Replace everything** or **Add as new**.

### DRIVE-06 Lost file and unlinking
Status: Implemented

If the file was deleted or moved, or the permission was lost, the status shows
*"Backup file not reachable"* and offers **Choose file again**; changes stay
pending. **Stop backing up** releases the permission and stops automatic
backups. The file itself is left in Drive.

## Design

Android side (`MainActivity.kt`), method channel `loopnotes/backup_file`:

| Method | Behaviour |
| --- | --- |
| `create {name, mime}` | `ACTION_CREATE_DOCUMENT`, takes a persistable read+write grant, returns `{uri, name, authority}` or null if cancelled |
| `open {}` | `ACTION_OPEN_DOCUMENT`, same result |
| `write {uri, text}` | Overwrites the file (`"wt"` mode, UTF-8) on a background thread |
| `read {uri}` | Reads the file as UTF-8 on a background thread |
| `release {uri}` | Releases the persistable grant |

Errors come back as `ENOENT` (file gone), `EPERM` (permission lost) or `EIO`.

Dart side: `lib/src/backup_file.dart` (the channel), `lib/src/drive_backup.dart`
(link, scheduling, write and verify). Tests use a fake bridge and manual
timers.

## Data changes

None to the document format.

## Open questions

- An overwrite guard (Glossanotum's R-DRIVE-07) that refuses to overwrite a
  much larger backup, for example from a fresh install.
- A status icon in the app bar.
