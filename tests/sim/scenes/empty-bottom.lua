-- «Где» bottom left, «Shelves» with two sections collapsed: the block ends the bottom row of their icons, one
-- empty column after them.
local ns = SC_KIT.NS()
ns.SetLanguage("ruRU")
local s = ShelfControlDB.settings
s.view, s.emptyCorner = "shelves", "BOTTOMLEFT"
ShelfControlDB.collapsed.bag = { quest = true, sell = true }
SC_KIT.OpenBag()
