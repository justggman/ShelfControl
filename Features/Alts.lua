-- Alts: what the account's other characters have - their bags and their bank - and this character's bank
-- away from the banker, as they were when last seen (Game\Snapshot.lua). They are shown in windows of
-- their own (W.New with «snapshot»): laid out by the player's own groups, but nothing in them moves; an item
-- there only says what it is and goes into the chat with Shift. Such a window looks muted (darker and
-- grey, icons dimmed, St.Mute) and says how old what it shows is, so it is never taken for the live bag.
-- It stands beside the live windows, where the live bank opens, never on them; one snapshot at a time.
-- Dragged, it keeps its own place and has its own lock ("altBag", "altBank"), apart from the live ones.
-- Ways in: the portrait of the bag (the menu of characters) and the round chest button «Bank».
-- With the key held: an item's tooltip says how many each character has, the money of a window's footer
-- lists every character's gold.
local _, ns = ...
local W, St, Scan, T = ns.Window, ns.Style, ns.Scan, ns.L
local Snap = ns.Snapshot

local Alts = {}
ns.Alts = Alts
ns.snapshots = ns.snapshots or {}

local GREY = "|cff9d9d9d"
local CHEST = "Interface\\Icons\\INV_Box_02"
local BANK_PORTRAIT = "Interface\\Icons\\INV_Misc_Bag_10"
local CHECK = "|TInterface\\Buttons\\UI-CheckBox-Check:14:14|t"
local CORNERS = { TOPLEFT = true, TOPRIGHT = true, BOTTOMLEFT = true, BOTTOMRIGHT = true }

local altBag, altBank, unseen, altKeys

---------------------------------------------------------------- names, ages, icons
-- The class colour of the game; «light» mixes a third of white into it, for the dark menus and tooltips.
local function ClassColor(class, light)
  local c = RAID_CLASS_COLORS and class and RAID_CLASS_COLORS[class]
  local r, g, b = c and c.r or 1, c and c.g or 1, c and c.b or 1
  if light then r, g, b = r + (1 - r) * 0.35, g + (1 - g) * 0.35, b + (1 - b) * 0.35 end
  return r, g, b
end

local function Hex(r, g, b)
  return string.format("ff%02x%02x%02x", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end

local function ColoredName(c, light)
  return "|c" .. Hex(ClassColor(c.class, light)) .. (c.name or "?") .. "|r"
end

-- How long ago: «just now», minutes, hours, «yesterday», days.
local function Age(t)
  if type(t) ~= "number" then return "" end
  local d = math.max(0, time() - t)
  if d < 60 then return T.AGE_NOW end
  if d < 3600 then return T.F("AGE_MIN", math.floor(d / 60)) end
  if d < 86400 then return T.F("AGE_HOURS", math.floor(d / 3600)) end
  if d < 172800 then return T.AGE_YESTERDAY end
  return T.F("AGE_DAYS", math.floor(d / 86400))
end

local function SetIcon(tex, path)
  tex:SetTexture(path)
  tex:SetTexCoord(0, 1, 0, 1)
end

-- The class's round icon of the game; the old sheet of class icons where the client has no such atlas.
local function SetClassIcon(tex, class)
  local atlas = class and (GetClassAtlas and GetClassAtlas(class) or ("classicon-" .. string.lower(class)))
  if atlas and St.HasAtlas(atlas) then
    tex:SetAtlas(atlas)
    return
  end
  local coords = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
  if coords then
    tex:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
    tex:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
  else
    SetIcon(tex, "Interface\\Icons\\INV_Misc_QuestionMark")
  end
end

---------------------------------------------------------------- the money of every character
-- Over the money of a footer, with the key held: each character's gold and all of it together.
local goldFrames = {}

local function ShowGold(m)
  if not ns.ModDown() then
    if GameTooltip:IsOwned(m) then GameTooltip:Hide() end
    return
  end
  GameTooltip:SetOwner(m, "ANCHOR_TOP")
  local total = 0
  for _, e in ipairs(Snap.List()) do
    local money = tonumber(e.c.money) or 0
    local r, g, b = ClassColor(e.c.class, true)
    GameTooltip:AddDoubleLine(e.c.name or "?", St.Money(money), r, g, b, 1, 1, 1)
    total = total + money
  end
  local gold = St.GOLD
  GameTooltip:AddDoubleLine(T.GOLD_TOTAL, St.Money(total), gold[1], gold[2], gold[3], 1, 1, 1)
  GameTooltip:Show()
end

local function GoldList(win)
  local money = win.footer.money
  local m = CreateFrame("Frame", nil, win.footer)
  m:SetPoint("TOPLEFT", money, "TOPLEFT", -2, 4)
  m:SetPoint("BOTTOMRIGHT", money, "BOTTOMRIGHT", 2, -4)
  m:EnableMouse(true)
  win:Draggable(m)
  m:SetScript("OnEnter", function(self) ns.Safe("gold", ShowGold, self) end)
  m:SetScript("OnLeave", function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
  table.insert(goldFrames, m)
  win.goldFrame = m
end

ns.On("MODIFIER_STATE_CHANGED", function()
  for _, m in ipairs(goldFrames) do
    if m:IsVisible() and m:IsMouseOver() then ShowGold(m) end
  end
end)

-- How many of an item each character has, under an item's tooltip (W:ExtendTooltip, with the key held).
-- true when a line was added.
function ns.AddItemCounts(tt, itemID)
  if not itemID then return false end
  local list = Snap.Counts(itemID)
  if #list == 0 then return false end
  local total = 0
  for _, e in ipairs(list) do
    local n = e.bags + e.bank
    total = total + n
    local name = ColoredName(e.c, true)
    tt:AddLine(e.bank > 0 and T.F("COUNT_LINE", name, n, e.bank) or T.F("COUNT_LINE_BAGS", name, n), 1, 1, 1)
  end
  if #list > 1 then
    local gold = St.GOLD
    tt:AddLine(T.F("COUNT_TOTAL", total), gold[1], gold[2], gold[3])
  end
  return true
end

---------------------------------------------------------------- the keys of another character
local KEY_COLS, KEY_PAD = 4, 8

-- A key's cell: the game's item button that only shows (ns.DisplayItemButton) in a holder of ours, as the
-- live key slots have it. Made and moved out of combat only.
local function KeyButton(f, i)
  local holder = f.buttons[i]
  if holder then return holder end
  holder = CreateFrame("Frame", nil, f)
  local b = ns.DisplayItemButton(holder)
  holder.button = b
  function b.UpdateTooltip(self)
    if not self.link then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink(self.link)
    GameTooltip:Show()
  end
  b:SetScript("OnEnter", b.UpdateTooltip)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:SetScript("OnClick", function(self)
    if not (self.st and IsModifiedClick and IsModifiedClick("CHATLINK")) then return end
    local full = self.st.link or select(2, C_Item.GetItemInfo(self.st.itemID))
    if not full then return end
    if HandleModifiedItemClick then HandleModifiedItemClick(full)
    elseif ChatEdit_InsertLink then ChatEdit_InsertLink(full) end
  end)
  f.buttons[i] = holder
  return holder
end

-- The keys of the character the window shows, in rows of four (only the keys: no slot can be used here).
-- In a fight: when it ends (the cells are moved out of combat only).
local function FillKeys()
  local f, win = altKeys, altBag
  if not (f and win and win.char) then return end
  if InCombatLockdown() then ns.AfterCombat("alt keys", FillKeys); return end
  local stacks = Snap.Read(win.char, "keys")
  table.sort(stacks, function(a, b) return a.order < b.order end)
  local cell, countSize = ns.Opt("cell"), ns.Opt("countSize")
  local step = cell + ns.Layout.GAP
  for i, st in ipairs(stacks) do
    local holder = KeyButton(f, i)
    local b = holder.button
    b.st, b.link = st, st.link or ("item:" .. st.itemID)
    holder:SetSize(cell, cell)
    holder:ClearAllPoints()
    holder:SetPoint("TOPLEFT", f, "TOPLEFT", KEY_PAD + ((i - 1) % KEY_COLS) * step, -KEY_PAD - math.floor((i - 1) / KEY_COLS) * step)
    ns.SizeItemButton(b, cell, countSize)
    ns.FillItemButton(b, st.icon, st.count, st.q, st.link, false)
    St.ShadeIcon(b)
    holder:Show()
  end
  for i = #stacks + 1, #f.buttons do f.buttons[i]:Hide() end
  f.empty:SetShown(#stacks == 0)
  local rows = math.max(1, math.ceil(#stacks / KEY_COLS))
  f:SetSize(2 * KEY_PAD + KEY_COLS * step - ns.Layout.GAP, 2 * KEY_PAD + rows * step - ns.Layout.GAP)
end

local function MakeKeys(win)
  local f = CreateFrame("Frame", nil, win.frame)
  f:SetFrameLevel(win.frame:GetFrameLevel() + 45)   -- above the window's border
  f:EnableMouse(true)
  f:Hide()
  St.Panel(f)
  f.buttons = {}
  f.empty = St.Text(f, "GameFontDisableSmall", St.FAINT)
  f.empty:SetPoint("CENTER")
  f.empty:SetText(T.KEYS_EMPTY)
  f:SetPoint("BOTTOMRIGHT", win.keysButton, "TOPLEFT", -4, 6)
  f:SetClampedToScreen(true)
  f:SetScript("OnShow", function() ns.Safe("alt keys", FillKeys) end)
  return f
end

---------------------------------------------------------------- the windows
local function Status(win)
  local c = Snap.Get(win.char)
  if not c then return "" end
  return GREY .. Age(win.part == "bank" and c.bankAt or c.bagsAt) .. "|r"
end

local function Money(win)
  local c = Snap.Get(win.char)
  return c and tonumber(c.money) or 0
end

local PortraitButton

---------------------------------------------------------------- where a snapshot stands
-- A snapshot stands beside the live windows, never on them: where the live bank opens (left of the bag);
-- with the live bank open, left of it; when that place is taken, left of the leftmost live window, then
-- right of the rightmost. Only one snapshot shows at a time, so they all take that one place, and follow
-- the live windows. Once the player drags one, it keeps that place (ns.db.pos: "altBag" for the bags,
-- "altBank" for a bank and the window of a bank never seen) until the window's place is reset.
local GAP = 8

-- A shown frame's rectangle in screen units (left, top, right, bottom); nil when it is not on screen.
local function Rect(f)
  if not (f and f:IsShown()) then return nil end
  local l, t, r, b = f:GetLeft(), f:GetTop(), f:GetRight(), f:GetBottom()
  if not (l and t and r and b) then return nil end
  local s = f:GetScale() or 1
  return { l = l * s, t = t * s, r = r * s, b = b * s }
end

local function Overlap(a, b)
  local w = math.min(a.r, b.r) - math.max(a.l, b.l)
  local h = math.min(a.t, b.t) - math.max(a.b, b.b)
  return (w > 0 and h > 0) and w * h or 0
end

-- Pure: where (left and top edge, screen units) a w x h snapshot goes on a sw x sh screen. bag, bank: the
-- live windows' rectangles (nil when closed); bankAt: where the live bank is kept ({ point, x, y });
-- other: one more rectangle not to cover (the settings window), nil for none.
-- The first place that covers no live window, else the one that covers the least.
function Alts.PlaceOf(w, h, sw, sh, bag, bank, bankAt, other)
  local tries = {}
  local function Try(l, t)
    tries[#tries + 1] = { l = math.max(0, math.min(l, sw - w)), t = math.min(sh, math.max(t, h)) }
  end
  if bank then Try(bank.l - GAP - w, bank.t) end
  if bankAt and bankAt.point then
    local x, y = bankAt.x or 0, bankAt.y or 0
    Try(bankAt.point:find("LEFT") and x or (sw + x - w), bankAt.point:find("TOP") and (sh + y) or (y + h))
  end
  local live, lo, hi = {}, nil, nil
  if bag then live[#live + 1] = bag end
  if bank then live[#live + 1] = bank end
  if other then live[#live + 1] = other end
  for _, r in ipairs(live) do
    if not lo or r.l < lo.l then lo = r end
    if not hi or r.r > hi.r then hi = r end
  end
  if lo then Try(lo.l - GAP - w, lo.t) end
  if hi then Try(hi.r + GAP, hi.t) end
  if not tries[1] then return 0, sh end
  local best, least
  for _, p in ipairs(tries) do
    local rect, covered = { l = p.l, t = p.t, r = p.l + w, b = p.t - h }, 0
    for _, r in ipairs(live) do covered = covered + Overlap(rect, r) end
    if covered == 0 then return p.l, p.t end
    if not least or covered < least then best, least = p, covered end
  end
  return best.l, best.t
end

local function PlaceFrame(f)
  if not (f and UIParent) then return end
  local s = f:GetScale() or 1
  if s <= 0 then s = 1 end
  local p = ns.db.pos and ns.db.pos.bank
  if not (type(p) == "table" and CORNERS[p.point]) then p = ns.bank.opts.defaultPosition end
  local l, t = Alts.PlaceOf(f:GetWidth() * s, f:GetHeight() * s, UIParent:GetWidth(), UIParent:GetHeight(),
                            Rect(ns.bag.frame), Rect(ns.bank.frame), p,
                            ns.Setup.window and Rect(ns.Setup.window.frame) or nil)
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l / s, t / s)
end

-- The window of a bank never seen: at the bank snapshot's own place, else beside the live windows.
local function PlaceUnseen(f)
  local p = ns.KeptPlace("altBank")
  if p then ns.PutAt(f, p) else PlaceFrame(f) end
end

-- The snapshot on screen is put beside the live windows again: one of them opened, closed, moved or grew.
function Alts.Place()
  for _, w in ipairs({ altBag or false, altBank or false }) do
    if w and w:IsShown() and not w.moving then w:RestorePosition() end
  end
  if unseen and unseen:IsShown() and not unseen.moving then PlaceUnseen(unseen) end
end

-- A window of snapshots: the settings of the live window of its kind (scale, groups), its own place.
local function MakeSnapshot(key, name, buttons)
  local live = key == "bank" and ns.bank or ns.bag
  local win
  win = W.New({
    key = key,
    placeKey = key == "bank" and "altBank" or "altBag",
    name = ns.PREFIX .. name,
    title = "",
    snapshot = true,
    read = function() return Snap.Read(win.char, win.part) end,
    status = Status,
    money = Money,
    merge = key == "bag" and function() return ns.Opt("merge") end or nil,
    defaultPosition = live.opts.defaultPosition,
    buttons = buttons,
    place = function(w) PlaceFrame(w.frame) end,
    onClose = function() if key == "bag" and altKeys then altKeys:Hide() end end,
  })
  St.Mute(win.frame, win.footer)
  GoldList(win)
  table.insert(ns.snapshots, win)
  return win
end

local ShowCharacter

-- Toggles the bank of a character: closes it when it shows that one, else shows it.
local function ToggleBank(key)
  local shown = (altBank and altBank:IsShown() and altBank.char) or (unseen and unseen:IsShown() and unseen.char)
  if shown == key then
    if altBank then altBank:Close() end
    if unseen then unseen:Hide() end
    return
  end
  ShowCharacter(key, "bank")
end
Alts.ToggleBank = ToggleBank

local function MakeAltBag()
  local win = MakeSnapshot("bag", "AltBag", function(w, add, f)
    local chest = add(St.RoundButton(f, CHEST, T.BTN_BANK))
    chest:SetScript("OnClick", function() ToggleBank(w.char) end)
    w.bankButton = chest
    if Scan.KEYRING then
      local k = add(St.RoundButton(f, "Interface\\Icons\\INV_Misc_Key_14", T.BTN_KEYS))
      k:SetScript("OnClick", function() altKeys:SetShown(not altKeys:IsShown()) end)
      w.keysButton = k
    end
  end)
  if win.keysButton then altKeys = MakeKeys(win) end
  PortraitButton(win)
  return win
end

local function MakeAltBank()
  return MakeSnapshot("bank", "AltBank")
end

-- A bank never seen: a narrow window with one sentence, where a snapshot of the bank would stand.
local function MakeUnseen()
  local name = ns.PREFIX .. "AltBankUnseen"
  local f = CreateFrame("Frame", name, UIParent)
  f:SetSize(340, 96)
  f:SetFrameStrata("HIGH")
  f:SetToplevel(true)
  f:EnableMouse(true)
  f:SetClampedToScreen(true)
  f:Hide()
  if UISpecialFrames then table.insert(UISpecialFrames, name) end
  St.Window(f, "", BANK_PORTRAIT)
  St.Mute(f)
  f.closeButton:SetScript("OnClick", function() f:Hide() end)
  -- dragged like the bank snapshot, by its place and lock ("altBank")
  f:SetMovable(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function()
    if ns.IsLocked("altBank") then return end
    f.moving = true
    f:StartMoving()
  end)
  f:SetScript("OnDragStop", function()
    if not f.moving then return end
    f.moving = nil
    f:StopMovingOrSizing()
    ns.KeepPlace(f, "altBank", ns.Opt("anchor", "bank"))
    PlaceUnseen(f)
  end)
  f.text = St.Text(f, "GameFontHighlight", St.FAINT)
  f.text:SetPoint("TOPLEFT", f, "TOPLEFT", 24, -40)
  f.text:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -24, 12)
  f.text:SetJustifyH("CENTER")
  f.text:SetJustifyV("MIDDLE")
  return f
end

local function ShowUnseen(key, c, me)
  unseen = unseen or MakeUnseen()
  local f = unseen
  f.char = key
  if me then
    f.title:SetText(T.BANK_TITLE)
    SetIcon(f.portrait, BANK_PORTRAIT)
    f.text:SetText(T.OWN_BANK_UNSEEN)
  else
    f.title:SetText(GREY .. T.F("ALT_BANK_TITLE", ColoredName(c) .. GREY) .. "|r")
    SetClassIcon(f.portrait, c.class)
    local n = ColoredName(c, true)
    f.text:SetText(T.F("ALT_BANK_UNSEEN", n))
  end
  St.ApplyBackground(f)
  local s = ns.Opt("scale", "bank") or 1
  f:SetScale(s > 0 and s or 1)
  f:Show()
  St.FitTitle(f)
  PlaceUnseen(f)
end

-- Shows a part ("bags", "bank") of a character's snapshot in its window.
local function ShowSnapshot(win, key, part)
  local c = Snap.Get(key)
  local me = key == Snap.Me()
  local changed = win.char ~= key
  win.char, win.part = key, part
  win.stamp = part == "bank" and c.bankAt or c.bagsAt
  local f = win.frame
  if me then
    f.title:SetText(T.BANK_TITLE)
    SetIcon(f.portrait, BANK_PORTRAIT)
  else
    f.title:SetText(GREY .. T.F(part == "bank" and "ALT_BANK_TITLE" or "ALT_BAG_TITLE", ColoredName(c) .. GREY) .. "|r")
    SetClassIcon(f.portrait, c.class)
  end
  local box = win.searchBox
  if box.Instructions then box.Instructions:SetText(me and T.SEARCH or T.F("ALT_SEARCH", c.name or "?")) end
  if win:IsShown() then
    win:Relayout()
  else
    win:Open("player")
  end
  if changed and altKeys and win == altBag and altKeys:IsShown() then FillKeys() end
end

-- One snapshot at a time: the one asked for takes the place of the others.
local function HideSnapshots(keep)
  if altBag and altBag ~= keep then altBag:Close() end
  if altBank and altBank ~= keep then altBank:Close() end
  if unseen and unseen ~= keep then unseen:Hide() end
end

local asked
local function ShowAsked()
  local a = asked
  asked = nil
  if a then ShowCharacter(a[1], a[2]) end
end

-- A character's bags or bank. This character's bags are the live bag; its bank is the live bank while
-- the banker is open. A bank with nothing written of it (never seen) says so in a narrow window.
-- The cells of a snapshot are made and moved out of combat only: asked in a fight, it opens when it ends.
function ShowCharacter(key, part)
  local c = Snap.Get(key)
  if not c then return end
  local me = key == Snap.Me()
  if part == "bags" and me then
    if altBag then altBag:Close() end
    ns.bag:Open("player")
    return
  end
  if part ~= "bags" and me and ns.bankOpen then return end
  if InCombatLockdown() then
    asked = { key, part }
    ns.AfterCombat("alts", ShowAsked)
    return
  end
  if part == "bags" then
    altBag = altBag or MakeAltBag()
    HideSnapshots(altBag)
    ShowSnapshot(altBag, key, "bags")
  elseif c.bankAt and next(c.bank or {}) then
    altBank = altBank or MakeAltBank()
    HideSnapshots(altBank)
    ShowSnapshot(altBank, key, "bank")
  else
    HideSnapshots(unseen)
    ShowUnseen(key, c, me)
  end
end
Alts.Show = ShowCharacter

-- The settings window's «Банк» with the banker away: this character's bank as it was last seen, where the
-- bank opens, so that what is set is seen. true when it shows. Never seen, or in a fight: nothing.
local preview
function Alts.BankShown()
  return altBank ~= nil and altBank:IsShown() and altBank.char == Snap.Me() and altBank or nil
end
function Alts.PreviewBank(on)
  if not on then
    if preview and Alts.BankShown() then altBank:Close() end
    preview = nil
    return false
  end
  if Alts.BankShown() then return true end
  local c = Snap.Get(Snap.Me())
  if ns.bankOpen or InCombatLockdown() or not (c and c.bankAt and next(c.bank or {})) then return false end
  ShowCharacter(Snap.Me(), "bank")
  preview = Alts.BankShown() ~= nil
  return preview
end

function Alts.Windows() return altBag, altBank, unseen, altKeys end

---------------------------------------------------------------- the menu of characters
-- How many items of a character the search finds (as a window's search does: name, type, group).
local function MatchCount(key, query)
  local probe, n = { query = query }, 0
  for _, part in ipairs({ "bags", "bank", "keys" }) do
    for _, st in ipairs((Snap.Read(key, part))) do
      if W.Matches(probe, st, W.GroupOfStack(st)) then n = n + (st.count or 1) end
    end
  end
  return n
end

-- One row of the menu: the name in its class colour and the level; while the window searches, how many
-- items each other character has that the search finds (a name with none is grey).
local function RowText(e, query)
  local c = e.c
  local mark = e.me and (CHECK .. " ") or ""
  if query ~= "" and not e.me then
    local n = MatchCount(e.key, query)
    if n == 0 then return mark .. GREY .. (c.name or "?") .. "  0|r" end
    return mark .. ColoredName(c, true) .. "  |cffffffff" .. n .. "|r"
  end
  return mark .. ColoredName(c, true) .. "  " .. GREY .. (c.level or "") .. "|r"
end

local function AskForget(key)
  local c = Snap.Get(key)
  if not c then return end
  local d = StaticPopupDialogs.SHELFCONTROL_FORGET
  d.button1, d.button2 = T.FORGET, T.CANCEL
  local name = ColoredName(c, true)
  StaticPopup_Show("SHELFCONTROL_FORGET", T.F("FORGET_ASK", name), nil, key)
end
Alts.AskForget = AskForget

StaticPopupDialogs.SHELFCONTROL_FORGET = {
  text = "%s",
  button1 = "", button2 = "",
  OnAccept = function(_, key) Snap.Forget(key) end,
  timeout = 0, whileDead = true, hideOnEscape = true,
}

-- The rows of the menu, for the game's menu (rootDescription) or a test's stand-in.
function Alts.FillMenu(root, win)
  root:CreateTitle(T.ALTS_TITLE)
  local query = win and win.query or ""
  for _, e in ipairs(Snap.List()) do
    local key = e.key
    local row = root:CreateButton(RowText(e, query), function() ShowCharacter(key, "bags") end)
    if not e.me then
      row:CreateButton(T.ALTS_INVENTORY, function() ShowCharacter(key, "bags") end)
      row:CreateButton(T.ALTS_BANK, function() ShowCharacter(key, "bank") end)
      row:CreateDivider()
      row:CreateButton(T.ALTS_FORGET, function() AskForget(key) end)
    end
  end
end

local function OpenMenu(owner, win)
  if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
  MenuUtil.CreateContextMenu(owner, function(_, root) Alts.FillMenu(root, win) end)
end

-- Over the portrait of a bag window: a click opens the menu of characters. A small gold arrow on it
-- says it opens something.
function PortraitButton(win)
  local f = win.frame
  local b = CreateFrame("Button", nil, f.top)
  b:SetPoint("TOPLEFT", f.portrait, "TOPLEFT", 2, 0)
  b:SetPoint("BOTTOMRIGHT", f.portrait, "BOTTOMRIGHT", -2, 4)
  b:RegisterForClicks("LeftButtonUp")
  local arrow = b:CreateTexture(nil, "OVERLAY")
  arrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
  arrow:SetSize(16, 16)
  arrow:SetPoint("CENTER", b, "BOTTOMRIGHT", -1, 1)
  b.arrow = arrow
  St.Tooltip(b, T.ALTS_TITLE)
  b:SetScript("OnClick", function(self)
    GameTooltip:Hide()
    ns.Safe("characters", OpenMenu, self, win)
  end)
  win:Draggable(b)
  win.portraitButton = b
  return b
end

---------------------------------------------------------------- a snapshot changed
local function Refresh(w, key)
  if not (w and w:IsShown() and w.char == key) then return end
  local c = Snap.Get(key)
  if not c then return w:Close() end
  local stamp = w.part == "bank" and c.bankAt or c.bagsAt
  if stamp ~= w.stamp then
    w.stamp = stamp
    w:Update()
  else
    w:PaintFooter()
  end
end

-- Game\Snapshot.lua: the record of «key» was written or forgotten.
function ns.SnapshotChanged(key)
  Refresh(altBag, key)
  Refresh(altBank, key)
  if unseen and unseen:IsShown() and unseen.char == key and not Snap.Get(key) then unseen:Hide() end
  if altKeys and altKeys:IsShown() and altBag.char == key then FillKeys() end
end

---------------------------------------------------------------- start
ns.OnStart(function()
  local bag = ns.bag
  -- the chest «Bank»: the first of the bag's round buttons
  local chest = St.RoundButton(bag.frame, CHEST, T.BTN_BANK)
  chest:SetScript("OnClick", function() ToggleBank(Snap.Me()) end)
  bag.bankButton = chest
  table.insert(bag.buttons, 1, chest)
  bag:PlaceButtons()
  PortraitButton(bag)
  GoldList(bag)
  GoldList(ns.bank)
  -- A snapshot stands beside the live windows: put again when one of them opens, closes, moves or grows.
  -- The live bank takes the place of this character's bank as it was.
  local function Again() ns.Safe("alts place", Alts.Place) end
  for _, w in ipairs({ bag, ns.bank }) do
    w.frame:HookScript("OnHide", Again)
    hooksecurefunc(w, "Draw", Again)
    hooksecurefunc(w, "SavePosition", Again)
  end
  bag.frame:HookScript("OnShow", Again)
  ns.bank.frame:HookScript("OnShow", function()
    local me = Snap.Me()
    if altBank and altBank:IsShown() and altBank.char == me then altBank:Close() end
    if unseen and unseen:IsShown() and unseen.char == me then unseen:Hide() end
    Again()
  end)
end)
