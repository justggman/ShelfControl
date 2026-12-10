-- «Pinned» off, «Shelves»: the top row stays, with the block of the free slots alone in it, at the right end;
-- no icon in the rail.
local ns = SC_KIT.NS()
ns.SetLanguage("ruRU")
local s = ShelfControlDB.settings
s.view, s.pins = "shelves", false
SC_KIT.OpenBag()
