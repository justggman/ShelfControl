-- The part «Раскладка» with the view «Полки», in English.
local K = SC_KIT
local ns = K.NS()
local Live = ns.Live
ns.SetLanguage("enUS")
K.OpenBag()
Live.Enter()
ns.SetOpt("view", "shelves")
Live.Pick("layout")
