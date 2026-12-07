-- The settings window on the page «Groups», in Russian: a built-in group is picked in the column, the page
-- says what it takes.
local K = SC_KIT
local ns = K.NS()
ns.SetLanguage("ruRU")
ns.OpenSettings("groups")
ns.SettingsPages()[4].nav.set("g:potions")
K.Run(0.2)
