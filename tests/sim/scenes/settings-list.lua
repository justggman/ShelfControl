-- The settings window with a list open, in Russian: the section of a group.
local K = SC_KIT
local ns = K.NS()
ns.SetLanguage("ruRU")
ns.OpenSettings("groups")
ns.SettingsPages()[4].nav.set("g:potions")
K.Run(0.2)
K.Walk(ShelfControlSettings, function(f)
  if f:IsVisible() and f.control and f.control.text == ns.L.OPT_SECTION then f.drop:Click() end
end)
