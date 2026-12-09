-- The strip «Закреплённое» is off: the list of the parts says so, the bag has no strip.
local K = SC_KIT
local ns = K.NS()
local Live = ns.Live
ns.SetLanguage("ruRU")
K.OpenBag()
Live.Enter()
ns.SetOpt("pins", false)
Live.Pick(nil)
