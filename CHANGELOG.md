# Changelog

## 0.23.0

- Items return to the bag made for them. When your reagent, herb, leather or other special bag was full and reagents landed in an ordinary bag, they move over as soon as the special bag has room: when you open the bag and shortly after items change. This frees ordinary slots.
- Partial stacks now combine inside the special bag, not out of it.
- This works while grouping of identical items is on, also inside the personal bank, and pauses in combat, during trades and while a vendor, the mailbox or the auction house is open. Stacks you split by hand stay where you put them.

## 0.22.0

- Grouping combines compatible partial stacks when enabled, when you open the bag, and shortly after items change. Each stack stays within its limit.
- While the personal bank is open, its stacks are combined within the bank. Bag collection resumes when the bank closes. Collection pauses during trades and while the mailbox or auction house is open.
- Stacks you split by hand stay separate until you close their window.
- The «+» cell now always stands after a group's last item, also when the group fills its rows: then it goes to a new row. With the «+» cells turned off, holding Alt shows it the same way and opens that row while you hold the key.

## 0.21.0

- Consumables line up by use, weaker on the left: «Potions» holds what you use in a fight (healing potions, bandages, mana potions, potions that restore both, speed potions), «Elixirs» what you use before one (buffs, water walking and the like, sharpening stones), «Food» your provisions (food, water, alcohol). The use and its strength come from the game's spell data; what it does not describe stays where its item type puts it.
- Fishing lures are in «Tools», right after the fishing pole, weaker first.
- Your own choices stay as they were: items you moved yourself keep their place, and «All like it» moves every item of the same type. Under «Changed» a consumable type you moved shows «by use» as where it was before.
- A part of a stack split off with Shift-click and let go on a «+», a group name, a section header or the empty space of the window goes into a free slot and keeps a cell of its own until the window closes.

## 0.20.0

- The new «Personal» shelf holds «Camp», «Tools» and «Sets». By default it is the first regular shelf, directly below «Pinned» when «Pinned» is at the top. Empty groups stay hidden by default. Existing profiles keep their custom group positions, sorting rules and pinned items.
- «Camp» keeps all camp items in one group, ordered by purpose. This includes the Scarlet Banner, the Adventurer's Tent, the Fishing Rack, the Fishing Hut, the Fish Bowl and crafting stations.
- «Tools» groups profession tools regardless of which professions your character knows. Consumables and reagents follow their own rules. A tool saved in an equipment set goes with its named set.

## 0.19.0

- «Pinned» is a group like the others, at the top of the list in «Groups». Its page: its name, shown or hidden, above or below the groups, folded on the bag; what goes into it: the items you pinned (a click on one unpins it), the words of the name, conditions and item types.
- Carrying an item you pinned, the «+» at the end of «Pinned» turns to «×»: drop it there and the item is unpinned and goes back to its shelf.
- A click on the name of «Pinned» on the bag folds it to its name and the number of its items; another click opens it.
- «Groups» → «Empty groups»: one list for every group — hide them all while empty, show them all, or tick the ones to hide. «Even empty» on a group's page and «Hide empty "For the vendor"» are gone; your choices moved into this list.
- «Sets»: each equipment set is a group of its own, named after the set. An item saved in several sets goes with the first of them by name.
- In a fight the bag keeps up: looted items show at once, and folding, moving the window, settings and other characters' bags work in combat too.
- Cells → «Also single items»: exact copies of things the game does not stack (chests and lockboxes, recipes and books, empty bags and quivers, soul shards, other) go into one cell, each kind ticked on its own. Weapons and armor never merge.

## 0.18.1

- Settings: every tab is two columns of sections with gold headings, and nothing is folded away anymore. In the narrow window the columns stand one under the other.

## 0.18.0

- A new install starts with the view «Shelves»: every section is a shelf of items behind its icon. If you already play with the add-on, your bag stays as it is: «Sections» is kept for you and listed under «Changed». Either view is one click away in the settings, «Bag view».
- Settings, «Cells»: «Size of numbers» is an ordinary line right under «Cell size», no longer folded away.

## 0.17.0

- New settings: a window of its own beside the bag, with eight tabs — «Bag view», «Cells», «Window», «Groups», «Sorting», «Bank», «General», «Changed». A choice is a picture of what the bag will look like, and the bag changes as you click. The old settings inside the bag are gone; your saved settings keep working.
- «Find a setting» in its header searches every tab. «What is this on the bag?»: click a part of the bag and the window opens the settings of that part.
- «Changed» lists everything you set differently from the start, with a way back for each. Every tab has «As it was at first», and a changed setting has its own «Back to…» beside it.
- With the bank open, or with no room beside the bag, the window is narrow: the tabs are pictures only.

## 0.16.0

- The free slots stand at the top right by default, at the end of «Pinned»; with «Pinned» off, a row of their own at the top. They never go in among the items of a shelf and never break over two rows.
- «Free slots» → «Where»: a click on one of the four corners. «In a row with items if it fits» (on at first): off, the block is always a row of its own in that corner. «Show every free slot» keeps them at the bottom, as before.

## 0.15.0

- The bank anywhere: the chest, now the first round button of the bag, shows your bank as it was at your last visit to a banker. Where the slot counter stands it says how long ago that was; the window is darker and greyer, its items dimmer, so it does not pass for the real bank. Opening the bank at a banker replaces it. Before the first visit it says where the bank will come from.
- Your other characters: a click on the portrait (the gold arrow on it) opens the game's menu of your characters, with «Inventory», «Bank» and «Forget character…» for each one. Their bags and bank open in the same darker windows: search, tooltips and Shift-click links work, nothing can be moved or used. A character is in the menu after one login with the add-on, the bank after one visit to a banker.
- These windows stand beside your bag, where the bank opens, and never on top of your bag; with the bank open, to the left of it. One at a time: the next one you open takes the place of the one shown. Asked for in combat, one opens when the fight ends.
- They can be dragged: the bags of a snapshot and the bank of a snapshot each keep the place you drop them at, with a lock of their own in the footer, apart from your bag's and your bank's. Resetting the settings puts them back beside your bag.
- While the bag searches, the menu shows how many of what it finds each character holds.
- With the key held, an item's tooltip lists how many each character has, in bags and in the bank, with the total, and the money in the footer lists the gold of each character.
- While the bank is open, every group that holds something has a swap cell after its «+», in the bag and in the bank: a click on it moves the whole group to the other window, no key needed. A group that fills its rows gets it on a row of its own. «Free slots» → «Cell to move a group to the bank and back» turns it off (on at first); then Alt turns the «+» into the bank button, as before.

## 0.14.0

- «Open with» (settings, «Window»): the bag opens with the bank, a vendor, the mailbox, the auction house, a trade, the character's equipment tab and a profession window, and closes with it. Each is a switch; all are on except professions. A bag you opened yourself stays when the window closes.
- Fix: closing the mailbox no longer closes a bag you opened before it.

## 0.13.1

- Fix: «Reload» after a new language or theme in the settings now reloads the interface. Before, WoW Forever refused it with «Interface action failed because of an AddOn», and the new choice waited for the next /reload.

## 0.13.0

- The bag view «Standard» is now called «Sections». Saved settings keep working.
- Groups that share a row are told apart without extra space: «Where a group ends» — gap only, line, tint, or line and tint (the default: line and tint in «Shelves», tint in «Sections»).
- «Groups in a row»: «On the cell columns» (the new default) leaves one empty cell between two groups, so every group starts on a column; «Own gap» keeps a set gap of 10 to 36 px.
- «Density» for each view: Compact, Normal, Spacious. The exact sizes are under «All numbers».
- «Sections»: «Section header» — Full, Slim (the default), Thin. «Hide empty "For the vendor"» shows that group only with something in it (off at first).
- «Shelves»: with the key held, the names of the groups open rows of their own and no longer cover the items; «Names under the key» → «Over the items» keeps the window still. «Group names»: while the key is held, where a shelf has 2+ groups, or always.
- «Shelves»: «Collapsed shelf» — to the bottom row, stays in place, or a slim bar in place. It replaces «A collapsed shelf stays in place».
- With the key held, every group's name has the round bank button, also when «Reserve cells» is off. With «Reserve cells» off, the bank no longer adds «+» after the groups.
- Fixes: custom section icons have the ring of the built-in ones; «Pinned» stands on the cell grid and leaves no empty row at the bank; with 6–7 columns the title no longer runs into the counter; free slots stay in the item columns.

## 0.12.0

- The settings open right on the bag. The gear button on the bag, /shelf and «Open bag settings» on the add-on's page in the game's Options put the bag into the edit mode, with a panel at its side. Each change shows on the open bag at once. «Revert changes» takes back everything changed since the settings opened.
- A click on a part of the bag opens its settings in the panel: the window, a group, a slot, the free slots, the money line. The same parts are listed in the panel too.
- Groups and sections are set up in the panel: whether they are shown, their name, words, rules and single items. Their order changes by dragging, in the panel or on the bag. An item dropped on a group's name asks whether to move it there.
- The bank, profiles and general settings are in the panel as well. The bank's own settings need the banker open.
- The old settings window is gone.

## 0.11.1

- A bind-on-equip weapon or piece of armor that is already bound (it was worn once) lies in «Gear», not in «For the auction»: it cannot be sold there.

## 0.11.0

- A whole group goes to the bank and back by one click on its «+». While the bank is open, the «+» after the groups stand in the bags and in the bank even when «Reserve cells» is off (the setting is not changed; they go when the bank closes). With the add-on key held (Alt, or Ctrl if chosen in the settings) the «+» of a group that holds something turns into a round exchange button, the same in both windows; a click on it moves the group, and its tooltip says where. Without the key the «+» is what it was: a place to drop an item. The key + a click on a group's name moves the group as before.
- When a group is moved and not all of it goes, one chat line says how many went and why: no free slot, an item in use, or the bank closed. Before, the move stopped at the first stack that could not go.

## 0.10.2

- An item carried between the bank and the bags is put into the window it is let go over, in its own group, wherever that is: a group's name, a «+», a cell with another item, the space between. Before, a drop on a name or a «+» asked about moving the item to that group and left it where it was, and a drop on a cell with another item swapped the two. Let go over a stack of the same item it goes onto that stack, as in the game. A part of a stack (Shift-click) goes the same way.
- The question about moving an item to another group says what each answer does. After «All like it» the chat says what moved and where in the settings it is taken back.
- A right click at a vendor on a cell that stands for several stacks sells all of them. Before, the cell showed the sum (20 + 5 = 25) and the click sold one stack. One click sells at most 12 stacks, as many as the vendor keeps for buyback; the red line says when some are left, and the next click sells them. A click with Shift, Ctrl or Alt, and a click on a single stack, are as they were.

## 0.10.1

- New setting for the view «Shelves»: Settings → Appearance → «A collapsed shelf stays in place». On: a collapsed section keeps its place as a row one cell high, with its icon and the number of its items. Off, as before: its icon goes to the bottom row.
- In «Shelves» the strip «Pinned» has an icon like a shelf: a pin in a ring in place of the word. Its items stand in the same columns as the items of the shelves. Pointing at the icon names the strip; an item dropped on it is pinned.

## 0.10.0

- New bag view «Shelves» in place of the compact layout. Settings → Appearance → «Bag view»: «Standard» (the bag as it was, chosen at first) or «Shelves». Who had the compact layout on gets «Shelves». The bank takes the same view.
- In «Shelves» every section is a shelf: its icon stands at the left and its items go to the right of it, so no row of the window is spent on text. The groups of a section stand on its shelf with a gap between them. The window is one cell wider than in «Standard» and lower.
- A click on a section's icon collapses the section: the icon goes to the bottom row and shows the number of its items. The free slots stand at the right end of that row. Pointing at an icon names its section; a section you made shows the first letters of its name instead of a picture.
- In «Shelves» the names of the groups show while the modifier key (Alt or Ctrl, as set) is held: a gold tag over the first item of each group and, as in «Standard», a «+» cell after a group where its row has room. An item dropped on a tag or on a «+» goes into that group. Groups do not fold in this view.
- An item dragged with the modifier key held is picked up. Before, the game took such a drag for a modified click and picked nothing up, so the key had to be let go before an item could be carried to a «+» or to a group's name.

## 0.9.0

- Compact layout redrawn: a section has its usual header above its groups again. Sections that fit stand side by side in one row, collapsed sections stand together on a line of their own. The window is lower than in the normal layout and taller than it was in 0.8.0.
- New group «Sets» in the section «Other»: items saved in an equipment set. With the group hidden they stay in «Gear».
- With «"+" cell at the end of each group» off, holding the modifier key (Alt or Ctrl, as set) shows a «+» cell after a group wherever its row has room and turns the group names gold: an item goes into a group when dropped on its «+» or on its name.
- Settings: a new tab «Appearance» holds the layout, theme and language, small sizes, the window's place and special bags, in that order: what changes more of the bag stands higher. The bank has «Separate bank settings». The switches «Section collapsed» and «Group folded» are gone: a click on the header in the bag does the same.
- «Sell all to vendor» is removed: the button on the bag, the one in the section's header and their settings. The group «For the vendor» stays and only sorts; selling is left to an add-on made for it.
- Stock levels are removed: the setting, the row in the item's menu, the bar on the icon and the grey «0» of a used-up item. A used-up item leaves an empty place until the next layout, as any other.
- Settings named by what they do: «Show every free slot», «"+" cell at the end of each group» (was «Reserve cell»), «Fixed corner of the window» (was «Window anchor»), «Size of numbers on items».
- Shorter texts in the settings and tooltips. Shorter group names, in Russian the game's own words: «Other», «Food», «Elixirs», «Materials», «Reagents» («Другое», «Кулинария», «Алхимия», «Наложение чар»).
- Settings → Groups: a section carried from the bottom of the list to the top is the one that moves, and the list scrolls while it is carried.

## 0.8.0

- Compact layout (Bag → Look, off at first): sections no longer start on a row of their own. The next one goes on in the same row, the section's name stands before its first group, a collapsed section is its name alone and "Empty" closes the last row. The window gets lower, which helps on laptop screens. In this layout the vendor button lives only on the toolbar.

## 0.7.5

- Stacks of one item merge again after the mailbox or the auction house: the add-on checks whether a hand-over window is on screen instead of waiting for close events that do not come when walking away.
- The lock in the footer is a crisp padlock (gold when locked) instead of the dark QuestSharing icon.
- `/shelf debug` writes the live grouping state to chat.

## 0.7.4

- The bag opened in a fight shows its items even when it was not opened since the login: it is laid out as the fight begins.

## 0.7.3

- An item of the type «Quest» goes to «Quest items» while a quest in the log asks for it (its name in the quest's objectives), and to «Miscellaneous» after.
- With QuestieDB installed, also the items its data names for the quests in the log: the item a quest hands out, and the ones it needs besides its objectives. Without it, only the objectives count.

## 0.7.2

- Stacks of one item are one cell again after the bank: closing the bank window no longer waits for the game to say the bank closed.
- «Quest items» holds only what the game marks for a quest. Items of the type «Quest» without that mark, and grey items without a price, go to «Miscellaneous».
- An item that starts a quest shows «!», as in the game's own bag.
- The section «Sell» is called «Junk».

## 0.7.1

First public version.
