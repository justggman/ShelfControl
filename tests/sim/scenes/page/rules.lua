-- For the add-on's page (run with -Demo): the page of the group of class reagents, what goes there and why.
local K = SC_KIT
local ns = K.NS()
K.OnlyAddOn()
ns.OpenSettings("groups")
ns.SettingsPages()[3].nav.set("g:reagents")
K.Run(0.2)
