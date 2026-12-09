-- The settings mode away from a banker: the tab «Банк» is idle, its tooltip says why.
local K = SC_KIT
local ns = K.NS()
local Live = ns.Live
ns.SetLanguage("ruRU")
K.OpenBag()
Live.Enter()
local tab = Live.panel.tabs.bankTab
tab:GetScript("OnEnter")(tab)
