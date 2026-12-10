-- Picker: while a page of the settings asks the player to point at something on the bag, a click there
-- chooses it instead of using it.
--   Picker.Start(owner, { onPick(hit), tip })   hit: { kind = "item", itemID, stack, win }
--   Picker.Stop(owner)                          only the one who started it stops it
-- tip: the green line under the item's tooltip («Щелчок: показать в «Сортировке»»).
-- Out of a fight a sheet lies over the cells of every window and takes the click. In a fight the cells
-- must go on working (a potion is a click away), so the sheet is gone and Shift + a click chooses.
local _, ns = ...
local Setup = ns.Setup

local Picker = {}
Setup.Picker = Picker

local want            -- { owner, onPick, tip } while somebody is choosing
local sheets = {}     -- window -> the sheets over its parts
local LEVEL = 60      -- above the cells and what they draw over themselves

---------------------------------------------------------------- what is under the pointer
-- The stack a cell of the window shows.
local function StackOf(win, holder)
  return win.byKey and win.byKey[holder:GetID() .. ":" .. holder.button:GetID()] or nil
end

function Picker.HitOf(win, holder)
  local st = StackOf(win, holder)
  local id = st and st.itemID or (holder.cell and holder.cell.itemID)
  if not id then return nil end
  return { kind = "item", itemID = id, stack = st, win = win, frame = holder }
end

local function Under(win)
  for _, h in ipairs(win.pool) do
    if h.cell and h:IsShown() and h:IsMouseOver() then return Picker.HitOf(win, h) end
  end
end

function Picker.Pick(hit)
  if want and hit and want.onPick then ns.Safe("settings", want.onPick, hit) end
end

---------------------------------------------------------------- the sheet
local function Tooltip(hit)
  local st = hit.stack
  GameTooltip:SetOwner(hit.frame, "ANCHOR_RIGHT")
  GameTooltip:SetHyperlink(st and st.link or ("item:" .. hit.itemID))
  if want.tip then GameTooltip:AddLine(want.tip, 0.1, 1, 0.1) end
  GameTooltip:Show()
end

local function NewSheet(win, over)
  local f = CreateFrame("Button", nil, win.frame)
  f:SetAllPoints(over)
  f:SetFrameLevel(win.frame:GetFrameLevel() + LEVEL)
  f:RegisterForClicks("LeftButtonUp")
  f.veil = true      -- it covers the cells on purpose
  f:SetScript("OnClick", function() Picker.Pick(Under(win)) end)
  -- the tooltip follows the pointer from cell to cell
  f:SetScript("OnUpdate", function(sheet)
    if not sheet:IsMouseOver() then return end
    local hit = Under(win)
    local frame = hit and hit.frame or nil
    if frame == sheet.at then return end
    sheet.at = frame
    if hit then ns.Safe("settings", Tooltip, hit) else GameTooltip:Hide() end
  end)
  f:SetScript("OnLeave", function(sheet)
    sheet.at = nil
    GameTooltip:Hide()
  end)
  f:SetScript("OnHide", function(sheet) sheet.at = nil end)
  f:Hide()
  return f
end

local function Sheets(win)
  local list = sheets[win]
  if not list then
    list = {}
    for _, over in ipairs({ win.scroll, win.pinsFrame }) do list[#list + 1] = NewSheet(win, over) end
    sheets[win] = list
  end
  return list
end

-- The sheets lie where somebody is choosing and no fight is on.
local function Lay()
  local on = want ~= nil and not Setup.Combat.On()
  if not on and not next(sheets) then return end
  for _, win in ipairs(ns.AllWindows()) do
    for _, sheet in ipairs(on and Sheets(win) or sheets[win] or {}) do sheet:SetShown(on) end
  end
end

---------------------------------------------------------------- on and off
function Picker.Start(owner, opts)
  want = { owner = owner, onPick = opts.onPick, tip = opts.tip }
  Lay()
end

function Picker.Stop(owner)
  if not want or want.owner ~= owner then return end
  want = nil
  Lay()
end

function Picker.On(owner) return want ~= nil and (owner == nil or want.owner == owner) end

ns.On("PLAYER_REGEN_DISABLED", Lay)
ns.On("PLAYER_REGEN_ENABLED", function() ns.NextFrame("picker", Lay) end)

-- In a fight: Shift + a click on an item. The click is the game's too (it may ask how many to take from
-- the stack): that question is put away.
ns.On("GLOBAL_MOUSE_DOWN", function(_, button)
  if not want or button ~= "LeftButton" or not IsShiftKeyDown() or not Setup.Combat.On() then return end
  for _, win in ipairs(ns.AllWindows()) do
    local over = win.over
    if over and over.kind == "item" and over.frame and win.frame:IsShown() then
      local hit = Picker.HitOf(win, over.frame)
      ns.NextFrame("picker pick", function()
        if StackSplitFrame and StackSplitFrame:IsShown() then StackSplitFrame:Hide() end
        Picker.Pick(hit)
      end)
      return
    end
  end
end)
