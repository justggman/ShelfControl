-- WindowDraw: the frames of a window put where its layout says (Draw), and what they show (Paint).
-- Both run at any time, in a fight too; only making more buttons waits for its end (Window.lua).
local _, ns = ...
local L, G, St, T = ns.Layout, ns.Groups, ns.Style, ns.L
local W = ns.Window
local PAD, TOP, TOOLBAR, FOOTER_H = W.PAD, W.TOP, W.TOOLBAR, W.FOOTER_H

-- «Shelves»: the game's own bag icons stand for the built-in sections. A section the player made, or one
-- whose art this client lacks, shows the first letters of its name instead.
local SHELF_ICONS = {
  consumables = "bags-icon-consumables", quest = "bags-icon-questitem", crafting = "bags-icon-profession-goods",
  class = "bags-icon-reagents", sell = "bags-icon-junk", other = "bags-icon-multiple", personal = "bags-icon-equipment",
}
-- The strip «Pinned» is a shelf there too: a pin of the game's art, the first one this client has, in a ring
-- of the game's art that looks like the one drawn into those bag icons.
local PIN_ICONS = { "friendslist-recentallies-pin-yellow", "friends-icon-pinned" }
local PIN_RING = "UI-HUD-UnitFrame-TotemFrame"

---------------------------------------------------------------- drawing
-- A font string in the font of «object» at «ratio» of its size (1: the font object itself).
local function ScaleFont(fs, object, ratio)
  local o = type(object) == "string" and _G[object] or object
  if ratio == 1 or not (o and o.GetFont) then
    if fs.SetFontObject then fs:SetFontObject(object) end
    return
  end
  local path, size, flags = o:GetFont()
  if path and size then fs:SetFont(path, math.floor(size * ratio + 0.5), flags) end
end

-- the colours of the marks between groups
local SEP = { 0.54, 0.44, 0.28 }            -- «Shelves»: divider and the mark of a wrapped row
local VSEP = { 0.42, 0.32, 0.2, 0.85 }      -- «Sections»: hairline in the gap
local TINT = { 0.91, 0.78, 0.55 }           -- «Shelves»: the faint tint behind a group
local PLATE = { 1, 0.92, 0.75 }             -- «Sections»: the faint plate behind a group
local EMPTY_LINE = { 0.23, 0.18, 0.11 }     -- the line over the free slots
local FREE_FILL = { 0.14, 0.11, 0.055 }     -- the dark round ground of the free slots' icon
local SHADES = { 0, 1, 1.8, 2.6 }
-- the exchange badge on a group's name (W:PaintSpare): 14 px and a gap of 2
local BADGE_W = 16
local function Clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

-- «Shelves»: the ring of a round icon (the bag icons' art has one drawn in; a section the player made, the
-- free slots and «Pinned» get this one): ring, dark round ground and what stands in it, all at «size».
local function Ring(owner, size, atlasOK)
  owner.ring:SetSize(size * 0.88, size * 0.88)
  owner.fill:SetSize(size * 0.7, size * 0.7)
  if atlasOK then owner.ring:SetAtlas(PIN_RING) end
  owner.ring:SetShown(atlasOK); owner.fill:SetShown(atlasOK)
end

function W:Draw()
  local lay = self.lay
  local g, q = lay.g, lay.q
  local content = self.content
  local countSize = ns.Opt("countSize")
  -- Frames are reused in the same order, so an unchanged layout puts every button back where it was;
  -- only the ones left over are hidden at the end (hiding a button under the cursor would break a drag).
  for _, h in ipairs(self.pool) do h.cell = nil end
  for _, c in ipairs(self.cells) do c.data = nil end
  local nPool, nCell, nLabel, nHeader, nLine, nMark = 0, 0, 0, 0, 0, 0
  local shelves = lay.shelves
  self.marks = self.marks or {}
  local ringOK = St.HasAtlas(PIN_RING)

  local function PlaceHolder(cell, parent)
    nPool = nPool + 1
    local h = self.pool[nPool]
    local btn = h.button
    h:SetParent(parent)
    -- the cell, the button over it and the overlay over the button: said again wherever the cell is put
    -- (the button's level is its own, see ns.ItemButton, and a new parent may level its children anew)
    h:SetFrameLevel(parent:GetFrameLevel() + 1)
    btn:SetFrameLevel(h:GetFrameLevel() + 1)
    h.overlay:SetFrameLevel(btn:GetFrameLevel() + 6)
    h:SetSize(g.cell, g.cell)
    h:ClearAllPoints()
    h:SetPoint("TOPLEFT", parent, "TOPLEFT", cell.x, -cell.y)
    h:SetID(cell.stack.bag)
    btn:SetID(cell.stack.slot)
    ns.SizeItemButton(btn, g.cell, countSize)
    h.cell = cell
    h:Show()
    btn:Show()
    cell.holder = h
  end
  local function PlaceCell(data, parent, x, y)
    nCell = nCell + 1
    local c = self:GetCell(nCell)
    c:SetParent(parent)
    c:SetSize(g.cell, g.cell)
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    St.NumberFont(c.text, countSize)
    c.data = data
    c:Show()
    data.plain = c
    return c
  end
  local function Place(cell, parent)
    cell.holder, cell.plain = nil, nil
    if cell.kind == "slot" and cell.state == "item" and cell.stack then
      PlaceHolder(cell, parent)
    else
      PlaceCell(cell, parent, cell.x, cell.y)
    end
  end
  -- tag: in «Shelves» without a name row the name of a group is a tag over its first cells, there only
  -- while the player's key is held (W:PaintSpare)
  local function PlaceLabel(blk, text, x, y, width, tag, height, ratio)
    nLabel = nLabel + 1
    local b = self:GetLabel(nLabel)
    b.group, b.block, b.tag = blk and blk.group or nil, blk, tag
    b.text:SetText(tag and "" or text)
    b.tagText:SetText(tag and text or "")
    ScaleFont(tag and b.tagText or b.text, St.FONT_SMALL, ratio or 1)
    b.tagText:SetWidth(math.max(1, width - 6))
    b.back:SetShown(tag == true)
    b.arrow:SetShown(blk ~= nil and blk.folded)
    b:SetAlpha(1)
    b:SetSize(width, height or q.labelH)
    -- a tag lies over the item buttons (PlaceHolder: the overlay of a button is 8 levels up)
    b:SetFrameLevel(content:GetFrameLevel() + (tag and 10 or 1))
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
    b:SetShown(not tag or ns.ModDown())
  end
  -- «Shelves»: a thin line across the window, in the middle of a gap between shelves
  local function PlaceLine(y)
    nLine = nLine + 1
    local t = self.shelfLines[nLine]
    if not t then
      t = content:CreateTexture(nil, "ARTWORK")
      local c = self:Ink(St.LINE)
      t:SetColorTexture(c[1], c[2], c[3], 0.55)
      t:SetHeight(1)
      self.shelfLines[nLine] = t
    end
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -math.floor(y))
    t:SetWidth(g.width)
    t:Show()
  end
  -- a mark between groups: a plain rectangle under the cells, it takes no room
  local function Mark(x, y, w, h, r, gr, b, a)
    nMark = nMark + 1
    local t = self.marks[nMark]
    if not t then
      t = content:CreateTexture(nil, "BACKGROUND", nil, 2)
      self.marks[nMark] = t
    end
    t:SetColorTexture(r, gr, b, a)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
    t:SetSize(math.max(1, w), math.max(1, h))
    t:Show()
  end
  local function Drawn(blk) return not blk.section.collapsed and not blk.folded end

  -- «Pinned»
  -- (its place, top or bottom, is W:Resize's; folded, it is its name alone with the number of its items)
  if lay.pinsOn then
    for _, cell in ipairs(lay.pins) do Place(cell, self.pinsFrame) end
    self.pinsFrame:SetSize(g.width - g.pinX, math.max(g.cell, lay.pinsHeight))
    self.pinsFrame:Show()
    self.pinLabel:SetText(G.GroupName(G.PINNED))
    self.pinLabel:SetShown(not shelves)
    self.pinFold:SetShown(not shelves)
    local folded = lay.pinsFolded
    self.pinCount:SetText(folded and lay.pinsFoldText or "")
    self.pinCount:SetShown(folded)
    self.pinArrow:SetShown(folded)
    self.pinLine:SetShown(lay.pinLine)
    self.pinLine:ClearAllPoints()
    self.pinLine:SetPoint("BOTTOMLEFT", self.pinsFrame, "TOPLEFT", -g.pinX, math.floor((lay.pinGap - 1) / 2))
    self.pinLine:SetSize(g.width, 1)
    self.pinIcon:SetAlpha(lay.pinsFolded and 0.5 or 1)
    self.pinIcon:SetShown(shelves)
    if shelves then
      local icon, atlas = self.pinIcon, nil
      for _, name in ipairs(PIN_ICONS) do
        if not atlas and St.HasAtlas(name) then atlas = name end
      end
      -- the ring's art has no margin and a bag icon's has one: these shares of an icon's size make the circles equal
      local size, ring = g.cell - 3, atlas ~= nil and ringOK
      local pin = ring and size * 0.55 or g.cell - 9
      icon:SetSize(g.cell, g.cell)
      if atlas then icon.icon:SetAtlas(atlas) end
      Ring(icon, size, ring)
      icon.icon:SetSize(pin, pin)
      icon.icon:SetShown(atlas ~= nil)
      icon.letters:SetText(atlas and "" or ns.Letters(G.GroupName(G.PINNED), 2))
    end
  else
    self.pinsFrame:Hide()
    self.pinFold:Hide()
    self.pinLine:Hide()
  end

  -- sections, the labels of their groups, the cells
  local head = q.head
  for _, sec in ipairs(lay.sections) do
    nHeader = nHeader + 1
    local hdr = self:GetHeader(nHeader)
    hdr.sec = sec
    hdr:ClearAllPoints()
    local art, slim, custom = false, false, false
    hdr.icon:ClearAllPoints(); hdr.letters:ClearAllPoints(); hdr.ring:ClearAllPoints(); hdr.fill:ClearAllPoints()
    hdr.text:ClearAllPoints(); hdr.arrow:ClearAllPoints()
    if shelves then
      slim = sec.collapsed and lay.slim
      local atlas = SHELF_ICONS[sec.id]
      art = atlas ~= nil and St.HasAtlas(atlas)
      custom = not art
      if art then hdr.icon:SetAtlas(atlas) end
      -- the icon of the section: at the left of its shelf, or in the bottom row while it is collapsed; a
      -- collapsed shelf that keeps its place as a slim bar: a small icon, the name and the number, the arrow
      local h = slim and L.SLIM_H or g.cell
      local size = slim and (L.SLIM_H - 2) or (g.cell - 3)
      hdr:SetSize(slim and g.width or g.cell, h)
      hdr:SetPoint("TOPLEFT", content, "TOPLEFT", sec.x, -sec.y)
      for _, r in ipairs({ hdr.icon, hdr.letters, hdr.ring, hdr.fill }) do
        r:SetPoint("CENTER", hdr, "TOPLEFT", g.cell / 2, -h / 2)
      end
      hdr.icon:SetSize(size, size)
      Ring(hdr, size, custom and ringOK)
      hdr.letters:SetText(art and "" or ns.Letters(G.SectionName(sec.id), 2))
      ScaleFont(hdr.letters, St.FONT, slim and 0.75 or 1)
      St.NumberFont(hdr.count, countSize)
      -- a collapsed shelf is dimmer, its number in the labels' gold (the free slots' number stays white)
      local dim = sec.collapsed and not slim
      hdr.icon:SetAlpha(dim and 0.78 or 1)
      hdr.icon:SetDesaturated(self.snapshot)     -- a snapshot's shelves: grey icons, as its frame
      hdr.ring:SetDesaturated(self.snapshot)
      local label = self:Ink(St.LABEL)
      hdr.count:SetTextColor(label[1], label[2], label[3])
      hdr.rail:SetHeight(math.max(1, sec.bodyH - g.cell - 3))
      if slim then
        hdr.text:SetPoint("LEFT", hdr, "LEFT", g.rail, 0)
        ScaleFont(hdr.text, St.FONT, 12 / 14)
        hdr.text:SetTextColor(St.FAINT[1], St.FAINT[2], St.FAINT[3])
        hdr.arrow:SetPoint("RIGHT", hdr, "RIGHT", -2, 0)
        hdr.arrow:SetSize(10, 10)
        hdr.arrow:SetRotation(0)
      end
    else
      hdr:SetSize(g.width, head.h)
      hdr:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -sec.y)
      hdr.text:SetPoint("LEFT", hdr, "LEFT", 0, 0)
      ScaleFont(hdr.text, St.FONT, head.font / 14)
      local label = self:Ink(St.LABEL)
      hdr.text:SetTextColor(label[1], label[2], label[3])
      hdr.arrow:SetPoint("RIGHT", hdr, "RIGHT", 0, 0)
      hdr.arrow:SetSize(head.arrow, head.arrow)
      hdr.arrow:SetRotation(sec.collapsed and 0 or -math.pi / 2)
      hdr.ring:Hide(); hdr.fill:Hide()
    end
    hdr.band:SetShown(not shelves and head.band)
    hdr.text:SetShown(not shelves or slim)
    hdr.line:SetShown(not shelves)
    hdr.arrow:SetShown(not shelves or slim)
    hdr.icon:SetShown(art)
    hdr.letters:SetShown(shelves and not art)
    hdr.count:SetShown(shelves and sec.collapsed and not slim)
    hdr.rail:SetShown(shelves and not sec.collapsed and sec.bodyH > g.cell)
    hdr:Show()
  end

  -- the marks between groups (no room of their own: inside the gaps)
  local shades = L.Shades(lay)
  local tintC, sepC, vsepC, plateC = self:Ink(TINT), self:Ink(SEP), self:Ink(VSEP), self:Ink(PLATE)
  if shelves then
    local marks = ns.Opt("shelfMarks", self.key)
    local tint = marks == "tint" or marks == "both"
    local line = marks == "line" or marks == "both"
    local padX = Clamp(math.floor(q.gap / 2) - 1, 2, 8)
    for _, blk in ipairs(lay.blocks) do
      local s = shades[blk] or 0
      if tint and s > 0 and Drawn(blk) then
        local a = 0.07 * SHADES[s + 1]
        local padY = Clamp(math.floor(blk.section.rowGap / 2) - 1, 2, 5)
        if blk.label then
          Mark(blk.x - padX, blk.y - padY, blk.w + 2 * padX, blk.h + 2 * padY, tintC[1], tintC[2], tintC[3], a)
        else
          for i, r in ipairs(blk.rects) do
            local top = i == 1 and padY or 0
            local bottom = i < #blk.rects and blk.rects[i + 1].y - r.y - r.h or padY
            Mark(r.x - padX, r.y - top, r.w + 2 * padX, r.h + top + bottom, tintC[1], tintC[2], tintC[3], a)
          end
        end
      end
      if line and Drawn(blk) then
        -- a wrapped row of a group: a short mark at its left, so its first cells are not taken for a new group
        for i, r in ipairs(blk.rects) do
          if i > 1 then
            local th = math.min(26, r.h)
            Mark(r.x - 4, r.y + (r.h - th) / 2, 2, th, sepC[1], sepC[2], sepC[3], 1)
          end
        end
      end
    end
    if line then
      for _, s in ipairs(lay.seps) do
        if not s.section.collapsed then
          local wd = s.gapW >= 10 and 2 or 1
          Mark(math.floor(s.x - wd / 2 + 0.5), s.y, wd, s.h, sepC[1], sepC[2], sepC[3], 1)
        end
      end
    end
  else
    local marks = ns.Opt("groupMarks", self.key)
    local rows = {}
    for _, b in ipairs(lay.blocks) do
      if not b.section.collapsed and b.label then
        local key = tostring(b.section) .. ":" .. b.y
        if not rows[key] then rows[key] = {}; rows[#rows + 1] = rows[key] end
        table.insert(rows[key], b)
      end
    end
    local pad = math.min(5, math.floor((q.gap - 4) / 2))
    for _, row in ipairs(rows) do
      local rh = 0
      for _, b in ipairs(row) do rh = math.max(rh, b.h) end
      for i, b in ipairs(row) do
        if marks == "tint" then
          -- a faint plate behind each group, with a fainter edge
          local x, y, w, h = b.x - pad, b.y - 2, b.w + 2 * pad, b.h + 4
          local r, gr, bl = plateC[1], plateC[2], plateC[3]
          Mark(x, y, w, 1, r, gr, bl, 0.07)
          Mark(x, y + h - 1, w, 1, r, gr, bl, 0.07)
          Mark(x, y + 1, 1, h - 2, r, gr, bl, 0.07)
          Mark(x + w - 1, y + 1, 1, h - 2, r, gr, bl, 0.07)
          Mark(x + 1, y + 1, w - 2, h - 2, r, gr, bl, 0.055)
        elseif marks == "line" and i < #row then
          Mark(b.x + b.w + q.gap / 2 - 0.5, b.y - 1, 1, rh + 2, vsepC[1], vsepC[2], vsepC[3], vsepC[4])
        end
      end
    end
  end

  -- group labels, name rows and tags
  local tags = {}
  -- the bank is open with the reserve and swap cells off: the tag of a group that holds something carries
  -- the exchange badge at its end (W:PaintSpare), so it needs room for it too
  local badged = {}
  if self:MoveHint() and not ns.Opt("reserve") and not lay.swap then
    for _, cell in ipairs(lay.cells) do
      if cell.state == "item" and not cell.pinned then badged[cell.group] = true end
    end
  end
  for _, blk in ipairs(lay.blocks) do
    if not blk.section.collapsed then
      if blk.label then
        -- «Shelves»: the name row's font steps down with its height
        local ratio = shelves and (q.nameH >= 16 and 1 or q.nameH >= 14 and 11 / 12 or 10 / 12) or 1
        PlaceLabel(blk, blk.label, blk.x, blk.y, blk.w, nil, blk.labelH, ratio)
      elseif shelves and not blk.section.labelled then
        -- How high a tag may rise: above the first row of a shelf into the gap (up to the line), above a
        -- later row up to the cells over it. Room (the rows opened for the key): it covers nothing.
        local sec = blk.section
        local cap
        if math.abs(blk.y - sec.bodyY) < 0.5 then
          cap = sec.cap + sec.extra
        else
          local above = -math.huge
          for _, c in ipairs(lay.cells) do
            if c.block.section == sec and c.y + g.cell <= blk.y + 0.5 then above = math.max(above, c.y + g.cell) end
          end
          cap = blk.y - above - 1
        end
        local rise = lay.room and math.min(q.tagH + 1, cap) or math.min(q.tagH, cap)
        local name = blk.part or G.GroupName(blk.group)
        local need = math.ceil(self:Measure(name)) + 8 + (badged[blk.group] and BADGE_W or 0)
        tags[#tags + 1] = { blk = blk, name = name, x = blk.x, top = blk.y - rise, need = need }
      end
    end
  end
  -- a tag is as wide as its name needs, up to the next tag of its height, never narrower than its group
  for _, t in ipairs(tags) do
    local limit = g.width - t.x
    for _, u in ipairs(tags) do
      if u ~= t and u.x > t.x and t.top < u.top + q.tagH and u.top < t.top + q.tagH then limit = math.min(limit, u.x - t.x - 2) end
    end
    local w = math.max(math.min(t.need, limit), math.min(t.need, math.max(t.blk.w, g.cell - 2)))
    PlaceLabel(t.blk, t.name, t.x, t.top, w, true, q.tagH, math.max(9, q.tagH - 2) / 12)
    -- a tag cut short by the next one gives the badge its room from the name
    if badged[t.blk.group] then self:GetLabel(nLabel).tagText:SetWidth(math.max(1, w - 6 - BADGE_W)) end
  end
  for _, cell in ipairs(lay.cells) do
    cell.holder, cell.plain = nil, nil
    if L.IsDrawn(cell) then Place(cell, content) end
  end

  -- «Shelves»: the lines between the shelves (the strip «Pinned» is a shelf too), where Logic\Layout.lua put them
  if shelves then
    for _, y in ipairs(lay.lines) do PlaceLine(y) end
  end
  -- «Empty» (Logic\Layout.lua, L.PlaceEmpties): in «Shelves» the counters need no name, and every free slot one
  -- by one is a shelf of its own, with the bag's icon in the rail. In «Sections» a row of its own has «Empty» at
  -- its left, as «Pinned» has, and the block among labelled groups has a label of its own above it.
  local free = self.freeIcon
  if shelves and lay.emptyShelf then
    free = free or self:MakeFreeIcon()
    local size = g.cell - 3
    free:SetSize(g.cell, g.cell)
    free:ClearAllPoints()
    free:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -lay.emptyShelf.y)
    Ring(free, size, ringOK)
    free.icon:SetSize(size * 0.7, size * 0.7)
    local h = lay.emptyShelf.rows * g.step - L.GAP
    free.rail:SetHeight(math.max(1, h - g.cell - 3))
    free.rail:SetShown(h > g.cell)
  end
  if free then free:SetShown(shelves and lay.emptyShelf ~= nil) end
  if lay.emptyLabel then PlaceLabel(nil, T.EMPTY, lay.emptyLabel.x, lay.emptyLabel.y, lay.emptyLabel.w) end
  if lay.emptyName and not self.emptyName then
    self.emptyName = St.Text(content, St.FONT_SMALL, St.LABEL_SMALL)
  end
  if self.emptyName then
    self.emptyName:SetText(T.EMPTY)
    local c = self:Ink(St.LABEL_SMALL)          -- a snapshot's labels are grey, as its frame
    self.emptyName:SetTextColor(c[1], c[2], c[3])
    self.emptyName:ClearAllPoints()
    if lay.emptyName then
      self.emptyName:SetPoint("TOPLEFT", content, "TOPLEFT", lay.emptyName.x, -(lay.emptyName.y + 12))
    end
    self.emptyName:SetShown(lay.emptyName ~= nil)
  end
  local into = lay.emptyIn == "pins" and self.pinsFrame or content
  for _, e in ipairs(lay.empties) do PlaceCell(e, into, e.x, e.y) end
  -- the «+» after a group that has no reserve cell, shown by W:PaintSpare: under the player's key when the
  -- reserve cells are off, and always while a click on it can move the group (the bank is open)
  self.spareKey = not ns.Opt("reserve")
  if not self.snapshot then        -- nothing can be put into a snapshot
    for _, s in ipairs(L.Spares(lay)) do PlaceCell(s, content, s.x, s.y) end
  end
  -- the colour each header's name was drawn in: W:PaintSpare turns it gold under the key and puts this back
  for _, h in ipairs(self.headers) do h.nameColor = { h.text:GetTextColor() } end
  if not self.emptyLine then
    self.emptyLine = content:CreateTexture(nil, "ARTWORK")
    local c = self:Ink(EMPTY_LINE)
    self.emptyLine:SetColorTexture(c[1], c[2], c[3], 1)
    self.emptyLine:SetHeight(1.5)
  end
  self.emptyLine:ClearAllPoints()
  self.emptyLine:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(lay.emptyLineY or 0))
  self.emptyLine:SetWidth(g.width)
  self.emptyLine:SetShown(lay.emptyLineY ~= nil)

  for i = nPool + 1, #self.pool do self.pool[i]:Hide() end
  for i = nCell + 1, #self.cells do self.cells[i]:Hide() end
  for i = nLabel + 1, #self.labels do self.labels[i].tag = nil; self.labels[i]:Hide() end
  for i = nHeader + 1, #self.headers do self.headers[i]:Hide() end
  for i = nLine + 1, #self.shelfLines do self.shelfLines[i]:Hide() end
  for i = nMark + 1, #self.marks do self.marks[i]:Hide() end

  content:SetSize(g.width, lay.height)
  self:Resize()
  self:Paint()
end

-- «Shelves»: the icon of the shelf of free slots (every free slot one by one): a bag in the ring of the
-- section icons, and the rail down a shelf of several rows.
function W:MakeFreeIcon()
  local b = CreateFrame("Button", nil, self.content)
  b.fill = b:CreateTexture(nil, "BACKGROUND", nil, 1)
  b.fill:SetPoint("CENTER")
  local fill = self:Ink(FREE_FILL)
  b.fill:SetColorTexture(fill[1], fill[2], fill[3], 1)
  b.ring = b:CreateTexture(nil, "BORDER")
  b.ring:SetPoint("CENTER")
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetPoint("CENTER")
  b.icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_03")
  for _, t in ipairs({ b.fill, b.icon }) do
    local mask = b:CreateMaskTexture()
    mask:SetAllPoints(t)
    mask:SetTexture(St.ROUND_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    t:AddMaskTexture(mask)
  end
  b.rail = b:CreateTexture(nil, "ARTWORK")
  local line = self:Ink(St.LINE)
  b.rail:SetColorTexture(line[1], line[2], line[3], 1)
  b.rail:SetWidth(2)
  b.rail:SetPoint("TOP", b, "BOTTOM", 0, -3)
  b:SetScript("OnEnter", function(icon)
    GameTooltip:SetOwner(icon, "ANCHOR_RIGHT")
    GameTooltip:SetText(T.FREE_SLOTS, 1, 0.82, 0)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  self:Draggable(b)
  self.freeIcon = b
  return b
end

-- Window size: everything fits, up to the screen; beyond that the groups scroll, with a thin thumb in the
-- right margin that says so.
function W:Resize()
  local f, lay = self.frame, self.lay
  local g = lay.g
  f:SetWidth(g.width + 2 * PAD)
  local y = TOP + TOOLBAR + 6
  local strip = lay.pinsOn and math.max(g.cell, lay.pinsHeight) or 0
  local bottom = lay.pinsOn and lay.pinsAt == "bottom"
  if lay.pinsOn and not bottom then
    self.pinsFrame:ClearAllPoints()
    self.pinsFrame:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + g.pinX, -y)
    y = y + strip + lay.pinGap
  end
  local below = FOOTER_H + 6
  if bottom then below = below + lay.pinGap + strip end
  local screen = (UIParent and UIParent:GetHeight() or 1000) / math.max(0.1, (f:GetScale() or 1))
  local maxContent = math.max(120, screen - 40 - y - below)
  local contentH = math.min(lay.height, maxContent)
  self.scroll:ClearAllPoints()
  self.scroll:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y)
  self.scroll:SetSize(g.width, contentH)
  local max = math.max(0, lay.height - contentH)
  if self.scroll:GetVerticalScroll() > max then self.scroll:SetVerticalScroll(max) end
  f:SetHeight(y + contentH + below)
  if bottom then
    self.pinsFrame:ClearAllPoints()
    self.pinsFrame:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + g.pinX, -(y + contentH + lay.pinGap))
  end
  self:PlaceThumb()
  self:PlaceButtons()
  -- a window put beside others (a snapshot) follows them, unless the player gave it a place
  if self.opts.place and not self.moving then self:RestorePosition() end
end

-- The scroll thumb: shown only while the groups do not fit; its place follows the scroll.
function W:PlaceThumb()
  local lay = self.lay
  if not lay then return end
  local t = self.thumb
  if not t then
    t = self.frame:CreateTexture(nil, "OVERLAY")
    local c = self:Ink(St.LINE)
    t:SetColorTexture(c[1] * 1.6, c[2] * 1.6, c[3] * 1.6, 0.9)
    t:SetWidth(3)
    self.thumb = t
  end
  local view = self.scroll:GetHeight() or 0
  local total = lay.height
  if total <= view + 0.5 or view <= 0 then t:Hide(); return end
  local h = math.max(16, view * view / total)
  local max = total - view
  local at = (max > 0 and self.scroll:GetVerticalScroll() / max or 0) * (view - h)
  t:SetHeight(h)
  t:ClearAllPoints()
  t:SetPoint("TOPLEFT", self.scroll, "TOPRIGHT", math.floor((PAD - 3) / 2), -at)
  t:Show()
end

-- Collapsed sections changed: every body moves as a whole, nothing is sorted again.
function W:Reflow()
  if not self.lay then return end
  L.Reflow(self.lay, self:Collapsed())
  self:Draw()
end

---------------------------------------------------------------- painting (also in combat)
function W:Matches(st, group)
  if self.query == "" then return true end
  if not st then return false end
  local hay = ns.Lower(table.concat({ st.name or "", st.typeName or "", st.subName or "", type(st.set) == "string" and st.set or "",
                                      group and G.GroupName(group) or "", group and G.SectionName(G.SectionOf(group)) or "" }, " "))
  return hay:find(self.query, 1, true) ~= nil
end

-- Does the cell's item lie in bags of this kind (a merged cell: any of its stacks)?
local function InBagKind(st, kind)
  if st.kinds then return st.kinds[kind] == true end
  return st.bagKind == kind
end

local function PaintOverlay(self, o, cell, st)
  local group = cell and cell.group or (st and st.group)
  local dim = self.query ~= "" and not self:Matches(st, group)
  if self.hoverKind and not (st and InBagKind(st, self.hoverKind)) then dim = true end
  o.dim:SetShown(dim and true or false)
end

-- The pointer over a free cell of «Empty» while the player's key is held: everything that does not lie in
-- the bags of that cell goes dim, so what lies in a herb bag (or what takes the slots of the ordinary
-- bags) is seen at once.
function W:SetHover(cell)
  local kind = cell and ns.ModDown() and cell.data and cell.data.kind == "empty" and cell.data.emptyKind or nil
  if kind == self.hoverKind then
    if kind then self.hoverCell = cell end
    return
  end
  self.hoverKind, self.hoverCell = kind, kind and cell or nil
  self:Paint()
end

function W:Paint()
  if not self.lay then return end
  local f = self.frame
  -- a new layout may have taken the cell from under the pointer without the pointer leaving it
  local hc = self.hoverCell
  if hc and not (ns.ModDown() and hc:IsVisible() and hc:IsMouseOver() and hc.data and hc.data.emptyKind == self.hoverKind) then
    self.hoverKind, self.hoverCell = nil, nil
  end
  local glow = self.opts.newItems and ns.Opt("newItems") and true or false
  -- a snapshot is not live: its icons are dimmed (St.ShadeIcon), with no cooldown (the slot is not the player's)
  local countSize = ns.Opt("countSize")
  -- item buttons: show what their slot holds now
  for _, h in ipairs(self.pool) do
    local cell = h.cell
    if cell and h:IsShown() then
      local bag, slot = h:GetID(), h.button:GetID()
      local st = self.byKey[bag .. ":" .. slot]
      local btn, o = h.button, h.overlay
      if st then
        ns.FillItemButton(btn, st.icon, st.count, st.q, st.link, st.locked, st.total)
        if self.snapshot then St.ShadeIcon(btn) end
        if btn.Cooldown and C_Container.GetContainerItemCooldown and not self.snapshot then
          local s, d, e = C_Container.GetContainerItemCooldown(bag, slot)
          if CooldownFrame_Set then CooldownFrame_Set(btn.Cooldown, s, d, e) end
        end
        if btn.IconQuestTexture then
          -- as the game's own bag: «!» on an item that starts a quest not taken yet, the gold border on the rest
          if st.start then
            btn.IconQuestTexture:SetTexture(TEXTURE_ITEM_QUEST_BANG or "Interface\\ContainerFrame\\UI-Icon-QuestBang")
            btn.IconQuestTexture:Show()
          elseif st.quest then
            btn.IconQuestTexture:SetTexture(TEXTURE_ITEM_QUEST_BORDER or "Interface\\ContainerFrame\\UI-Icon-QuestBorder")
            btn.IconQuestTexture:Show()
          else
            btn.IconQuestTexture:Hide()
          end
        end
        ns.NewItemGlow(btn, glow, st.q)
        o.ghost:Hide(); o.ghostText:Hide()
        PaintOverlay(self, o, cell, st)
      else
        -- The slot emptied (in combat it stays here until the fight ends). The grey icon with a number:
        -- what is left in the other stacks of a merged cell - they cannot be clicked here until the
        -- fight ends and the cell takes one of them.
        ns.FillItemButton(btn, nil)
        if btn.IconQuestTexture then btn.IconQuestTexture:Hide() end
        ns.NewItemGlow(btn, false)
        local left = cell.itemID and self.totals[cell.itemID] or 0
        local ghost = left > 0 and self:Merging()
        local icon = cell.stack and cell.stack.icon
        o.ghost:SetShown(ghost and icon ~= nil)
        o.ghostText:SetShown(ghost and true or false)
        if ghost then
          St.NumberFont(o.ghostText, countSize)
          o.ghostText:SetText(left)
        end
        if ghost and icon then o.ghost:SetTexture(icon) end
        PaintOverlay(self, o, cell, nil)
      end
    end
  end
  -- plain cells
  for _, c in ipairs(self.cells) do
    local d = c.data
    if d and c:IsShown() then self:PaintCell(c, d) end
  end
  self:PaintSpare()
  -- headers and folded labels: how many items they hold now, and whether the search finds any of them
  local searching = self.query ~= ""
  local nBlock, nSection, hitBlock, hitSection = {}, {}, {}, {}
  for _, cell in ipairs(self.lay.cells) do
    if cell.state == "item" then
      local sec = cell.block.section
      nBlock[cell.block] = (nBlock[cell.block] or 0) + 1
      nSection[sec] = (nSection[sec] or 0) + 1
      if searching and cell.stack and self:Matches(self.byKey[cell.stack.key], cell.group) then
        hitBlock[cell.block], hitSection[sec] = true, true
      end
    end
  end
  for _, h in ipairs(self.headers) do
    if h:IsShown() and h.sec then
      h.n = nSection[h.sec] or 0
      h.text:SetText(G.SectionName(h.sec.id) .. " (" .. h.n .. ")")
      h.count:SetText(h.n)
      h:SetAlpha((not searching or hitSection[h.sec]) and 1 or 0.35)
    end
  end
  for _, b in ipairs(self.labels) do
    local blk = b:IsShown() and b.block
    if blk and blk.folded then
      b.text:SetText(blk.label .. " (" .. (nBlock[blk] or 0) .. ")")
      if not (self.orderDrag and self.orderDrag.frame == b) then
        b:SetAlpha((not searching or hitBlock[blk]) and 1 or 0.35)
      end
    end
  end
  -- slot count (a snapshot: how old it is), footer
  if self.opts.status then
    f.slotCount:SetText(self.opts.status(self) or "")
  else
    local all = #self.stacks
    for _, e in ipairs(self.empties or {}) do all = all + e.free end
    f.slotCount:SetText(T.F("SLOTS", #self.stacks, all))
  end
  St.FitTitle(f)
  self:PaintFooter()
  self:PaintCatcher()
end

-- (a snapshot: the money that character had; the currencies are only the player's own)
function W:PaintFooter()
  local footer = self.footer
  footer.currencies:SetText(self.snapshot and "" or St.Currencies())
  local money = ns.Opt("footerMoney")
  footer.money:SetShown(money)
  if money then
    footer.money:SetText(St.Money(self.opts.money and self.opts.money(self) or (GetMoney and GetMoney() or 0)))
  end
  St.SetLock(footer.lock, ns.IsLocked(self.placeKey))
end

-- Where a dropped item moves to a group, shown while the player's key is held: the name on every group label
-- (and on the header of a section of one group) turns gold, and the «+» stands after a group that has no
-- reserve cell; in «Shelves» the name of every group shows as a tag. While the bank is open (W:MoveHint)
-- every group that holds something has its swap cell, with no key (lay.swap); with those cells off, the key
-- turns the «+» of such a group into the exchange button: a click on it moves the group to the other
-- window. Only plain frames are shown and hidden, so this runs in combat too.
function W:PaintSpare()
  local on = ns.ModDown()
  local hint = self:MoveHint() ~= nil
  -- The bank is open and the reserve cells are off: a «+» stands only where a group's row has room for it,
  -- so it would seem that the others cannot move. Then no «+» at all, and under the key every group that holds
  -- something shows the exchange badge on its name (a click on the name moves it) - unless it has its swap cell.
  local spares = (hint and not self.spareKey) or (on and self.spareKey and not hint)
  local badge = on and hint and self.spareKey and not self.lay.swap
  local full = {}
  if badge then
    for _, cell in ipairs(self.lay.cells) do
      if cell.state == "item" and not cell.pinned then full[cell.group] = true end
    end
  end
  for _, c in ipairs(self.cells) do
    local d = c.data
    if d and d.kind == "reserve" then
      if d.spare then c:SetShown(spares) end
      if c:IsShown() then self:PaintCell(c, d) end
    end
  end
  local gold = on and not self.snapshot      -- nothing can be dropped into a snapshot
  for _, b in ipairs(self.labels) do
    if b.tag then b:SetShown(on) end
    local c = gold and b.group and St.GOLD or self:Ink(St.LABEL_SMALL)
    b.text:SetTextColor(c[1], c[2], c[3])
    local show = badge and b.group ~= nil and full[b.group] == true and b:IsShown()
    if show then
      local fs = b.tag and b.tagText or b.text
      b.swap:ClearAllPoints()
      b.swap:SetPoint("LEFT", fs, "LEFT", math.min(fs:GetStringWidth() or 0, fs:GetWidth() or 0) + 2, 0)
    end
    b.swap:SetShown(show)
  end
  for _, h in ipairs(self.headers) do
    local c = gold and h.sec and h.sec.single and St.GOLD or h.nameColor
    h.text:SetTextColor(c[1], c[2], c[3])
    local show = badge and h:IsShown() and h.text:IsShown() and h.sec ~= nil and h.sec.single and full[h.sec.groups[1]] == true
    h.swap:SetShown(show or false)
  end
end

function W:PaintCell(c, d)
  local o = c.overlay
  c.bg:SetVertexColor(1, 1, 1)
  c.text:Hide(); c.plus:Hide(); c.plus:SetText("+"); c.swap:Hide(); c.swap:SetAlpha(1)
  c.shade:Hide()
  c:SetAlpha(1)
  o.ghost:Hide(); o.ghostText:Hide(); o.dim:Hide()
  if d.kind == "empty" then
    if not d.each then      -- one cell for all the free slots of its kind of bag: their number
      local free = d.free
      for _, e in ipairs(self.empties or {}) do if e.kind == d.emptyKind then free = e.free end end
      c.text:SetText(free); c.text:Show()
    end
    if d.btype and ns.Opt("bagTint") then    -- the same slot art, multiplied by the colour of the bag's type
      c.bg:SetVertexColor(St.BagColor(d.btype))
    end
    if self.query ~= "" then c:SetAlpha(0.45) end
  elseif d.kind == "addpin" then     -- «×» while an item pinned by hand is on the cursor (W:Unpinning)
    local unpin = self:Unpinning()
    c.plus:SetText(unpin and "×" or "+")
    c.plus:Show(); c.plus:SetAlpha(unpin and 0.9 or 0.45)
    c.shade:Show()
  elseif d.kind == "reserve" then
    if self:MovesGroup(d) then
      c.swap:Show()
    else
      c.plus:Show(); c.plus:SetAlpha(0.2)
    end
    c.shade:Show()
    if self.query ~= "" then c:SetAlpha(0.45) end
  elseif d.kind == "swap" then   -- faint once the group has nothing left to move
    c.swap:Show()
    c.swap:SetAlpha(self:GroupHasItems(d.group) and 1 or 0.35)
    c.shade:Show()
    if self.query ~= "" then c:SetAlpha(0.45) end
  else -- gap: the item left, the place waits for the next layout
    if self.query ~= "" then c:SetAlpha(0.45) end
  end
end
