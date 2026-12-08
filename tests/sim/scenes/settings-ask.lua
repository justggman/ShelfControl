-- The settings window asking for the name of a new group, in Russian.
local K = SC_KIT
local ns = K.NS()
ns.SetLanguage("ruRU")
ns.OpenSettings("groups")
ns.SettingsPages()[4].nav.set("g:potions")
K.Run(0.2)
ns.SettingsPages()[4].nav.buttons[1].onClick()
