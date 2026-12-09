-- «Общее»: the reset of everything is asked about.
local K = SC_KIT
local ns = K.NS()
local Live = ns.Live
ns.SetLanguage("ruRU")
K.OpenBag()
Live.Enter()
Live.Pick("general")
local function Row(label)
  for _, row in ipairs(Live.panel.page.rows) do
    if row.d.label == label then return row end
  end
end
local b = Row("LIVE_RESET_ALL").button
b:GetScript("OnClick")(b)
