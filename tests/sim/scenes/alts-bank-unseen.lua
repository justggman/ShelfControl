-- This character's bank never seen: the chest shows one sentence where the bank stands.
local K = SC_KIT
local ns = K.NS()
ns.SetLanguage("ruRU")
local me = ns.Snapshot.Get(ns.Snapshot.Me())
me.bank, me.bankAt = {}, nil
K.OpenBag()
ns.bag.bankButton:Click()
K.Run(0.1)
