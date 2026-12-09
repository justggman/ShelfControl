-- «Группы»: a group dragged in the list: the gold line where it goes, English
local K = SC_KIT
local ns = K.NS()
local Live = ns.Live
local G = ns.Groups
ns.SetLanguage("enUS")
K.OpenBag()
Live.Enter()
local function Mid(f)
  local l, b, r, t = Live.Box(f)
  return (l + r) / 2, (b + t) / 2
end
-- two groups shown in one section of the bag
local function Two()
  for _, sec in ipairs(ns.SectionOrder()) do
    local shown = {}
    for _, g in ipairs(ns.SectionGroups(sec)) do
      if K.Label(ns.bag, g) then shown[#shown + 1] = g end
    end
    if #shown >= 2 then return sec, shown[1], shown[2] end
  end
end
local function Kind(kind)
  for _, row in ipairs(Live.panel.page.rows) do if row.d.kind == kind then return row end end
end
local function Row(label)
  for _, row in ipairs(Live.panel.page.rows) do if row.d.label == label then return row end end
end
local function Bottom()
  local s = Live.panel.scroll
  s:GetScript("OnMouseWheel")(s, -100)
end
Live.Pick("groups")
local _, g1, g2 = Two()
local list = Kind("glist")
local a, b
for _, f in ipairs(list.lines) do
  if f:IsShown() and f.key == "g:" .. g1 then a = f end
  if f:IsShown() and f.key == "g:" .. g2 then b = f end
end
a:GetScript("OnDragStart")(a, "LeftButton")
A_Admin.SetMouseOverFrame(b)
K.Run(0.1)
