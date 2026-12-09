-- The part «Раскладка» with the view «Полки»: the shelf switch can be used.
local K = SC_KIT
local ns = K.NS()
local Live = ns.Live
ns.SetLanguage("ruRU")
K.OpenBag()
Live.Enter()
ns.SetOpt("view", "shelves")
Live.Pick("layout")
