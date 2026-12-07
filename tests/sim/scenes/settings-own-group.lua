-- The settings window on the page «Groups», in Russian: a group of the player's own with conditions is the
-- picked one, and one item is moved into it by hand.
local K = SC_KIT
local ns = K.NS()
ns.SetLanguage("ruRU")
local c = ns.AddGroup("Для рейда", "consumables")
ns.SetTypeGroup("0:4", c.id)
ns.SetTypeGroup("0:7", c.id)
ns.SetGroupWords(c.id, "мана, лечение")
K.OpenBag()
local _, _, _, item = K.ItemOf(ns.bag, "cloth")
K.CloseBag()
ShelfControlDB.rules[item] = c.id
ns.OpenSettings("groups")
ns.SettingsPages()[4].nav.set("g:" .. c.id)
K.Run(0.2)
