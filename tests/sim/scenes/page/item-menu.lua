-- For the add-on's page (run with -Demo): the menu of a class reagent in the bag, the player's key + right click.
local K = SC_KIT
local ns = K.NS()
K.OnlyAddOn()
K.OpenBag()
local h = K.ItemOf(ns.bag, "reagents")
A_Admin.SetAltKeyDown(true)
h.button:Click("RightButton")
A_Admin.SetAltKeyDown(false)
K.Run(0.2)
