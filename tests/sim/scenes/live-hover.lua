-- The settings mode, the pointer over a group: its cells are outlined and named.
local K = SC_KIT
local ns = K.NS()
local Live = ns.Live
ns.SetLanguage("ruRU")
K.OpenBag()
Live.Enter()
local l, b, r, t = Live.Box(ns.bag.labels[1])
Live.HoverAt((l + r) / 2, (b + t) / 2)
