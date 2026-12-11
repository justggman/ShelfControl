-- «Pinned» below the groups, «Sections», «Где» bottom right: the block of the free slots joins its row.
local ns = SC_KIT.NS()
ns.SetLanguage("ruRU")
local s = ShelfControlDB.settings
s.view, s.emptyCorner, s.pinsAt = "headers", "BOTTOMRIGHT", "bottom"
SC_KIT.OpenBag()
local pins = ns.Store.Pins(ns.cdb, "bag")
for i = 1, 3 do ns.Store.Pin(pins, ns.bag.stacks[i].itemID) end
ns.RelayoutAll()
