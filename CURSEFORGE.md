# Framesmith

I've wanted to make this addon forever, forever allowed me to do that!

**Build addon windows right on the game screen. No code needed (but it's there if you want it).**

Drag buttons, bars, lists and windows onto your screen, hook them up with boxes and cables, hit Test to try it for real, then export a working addon.

## How it works

1. **Design it.** Type `/fsm`. Drag elements out of the Toolbox onto your screen, move and resize them, everything snaps to a grid.
2. **Make it do things.** Open Logic and connect boxes: *when this button is clicked, show that window*. Every box shows the Lua it turns into.
3. **Try it.** Press Test and your design works for real. Escape puts everything back.
4. **Get it out.** Export a `.lua` file, a whole addon (`.toc` and all), or a string to share.

New to it? Open a **Sample** (`/fsm sample`) and poke around. The **Showcase** sample uses everything.

## What's Logic?

A window on its own just sits there. Logic is how you make it *do* something, without writing code.

You snap boxes together like a flowchart:

- An **Event** box says what starts it: *when this button is clicked*, *when I level up*, *when I type /hello*, *every 5 seconds*.
- **Action** boxes say what happens next: *show that window*, *set this text to my gold*, *play a sound*, *say something in chat*.
- **Branch** boxes pick a path: *if this checkbox is checked, do this, otherwise do that*.

Drag a cable from one box to the next and read it top to bottom: "When the Close button is clicked, hide the window." Each box shows the Lua it turns into, so if you want to learn to code, you can see how it's done. Press **Test** and it all runs for real.

![Logic: boxes and cables, no code](https://raw.githubusercontent.com/Mortarworks/Framesmith/main/docs/images/2-logic.png)

## Framesmith Companion (free Windows app, optional)

The game can't save files, so normally you copy your code out of the Export window. **Framesmith Companion** skips the copying: it writes your exports straight into your AddOns folder and opens them in your code editor.

1. In game: **Export > Save for the Windows companion**, then `/reload`.
2. Run Framesmith Companion. It finds the game by itself; click **Write to AddOns**.

Framesmith knows when the Companion is running (`/fsm companion`) and tells you when either one needs an update.

![Framesmith Companion](https://raw.githubusercontent.com/Mortarworks/Framesmith/main/docs/images/6-companion.png)

**Advanced mode** adds tools for addon makers: run your addon in a fake game, the game's errors opened at the right line, .toc checks, release zips.

![Companion: Advanced mode](https://raw.githubusercontent.com/Mortarworks/Framesmith/main/docs/images/7-companion-advanced.png)

**Download:** [github.com/Mortarworks/FramesmithCompanion/releases](https://github.com/Mortarworks/FramesmithCompanion/releases)

Needs Windows with .NET Framework 4.5 or newer (Windows 10 and 11 have it). It updates itself and never sends anything about you. Framesmith works fine without it.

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

## Commands

- `/fsm` opens Framesmith (there's a minimap button too)
- `/fsm help` lists everything else

## Good to know

- Simple and Advanced modes, and a short tour the first time
- Keyboard shortcuts only work while your mouse is over your design, so they never get in the way of playing
- Nothing you import ever runs; it's only read
- The only thing it sends to other players is its version number, so it can tell you when there's a new one

Made for WoW Forever.
