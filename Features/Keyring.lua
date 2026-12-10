-- Keyring: a small panel above the bag, over its round button: the keys in rows of four, on the game's
-- own item buttons (a click uses the key). It is a part of the bag window: it moves and scales with the
-- bag and closes with it.
local _, ns = ...
local St, Scan, L, T = ns.Style, ns.Scan, ns.Layout, ns.L

local KEY_COLS, KEY_PAD = 4, 8
local keyring

-- Slots of the keyring to show: whole rows of four up to the last key, within the keyring's size.
function ns.KeyringShownSlots()
  local KEY = Scan.KEYRING
  if not KEY then return 0 end
  local total = C_Container.GetContainerNumSlots(KEY) or 0
  if GetKeyRingSize then total = math.min(GetKeyRingSize() or total, total) end
  local last = 0
  for slot = total, 1, -1 do
    if C_Container.GetContainerItemInfo(KEY, slot) then last = slot; break end
  end
  return math.min(math.ceil(last / KEY_COLS) * KEY_COLS, total)
end

-- Places the key slots. Their buttons are made out of combat only (WarmKeyring), like every item button
-- of the bag: in a fight the ones already made are placed, and the rest when it ends.
local function Layout(f)
  local KEY = Scan.KEYRING
  local cell, countSize = ns.Opt("cell"), ns.Opt("countSize")
  local step = cell + L.GAP
  local n = ns.KeyringShownSlots()
  for i = 1, n do
    local h = f.holders[i]
    if not h and InCombatLockdown() then n = i - 1; ns.AfterCombat("keys", ns.RefreshKeyring); break end
    if not h then
      h = CreateFrame("Frame", nil, f)
      h:SetID(KEY)
      h.button = ns.ItemButton(h)
      h.button:SetID(i)
      f.holders[i] = h
    end
    h:SetSize(cell, cell)
    h:ClearAllPoints()
    h:SetPoint("TOPLEFT", f, "TOPLEFT", KEY_PAD + ((i - 1) % KEY_COLS) * step, -KEY_PAD - math.floor((i - 1) / KEY_COLS) * step)
    ns.SizeItemButton(h.button, cell, countSize)
    h:Show()
  end
  for i = n + 1, #f.holders do f.holders[i]:Hide() end
  f.empty:SetShown(n == 0)
  local rows = math.max(1, math.ceil(n / KEY_COLS))
  f:SetSize(2 * KEY_PAD + KEY_COLS * step - L.GAP, 2 * KEY_PAD + rows * step - L.GAP)
end

-- What the key slots show now (also in combat). A free slot is drawn by the game's button itself.
local function Paint(f)
  local KEY = Scan.KEYRING
  for i, h in ipairs(f.holders) do
    if h:IsShown() then
      local info = C_Container.GetContainerItemInfo(KEY, i)
      ns.FillItemButton(h.button, info and info.iconFileID, info and info.stackCount, info and info.quality,
                        info and info.hyperlink, info and info.isLocked)
      ns.NewItemGlow(h.button, false)
    end
  end
end

-- The keys or a setting changed: the slots are placed again and painted.
function ns.RefreshKeyring()
  local f = keyring
  if not f then return end
  Layout(f)
  Paint(f)
end

-- Only what the slots show (a key was picked up or put down).
function ns.RepaintKeyring()
  if keyring and keyring:IsShown() then Paint(keyring) end
end

-- The key buttons are made while there is no fight, before they are needed.
function ns.WarmKeyring()
  if keyring and not InCombatLockdown() then Layout(keyring) end
end

function ns.KeyringShown() return keyring ~= nil and keyring:IsShown() end
function ns.HideKeyring() if keyring then keyring:Hide() end end

function ns.MakeKeyring(bag)
  if not Scan.KEYRING then return end
  local f = CreateFrame("Frame", ns.PREFIX .. "Keys", bag.frame)
  f:SetFrameLevel(bag.frame:GetFrameLevel() + 45)   -- above the bag's border, which reaches over the bag's top edge
  f:EnableMouse(true)
  f:Hide()
  St.Panel(f)
  f.holders = {}
  f.empty = St.Text(f, "GameFontDisableSmall", St.FAINT)
  f.empty:SetPoint("CENTER")
  f.empty:SetText(T.KEYS_EMPTY)
  -- over the title bar, up and to the left of its button; a bag that reaches the top of the screen
  -- leaves no room above it, so the game keeps the strip on the screen
  f:SetPoint("BOTTOMRIGHT", bag.keysButton, "TOPLEFT", -4, 6)
  f:SetClampedToScreen(true)
  f:SetScript("OnShow", function() ns.Safe("keys", ns.RefreshKeyring) end)
  keyring = f
  ns.keyring = f
end

-- The round button, and the game's own keyring key: the keys open with the bag.
function ns.ToggleKeyring()
  local k, bag = keyring, ns.bag
  if not (k and bag) then return end
  if not bag:IsShown() then
    bag:Open("player")
    k:Show()
  else
    k:SetShown(not k:IsShown())
  end
  if k:IsShown() then bag.bagSlots:Hide() end   -- one strip over the bag at a time
end
