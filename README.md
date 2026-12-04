# Framesmith

Design addon windows right on the World of Warcraft Forever game screen, try them out, and get clean Lua for your addon (or a whole starter addon).

By Natop (generalwrex). MIT license.

## What it does

- **Design on the real screen.** Every element is a real game frame. Drag to move, drag the gold grips to resize, everything snaps to the grid lines you see (any size from 2 to 64 px). Center lines and a dark backdrop if you want them.
- **Toolbox:** every element as a tile showing a small real one of it, grouped (containers, controls, display), with a search. Click one to add it to the picked frame, or drag it right where you want it on the screen. Ready-made pieces and Samples are under it.
- **Elements:** Frame, Window (the game's window with title and close button), Button (panel, close X, icon, plain), Label, Checkbox, Text box, Text area (several lines), Radio group, Color swatch (the game's color picker), Bar, Picture, Divider, Slider, Dropdown, Scroll list (clickable rows), Tabs, Item slot (an item's icon and tooltip), Model (a character in 3D) and Paperdoll (the gear slots around a model).
- **Ready-made pieces:** settings window, yes / no dialog, unit frame, action bar, list window, tabbed window, info box.
- **Nesting:** drop an element on a frame to put it inside (Alt keeps it out). The Elements panel shows it all as a tree with a search, each element's type, and an orange badge for the logic boxes that use it (click it to see them); drag rows onto frames or between rows, or use Up / Down / In / Out / Copy / Delete.
- **Anchors:** pick which of its 9 points sticks to which point of its frame or of a sibling. Changing them never moves it on screen.
- **Projects:** as many designs as you like, by name. Copy, rename, delete. Saved as you go.
- **Top bar** in groups (file, history, grid, test, logic / code / .toc, export, panels), with the project's name and how many steps you can undo.
- **File menu** on the top bar: new, open, recent projects, samples, save a copy, import, export, the companion, the .toc and the rest.
- **History** (bottom right): every step by name; click one to go back to it, and redo the ones you undid.
- **Editing:** undo / redo, copy / paste / duplicate, Ctrl-click to pick several, line up edges and centers, even gaps, same size, arrow-key nudge (Shift = a grid step).
- **Properties:** a card on top with the element's icon and quick buttons (Copy, Center, Logic, Delete), sections that fold, size and position on one row each, on / off switches. Text, fonts, colors (our own color picker with how-solid), pictures (icon picker with search, or any path / file ID), what a button does (say, close its window, show / hide the next element), tooltips, layer, start hidden.
- **Test mode:** the handles and panels step aside and your design works for real. Escape brings everything back exactly as you designed it.
- **Hide game UI** (`/fsm hide` or the toolbar's Hide UI): the game's bars, minimap and chat go away and only your design stays on screen, for a clean look or a screenshot. Escape brings it back, and so does combat.
- **Centering:** the grid goes out from the middle of the screen, so the center lines are grid lines on any screen shape. Drag something near the middle of its frame and it lands exactly centered, or press **Center** under the anchors.
- **Export:** clean, commented Lua (one `Create...()` function, or plain lines), a whole starter addon (`.toc` + `.lua` with a slash command), or a one-line design string to share. Text with quotes or new lines is always escaped right.
- **Import:** paste exported code (the design sits in a comment at the bottom) or a design string. It's read as plain table text; nothing in it ever runs.
- **Code window** (`/fsm code`): a Lua editor with colors and line numbers. It compiles your code as you type (nothing runs) and lints it: globals you set by accident, names the game doesn't have, unused locals, frames never placed. **Run** runs it on purpose and shows the error line.
- **Logic, make whole addons without code** (`/fsm logic`): boxes and cables. **Events**: On Click, On Change, On Show, On Hide, On Load, Slash Command (the words after it are `{value}`), On Game Event (level up, combat, bags, chat... picked from a list) and Every N Seconds. **Actions**: Show, Hide, Toggle, Set Text, Print, Send Chat, Play Sound, Set Value, Set Checked, Wait, Set Variable, Add to Variable, Save Value / Load Value (kept between sessions in the addon's saved data) and Run Lua. **Branches**: If Checked, If Shown, If Value Is (is, is not, contains, more / less than, is empty). Text can use `{value}`, `{var.name}`, `{saved.name}`, `{player.name}`, `{player.level}`, `{player.health}`, `{target.name}`, `{zone}`, `{gold}`, `{time}` and more, or any element's value by its name. Every box reads as a sentence with the Lua it turns into under it. Zoom (wheel, Fit), Find (search the boxes, every connection listed, click to jump to one), Example and Tidy. Test mode runs it for real (game events, timers and slash commands included), and the export writes plain Lua.
- **Live text:** labels, buttons and bars keep themselves up to date from `{player.health}`, `{gold}`, `{var.name}`... with no timer box.
- **Bags, bank, guild bank, AH, mail:** their events, `{bags.free}`, `{money}`, `{count.ITEMID}`, `{total.ITEMID}`, `{mail.count}`; Move Items (bags to bank and back, sell junk), Bags & Bank (open, sort), AH Search Text (fills the Auction House search box), Get Value.
- **Game events, live** (`/fsm events`): watch the game's events with their values, grouped or as a stream, noisy ones hidden, or only what you do next; click one for an On Game Event box.
- **Run it live** (`/fsm live`): your addon runs for real right now, no /reload, with its saved data in a test table; Stop takes it all away.
- **Styles and My pieces:** save an element's look and put it on others; save elements as your own pieces for any project (Toolbox, My pieces).
- **Stretch** across or up and down a frame (title bars, footers that follow the window).
- **Translations** (`/fsm translate`): the design's texts in other languages; the addon picks the player's.
- **What changed since the export** (`/fsm changes`) and **publishing files** (.pkgmeta, a GitHub release workflow for CurseForge, README, CHANGELOG).
- **Scroll lists you can click:** a row lights up when clicked and its text is the list's value (On Click / On Change).
- **Samples** (`/fsm sample`, or Samples in Projects / the Logic window): ready-made projects with their logic and code wired up. **Showcase** is a whole sample addon using every element type and every logic box, plus your own Lua with helper functions; also settings that are remembered, a level-up announcer, a click counter, live player info, a slash command with options, a slider readout, a greeter, show more / less, settings with a slash command, and a countdown.
- **The .toc editor** (`/fsm toc`): everything a `.toc` can have (load options, groups, icon atlas, translations, the addon compartment, more files, all the X- fields), filled in for you where it can be (the game's version stays up to date). The AddOns-list card and the file follow as you type, the file can be typed or pasted by hand (Edit, then Apply reads it back), and ready-made templates. The exported addon can also get a minimap button, an addon compartment entry, and start shown or hidden.
- **Reload** (top bar, or `/fsm reload`): reloads the game UI and brings Framesmith back the way you left it: same project, same windows open, designing or testing.
- **New projects start with a frame,** and starting Framesmith asks whether to open your last project.
- **Exported addons keep their design in `Design.lua`** (not loaded by the game), so you can keep working on it later.
- **Classic and Modern looks,** Simple and Advanced modes, a first-open setup and a tour.
- **Settings window** (`/fsm options` or the cog): grid, lines, outlines, keyboard shortcuts, what to ask, export comments, code colors and each lint check, undo steps, minimap button, errors in chat. Errors are always kept for `/fsm bug`.
- **Keyboard shortcuts** only work while your mouse is over the design or Framesmith's panels, so they never get in the way of playing.

## Commands

`/fsm` (or `/framesmith`) starts and stops designing. `/fsm help` lists the rest: `test`, `hide`, `reload`, `live`, `events`, `changes`, `translate`, `sample`, `projects`, `new`, `open`, `add`, `template`, `export`, `import`, `code`, `toc`, `logic`, `undo`, `redo`, `grid`, `panels`, `tour`, `setup`, `options`, `bug`, `about`. There's also a minimap button. Key bindings (design, test mode, hide game UI, projects) are under Key Bindings > AddOns > Framesmith.

## Framesmith Companion (optional, Windows)

Framesmith works fully on its own: copy your code out of the Export window. The game can't write files, so if you'd rather not copy, there's a small free Windows program that does it for you. The **?** next to "Save for the Windows companion" in the Export window gives you its link.

1. In game, Export > **Save for the Windows companion**, then `/reload` (the game writes saved data then).
2. Run **Framesmith Companion** (one exe, no installer: [Mortarworks/FramesmithCompanion releases](https://github.com/Mortarworks/FramesmithCompanion/releases)). It finds the game and your saved data by itself, lists what you saved, and **Write to AddOns** makes the addon folder. Old files are backed up first. It can write new exports by itself and open the addon in your code editor (VS Code, Cursor, Zed, Sublime, Notepad++ and more).

It also **watches** your exported addons: edit one's `Design.lua` outside the game and it asks whether to send it to Framesmith. After `/reload`, Framesmith asks what to do with it (update the project, open it as a new one, look at it first, or ignore it).

**Simple or Advanced:** Simple is just the above. Advanced adds dev tools:
- **Mock:** runs your addon in Addon Mockery Forever (a fake WoW Forever) without the game, with a scenes page and a live page. It downloads Node and Mockery for you if they're missing, each checked against its SHA-256.
- **Errors:** the game's saved errors (BugSack's and Framesmith's), double-click to open the file at that line.
- **Tools:** .toc and Lua checks, git commits kept outside the game folder, release zips, a new-addon template, image to TGA.
- **Data:** a SavedVariables viewer and the companion's backups with Restore.

**What it needs:** Windows with .NET Framework 4.5 or newer (Windows 10 and 11 already have it; older PCs: [dotnet.microsoft.com/download/dotnet-framework](https://dotnet.microsoft.com/download/dotnet-framework)). Git and Node only for the Advanced tools that use them. It checks all of these itself and offers a download link for anything missing.

It updates itself from GitHub (size, SHA-256 and version checked first) and only asks GitHub for the newest releases; nothing about you is sent. It reads saved data and designs as plain text and never runs them. Source: [Mortarworks/FramesmithCompanion](https://github.com/Mortarworks/FramesmithCompanion).

## Talking to other players

The only thing Framesmith sends is its version number (so it can tell you when a newer one is out).
