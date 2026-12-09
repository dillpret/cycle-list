# Known issues

Behaviour found while writing the first spec that is probably not intended.
Each issue links to the requirement that describes the current behaviour.
When one is fixed, update that requirement and mark the issue **Resolved**.

| ID | Area | Issue | Severity |
| --- | --- | --- | --- |
| KI-01 | ITEM-04 | Deleting an item **before** the active item leaves the active index unchanged, so a different item becomes active without the user doing anything. Example: [A, B, C, D] with C active, delete A, now D is active. | Medium |
| KI-02 | ITEM-04, VIEW-07 | Deleting an item (with all its notes) or a note has no confirmation and no undo. | Medium |
| KI-03 | IO-05 | Import replaces all data with no confirmation, so a mistaken clipboard import wipes everything. | Medium |
| KI-04 | IO-03 | Import **From File** cannot work on web: it reads the file by filesystem path, which browsers do not provide. The user sees *"Failed to import data."* | Low |
| KI-05 | IO-04 | If the clipboard holds no text, the code dereferences a null value. It is caught, but the user sees *"Failed to import data."* rather than *"No valid data found to import."* | Low |
| KI-06 | DATA-07 | If saved data cannot be parsed, the app shows seed items and the next change overwrites the stored data. The original data is lost without warning. | High |
| KI-07 | DATA-08 | `activeIndex` is not range-checked on load. A bad stored value would crash View mode. Import does check it. | Low |
| KI-08 | VIEW-05 | Note timestamps show the raw Dart format with microseconds (`2025-02-10 20:40:32.123456`). | Low |
| KI-09 | 00-overview | Names are inconsistent: Android says LoopNotes, the web manifest, package and repo say `cycle_list` / *A new Flutter project*. | Low |
| KI-10 | DATA-04 | The stored JSON has no schema version, which makes future format changes harder to migrate. | Low |
| KI-11 | DATA-01 | Imported data with duplicate item IDs would break reordering, since IDs are used as widget keys. Nothing checks for duplicates. | Low |
| KI-12 | General | There are no automated tests. All logic lives in one widget in `main.dart`. | Medium |
