# Framesmith

Build addon windows right on the game screen, make them do things without writing code, try them out, and get clean Lua (or a whole addon) out the other end.

## Design

- Drag elements around the real game screen, resize them from any side, snap to the grid you see.
- Frames, windows, buttons, labels, checkboxes, text boxes, bars, pictures, sliders, dropdowns, scroll lists, tabs.
- Ready-made pieces: a settings window, a yes / no dialog, a unit frame, an action bar, a list window, a tabbed window.
- Put things inside frames, anchor them to any point of their frame or another element.
- As many projects as you want, undo and redo, copy and paste, line up and spread out.

## Logic, no code needed

Boxes and cables: a **When** box (a button clicked, a checkbox ticked, the addon loaded, a slash command) cabled to **Do** boxes (show, hide, set text, say in chat, play a sound, wait) and **If** boxes (if ticked, if shown). Test mode runs it, and the export writes it as plain Lua.

## Code window

A Lua editor in the game with colors and line numbers. It checks your code as you type (nothing runs until you press Run) and warns about globals you set by accident, typos in game functions, unused locals and frames that will never show.

## Your addon's .toc

Every field filled in for you (the game's version, your name, saved data named after the addon), shown the way the AddOns list will show it, with ready-made templates for common kinds of addons.

## Test and export

- Test mode: your design works for real, then goes back the way you left it.
- Export as a .lua file, a whole starter addon (.toc and .lua with a slash command), or a string to share. Import reads them all back.

## Getting the files out

The game can't save files, so either copy the code from the Export window, or use **Framesmith Companion**, a small Windows program that writes the addon folder for you and sends designs you change outside the game back in. Get it from github.com/Mortarworks/FramesmithCompanion/releases.

## Commands

/fsm starts designing. /fsm help shows the rest.

Made for WoW Forever.
