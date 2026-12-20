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
the game loads only the files the `.toc` lists. The first theme the `.toc` lists is the default; with a second theme the choice needs a setting
in `Settings\Catalog.lua` (tab «General»), there is none while there is one theme. The id is in players' saved settings.

**A setting.** Its default in `ns.DEFAULTS` (`Core\DB.lua`; a number also in `ns.LIMITS`; in
`ns.PER_WINDOW` if the bank may have its own value), its description in `Settings\Catalog.lua`
(tab, kind, the key of its name, `part`: what it changes on the bag), its row on the tab's page in
`Settings\Pages\` (`self:Set("key")`), its text in both languages (a tip only if it tells something
the name cannot). Read it with `ns.Opt(key, win)`. `ns.SetOpt` already makes the open windows lay out
again (`ns.OnSettingChanged` in `Settings\Actions.lua`); anything else that changes saved data is a
function there. «Changed», the search and the pipette find the setting through the catalog: nothing to
add for them. A setting that depends on another one gets `idle`: it stays on the page, pale, and says
why. The catalog groups related controls and provides a single place to change each setting.

**A kind of control the window lacks.** The control is a class in `Settings\Kit\` (a child of
`Kit.Widget`), its row a child of `Rows.Setting` in `Settings\Rows\Controls.lua`, picked by the
setting's `kind` in `Rows.For`. Pages never touch a frame.

**The settings window** (the gear, /shelf, the button in the game's Options). Which rows a tab holds is
in its file in `Settings\Pages\`; how a row looks and fits a width is in `Settings\Rows\`; sizes and
colours are in `Settings\Kit\Look.lua`. `Settings\Window.lua` is the window: the tab shown, the page
over it, where it stands beside the bag. Texts are `SET_...` (older ones `OPT_...`).

**A tooltip or an extra action in a window.** `UI\WindowInput.lua`, uses `ns.ModDown()` for modifier actions. See [pointer behavior](02-texts-and-what-the-windows-show.md#pointer-behavior).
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
