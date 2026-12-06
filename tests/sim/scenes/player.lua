-- The bag as the player who asked for 0.3.0 has it set up: 15 columns of 34 px at scale 1.05, the font of
-- his EllesmereUI for the numbers (the EllesmereUI theme takes it), «Quests» collapsed.
local ns = SC_KIT.NS()
SC_SIM.EllesmereUI(true)
local s = ShelfControlDB.settings
s.cols, s.cell, s.scale = 15, 34, 1.05
ShelfControlDB.collapsed.bag = { quest = true }
SC_KIT.OpenBag()
