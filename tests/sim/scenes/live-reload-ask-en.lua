-- «Общее»: a new language is taken after the interface is reloaded.
local K = SC_KIT
local ns = K.NS()
local Live = ns.Live
ns.SetLanguage("enUS")
K.OpenBag()
Live.Enter()
Live.Pick("general")
local function Row(label)
  for _, row in ipairs(Live.panel.page.rows) do
    if row.d.label == label then return row end
  end
end
Row("OPT_LANGUAGE"):Set("enUS")
