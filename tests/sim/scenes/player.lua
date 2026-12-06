-- The bag as the player who asked for 0.3.0 has it set up: 15 columns of 34 px at scale 1.05, the font of
-- his EllesmereUI for the numbers, «Quests» collapsed.
local ns = SC_KIT.NS()
SC_SIM.EllesmereUI(true)
local s = ShelfControlDB.settings
s.cols, s.cell, s.scale, s.countFont = 15, 34, 1.05, "eui"
ShelfControlDB.collapsed.bag = { quest = true }
SC_KIT.OpenBag()
