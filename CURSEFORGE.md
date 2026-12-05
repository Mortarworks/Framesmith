# Framesmith

**Build addon windows right on the game screen. No code needed (but it's there if you want it).**

Drag buttons, bars, lists and windows onto your screen, hook them up with boxes and cables, hit Test to try it for real, then export a working addon.

## How it works

1. **Design it.** Type `/fsm`. Drag elements out of the Toolbox onto your screen, move and resize them, everything snaps to a grid.
2. **Make it do things.** Open Logic and connect boxes: *when this button is clicked, show that window*. Every box shows the Lua it turns into.
3. **Try it.** Press Test and your design works for real. Escape puts everything back.
4. **Get it out.** Export a `.lua` file, a whole addon (`.toc` and all), or a string to share.

New to it? Open a **Sample** (`/fsm sample`) and poke around. The **Showcase** sample uses everything.

## What you get

**Designing**
- 19 elements: windows, buttons, labels, checkboxes, text boxes, sliders, dropdowns, scroll lists, tabs, bars, item slots, 3D models, a paperdoll and more
- Ready-made pieces: settings window, yes / no dialog, unit frame, action bar, list window
- Undo history, copy and paste, line up and space out, anchors, styles you can reuse

**Logic (no code)**
- Events: clicks, slash commands, game events (level up, combat, bags, mail...), timers
- Actions: show / hide, set text, chat, sounds, variables, saved data, move items to the bank, AH search
- Text that fills itself in: `{player.name}`, `{gold}`, `{zone}`, `{bags.free}` and more

**Testing**
- Test mode, or run it live with no /reload
- Watch the game's events as they happen
- Reload button that brings you back right where you were

**Exporting**
- Clean, commented Lua, or a full addon with its `.toc` filled in for you
- Translations, a minimap button, release files for CurseForge
- Import it back any time and keep working

**For coders**
- A Lua editor in game with colors, error checks and a Run button

## Getting the files out

The game can't save files, so you copy the code from the Export window.

Or skip the copying with **Framesmith Companion**, a free Windows app that writes your exports straight into your AddOns folder and opens them in your code editor. It's optional; Framesmith works fine without it.
Get it: github.com/Mortarworks/FramesmithCompanion/releases

## Commands

- `/fsm` opens Framesmith (there's a minimap button too)
- `/fsm help` lists everything else

## Good to know

- Simple and Advanced modes, and a short tour the first time
- Keyboard shortcuts only work while your mouse is over your design, so they never get in the way of playing
- Nothing you import ever runs; it's only read
- The only thing it sends to other players is its version number, so it can tell you when there's a new one

Made for WoW Forever.
