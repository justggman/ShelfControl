-- The part «Ячейки» after a click on an item: the way to that item's group is on top.
local K = SC_KIT
local ns = K.NS()
local Live = ns.Live
ns.SetLanguage("ruRU")
K.OpenBag()
Live.Enter()
-- a click on the first item that stands in a group
for _, h in ipairs(ns.bag.pool) do
  if h:IsShown() and h.cell and h.cell.group and not h.cell.pinned then
    local l, b, r, t = Live.Box(h)
    local zone = Live.HoverAt((l + r) / 2, (b + t) / 2)
    Live.Pick(zone.part, zone.sub)
    break
  end
end
