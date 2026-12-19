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
    everything like it (the question says what each answer moves; after "everything like it" the chat
    says where in the settings it is taken back). Only for an item of that same window: an item carried
    from the other window (bank <-> bags) is put into the window wherever it is let go - a name, a "+",
    a cell with another item - and stands in its own group; it is never a move to a group and never the
    game's swap (a player's report of 2026-12-08). Not yet tried in the game;
  - in the bag, the menu of an item (the player's key + right click): a group picked there is the move
    of that one item. He asked for it: "a menu like: this item goes to this category".
  What he rejected on the way, do not bring back: a line of text on what a group takes that cannot be
  edited, a tick list of item types hidden in a drop-down, and one page with all ninety conditions and
  types as rows ("how would a person redefine these"). The rules are read group by group, in the
  player's words; the types of a class that are mostly in one group are one row.
- **Profiles**, as in Forever++: the profile "Standard" is the add-on's own sorting and settings, always
  there, never renamed or deleted; a player who wants another one copies the profile in use under a
  name of his own (or makes a clean one) and changes that. A profile holds the settings and all the
  sorting; each character uses one. Pins, the language and the theme are not in a profile.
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
- **A part split off a stack** (2026-12-15, the maintainer approved both after a player's report «there is
  nowhere to put the split part»): let go on a «+», a group's name, a section header or the ground of its
  own window, the part goes into a free slot that takes it - no question, no move, no pin (a whole stack
  dropped on a name still asks). Where it lands it keeps a cell of its own while the window is open, also
  while the bag merges stacks; at the next opening it is one cell with its stack again. No free slot: the
  window says so and the part stays on the cursor.
- The bank has the bag's settings until the player turns on "Separate bank settings" (the name and its sense
  were confirmed on 2026-12-08, over "Sync with the bag's settings").
- Inside a settings tab the order is by weight, not by kind of control: a block that changes more of the bag
  stands above one that changes less, and so do the rows inside a block. "Appearance" opens with the layout
  (the bag view first), the colours of special bags are its last block. The tabs themselves stay "Bag"
  and "Appearance": moving the small things to a tab "More" was rejected on 2026-12-08.
- The bag has two views, one setting ("Bag view", key `view`) for the bag and the bank: "Sections"
  (`headers`, called "Standard" until 2026-12-09) and "Shelves" (`shelves`, the view of a new install since 0.18.0: the maintainer, 2026-12-10, "the add-on is called Shelf Control"; whoever played before keeps "Sections", `Core\DB.lua`). The maintainer asked for shelves as a second view on 2026-12-08,
  after rejecting the compact layout and a plain grid; the names of the views and the details of "Shelves"
  (the icon column, no folding of groups, names on tags only under the key) were chosen by an agent; he saw
  them in the game the same day and kept them. A collapsed section goes to the bottom row, which he is fine
  with; on his word a setting keeps it in its place (`shelfCollapsed`: bottom / stay / slim, which replaced `shelfStays` on 2026-12-09).
  The strip "Pinned" has a pin there for its name, in a ring like the sections' icons: he asked for art
  of the game that does not stand out. Every setting works in both views; one that only a single view needs
  stays on its page and goes idle with a hint in the other.
- «Pinned» (RU «Закреплённое») is a group like the others (2026-12-11): every setting of it is on its page
  in «Группы», none elsewhere; a click on its name folds it. Empty groups: one dropdown above the list
  (hide all / show all / tick which), as in EllesmereUI. His rule: no setting is set in two places.
- Special bags keep a colour per bag type (confirmed 2026-12-08).
- A section dragged onto a group's row in the settings stands next to that group's section (confirmed
  2026-12-08).
- The Russian name of the group "Gear" is «Экипировка», the game's own word (decided 2026-12-08).
- The add-on sells nothing. "Sell all to vendor" was removed on 2026-12-08: selling is not about how the
  bag looks and is left to another add-on. The group "For the vendor" only sorts.
  One exception, asked for on 2026-12-08: a right click at a vendor on a cell that stands for several
  stacks sells all of them (`Features\WholeCell.lua`). It is the game's own click made to do what the
  cell shows, not a button of ours: no setting, nothing sold that the player did not click.
- No stock levels. They were removed on 2026-12-08 with their bar on the icon, the grey "0" of a used-up
  item and the box in the item's menu: the maintainer cut them, not a switch. A used-up item leaves a gap.
- The settings are the add-on's own and must not look like the game's default options (a page of
  default checkboxes was rejected in 0.1.0), nor copy another add-on's panel. Since the «Живая сумка»
  they live on the bag itself (the gear, /shelf, one button in the game's Options); the old window is gone.

### An add-on of its own

- The add-on needs no other add-on: no dependency in the `.toc`, settings of its own
  (`Settings\`, its controls in `Settings\Kit\`). What a theme takes from an add-on it is made for is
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
- **The swap cell** (2026-12-10, a player did not find the move under the key): while the bank is open,
  in both windows, every group that holds something movable (not pinned) has one more cell after its
  «+» (after its last item with the «+» off); a click moves the whole group, no key. A group that fills
  its rows gets it on a row of its own: the window may grow a row or two while the bank is open. An
  empty group has none. The setting `swapCell` (next to the «+» cells, on by default) turns it off;
  then the key turns the «+» into the button and badges the names, as before. The «+» does not change.
- **The «+» always ends a group** (2026-12-19, the maintainer's choice, after "with many items in one
  place Alt shows no «+» at the end"). It stands right after the group's last item; when that row has no
  room for it (judged by where the last item really is, not by the count), it goes to a new row. No
  exceptions: with the «+» cells on a group that fills its rows gets the «+» on a row of its own and the
  window grows a row; with them off the «+» shows only under the key, and a row opens for it while the key
  is held (`L.Reflow`, the same path as the tags of «Shelves»). An empty group keeps its one «+»; the swap
  cell stays after it; the snapshot windows of other characters have none.
- **Where the free slots stand** (2026-12-10, the maintainer's choice; mockup and report in
  `EllesmereUI_Bags\docs\design\empty-slots-placement\`). The block of «Empty» cells (one per kind of
  bag) never breaks over two rows. «Where» (`emptyCorner`, 4 corners, default top right) moves only
  the block. Top: at the end of the last row of «Pinned» when it fits whole after the «+» and one empty
  column; with «Pinned» off, or the bank's empty strip that shows only while an item is dragged, the
  top row stays with the block alone in it («Sections»: «Empty» at its left, like «Pinned»); with the
  row of «Pinned» full, a row of its own right under it. The block never goes into a shelf (the
  player: «Pinned» must not take away the place of the free slots). Bottom: the last row (the icons of
  collapsed shelves, else the last row of the last shelf; «Sections» with a label «Empty» of its own),
  else a row of its own at the bottom. «In a row with items» (`emptyInline`) off: always a row of its
  own in the corner. «Show every free slot» (`emptyEach`): always a shelf of their own at the bottom,
  the corner and the row switch are greyed.
