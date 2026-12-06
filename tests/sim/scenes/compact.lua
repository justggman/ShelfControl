-- A narrow bag: 9 columns, two groups folded to their labels, a cell for every free slot.
local ns = SC_KIT.NS()
local s = ShelfControlDB.settings
s.cols, s.emptyEach = 9, true
ShelfControlDB.folded.bag = { elixirs = true, leather = true }
SC_KIT.OpenBag()
