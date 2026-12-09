-- The part «Цвета специальных сумок» with the tint off: the colours are idle.
local K = SC_KIT
local ns = K.NS()
local Live = ns.Live
ns.SetLanguage("ruRU")
SC_SIM.families[3] = 4
SC_SIM.families[4] = 64
K.OpenBag()
Live.Enter()
ns.SetOpt("bagTint", false)
Live.Pick("special")
