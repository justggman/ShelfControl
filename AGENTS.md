# Working on this add-on

For people and coding agents who change Shelf Control. Read it before the first edit: it says what the
add-on is, which decisions are not yours to change, where everything is and why, and how to check a
change. What the player sees is described in [README.md](README.md).

## What it is

A bag and bank window for **WoW Forever** (interface 16001). It needs no other add-on. Plain Lua 5.1,
no libraries. One window shows everything at once in small labelled groups; while it is open nothing
changes its place.

## Rules that do not bend

1. **No code from EllesmereUI or Baganator.** Both are "all rights reserved" (Baganator also forbids AI
   use). Reading them to learn how the game's API behaves is fine; copying or adapting their code is not.
   Art is the game's own; no EllesmereUI media is used. Our code is MIT. Only the theme made for
   EllesmereUI (`Themes\`) reads two things of an installed EllesmereUI (its font, the currencies ticked
   in its bag), and only while that theme is chosen; nothing may need it.
2. **The look is WoW Forever's own style.** The windows are drawn with the game's art and fonts; no
   other add-on or author is credited for the look, and nothing names the add-on's own authors. What a
   window is drawn with comes from a theme (`Themes\`, one file each, picked in the settings). A theme
   made for another add-on is the only file that names that add-on; elsewhere only the file's line in the
   `.toc`, rule 1, the list of bag add-ons this one gives way to (`ns.CONFLICTS`), the README's install
   step and the stand's fake of it name it.
3. **Item cells are the game's secure buttons** (`ContainerFrameItemButtonTemplate`), so a click does
   what the game does, also in combat. They are created before a fight and are moved, bound to another
   slot, shown or hidden **only out of combat**; in combat a window only repaints what its buttons
   already show and catches up at `PLAYER_REGEN_ENABLED` (`ns.AfterCombat`). A global function of the
   game is never replaced: it is hooked with `hooksecurefunc`, and the game's own windows are parked
   under a hidden parent instead of being hidden.
4. **Every text the player sees is a key in both `Locales\enUS.lua` and `Locales\ruRU.lua`.** No text in
   the code, except each language's own name and each theme's name (in its file). The stand fails when
   a key is missing in one of them or is not used.
5. **Saved keys are stable.** Group and section ids (`potions`, `sell`...), setting keys and the layout of
   `ShelfControlDB` are in players' saved files: rename nothing; when a meaning changes, convert the old
   value in `ns.InitDB`.
6. **The settings stay simple.** A setting is one switch, slider or list that a player understands
   without a manual, named with the plain words players use for it. No rule editors, no expressions, no
   priorities to tune. A feature without a proven benefit is removed, not hidden behind a switch.
7. **Opening the bag costs nothing a player notices.** Nothing slow runs when the bag opens or an item
   changes: no tooltip scans, no waiting for the server, no work per item that grows with the settings.
   `/shelf perf` says what the last layout cost; the stand keeps the pure part under a limit.
8. **Nothing is published by an agent.** No tag, release, CurseForge upload or page text without the
   maintainer's word. Secrets are never printed.
9. **A window says nothing of its own under the pointer until the player's key is held.** The key is the
   setting `modKey` (Alt or Ctrl, `ns.ModDown()`). Without it: an item shows the game's tooltip and
   nothing else, a button that is only an icon shows its name, labels, headers and plain cells show
   nothing. A section header says nothing with the key either (the maintainer asked twice to remove
   that tooltip, not to hide it). With it: the add-on's lines in tooltips, and the extra actions (right click opens
   the menu of an item: its group and its stock level; a click on a group label moves the group). A new extra goes under the key, never on a bare
   click or a bare hover. Shift is not offered: the game's own Shift+click on an item would act too.

## Texts and what the windows show

The maintainer's rule: no filler. These rules come from write-ups on what makes an interface read as
machine-made; the stands cannot check them, so check every new text and control against them.

Texts and names

1. A text that would fit any product is replaced by a concrete one: verbs, numbers, the thing's name.
2. A button is named by what it does ("Delete the group"), not "OK" or "Yes".
3. A label is a noun; where it is ambiguous it has the unit or the format.
4. One thing has one name in every window (a group is a "group" everywhere).
5. No exclamation marks, greetings or jokes. No advertising words, no claim that cannot be checked.
6. Sentence case; no full stop on a short label; no "Tip:" or "Note:" in front of a text.
7. A text never promises what the add-on does not do.

Tooltips and explanations

8. A tooltip that retells its label is deleted. One that stays tells something new: what a click does,
   how this differs from the control next to it, the unit, a consequence.
9. One plain sentence. An explanation under a control says only what the value is for.
10. Try to remove the text: if everything is still clear, it stays removed. A paragraph becomes a
    sentence, a sentence becomes a label.
11. An error says what to fix. An idle control says why it is idle (`offTip`).
12. A question before an action names the thing and what happens to it, and its button repeats the
    action. Only an action that cannot be undone, or that costs the player his own work, asks first.

What is on screen

13. An empty list says in one sentence what will be here and how to put it here.
14. An icon, a dot, a number or a mark is there only when it reports something real.
15. One main action per page; the rest are quiet (the reset buttons at the bottom of the settings).
16. Nothing moves or animates unless the movement explains an action.
17. A setting is in one place of the window, not two.
18. Parts are told apart by space and a heading, not by a box around everything. One accent colour; no
    glow, no coloured shadows, no emoji instead of icons.

## Product decisions (ask the maintainer before changing)

- One bag in which everything is visible at once, in labelled groups with fixed places. No tabs, no
  side panel, no row "New", no "why is this item here" line in tooltips.
- The look is WoW Forever's own style (rule 2); another look is another theme, picked under «Theme».
- The window is sorted anew **every time it opens** and stays frozen while it is open. There is no
  "lay out again" button.
- **The sorting is the player's: all of it is shown and all of it can be changed.** The maintainer:
  "it is his bag and for him to decide how and why it is sorted"; "readable and clear, and the logic is
  not hidden from the player". Three ways, all kept:
  - in the settings, the page of a group lists under "What goes here" everything that sends an item to
    it - the words of a name, the conditions and the item types that are there now, the single items -
    and each row goes to another group from its own button; "Add a rule" brings a condition or a type
    from another group;
  - in the bag, an item dropped on a group label: the window asks whether this item alone moves or
    everything like it;
  - in the bag, the menu of an item (the player's key + right click): a group picked there is the move
    of that one item. He asked for it: "a menu like: this item goes to this category".
  What he rejected on the way, do not bring back: a line of text on what a group takes that cannot be
  edited, a tick list of item types hidden in a drop-down, and one page with all ninety conditions and
  types as rows ("how would a person redefine these"). The rules are read group by group, in the
  player's words; the types of a class that are mostly in one group are one row.
- **Profiles**, as in Forever++: the profile "Standard" is the add-on's own sorting and settings, always
  there, never renamed or deleted; a player who wants another one copies the profile in use under a
  name of his own (or makes a clean one) and changes that. A profile holds the settings and all the
  sorting; each character uses one. Pins, stock levels, the language and the theme are not in a profile.
- How an item finds its group, first match wins: the player's move of that item → a group that names
  a word of its name → a condition (quest item, grey, loot inside, tool...) → its item type. Conditions
  and types each have one group: the one they came with or the one the player moved them to.
- The built-in groups go by what an item is for, not by where the game files it: a Philosopher's Stone
  is a tool although the game calls it armor. A group must be one a player would look into for that item.
- The settings page "Groups" has a column with every section and its groups. The player picks one there
  and the page is about it: its title says so ("Group «Potions»"). Nothing on a group's page is only
  read. Groups and sections are created, renamed and deleted there; any group can stand in any section.
- No mark on recipes the character can learn: it does not belong to a bag (decided 2026-12-06).
- Stacks of one item are one cell with their sum, except while things are handed over by the stack (the
  bank, a trade, the mailbox, the auction house are open): there every stack has its own cell. The bank
  window never merges.
- The bank has the bag's settings unless the player turns that off.
- "Sell all to vendor" never sells an item without a vendor price, a quest item or a pinned item.
- The settings window is the add-on's own and must not look like the game's default options (a page of
  default checkboxes was rejected in 0.1.0), nor copy another add-on's panel. Its logic stays: pages as
  tabs, rows of two controls.

### An add-on of its own

- The add-on needs no other add-on: no dependency in the `.toc`, a settings window of its own
  (`Settings\Window.lua`, `Settings\Widgets.lua`). What a theme takes from an add-on it is made for is
  read in that theme's file, and only while that theme is chosen and that add-on is installed.
- Everything a window is drawn with (fonts, colours, art) comes from the theme in use: `UI\Style.lua`
  draws, and the theme's members are read as members of `ns.Style` (`St.FONT`, `St.UI`...). Like the
  language, the theme is the account's and is taken when the interface loads, so a file reads a theme's
  value when it draws, never into a local while the file loads (the saved choice is not known then).
- The name is **Shelf Control** (the maintainer's choice): the folder and `.toc` are `ShelfControl`, the
  saved variables `ShelfControlDB` and `ShelfControlCharDB`, the frame prefix `ShelfControl`, the command
  `/shelf`, the stand's globals `SC_`. The game keeps the saved variables in files named after the
  add-on's folder (`WTF\...\SavedVariables\<folder>.lua`): renaming the folder starts every player's
  settings anew (rule 5).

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
| `Game\` | reading the bags from the game |
| `UI\` | the drawing of the look and one bag-style window: frames, drawing, input |
| `Themes\` | the looks a player can pick: fonts, colours, art, one theme per file |
| `Features\` | what a window is used for: the bag, the bank, stacks, selling, keys, moving a group |
| `Settings\` | the actions that change a setting, what the settings pages hold, and the window that draws them |

Why this split: the rules in `Logic\` run without the game, so they are checked in a second and over
every item of the game (see "Checking a change"). A window (`UI\`) knows nothing of what it is used
for; the bag and the bank are two descriptions given to the same `W.New`. The settings pages are a
description too: `Settings\Pages.lua` draws nothing and does not know what draws it.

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
  section collapses.
- `Logic\Store.lua` — the pinned strip, stock levels and ghosts, what "Sell all" sells, the slot a moved item goes to.
- `Game\Scan.lua` — the content of a set of bags (`C_Container`, `C_Item`), the bag types.
- `UI\Style.lua` — the themes (`ns.RegisterTheme`, `ns.UseTheme`) and the drawing with the one in use:
  the window chrome from the game's art, round buttons, the footer and its first currencies, the font of
  the numbers on items.
- `UI\ItemButton.lua` — the game's item button in a frame of ours.
- `UI\Window.lua` — a window: its parts, its data, opening, closing, updating. `WindowPlace.lua` — moving,
  the lock, the place on the screen. `WindowDraw.lua` — frames put where the layout says (`Draw`, out of
  combat) and what they show (`Paint`, any time). `WindowInput.lua` — tooltips (all of them behind the
  key, see rule 9), clicks, drops, order by dragging, the menu of an item, the stock level box.
- `Themes\` — one theme per file: its name, fonts, colours (`UI`: the settings window's), art, and what
  it takes from an add-on it is made for. The header of the first one lists the members.
- `Features\Bag.lua` — the bag window, taking over the game's bag opening, the game's events, the strip
  of bag slots (the bank's too).
  `Bank.lua` — the bank window and its buttons. `Stacks.lua` — when stacks are one cell. `Sell.lua` —
  "Sell all to vendor". `Keyring.lua` — the keys panel. `MoveGroup.lua` — the key + a click on a label
  moves a group between bags and bank.
- `Settings\Actions.lua` — every function that changes a setting or a list of the player and tells the
  open windows. `Pages.lua` — what the three pages (Bag, Bank, Groups) hold, told row by row to a builder:
  a page only shows values and calls an action (its header describes the builder, the kinds of controls,
  the column of a page and the window's services). `Widgets.lua` — the controls, drawn with plain
  textures in the theme's colours (`ns.SettingsKit`). `Window.lua` — the settings window: that builder,
  the tabs, the column, `ns.SettingsUI`, `ns.OpenSettings`, the page in the game's Options.

### How an item gets into its cell

`Game\Scan.lua` reads the slots → the window turns them into units (one per stack, or one per item when
stacks are merged; `W:MakeUnits` in `UI\Window.lua`) → `Logic\Groups.lua` gives every unit its group →
`Logic\Layout.lua` `Build` places the cells → `UI\WindowDraw.lua` `Draw` puts the frames there and
`Paint` fills them. Until the next opening only `Reconcile` and `Paint` run.

## Where to change what

**A text.** Add the key to `Locales\enUS.lua` and `Locales\ruRU.lua`, read it as `ns.L.KEY` (or
`ns.L.F("KEY", ...)` for a format). Check it against "Texts and what the windows show". The game's fonts
do not draw every character: stay with letters, digits, usual punctuation, « » and —.

**A language.** Copy `Locales\enUS.lua` to `Locales\<code>.lua`, translate, list the file in the `.toc`
before `Locales\Locales.lua`, and add the code to `ns.LANGUAGES` and `ns.LANGUAGE_NAMES` in
`Locales\Locales.lua`. For the names of the item types add the code to `LANGUAGES` in
`tools\build_item_types.py` and build `Data\ItemTypes.lua` again.

**A theme.** A file in `Themes\` that calls `ns.RegisterTheme(id, theme)` with the members of the first
theme (its header says which may be left out), and its line in the `.toc` after the themes already there:
the game loads only the files the `.toc` lists. The settings page «Bag» then offers it under «Theme»; the
first theme the `.toc` lists is the default. The id is in players' saved settings (rule 5).

**A setting.** Its default in `ns.DEFAULTS` (`Core\DB.lua`; a number also in `ns.LIMITS`; in
`ns.PER_WINDOW` if the bank may have its own value), a row on a page of `Settings\Pages.lua`
(`Toggle(...)`, `Slider(...)`, or a control table of another kind), its text `OPT_...` in both languages
(and `OPT_..._TIP` only if it tells something the label cannot). Read it with `ns.Opt(key, win)`.
`ns.SetOpt` already makes the open windows lay out again (`ns.OnSettingChanged` in
`Settings\Actions.lua`); anything else that changes saved data is a function there. A control that
depends on another one gets `off` and `offTip`: it stays on the page, idle, and says why. Before adding
a setting, re-read rule 6.

**A kind of control the pages lack.** Describe it in the header of `Settings\Pages.lua`, make its frame
in `Settings\Widgets.lua` and bind it in `Settings\Window.lua` (`MAKE.<kind>`). The pages never touch a
frame.

**A tooltip or an extra action in a window.** `UI\WindowInput.lua`, behind `ns.ModDown()` (rule 9).
The game rebuilds an item's tooltip several times a second (`UpdateTooltip`): a line added only when the
pointer comes vanishes, so the window adds its lines after every rebuild (`W:NewHolder` in `UI\Window.lua`).

**A built-in group.** In `Logic\Groups.lua`: its id in `G.GROUPS` (the default order) and `G.SECTION_OF`,
the group that takes its items when it is switched off in `G.FALLBACK` (optional; the default is
"Miscellaneous"), and what leads to it: item types in `TYPE_GROUP` / `CLASS_GROUP`, or a condition
(below). Its name `["grp.<id>"]` in both languages. Then run the rules over every item (below) and look
at what moved.

**A condition.** What an item is besides its type (`G.CONDITIONS`, checked in that order before the
type): its id in `G.CONDITIONS` and `G.CONDITION_GROUP`, its check in `Base` of `Logic\Groups.lua`, its
text `["cond.<id>"]` in both languages (the question after a drop and the group's page show it). Do not
add lists of item ids to the code: the only lists are generated from the game's own data
(`Data\ItemUses.lua`, `Data\ProfessionReagents.lua`); a wrong item is fixed in the rule of the script
that builds them. Run the rules over every item afterwards.

**Something a window is used for** (a button, a new panel). A file in `Features\`. A toolbar button is
added in the window's `buttons` function (`Features\Bag.lua`, `Features\Bank.lua`); what the key + a
click on a label does is `onLabelClick`. A window is described by the table given to `W.New` (`UI\Window.lua`).

**The data files.** `python tools\build_profession_reagents.py <recipes.tsv>`,
`python tools\build_item_uses.py <tables dir> <recipes.tsv> [--cache items.db]` and
`python tools\build_item_types.py <tables dir>`; each script's header says where its input comes from.

## Checking a change

Two stands, fastest first. They need Windows PowerShell and Python with
[lupa](https://pypi.org/project/lupa/) (`-Python <python.exe>` if it is not in `..\.venv`).

```powershell
powershell -ExecutionPolicy Bypass -File tools\test.ps1
```

The rules in `Logic\`, `Core\DB.lua` and `Game\Scan.lua` in real Lua 5.1, no game (`tests\run_test.py`,
`tests\harness.lua`). Also checks the texts: every key in both languages, every key used.

```powershell
powershell -ExecutionPolicy Bypass -File tools\sim.ps1
```

The windows on the game's own templates in [wow-ui-sim](https://github.com/Osso/wow-ui-sim) (its
Forever build), with a fixed bag content and no other add-on (`tests\sim\cases`, the stand
`tests\sim\stand`; a case about what a theme takes from another add-on puts that add-on in place with a
helper of `tests\sim\stand\Stub.lua`). The settings are checked twice: what the pages hold, told to a
builder that only keeps the rows (`12_settings_pages.lua`), and the window itself, used as a player uses
it (`13_settings_window.lua`). Skipped when the simulator is not installed.

A temporary `.lua` written for `wow-sim` by hand must be UTF-8 without a BOM.
`lua-errors` swallows `print`; to see text a script prints, run it through `run-tests`.

A picture of a scene (`tests\sim\scenes\<scene>.lua`), to look at a change of the look; `-Wide` gives
the whole screen, which the settings window (the `settings-*` scenes, in Russian) needs:

```powershell
powershell -ExecutionPolicy Bypass -File tools\sim.ps1 -Shot bag -Out C:\some\bag.png
powershell -ExecutionPolicy Bypass -File tools\sim.ps1 -Shot settings-groups -Wide -Out C:\some\groups.png
```

The group rules over every item of the game, after any change of `G.ClassGroup` or the data files:

```powershell
python tools\audit_groups.py <tables dir> --lang ruRU --cache <items.db>
```

It prints, for every item class and subclass, the groups its items go to, with counts and example names
(`--group misc` lists everything that reaches one group; `--cache` adds the items the server sends and
the tables do not hold). Read the lines that changed, and ask of each: would a player look for this item
in this group?

**The stands are not the game.** The simulator draws the title band and the bottom corners of the
window border differently (the corners stand inside the window there; in the game the border is whole),
its stand has no icons for an item named by id, and a case "in combat" checks what the add-on holds
back, not what the game would refuse. In a report say what passed on which stand and state plainly that
the change was not tried in the game until someone did. Add a case when you add behaviour; do not grow
the stands for their own sake.

`tools\deploy.ps1` copies the add-on into a local WoW Forever after both stands pass. It refuses
while the game runs, and removes from the add-on's folder in the game every file the `.toc` does not list.

## Code style

- A file starts with a comment that says what it is for and what it relies on. Comments say why, not what.
- One job per file; when a file grows a second job, it gets a file of its own in the same layer.
- Shared things live in `ns` under a clear name; locals for everything else. The only globals are the
  frames' names (prefix `ShelfControl`), the saved variables and the slash command.
- A function of the game that some client may lack is checked before it is called; an event handler or
  a click runs through `ns.Safe`, so that an error is written to chat once instead of vanishing.
- A refusal is said where the game says its own (`ns.Fail`, the red line); a result goes to chat (`ns.Print`).

## Releases

The first `## x.y.z` heading of `CHANGELOG.md` is the version. A tag `v*` builds the package with the
BigWigsMods packager and uploads it to CurseForge (`.github\workflows\release.yml`, `.pkgmeta`). The
package holds only what players need: `tests`, `tools`, `docs`, this file and the Russian README are
left out. Tagging is the maintainer's step.

`tools\release.ps1` is the release in one run, once the maintainer said yes to the version and the top
`## X.Y.Z` of `CHANGELOG.md` is committed on `main`: it checks first (game closed, clean `main` not behind
`origin`, no tag `vX.Y.Z` here or on `origin`), runs `tools\deploy.ps1`, makes the annotated tag, pushes
`main` and then the tag, and waits up to `-WaitSeconds` (90) for the Release run. The last line is
`RESULT <word>: ...` with an exit code (the list is at the top of the script); `actions-not-started` or
`actions-running` means the tag is on GitHub and the run will do the rest when Actions works again.
`-DryRun` only checks and builds a test package; `-Status` tells where the release of a version stands.

`-ManualUpload` is only for when the maintainer wants the release now while Actions is down, and only on
their word: it builds the package from the tag as the packager does (`tools\release_pack.py`, byte for byte
the packager's files), puts it into the GitHub release, uploads it to CurseForge (user variable
`CF_API_KEY`, never printed) and writes the CurseForge file id into the release notes. The workflow skips
a tag whose release already holds the package, so a run that starts later adds no second file.
