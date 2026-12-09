-- The bank open in «Shelves» with the reserve and the swap cells switched off and the player's key held: no «+» at all,
-- the name of every group that holds something carries the exchange badge (a click on it moves the whole group).
local ns = SC_KIT.NS()
ns.SetLanguage("ruRU")
local s = ShelfControlDB.settings
s.view, s.reserve, s.swapCell = "shelves", false, false
A_Admin.FireEvent("BANKFRAME_OPENED")
SC_KIT.Run(0.15)
A_Admin.SetAltKeyDown(true)
A_Admin.FireEvent("MODIFIER_STATE_CHANGED", "LALT", 1)
