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
L.HEAD_ARROW = 16     -- compact layout: the arrow after a section's name
L.BAND_H = 22         -- compact layout: the headers over a row in which a section starts, and the space under them

-- Sizes from the cell size and the number of columns.
function L.Geometry(cell, cols)
  cell, cols = cell or 37, cols or 11
  local step = cell + L.GAP
  local width = cols * step - L.GAP
  return { cell = cell, step = step, cols = cols, width = width,
           pinCols = math.max(1, math.floor((width - L.PIN_LABEL_W + L.GAP) / step)) }
end

-- Size of a small group: how many cells it has in a row, and its width in px - its cells (with the
-- reserve), and not narrower than its label. The next group starts right after it, so the space between
-- two groups is the same everywhere. A group alone in its section has no label of its own (the section
-- header names it).
function L.BlockSize(n, label, measure, g)
  local k = math.min(math.max(n, 1), g.cols)
  local w = k * g.step - L.GAP
  if label then w = math.max(w, math.ceil(measure and measure(label) or 0) + L.LABEL_PAD) end
  return k, math.min(w, g.width)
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
--   compact       true: no header rows; everything flows in rows one after another, and a section's
--                 header stands over its groups in the row where it starts (L.Flow)
--   measureHead   function(text) -> width in px of a section header
--   sectionOrder, groupOrder   orders of ids (default: G.AllSections(), G.AllGroups())
-- Returns lay = { g, pins, sections, blocks, cells, empties, height, unplaced }.
function L.Build(units, ctx)
  ctx = ctx or {}
  local g = L.Geometry(ctx.cell, ctx.cols)
  local width = g.width
  local pinIndex = Index(ctx.pins or {})
  local reserve = ctx.reserve ~= false
  local gap = ctx.groupGap or L.BLOCK_GAP
  local rowGap = L.RowGap(gap)
  local compact = ctx.compact == true
  local lay = { g = g, pins = {}, sections = {}, blocks = {}, cells = {}, empties = {}, unplaced = {}, width = width,
                compact = compact, gap = gap, rowGap = rowGap }
  if compact then lay.emptyLabelW = math.ceil(ctx.measure and ctx.measure(ns.L.EMPTY) or 0) + L.LABEL_PAD end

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

  local y = 0
  for _, sid in ipairs(sectionOrder) do
    local groups = {}
    for _, gid in ipairs(groupOrder) do
      if G.SectionOf(gid) == sid and (by[gid] or G.IsAlways(gid)) then table.insert(groups, gid) end
    end
    if #groups > 0 then
      local single = #groups == 1
      local sec = { id = sid, groups = groups, single = single, collapsed = ctx.collapsed and ctx.collapsed[sid] or false }
      y = y + L.SECTION_TOP
      sec.y = y
      y = y + L.HEADER_H
      -- The body is laid out even when the section is collapsed, so that opening it later
      -- (L.Reflow) moves it as a whole and never re-sorts it.
      local bodyY = y + L.BODY_TOP
      sec.bodyY = bodyY
      local rowX, rowY, rowH = nil, bodyY, 0
      local ownRows = ctx.sectionRows ~= nil and ctx.sectionRows[sid] == true
      sec.ownRows = ownRows
      if compact then
        -- the header's text and arrow: measured with as many items as the section has cells, so a count
        -- that grows later never runs into the header after it
        local most = 0
        for _, gid in ipairs(groups) do most = most + #(by[gid] or {}) + 1 end
        local text = G.SectionName(sid) .. " (" .. most .. ")"
        sec.headMin = math.min(width, math.ceil(ctx.measureHead and ctx.measureHead(text) or 0) + L.HEAD_ARROW)
        sec.headH = L.HEADER_H
      end
      for _, gid in ipairs(groups) do
        local entries = by[gid] or {}
        -- alone in its section a group goes by the section's name; one of the player's own keeps its name
        local label = (not single or G.IsCustom(gid)) and G.GroupName(gid) or nil
        -- a folded group is its label alone; its cells exist (new items still find their places) but are not drawn
        local folded = label ~= nil and ctx.folded ~= nil and ctx.folded[gid] == true
        -- + the reserve; an empty group keeps one, and a group whose items fill their rows has none: a
        -- reserve would take a row of the window for itself
        local full = #entries > 0 and #entries % g.cols == 0
        local n = #entries + (((reserve and not full) or #entries == 0) and 1 or 0)
        local k, bw = L.BlockSize(n, label, ctx.measure, g)
        if folded then bw = L.FoldedWidth(label, #entries, ctx.measure, g) end
        if compact then
          rowX, rowY = 0, 0     -- L.Flow puts the block in its place
        elseif rowX == nil or ownRows or rowX + gap + bw > width then
          if rowX ~= nil then rowY = rowY + rowH + rowGap end
          rowX, rowH = 0, 0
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
        rowX = rowX + bw
        rowH = math.max(rowH, bh)
      end
      if not compact then
        sec.bodyH = rowY + rowH - bodyY
        if not sec.collapsed then y = bodyY + sec.bodyH end
        sec.height = y - sec.y
      end
      table.insert(lay.sections, sec)
    end
  end

  if compact then L.Flow(lay) else lay.emptyY = y + L.EMPTY_TOP end
  L.PlaceEmpties(lay, ctx.empties, ctx.emptyEach)
  return lay
end

-- Compact layout: groups go one after another in rows, as words in a line, so a section starts where the
-- one before it ended. A row in which a section starts has a band of headers over it (L.BAND_H): the
-- header of such a section runs from its first group to its last one in that row and is never narrower
-- than its text, so the section after it starts after that text; the last header of a band runs on to the
-- window's right edge. A collapsed section is its header alone, on a line that only such headers share:
-- no group stands on that line or joins it.
-- Nothing is re-sorted: every block keeps its cells and moves as a whole. Sets the header's box (sec.x,
-- sec.y, sec.headW, sec.headH) and the end of the flow, where «Empty» goes.
function L.Flow(lay)
  local width, gap = lay.g.width, lay.gap
  local rows, row = {}, nil
  -- sec: the section that starts here; blk: its group, none for the header of a collapsed section
  local function Put(w, sec, blk, newRow)
    local x = row and (sec and math.max(row.x, row.headEnd) or row.x) + gap
    if not x or newRow or row.folded ~= (blk == nil) or x + math.max(w, sec and sec.headMin or 0) > width then
      x, row = 0, { headEnd = 0, folded = blk == nil }
      rows[#rows + 1] = row
    end
    row.x = x + w
    if sec then row.band, row.headEnd = true, x + sec.headMin end
    if blk and blk.label then row.labels = true end
    row[#row + 1] = { x = x, sec = sec, blk = blk }
  end
  local seen = {}
  for _, blk in ipairs(lay.blocks) do
    local sec = blk.section
    local starts = not seen[sec] and sec or nil
    seen[sec] = true
    if not sec.collapsed then
      Put(blk.w, starts, blk, sec.ownRows)
    elseif starts then
      Put(sec.headMin, sec)
    end
  end
  local shift = {}
  local y, top, h = L.SECTION_TOP, L.SECTION_TOP, 0
  for i, r in ipairs(rows) do
    if i > 1 then y = top + h + lay.rowGap end
    top, h = y + (r.band and L.BAND_H or 0), 0
    local open       -- the section whose header the groups of this row still widen
    for _, at in ipairs(r) do
      local blk, sec = at.blk, at.sec
      if sec then
        sec.x, sec.y, sec.headW = at.x, y, sec.headMin
        open = blk and sec or nil
      end
      if blk then
        -- a group without a label stands level with the cells of its neighbours
        local by = top + ((r.labels and not blk.label) and L.LABEL_H or 0)
        shift[blk] = { at.x - blk.x, by - blk.y }
        blk.x, blk.y = at.x, by
        h = math.max(h, by + blk.h - top)
        if blk.section == open then open.headW = math.max(open.headW, at.x + blk.w - open.x) end
      end
    end
    -- the last header of a band runs on to the right edge, so a narrow one has its line too
    if open then open.headW = width - open.x end
  end
  for _, c in ipairs(lay.cells) do
    local d = shift[c.block]
    if d then c.x, c.y = c.x + d[1], c.y + d[2] end
  end
  -- after a line of collapsed headers «Empty» starts a row of its own: the line counts as full
  lay.flowX, lay.flowY, lay.flowH = row and (row.folded and width or math.max(row.x, row.headEnd)), top, h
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
  if lay.compact then
    -- the last block of the flow: after the last group if it fits there, else on a row of its own
    k = math.max(1, math.min(n, g.cols))
    local w = math.max(k * g.step - L.GAP, lay.emptyLabelW or 0)
    local x, y = lay.flowX, lay.flowY
    if x == nil or x + lay.gap + w > g.width then
      if x ~= nil then y = y + lay.flowH + lay.rowGap end
      x = 0
    else
      x = x + lay.gap
    end
    lay.emptyX, lay.emptyY = x, y
  end
  local y0 = lay.emptyY + L.LABEL_H
  for i, c in ipairs(list) do
    c.x = lay.emptyX + ((i - 1) % k) * g.step
    c.y = y0 + math.floor((i - 1) / k) * g.step
  end
  lay.empties = list
  lay.height = y0 + math.max(1, math.ceil(n / k)) * g.step - L.GAP
  if lay.compact then lay.height = math.max(lay.height, lay.flowY + lay.flowH) end
end

-- Opens or closes sections without touching anything inside them: each body moves as a whole.
function L.Reflow(lay, collapsed)
  if lay.compact then
    for _, sec in ipairs(lay.sections) do sec.collapsed = collapsed and collapsed[sec.id] or false end
    L.Flow(lay)
    L.PlaceEmpties(lay, lay.emptySrc, lay.emptyEach)
    return
  end
  local y = 0
  local shift = {}
  for _, sec in ipairs(lay.sections) do
    sec.collapsed = collapsed and collapsed[sec.id] or false
    y = y + L.SECTION_TOP
    sec.y = y
    y = y + L.HEADER_H
    local bodyY = y + L.BODY_TOP
    shift[sec] = bodyY - sec.bodyY
    sec.bodyY = bodyY
    if not sec.collapsed then y = bodyY + sec.bodyH end
    sec.height = y - sec.y
  end
  for _, blk in ipairs(lay.blocks) do blk.y = blk.y + (shift[blk.section] or 0) end
  for _, c in ipairs(lay.cells) do c.y = c.y + (shift[c.block.section] or 0) end
  lay.emptyY = y + L.EMPTY_TOP
  L.PlaceEmpties(lay, lay.emptySrc, lay.emptyEach)
end

-- Is the cell on screen: not in a collapsed section, not in a folded group.
function L.IsDrawn(cell)
  local blk = cell.block
  return not (blk and (blk.folded or blk.section.collapsed))
end

-- The «spares»: the place right after the last cell of every drawn group that has no reserve cell, where
-- a whole cell fits and nothing moves for it - inside the width, and with nothing else of its row over
-- those columns (another group, the header of a collapsed section, «Empty»). The window shows a «+» there
-- while the player's key is held (W:PaintSpare). Reads the finished layout only; changes nothing in it.
function L.Spares(lay)
  local g = lay.g
  local last, reserved = {}, {}
  for _, c in ipairs(lay.cells) do
    last[c.block] = c
    if c.kind == "reserve" then reserved[c.block] = true end
  end
  local taken = {}
  for _, b in ipairs(lay.blocks) do
    if not b.section.collapsed then taken[#taken + 1] = b end
  end
  if lay.compact then
    for _, sec in ipairs(lay.sections) do
      if sec.collapsed then taken[#taken + 1] = { x = sec.x, y = sec.y, w = sec.headW, h = sec.headH } end
    end
  end
  local right = lay.emptyX + (lay.emptyLabelW or 0)
  for _, e in ipairs(lay.empties) do right = math.max(right, e.x + g.cell) end
  taken[#taken + 1] = { x = lay.emptyX, y = lay.emptyY, w = right - lay.emptyX, h = lay.height - lay.emptyY }
  local spares = {}
  for _, blk in ipairs(lay.blocks) do
    local c = last[blk]
    if c and not reserved[blk] and L.IsDrawn(c) then
      local x = c.x + g.step
      local free = x + g.cell <= g.width
      for _, o in ipairs(taken) do
        if o ~= blk and x < o.x + o.w and o.x < x + g.cell and blk.y < o.y + o.h and o.y < blk.y + blk.h then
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
