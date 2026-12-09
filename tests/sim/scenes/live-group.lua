-- The part «Группы» of the settings mode: the page of a group.
local K = SC_KIT
local ns = K.NS()
local Live = ns.Live
local G = ns.Groups
ns.SetLanguage("ruRU")
K.OpenBag()
Live.Enter()
local group = ns.bag.labels[1].group
Live.Pick("groups", { group = group })
