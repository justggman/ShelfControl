-- The player's key held with the reserve cells switched off, compact layout: a «+» after a group where a whole cell fits,
-- and every label an item can be dropped on is lit.
local ns = SC_KIT.NS()
ns.SetLanguage("ruRU")
local s = ShelfControlDB.settings
s.reserve, s.compact = false, true
SC_KIT.OpenBag()
A_Admin.SetAltKeyDown(true)
ns.bag:ModChanged()
