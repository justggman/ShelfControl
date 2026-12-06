-- WindowInput: what the player does in a window - tooltips, clicks, dropping an item on a group, the
-- strip or a free slot, folding, the order of groups by dragging, the menu of an item, the stock level box.
local _, ns = ...
local G, S, St, T = ns.Groups, ns.Store, ns.Style, ns.L
local W = ns.Window

---------------------------------------------------------------- tooltips
-- A window says nothing of its own under the pointer until the player holds his key (ns.ModDown): then
-- an item's tooltip gets the add-on's lines, a group label tells what the group holds, and
-- a free cell of «Empty» names its bags. The cell of an item that ran out shows that item's own tooltip,
-- as any item does.

-- Lines of ours under the game's own tooltip of an item. The game builds that tooltip anew several times
-- a second while the pointer stays (UI\Window.lua hooks both), so the lines come and go with the key.
function W:ExtendTooltip(holder)
  if not ns.ModDown() or not holder or not holder.cell or not GameTooltip:IsOwned(holder.button) then return end
  local st = self.byKey[holder:GetID() .. ":" .. holder.button:GetID()]
  if not st then return end
  local n = self:NormsOn() and S.NormOf(ns.cdb.norms, st.itemID)
  if not st.merged and not n then return end
  if st.merged then GameTooltip:AddLine(T.F("STACKS", st.merged), 1, 1, 1) end
  if n then
    local total = self.totals[st.itemID] or 0
    if total < n then GameTooltip:AddLine(T.F("STOCK", total, n), 1, 0.3, 0.2)
    else GameTooltip:AddLine(T.F("STOCK", total, n), 0.37, 0.83, 0.29) end
  end
  GameTooltip:Show()
end

function W:CellTooltip(c)
  local d = c.data
  if GameTooltip:IsOwned(c) then GameTooltip:Hide() end
  if not d then return end
  if d.state == "ghost" then
    local norm = ns.cdb.norms[d.itemID] or {}
    GameTooltip:SetOwner(c, "ANCHOR_RIGHT")
    if GameTooltip.SetItemByID then
      GameTooltip:SetItemByID(d.itemID)
    else
      GameTooltip:SetText(norm.name or (d.ghost and d.ghost.name) or "?", 0.62, 0.62, 0.62)
    end
    if ns.ModDown() and norm.n then GameTooltip:AddLine(T.F("STOCK", 0, norm.n), 1, 0.3, 0.2) end
    GameTooltip:Show()
  elseif d.kind == "empty" and ns.ModDown() then
    local free = d.free
    for _, e in ipairs(self.empties or {}) do if e.kind == d.emptyKind then free = e.free end end
    GameTooltip:SetOwner(c, "ANCHOR_RIGHT")
    GameTooltip:SetText(d.special and (d.name or T.FREE_SPECIAL) or T.FREE_NORMAL, 1, 0.82, 0)
    GameTooltip:AddLine(T.F("FREE_N", free), 1, 1, 1)
    GameTooltip:Show()
  end
end

-- «Slots: 3, items: 45» of a group: the bag slots its items take and how many they are.
function W:GroupStats(group)
  local n, pcs = 0, 0
  for _, cell in ipairs(self.lay and self.lay.cells or {}) do
    local st = cell.group == group and cell.state == "item" and cell.stack and self.byKey[cell.stack.key]
    if st then
      n = n + (st.merged or 1)
      pcs = pcs + (st.total or st.count or 0)
    end
  end
  return T.F("GROUP_STATS", n, pcs)
end

-- A group under the pointer while the key is held: what it holds, and what a click does now.
local function GroupTooltip(self, owner, group)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:SetText(G.GroupName(group), 1, 0.82, 0)
  GameTooltip:AddLine(self:GroupStats(group), 1, 1, 1)
  local hint = self.opts.labelHint and self.opts.labelHint(self)
  if hint then GameTooltip:AddLine(hint, 0.62, 0.62, 0.62, true) end
  GameTooltip:Show()
end

function W:LabelTooltip(lbl)
  if GameTooltip:IsOwned(lbl) then GameTooltip:Hide() end
  if not lbl.group or not ns.ModDown() then return end
  GroupTooltip(self, lbl, lbl.group)
end

-- What is under the pointer (UI\Window.lua keeps it in self.over), told again when the key goes down or up.
function W:ModChanged()
  local o = self.over
  if not o then return end
  if not (o.frame:IsVisible() and o.frame:IsMouseOver()) then self.over = nil; return end
  if o.kind == "item" then
    local b = o.frame.button
    if GameTooltip:IsOwned(b) and b.UpdateTooltip then b:UpdateTooltip() end
  elseif o.kind == "cell" then
    self:CellTooltip(o.frame)
    self:SetHover(o.frame)
  elseif o.kind == "label" then
    self:LabelTooltip(o.frame)
  end
end

ns.On("MODIFIER_STATE_CHANGED", function()
  for _, w in ipairs(ns.windows or {}) do
    if w:IsShown() then w:ModChanged() end
  end
end)

---------------------------------------------------------------- clicks and drops
function W:CursorItem()
  if not GetCursorInfo then return nil end
  local kind, id, link = GetCursorInfo()
  if kind == "item" and id then return id, link end
end

-- The names of an item type by its key (G.TypeKey): of its class, of the type itself, and whether the
-- type is the whole class or has its name («Quest»). The game's tables leave a few type names in English
-- («Explosives» among the trade goods): the same type of another class lends its name then.
function ns.TypeNames(key)
  local lang = ns.language
  for _, cls in ipairs(ns.ITEM_TYPES or {}) do
    for _, sub in ipairs(cls.subs) do
      if G.TypeKey(cls.id, sub.id) == key then
        local class, name = cls[lang] or cls.enUS, sub[lang] or sub.enUS
        if sub.enUS == cls.enUS then return class, class, true end
        if name == sub.enUS and lang ~= "enUS" then
          for _, other in ipairs(ns.ITEM_TYPES) do
            for _, s in ipairs(other.subs) do
              if s.enUS == sub.enUS and s[lang] and s[lang] ~= s.enUS then name = s[lang] end
            end
          end
        end
        return class, name, #cls.subs == 1
      end
    end
  end
  return key, key, true
end

-- «Consumable: Bandages»; the class alone when the type is all of it.
function ns.TypeName(key)
  local class, name, alone = ns.TypeNames(key)
  return alone and class or class .. ": " .. name
end

function ns.ItemName(id, link)
  if link then return link end
  local name = C_Item.GetItemInfo(id)
  return name or ("#" .. id)
end

-- An item dropped on a group label moves to that group for good, and the item itself goes back to its
-- slot. The window asks what moves: this item alone (the move is kept for its itemID, ns.db.rules) or
-- everything like it - the condition or the item type that gives the item its group (G.Reason).
-- Dropped on the group it would be in anyway, the item only loses its own move, without a question.
-- (the button texts are set at each showing: when this file loads, the player's language is not applied yet)
StaticPopupDialogs.SHELFCONTROL_MOVE = {
  text = "%s",
  OnAccept = function(_, d)
    G.SetRule(ns.db.rules, d.item, d.group, d.home)
    ns.RelayoutAll()
  end,
  OnAlt = function(_, d)
    ns.Safe("move", function()
      ns.db.rules[d.item] = nil
      if d.kind == "cond" then ns.SetConditionGroup(d.id, d.group) else ns.SetTypeGroup(d.id, d.group) end
    end)
  end,
  timeout = 0, whileDead = true, hideOnEscape = true,
}

function W:DropOnGroup(group)
  local id = self:CursorItem()
  if not id or not group then return false end
  ClearCursor()
  if self:PinsOn() then S.Unpin(self:Pins(), id) end
  local it = self:RuleItemOf(id)
  local base = G.BaseGroup(it)
  local home = G.GroupOf(nil, it, base)
  if group == home then
    ns.SetItemGroup(id, nil)
    return true
  end
  local kind, reason = G.Reason(it)
  local what = kind == "cond" and T["cond." .. reason] or T.F("MOVE_TYPE", ns.TypeName(reason))
  local dialog = StaticPopupDialogs.SHELFCONTROL_MOVE
  dialog.button1, dialog.button2, dialog.button3 = T.MOVE_ONE, T.CANCEL, T.MOVE_ALL
  StaticPopup_Show("SHELFCONTROL_MOVE", T.F("MOVE_ASK", ns.ItemName(id), G.GroupName(group), what), nil,
                   { item = id, group = group, home = home, kind = kind, id = reason })
  return true
end

function W:DropOnPins()
  local id = self:CursorItem()
  if not id or not self:PinsOn() then return false end
  ClearCursor()
  S.Pin(self:Pins(), id)
  self:Relayout()
  return true
end

function W:DropOnContent()
  local id = self:CursorItem()
  if not id or not self:IsPinned(id) then return false end
  ClearCursor()
  S.Unpin(self:Pins(), id)
  self:Relayout()
  return true
end

-- An item dropped on a free cell of «Empty» is put into a free slot of that kind of bag: this is how
-- an item is carried between the bags and the bank by hand. The game itself refuses what the bag does
-- not take.
function W:DropOnEmpty(d)
  if not self:CursorItem() then return false end
  for _, slot in ipairs(self.freeSlots or {}) do
    if slot.kind == d.emptyKind then
      C_Container.PickupContainerItem(slot.bag, slot.slot)
      return true
    end
  end
  return false
end

function W:DropOnCell(c)
  local d = c.data
  if not d then return end
  if d.kind == "addpin" or d.pinned then return self:DropOnPins() end
  if d.kind == "empty" then return self:DropOnEmpty(d) end
  local id = self:CursorItem()
  if d.group and id then
    if self:IsPinned(id) then return self:DropOnContent() end
    return self:DropOnGroup(d.group)
  end
end

-- A click on a group label: with an item on the cursor it is a drop, with the player's key held it is the
-- window's own action (move the group to the bank), else the group folds to its label or unfolds.
function W:LabelClick(group, mouse)
  if not group then return end
  if self:CursorItem() then return self:DropOnGroup(group) end
  if ns.ModDown() then
    if self.opts.onLabelClick then self.opts.onLabelClick(self, group, mouse) end
    return
  end
  if InCombatLockdown() then ns.Fail(T.ST_COMBAT_COLLAPSE); return end
  ns.SetFolded(self.key, group, not self:Folded()[group])
end

function W:HeaderClick(hdr, mouse)
  local sec = hdr.sec
  if not sec then return end
  if self:CursorItem() then
    if sec.single then self:DropOnGroup(sec.groups[1]) end
    return
  end
  if sec.single and ns.ModDown() and self.opts.onLabelClick then
    return self.opts.onLabelClick(self, sec.groups[1], mouse)
  end
  if InCombatLockdown() then ns.Fail(T.ST_COMBAT_COLLAPSE); return end
  ns.SetCollapsed(self.key, sec.id, not self:Collapsed()[sec.id])
end

---------------------------------------------------------------- order by dragging
-- A section header or a group label dragged onto another one takes its place. Groups move only within
-- their section. The order is saved in the settings (the settings page orders the same lists).
function W:StartOrderDrag(kind, frame)
  if self:CursorItem() or InCombatLockdown() then return end
  local id = kind == "section" and frame.sec and frame.sec.id or frame.group
  if not id then return end
  self.orderDrag = { kind = kind, id = id, frame = frame }
  frame:SetAlpha(0.45)
end

function W:StopOrderDrag()
  local d = self.orderDrag
  self.orderDrag = nil
  if not d then return end
  d.frame:SetAlpha(1)
  local list = d.kind == "section" and self.headers or self.labels
  local target
  for _, f in ipairs(list) do
    if f:IsShown() and f ~= d.frame and f:IsMouseOver() then target = f; break end
  end
  if not target then return end
  local to = d.kind == "section" and target.sec and target.sec.id or target.group
  if not to then return end
  if d.kind == "group" and G.SectionOf(to) ~= G.SectionOf(d.id) then return end
  ns.MoveInOrder(d.kind, d.id, to)
end

---------------------------------------------------------------- menu of an item
-- The player's key + right click on an item: the group this item is kept in, and its stock level. A group
-- picked here is the move of this one item, as «Only this one» after a drop; the group it is in now is
-- marked, and an item the player moved has a row that takes it back.
function W:ItemMenu(cell, anchor)
  if not cell or not cell.itemID then return end
  local id = cell.itemID
  local function Groups()
    local it = self:RuleItemOf(id)
    local base = G.BaseGroup(it)
    return G.GroupOf(nil, it, base), G.GroupOf(ns.db.rules, it, base)
  end
  ns.SettingsKit.OpenMenu(anchor, { width = 230, max = 16, search = true,
    rows = function()
      local home, now = Groups()
      local rows = {}
      if self:NormsOn() then table.insert(rows, { key = "norm", text = T.OPT_NORMS }) end
      if now ~= home then table.insert(rows, { key = home, text = T.F("ITEM_BACK", G.GroupName(home)) }) end
      table.insert(rows, { header = true, text = T.ITEM_TO_GROUP })
      for _, row in ipairs(ns.GroupRows(now ~= home and home or nil)) do
        row.picked = row.key == now
        table.insert(rows, row)
      end
      return rows
    end,
    onPick = function(row)
      if row.key == "norm" then return self:EditNorm(cell, anchor) end
      local home = Groups()
      if self:PinsOn() then S.Unpin(self:Pins(), id) end
      G.SetRule(ns.db.rules, id, row.key, home)
      ns.RelayoutAll()
    end })
end

---------------------------------------------------------------- stock level
function W:EditNorm(cell, anchor)
  if not self:NormsOn() or not cell or not cell.itemID then return end
  local id = cell.itemID
  local st = cell.stack and (self.byKey[cell.stack.key] or cell.stack)
  local ed = ns.NormEditor()
  ed:Open(anchor or self.frame, id, S.NormOf(ns.cdb.norms, id), function(value)
    local info = {}
    if st then
      info = { icon = st.icon, name = st.name, q = st.q, group = st.baseGroup, ilvl = st.ilvl, cls = st.cls, sub = st.sub }
    end
    S.SetNorm(ns.cdb.norms, id, value, info)
    ns.RelayoutAll()
  end)
end

-- One small input box for the stock level, shared by the windows.
function ns.NormEditor()
  if ns.normEditor then return ns.normEditor end
  local f = CreateFrame("Frame", ns.PREFIX .. "Norm", UIParent)
  f:SetSize(220, 64)
  f:SetFrameStrata("DIALOG")
  f:EnableMouse(true)
  local bg = f:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(0.04, 0.035, 0.03, 0.96)
  local title = St.Text(f, St.FONT_SMALL, St.GOLD)
  title:SetPoint("TOPLEFT", 8, -7)
  title:SetPoint("RIGHT", -8, 0)
  title:SetJustifyH("LEFT")
  f.title = title
  local box = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
  box:SetSize(60, 20)
  box:SetPoint("BOTTOMLEFT", 14, 10)
  box:SetAutoFocus(false)
  box:SetNumeric(true)
  box:SetMaxLetters(5)
  f.box = box
  local hint = St.Text(f, "GameFontDisableSmall")
  hint:SetPoint("LEFT", box, "RIGHT", 8, 0)
  hint:SetText(T.NORM_HINT)
  box:SetScript("OnEnterPressed", function(b)
    local v = tonumber(b:GetText()) or 0
    f:Hide()
    if f.onDone then ns.Safe("stock", f.onDone, v) end
  end)
  box:SetScript("OnEscapePressed", function() f:Hide() end)
  f:SetScript("OnHide", function() box:ClearFocus() end)
  function f:Open(anchor, itemID, current, onDone)
    self.onDone = onDone
    self.title:SetText(T.F("NORM_TITLE", ns.ItemName(itemID)))
    self.box:SetText(current and tostring(current) or "")
    self:ClearAllPoints()
    self:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, 4)
    self:Show()
    self.box:SetFocus()
    self.box:HighlightText()
  end
  f:Hide()
  ns.normEditor = f
  return f
end
