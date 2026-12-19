-- The «+» always stands after the last item of a group, in a new row when that row is full (the maintainer,
-- 2026-12-19, after "with many items in one place Alt shows no plus at the end"). The «+» cells on: the
-- reserve is always there, the window grows a row for a full group. Off: the «+» shows only under the key,
-- and a row opens for it while the key is held (Logic\Layout.lua PlusRows, L.Reflow). Counts around the 11
-- columns (11, 22, 44, 55: rows full), a group beside another one (a labelled one in «Sections», one that
-- starts in the middle of a row in «Shelves»), and the bank window.
local K = SC_KIT
local ns = K.NS()
local DATA = SC_SIM_BAGDATA

local BASE = 990000
for i = 1, 80 do
  DATA.items[BASE + i] = { name = "Probe Cloth " .. i, q = 1, ilvl = 10, cls = 7, sub = 5, sell = 1,
                           icon = "inv_fabric_linen_01", subName = "Cloth", clsName = "Trade Goods" }
end
for i = 1, 5 do
  DATA.items[BASE + 100 + i] = { name = "Probe Leather " .. i, q = 1, ilvl = 10, cls = 7, sub = 6, sell = 1,
                                 icon = "inv_misc_leatherscrap_03", subName = "Leather", clsName = "Trade Goods" }
end

local function Key(down)
  A_Admin.SetAltKeyDown(down)
  A_Admin.FireEvent("MODIFIER_STATE_CHANGED", "LALT", down and 1 or 0)
  K.Run(0.1)
end

local function Redraw()
  for _, e in ipairs({ "BAG_UPDATE_DELAYED", "PLAYERBANKSLOTS_CHANGED" }) do A_Admin.FireEvent(e) end
  K.Run(0.2)
end

-- n cloth items and «leather» leather items (leather comes first in its section), all one of a kind.
local function Ids(n, leather)
  local ids = {}
  for i = 1, leather or 0 do ids[#ids + 1] = BASE + 100 + i end
  for i = 1, n do ids[#ids + 1] = BASE + i end
  return ids
end

-- The given bags hold only these items; more slots go to the first bag when needed. The sizes it changed.
local function Stock(bags, ids)
  local total, was = 0, {}
  for _, b in ipairs(bags) do total = total + (SC_SIM.sizes[b] or 0) end
  if total < #ids then
    was[bags[1]] = SC_SIM.sizes[bags[1]]
    SC_SIM.sizes[bags[1]] = SC_SIM.sizes[bags[1]] + #ids - total
  end
  local i = 0
  for _, b in ipairs(bags) do
    for slot = 1, SC_SIM.sizes[b] or 0 do
      i = i + 1
      SC_SIM.content[b][slot] = ids[i] and { id = ids[i], count = 1 } or nil
    end
  end
  Redraw()
  return was
end

local function Unstock(was)
  for b, size in pairs(was) do SC_SIM.sizes[b] = size end
end

local function Overlap(a, b)
  local ax, ay, aw, ah = K.Rect(a)
  local bx, by, bw, bh = K.Rect(b)
  return ax < bx + bw - 0.5 and bx < ax + aw - 0.5 and ay - ah < by - 0.5 and by - bh < ay - 0.5
end

-- The «+» of the cloth group shown now (nil: none), and what it covers (an item cell or another shown cell).
local function Plus(win)
  local plus
  for _, c in ipairs(win.cells) do
    local d = c.data
    if d and d.kind == "reserve" and d.group == "cloth" and c:IsVisible() and (c.plus:IsShown() or c.swap:IsShown()) then plus = c end
  end
  if not plus then return nil end
  for _, h in pairs(K.Holders(win)) do
    if Overlap(plus, h) then return plus, "an item" end
  end
  for _, c in ipairs(win.cells) do
    if c ~= plus and c:IsVisible() and Overlap(plus, c) then return plus, "a cell" end
  end
  return plus
end

-- Every item of the cloth group stands where it stood: the key moves no item (rows may only open under them).
local function Columns(win)
  local t = {}
  for _, h in pairs(K.Holders(win)) do
    if h.cell.group == "cloth" then t[h:GetID() .. ":" .. h.button:GetID()] = h.cell.x end
  end
  return t
end

local function Same(a, b)
  for k, v in pairs(a) do if b[k] ~= v then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

local COUNTS = { 5, 9, 10, 11, 12, 21, 22, 23, 33, 44, 50, 55 }

-- One window, one setting: every count, alone and beside 1 or 3 leather items. Returns the failures.
local function Sweep(open, bags, view, reserve)
  local bad = {}
  for _, leather in ipairs({ 0, 1, 3 }) do
    for _, n in ipairs(COUNTS) do
      local win = open(view, reserve)
      local was = Stock(bags(win), Ids(n, leather))
      local tag = string.format("%s reserve=%s leather=%d n=%d", view, tostring(reserve), leather, n)
      local plus0 = Plus(win)
      local cols0 = Columns(win)
      local h0 = win.frame:GetHeight()
      Key(true)
      local plus, covers = Plus(win)
      local cols1 = Columns(win)
      Key(false)
      local h1 = win.frame:GetHeight()
      if reserve and not plus0 then bad[#bad + 1] = tag .. ": no «+» without the key" end
      if not reserve and plus0 then bad[#bad + 1] = tag .. ": a «+» without the key" end
      if not plus then bad[#bad + 1] = tag .. ": no «+» under the key" end
      if covers then bad[#bad + 1] = tag .. ": the «+» covers " .. covers end
      if not Same(cols0, cols1) then bad[#bad + 1] = tag .. ": the key moved an item to another column" end
      if math.abs(h1 - h0) > 0.5 then bad[#bad + 1] = tag .. ": the window did not come back to its height" end
      Unstock(was)
    end
  end
  return bad
end

local function OpenBag(view, reserve)
  local bag = K.Reset()
  ns.SetOpt("view", view)
  ns.SetOpt("reserve", reserve)
  return bag
end
local function BagBags() return { 0, 1, 2, 3, 4 } end

for _, view in ipairs({ "headers", "shelves" }) do
  for _, reserve in ipairs({ true, false }) do
    test(view .. ", the «+» cells " .. (reserve and "on" or "off") .. ": the «+» of a group after its last item at every count" ..
         (reserve and "" or " under the key"), function()
      local bad = Sweep(OpenBag, BagBags, view, reserve)
      if #bad > 0 then error(#bad .. " failures: " .. table.concat(bad, " ;; "), 0) end
    end)
  end
end

-- «Shelves», a group that starts in the middle of a row and ends at its right edge: 3 leather items, a gap,
-- then as many cloth items as fill the rest of the row.
test("shelves, the «+» cells off: a group that starts mid-row and ends at the right edge gets its «+» under the key", function()
  local bag, was, cloth, leather
  for n = 1, 12 do
    bag = OpenBag("shelves", false)
    was = Stock(BagBags(), Ids(n, 3))
    cloth, leather = {}, {}
    for _, c in ipairs(bag.lay.cells) do
      if c.group == "cloth" then cloth[#cloth + 1] = c end
      if c.group == "leather" then leather[#leather + 1] = c end
    end
    local g = bag.lay.g
    if cloth[n].y == leather[1].y and cloth[n].x + g.step + g.cell > g.width then break end
    Unstock(was)
    was, cloth = nil, nil
  end
  local ok, err = pcall(function()
    assertNotNil(cloth, "no count of cloth fills the row after the leather")
    assertTrue(cloth[1].x > leather[3].x)                                       -- mid-row, after leather
    assertNil((Plus(bag)))
    local h0 = bag.frame:GetHeight()
    Key(true)
    local plus, covers = Plus(bag)
    assertNotNil(plus)
    assertNil(covers)
    assertTrue(bag.frame:GetHeight() > h0 + 0.5)                                -- a row opened for it
  end)
  Key(false)
  if was then Unstock(was) end
  if not ok then error(err, 0) end
end)

-- The bank window (its items in its own slots; the swap cells off, as most cases about the «+»).
local function OpenBank(view, reserve)
  K.Reset()
  ns.SetOpt("view", view)
  ns.SetOpt("reserve", reserve)
  ns.SetOpt("swapCell", false)
  A_Admin.FireEvent("BANKFRAME_OPENED")
  K.Run(0.15)
  return ns.bank
end
local function BankBags(win) return win.opts.bags() end

for _, view in ipairs({ "headers", "shelves" }) do
  test(view .. ", the bank, the «+» cells on: the «+» of a group after its last item at every count", function()
    local ok, res = pcall(Sweep, OpenBank, BankBags, view, true)
    if ns.bankOpen then A_Admin.FireEvent("BANKFRAME_CLOSED") end
    K.Run(0.2)
    if not ok then error(res, 0) end
    if #res > 0 then error(#res .. " failures: " .. table.concat(res, " ;; "), 0) end
  end)
end
