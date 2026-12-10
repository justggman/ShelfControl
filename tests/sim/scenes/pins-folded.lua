-- «Pinned» folded, «Sections»: its name, the number of its items and the arrow; the free slots stay at the right of its row.
local ns = SC_KIT.NS()
ns.SetLanguage("ruRU")
ShelfControlDB.settings.view = "headers"
SC_KIT.OpenBag()
local pins = ns.Store.Pins(ns.cdb, "bag")
for i = 1, 3 do ns.Store.Pin(pins, ns.bag.stacks[i].itemID) end
ns.SetFolded("bag", ns.Groups.PINNED, true)
