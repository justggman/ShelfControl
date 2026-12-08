-- The view «Shelves» with the player's key held and the reserve cells switched off: every group shows its
-- name on a tag, and a «+» stands after a group where a whole cell fits.
local ns = SC_KIT.NS()
ns.SetLanguage("ruRU")
local s = ShelfControlDB.settings
s.view, s.reserve = "shelves", false
SC_KIT.OpenBag()
A_Admin.SetAltKeyDown(true)
ns.bag:ModChanged()
