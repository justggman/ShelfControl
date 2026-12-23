## Layers

The `.toc` lists the files bottom up. While it loads, a file uses only what is above it in that list.
At run time a lower file may call a later one through the shared table `ns` (a click in a window calls
`ns.SetFolded` of `Settings\Actions.lua`); such a call names a function of `ns`, never another file's
local.

| Folder | What is in it |
|---|---|
| `Locales\` | every text, per language; `ns.L` |
| `Core\` | the shared table `ns`, chat, events, start-up, the saved data and the settings |
| `Data\` | tables generated from the game's data. **Never edited by hand** |
| `Logic\` | the rules, pure Lua without the game's API: groups, layout, the player's lists |
| `Game\` | reading the bags from the game, and what each character of the account holds |
| `UI\` | the drawing of the look and one bag-style window: frames, drawing, input |
| `Themes\` | the looks a player can pick: fonts, colours, art, one theme per file |
| `Features\` | what a window is used for: the bag, the bank, stacks, keys, moving a group, other characters |
| `Settings\` | the actions that change a setting, what the settings pages hold, and the window that draws them |

Why this split: the rules in `Logic\` run without the game, so they are checked in a second and over
every item of the game (see "Checking a change"). A window (`UI\`) knows nothing of what it is used
for; the bag and the bank are two descriptions given to the same `W.New`. The settings are a
description too: `Settings\Catalog.lua` lists every setting as data and draws nothing.

### Files

- `Locales\enUS.lua`, `ruRU.lua` — the texts. `Locales.lua` — `ns.L`, `ns.SetLanguage`, the list of languages.
- `Core\Core.lua` — `ns.Print`, `ns.Fail`, `ns.Safe`, events (`ns.On`), `ns.NextFrame`, `ns.AfterCombat`,
  start-up (`ns.OnLoaded`, `ns.OnStart`), the list of bag add-ons this one gives way to, the slash command.
- `Core\DB.lua` — `ns.DEFAULTS`, `ns.LIMITS`, `ns.Opt`, `ns.SetOpt`, `ns.InitDB`, the player's key
  (`ns.MOD_KEYS`, `ns.ModDown`); its header describes the saved data.
- `Data\ProfessionReagents.lua` — which profession's recipes use a reagent. `Data\ItemUses.lua` — what an
  item is for where its class does not say it (tools and gadgets, camp items). `Data\ItemTypes.lua` —
  the game's item classes and subclasses with their names, for the filter of a group.
- `Logic\Groups.lua` — the groups, the sections, the rule that gives an item its group (`G.GroupOf`,
  `G.BaseGroup`), the player's own groups, filters and names (`G.Configure`), the order inside a group.
- `Logic\Layout.lua` — where every cell goes: `Build` at opening, `Reconcile` while open, `Reflow` when a
  section collapses. Both views are laid out here (`ctx.view`; `lay.shelves` for the view "Shelves").
- `Logic\Store.lua` — the pinned strip, the slot a moved item goes to.
- `Game\Scan.lua` — the content of a set of bags (`C_Container`, `C_Item`), the bag types.
- `Game\Snapshot.lua` — `ns.Snapshot`: what each character of the account holds (bags, keys, bank, money),
  written at login, at the banker and as the bags change; read back as stacks for a window of a snapshot.
- `UI\Style.lua` — the themes (`ns.RegisterTheme`, `ns.UseTheme`) and the drawing with the one in use:
  the window chrome from the game's art, round buttons, the footer and its first currencies, the font of
  the numbers on items.
- `UI\ItemButton.lua` — the game's item button in a frame of ours.
- `UI\Window.lua` — a window: its parts, its data, opening, closing, updating. `WindowPlace.lua` — moving,
  the lock, the place on the screen. `WindowDraw.lua` — layout and painting.
  `WindowInput.lua` — [pointer behavior](02-texts-and-what-the-windows-show.md#pointer-behavior),
  clicks, drops, drag ordering and item menus.
- `Themes\` — one theme per file: its name, fonts, colours (`UI`: the settings panel's), art, and what
  it takes from an add-on it is made for. The header of the first one lists the members.
- `Features\Bag.lua` — the bag window, taking over the game's bag opening, the game's events, the strip
  of bag slots (the bank's too).
  `Bank.lua` — the bank window and its buttons. `Stacks.lua` — when stacks are one cell; collects partial
  stacks and moves items from ordinary bags to the bag made for them (`S.HomeSlotFor`), one step at a time.
  `WholeCell.lua` — a right click on a cell of several stacks at a vendor sells them all.
  `Keyring.lua` — the keys panel. `MoveGroup.lua` — a click on the swap cell after a group
  (`Logic\Layout.lua`, `ctx.swap`; with it off, the key + a click on a label or on the exchange button a
  group's «+» becomes under the key) while the bank is open moves a group between bags
  and bank (one stack per tick; what cannot go is skipped and told in one chat line).
  `Alts.lua` — the characters' menu on the portrait, the windows of a snapshot (another character's
  bags and bank, this one's bank away from the banker: `W.New` with `snapshot`, cells that only show,
  one at a time, put beside the live windows by `Alts.Place` until dragged; then each keeps its own
  place and lock, `pos`/`locked` "altBag" and "altBank", through `placeKey` in `W.New`),
  the counts per character in an item's tooltip and the gold list under the key, «Forget character».
- `Settings\Actions.lua` — every function that changes a setting or a list of the player and tells the
  open windows. The rest of the folder is the settings window (`ns.Setup`), beside the bag:
  `Kit\` — the controls, drawn with plain textures (`ns.UIKit`: button, tick, slider, drop, menu,
  field, scroll; each a class of `Kit\Widget.lua`). `Tabs.lua` — the eight tabs as data.
  `Catalog.lua` — every setting as data (its tab, kind, name, what it changes on the bag, when it is
  idle); `Changes.lua` — what differs from the defaults and how it is turned back; `Combat.lua` —
  what waits for the end of a fight. `Window.lua`, `Header.lua`, `Rail.lua`, `Dock.lua` — the window,
  its search and pipette buttons, the tabs, its place beside the bag. `Page.lua` — a page (a scroll of
  rows); `Rows\` — the kinds of rows; `Pages\` — one file per tab, each only says which rows stand
  on it. `Search.lua`, `Pipette.lua`, `Highlight.lua` — the search over the catalog, «What is this on
  the bag?», the gold outline of what a setting changes. `Groups\`, `Sorting\`, `GroupRules.lua`,
  `Picker.lua` — what the pages «Groups» and «Sorting» ask about groups and items.
  `Entry.lua` — `ns.OpenSettings` (/shelf) and the page in the game's Options: both open the window.

### How an item gets into its cell

`Game\Scan.lua` reads the slots → the window turns them into units (one per stack, or one per item when
stacks are merged; `W:MakeUnits` in `UI\Window.lua`) → `Logic\Groups.lua` gives every unit its group →
`Logic\Layout.lua` `Build` places the cells → `UI\WindowDraw.lua` `Draw` puts the frames there and
`Paint` fills them. Until the next opening only `Reconcile` and `Paint` run.

### Item interactions and combat

Item cells use `ContainerFrameItemButtonTemplate` so the game handles ordinary item clicks.
ShelfControl prepares a pool before combat. Creating a protected item button during combat
previously interfered with item use. Existing buttons are reused. If the pool runs short,
`ns.AfterCombat` schedules a layout retry on `PLAYER_REGEN_ENABLED`. This describes the
current implementation. The simulator alone cannot establish what the client blocks.

The bag integration uses `hooksecurefunc` and parks the original windows under a hidden parent.

### Theme integration

The original theme uses the game’s media. With EllesmereUI installed and the theme selected,
it can read the preferred number font and tracked currencies. The theme works without it.
The integration is isolated in `Themes/EllesmereUI.lua`.

### Saved data

Group and section IDs, theme IDs and setting keys persist in player profiles.
`ns.InitDB` handles migration when a stored value or its meaning changes.
Renaming a key without a migration can make an existing preference disappear.
