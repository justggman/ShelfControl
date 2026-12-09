-- The question of «Revert changes» (enUS).
local K = SC_KIT
local ns = K.NS()
local Live = ns.Live
ns.SetLanguage("enUS")
K.OpenBag()
Live.Enter()
Live.Pick("window")
ns.SetOpt("scale", 0.9)
Live.Refresh()
Live.panel.revert:GetScript("OnClick")(Live.panel.revert)
