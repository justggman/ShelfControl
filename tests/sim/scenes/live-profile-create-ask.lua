-- «Профили»: the name of a new profile is asked for; a name that is taken is refused.
local K = SC_KIT
local ns = K.NS()
local Live = ns.Live
ns.SetLanguage("ruRU")
K.OpenBag()
ns.AddProfile("Raid", false)
Live.Enter()
Live.Pick("profiles")
local function Row(label)
  for _, row in ipairs(Live.panel.page.rows) do
    if row.d.label == label then return row end
  end
end
local b = Row("OPT_PROFILE_NEW").button
b:GetScript("OnClick")(b)
K.Type(Live.ask.input, "Raid")
Live.ask:Answer()
