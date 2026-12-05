# Framesmith changelog

## Unreleased: 0.1.2

- There's a Discord now: Help > Discord or /fsm discord gives you the link. Pick Framesmith when you join to get its help and bugs channels. /fsm about shows it too.

## 0.1.1

- An online guide with a tutorial that builds a whole addon: Help > Guide (website) or /fsm guide gives you the link. /fsm about shows it too.
- Reset windows (and the first open) no longer puts Elements on top of the Toolbox's bottom buttons. The two split the left side to fit your screen.
- New starting spots for the windows: the Toolbox is as wide as Elements, Properties sits under the minimap, History under it.
- Properties and Translations: the scroll lists end above the resize grip, so the scrollbar's down button isn't hidden under it.
- The design at the bottom of exported code (and an addon's Design.lua) is one compact line now, out of your way. Settings has Readable design block if you want it spread out.

## 0.1.0

First version. I had an old UI designer from the beta and rebuilt it properly.

- Design right on the game screen: drag, resize from any side or corner, snap to a grid.
- 13 elements and 7 ready-made pieces. Drop things into frames, anchor them to their frame or a sibling.
- Projects by name, undo and redo, copy and paste, line up and spread out, arrow keys.
- Test mode that really works, and puts everything back after.
- Hide game UI (/fsm hide): only your design stays on screen. Escape brings it back.
- The grid goes out from the middle of the screen, things snap to center, and there's a Center button.
- The tabbed window and list window pieces stretch with their window.
- Logic window redone: Events / Actions / Branches with short names, each box a sentence plus the Lua it makes, Example, Tidy, right-click to add, and a line that says what isn't wired.
- {value} and {elementName} in Set Text and Print, and Run Lua boxes see your elements by name.
- Samples, including a showcase addon that uses every element, every logic box and some of its own Lua.
- Logic can make whole addons now: game events, timers, variables, If Value Is, saved settings, Send Chat, game info in text, slash command words. Test mode runs all of it for real.
- Logic window zooms, and Find searches the boxes and lists every connection.
- The .toc editor has every field a .toc can have, updates as you type, and you can type the .toc by hand. Minimap button and addon compartment for your addon.
- Toolbox (was Add): tiles with a small real one of each element, search, drag onto the screen.
- File menu, a History box (undo / redo by name), and redesigned Elements and Properties panels.
- New elements: text area, radio group, color swatch, item slot, model, paperdoll.
- Live text for labels, buttons and bars. Get Value, Move Items (bags / bank / junk), Bags & Bank, AH Search Text, bag / money / mail info.
- A game event watcher, run it live without /reload, styles and your own pieces, stretch across or up and down, translations, what changed since the export, publishing files.
- A menu bar along the top: File, Edit, View, Tools, Help.
- A status bar while designing (what's picked, stats, your last change), lined-up guides while dragging, Reset windows. Everything moves.
- Split your addon into files and folders (a file per window, the logic, startup), or keep it one file.
- Code window snippets, and a {} list of every text token. Game event values as {arg1}, {arg2}...
- Health and power are secret on Forever: text and bars show them the way the game allows.
- Round pictures and live portraits, and a unit frame that looks like the game's.
- A LootMe sample: a big LOOT THE BOSS! banner when a boss or rare you fought dies.
- Clickable rows in scroll lists. Long text on buttons ends in "..." instead of spilling out.
- Export clean Lua, a whole starter addon, or a design string. Import any of them back.
- A small Windows companion that writes the addon folder for you.
- Classic and Modern looks, Simple and Advanced, a setup and a tour.
