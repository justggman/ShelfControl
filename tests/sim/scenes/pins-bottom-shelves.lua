-- «Pinned» below the groups, «Shelves»: the shelf line between the last shelf and the strip.
local ns = SC_KIT.NS()
ns.SetLanguage("ruRU")
local s = ShelfControlDB.settings
s.view, s.pinsAt = "shelves", "bottom"
SC_KIT.OpenBag()
local pins = ns.Store.Pin
for i = 1, 3 do pins(ns.Store.Pins(ns.cdb, "bag"), ns.bag.stacks[i].itemID) end
ns.RelayoutAll()
