-- Right click on a changed setting: the line that puts its standard value back.
local K = SC_KIT
local ns = K.NS()
local Live = ns.Live
ns.SetLanguage("ruRU")
K.OpenBag()
Live.Enter()
Live.Pick("window")
ns.SetOpt("bgOpacity", 40)
Live.Refresh()
local row = Live.panel.page.rows[2]
row:GetScript("OnClick")(row, "RightButton")
