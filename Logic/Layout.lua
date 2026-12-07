-- Layout: where every cell of the window goes. Pure Lua (no game API), checked outside the game.
--
-- Build() makes the layout when the window opens (or after the player moves or pins an item, folds a
-- group, changes a setting). Until the next Build the layout stays frozen: Reconcile() only tells which
-- cells now hold what - an item that left leaves a gap (or a ghost, if it has a stock level and none
-- are left), a new item takes its own old place, its group's reserve cell or a gap of its group, and
-- otherwise the window lays out again.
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
--   ghosts        { { itemID, group, name, icon } } items with a stock level and none in the bags
--   collapsed     { [section] = true }
--   folded        { [group] = true } groups shown as their label only
--   empties       { { kind, free, special, btype, name } } free slots, one record per bag type
--   emptyEach     true: every free slot is a cell of its own
--   measure       function(text) -> width in px of a small group label
--   cell, cols    cell size and columns
--   groupGap      px between small groups in a row (default L.BLOCK_GAP)
--   sectionRows   { [section] = true } sections where every small group starts a new row
--   reserve       false: no reserve cells
--   compact       true: no header rows; the section's name opens the label line of its first group and
--                 everything flows in rows one after another (L.Flow)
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

  -- «Pinned»: the player's order, stacks of one item by slot order, a ghost when none is left.
  local pinned = {}
  for _, u in ipairs(units) do
    if pinIndex[u.itemID] then
      pinned[u.itemID] = pinned[u.itemID] or {}
      table.insert(pinned[u.itemID], u)
    end
  end
  local ghostOf = {}
  for _, gh in ipairs(ctx.ghosts or {}) do ghostOf[gh.itemID] = gh end
  for _, id in ipairs(ctx.pins or {}) do
    local list = pinned[id]
    if list then
      table.sort(list, function(a, b) return (a.order or 0) < (b.order or 0) end)
      for _, u in ipairs(list) do
        table.insert(lay.pins, { kind = "slot", key = u.key, itemID = u.itemID, stack = u, state = "item", pinned = true })
      end
    elseif ghostOf[id] then
      table.insert(lay.pins, { kind = "ghost", itemID = id, ghost = ghostOf[id], state = "ghost", pinned = true })
    end
  end
  table.insert(lay.pins, { kind = "addpin" })
  L.PlacePins(lay)

  -- Small groups: everything that is not pinned, plus ghosts of unpinned items.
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
  for _, gh in ipairs(ctx.ghosts or {}) do
    if not pinIndex[gh.itemID] then
      Add(gh.group or G.MISC, { ghost = gh, name = gh.name, ilvl = gh.ilvl, itemID = gh.itemID, count = 0, order = math.huge })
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
        -- measured with as many items as the section has cells, so a count that grows later never runs
        -- into the label after it
        local most = 0
        for _, gid in ipairs(groups) do most = most + #(by[gid] or {}) + 1 end
        local text = G.SectionName(sid) .. " (" .. most .. ")"
        sec.headW = math.ceil(ctx.measureHead and ctx.measureHead(text) or 0) + L.HEAD_ARROW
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
        -- compact: the section's header stands in the label line of its first group, the label after it
        local head = compact and gid == groups[1]
        local labelX
        if head then
          local lw = folded and bw or label and (math.ceil(ctx.measure and ctx.measure(label) or 0) + L.LABEL_PAD) or 0
          bw = math.min(width, math.max(folded and 0 or (k * g.step - L.GAP), sec.headW + (label and L.GAP or 0) + lw))
          labelX = label and (sec.headW + L.GAP) or nil
        end
        if compact then
          rowX, rowY = 0, 0     -- L.Flow puts the block in its place
        elseif rowX == nil or ownRows or rowX + gap + bw > width then
          if rowX ~= nil then rowY = rowY + rowH + rowGap end
          rowX, rowH = 0, 0
        else
          rowX = rowX + gap
        end
        local labelH = (label or head) and L.LABEL_H or 0
        local rows = math.ceil(n / k)
        local bh = folded and labelH or (labelH + rows * g.step - L.GAP)
        local blk = { group = gid, section = sec, label = label, labelX = labelX, folded = folded,
                      x = rowX, y = rowY, w = bw, h = bh, cols = k }
        table.insert(lay.blocks, blk)
        local function Pos(i)
          if folded then return rowX, rowY end
          return rowX + ((i - 1) % k) * g.step, rowY + labelH + math.floor((i - 1) / k) * g.step
        end
        for i, e in ipairs(entries) do
          local cx, cy = Pos(i)
          local cell = { group = gid, x = cx, y = cy, block = blk }
          if e.stack then
            cell.kind, cell.key, cell.itemID, cell.stack, cell.state = "slot", e.stack.key, e.stack.itemID, e.stack, "item"
          else
            cell.kind, cell.itemID, cell.ghost, cell.state = "ghost", e.itemID, e.ghost, "ghost"
          end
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

-- Compact layout: headers and groups go one after another in rows, as words in a line, so a section
-- starts where the one before it ended. A collapsed section is its header alone. Nothing is re-sorted:
-- every block keeps its cells and moves as a whole. Sets sec.x, sec.y (the header) and the end of the
-- flow, where «Empty» goes.
function L.Flow(lay)
  local width, gap = lay.g.width, lay.gap
  local x, y, h = nil, L.SECTION_TOP, 0
  local function Put(w, bh, newRow)
    if x == nil or newRow or x + gap + w > width then
      if x ~= nil then y = y + h + lay.rowGap end
      x, h = 0, 0
    else
      x = x + gap
    end
    local px = x
    x, h = x + w, math.max(h, bh)
    return px, y
  end
  local seen, shift = {}, {}
  for _, blk in ipairs(lay.blocks) do
    local sec = blk.section
    if sec.collapsed then
      if not seen[sec] then sec.x, sec.y = Put(sec.headW, L.LABEL_H, sec.ownRows) end
    else
      local nx, ny = Put(blk.w, blk.h, sec.ownRows)
      if not seen[sec] then sec.x, sec.y = nx, ny end
      shift[blk] = { nx - blk.x, ny - blk.y }
      blk.x, blk.y = nx, ny
    end
    seen[sec] = true
  end
  for _, c in ipairs(lay.cells) do
    local d = shift[c.block]
    if d then c.x, c.y = c.x + d[1], c.y + d[2] end
  end
  lay.flowX, lay.flowY, lay.flowH = x, y, h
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

-- Every cell that can hold an item: the pins first, then the grid.
function L.AllCells(lay)
  local all = {}
  for _, c in ipairs(lay.pins) do if c.kind ~= "addpin" then table.insert(all, c) end end
  for _, c in ipairs(lay.cells) do table.insert(all, c) end
  return all
end

-- Brings a frozen layout up to date with what is in the bags now. Changes cells in place, never
-- moves one, except that a newly arrived pinned item is added to the end of «Pinned».
-- ctx: isPinned(itemID), groupOf(unit), hasNorm(itemID). Returns the units with no place: the window
-- lays out again for them.
function L.Reconcile(lay, units, ctx)
  local byKey, total = {}, {}
  for _, u in ipairs(units) do
    byKey[u.key] = u
    total[u.itemID] = (total[u.itemID] or 0) + Count(u)
  end
  local shown = {}
  for _, cell in ipairs(L.AllCells(lay)) do
    if cell.kind == "slot" then
      local u = byKey[cell.key]
      if u and u.itemID == cell.itemID and not shown[u.key] then
        cell.stack, cell.state = u, "item"
        shown[u.key] = true
      else
        -- with a stock level it waits as a ghost: the item may be back below, in another slot;
        -- the last loop turns it into a gap if some of it is still in the bags
        cell.stack = nil
        cell.state = (ctx.hasNorm and ctx.hasNorm(cell.itemID)) and "ghost" or "gap"
      end
    elseif cell.kind == "ghost" then
      cell.state = "ghost"          -- a returned item may take it below; otherwise it turns into a gap
    end
  end

  local function Take(cell, u)
    cell.kind, cell.key, cell.itemID, cell.stack, cell.state, cell.ghost = "slot", u.key, u.itemID, u, "item", nil
    shown[u.key] = true
  end
  -- A place of this very item that stands empty: its ghost, or the cell its stack has just left (the
  -- item went to another slot, or the stack a merged cell was bound to ran out while others remain).
  local function OwnPlace(cells, itemID, group)
    for _, c in ipairs(cells) do
      if c.kind ~= "addpin" and c.itemID == itemID and (group == nil or c.group == group)
         and (c.state == "ghost" or c.state == "gap") then return c end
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
  for _, cell in ipairs(L.AllCells(lay)) do
    if cell.state == "ghost" and (total[cell.itemID] or 0) > 0 then cell.state = "gap" end
  end
  if pinsChanged then L.PlacePins(lay) end
  return lay.unplaced, pinsChanged
end

-- Do two cells of a layout overlap? (the stand checks that none do)
function L.Overlaps(lay, a, b)
  local c = lay.g.cell
  return a.x < b.x + c and b.x < a.x + c and a.y < b.y + c and b.y < a.y + c
end
