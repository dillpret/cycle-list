# LoopNotes specification

This folder is the source of truth for how LoopNotes behaves. Code changes
should start here: update or add requirements first, then implement them, then
add tests that point back at the requirement IDs.

The first version of this spec was written **from the existing code**
(`cycle_list/lib/main.dart` at commit `e07d2a0`). It describes what the app
does today, including a few behaviours that look like bugs. Those are listed
in [known-issues.md](known-issues.md) rather than "fixed" in the spec, so the
spec stays honest about the current build.

## Documents

| File | Covers |
| --- | --- |
| [00-overview.md](00-overview.md) | Purpose, core concepts, glossary, platforms |
| [01-data-model.md](01-data-model.md) | Entities, JSON format, persistence |
| [02-view-mode.md](02-view-mode.md) | The View tab: active item, cycling, notes |
| [03-manage-mode.md](03-manage-mode.md) | The Manage tab: add, edit, delete, reorder items |
| [04-import-export.md](04-import-export.md) | Backup and restore of all data |
| [05-build-pipeline.md](05-build-pipeline.md) | GitHub Actions APK build, signing and releases |
| [06-multiple-lists.md](06-multiple-lists.md) | Several named lists, switching, list management |
| [07-google-drive-backup.md](07-google-drive-backup.md) | Sign in with Google, back up and restore via Drive |
| [08-design.md](08-design.md) | Catppuccin themes, type, layout and motion |
| [known-issues.md](known-issues.md) | Current behaviour that is probably unintended |
| [_feature-template.md](_feature-template.md) | Template for new feature specs |

## Conventions

### Requirement IDs

Every requirement has a stable ID: `AREA-NN`, for example `VIEW-03`.

| Prefix | Area |
| --- | --- |
| `APP` | App shell, navigation, startup |
| `DATA` | Data model and persistence |
| `VIEW` | View mode |
| `ITEM` | Manage mode (item management) |
| `IO` | Import and export |
| `CI` | Build pipeline |
| `LIST` | Multiple lists |
| `DRIVE` | Google Drive backup |
| `DESIGN` | Visual design |
| `KI` | Known issues |

New feature areas get a new prefix (for example `TAG` or `REM`) and their own
file, numbered after the existing ones (`05-…`, `06-…`).

IDs are never reused. If a requirement is dropped, keep the ID with status
`Removed` so old references still make sense.

### Requirement format

```
### VIEW-03 Cycle to next item
Status: Implemented

When the user taps **Next**, the active item becomes the next item in list
order. From the last item it wraps to the first.

Acceptance:
- Given items [A, B, C] with B active, when Next is tapped, C is active.
- Given C is active, when Next is tapped, A is active.
- The new active item is saved immediately (DATA-05).
```

The words **must**, **should** and **may** carry their usual RFC 2119 meaning.

### Status values

- `Implemented` - in the current build and behaves as written.
- `Proposed` - agreed for a future change, not built yet.
- `In progress` - being built on a branch.
- `Removed` - no longer applies; kept for history.

### Workflow for a new feature

1. Copy `_feature-template.md` to a new numbered file, or add requirements
   to an existing file if the feature extends that area.
2. Write requirements with status `Proposed` and acceptance criteria.
3. If the change alters existing behaviour, edit those requirements too and
   note it in the PR.
4. Implement, add tests that name the requirement IDs, and flip status to
   `Implemented` in the same PR.
