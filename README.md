# Shelf Control

A bag and bank window in WoW Forever's own style that shows everything at once in small labelled groups and never shuffles your items while the bag is open.

_Screenshots will be added here._
<!-- ![Bag](docs/screenshots/bag.png) ![Bank](docs/screenshots/bank.png) -->

## What it does

- **One window, fixed groups.** Items are sorted into small groups (Potions, Food, Herbs, Metal and stone, Cooking, Recipes, Quest items, Tools, Camp, Chests, Sets, For the vendor...) inside sections (Consumables, Crafting, Junk...). A group goes by what the item is for: the game's item class and subclass, the profession whose recipes use a reagent, and the game's own data on tools and camp items (to the game the Philosopher's Stone is armor; here it is a tool). Empty groups are not drawn.
- **The layout stays in place while the bag is open.** A used-up stack leaves an empty place. New loot goes into the "+" cell at the end of its group. The bag is sorted anew every time it opens.
- **Identical items are grouped.** Grouping combines compatible partial stacks up to the item's stack limit and shows the sum in one cell. While the personal bank is open, collection runs inside the bank and every stack has its own cell. A trade, the mailbox or the auction house pauses collection and shows every stack on its own. A part you split off (Shift-click) goes into a free slot when dropped on the bag and keeps a cell of its own until the window closes. The round button on the bag switches grouping at any time.
- **Items return to their own bag.** With grouping on, reagents, herbs, ammo and the like that landed in an ordinary bag move to the bag made for them as soon as it has a free slot. This follows the same pauses as collecting stacks, and works inside the personal bank too.
- **Collapse what you do not need.** Click a section header or a group label: only its name and the number of its items stay.
- **Two views of the bag.** "Shelves", the one a new install starts with: a section is a shelf of items behind its icon, with no rows of text, so the window is lower; a collapsed section is its icon with a number in the bottom row (or, if you choose so, stays in its place as a row one cell high or a slim bar), and the names of the groups show while the modifier key is held. "Sections": every section has a row with its name, every group a label.
- **The sorting is yours, and all of it is shown.** Three ways to change it:
  - Drop an item on a group label. The bag asks what moves there: this item only, or everything like it (all cloth, all grey items with a price, everything that is opened).
  - Alt + right click an item (the key is a setting) and pick a group in its menu: this one item goes there.
  - In the settings, the page of a group lists everything that sends items to it: words of the item name, conditions (quest items, grey items with a price, tools...) and item types. Each row has a button that sends it to another group, and "Add a rule" brings one from another group.

  Whatever you moved goes back with one click, and "Restore the standard sorting" undoes it all.
- **Your own groups and sections.** Create a group or a section, name it, give the group its words and rules. Any group, a built-in one too, can stand in any section.
- **Profiles.** "Standard" is the add-on's own sorting and settings. "Copy to a new profile" makes yours under a name; each character picks its profile. A profile holds the settings of the bag and the bank, the groups, the sections and all the sorting.
- **Your own order, names and spacing.** Drag a section header or a group label onto another one to change the order. In the settings: rename any section or group, switch off the groups you do not want (their items go to a broader group), let the groups of a section each start a new row, set the space between groups.
- **Pinned.** A strip above the groups for the items you want at hand, in your order. Drag an item onto the strip to pin it, drag it from the strip onto the grid to unpin it. A click on its name folds it. Its own page in the settings ("Groups" → "Pinned") holds every setting of it. Only the hearthstone is pinned at first. In "Shelves" a pin icon stands for the strip's name.
- **New items** glow in their place until you point at them or close the bag.
- **Free slots.** One "Empty" cell per kind of bag with the number of free slots, or a cell for every free slot if you prefer to see them all. The cells stand at the top right by default; "Where" puts them in any corner. Drop an item on it to put the item into a free slot.
- **Special bags.** Free slots of herb bags, quivers and other bags that take only some things are tinted in the bag's color (a color per bag type in the settings).
- **Search** dims what does not match and moves nothing.
- **Right click works as in the game**: use, equip, sell at a vendor, put into the bank. At a vendor a cell that stands for several stacks is sold whole. The item cells are the game's own secure item buttons, so this works in combat.
- **Bank** with the same groups and look, in sync with the bag's settings unless you give it its own. Buttons: buy a bank slot, bank bags. While the bank is open every group that holds something has a **swap cell** after its «+»: a click on it moves the whole group between bags and bank. It can be turned off in the settings of the free slots; then **Alt + click** on a group label or on its «+» does the same.
- **Nothing extra under the pointer.** The windows say nothing of their own until you hold the modifier key (Alt, or Ctrl if you choose so): with it tooltips show the add-on's lines (stacks, what a group holds), and the extra clicks work (the menu of an item, moving a whole group to the bank).
- Movable window with a lock in its bottom bar, money and the currencies you choose, keyring button. The bags button shows your bag slots: drop a bag on one to put it in or swap it.
- English and Russian, whatever the language of the game.

## Requirements

- **WoW Forever** (interface 16001). Other clients are not supported yet.
- No other add-on. With [Questie](https://github.com/Questie/Questie) (its QuestieDB) installed, «Quest items» also knows the items a quest needs that its objectives do not name.

## Install

1. Install with the CurseForge app, or download the zip and put the folder `ShelfControl` into `World of Warcraft\_forever_\Interface\AddOns`.
2. **Turn off any other bag add-on** in the AddOns list at character select: "EllesmereUI Bags" (the EllesmereUI bag module) if you have EllesmereUI, and Baganator, Bagnon, AdiBags, ArkInventory, BetterBags... While one of them is on, this add-on stays off and says so once in chat.
3. Restart the game (a new add-on is loaded only at game start).

## Settings

The settings are a window of the add-on's own. `/shelf` opens it; so do the round button on the bag and the button on the page Esc → Options → AddOns → Shelf Control.

- **Bag:** items (group identical items, every free slot, "+" cell at the end of each group, new item highlight, modifier key); the bottom bar (money, currencies).
- **Appearance:** layout (bag view: "Sections" or "Shelves", density, columns in a row, groups in a row, where a group ends, section header, group names, collapsed shelf, all numbers; cell size, window scale); theme and language; sizes and background (gap between groups, size of numbers on items, background opacity); window position (lock the window, fixed corner of the window, put the window back); special bags (free slot colors and a color per bag type).
- **Bank:** turn on "Separate bank settings" to give the bank its own columns, scale, "Pinned" strip, lock and fixed corner; its sections and groups then collapse apart from the bag's. While it is off, the bank takes all of these from the bag.
- **Groups:** the column at the left lists every section with its groups; pick one and the page is about it, drag a row to change the order. "Empty groups" above the list: hide all while empty, show all, or tick the ones to hide. "Pinned" is the first row: shown or hidden, above or below the groups, folded, the items pinned to it, its words, conditions and types. A section: its name, shown or hidden, every group on a new row. A group: its name, its section, shown or hidden, and what goes into it: the words of the name, the conditions and item types (each can be sent to another group), the single items you moved there. "Create a group" makes a new one in the section of the picked row, "Create a section" a new section.
- **Profiles:** the profile of this character, its name, "Copy to a new profile", "Create a profile from scratch", "Delete the profile".

`/shelf bag` opens the bag. `/shelf perf` says how long the last layout of the bag took.

## In combat

The game does not let add-ons create or move secure buttons in combat. The add-on prepares its buttons before any fight; in combat it only updates what they show (counts, cooldowns) and catches up on the layout when the fight ends.

## Tested by one player

The add-on is played by its author on WoW Forever; the menu of an item is checked only outside the game so far (see Development). Please report what does not work.

## Development

Shelf Control uses Lua 5.1 without external libraries. See the [architecture](docs/agents/04-layers.md), [source map](docs/agents/05-where-to-change-what.md) and [testing guide](docs/agents/06-checking-a-change.md).

- `Logic\` holds the rules (groups, layout) as pure Lua; `UI\` is one bag-style window, drawn in a theme of `Themes\`; `Features\` is what the bag and the bank do with it; `Settings\` is what the settings pages hold and the window that draws them.
- `tools\test.ps1` checks the rules in real Lua 5.1 through [lupa](https://pypi.org/project/lupa/); `tools\sim.ps1` runs the windows on the game's own templates in [wow-ui-sim](https://github.com/Osso/wow-ui-sim); `tools\audit_groups.py` runs the group rules over every item of the game.
- `tools\deploy.ps1` copies the add-on into a local WoW Forever for testing; it refuses while the game is running.
- Releases: a tag `v*` builds with the BigWigsMods packager and uploads to CurseForge (`.github/workflows/release.yml`, secret `CF_API_KEY`).

### Adding retail later

1. Add the retail interface numbers to `## Interface:` (for example `## Interface: 16001, 110107`), so one package serves both; the packager files it for each game version.
2. Check the bag ids in `Game\Scan.lua`: retail has the reagent bag (5) and the bank as character tabs (`Enum.BagIndex.CharacterBankTab_1..6`), the same API this add-on already uses on Forever; the warband bank (`AccountBankTab_*`) is not shown yet.
3. Check the item classes in `Logic\Groups.lua` against retail (reagents, the tradeskill subclasses, profession quality): run `tools\audit_groups.py` over the retail item tables and add groups where needed. Build `Data\ItemTypes.lua` and `Data\ItemUses.lua` again from those tables.
4. There is no keyring on retail: the button hides itself when `Enum.BagIndex.Keyring` is missing.
5. Run the stands with retail-like data and test in the game.

## License

MIT, see [LICENSE](LICENSE).
