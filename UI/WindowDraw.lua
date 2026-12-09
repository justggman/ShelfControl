-- WindowDraw: the frames of a window put where its layout says (Draw, only out of combat), and what
-- they show (Paint, at any time).
local _, ns = ...
local L, G, St, T = ns.Layout, ns.Groups, ns.Style, ns.L
local W = ns.Window
local PAD, TOP, TOOLBAR, FOOTER_H = W.PAD, W.TOP, W.TOOLBAR, W.FOOTER_H

-- «Shelves»: the game's own bag icons stand for the built-in sections. A section the player made, or one
-- whose art this client lacks, shows the first letters of its name instead.
local SHELF_ICONS = {
  consumables = "bags-icon-consumables", quest = "bags-icon-questitem", crafting = "bags-icon-profession-goods",
  class = "bags-icon-reagents", sell = "bags-icon-junk", other = "bags-icon-multiple",
}
-- The strip «Pinned» is a shelf there too: a pin of the game's art, the first one this client has, in a ring
-- of the game's art that looks like the one drawn into those bag icons.
local PIN_ICONS = { "friendslist-recentallies-pin-yellow", "friends-icon-pinned" }
local PIN_RING = "UI-HUD-UnitFrame-TotemFrame"

---------------------------------------------------------------- drawing (out of combat)
function W:Draw()
  local lay = self.lay
  local g = lay.g
  local content = self.content
  local countSize = ns.Opt("countSize")
  -- Frames are reused in the same order, so an unchanged layout puts every button back where it was;
  -- only the ones left over are hidden at the end (hiding a button under the cursor would break a drag).
  for _, h in ipairs(self.pool) do h.cell = nil end
  for _, c in ipairs(self.cells) do c.data = nil end
  local nPool, nCell, nLabel, nHeader, nLine = 0, 0, 0, 0, 0
  local shelves = lay.shelves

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
  -- tag: «Shelves» have no labels, so the name of a group is a tag over its first cells, there only while
  -- the player's key is held (W:PaintSpare)
  local function PlaceLabel(blk, text, x, y, width, tag)
    nLabel = nLabel + 1
    local b = self:GetLabel(nLabel)
    b.group, b.block, b.tag = blk and blk.group or nil, blk, tag
    b.text:SetText(tag and "" or text)
    b.tagText:SetText(tag and text or "")
    b.tagText:SetWidth(math.max(1, width - 6))
    b.back:SetShown(tag == true)
    b.arrow:SetShown(blk ~= nil and blk.folded)
    b:SetAlpha(1)
    b:SetWidth(width)
    -- a tag lies over the item buttons (PlaceHolder: the overlay of a button is 8 levels up)
    b:SetFrameLevel(content:GetFrameLevel() + (tag and 10 or 1))
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
    b:SetShown(not tag or ns.ModDown())
  end
  -- «Shelves»: a thin line in the middle of the gap above a shelf
  local function PlaceLine(y)
    nLine = nLine + 1
    local t = self.shelfLines[nLine]
    if not t then
      t = content:CreateTexture(nil, "ARTWORK")
      t:SetColorTexture(St.LINE[1], St.LINE[2], St.LINE[3], 0.55)
      t:SetHeight(1)
      self.shelfLines[nLine] = t
    end
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(y - (L.SHELF_GAP + 1) / 2))
    t:SetWidth(g.width)
    t:Show()
  end

  -- «Pinned»
  if self:PinsOn() then
    for _, cell in ipairs(lay.pins) do Place(cell, self.pinsFrame) end
    self.pinsFrame:ClearAllPoints()
    self.pinsFrame:SetPoint("TOPLEFT", self.frame, "TOPLEFT", PAD + g.pinX, -(TOP + TOOLBAR + 6))
    self.pinsFrame:SetSize(g.width - g.pinX, math.max(g.cell, lay.pinsHeight))
    self.pinsFrame:Show()
    self.pinLabel:SetShown(not shelves)
    self.pinIcon:SetShown(shelves)
    if shelves then
      local icon, atlas = self.pinIcon, nil
      for _, name in ipairs(PIN_ICONS) do
        if not atlas and St.HasAtlas(name) then atlas = name end
      end
      -- the ring's art has no margin and a bag icon's has one: these shares of an icon's size make the circles equal
      local size, ring = g.cell - 3, atlas ~= nil and St.HasAtlas(PIN_RING)
      local pin = ring and size * 0.55 or g.cell - 9
      icon:SetSize(g.cell, g.cell)
      if atlas then icon.icon:SetAtlas(atlas) end
      if ring then icon.ring:SetAtlas(PIN_RING) end
      icon.ring:SetSize(size * 0.88, size * 0.88)
      icon.fill:SetSize(size * 0.7, size * 0.7)
      icon.icon:SetSize(pin, pin)
      icon.ring:SetShown(ring); icon.fill:SetShown(ring)
      icon.icon:SetShown(atlas ~= nil)
      icon.letters:SetText(atlas and "" or ns.Letters(T.PINNED, 2))
    end
  else
    self.pinsFrame:Hide()
  end

  -- sections, the labels of their groups, the cells
  for _, sec in ipairs(lay.sections) do
    nHeader = nHeader + 1
    local hdr = self:GetHeader(nHeader)
    hdr.sec = sec
    hdr:ClearAllPoints()
    local art = false
    if shelves then
      -- the icon of the section: at the left of its shelf, or in the bottom row while it is collapsed
      hdr:SetSize(g.cell, g.cell)
      hdr:SetPoint("TOPLEFT", content, "TOPLEFT", sec.x, -sec.y)
      local atlas = SHELF_ICONS[sec.id]
      art = atlas ~= nil and St.HasAtlas(atlas)
      if art then hdr.icon:SetAtlas(atlas) end
      hdr.icon:SetSize(g.cell - 3, g.cell - 3)
      hdr.letters:SetText(art and "" or ns.Letters(G.SectionName(sec.id), 2))
      St.NumberFont(hdr.count, countSize)
      hdr.rail:SetHeight(math.max(1, sec.bodyH - g.cell - 3))
      if (lay.stays or not sec.collapsed) and sec.y > 0 then PlaceLine(sec.y) end
    else
      hdr:SetSize(g.width, L.HEADER_H)
      hdr:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -sec.y)
      hdr.arrow:SetRotation(sec.collapsed and 0 or -math.pi / 2)
    end
    hdr.text:SetShown(not shelves); hdr.line:SetShown(not shelves); hdr.arrow:SetShown(not shelves)
    hdr.icon:SetShown(art)
    hdr.letters:SetShown(shelves and not art)
    hdr.count:SetShown(shelves and sec.collapsed)
    hdr.rail:SetShown(shelves and not sec.collapsed and sec.bodyH > g.cell)
    hdr:Show()
  end
  for i, blk in ipairs(lay.blocks) do
    if not blk.section.collapsed then
      if blk.label then
        PlaceLabel(blk, blk.label, blk.x, blk.y, blk.w)
      elseif shelves then
        -- a name longer than its group runs on over the gap, up to the next group of the row or the edge
        local name, nxt = G.GroupName(blk.group), lay.blocks[i + 1]
        local room = (nxt and nxt.section == blk.section and nxt.y == blk.y and nxt.x or g.width + 2) - blk.x - 2
        PlaceLabel(blk, name, blk.x, math.max(0, blk.y - 6), math.min(self:Measure(name) + 8, math.max(room, g.cell - 2)), true)
      end
    end
  end
  for _, cell in ipairs(lay.cells) do
    cell.holder, cell.plain = nil, nil
    if L.IsDrawn(cell) then Place(cell, content) end
  end

  -- «Empty»: in «Shelves» the counters need no name, they end the bottom row
  if shelves then
    if lay.emptyY > 0 then PlaceLine(lay.emptyY) end
  else
    PlaceLabel(nil, T.EMPTY, lay.emptyX, lay.emptyY, 120)
  end
  for _, e in ipairs(lay.empties) do PlaceCell(e, content, e.x, e.y) end
  -- the «+» after a group that has no reserve cell, shown by W:PaintSpare: under the player's key when the
  -- reserve cells are off, and always while a click on it can move the group (the bank is open)
  self.spareKey = not ns.Opt("reserve")
  for _, s in ipairs(L.Spares(lay)) do PlaceCell(s, content, s.x, s.y) end
  -- the colour each header's name was drawn in: W:PaintSpare turns it gold under the key and puts this back
  for _, h in ipairs(self.headers) do h.nameColor = { h.text:GetTextColor() } end
  if not self.emptyLine then
    self.emptyLine = content:CreateTexture(nil, "ARTWORK")
    self.emptyLine:SetColorTexture(0.23, 0.18, 0.11, 1)
    self.emptyLine:SetHeight(1.5)
  end
  self.emptyLine:ClearAllPoints()
  self.emptyLine:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(lay.emptyY - 8))
  self.emptyLine:SetWidth(g.width)
  self.emptyLine:SetShown(not shelves)

  for i = nPool + 1, #self.pool do self.pool[i]:Hide() end
  for i = nCell + 1, #self.cells do self.cells[i]:Hide() end
  for i = nLabel + 1, #self.labels do self.labels[i].tag = nil; self.labels[i]:Hide() end
  for i = nHeader + 1, #self.headers do self.headers[i]:Hide() end
  for i = nLine + 1, #self.shelfLines do self.shelfLines[i]:Hide() end

  content:SetSize(g.width, lay.height)
  self:Resize()
  self:Paint()
end

-- Window size: everything fits, up to the screen; beyond that the groups scroll.
function W:Resize()
  local f, lay = self.frame, self.lay
  local g = lay.g
  f:SetWidth(g.width + 2 * PAD)
  local y = TOP + TOOLBAR + 6
  if self:PinsOn() then y = y + math.max(g.cell, lay.pinsHeight) + 8 end
  local below = FOOTER_H + 6
  local screen = (UIParent and UIParent:GetHeight() or 1000) / math.max(0.1, (f:GetScale() or 1))
  local maxContent = math.max(120, screen - 40 - y - below)
  local contentH = math.min(lay.height, maxContent)
  self.scroll:ClearAllPoints()
  self.scroll:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y)
  self.scroll:SetSize(g.width, contentH)
  local max = math.max(0, lay.height - contentH)
  if self.scroll:GetVerticalScroll() > max then self.scroll:SetVerticalScroll(max) end
  f:SetHeight(y + contentH + below)
  self:PlaceButtons()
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
  local hay = ns.Lower(table.concat({ st.name or "", st.typeName or "", st.subName or "",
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
  -- the settings mode, a rule just changed: the other items fade almost to the background (the mock-up's
  -- opacity 0.22), so the group stands out
  local flash = self.flashGroup and group ~= self.flashGroup
  o.dim:SetColorTexture(0, 0, 0, flash and 0.8 or 0.72)
  o.dim:SetShown((dim or flash) and true or false)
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
        if btn.Cooldown and C_Container.GetContainerItemCooldown then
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
  local nGroup, nSection, hitGroup, hitSection = {}, {}, {}, {}
  for _, cell in ipairs(self.lay.cells) do
    if cell.state == "item" then
      local sec = cell.block.section
      nGroup[cell.group] = (nGroup[cell.group] or 0) + 1
      nSection[sec] = (nSection[sec] or 0) + 1
      if searching and cell.stack and self:Matches(self.byKey[cell.stack.key], cell.group) then
        hitGroup[cell.group], hitSection[sec] = true, true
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
      b.text:SetText(blk.label .. " (" .. (nGroup[blk.group] or 0) .. ")")
      if not (self.orderDrag and self.orderDrag.frame == b) then
        b:SetAlpha((not searching or hitGroup[blk.group]) and 1 or 0.35)
      end
    end
  end
  -- slot count, footer
  local all = #self.stacks
  for _, e in ipairs(self.empties or {}) do all = all + e.free end
  f.slotCount:SetText(T.F("SLOTS", #self.stacks, all))
  self:PaintFooter()
  self:PaintCatcher()
end

function W:PaintFooter()
  local footer = self.footer
  footer.currencies:SetText(St.Currencies())
  local money = ns.Opt("footerMoney")
  footer.money:SetShown(money)
  if money then footer.money:SetText(St.Money(GetMoney and GetMoney() or 0)) end
  St.SetLock(footer.lock, ns.IsLocked(self.key))
end

-- Where a dropped item moves to a group, shown while the player's key is held: the name on every group label
-- (and on the header of a section of one group) turns gold, and the «+» stands after a group that has no
-- reserve cell; in «Shelves» the name of every group shows as a tag. While the bank is open (W:MoveHint)
-- every «+» there is room for stands without the key, whatever the setting, and the key turns the «+» of
-- a group that holds something into the exchange button: a click on it moves the group to the other window. Only
-- plain frames are shown and hidden, so this runs in combat too.
function W:PaintSpare()
  local on = ns.ModDown()
  local spares = self:MoveHint() ~= nil or (on and self.spareKey)
  for _, c in ipairs(self.cells) do
    local d = c.data
    if d and d.kind == "reserve" then
      if d.spare then c:SetShown(spares) end
      if c:IsShown() then self:PaintCell(c, d) end
    end
  end
  for _, b in ipairs(self.labels) do
    if b.tag then b:SetShown(on) end
    local c = on and b.group and St.GOLD or St.LABEL_SMALL
    b.text:SetTextColor(c[1], c[2], c[3])
  end
  for _, h in ipairs(self.headers) do
    local c = on and h.sec and h.sec.single and St.GOLD or h.nameColor
    h.text:SetTextColor(c[1], c[2], c[3])
  end
end

function W:PaintCell(c, d)
  local o = c.overlay
  c.bg:SetVertexColor(1, 1, 1)
  c.text:Hide(); c.plus:Hide(); c.swap:Hide()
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
  elseif d.kind == "addpin" then
    c.plus:Show(); c.plus:SetAlpha(0.45)
    c.shade:Show()
  elseif d.kind == "reserve" then
    if self:MovesGroup(d) then
      c.swap:Show()
    else
      c.plus:Show(); c.plus:SetAlpha(0.2)
    end
    c.shade:Show()
    if self.query ~= "" then c:SetAlpha(0.45) end
  else -- gap: the item left, the place waits for the next layout
    if self.query ~= "" then c:SetAlpha(0.45) end
  end
end
