-- The question of «Отменить изменения».
local K = SC_KIT
local ns = K.NS()
local Live = ns.Live
ns.SetLanguage("ruRU")
K.OpenBag()
Live.Enter()
Live.Pick("window")
ns.SetOpt("scale", 0.9)
Live.Refresh()
Live.panel.revert:GetScript("OnClick")(Live.panel.revert)
