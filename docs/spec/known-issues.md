# Known issues

Behaviour found while writing the first spec that is probably not intended.
Each issue links to the requirement that describes the behaviour. When one is
fixed, update that requirement and mark the issue **Resolved**.

| ID | Area | Issue | Status |
| --- | --- | --- | --- |
| KI-01 | ITEM-04 | Deleting an item before the active item silently changed which item was active. | Resolved |
| KI-02 | ITEM-04, VIEW-07 | Deleting an item or a note had no confirmation. | Resolved (confirmation dialogs; still no undo) |
| KI-03 | IO-05 | Import replaced all data with no confirmation. | Resolved |
| KI-04 | IO-03 | Import From File could not work on web (read by filesystem path). | Resolved (reads file bytes) |
| KI-05 | IO-04 | An empty clipboard showed *"Failed to import data."* instead of *"No valid data found to import."* | Resolved |
| KI-06 | DATA-07 | Unreadable saved data was replaced by seed items and overwritten on the next change. | Resolved (copy kept, user told) |
| KI-07 | DATA-08 | `activeIndex` was not range-checked on load. | Resolved |
| KI-08 | VIEW-05 | Note timestamps showed seconds and microseconds. | Resolved (`YYYY-MM-DD HH:MM`) |
| KI-09 | 00-overview | User-visible names were inconsistent (`cycle_list`, *A new Flutter project*). | Resolved |
| KI-10 | DATA-09 | The stored JSON had no schema version. | Resolved |
| KI-11 | DATA-10 | Duplicate item IDs from an import would break reordering. | Resolved |
| KI-12 | General | No automated tests; all logic in one widget. | Resolved (logic split into `lib/src/`, tests in `test/`) |
