# The first version

## Why

An app should be able to let scripts add to its interface, in the spirit of GPUI Shell
(https://gpui-kit.com/shell/), without being rewritten in Rust. Guildhall (`../guildhall`) is the first app meant to
use it, but Mullion knows nothing about games.

## Decided

- **Its own repository**, for our own apps first, with its own tests and a small example app. Kept ready to publish
  later.
- **Scripts combine native building pieces** (rows, columns, grids, text, images, buttons, inputs), styled however the
  author likes, plus **a drawing surface** where a script draws shapes and responds to clicks.
- **JavaScript** is the language, with types an author's editor can check.
- **Two kinds of values.** What matters is saved by the host app, which can make it undoable. Screen-only things (the
  open tab, scroll position, an unfinished basket) belong to the panel and are forgotten when it closes.
- **The host app offers its own functions to scripts.** Mullion has none of the app's ideas built in.
- **Scripts can add panels, open dialogs, and pin small displays over the host's main view.**
- **Panels** sit in shared left, right and bottom areas, where they can be dragged between areas, stacked as tabs or
  floated. The arrangement is remembered, a panel whose script is off keeps its place, and the host's main view stays
  in the middle.
- **JavaScriptCore runs the scripts**, and a runaway one is stopped with a function Apple doesn't publish. Mullion's
  apps won't be in the App Store, and any app we might publish this for would be kept out of it too. Considered: QuickJS,
  which has a supported way to stop scripts and cap memory, but is slower, adds C code and would give Guildhall two
  engines. Its source was read, not run.

## Assumed

- The interface redraws by itself when either kind of value changes; a script never asks for a redraw.

## First proof

One panel, end to end, in the example app: a script builds a shop panel with a list, buttons, a text field and a small
clickable drawing. It redraws as values change, the text field keeps its cursor, and one change is saved by the host and
can be undone. Panel areas, dialogs and Guildhall come after.

## Chosen while building the first proof

These were the builder's calls, not yet agreed.

- Three targets: `Mullion` (no drawing, tested headless), `MullionUI` (SwiftUI) and the example app. macOS 14 and
  later, Swift tools 6.0.
- A script says what a panel is with `mullion.panel(name, { title, state, render })` and describes it with `ui.*`.
  `state` holds the screen-only values; the host's values are read and changed through `host.*`.
- The time limit on a run of a script (loading, opening, rendering or handling) is one second of computing, the app's
  own functions included. Guildhall's is ten.
- Handlers redraw their panel once when they return. A change in the host (`Script.refresh`) redraws every panel.
- Pieces are known by their `key`, or their place; `false` and `null` keep a place.
- Functions the host offers take and return plain data. Ones marked as changing things can't be called from `render`.
- Scripts have no files or network: they reach only what the host offers. There is no permissions system.
- Pieces: column, row, list, grid, titled group, tabs, text, button, text field, number field, multi-line text,
  checkbox, symbol, divider, spacer and drawing. Which tab shows is a value the script keeps.
- Counters and pips aren't pieces: the example sheet builds them from rows, buttons and a drawing.
- Number fields take only what could be a number, and compare as numbers, so "1." isn't rewritten while typed.
- A piece of an unknown kind is left out. An error is shown above the last good interface.

## Known gaps

- The time limit doesn't stop some slow regular expressions or one long built-in operation, doesn't count time spent
  waiting in the app, and doesn't limit memory (`../research/script-time-limit.md`). Mullion is no defence against a
  hostile script.
- An app with the hardened runtime needs the `com.apple.security.cs.allow-jit` entitlement for scripts to run at full
  speed.
- A field without `onChange` keeps what's typed until the script's value changes, so a script can't clear it by
  giving the same value again. The example has no such field, so this wasn't tried in the window.
- A panel whose `render` always runs away costs the full limit on every redraw, and a change in the host redraws every
  panel.
- A handler that fails keeps whatever it changed before failing.
- No images or pickers.
- A drawing seems to ignore clicks while its app isn't in front, where a checkbox and tabs didn't. Seen only with the
  window check's own clicks; not tried with a mouse. It would matter for floating panels.
- A number field left empty or half-typed isn't sent until it loses the keyboard, so a button clicked meanwhile acts on
  the old number.
- A number field takes a dot for the decimal point, whatever the Mac's language.
- Not tried: VoiceOver on the drawing surface, light appearance, text input methods that compose characters.

## Trying it

`swift run shop` opens the example shop; File > Open Sheet opens its character sheet. `swift test` covers the core. `MULLION_CHECK=<folder> swift run shop` types and
clicks in the real window, writes pictures to the folder and quits; it takes the keyboard while it runs, and its clicks
are at fixed places, so a change of layout needs new ones.

## Left out for now

- Scripts drawing on the host's own main view, such as on Guildhall's map.
- Writing a whole app in script.
- A free-form dock that splits any way or replaces the main view.

## Open

- Where pictures come from, since scripts have no files.
- What scripts are allowed to do, and how the host grants it.
- How the drawing surface follows themes and works with accessibility.
- Which macOS versions to support (Guildhall supports 14 and later).
- Not yet read: GPUI Shell's page on hosting.
- The name hasn't been checked against existing projects.

## For Guildhall, when it adopts Mullion

- Replace its decision that Modules lay out Records only from the Blocks Guildhall ships (its ADR 0002), and revisit
  the part of ADR 0007 that passed over outside libraries for describing interfaces.
- Decide what Hyper Modules can do with interfaces.
