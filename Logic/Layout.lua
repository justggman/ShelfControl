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
L.BLOCK_GAP = 14      -- «free» spacing: the gap between groups unless the player set another (ctx.groupGap)
L.GAP_MIN, L.GAP_MAX = 10, 36   -- «free» spacing never goes outside these
L.ROW_GAP_MIN = 6     -- rows of groups never closer than this
L.LABEL_H = 18        -- small group label above its cells (the «normal» density)
L.HEADER_H = 20       -- section header of the «full» style
L.LABEL_PAD = 2       -- a label ends this far before the edge of its group
L.PIN_LABEL_W = 78    -- «Pinned» label left of the strip
L.FOLD_W = 14         -- the arrow after the label of a folded group
L.SLIM_H = 22         -- «Shelves»: a collapsed shelf that keeps its place as a slim bar

-- «Sections» (saved key "headers"): every vertical distance of a section, by density.
L.DENSITY = {
  compact  = { sectionGap = 6,  bodyTop = 3, labelH = 15, rowGap = 6,  emptyTop = 12, pinAfter = 5 },
  normal   = { sectionGap = 10, bodyTop = 6, labelH = 18, rowGap = 8,  emptyTop = 19, pinAfter = 8 },
  spacious = { sectionGap = 16, bodyTop = 8, labelH = 20, rowGap = 12, emptyTop = 26, pinAfter = 10 },
}
-- «Shelves»: rows of a shelf, between shelves (a line in the middle), a name row, an Alt tag.
L.SHELF_DENSITY = {
  compact  = { rowGap = 6,  shelfGap = 9,  nameH = 14, tagH = 11 },
  normal   = { rowGap = 7,  shelfGap = 13, nameH = 16, tagH = 13 },
  spacious = { rowGap = 10, shelfGap = 17, nameH = 18, tagH = 15 },
}
-- «Sections»: the header row: its height, the name and arrow fonts, a faint band behind it.
L.HEADER = {
  full = { h = 20, font = 14, arrow = 12 },
  slim = { h = 16, font = 12, arrow = 10, band = true },
  thin = { h = 13, font = 11, arrow = 9,  band = true },
}

local function Clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

-- Every distance of a view from the settings (ctx, see L.Build): a density profile, and the numbers the
-- player set one by one over it.
function L.Profile(ctx, shelves)
  local q = { aligned = ctx.groupSpacing ~= "free" }
  -- aligned: one cell step from a group to the next, so every group starts on a cell column
  q.gap = q.aligned and L.GAP or Clamp(ctx.groupGap or L.BLOCK_GAP, L.GAP_MIN, L.GAP_MAX)
  if shelves then
    local d = L.SHELF_DENSITY[ctx.shelfDensity] or L.SHELF_DENSITY.normal
    q.rowGap = math.max(L.ROW_GAP_MIN, ctx.shelfRowGap or d.rowGap)
    q.shelfGap = ctx.shelfGap or d.shelfGap
    q.nameH, q.tagH = ctx.nameH or d.nameH, ctx.tagH or d.tagH
    q.labelH = q.nameH
    q.names = ctx.shelfNames or "hold"
    q.altTags = ctx.altTags or "room"
    q.collapse = ctx.shelfCollapsed or (ctx.shelfStays and "stay") or "bottom"
    q.pinAfter = 0            -- under «Pinned» a shelf line, as between two shelves: the top of the body (lay.top)
  else
    local d = L.DENSITY[ctx.density] or L.DENSITY.normal
    q.sectionGap = ctx.sectionGap or d.sectionGap
    q.bodyTop, q.labelH, q.emptyTop, q.pinAfter = d.bodyTop, d.labelH, d.emptyTop, d.pinAfter
    q.rowGap = math.max(L.ROW_GAP_MIN, ctx.rowGap or d.rowGap)
    q.head = L.HEADER[ctx.headerStyle] or L.HEADER.slim
    q.headerH = q.head.h
  end
  return q
end

-- Sizes from the cell size and the number of columns. «Shelves» have one more column at the left, the
-- rail, where the icon of each section stands: the items keep their columns and the window gets wider.
function L.Geometry(cell, cols, shelves)
  cell, cols = cell or 37, cols or 11
  local step = cell + L.GAP
  local rail = shelves and step or 0
  local width = rail + cols * step - L.GAP
  -- the strip «Pinned» starts after its label on a cell column; in «Shelves» after its icon in the rail
  local pinX = shelves and rail or math.ceil(L.PIN_LABEL_W / step) * step
  return { cell = cell, step = step, cols = cols, width = width, rail = rail, pinX = pinX,
           pinCols = math.max(1, math.floor((width - pinX + L.GAP) / step)) }
end

-- Size of a small group: how many cells it has in a row, and its width in px - its cells (with the
-- reserve), and not narrower than its label. The next group starts right after it, so the space between
-- two groups is the same everywhere.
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

local function Index(list)
  local t = {}
  for i, v in ipairs(list) do t[v] = i end
  return t
end

local function Count(u) return u.total or u.count or 0 end

-- units: what is in the bags (see above):
--   { key, bag, slot, itemID, count, total, name, ilvl, group, order, ... } (group already includes the rules)
-- ctx:
--   pins          ordered itemIDs of «Pinned» (empty when the strip is off); pinsOn: the strip is shown
--   collapsed     { [section] = true }
--   folded        { [group] = true } groups shown as their label only («Sections»)
--   empties       { { kind, free, special, btype, name } } free slots, one record per bag type
--   emptyEach     true: every free slot is a cell of its own
--   measure       function(text) -> width in px of a small group label
--   cell, cols    cell size and columns
--   groupSpacing  "aligned" (default): one cell step between groups; "free": groupGap px (10..36)
--   density       «Sections»: "compact" | "normal" (default) | "spacious"; rowGap, sectionGap override one
--                 number of it. shelfDensity: the same for «Shelves», with shelfRowGap, shelfGap, nameH, tagH
--   sectionRows   { [section] = true } sections where every small group starts a new row
--   reserve       false: no reserve cells
--   swap          true: every group that holds an item gets a swap cell after its reserve: a click on it moves the
--                 group to the other window (the bank is open). A group whose items fill their rows gets a row
--                 for it, so every group can be moved.
--   hideVendor    true: «For the vendor» is drawn only with items in it
--   onlyHeld      true: every group is drawn only with items in it (a snapshot: nothing can be put into one)
--   view          "shelves": no header rows. A section is a shelf: rows of cells with its icon in the rail at
--                 their left; its groups stand in those rows one after another, a gap between two of them.
--                 shelfNames "hold" (default; names are tags while the key is held), "need" (a name row
--                 above each group in a shelf of 2+ groups), "always". altTags "room" (default; while the
--                 key is held the rows open so the tags cover nothing, L.Reflow) or "overlay".
--                 shelfCollapsed "bottom" (default; the icon goes to the bottom row, next to the free
--                 slots, L.PlaceEmpties), "stay" (a row of one cell with its icon), "slim" (a 22 px bar).
--                 Anything else: «Sections», with headers (headerStyle full | slim | thin) and labels.
--   sectionOrder, groupOrder   orders of ids (default: G.AllSections(), G.AllGroups())
-- Returns lay = { g, q, pins, sections, blocks, cells, seps, empties, height, unplaced, shelves, stays, ... }.
-- Every y of the body is kept relative too (ry, row): L.Reflow places it, and opens the rows of a shelf for
-- the tags without building again.
function L.Build(units, ctx)
  ctx = ctx or {}
  local shelves = ctx.view == "shelves"
  local g = L.Geometry(ctx.cell, ctx.cols, shelves)
  local q = L.Profile(ctx, shelves)
  local width = g.width
  local pinIndex = Index(ctx.pins or {})
  local reserve = ctx.reserve ~= false
  local swap = ctx.swap == true
  local gap, rowGap = q.gap, q.rowGap
  local lay = { g = g, q = q, pins = {}, sections = {}, blocks = {}, cells = {}, seps = {}, empties = {}, unplaced = {},
                shelves = shelves, stays = shelves and q.collapse ~= "bottom", slim = shelves and q.collapse == "slim", swap = swap,
                roomable = shelves and q.altTags == "room" and q.names ~= "always", room = false,
                pinsOn = ctx.pinsOn ~= false and ctx.pins ~= nil }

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
  -- the bank: a strip with nothing pinned in it is not drawn (W:HidesEmptyPins)
  if ctx.hideEmptyPins and #lay.pins == 1 then lay.pinsOn = false end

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
  -- aligned: a labelled group is a whole number of cells wide, so the next one starts on a cell column too
  local function Snap(w)
    if not q.aligned then return w end
    return math.min(width - g.rail, math.ceil((w + L.GAP) / g.step) * g.step - L.GAP)
  end

  for _, sid in ipairs(sectionOrder) do
    local groups, total = {}, 0
    for _, gid in ipairs(groupOrder) do
      if G.SectionOf(gid) == sid then
        if G.IsOn(gid) then total = total + 1 end
        local always = not ctx.onlyHeld and G.IsAlways(gid) and not (ctx.hideVendor and gid == G.VENDOR)
        if by[gid] or always then table.insert(groups, gid) end
      end
    end
    if #groups > 0 then
      -- a section that can hold one group only: its header names it, the group needs no label
      local single = total <= 1
      local labelled = shelves and (q.names == "always" or (q.names == "need" and #groups > 1))
      -- room: while the key is held the rows of an unlabelled shelf open, so each tag stands above its cells
      local roomGap = (lay.roomable and not labelled) and math.max(rowGap, q.tagH + 2) or rowGap
      -- The body is laid out from its own top, also when the section is collapsed: L.Reflow puts it into
      -- the window as a whole, so opening the section later never re-sorts it.
      local sec = { id = sid, groups = groups, single = single, labelled = labelled, rowGap0 = rowGap,
                    roomD = roomGap - rowGap, bodyY = 0 }
      local rowX, ry, row, rowH, prev = nil, 0, 0, 0, nil
      local ownRows = ctx.sectionRows ~= nil and ctx.sectionRows[sid] == true
      for _, gid in ipairs(groups) do
        local entries = by[gid] or {}
        local label
        if shelves then label = labelled and G.GroupName(gid) or nil
        elseif not single or G.IsCustom(gid) then label = G.GroupName(gid) end
        -- a folded group is its label alone; its cells exist (new items still find their places) but are not drawn
        local folded = not shelves and label ~= nil and ctx.folded ~= nil and ctx.folded[gid] == true
        -- + the reserve; an empty group keeps one, and a group whose items fill their rows has none: a
        -- reserve would take a row of the window for itself
        local full = #entries > 0 and #entries % g.cols == 0
        local nRes = ((reserve and not full) or #entries == 0) and 1 or 0
        -- + the swap cell, after the reserve; it may open a row of its own
        local nSwap = (swap and #entries > 0) and 1 or 0
        local n = #entries + nRes + nSwap
        local k, bw = L.BlockSize(n, label, ctx.measure, g)
        if label then bw = Snap(bw) end
        if folded then bw = Snap(L.FoldedWidth(label, #entries, ctx.measure, g)) end
        local sameRow = false
        if rowX == nil or ownRows or rowX + gap + bw > width then
          if rowX ~= nil then ry, row = ry + rowH + rowGap, row + 1 end
          rowX, rowH, prev = g.rail, 0, nil
        else
          rowX, sameRow = rowX + gap, true
        end
        local labelH = label and q.labelH or 0
        local rows = folded and 1 or math.ceil(n / k)
        local bh = folded and labelH or (labelH + rows * g.step - L.GAP)
        local blk = { group = gid, section = sec, label = label, folded = folded, x = rowX, ry = ry, row = row,
                      w = bw, h0 = bh, h = bh, cols = k, rows = rows, labelH = labelH, rects = {} }
        for i = 0, rows - 1 do
          blk.rects[#blk.rects + 1] = { x = rowX, ry = ry + labelH + i * g.step, row = row + i, h = g.cell,
                                        w = math.min(n - i * k, k) * g.step - L.GAP }
        end
        table.insert(lay.blocks, blk)
        if shelves and sameRow and prev then
          -- the divider stands in the middle of the gap, between the last cell of one group and the next
          local pr = prev.rects[#prev.rects]
          local left = labelled and prev.x + prev.w or pr.x + pr.w
          lay.seps[#lay.seps + 1] = { section = sec, x = (left + rowX) / 2, ry = ry + labelH, row = row, gapW = rowX - left,
                                      h = labelled and math.min(prev.h0, bh) - labelH or g.cell }
        end
        local function Pos(i)
          if folded then return rowX, ry, row end
          local r = math.floor((i - 1) / k)
          return rowX + ((i - 1) % k) * g.step, ry + labelH + r * g.step, row + r
        end
        for i, e in ipairs(entries) do
          local cx, cy, cr = Pos(i)
          local cell = { group = gid, x = cx, ry = cy, row = cr, block = blk }
          cell.kind, cell.key, cell.itemID, cell.stack, cell.state = "slot", e.stack.key, e.stack.itemID, e.stack, "item"
          table.insert(lay.cells, cell)
        end
        if nRes > 0 then
          local cx, cy, cr = Pos(#entries + 1)
          table.insert(lay.cells, { kind = "reserve", group = gid, block = blk, state = "reserve", x = cx, ry = cy, row = cr })
        end
        if nSwap > 0 then
          local cx, cy, cr = Pos(#entries + nRes + 1)
          table.insert(lay.cells, { kind = "swap", group = gid, block = blk, state = "swap", x = cx, ry = cy, row = cr })
        end
        if shelves and not labelled then
          -- the next group goes on in the last row of this one, right after its last cell
          rowX = rowX + (n - (rows - 1) * k) * g.step - L.GAP
          ry, row, rowH = ry + (rows - 1) * g.step, row + rows - 1, g.cell
        else
          rowX, rowH = rowX + bw, math.max(rowH, bh)
        end
        prev = blk
      end
      sec.bodyH0, sec.rows = ry + rowH, row + 1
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
-- when both do not fit one row, the free slots start under the icons, from the left. Every free slot one by
-- one: they keep the item columns, on a shelf of their own under the icons (lay.emptyShelf, lay.emptyLine).
function L.PlaceEmpties(lay, empties, each)
  local g, q = lay.g, lay.q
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
  lay.emptyX, lay.emptyShelf, lay.emptyLine = 0, nil, nil
  local y0 = lay.emptyY + q.labelH
  if lay.shelves then
    k = g.cols + 1
    local icons = 0
    for _, sec in ipairs(lay.sections) do
      if sec.collapsed and not lay.stays then
        sec.x, sec.y = (icons % k) * g.step, lay.emptyY + math.floor(icons / k) * g.step
        icons = icons + 1
      end
    end
    lay.bottomIcons = icons
    y0 = lay.emptyY
    if each then
      local iconRows = math.ceil(icons / k)
      if iconRows > 0 then
        y0 = lay.emptyY + iconRows * g.step - L.GAP + q.shelfGap
        lay.emptyLine = y0 - q.shelfGap + (q.shelfGap - 1) / 2
      end
      k, lay.emptyX = g.cols, g.rail
      lay.emptyShelf = { y = y0, rows = math.max(1, math.ceil(n / k)) }
    elseif icons + n <= k then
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
-- inside them: each body moves as a whole. Sets sec.y (the header; in «Shelves» the icon, with sec.x),
-- every y of the body, and the place of «Empty». room (nil: as it was): the player's key is held and the
-- rows of the unlabelled shelves open for the tags (lay.roomable); nothing changes its column.
function L.Reflow(lay, collapsed, room)
  if room ~= nil then lay.room = room and lay.roomable or false end
  local g, q = lay.g, lay.q
  -- «Shelves» under «Pinned»: the gap with its line is the top of the body, so a tag may rise into it
  lay.top = (lay.shelves and lay.pinsOn) and q.shelfGap or 0
  local y, first = lay.top, true
  local function Open(sec) return lay.room and sec.roomD or 0 end
  for i, sec in ipairs(lay.sections) do
    sec.collapsed = collapsed and collapsed[sec.id] or false
    local d = Open(sec)
    sec.rowGap = sec.rowGap0 + d
    sec.bodyH = sec.bodyH0 + (sec.rows - 1) * d
    if lay.shelves then
      local drawn = not sec.collapsed or lay.stays
      -- how far a tag may rise above the shelf without crossing the line (or «Pinned») above it
      local half = math.floor((q.shelfGap - 1) / 2)
      sec.cap = (first and not lay.pinsOn) and 0 or half
      sec.extra = (lay.room and drawn and not sec.collapsed and not sec.labelled) and math.max(0, q.tagH + 1 - sec.cap) or 0
      if drawn then first = false end
      y = y + sec.extra
      sec.bodyY = y
      -- a collapsed shelf leaves the stack: L.PlaceEmpties puts its icon into the bottom row. Or, where the
      -- player chose so (lay.stays), it keeps its place as a row of one cell or a slim bar
      if drawn then
        sec.x, sec.y = 0, y
        sec.h = sec.collapsed and (lay.slim and L.SLIM_H or g.cell) or sec.bodyH
        y = y + sec.h + q.shelfGap
      end
    else
      y = y + (i == 1 and 0 or q.sectionGap)
      sec.y = y
      y = y + q.headerH
      sec.bodyY = y + q.bodyTop
      if not sec.collapsed then y = sec.bodyY + sec.bodyH end
    end
  end
  for _, blk in ipairs(lay.blocks) do
    local sec = blk.section
    local d = Open(sec)
    blk.y = sec.bodyY + blk.ry + blk.row * d
    blk.h = blk.h0 + (blk.rows - 1) * d
    for _, r in ipairs(blk.rects) do r.y = sec.bodyY + r.ry + r.row * d end
  end
  for _, c in ipairs(lay.cells) do
    local sec = c.block.section
    c.y = sec.bodyY + c.ry + c.row * Open(sec)
  end
  for _, s in ipairs(lay.seps) do s.y = s.section.bodyY + s.ry + s.row * Open(s.section) end
  if lay.shelves then
    lay.emptyY = y
  else
    lay.emptyY = y + q.emptyTop
    lay.emptyLineY = y + math.floor(q.emptyTop * 8 / 19 + 0.5) + 3
  end
  L.PlaceEmpties(lay, lay.emptySrc, lay.emptyEach)
end

-- «Shelves»: the shade of the faint tint behind every group, 0 (none) to 3. A group never shares its shade
-- with its left neighbour in the row or with the groups right above it: two shades alternate in reading
-- order, a third one only where both are taken, a fourth where three neighbours touch each other.
local function Boxes(b) return b.label and { b } or b.rects end

local function Neighbours(blk, same)
  local out, mine = {}, Boxes(blk)
  local first = mine[1]
  local left, lx = nil, -math.huge
  for _, m in ipairs(same) do
    for _, p in ipairs(Boxes(m)) do
      if math.abs(p.y - first.y) < 0.5 and p.x + p.w <= first.x + 0.5 and p.x > lx then lx, left = p.x, m end
    end
  end
  if left then out[#out + 1] = left end
  for _, r in ipairs(mine) do
    local best = -math.huge
    for _, m in ipairs(same) do
      for _, p in ipairs(Boxes(m)) do
        if p.x < r.x + r.w and r.x < p.x + p.w and p.y + p.h <= r.y + 0.5 then best = math.max(best, p.y + p.h) end
      end
    end
    for _, m in ipairs(same) do
      for _, p in ipairs(Boxes(m)) do
        if p.x < r.x + r.w and r.x < p.x + p.w and math.abs(p.y + p.h - best) < 0.5 then
          local known = false
          for _, o in ipairs(out) do if o == m then known = true end end
          if not known then out[#out + 1] = m end
        end
      end
    end
  end
  return out
end
L.ShadeNeighbours = Neighbours

function L.Shades(lay)
  local shade = {}
  for _, sec in ipairs(lay.sections) do
    local list, at = {}, {}
    for _, b in ipairs(lay.blocks) do
      if b.section == sec then list[#list + 1] = b; at[b] = #list end
    end
    local nb = {}
    for i, b in ipairs(list) do
      local others = {}
      for _, o in ipairs(list) do if o ~= b then others[#others + 1] = o end end
      nb[i] = {}
      for _, o in ipairs(Neighbours(b, others)) do
        if at[o] < i then nb[i][#nb[i] + 1] = o end
      end
    end
    local function Go(i)
      if i > #list then return true end
      local prev = list[i - 1]
      local pref = (prev and shade[prev] ~= 1) and { 1, 0, 2, 3 } or { 0, 1, 2, 3 }
      for _, v in ipairs(pref) do
        local taken = false
        for _, o in ipairs(nb[i]) do if shade[o] == v then taken = true end end
        if not taken then
          shade[list[i]] = v
          if Go(i + 1) then return true end
        end
      end
      shade[list[i]] = nil
      return false
    end
    if not Go(1) then
      for i, b in ipairs(list) do shade[b] = (i - 1) % 2 end
    end
  end
  return shade
end

-- Is the cell on screen: not in a collapsed section, not in a folded group.
function L.IsDrawn(cell)
  local blk = cell.block
  return not (blk and (blk.folded or blk.section.collapsed))
end

-- The «spares»: the place right after the last cell of every drawn group that has no reserve or swap cell, where
-- a whole cell fits and nothing moves for it - inside the width, and with nothing else of its row over
-- those columns (another group, «Empty»). The window shows a «+» there while the player's key is held
-- (W:PaintSpare). Reads the finished layout only; changes nothing in it.
function L.Spares(lay)
  local g = lay.g
  local last, reserved = {}, {}
  for _, c in ipairs(lay.cells) do
    last[c.block] = c
    if c.kind == "reserve" or c.kind == "swap" then reserved[c.block] = true end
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
