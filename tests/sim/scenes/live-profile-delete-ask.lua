-- «Профили»: deleting a profile is asked about.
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
local b = Row("OPT_PROFILE_DELETE").button
b:GetScript("OnClick")(b)
