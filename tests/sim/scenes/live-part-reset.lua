-- A part after its «Сбросить ...»: the same button undoes it.
local K = SC_KIT
local ns = K.NS()
local Live = ns.Live
ns.SetLanguage("ruRU")
SC_SIM.families[3] = 4
SC_SIM.families[4] = 64
K.OpenBag()
Live.Enter()
ns.SetBagColor("herb", 1, 0, 0)
Live.Pick("special")
local rows = Live.panel.page.rows
local b = rows[#rows].button
b:GetScript("OnClick")(b)
