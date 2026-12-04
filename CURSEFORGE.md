# Framesmith

Build addon windows right on the game screen, make them do things without writing code, try them out, and get clean Lua (or a whole addon) out the other end.

## Design

- Drag elements around the real game screen, resize them from any side, snap to the grid lines you see (2 to 64 px).
- Frames, windows, buttons, labels, checkboxes, text boxes, bars, pictures, dividers, sliders, dropdowns, scroll lists, tabs.
- Ready-made pieces: a settings window, a yes / no dialog, a unit frame, an action bar, a list window, a tabbed window, an info box.
- Put things inside frames (drop them on it, or drag rows in the Elements tree), anchor them to any point of their frame or another element.
- Properties for everything: text, fonts, colors (with a color picker), pictures (icon picker with search), tooltips, layer, start hidden.
- As many projects as you want, undo and redo, copy and paste, Ctrl-click several, line up, spread out, same size, arrow-key nudge.

## Logic, no code needed

Boxes and cables: a **When** box (clicked, changed, shown, hidden, the addon loads, a slash command) cabled to **Do** boxes (show, hide, set text, set value, tick, say in chat, play a sound, wait, run your own Lua) and **If** boxes (if ticked, if shown). Test mode runs it, and the export writes it as plain Lua.

## Code window

A Lua editor in the game with colors and line numbers. It checks your code as you type (nothing runs until you press Run) and warns about globals you set by accident, typos in game functions, unused locals and frames that will never show.

## Your addon's .toc

Every field filled in for you (the game's version, your name, saved data named after the addon), shown the way the AddOns list will show it, the file itself with a Copy button, and ready-made templates for common kinds of addons.

## Test and export

- Test mode: your design works for real, then goes back the way you left it.
- Export as a .lua file, a whole starter addon (.toc and .lua with a slash command, plus a Design.lua so you can keep working on it), or a string to share. Import reads them all back, and nothing in them ever runs.

## Getting the files out

The game can't save files, so copy the code from the Export window into your addon's files, or let Framesmith Companion (below) write them for you.

## Framesmith Companion (optional, Windows)

Framesmith works fully on its own. If you want, the free and open source Companion writes your exports straight into AddOns, sends Design.lua edits back into the game, and opens your addon in your code editor. Its Advanced mode adds Addon Mockery test runs, game errors opened at the right line, .toc and Lua checks, and release zips. One exe, no installer, it updates itself: github.com/Mortarworks/FramesmithCompanion/releases

## Easy or deep

Simple and Advanced modes, a setup the first time and a short tour. Classic and Modern looks. A Settings window for the grid, lines, shortcuts, export comments, each lint check and more. Keyboard shortcuts only work while your mouse is over the design, so they never get in the way of playing.

## Commands

/fsm starts designing (there's a minimap button and key bindings too). /fsm help shows the rest: test, projects, new, open, add, template, export, import, code, toc, logic, undo, redo, grid, options, tour, setup, bug.

The only thing it sends to other players is its version number, so it can tell you when a newer one is out.

Made for WoW Forever.
