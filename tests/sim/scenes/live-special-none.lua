-- The part «Цвета специальных сумок» with no special bag on (the stand's fifth bag is one: without it).
local K = SC_KIT
local ns = K.NS()
local Live = ns.Live
ns.SetLanguage("ruRU")
ns.bag.opts.bags = function() return { 0, 1, 2, 3, 4 } end
K.OpenBag()
Live.Enter()
Live.Pick("special")
