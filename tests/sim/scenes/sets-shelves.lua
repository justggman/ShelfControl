-- Two equipment sets in the bag (run with -Demo: its bags hold the gear): the belt is saved in both.
local items = SC_SIM_BAGDATA.items
local function Put(id, sets) if items[id] then items[id].set = sets end end
Put(12640, "Танк"); Put(15995, "Танк"); Put(16708, "Танк")
Put(12784, "ДД"); Put(15083, "ДД"); Put(15080, "ДД")
Put(12424, "Танк, ДД")
local ns = SC_KIT.NS()
ns.SetLanguage("ruRU")
ShelfControlDB.settings.view = "shelves"; ShelfControlDB.settings.shelfNames = "need"
SC_KIT.OpenBag()
