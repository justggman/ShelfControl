-- WindowInput: what the player does in a window - tooltips, clicks, dropping an item on a group, the
-- strip or a free slot, folding, the order of groups by dragging, the menu of an item.
local _, ns = ...
local G, L, S, Scan, St, T = ns.Groups, ns.Layout, ns.Store, ns.Scan, ns.Style, ns.L
local W = ns.Window

---------------------------------------------------------------- tooltips
-- A window says nothing of its own under the pointer until the player holds his key (ns.ModDown): then
-- an item's tooltip gets the add-on's lines, a group label tells what the group holds, and
-- a free cell of «Empty» names its bags. The cell of an item that ran out shows that item's own tooltip,
-- as any item does. The swap cell is a button that is only an icon: it names its group with no key.

-- Lines of ours under the game's own tooltip of an item. The game builds that tooltip anew several times
-- a second while the pointer stays (UI\Window.lua hooks both), so the lines come and go with the key:
-- how many stacks a merged cell holds, and how many of the item each character has (Features\Alts.lua).
function W:ExtendTooltip(holder)
  if not ns.ModDown() or not holder or not holder.cell or not GameTooltip:IsOwned(holder.button) then return end
  local st = self.byKey[holder:GetID() .. ":" .. holder.button:GetID()]
  if not st then return end
  local added = false
  if st.merged then
    GameTooltip:AddLine(T.F("STACKS", st.merged), 1, 1, 1)
    added = true
  end
  if ns.AddItemCounts and ns.AddItemCounts(GameTooltip, st.itemID) then added = true end
  if added then GameTooltip:Show() end
end

-- The player's key + a click on a group (its label, its «+») moves the whole group to the other window
-- when the window's owner says so: the text of that for a tooltip, nil while there is nowhere to move
-- (the bag without the bank).
function W:MoveHint()
  return self.opts.onLabelClick and self.opts.labelHint and self.opts.labelHint(self) or nil
end

-- The swap cells stand while there is where to move and the setting is on (Logic\Layout.lua, ctx.swap).
function W:SwapCells()
  return ns.Opt("swapCell") and self:MoveHint() ~= nil
end

-- Does the group hold an item that a move would take (a pinned one stays)?
function W:GroupHasItems(group)
  for _, cell in ipairs(self.lay and self.lay.cells or {}) do
    if cell.group == group and cell.state == "item" and not cell.pinned then return true end
  end
  return false
end

-- A group that got its first item while the swap cells stand has none yet (Reconcile fills only the places
-- there are): the window then lays out anew.
function W:SwapMissing()
  if not (self.lay and self.lay.swap) then return false end
  local held, swap = {}, {}
  for _, cell in ipairs(self.lay.cells) do
    if cell.kind == "swap" then swap[cell.group] = true
    elseif cell.state == "item" and not cell.pinned then held[cell.group] = true end
  end
  for group in pairs(held) do
    if not swap[group] then return true end
  end
  return false
end

-- A cell a click on which moves its group now: the swap cell, with no key (it stands only for this; with
-- nothing left in the group the click says so in the chat), or, while the swap cells are off, the «+» of a
-- group that holds an item, under the player's key.
function W:MovesGroup(d)
  if not (d and d.group and self:MoveHint()) then return false end
  if d.kind == "swap" then return true end
  if d.kind ~= "reserve" or not ns.ModDown() or (self.lay and self.lay.swap) then return false end
  return self:GroupHasItems(d.group)
end

local GroupTooltip

function W:CellTooltip(c)
  local d = c.data
  if GameTooltip:IsOwned(c) then GameTooltip:Hide() end
  if not d then return end
  if self:MovesGroup(d) then return GroupTooltip(self, c, d.group) end
  if d.kind == "addpin" and self:Unpinning() then
    GameTooltip:SetOwner(c, "ANCHOR_RIGHT")
    GameTooltip:SetText(T.PIN_UNPIN, 1, 0.82, 0)
    return GameTooltip:Show()
  end
  if d.kind == "empty" and ns.ModDown() then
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
function GroupTooltip(self, owner, group)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:SetText(G.GroupName(group), 1, 0.82, 0)
  GameTooltip:AddLine(self:GroupStats(group), 1, 1, 1)
  local hint = self:MoveHint()
  if hint then GameTooltip:AddLine(hint, 0.62, 0.62, 0.62, true) end
  GameTooltip:Show()
end

function W:LabelTooltip(lbl)
  if GameTooltip:IsOwned(lbl) then GameTooltip:Hide() end
  if not lbl.group or not ns.ModDown() then return end
  GroupTooltip(self, lbl, lbl.group)
end

-- Rows open for the spare «+» now: the key is held and it shows (W:PaintSpare: not while the bank is open, when
-- the key badges the names instead).
function W:PlusRoom()
  return ns.ModDown() and self:MoveHint() == nil
end

-- What is under the pointer (UI\Window.lua keeps it in self.over), told again when the key goes down or up.
function W:ModChanged()
  local lay = self.lay
  if lay and (lay.roomable or lay.plusRoomable) then
    -- the rows open for the tags of «Shelves» and for a «+» with no room after its group while the key is
    -- held, and close again
    L.Reflow(lay, self:Collapsed(), ns.ModDown(), self:PlusRoom())
    self:Draw()
  else
    self:PaintSpare()
  end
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
  for _, w in ipairs(ns.AllWindows()) do
    if w:IsShown() then w:ModChanged() end
  end
end)

-- The bank's empty «Pinned» strip stands while an item is on the cursor (W:HidesEmptyPins). Nothing is sorted
-- again: the sections only move down or up by the strip. The «+» of the strip turns to «×» while an item
-- pinned by hand is on the cursor (W:Unpinning).
function W:CursorChanged()
  local lay = self.lay
  if not lay or not self:PinsOn() then return end
  if self:PinsMayHide() then
    local on = not (self:HidesEmptyPins() and lay.pinsHeld == 0)
    if on ~= lay.pinsOn then
      lay.pinsOn = on
      L.Reflow(lay, self:Collapsed())
      return self:Draw()
    end
  end
  for _, c in ipairs(self.cells) do
    if c:IsShown() and c.data and c.data.kind == "addpin" then
      self:PaintCell(c, c.data)
      if self.over and self.over.frame == c then self:CellTooltip(c) end
    end
  end
end

-- The item on the cursor is pinned by hand: the «+» of «Pinned» unpins it (W:DropOnCell). An item that
-- stands in the strip by the words, conditions or types of «Pinned» is not, and the «+» stays.
function W:Unpinning()
  local id = self:CursorItem()
  return id ~= nil and self:IsPinned(id)
end

ns.On("CURSOR_CHANGED", function()
  for _, w in ipairs(ns.windows or {}) do
    if w:IsShown() then w:CursorChanged() end
  end
end)

---------------------------------------------------------------- clicks and drops
function W:CursorItem()
  if self.snapshot or not GetCursorInfo then return nil end      -- nothing is put into a snapshot
  local kind, id, link = GetCursorInfo()
  if kind == "item" and id then return id, link end
end

-- An item carried here from the other window (bank <-> bags): the id of the item on the cursor when a
-- slot of the other window is locked with it and none of this one is. The game does not say where the
-- cursor's item is from; the slot it was taken from (wholly or a part, Shift-click) stays locked.
local function Locked(win, id)
  for _, st in ipairs(win.stacks or {}) do
    if st.itemID == id then
      local info = C_Container.GetContainerItemInfo(st.bag, st.slot)
      if info and info.isLocked and info.itemID == id then return true end
    end
  end
  return false
end
function W:CarriedIn()
  local id = self:CursorItem()
  local other = ns.OtherWindow(self)
  if not id or not other or other == self or not other:IsShown() then return nil end
  if Locked(self, id) or not Locked(other, id) then return nil end
  return id
end

-- Such an item let go anywhere in this window is put into the window, and it stands in its own group
-- then: a move between the bank and the bags is never a move to another group. Over a stack of the same
-- item it goes onto that stack, as in the game; over a free cell of «Empty» into a bag of that kind;
-- anywhere else (a cell with another item, a group's name, a «+», the ground between) into a free slot
-- that takes it. No room: the window says so and the item stays on the cursor.
-- (the frame that takes the drop over the item buttons: W.New, self.catcher)
function W:TakeIn()
  local id = self:CarriedIn()
  if not id then return false end
  for _, h in ipairs(self.pool) do
    if h.cell and h.cell.itemID == id and h:IsVisible() and h.button:IsMouseOver() then
      C_Container.PickupContainerItem(h:GetID(), h.button:GetID())
      return true
    end
  end
  for _, c in ipairs(self.cells) do
    local d = c.data
    if d and d.kind == "empty" and c:IsVisible() and c:IsMouseOver() and self:DropOnEmpty(d) then return true end
  end
  return self:PutInFree(id)
end

-- The item id on the cursor goes into a free slot of this window that takes it; no room: the window
-- says so and the item stays on the cursor.
function W:PutInFree(id)
  local _, _, free = Scan.Read(self.opts.bags())
  local dest = S.FreeSlotFor(C_Item.GetItemFamily and C_Item.GetItemFamily(id) or 0, free)
  if dest then
    C_Container.PickupContainerItem(dest.bag, dest.slot)
  else
    ns.Fail(T.ST_TAKE_FULL)
  end
  return true
end

-- A part of a stack of this window on the cursor (the game's Shift-click, ns.split): its id. Let go on a
-- «+», a group's name, a header or the ground, it is put into a free slot - a part is never a move to a
-- group or a pin, and it must not go back onto its stack (a player's report of 2026-12-15: «there is
-- nowhere to put the split part»). A whole stack picked up as usual keeps the question of W:DropOnGroup.
function W:SplitHere()
  local sp = ns.split
  local id = self:CursorItem()
  if not sp or sp.landed or id ~= sp.id then return nil end
  local mine = false
  for _, b in ipairs(self.opts.bags()) do
    if b == sp.bag then mine = true end
  end
  if not mine then return nil end
  local info = C_Container.GetContainerItemInfo(sp.bag, sp.slot)
  if not (info and info.isLocked and info.itemID == id) then return nil end
  return id
end
function W:PutSplit()
  local id = self:SplitHere()
  if not id then return false end
  return self:PutInFree(id)
end

-- The frame over the groups is there only while such an item is carried.
function W:PaintCatcher()
  local c = self.catcher
  local on = self:CarriedIn() ~= nil
  if on then c:SetFrameLevel(self.content:GetFrameLevel() + 40) end
  c:SetShown(on)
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
-- «Everything like it» changes where a whole type goes, so the chat then says what moved and where in
-- the settings it is taken back. An item carried from the other window is not moved to a group at all:
-- it is put into this window (W:TakeIn).
-- (the button texts are set at each showing: when this file loads, the player's language is not applied yet)
-- The answers, shared with the settings window («Сортировка» asks the same on its page).
function ns.MoveOne(d)
  G.SetRule(ns.db.rules, d.item, d.group, d.home)
  ns.RelayoutAll()
end
function ns.MoveAll(d)
  ns.Safe("move", function()
    ns.db.rules[d.item] = nil
    if d.kind == "cond" then ns.SetConditionGroup(d.id, d.group) else ns.SetTypeGroup(d.id, d.group) end
    local name = G.GroupName(d.group)
    ns.Print(T.F("MOVE_ALL_DONE", d.what, name, name))
  end)
end
StaticPopupDialogs.SHELFCONTROL_MOVE = {
  text = "%s",
  OnAccept = function(_, d) ns.MoveOne(d) end,
  OnAlt = function(_, d) ns.MoveAll(d) end,
  timeout = 0, whileDead = true, hideOnEscape = true,
}

-- What moving the item id to group means: nil when it is its own group anyway (its own move is then
-- dropped), else { item, group, home, kind, id, what } for the question.
function W:MoveOf(id, group)
  local it = self:RuleItemOf(id)
  local base = G.BaseGroup(it)
  local home = G.GroupOf(nil, it, base)
  if group == home then
    ns.SetItemGroup(id, nil)
    return nil
  end
  local kind, reason = G.Reason(it)
  local what = kind == "cond" and T["cond." .. reason] or T.F("MOVE_TYPE", ns.TypeName(reason))
  return { item = id, group = group, home = home, kind = kind, id = reason, what = what }
end

function W:DropOnGroup(group)
  local id = self:CursorItem()
  if not id or not group then return false end
  if self:CarriedIn() then return self:TakeIn() end
  if self:PutSplit() then return true end
  ClearCursor()
  if self:PinsOn() then S.Unpin(self:Pins(), id) end
  local d = self:MoveOf(id, group)
  if not d then return true end
  local dialog = StaticPopupDialogs.SHELFCONTROL_MOVE
  dialog.button1, dialog.button2, dialog.button3 = T.MOVE_ONE, T.CANCEL, T.MOVE_ALL
  StaticPopup_Show("SHELFCONTROL_MOVE", T.F("MOVE_ASK", ns.ItemName(id), G.GroupName(group), d.what), nil, d)
  return true
end

function W:DropOnPins()
  local id = self:CursorItem()
  if not id or not self:PinsOn() then return false end
  if self:CarriedIn() then return self:TakeIn() end
  if self:PutSplit() then return true end
  ClearCursor()
  S.Pin(self:Pins(), id)
  self:Relayout()
  return true
end

-- A click on the name of «Pinned» (its icon in «Shelves»): with an item on the cursor, the item is pinned;
-- else the strip folds to its name or unfolds.
function W:PinsClick()
  if self:CursorItem() then return self:DropOnPins() end
  ns.SetFolded(self.key, G.PINNED, not self:Folded()[G.PINNED])
end

function W:DropOnContent()
  if self:CarriedIn() then return self:TakeIn() end
  if self:PutSplit() then return true end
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
  if d.kind == "addpin" and self:Unpinning() then return self:DropOnContent() end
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
  if self.lay.shelves then return end      -- no labels there, so nothing to fold a group into
  ns.SetFolded(self.key, group, not self:Folded()[group])
end

-- An item let go on a section header: a part of a stack goes into a free slot; else the header of a section
-- of one group is that group's name.
function W:HeaderDrop(hdr)
  local sec = hdr.sec
  if not sec or not self:CursorItem() then return false end
  if self:CarriedIn() then return self:TakeIn() end
  if self:PutSplit() then return true end
  if sec.single then return self:DropOnGroup(sec.groups[1]) end
  return false
end

function W:HeaderClick(hdr, mouse)
  local sec = hdr.sec
  if not sec then return end
  if self:CursorItem() then return self:HeaderDrop(hdr) end
  if sec.single and ns.ModDown() and self.opts.onLabelClick then
    return self.opts.onLabelClick(self, sec.groups[1], mouse)
  end
  ns.SetCollapsed(self.key, sec.id, not self:Collapsed()[sec.id])
end

---------------------------------------------------------------- order by dragging
-- A section header or a group label dragged onto another one takes its place. Groups move only within
-- their section. The order is saved in the settings (the settings page orders the same lists).
function W:StartOrderDrag(kind, frame)
  if self.snapshot or self:CursorItem() then return end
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
-- The player's key + right click on an item: the group this item is kept in. A group
-- picked here is the move of this one item, as «Only this one» after a drop; the group it is in now is
-- marked, and an item the player moved has a row that takes it back.
function W:ItemMenu(cell, anchor)
  if self.snapshot or not cell or not cell.itemID then return end
  local id = cell.itemID
  local function Groups()
    local it = self:RuleItemOf(id)
    local base = G.BaseGroup(it)
    return G.GroupOf(nil, it, base), G.GroupOf(ns.db.rules, it, base)
  end
  ns.UIKit.Menu.Open(anchor, { width = 230, maxRows = 16, search = true,
    items = function()
      local home, now = Groups()
      local items = {}
      -- an item shown inside a group of the bag: the way to that group's page in the settings
      if self == ns.bag and cell.group and not self:IsPinned(id) then
        table.insert(items, { configure = cell.group, text = T.ITEM_CONFIGURE })
      end
      if now ~= home then table.insert(items, { value = home, text = T.F("ITEM_BACK", G.GroupName(home)) }) end
      table.insert(items, { heading = true, text = T.ITEM_TO_GROUP })
      for _, row in ipairs(ns.GroupRows(now ~= home and home or nil)) do
        table.insert(items, { value = row.key, text = row.text, heading = row.header, current = row.key == now })
      end
      return items
    end,
    onPick = function(item)
      if item.configure then return ns.Setup.GroupsPage.Show("group", item.configure) end
      local home = Groups()
      if self:PinsOn() then S.Unpin(self:Pins(), id) end
      G.SetRule(ns.db.rules, id, item.value, home)
      ns.RelayoutAll()
    end })
end
