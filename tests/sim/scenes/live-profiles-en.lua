-- «Профили»: a profile of the player's own.
local K = SC_KIT
local ns = K.NS()
local Live = ns.Live
ns.SetLanguage("enUS")
K.OpenBag()
ns.AddProfile("Raid", false)
Live.Enter()
Live.Pick("profiles")
