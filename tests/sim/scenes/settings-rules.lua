-- The settings window on the page «Groups», in Russian: a built-in group with several rules, one of them
-- brought from another group.
local K = SC_KIT
local ns = K.NS()
ns.SetLanguage("ruRU")
ns.SetConditionGroup("junk", "consumables")
ns.OpenSettings("groups")
ns.SettingsPages()[3].nav.set("g:consumables")
K.Run(0.2)
