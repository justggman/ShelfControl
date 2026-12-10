-- «Где» bottom right, «Sections»: the block of the free slots joins the last row of groups, with a label
-- «Пусто» of its own above it, like a group; with no room there, a row of its own at the bottom.
local ns = SC_KIT.NS()
ns.SetLanguage("ruRU")
local s = ShelfControlDB.settings
s.view, s.emptyCorner = "headers", "BOTTOMRIGHT"
SC_KIT.OpenBag()
