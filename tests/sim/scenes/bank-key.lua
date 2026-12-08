-- The bank open in «Shelves» with the reserve cells switched off and the player's key held: a «+» stands
-- after every group that has room for it, and it is an arrow to the other window where the group holds
-- something (a click moves the whole group).
local ns = SC_KIT.NS()
ns.SetLanguage("ruRU")
local s = ShelfControlDB.settings
s.view, s.reserve = "shelves", false
A_Admin.FireEvent("BANKFRAME_OPENED")
SC_KIT.Run(0.15)
A_Admin.SetAltKeyDown(true)
A_Admin.FireEvent("MODIFIER_STATE_CHANGED", "LALT", 1)
