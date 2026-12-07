<!-- Part of "Working on this add-on". Index: ../../AGENTS.md -->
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
