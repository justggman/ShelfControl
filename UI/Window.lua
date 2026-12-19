-- Window: one bag-style window (the bags, the bank). It reads its bags, lays the cells out by
-- Logic\Layout.lua and keeps that layout frozen while it is open. This file: how a window is built, the
-- frames it reuses, its data, and opening, closing and updating. The rest of a window:
--   WindowPlace.lua  moving it, the lock, where it stands on the screen
--   WindowDraw.lua   putting the frames where the layout says, and what they show
--   WindowInput.lua  tooltips, clicks, drops, order by dragging, the menu of an item
-- The items are on the game's own item buttons (ItemButton.lua).
--
-- Combat: the item buttons of the live windows are created before combat (WarmPool): a button the game's
-- template makes in a fight cannot use an item. Made ones are moved, bound to another slot, shown and
-- hidden in a fight too, as every bag add-on does. Only a layout that needs more buttons than there are
-- waits for PLAYER_REGEN_ENABLED.
local _, ns = ...
local L, G, S, St, Scan, T = ns.Layout, ns.Groups, ns.Store, ns.Style, ns.Scan, ns.L
local W = {}
local ARROW, BAND, FILL = { 0.5, 0.41, 0.29 }, { 0.89, 0.78, 0.58, 0.07 }, { 0.14, 0.11, 0.055 }
W.__index = W
ns.Window = W

-- Sizes of the window around the cells.
W.PAD = 16
W.TOP = 30          -- title bar
W.TOOLBAR = 32
W.FOOTER_H = 34
local PAD, TOP, TOOLBAR, BUTTON = W.PAD, W.TOP, W.TOOLBAR, ns.BUTTON

---------------------------------------------------------------- construction
-- opts: key ("bag"/"bank"), name (global frame name), title, portrait, bags (function -> bag ids),
--       buttons (function(win, add, frame) adding round buttons), onLabelClick(win, group),
--       labelHint(win), defaultPosition { point, x, y },
--       newItems (the window shows the game's new-item glow), merge (function -> may stacks of one
--       item be one cell now), onOpen, onClose
--       snapshot: the window shows what a character had (Game\Snapshot.lua), not the player's bags - read
--       (function -> what Scan.Read gives) instead of bags, status (function(win) -> the text in place of the
--       slot count), money (function(win) -> the money of the footer). Its cells only show (no pins, no
--       «+», no drops, no order by dragging), and it is laid out in a fight too.
function W.New(opts)
  -- key: whose settings the window has; placeKey: whose place and lock (a snapshot's own, ns.db.pos).
  local self = setmetatable({ opts = opts, key = opts.key, placeKey = opts.placeKey or opts.key,
                              pool = {}, cells = {}, labels = {}, headers = {}, shelfLines = {},
                              stacks = {}, units = {}, byKey = {}, totals = {}, rep = {}, query = "",
                              snapshot = opts.snapshot and true or false }, W)
  local f = CreateFrame("Frame", opts.name, UIParent)
  self.frame = f
  f.window = self   -- for tools outside the add-on: the window of this frame (its perf)
  f:SetSize(L.Geometry().width + 2 * PAD, 400)
  f:SetFrameStrata("HIGH")
  f:SetToplevel(true)
  f:EnableMouse(true)
  f:SetMovable(true)
  f:SetClampedToScreen(true)
  f:Hide()
  if UISpecialFrames then table.insert(UISpecialFrames, opts.name) end
  St.Window(f, opts.title, opts.portrait)
  f.closeButton:SetScript("OnClick", function() self:Close() end)
  f:SetScript("OnHide", function() ns.Safe("close", self.OnHidden, self) end)
  self:Draggable(f)

  -- Toolbar: search and round buttons.
  local search = St.Search(f)
  self.searchBox = search
  local buttons = {}
  local function Add(btn) table.insert(buttons, btn); return btn end
  if opts.buttons then opts.buttons(self, Add, f) end
  self.buttons = buttons
  search:SetPoint("TOPLEFT", f, "TOPLEFT", 52, -TOP - 4)
  search:HookScript("OnTextChanged", function(box)
    self.query = ns.Lower((box:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", ""))
    self:Paint()
  end)
  self:PlaceButtons()

  -- «Pinned»: label and the strip (the strip is a drop target for pinning; a click on its name folds it).
  local pins = CreateFrame("Button", nil, f)
  self.pinsFrame = pins
  pins:SetSize(100, 36)
  pins:RegisterForClicks("LeftButtonUp")
  pins:SetScript("OnReceiveDrag", function() self:DropOnPins() end)
  -- folded, the whole row unfolds it, as its name does
  pins:SetScript("OnClick", function()
    if self.lay and self.lay.pinsFolded then self:PinsClick() else self:DropOnPins() end
  end)
  self:Draggable(pins)
  local pinLabel = St.Text(pins, St.FONT_SMALL, St.LABEL_SMALL)
  self.pinLabel = pinLabel
  pinLabel:SetPoint("TOPLEFT", pins, "TOPLEFT", -L.PIN_LABEL_W, -12)
  -- the name stays in the margin left of the strip
  pinLabel:SetWidth(L.PIN_LABEL_W - 4)
  pinLabel:SetJustifyH("LEFT")
  pinLabel:SetWordWrap(false)
  -- «Sections»: the name is a button, as a group's label is; while the strip is folded the row holds the
  -- number of its items and the arrow
  local pinFold = CreateFrame("Button", nil, f)
  self.pinFold = pinFold
  pinFold:SetPoint("TOPLEFT", pinLabel, "TOPLEFT", -2, 2)
  pinFold:SetPoint("BOTTOMRIGHT", pinLabel, "BOTTOMRIGHT", 2, -2)
  local pinCount = St.Text(pins, St.FONT_SMALL, St.LABEL_SMALL)
  self.pinCount = pinCount
  pinCount:SetPoint("TOPLEFT", pins, "TOPLEFT", 0, -12)
  pinFold:RegisterForClicks("LeftButtonUp")
  pinFold:SetScript("OnReceiveDrag", function() self:DropOnPins() end)
  pinFold:SetScript("OnClick", function() self:PinsClick() end)
  self:Draggable(pinFold)
  local pinArrow = pins:CreateTexture(nil, "ARTWORK")
  self.pinArrow = pinArrow
  pinArrow:SetTexture(St.ARROW)
  pinArrow:SetSize(10, 10)
  pinArrow:SetPoint("LEFT", pinCount, "RIGHT", 3, 0)
  local arrow = self:Ink(ARROW)
  pinArrow:SetVertexColor(arrow[1], arrow[2], arrow[3])
  -- «Shelves», the strip under the groups: the shelf line between them (W:Draw places it)
  local pinLine = f:CreateTexture(nil, "ARTWORK")
  self.pinLine = pinLine
  local line = self:Ink(St.LINE)
  pinLine:SetColorTexture(line[1], line[2], line[3], 0.55)
  -- «Shelves»: the strip is a shelf too, its name is an icon in the rail (W:Draw) that says it without the key
  local pinIcon = CreateFrame("Button", nil, pins)
  self.pinIcon = pinIcon
  pinIcon:SetPoint("TOPRIGHT", pins, "TOPLEFT", -L.GAP, 0)
  -- the pin stands in a ring on a dark round ground, as the art of the sections' icons does
  pinIcon.fill = pinIcon:CreateTexture(nil, "BACKGROUND")
  pinIcon.fill:SetPoint("CENTER")
  pinIcon.fill:SetColorTexture(0, 0, 0, 1)
  local pinMask = pinIcon:CreateMaskTexture()
  pinMask:SetAllPoints(pinIcon.fill)
  pinMask:SetTexture(St.ROUND_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
  pinIcon.fill:AddMaskTexture(pinMask)
  pinIcon.ring = pinIcon:CreateTexture(nil, "BORDER")
  pinIcon.ring:SetPoint("CENTER")
  pinIcon.icon = pinIcon:CreateTexture(nil, "ARTWORK")
  pinIcon.icon:SetPoint("CENTER")
  pinIcon.letters = St.Text(pinIcon, St.FONT, St.LABEL)
  pinIcon.letters:SetPoint("CENTER")
  pinIcon:RegisterForClicks("LeftButtonUp")
  pinIcon:SetScript("OnReceiveDrag", function() self:DropOnPins() end)
  pinIcon:SetScript("OnClick", function() self:PinsClick() end)
  local function PinsTip(owner)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local lay = self.lay
    local name = G.GroupName(G.PINNED)
    GameTooltip:SetText(lay and lay.pinsFolded and (name .. " (" .. lay.pinsHeld .. ")") or name, 1, 0.82, 0)
    GameTooltip:Show()
  end
  local function NoTip() GameTooltip:Hide() end
  pinIcon:SetScript("OnEnter", PinsTip)
  pinIcon:SetScript("OnLeave", NoTip)
  pinFold:SetScript("OnEnter", PinsTip)
  pinFold:SetScript("OnLeave", NoTip)
  self:Draggable(pinIcon)

  -- The groups scroll inside the window when they do not fit the screen.
  local scroll = CreateFrame("ScrollFrame", nil, f)
  self.scroll = scroll
  local content = CreateFrame("Button", nil, scroll)
  content:SetSize(100, 100)
  content:RegisterForClicks("LeftButtonUp")
  scroll:SetScrollChild(content)
  self.content = content
  -- Dropping an item from «Pinned» onto the grid unpins it.
  content:SetScript("OnReceiveDrag", function() self:DropOnContent() end)
  content:SetScript("OnClick", function() self:DropOnContent() end)
  self:Draggable(content)
  -- An item carried from the other window is put into this one wherever over the groups it is let go
  -- (W:TakeIn). A cell with an item is the game's own button, which would swap the two items, so while
  -- such an item is on the cursor this frame lies over the groups and takes the drop itself. A plain
  -- frame: shown and hidden in a fight too. It hides itself once the cursor holds no such item.
  local catcher = CreateFrame("Button", nil, f)
  self.catcher = catcher
  catcher:SetAllPoints(scroll)
  catcher:RegisterForClicks("LeftButtonUp")
  catcher:SetScript("OnReceiveDrag", function() self:TakeIn() end)
  catcher:SetScript("OnClick", function() self:TakeIn() end)
  catcher:SetScript("OnUpdate", function(c) if not self:CarriedIn() then c:Hide() end end)
  catcher:Hide()
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", function(sf, delta)
    local max = math.max(0, content:GetHeight() - sf:GetHeight())
    sf:SetVerticalScroll(math.min(max, math.max(0, sf:GetVerticalScroll() - delta * 43)))
    self:PlaceThumb()
  end)

  local footer = St.Footer(f)
  self.footer = footer
  f.footer = footer
  local lock = footer.lock
  St.Tooltip(lock, function() return ns.IsLocked(self.placeKey) and T.BTN_UNLOCK or T.BTN_LOCK end)
  lock:SetScript("OnClick", function()
    self:SetLocked(not ns.IsLocked(self.placeKey))
    if GameTooltip:IsOwned(lock) then lock:GetScript("OnEnter")(lock) end
  end)
  return self
end

-- Round buttons from the right edge; a hidden one (switched off in the settings) takes no place.
function W:PlaceButtons()
  local f, x = self.frame, -PAD + 2
  for i = #self.buttons, 1, -1 do
    local b = self.buttons[i]
    if b:IsShown() then
      b:ClearAllPoints()
      b:SetPoint("TOPRIGHT", f, "TOPRIGHT", x, -TOP)
      x = x - 32
    end
  end
  self.searchBox:SetPoint("RIGHT", f, "TOPRIGHT", x - 4, 0)
end

---------------------------------------------------------------- item buttons
local holderOf = setmetatable({}, { __mode = "k" })   -- item button -> its holder

-- Overlay over a cell (never takes the mouse): search dimming and the grey icon with a number of a merged
-- cell whose own stack ran out.
local function MakeOverlay(parent, level)
  local o = CreateFrame("Frame", nil, parent)
  o:SetAllPoints(parent)
  o:SetFrameLevel(level)
  o.ghost = o:CreateTexture(nil, "ARTWORK", nil, 2)
  o.ghost:SetPoint("TOPLEFT", 2, -2)
  o.ghost:SetPoint("BOTTOMRIGHT", -2, 2)
  o.ghost:SetDesaturated(true)
  o.ghost:SetAlpha(0.45)
  o.ghostText = St.Text(o, "NumberFontNormal")
  o.ghostText:SetPoint("BOTTOMRIGHT", -3, 3)
  o.ghostText:SetTextColor(0.83, 0.8, 0.72)
  o.dim = o:CreateTexture(nil, "OVERLAY", nil, 7)
  o.dim:SetAllPoints()
  o.dim:SetColorTexture(0, 0, 0, 0.72)
  return o
end

-- The cell of a snapshot (another character's bags, the bank away from the banker): the game's item
-- button with its own handlers taken off (ns.DisplayItemButton) - no slot of the player's is behind it.
-- It says what the item is (the tooltip of its link) and a Shift-click puts the link into the chat;
-- nothing else. It uses no item, so it may be made in a fight too.
local function NewSnapshotHolder(self)
  local holder = CreateFrame("Frame", nil, self.content)
  holder:SetSize(BUTTON, BUTTON)
  local btn = ns.DisplayItemButton(holder)
  holder.button = btn
  holderOf[btn] = holder
  holder.overlay = MakeOverlay(holder, btn:GetFrameLevel() + 6)
  local function Link()
    local st = self.byKey[holder:GetID() .. ":" .. btn:GetID()]
    return st and (st.link or ("item:" .. st.itemID)) or nil, st
  end
  -- (the tooltip is built anew when the key goes down or up: W:ModChanged calls this)
  function btn.UpdateTooltip(b)
    local link = Link()
    if not link then return end
    GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink(link)
    ns.Safe("tooltip", self.ExtendTooltip, self, holder)
    GameTooltip:Show()
  end
  btn:SetScript("OnEnter", function(b)
    self.over = { kind = "item", frame = holder }
    b:UpdateTooltip()
  end)
  btn:SetScript("OnLeave", function()
    if self.over and self.over.frame == holder then self.over = nil end
    GameTooltip:Hide()
  end)
  btn:SetScript("OnClick", function()
    local _, st = Link()
    if not (st and IsModifiedClick and IsModifiedClick("CHATLINK")) then return end
    local full = st.link or select(2, C_Item.GetItemInfo(st.itemID))
    if not full then return end
    if HandleModifiedItemClick then HandleModifiedItemClick(full)
    elseif ChatEdit_InsertLink then ChatEdit_InsertLink(full) end
  end)
  holder:Hide()
  table.insert(self.pool, holder)
  return holder
end

function W:NewHolder()
  if self.snapshot then return NewSnapshotHolder(self) end
  if InCombatLockdown() then return nil end
  local holder = CreateFrame("Frame", nil, self.content)
  holder:SetSize(BUTTON, BUTTON)
  local btn = ns.ItemButton(holder)
  holder.button = btn
  holderOf[btn] = holder
  holder.overlay = MakeOverlay(holder, btn:GetFrameLevel() + 6)
  -- The game's button builds its tooltip when the pointer comes and again several times a second while it
  -- stays (its UpdateTooltip): the add-on's lines are added after both.
  local function Extend(b) ns.Safe("tooltip", self.ExtendTooltip, self, holderOf[b]) end
  btn:HookScript("OnEnter", function(b)
    self.over = { kind = "item", frame = holderOf[b] }
    Extend(b)
  end)
  btn:HookScript("OnLeave", function(b)
    if self.over and self.over.frame == holderOf[b] then self.over = nil end
  end)
  if type(btn.UpdateTooltip) == "function" then hooksecurefunc(btn, "UpdateTooltip", Extend) end
  -- A right click is the game's own and takes the one stack the button is bound to. The other stacks
  -- of a merged cell follow it where a place takes them (Features\WholeCell.lua); the money before the
  -- click tells there whether the game's own sale went through.
  local money
  btn:HookScript("PreClick", function(_, mouse)
    if mouse == "RightButton" then money = GetMoney() end
  end)
  btn:HookScript("PostClick", function(b, mouse)
    if mouse ~= "RightButton" then return end
    local holder = holderOf[b]
    if ns.ModDown() then return ns.Safe("menu", self.ItemMenu, self, holder.cell, b) end
    ns.Safe("whole cell", ns.WholeCell, self, self.byKey[holder:GetID() .. ":" .. b:GetID()], money)
  end)
  -- With a key held the game's button takes a drag for a modified click and picks nothing up (its
  -- OnDragStart -> OnClick -> OnModifiedClick), and the player's key is held exactly when he drags an
  -- item to a «+» or a group's name: the item is picked up here.
  btn:HookScript("OnDragStart", function(b)
    if ns.ModDown() and not CursorHasItem() then C_Container.PickupContainerItem(holderOf[b]:GetID(), b:GetID()) end
  end)
  holder:Hide()
  table.insert(self.pool, holder)
  return holder
end

-- Builds enough item buttons for n slots before they are needed (the bag at login, the bank at its opening).
function W:WarmPool(n)
  while #self.pool < n do
    if not self:NewHolder() then return false end
  end
  return true
end

---------------------------------------------------------------- plain cells
-- Gap, reserve, «Empty», the «+» of the strip.
function W:GetCell(i)
  local c = self.cells[i]
  if c then return c end
  c = CreateFrame("Button", nil, self.content)
  c:SetSize(BUTTON, BUTTON)
  c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  c.bg = c:CreateTexture(nil, "BACKGROUND")
  c.bg:SetAllPoints()
  St.SlotBackground(c.bg)
  c.shade = c:CreateTexture(nil, "BORDER")   -- darkens the background of a place that waits for an item
  c.shade:SetAllPoints()
  c.shade:SetColorTexture(0.035, 0.03, 0.027, 0.55)
  c.shade:Hide()
  c.text = St.Text(c, "NumberFontNormal")
  c.text:SetPoint("BOTTOMRIGHT", -3, 3)
  c.plus = St.Text(c, "GameFontNormalLarge", { 0.84, 0.71, 0.47 })
  c.plus:SetPoint("CENTER")
  c.plus:SetText("+")
  c.swap = c:CreateTexture(nil, "ARTWORK")   -- the swap cell, or the «+» under the key: a click moves the group (W:MovesGroup)
  St.SwapIcon(c.swap)
  c.swap:SetAllPoints()
  c.swap:Hide()
  c.overlay = MakeOverlay(c, c:GetFrameLevel() + 2)
  c:SetScript("OnEnter", function(cell)
    self.over = { kind = "cell", frame = cell }
    ns.Safe("tooltip", self.CellTooltip, self, cell)
    ns.Safe("hover", self.SetHover, self, cell)
  end)
  c:SetScript("OnLeave", function(cell)
    if self.over and self.over.frame == cell then self.over = nil end
    GameTooltip:Hide()
    ns.Safe("hover", self.SetHover, self, nil)
  end)
  c:SetScript("OnReceiveDrag", function(cell) self:DropOnCell(cell) end)
  c:SetScript("OnClick", function(cell, mouse)
    if mouse == "RightButton" and ns.ModDown() and cell.data and cell.data.itemID then
      self:ItemMenu(cell.data, cell)
    elseif mouse == "LeftButton" and not self:CursorItem() and self:MovesGroup(cell.data) then
      self.opts.onLabelClick(self, cell.data.group, mouse)
    else
      self:DropOnCell(cell)
    end
  end)
  self.cells[i] = c
  return c
end

-- Labels of small groups. A drop target (an item dropped on one moves to that group), a handle to drag
-- the group to another place, and a click folds the group. The arrow shows on a folded one.
function W:GetLabel(i)
  local b = self.labels[i]
  if b then return b end
  b = CreateFrame("Button", nil, self.content)
  b:SetHeight(L.LABEL_H)
  b:RegisterForClicks("LeftButtonUp")
  b.text = St.Text(b, St.FONT_SMALL, self:Ink(St.LABEL_SMALL))
  b.text:SetPoint("TOPLEFT", 0, -1)
  b.arrow = b:CreateTexture(nil, "ARTWORK")
  b.arrow:SetTexture(St.ARROW)
  b.arrow:SetSize(10, 10)
  b.arrow:SetPoint("LEFT", b.text, "RIGHT", 3, 0)
  local a = self:Ink(ARROW)
  b.arrow:SetVertexColor(a[1], a[2], a[3])
  b.arrow:Hide()
  -- «Shelves»: the same button is the name tag of a group (W:Draw), cut to the width it is given
  b.back = b:CreateTexture(nil, "BACKGROUND")
  b.back:SetColorTexture(0, 0, 0, 0.85)
  b.back:SetPoint("TOPLEFT", 0, 0)
  b.back:SetPoint("BOTTOMRIGHT", 0, 0)
  b.back:Hide()
  b.tagText = St.Text(b, St.FONT_SMALL, self:Ink(St.GOLD))
  b.tagText:SetPoint("LEFT", 3, 0)
  b.tagText:SetJustifyH("LEFT")
  b.tagText:SetWordWrap(false)
  -- the bank is open: the key + a click on the name moves the group (W:PaintSpare)
  b.swap = b:CreateTexture(nil, "OVERLAY")
  b.swap:SetSize(14, 14)
  St.SwapIcon(b.swap)
  b.swap:Hide()
  b:SetScript("OnReceiveDrag", function(lbl) self:DropOnGroup(lbl.group) end)
  b:RegisterForDrag("LeftButton")
  b:SetScript("OnDragStart", function(lbl) self:StartOrderDrag("group", lbl) end)
  b:SetScript("OnDragStop", function() self:StopOrderDrag() end)
  b:SetScript("OnClick", function(lbl, mouse) self:LabelClick(lbl.group, mouse) end)
  b:SetScript("OnEnter", function(lbl)
    self.over = { kind = "label", frame = lbl }
    ns.Safe("tooltip", self.LabelTooltip, self, lbl)
  end)
  b:SetScript("OnLeave", function(lbl)
    if self.over and self.over.frame == lbl then self.over = nil end
    GameTooltip:Hide()
  end)
  self.labels[i] = b
  return b
end

function W:GetHeader(i)
  local h = self.headers[i]
  if h then return h end
  h = CreateFrame("Button", nil, self.content)
  h:SetHeight(L.HEADER_H)
  h:RegisterForClicks("LeftButtonUp")
  -- «Sections», a slim or thin header: a faint band behind the row
  h.band = h:CreateTexture(nil, "BACKGROUND")
  local band, line, arrow, fill = self:Ink(BAND), self:Ink(St.LINE), self:Ink(ARROW), self:Ink(FILL)
  h.band:SetColorTexture(band[1], band[2], band[3], band[4])
  h.band:SetPoint("TOPLEFT", -4, 0)
  h.band:SetPoint("BOTTOMRIGHT", 4, 0)
  h.text = St.Text(h, St.FONT, self:Ink(St.LABEL))
  h.text:SetPoint("LEFT", 0, 0)
  h.line = h:CreateTexture(nil, "ARTWORK")
  h.line:SetColorTexture(line[1], line[2], line[3], 1)
  h.line:SetHeight(1.5)
  h.line:SetPoint("LEFT", h.text, "RIGHT", 15, 0)
  h.arrow = h:CreateTexture(nil, "ARTWORK")
  h.arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
  h.arrow:SetSize(12, 12)
  h.arrow:SetPoint("RIGHT", h, "RIGHT", 0, 0)
  h.arrow:SetVertexColor(arrow[1], arrow[2], arrow[3])
  h.line:SetPoint("RIGHT", h.arrow, "LEFT", -8, 0)
  h.swap = h:CreateTexture(nil, "OVERLAY")
  h.swap:SetSize(14, 14)
  h.swap:SetPoint("LEFT", h.text, "RIGHT", 3, 0)
  St.SwapIcon(h.swap)
  h.swap:Hide()
  -- «Shelves»: the header is the icon of its section (W:Draw) - the game's art or the first letters of the
  -- name, the number of items while collapsed, a line down the side of a shelf of several rows
  -- a section the player made: its letters stand in a ring on a dark round ground, as the built-in icons do
  h.fill = h:CreateTexture(nil, "BACKGROUND", nil, 1)
  h.fill:SetColorTexture(fill[1], fill[2], fill[3], 1)
  local mask = h:CreateMaskTexture()
  mask:SetAllPoints(h.fill)
  mask:SetTexture(St.ROUND_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
  h.fill:AddMaskTexture(mask)
  h.ring = h:CreateTexture(nil, "BORDER")
  h.icon = h:CreateTexture(nil, "ARTWORK")
  h.letters = St.Text(h, St.FONT, self:Ink(St.GOLD))
  h.count = h:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  h.count:SetPoint("BOTTOMRIGHT", -1, 1)
  h.rail = h:CreateTexture(nil, "ARTWORK")
  h.rail:SetColorTexture(line[1], line[2], line[3], 1)
  h.rail:SetWidth(2)
  h.rail:SetPoint("TOP", h, "BOTTOM", 0, -3)
  h:SetScript("OnEnter", function(hdr)
    -- the icon is all there is of the section's name, so it says it without the key
    if not (self.lay and self.lay.shelves and hdr.sec) then return end
    GameTooltip:SetOwner(hdr, "ANCHOR_RIGHT")
    GameTooltip:SetText(G.SectionName(hdr.sec.id) .. " (" .. (hdr.n or 0) .. ")", 1, 0.82, 0)
    GameTooltip:Show()
  end)
  h:SetScript("OnLeave", function() GameTooltip:Hide() end)
  h:SetScript("OnClick", function(hdr, mouse) self:HeaderClick(hdr, mouse) end)
  h:SetScript("OnReceiveDrag", function(hdr) self:HeaderDrop(hdr) end)
  h:RegisterForDrag("LeftButton")
  h:SetScript("OnDragStart", function(hdr) self:StartOrderDrag("section", hdr) end)
  h:SetScript("OnDragStop", function() self:StopOrderDrag() end)
  self.headers[i] = h
  return h
end

---------------------------------------------------------------- data
-- Width of a text in the font of group labels.
function W:Measure(text)
  if not self.measureFS then
    self.measureFS = St.Text(self.frame, St.FONT_SMALL)
    self.measureFS:Hide()
  end
  self.measureFS:SetText(text)
  return self.measureFS:GetStringWidth() or 0
end

-- A setting as this window has it (the bank may have its own columns, scale, strip and corner).
function W:Opt(key) return ns.Opt(key, self.key) end
-- A colour of the window's marks and words: as it is, or grey in a window that is not live (a snapshot).
function W:Ink(c) return self.snapshot and St.Grey(c) or c end
function W:Pins() return S.Pins(ns.cdb, self.key) end
function W:PinsOn() return not self.snapshot and self:Opt("pins") end
-- An empty «Pinned» strip is not drawn where the player hides it empty (G.IsAlways), nor in the bank,
-- unless an item is on the cursor (the strip is where it would be dropped to pin it). L.Build drops the
-- strip, W:CursorChanged brings it back.
function W:PinsMayHide() return self.key == "bank" or not G.IsAlways(G.PINNED) end
function W:HidesEmptyPins()
  return self:PinsMayHide() and not (CursorHasItem and CursorHasItem())
end
function W:IsPinned(itemID) return self:PinsOn() and S.IndexOf(self:Pins(), itemID) ~= nil end
function W:Collapsed() return ns.Collapsed(self.key) end
function W:Folded() return ns.Folded(self.key) end
-- May all the stacks of an item be one cell now (Features\Stacks.lua says when).
function W:Merging() return self.opts.merge ~= nil and self.opts.merge() and true or false end

-- What the group rules look at in an item (Logic\Groups.lua).
local function RuleItem(st)
  return { id = st.itemID, cls = st.cls, sub = st.sub, q = st.q, sell = st.sell, bind = st.bind, bound = st.bound, quest = st.quest,
           needed = st.needed, slotless = st.slotless, name = st.name, set = st.set }
end

W.RuleItem = RuleItem

-- The group a stack is shown in by the player's rules (the search of the characters' menu, Features\Alts.lua).
function W.GroupOfStack(st)
  local it = RuleItem(st)
  return G.GroupOf(ns.db.rules, it, G.BaseGroup(it))
end

-- Reads the bags of this window and works out each stack's group: baseGroup by the built-in rules,
-- homeGroup where it is without a move of the player's, group where it is shown.
function W:Scan()
  local stacks, empties, freeSlots, pending
  if self.opts.read then
    stacks, empties, freeSlots, pending = self.opts.read()
  else
    stacks, empties, freeSlots, pending = Scan.Read(self.opts.bags())
  end
  local rules = ns.db.rules
  -- a part split off a stack that landed since the last read keeps a cell of its own (S.MarkFresh)
  self.fresh = self.fresh or {}
  local sp = ns.SplitLanding and ns.SplitLanding()
  if sp and self:IsShown() and S.MarkFresh(self.fresh, self.byKey, stacks, sp.id) then ns.split = nil end
  self.byKey = {}
  for _, st in ipairs(stacks) do
    local it = RuleItem(st)
    st.baseGroup = G.BaseGroup(it)
    st.homeGroup = G.GroupOf(nil, it, st.baseGroup)
    st.group = G.GroupOf(rules, it, st.baseGroup)
    -- a window without the strip: the group the item would have if «Pinned» took nothing
    st.offPin = st.group == G.PINNED and G.GroupOf(rules, it, G.BaseGroup(it, true), true) or nil
    self.byKey[st.key] = st
  end
  self.stacks, self.empties, self.freeSlots, self.pending = stacks, empties, freeSlots, pending
  self.totals = S.Totals(stacks)
  self.units = self:MakeUnits()
end

-- What the layout places: one unit per filled slot, or - while the window merges - one for all the slots
-- that S.MergeKey puts together (stacks of an item that stacks; copies of a thing that lies one per slot
-- when its kind is ticked in «mergeSingles»). The unit of several slots is the record of one of them (the cell is
-- that slot's button: a click uses, moves or splits that very stack) with their sum in «total», how many
-- they are in «merged» and the kinds of their bags in «kinds»; every record of a merging window carries
-- its key in «mergeKey» (Features\WholeCell.lua sells by it). Which slot: the one the cell stands for
-- already while it lasts (self.rep, forgotten at every new layout), else the biggest stack - it lasts
-- longest in a fight, where a button cannot be given another slot. A part split off a stack while the
-- window is open (self.fresh) merges with nothing until the window closes.
function W:MakeUnits()
  if not self:Merging() then
    self.rep = {}
    return self.stacks
  end
  local kinds = {}
  for _, kind in ipairs(ns.Opt("mergeSingles") or {}) do kinds[kind] = true end
  local byKey, order = {}, {}
  local fresh = self.fresh or {}
  for _, st in ipairs(self.stacks) do
    st.mergeKey = fresh[st.key] ~= st.itemID and S.MergeKey(st, kinds) or nil
    local key = st.mergeKey or st.key
    if not byKey[key] then
      byKey[key] = {}
      table.insert(order, key)
    end
    table.insert(byKey[key], st)
  end
  local units, rep = {}, {}
  for _, key in ipairs(order) do
    local list = byKey[key]
    local u = list[1]
    if u.mergeKey then
      local kept = self.rep[key] and self.byKey[self.rep[key]]
      if kept and kept.mergeKey == key then
        u = kept
      else
        for _, st in ipairs(list) do
          if (st.count or 0) > (u.count or 0) then u = st end
        end
      end
      rep[key] = u.key
      if #list > 1 then
        local total, kinds = 0, {}
        for _, st in ipairs(list) do
          total = total + (st.count or 0)
          kinds[st.bagKind] = true
        end
        u.total, u.merged, u.kinds = total, #list, kinds
      end
    end
    table.insert(units, u)
  end
  self.rep = rep
  return units
end

-- What the group rules look at in an item that may not be in this window's bags (dropped from the other
-- window).
function W:RuleItemOf(itemID)
  for _, w in ipairs({ self, ns.OtherWindow(self) }) do
    for _, st in ipairs(w.stacks or {}) do
      if st.itemID == itemID then return RuleItem(st) end
    end
  end
  local d = Scan.ItemDetails(itemID)
  return { id = itemID, cls = d.cls, sub = d.sub, q = d.q, sell = d.sell, bind = d.bind, slotless = d.slotless,
           name = d.name }
end

function W:Context()
  return {
    pins = self:PinsOn() and self:Pins() or {},
    pinsOn = self:PinsOn(),
    pinsAt = self:Opt("pinsAt"),
    pinsFolded = self:Folded()[G.PINNED] == true,
    hideEmptyPins = self:HidesEmptyPins(),
    collapsed = self:Collapsed(),
    folded = self:Folded(),
    empties = self.empties,
    emptyEach = ns.Opt("emptyEach"),
    emptyCorner = ns.Opt("emptyCorner"),
    emptyInline = ns.Opt("emptyInline"),
    emptyName = T.EMPTY,
    pinsMayHide = self:PinsMayHide(),
    measure = function(t) return self:Measure(t) end,
    view = ns.Opt("view"),
    shelfCollapsed = ns.Opt("shelfCollapsed"),
    shelfNames = ns.Opt("shelfNames"),
    altTags = ns.Opt("altTags"),
    density = ns.Opt("density"),
    shelfDensity = ns.Opt("shelfDensity"),
    headerStyle = ns.Opt("headerStyle"),
    rowGap = ns.Opt("rowGap"),
    sectionGap = ns.Opt("sectionGap"),
    shelfRowGap = ns.Opt("shelfRowGap"),
    shelfGap = ns.Opt("shelfGap"),
    nameH = ns.Opt("nameH"),
    tagH = ns.Opt("tagH"),
    onlyHeld = self.snapshot,
    cell = ns.Opt("cell"),
    cols = self:Opt("cols"),
    groupSpacing = ns.Opt("groupSpacing"),
    groupGap = ns.Opt("groupGap"),
    sectionRows = ns.db.settings.sectionRows,
    reserve = not self.snapshot and ns.Opt("reserve"),
    -- the reserve cells off: the «+» under the key, a row opened for it where needed (W:PlusRoom)
    plusRows = not self.snapshot and not ns.Opt("reserve"),
    swap = self:SwapCells(),
    sectionOrder = ns.db.settings.sectionOrder,
    groupOrder = ns.db.settings.groupOrder,
    isPinned = function(id) return self:IsPinned(id) end,
    groupOf = function(u) return u.group end,
  }
end

---------------------------------------------------------------- open, close, update
function W:IsShown() return self.frame:IsShown() end

function W:Open(opener)
  if not self.frame:IsShown() then
    self.opener = opener
    self.openedAt = GetTime()
    self:ApplyScale()
    St.ApplyBackground(self.frame)
    self.frame:Show()
    if self.opts.onOpen then self.opts.onOpen(self) end
    self:Relayout()
    if self.reanchor then self:SavePosition() end
  end
end

function W:Close()
  self.frame:Hide()
end

function W:Toggle(opener)
  if self.frame:IsShown() then self:Close() else self:Open(opener) end
end

function W:OnHidden()
  self.opener = nil
  self.fresh = nil      -- the parts split off while it was open merge again at the next opening
  self:StopMove()
  if self.opts.onClose then self.opts.onClose(self) end
end

-- The window's scale, and its place (kept in screen units, so it depends on the scale).
function W:ApplyScale()
  self.frame:SetScale(self:Opt("scale"))
  self:RestorePosition()
end

-- New layout: every time the window opens, and after the player moves or pins an item, folds a group
-- or changes a setting. Everything is sorted again and the freed places close up.
-- How long each part took is kept in self.perf (ms; /shelf perf shows the last one).
local Clock = debugprofilestop or function() return 0 end
function W:Relayout()
  self.rep = {}
  local t0 = Clock()
  self:Scan()
  local t1 = Clock()
  if not self:WarmPool(#self.units) then
    -- More cells than buttons, and none can be made in a fight: after combat. Until then the old layout
    -- (if any) is repainted.
    if self.lay then self:Paint() end
    self.relayoutLater = self.relayoutLater or function() if self:IsShown() then self:Relayout() end end
    ns.AfterCombat("layout", self.relayoutLater)
    return
  end
  self.lay = L.Build(self.units, self:Context())
  -- the key is already held: the rows stand open for the tags of «Shelves» and the «+» (W:ModChanged)
  if (self.lay.roomable or self.lay.plusRoomable) and ns.ModDown() then
    L.Reflow(self.lay, self:Collapsed(), true, self:PlusRoom())
  end
  local t2 = Clock()
  self:Draw()
  self.perf = { scan = t1 - t0, layout = t2 - t1, draw = Clock() - t2, items = #self.stacks }
end

-- A slot was locked or unlocked (picked up, being moved): nothing changes place, only the look.
function W:LockChanged()
  if not self:IsShown() then return end
  self:Scan()
  self:Paint()
end

-- Something in the bags changed: the frozen layout takes it in.
function W:Update(scanned)
  if not self:IsShown() then return end
  if not scanned then self:Scan() end
  if not self.lay then return self:Relayout() end
  local unplaced = L.Reconcile(self.lay, self.units, self:Context())
  -- An item with no place left in its group would not be seen at all, a group that got its first item has no
  -- swap cell: the window lays out again.
  if #unplaced > 0 or self:SwapMissing() then return self:Relayout() end
  -- «Empty» is not part of the frozen grid: it follows the free slots
  L.PlaceEmpties(self.lay, self.empties, ns.Opt("emptyEach"))
  if not self:WarmPool(#self.units) then return self:Relayout() end
  self:Draw()
end

---------------------------------------------------------------- all the windows
function ns.OtherWindow(w)
  if w == ns.bag then return ns.bank end
  return ns.bag
end

-- Every window: the bag and the bank (ns.windows), then the windows of snapshots (ns.snapshots,
-- Features\Alts.lua).
function ns.AllWindows()
  local all = {}
  for _, w in ipairs(ns.windows or {}) do all[#all + 1] = w end
  for _, w in ipairs(ns.snapshots or {}) do all[#all + 1] = w end
  return all
end

-- Every open window lays out again after a change of rules, pins or settings.
function ns.RelayoutAll()
  for _, w in ipairs(ns.AllWindows()) do
    if w:IsShown() then w:Relayout() end
  end
end

-- Every open window shows again what does not change a place: money, cooldowns, colours, the lock.
function ns.RepaintAll()
  for _, w in ipairs(ns.AllWindows()) do
    if w:IsShown() then w:Paint() end
  end
end
