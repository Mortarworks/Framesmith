# Framesmith

**Build addon windows right on the WoW Forever game screen. No code needed (but it's there if you want it).**

Drag buttons, bars, lists and windows onto your screen, hook them up with boxes and cables, press Test to try it for real, then export a working addon.

By Natop (generalwrex). MIT license. Get it on [CurseForge](https://www.curseforge.com/wow/addons/framesmith).

**📖 [The Framesmith guide](https://mortarworks.github.io/framesmith/)**: a [tutorial that builds a whole addon](https://mortarworks.github.io/framesmith/tutorial.html), every element, box and `{token}`, How do I..., and common questions.

**💬 Help and chat:** come hang out on the [Mortarworks Discord](https://discord.gg/FcyJtQF74K). Pick Framesmith when you join and you get its help and bugs channels. Bugs can still go to [GitHub Issues](https://github.com/Mortarworks/Framesmith/issues).

![Design right on your screen](docs/images/1-design.png)

## How it works

### 1. Design it
Type `/fsm`. Drag elements out of the **Toolbox** (left) onto your screen, move and resize them; everything snaps to a grid. **Elements** lists what you made, **Properties** (right) changes the picked one, **History** undoes anything. The menus along the top (File, Edit, View, Tools, Help) hold the rest.

### 2. Make it do things
Open **Tools > Logic** and connect boxes: *when this button is clicked, show that window*. Every box reads as a sentence and shows the Lua it turns into.

![Make it do things, no code](docs/images/2-logic.png)

### 3. Try it
Press **Test**: your design works for real, buttons click, logic runs. Escape puts everything back.

![Test it for real](docs/images/3-test.png)

### 4. Get it out
**File > Export**: a `.lua` file, a whole addon (`.toc` and all, one file or split into folders), or a string to share. Import reads any of them back.

![Export a working addon](docs/images/4-export.png)

New to it? **File > Samples** opens ready-made projects with their logic wired up. **Showcase** uses every element and every box.

## What you get

**Designing**
- 19 elements: windows, buttons, labels, checkboxes, text boxes, sliders, dropdowns, scroll lists, tabs, bars, pictures (round, live portraits), item slots, 3D models, a paperdoll and more
- Ready-made pieces: settings window, yes / no dialog, unit frame, action bar, list window
- Lined-up guides while you drag, anchors, line up and space out, styles you can reuse, undo for everything

**Logic (no code)**
- Events: clicks, slash commands, game events (level up, combat, bags, boss kills...), timers
- Actions: show / hide, set text, chat, sounds, variables, saved data, move items to the bank, AH search
- Text that fills itself in: `{player.name}`, `{player.health}`, `{gold}`, `{zone}` and more (the `{}` button lists them all)

**Testing**
- Test mode, or run it live with no /reload
- Watch the game's events as they happen
- A status bar while you design: what's picked, stats, your last change

**Exporting**
- Clean, commented Lua, or a whole addon with its `.toc` filled in
- One file, or split into files and folders (a file per window, the logic, startup)
- Translations, a minimap button, release files for CurseForge

**For coders**
- A Lua editor in game with colors, error checks, snippets and a Run button

![A Lua editor in game](docs/images/5-code.png)

## Framesmith Companion (optional, Windows)

The game can't save files, so normally you copy your code out of the Export window. **Framesmith Companion** is a free Windows app that skips the copying: it writes your exports straight into your AddOns folder and opens them in your code editor. Framesmith works fine without it.

1. In game: **Export > Save for the Windows companion**, then `/reload`.
2. Run Framesmith Companion ([download](https://github.com/Mortarworks/FramesmithCompanion/releases)). It finds the game by itself; click **Write to AddOns**.

![Framesmith Companion](docs/images/6-companion.png)

Advanced mode adds tools for addon makers: run your addon in a fake game, the game's errors opened at the line, .toc checks, release zips.

![Companion: Advanced mode](docs/images/7-companion-advanced.png)

Needs Windows with .NET Framework 4.5 or newer (Windows 10 and 11 have it). It updates itself from GitHub and never sends anything about you. Source: [Mortarworks/FramesmithCompanion](https://github.com/Mortarworks/FramesmithCompanion).

## Commands

- `/fsm` starts and stops designing (there's a minimap button too)
- `/fsm help` lists every command
- `/fsm guide` (or Help > Guide) gives you the guide's link to copy
- `/fsm discord` (or Help > Discord) gives you the Discord link
- Key bindings: Key Bindings > AddOns > Framesmith

## Good to know

- Simple and Advanced modes, Classic and Modern looks, and a short tour the first time
- Keyboard shortcuts only work while your mouse is over your design, so they never get in the way of playing
- Nothing you import ever runs; it's only read
- The only thing it sends to other players is its version number, so it can tell you when there's a new one

<details>
<summary><b>Everything it does (the full list)</b></summary>

- **Design on the real screen.** Every element is a real game frame. Drag to move, drag the gold grips to resize, everything snaps to the grid (2 to 64 px). Center lines and a dark backdrop if you want them.
- **Toolbox:** every element as a tile showing a small real one of it, grouped, with a search. Click to add it to the picked frame, or drag it where you want it.
- **Elements:** Frame, Window, Button (panel, close X, icon, plain), Label, Checkbox, Text box, Text area, Radio group, Color swatch, Bar, Picture (round, a live portrait of a unit), Divider, Slider, Dropdown, Scroll list, Tabs, Item slot, Model and Paperdoll.
- **Nesting:** drop an element on a frame to put it inside (Alt keeps it out). The Elements panel shows the tree, with Up / Down / In / Out / Copy / Delete.
- **Anchors:** which of its 9 points sticks to which point of its frame or a sibling.
- **Lined-up guides:** while dragging, a line where edges and middles line up, gold dots where sides meet.
- **Projects** by name: copy, rename, delete, saved as you go.
- **Menus:** File, Edit, View, Tools, Help along the top, with Undo / Redo, Test, Reload and Done.
- **Status bar** while designing: the picked element's size and spot, element count, fps, latency, Framesmith's memory, your last change and the time. Drag it anywhere.
- **Every window moves**; View > Reset windows puts them back.
- **Properties:** text, fonts, colors (our own color picker), pictures (icon picker with paging), what a button does, tooltips, layer, start hidden, live text.
- **Test mode** and **Hide game UI** (`/fsm hide`): Escape brings everything back.
- **Export:** clean, commented Lua, a whole starter addon, or a design string. **Files** (`/fsm files`): one `.lua`, or startup in `Core\Init.lua`, a `UI\<Window>.lua` per window and `Core\Logic.lua`, every path yours to change.
- **Import:** exported code or a design string, read as plain table text; nothing in it runs.
- **Code window** (`/fsm code`): colors, line numbers, a live compile check and lint, snippets (including Forever's secret values, full names, item counts), and Run.
- **Logic** (`/fsm logic`): Events (On Click, On Change, On Show, On Hide, On Load, Slash Command, On Game Event, Every N Seconds), Actions (Show, Hide, Toggle, Set Text, Print, Send Chat, Play Sound, Set Value, Set Checked, Wait, Set Variable, Add to Variable, Save Value / Load Value, Run Lua, Move Items, Bags & Bank, AH Search Text, Get Value) and Branches (If Checked, If Shown, If Value Is). Game event values as `{arg1}`, `{arg2}`... Zoom, Find, Example, Tidy.
- **Secret values:** on Forever health and power are "secret"; text and bars show them the way the game allows (SetFormattedText, SetValue).
- **Live text** for labels, buttons and bars, kept up to date with no timer box.
- **Game events, live** (`/fsm events`), **run it live** (`/fsm live`), **translations** (`/fsm translate`), **what changed since the export** (`/fsm changes`), **publishing files** (.pkgmeta, a GitHub release workflow, README, CHANGELOG).
- **The .toc editor** (`/fsm toc`): every field a `.toc` can have, templates, or type it by hand.
- **Reload** (`/fsm reload`): reloads and brings Framesmith back the way you left it.
- **Samples:** Showcase, LootMe loot reminder, settings that are remembered, a level-up announcer, live player info, a combat alert, a gold tracker, a mail notifier and more.
- **Exported addons keep their design in `Design.lua`** so you can keep working on it later.
- **Settings** (Tools > Settings): a switch for everything. Errors are kept for `/fsm bug`.

</details>
