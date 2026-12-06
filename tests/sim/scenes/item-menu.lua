-- The menu of an item in the bag (the player's key + right click), in Russian.
local K = SC_KIT
local ns = K.NS()
ns.SetLanguage("ruRU")
K.OpenBag()
local bag = ns.bag
local h = K.ItemOf(bag, "cloth")
A_Admin.SetAltKeyDown(true)
h.button:Click("RightButton")
A_Admin.SetAltKeyDown(false)
K.Run(0.2)
