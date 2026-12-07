-- WindowDraw: the frames of a window put where its layout says (Draw, only out of combat), and what
-- they show (Paint, at any time).
local _, ns = ...
local L, G, S, St, T = ns.Layout, ns.Groups, ns.Store, ns.Style, ns.L
local W = ns.Window
local PAD, TOP, TOOLBAR, FOOTER_H, BUTTON = W.PAD, W.TOP, W.TOOLBAR, W.FOOTER_H, ns.BUTTON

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
  local nPool, nCell, nLabel, nHeader = 0, 0, 0, 0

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
  local function PlaceLabel(blk, text, x, y, width)
    nLabel = nLabel + 1
    local b = self:GetLabel(nLabel)
    b.group, b.block = blk and blk.group or nil, blk
    b.text:SetText(text)
    b.arrow:SetShown(blk ~= nil and blk.folded)
    b:SetAlpha(1)
    b:SetWidth(width)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
    b:Show()
  end

  -- «Pinned»
  if self:PinsOn() then
    for _, cell in ipairs(lay.pins) do Place(cell, self.pinsFrame) end
    self.pinsFrame:SetSize(g.width - L.PIN_LABEL_W, math.max(g.cell, lay.pinsHeight))
    self.pinsFrame:Show()
  else
    self.pinsFrame:Hide()
  end

  -- sections, the labels of their groups, the cells
  for _, sec in ipairs(lay.sections) do
    nHeader = nHeader + 1
    local hdr = self:GetHeader(nHeader)
    hdr.sec = sec
    hdr:ClearAllPoints()
    if lay.compact then
      -- the start of the label line of the section's first group
      hdr:SetSize(sec.headW, L.LABEL_H)
      hdr:SetPoint("TOPLEFT", content, "TOPLEFT", sec.x, -sec.y)
    else
      hdr:SetSize(g.width, L.HEADER_H)
      hdr:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -sec.y)
    end
    hdr.line:SetShown(not lay.compact)
    hdr.arrow:SetRotation(sec.collapsed and 0 or -math.pi / 2)
    if self.opts.decorateHeader then self.opts.decorateHeader(self, hdr, sec) end
    hdr:Show()
  end
  for _, blk in ipairs(lay.blocks) do
    if not blk.section.collapsed and blk.label then
      local lx = blk.labelX or 0
      PlaceLabel(blk, blk.label, blk.x + lx, blk.y, blk.w - lx)
    end
  end
  for _, cell in ipairs(lay.cells) do
    cell.holder, cell.plain = nil, nil
    if L.IsDrawn(cell) then Place(cell, content) end
  end

  -- «Empty»
  PlaceLabel(nil, T.EMPTY, lay.emptyX, lay.emptyY, 120)
  for _, e in ipairs(lay.empties) do PlaceCell(e, content, e.x, e.y) end
  if not self.emptyLine then
    self.emptyLine = content:CreateTexture(nil, "ARTWORK")
    self.emptyLine:SetColorTexture(0.23, 0.18, 0.11, 1)
    self.emptyLine:SetHeight(1.5)
  end
  self.emptyLine:ClearAllPoints()
  self.emptyLine:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(lay.emptyY - 8))
  self.emptyLine:SetWidth(g.width)
  self.emptyLine:SetShown(not lay.compact)

  for i = nPool + 1, #self.pool do self.pool[i]:Hide() end
  for i = nCell + 1, #self.cells do self.cells[i]:Hide() end
  for i = nLabel + 1, #self.labels do self.labels[i]:Hide() end
  for i = nHeader + 1, #self.headers do self.headers[i]:Hide() end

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

local function PaintOverlay(self, o, cell, st, itemID)
  local norms = ns.cdb.norms
  local n = self:NormsOn() and itemID and S.NormOf(norms, itemID)
  local frac, low = S.NormBar(itemID and self.totals[itemID] or 0, n)
  if frac then
    o.barBg:Show(); o.bar:Show()
    o.bar:SetWidth(math.max(0.01, ((self.lay and self.lay.g.cell or BUTTON) - 8) * frac))
    if low then o.bar:SetColorTexture(0.88, 0.2, 0.11, 1) else o.bar:SetColorTexture(0.27, 0.72, 0.23, 1) end
  else
    o.barBg:Hide(); o.bar:Hide()
  end
  local group = cell and cell.group or (st and st.group)
  local dim = self.query ~= "" and not self:Matches(st or (cell and cell.ghost), group)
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
        PaintOverlay(self, o, cell, st, st.itemID)
      else
        -- The slot emptied (in combat it stays here until the fight ends). The grey icon with a number:
        -- «0» of an item with a stock level, or what is left in the other stacks of a merged cell - they
        -- cannot be clicked here until the fight ends and the cell takes one of them.
        ns.FillItemButton(btn, nil)
        if btn.IconQuestTexture then btn.IconQuestTexture:Hide() end
        ns.NewItemGlow(btn, false)
        local left = cell.itemID and self.totals[cell.itemID] or 0
        local ghost = (left > 0 and self:Merging())
                      or (left == 0 and self:NormsOn() and cell.itemID and S.NormOf(ns.cdb.norms, cell.itemID) ~= nil)
        local icon = cell.stack and cell.stack.icon
        o.ghost:SetShown(ghost and icon ~= nil)
        o.ghostText:SetShown(ghost and true or false)
        if ghost then
          St.NumberFont(o.ghostText, countSize)
          o.ghostText:SetText(left)
        end
        if ghost and icon then o.ghost:SetTexture(icon) end
        PaintOverlay(self, o, cell, nil, ghost and cell.itemID or nil)
      end
    end
  end
  -- plain cells
  for _, c in ipairs(self.cells) do
    local d = c.data
    if d and c:IsShown() then self:PaintCell(c, d) end
  end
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
      h.text:SetText(G.SectionName(h.sec.id) .. " (" .. (nSection[h.sec] or 0) .. ")")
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
end

function W:PaintFooter()
  local footer = self.footer
  footer.currencies:SetText(St.Currencies())
  local money = ns.Opt("footerMoney")
  footer.money:SetShown(money)
  if money then footer.money:SetText(St.Money(GetMoney and GetMoney() or 0)) end
  St.SetLock(footer.lock, ns.IsLocked(self.key))
end

function W:PaintCell(c, d)
  local o = c.overlay
  c.bg:SetVertexColor(1, 1, 1)
  c.icon:Hide(); c.text:Hide(); c.plus:Hide()
  c.icon:SetDesaturated(false)
  c.icon:SetAlpha(1)
  c.shade:Hide()
  c:SetAlpha(1)
  o.ghost:Hide(); o.ghostText:Hide(); o.barBg:Hide(); o.bar:Hide(); o.dim:Hide()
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
  elseif d.state == "ghost" then
    local norm = ns.cdb.norms[d.itemID]
    local icon = (d.ghost and d.ghost.icon) or (norm and norm.icon)
    if icon then c.icon:SetTexture(icon); c.icon:Show(); c.icon:SetDesaturated(true); c.icon:SetAlpha(0.42) end
    c.text:SetText("0"); c.text:Show()
    PaintOverlay(self, o, d, nil, d.itemID)
  elseif d.kind == "reserve" then
    c.plus:Show(); c.plus:SetAlpha(0.2)
    c.shade:Show()
    if self.query ~= "" then c:SetAlpha(0.45) end
  else -- gap: the item left, the place waits for the next layout
    if self.query ~= "" then c:SetAlpha(0.45) end
  end
end
