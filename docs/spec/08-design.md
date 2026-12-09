# 08 Visual design

## Summary

LoopNotes uses the Catppuccin palette, Latte for light and Mocha for dark,
with each list getting its own Catppuccin accent colour. The View screen is
built around the loop itself: a track showing where you are, the current item
in large type, and Previous/Next.

## Changes to existing behaviour

- APP-01: Material 3 navigation bar (View, Manage); app bar shows a coloured
  dot, the list name and a drop-down arrow.
- APP-02: the add button is an extended button labelled **Add item**.
- APP-04: replaced by DESIGN-01 to DESIGN-04.
- VIEW-01: new empty state (DESIGN-06).
- VIEW-05, VIEW-09: note layout (DESIGN-07). Copy and delete buttons are kept.
- ITEM-01: item rows instead of cards (DESIGN-08).
- Confirmation dialogs use a red filled button for destructive actions.

## Requirements

### DESIGN-01 Palette
Status: Implemented

Light theme uses Catppuccin **Latte**, dark theme **Mocha**
(https://catppuccin.com/palette). Roles:

| Role | Colour |
| --- | --- |
| Screen background | base |
| Navigation bar, dialogs, sheets, Drive panel | mantle |
| Tracks, secondary buttons, dividers | surface0 |
| Body text | text |
| Secondary text, timestamps | subtext0 / subtext1 |
| Drag handles, placeholders | overlay0 |
| App-wide accent (focus, cursor, selection) | mauve |
| Destructive actions | red |
| Backed-up state | green |
| Per-list accent | DESIGN-03 |

No other colours are used.

### DESIGN-02 Type
Status: Implemented

Two bundled typefaces (no network fonts):
- **Bricolage Grotesque** (static instances at 48pt optical size, weights
  500/700/800) for the item title, screen headings and the app bar.
- **Atkinson Hyperlegible** (400/700, italic) for everything else, chosen
  for legibility of notes.

Scale: 12 / 14 / 16 / 20 / 24 / 36. The current item title is 36 Bricolage
ExtraBold. Sentence case throughout; no all-caps labels.

### DESIGN-03 List colours
Status: Implemented

Each list is shown in one of the 14 Catppuccin accents (rosewater to
lavender), picked from a hash of the list's ID so it never changes when the
list is renamed or reordered. The list colour is used for: the dot beside the
list name, the active segment of the loop track, the **Next** button, the rule
beside the newest note, the **Add item** button and the "Current" marker in
Manage. Text on a list-coloured fill uses base (Latte) or crust (Mocha).

### DESIGN-04 Appearance setting
Status: Implemented

The app bar menu has **Appearance** with *Match system* (default),
*Light (Latte)* and *Dark (Mocha)*. The choice is saved on the device
(`shared_preferences` key `theme_mode`).

### DESIGN-05 View layout
Status: Implemented

Left-aligned, top to bottom:
1. Loop track: one rounded segment per item, active segment in the list
   colour. Lists over 24 items show one continuous track with a marker.
2. *"3 of 7"*.
3. The current item title (DESIGN-02).
4. *"Next up: <title>"* when the list has more than one item.
5. Previous (surface0) and Next (list colour), equal width, 52pt tall.
6. **Notes** heading with the note count and an **Add note** button.
7. Notes (DESIGN-07).

The whole screen scrolls together.

When cycling, the title slides in from the direction of travel and the track
segment changes colour (about 250 ms). Both are instant when the system's
reduce-motion setting is on.

### DESIGN-06 Empty list
Status: Implemented

A list with no items shows an empty track, *"This list is empty"*, a line
explaining what to do, and an **Add items** button that switches to Manage.

When the current item has no notes, the notes area says *"Notes you add stay
with this item, newest first."*

### DESIGN-07 Notes
Status: Implemented

Each note has a thin vertical rule on its left (list colour for the newest
note, surface0 for the rest), the timestamp above the text, the selectable
text, and compact copy and delete buttons on the right.

### DESIGN-08 Manage layout
Status: Implemented

Header row: the item count as a 24pt heading, then **Export** and
**Import**. Then the Google Drive panel (if available) on mantle. Then the
items as full-width rows separated by hairlines: drag handle on the left,
title, a second line with a list-coloured dot and *"Current"* for the active
item and the note count if any, then edit and delete buttons. Items are
reordered by dragging the handle.

## Reference screenshots

| | Light (Latte) | Dark (Mocha) |
| --- | --- | --- |
| View | ![](../screenshots/light_0.png) | ![](../screenshots/dark_0.png) |
| Manage | ![](../screenshots/light_1.png) | ![](../screenshots/dark_1.png) |
