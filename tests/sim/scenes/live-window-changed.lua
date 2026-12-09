-- The part «Окно» after its settings were changed: the bag is smaller and clearer, «Отменить изменения» is on.
local K = SC_KIT
local ns = K.NS()
local Live = ns.Live
ns.SetLanguage("ruRU")
K.OpenBag()
Live.Enter()
Live.Pick("window")
ns.SetOpt("scale", 0.9)
ns.SetOpt("bgOpacity", 40)
Live.Refresh()
