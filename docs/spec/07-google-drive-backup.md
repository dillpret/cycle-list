# 07 Google Drive backup

## Summary

The user can sign in with their Google account and back up all LoopNotes data
to a file in their own Google Drive, manually or automatically, and restore
from it.

## Changes to existing behaviour

- Manage mode gains a Google Drive card between the Export/Import buttons and
  the item count.
- The Android app now requests the `INTERNET` permission.
- Restore reuses the import dialog (IO-05, IO-07).

## Requirements

### DRIVE-01 Availability
Status: Implemented

Drive backup is offered only on **Android**, and only when the build has a
Google OAuth web client ID configured (`lib/src/drive_config.dart` or
`--dart-define=GOOGLE_SERVER_CLIENT_ID=...`). Otherwise the Drive card is not
shown and nothing else changes. Setup steps: `docs/google-drive-setup.md`.

### DRIVE-02 Sign in and out
Status: Implemented

When signed out, the card shows *"Back up to Google Drive"* with **Sign in**.
Sign in uses the system Google account picker, then asks for permission to
*see, edit, create and delete only the specific Google Drive files you use
with this app* (`drive.file` scope).

When signed in, the card shows the account email and *"Last backup
YYYY-MM-DD HH:MM"* (or *"Not backed up yet"*). Its menu has **Sign out**, which
signs out and revokes the app's access. Backups already in Drive stay there.

The app signs in silently on launch if the user was signed in before.

### DRIVE-03 Back up now
Status: Implemented

**Back up now** uploads the full JSON document (DATA-11, the same as Export)
to `LoopNotes/loopnotes_backup.json` in the user's Drive, creating the folder
and file the first time and overwriting the file afterwards (Drive keeps its
own version history). On success it shows *"Backed up to Google Drive"* and
updates the last backup time.

The app only ever sees files it created; it cannot read anything else in the
user's Drive.

### DRIVE-04 Restore
Status: Implemented

**Restore** downloads the backup file and goes through the same dialog as an
import (IO-07): **Cancel**, **Replace everything** or **Add as new**. If there
is no backup it shows *"No backup found on Google Drive."*

### DRIVE-05 Automatic backup
Status: Implemented

A **Back up automatically** switch (on by default, remembered) makes the app
upload a backup whenever it goes to the background, if the data changed since
the last backup in this session. Automatic backups never show sign-in or
permission prompts; if access has lapsed they are skipped silently until the
user uses **Back up now**.

### DRIVE-06 Errors
Status: Implemented

While a Drive action runs, the card shows a spinner and its buttons are
disabled. If a manual action fails (no network, access revoked, cancelled
sign-in), a snackbar shows *"Google Drive: something went wrong. Try
again."* and local data is untouched.

## Data changes

None to the document. Two device settings are stored with
`shared_preferences`: `drive_last_backup` (ISO time) and `drive_auto_backup`
(bool).

## Open questions

- Keeping several dated backups instead of one file.
- Backing up on iOS or web.
