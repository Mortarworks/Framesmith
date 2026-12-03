# Framesmith

Design addon windows right on the World of Warcraft Forever game screen, try them out, and get clean Lua for your addon (or a whole starter addon).

By Natop (generalwrex). MIT license.

## What it does

- **Design on the real screen.** Every element is a real game frame. Drag to move, drag the gold grips to resize, everything snaps to a grid you pick (4 to 64 px). Center lines and a dark backdrop if you want them.
- **Elements:** Frame, Window (the game's window with title and close button), Button (panel, close X, icon, plain), Label, Checkbox, Text box, Bar, Picture, Divider, Slider, Dropdown, Scroll list, Tabs.
- **Ready-made pieces:** settings window, yes / no dialog, unit frame, action bar, list window, tabbed window, info box.
- **Nesting:** drop an element on a frame to put it inside (Alt keeps it out). The Elements tree shows it all; drag rows onto frames or between rows, or use Up / Down / In / Out.
- **Anchors:** pick which of its 9 points sticks to which point of its frame or of a sibling. Changing them never moves it on screen.
- **Projects:** as many designs as you like, by name. Copy, rename, delete. Saved as you go.
- **Editing:** undo / redo, copy / paste / duplicate, Ctrl-click to pick several, line up edges and centers, even gaps, same size, arrow-key nudge (Shift = a grid step).
- **Properties:** text, fonts, colors (our own color picker with how-solid), pictures (icon picker with search, or any path / file ID), what a button does (say, close its window, show / hide the next element), tooltips, layer, start hidden.
- **Test mode:** the handles and panels step aside and your design works for real. Escape brings everything back exactly as you designed it.
- **Export:** clean, commented Lua (one `Create...()` function, or plain lines), a whole starter addon (`.toc` + `.lua` with a slash command), or a one-line design string to share. Text with quotes or new lines is always escaped right.
- **Import:** paste exported code (the design sits in a comment at the bottom) or a design string. It's read as plain table text; nothing in it ever runs.
- **Code window** (`/fsm code`): a Lua editor with colors and line numbers. It compiles your code as you type (nothing runs) and lints it: globals you set by accident, names the game doesn't have, unused locals, frames never placed. **Run** runs it on purpose and shows the error line.
- **New projects start with a frame,** and starting Framesmith asks whether to open your last project.
- **Exported addons keep their design in `Design.lua`** (not loaded by the game), so you can keep working on it later.
- **Classic and Modern looks,** Simple and Advanced modes, a first-open setup and a tour.

## Commands

`/fsm` (or `/framesmith`) starts and stops designing. `/fsm help` lists the rest: `test`, `projects`, `new`, `open`, `add`, `template`, `export`, `import`, `undo`, `redo`, `grid`, `panels`, `tour`, `setup`, `options`, `bug`, `about`. Key bindings are under Key Bindings > AddOns > Framesmith.

## Framesmith Companion (Windows)

The game can't write files, so there's a small Windows program for that:

1. In game, Export > **Save for the Windows companion**, then `/reload` (the game writes saved data then).
2. Run **Framesmith Companion** (download it from [Mortarworks/FramesmithCompanion releases](https://github.com/Mortarworks/FramesmithCompanion/releases)). It finds the game and your saved data by itself, lists what you saved, and **Write to AddOns** makes the addon folder. Old files are kept in a backup folder first.

It also **watches** your exported addons: edit one's `Design.lua` outside the game and it asks whether to send it to Framesmith. After `/reload`, Framesmith asks what to do with it (update the project, open it as a new one, look at it first, or ignore it).

It's built with Windows' own C# compiler and WPF, so there's nothing to install, and it updates itself. It reads the saved data and designs as plain text and never runs them. Source: [Mortarworks/FramesmithCompanion](https://github.com/Mortarworks/FramesmithCompanion).

## Talking to other players

The only thing Framesmith sends is its version number (so it can tell you when a newer one is out).
