-- Layout: where every cell of the window goes. Pure Lua (no game API), checked outside the game.
--
-- Build() makes the layout when the window opens (or after the player moves or pins an item, folds a
-- group, changes a setting). Until the next Build the layout stays frozen: Reconcile() only tells which
-- cells now hold what - an item that left leaves a gap, a new item takes its own old place, its
-- group's reserve cell or a gap of its group, and otherwise the window lays out again.
--
-- What is placed is a list of «units»: one record per filled slot, or one for all the stacks of an item
-- when the window merges them (UI\Window.lua, W:MakeUnits). A unit is a stack record; a merged one has the
-- sum of its stacks in «total».
local _, ns = ...
local G = ns.Groups
local L = {}
ns.Layout = L

L.GAP = 7
L.BLOCK_GAP = 14      -- between small groups in one row, unless the player set another (ctx.groupGap)
L.LABEL_H = 18        -- small group label above its cells
L.HEADER_H = 20       -- section header (name, count, line)
L.SECTION_TOP = 10
L.BODY_TOP = 6
L.ROW_GAP = 8         -- between rows of small groups at the default gap; it grows and shrinks with the gap
L.LABEL_PAD = 2       -- a label ends this far before the edge of its group
L.EMPTY_TOP = 19      -- line above «Empty» and the space under it
L.PIN_LABEL_W = 78    -- «Pinned» label left of the strip
L.FOLD_W = 14         -- the arrow after the label of a folded group
L.SHELF_GAP = 13      -- «Shelves»: between two shelves, a thin line in the middle of it

-- Sizes from the cell size and the number of columns. «Shelves» have one more column at the left, the
-- rail, where the icon of each section stands: the items keep their columns and the window gets wider.
function L.Geometry(cell, cols, shelves)
  cell, cols = cell or 37, cols or 11
  local step = cell + L.GAP
  local rail = shelves and step or 0
  local width = rail + cols * step - L.GAP
  -- the strip «Pinned» starts after its label; in «Shelves» after its icon in the rail, as a shelf does
  local pinX = shelves and rail or L.PIN_LABEL_W
  return { cell = cell, step = step, cols = cols, width = width, rail = rail, pinX = pinX,
           pinCols = math.max(1, math.floor((width - pinX + L.GAP) / step)) }
end

-- Size of a small group: how many cells it has in a row, and its width in px - its cells (with the
-- reserve), and not narrower than its label. The next group starts right after it, so the space between
-- two groups is the same everywhere. A group alone in its section has no label of its own (the section
-- header names it).
function L.BlockSize(n, label, measure, g)
  local k = math.min(math.max(n, 1), g.cols)
  local w = k * g.step - L.GAP
  if label then w = math.max(w, math.ceil(measure and measure(label) or 0) + L.LABEL_PAD) end
  return k, math.min(w, g.width - g.rail)
end

-- Width in px of a folded group: only its label («Potions (10)») and the arrow.
function L.FoldedWidth(label, n, measure, g)
  local w = math.ceil(measure and measure(label .. " (" .. n .. ")") or 0) + L.FOLD_W + L.LABEL_PAD
  return math.min(g.width, w)
end

-- The space between rows of small groups for a gap between groups.
function L.RowGap(gap)
  return math.floor((gap or L.BLOCK_GAP) * L.ROW_GAP / L.BLOCK_GAP + 0.5)
end

local function Index(list)
  local t = {}
  for i, v in ipairs(list) do t[v] = i end
  return t
end

local function Count(u) return u.total or u.count or 0 end

-- units: what is in the bags (see above):
--   { key, bag, slot, itemID, count, total, name, ilvl, group, order, ... } (group already includes the rules)
-- ctx:
--   pins          ordered itemIDs of «Pinned» (empty when the strip is off)
--   collapsed     { [section] = true }
--   folded        { [group] = true } groups shown as their label only
--   empties       { { kind, free, special, btype, name } } free slots, one record per bag type
--   emptyEach     true: every free slot is a cell of its own
--   measure       function(text) -> width in px of a small group label
--   cell, cols    cell size and columns
--   groupGap      px between small groups in a row (default L.BLOCK_GAP)
--   sectionRows   { [section] = true } sections where every small group starts a new row
--   reserve       false: no reserve cells
--   view          "shelves": no header rows and no group labels. A section is a shelf: rows of cells with
--                 its icon in the rail at their left; its groups stand in those rows one after another, a
--                 gap between two of them. A collapsed section is its icon in the bottom row, next to the
--                 free slots (L.PlaceEmpties). Anything else: the usual view with headers and labels.
--   shelfStays    «Shelves»: a collapsed section keeps its place as a row of one cell with its icon
--   sectionOrder, groupOrder   orders of ids (default: G.AllSections(), G.AllGroups())
-- Returns lay = { g, pins, sections, blocks, cells, empties, height, unplaced, shelves, stays }.
function L.Build(units, ctx)
  ctx = ctx or {}
  local shelves = ctx.view == "shelves"
  local g = L.Geometry(ctx.cell, ctx.cols, shelves)
  local width = g.width
  local pinIndex = Index(ctx.pins or {})
  local reserve = ctx.reserve ~= false
  local gap = ctx.groupGap or L.BLOCK_GAP
  local rowGap = shelves and L.GAP or L.RowGap(gap)
  local lay = { g = g, pins = {}, sections = {}, blocks = {}, cells = {}, empties = {}, unplaced = {}, shelves = shelves,
                stays = shelves and ctx.shelfStays or false }

  -- «Pinned»: the player's order, stacks of one item by slot order.
  local pinned = {}
  for _, u in ipairs(units) do
    if pinIndex[u.itemID] then
      pinned[u.itemID] = pinned[u.itemID] or {}
      table.insert(pinned[u.itemID], u)
    end
  end
  for _, id in ipairs(ctx.pins or {}) do
    local list = pinned[id]
    if list then
      table.sort(list, function(a, b) return (a.order or 0) < (b.order or 0) end)
      for _, u in ipairs(list) do
        table.insert(lay.pins, { kind = "slot", key = u.key, itemID = u.itemID, stack = u, state = "item", pinned = true })
      end
    end
  end
  table.insert(lay.pins, { kind = "addpin" })
  L.PlacePins(lay)

  -- Small groups: everything that is not pinned.
  local by = {}
  local function Add(group, entry)
    by[group] = by[group] or {}
    table.insert(by[group], entry)
  end
  for _, u in ipairs(units) do
    if not pinIndex[u.itemID] then
      Add(u.group or G.MISC, { stack = u, name = u.name, ilvl = u.ilvl, itemID = u.itemID, count = Count(u), order = u.order })
    end
  end
  for _, list in pairs(by) do table.sort(list, G.Less) end

  local groupOrder = G.Order(ctx.groupOrder, G.AllGroups())
  local sectionOrder = G.Order(ctx.sectionOrder, G.AllSections())

  for _, sid in ipairs(sectionOrder) do
    local groups = {}
    for _, gid in ipairs(groupOrder) do
      if G.SectionOf(gid) == sid and (by[gid] or G.IsAlways(gid)) then table.insert(groups, gid) end
    end
    if #groups > 0 then
      local single = #groups == 1
      -- The body is laid out from its own top, also when the section is collapsed: L.Reflow puts it into
      -- the window as a whole, so opening the section later never re-sorts it.
      local sec = { id = sid, groups = groups, single = single, bodyY = 0 }
      local rowX, rowY, rowH = nil, 0, 0
      local ownRows = ctx.sectionRows ~= nil and ctx.sectionRows[sid] == true
      for _, gid in ipairs(groups) do
        local entries = by[gid] or {}
        -- alone in its section a group goes by the section's name; one of the player's own keeps its name
        local label = not shelves and (not single or G.IsCustom(gid)) and G.GroupName(gid) or nil
        -- a folded group is its label alone; its cells exist (new items still find their places) but are not drawn
        local folded = label ~= nil and ctx.folded ~= nil and ctx.folded[gid] == true
        -- + the reserve; an empty group keeps one, and a group whose items fill their rows has none: a
        -- reserve would take a row of the window for itself
        local full = #entries > 0 and #entries % g.cols == 0
        local n = #entries + (((reserve and not full) or #entries == 0) and 1 or 0)
        local k, bw = L.BlockSize(n, label, ctx.measure, g)
        if folded then bw = L.FoldedWidth(label, #entries, ctx.measure, g) end
        if rowX == nil or ownRows or rowX + gap + bw > width then
          if rowX ~= nil then rowY = rowY + rowH + rowGap end
          rowX, rowH = g.rail, 0
        else
          rowX = rowX + gap
        end
        local labelH = label and L.LABEL_H or 0
        local rows = math.ceil(n / k)
        local bh = folded and labelH or (labelH + rows * g.step - L.GAP)
        local blk = { group = gid, section = sec, label = label, folded = folded,
                      x = rowX, y = rowY, w = bw, h = bh, cols = k }
        table.insert(lay.blocks, blk)
        local function Pos(i)
          if folded then return rowX, rowY end
          return rowX + ((i - 1) % k) * g.step, rowY + labelH + math.floor((i - 1) / k) * g.step
        end
        for i, e in ipairs(entries) do
          local cx, cy = Pos(i)
          local cell = { group = gid, x = cx, y = cy, block = blk }
          cell.kind, cell.key, cell.itemID, cell.stack, cell.state = "slot", e.stack.key, e.stack.itemID, e.stack, "item"
          table.insert(lay.cells, cell)
        end
        if n > #entries then
          local cx, cy = Pos(#entries + 1)
          table.insert(lay.cells, { kind = "reserve", group = gid, block = blk, state = "reserve", x = cx, y = cy })
        end
        if shelves then
          -- the next group goes on in the last row of this one, right after its last cell
          rowX, rowY, rowH = rowX + (n - (rows - 1) * k) * g.step - L.GAP, rowY + (rows - 1) * g.step, g.cell
        else
          rowX, rowH = rowX + bw, math.max(rowH, bh)
        end
      end
      sec.bodyH = rowY + rowH
      table.insert(lay.sections, sec)
    end
  end

  lay.emptySrc, lay.emptyEach = ctx.empties, ctx.emptyEach
  L.Reflow(lay, ctx.collapsed)
  return lay
end

-- Positions of the «Pinned» cells (left to right, wrapping), and the strip height.
function L.PlacePins(lay)
  local g = lay.g
  for i, c in ipairs(lay.pins) do
    c.x = ((i - 1) % g.pinCols) * g.step
    c.y = math.floor((i - 1) / g.pinCols) * g.step
  end
  lay.pinRows = math.ceil(#lay.pins / g.pinCols)
  lay.pinsHeight = lay.pinRows * g.step - L.GAP
end

-- «Empty», under everything else: one cell per kind of bag with the number of its free slots, or
-- (each) a cell for every free slot. It is not part of the frozen grid: called again whenever the free
-- slots change, it only makes the window taller or shorter. With no free slot at all there is nothing to
-- draw one by one, so the cells with the number «0» stay.
-- «Shelves»: the bottom row has no label. The icons of the collapsed sections stand in it from the left
-- edge (sec.x, sec.y), unless they keep their places (lay.stays), and the free slots at its right end;
-- when both do not fit one row, the free slots start under the icons, from the left.
function L.PlaceEmpties(lay, empties, each)
  local g = lay.g
  lay.emptySrc, lay.emptyEach = empties, each
  local any = false
  for _, e in ipairs(empties or {}) do
    if (e.free or 0) > 0 then any = true end
  end
  each = each and any or false
  local list = {}
  for _, e in ipairs(empties or {}) do
    for _ = 1, each and (e.free or 0) or 1 do
      list[#list + 1] = { kind = "empty", emptyKind = e.kind, free = e.free, special = e.special, btype = e.btype,
                          name = e.name, each = each }
    end
  end
  local n, k = #list, g.cols
  lay.emptyX = 0
  local y0 = lay.emptyY + L.LABEL_H
  if lay.shelves then
    k = g.cols + 1
    local icons = 0
    for _, sec in ipairs(lay.sections) do
      if sec.collapsed and not lay.stays then
        sec.x, sec.y = (icons % k) * g.step, lay.emptyY + math.floor(icons / k) * g.step
        icons = icons + 1
      end
    end
    y0 = lay.emptyY
    if icons + n <= k then
      lay.emptyX = (k - n) * g.step
    else
      y0 = y0 + math.ceil(icons / k) * g.step
    end
  end
  for i, c in ipairs(list) do
    c.x = lay.emptyX + ((i - 1) % k) * g.step
    c.y = y0 + math.floor((i - 1) / k) * g.step
  end
  lay.empties = list
  lay.height = y0 + math.max(1, math.ceil(n / k)) * g.step - L.GAP
end

-- Puts the sections into the window one under another, open or collapsed, without touching anything
-- inside them: each body moves as a whole. Sets sec.y (the header; in «Shelves» the icon, with sec.x) and
-- the place of «Empty».
function L.Reflow(lay, collapsed)
  local y = 0
  local shift = {}
  for _, sec in ipairs(lay.sections) do
    sec.collapsed = collapsed and collapsed[sec.id] or false
    local bodyY = y
    if lay.shelves then
      -- a collapsed shelf leaves the stack: L.PlaceEmpties puts its icon into the bottom row. Or, where the
      -- player chose so (lay.stays), it keeps its place as a row of one cell with only its icon
      if not sec.collapsed or lay.stays then
        sec.x, sec.y = 0, y
        y = y + (sec.collapsed and lay.g.cell or sec.bodyH) + L.SHELF_GAP
      end
    else
      y = y + L.SECTION_TOP
      sec.y = y
      y = y + L.HEADER_H
      bodyY = y + L.BODY_TOP
      if not sec.collapsed then y = bodyY + sec.bodyH end
    end
    shift[sec] = bodyY - sec.bodyY
    sec.bodyY = bodyY
  end
  for _, blk in ipairs(lay.blocks) do blk.y = blk.y + shift[blk.section] end
  for _, c in ipairs(lay.cells) do c.y = c.y + shift[c.block.section] end
  lay.emptyY = lay.shelves and y or y + L.EMPTY_TOP
  L.PlaceEmpties(lay, lay.emptySrc, lay.emptyEach)
end

-- Is the cell on screen: not in a collapsed section, not in a folded group.
function L.IsDrawn(cell)
  local blk = cell.block
  return not (blk and (blk.folded or blk.section.collapsed))
end

-- The «spares»: the place right after the last cell of every drawn group that has no reserve cell, where
-- a whole cell fits and nothing moves for it - inside the width, and with nothing else of its row over
-- those columns (another group, «Empty»). The window shows a «+» there while the player's key is held
-- (W:PaintSpare). Reads the finished layout only; changes nothing in it.
function L.Spares(lay)
  local g = lay.g
  local last, reserved = {}, {}
  for _, c in ipairs(lay.cells) do
    last[c.block] = c
    if c.kind == "reserve" then reserved[c.block] = true end
  end
  local taken = {}
  if lay.shelves then
    -- a group of a shelf is not a box: the next one goes on in its last row, so every cell counts
    for _, c in ipairs(lay.cells) do
      if L.IsDrawn(c) then taken[#taken + 1] = { x = c.x, y = c.y, w = g.cell, h = g.cell } end
    end
  else
    for _, b in ipairs(lay.blocks) do
      if not b.section.collapsed then taken[#taken + 1] = b end
    end
  end
  local right = lay.emptyX
  for _, e in ipairs(lay.empties) do right = math.max(right, e.x + g.cell) end
  taken[#taken + 1] = { x = lay.emptyX, y = lay.emptyY, w = right - lay.emptyX, h = lay.height - lay.emptyY }
  local spares = {}
  for _, blk in ipairs(lay.blocks) do
    local c = last[blk]
    if c and not reserved[blk] and L.IsDrawn(c) then
      local x = c.x + g.step
      local free = x + g.cell <= g.width
      for _, o in ipairs(taken) do
        if o ~= blk and x < o.x + o.w and o.x < x + g.cell and c.y < o.y + o.h and o.y < c.y + g.cell then
          free = false
        end
      end
      if free then
        spares[#spares + 1] = { kind = "reserve", state = "reserve", spare = true, group = blk.group, block = blk,
                                x = x, y = c.y }
      end
    end
  end
  return spares
end

-- Every cell that can hold an item: the pins first, then the grid.
function L.AllCells(lay)
  local all = {}
  for _, c in ipairs(lay.pins) do if c.kind ~= "addpin" then table.insert(all, c) end end
  for _, c in ipairs(lay.cells) do table.insert(all, c) end
  return all
end

-- Brings a frozen layout up to date with what is in the bags now. Changes cells in place, never
-- moves one, except that a newly arrived pinned item is added to the end of «Pinned».
-- ctx: isPinned(itemID), groupOf(unit). Returns the units with no place: the window
-- lays out again for them.
function L.Reconcile(lay, units, ctx)
  local byKey = {}
  for _, u in ipairs(units) do byKey[u.key] = u end
  local shown = {}
  for _, cell in ipairs(L.AllCells(lay)) do
    if cell.kind == "slot" then
      local u = byKey[cell.key]
      if u and u.itemID == cell.itemID and not shown[u.key] then
        cell.stack, cell.state = u, "item"
        shown[u.key] = true
      else
        cell.stack, cell.state = nil, "gap"
      end
    end
  end

  local function Take(cell, u)
    cell.kind, cell.key, cell.itemID, cell.stack, cell.state = "slot", u.key, u.itemID, u, "item"
    shown[u.key] = true
  end
  -- A place of this very item that stands empty: the cell its stack has just left (the
  -- item went to another slot, or the stack a merged cell was bound to ran out while others remain).
  local function OwnPlace(cells, itemID, group)
    for _, c in ipairs(cells) do
      if c.kind ~= "addpin" and c.itemID == itemID and (group == nil or c.group == group)
         and c.state == "gap" then return c end
    end
  end
  lay.unplaced = {}
  local pinsChanged = false
  for _, u in ipairs(units) do
    if not shown[u.key] then
      if ctx.isPinned and ctx.isPinned(u.itemID) then
        local own = OwnPlace(lay.pins, u.itemID)
        if own then
          Take(own, u)
        else
          table.insert(lay.pins, #lay.pins, { kind = "slot", key = u.key, itemID = u.itemID, stack = u, state = "item", pinned = true })
          shown[u.key] = true
          pinsChanged = true
        end
      else
        local group = ctx.groupOf and ctx.groupOf(u) or u.group
        -- its own place first, then the reserve, then any gap of the same group
        local target = OwnPlace(lay.cells, u.itemID, group)
        if not target then
          for _, c in ipairs(lay.cells) do
            if c.group == group and c.kind == "reserve" then target = c; break end
          end
        end
        if not target then
          for _, c in ipairs(lay.cells) do
            if c.group == group and c.state == "gap" then target = c; break end
          end
        end
        if target then Take(target, u) else table.insert(lay.unplaced, u) end
      end
    end
  end
  if pinsChanged then L.PlacePins(lay) end
  return lay.unplaced, pinsChanged
end

-- Do two cells of a layout overlap? (the stand checks that none do)
function L.Overlaps(lay, a, b)
  local c = lay.g.cell
  return a.x < b.x + c and b.x < a.x + c and a.y < b.y + c and b.y < a.y + c
end
