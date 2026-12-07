-- «Compact layout»: sections go on in the row of the one before them; «Quests» collapsed to its header.
local s = ShelfControlDB.settings
s.compact = true
ShelfControlDB.collapsed.bag = { quest = true }
SC_KIT.OpenBag()
