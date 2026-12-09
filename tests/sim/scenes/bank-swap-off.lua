-- The bank open with the swap cells switched off: only the «+» cells, as before them.
local ns = SC_KIT.NS()
ns.SetLanguage("ruRU")
ShelfControlDB.settings.swapCell = false
A_Admin.FireEvent("BANKFRAME_OPENED")
SC_KIT.Run(0.15)
