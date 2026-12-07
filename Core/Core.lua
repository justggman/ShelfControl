-- Core: the namespace every file shares, chat, events, start-up, the slash command.
-- A bag add-on of its own: it needs no other add-on.
local ADDON, ns = ...
local L = ns.L
ns.ADDON = ADDON
-- Prefix of global frame names; the saved variable names are in the .toc.
ns.PREFIX = "ShelfControl"

-- Bag add-ons that take over the same windows. While one of them is loaded this add-on intercepts
-- nothing and says so once in chat. { folder, name in the AddOns list }
ns.CONFLICTS = {
  { "EllesmereUIBags", "EllesmereUI Bags" },
  { "Baganator", "Baganator" },
  { "Bagnon", "Bagnon" },
  { "AdiBags", "AdiBags" },
  { "ArkInventory", "ArkInventory" },
  { "BetterBags", "BetterBags" },
  { "Combuctor", "Combuctor" },
  { "Inventorian", "Inventorian" },
  { "LiteBag", "LiteBag" },
  { "Sorted", "Sorted" },
  { "GudaBags", "GudaBags" },
  { "Bagnonium", "Bagnonium" },
  { "cargBags_Nivaya", "cargBags Nivaya" },
}

local function AddOnLoaded(name)
  if C_AddOns and C_AddOns.IsAddOnLoaded then return C_AddOns.IsAddOnLoaded(name) end
  if IsAddOnLoaded then return IsAddOnLoaded(name) end
  return false
end

function ns.FindConflict()
  for _, c in ipairs(ns.CONFLICTS) do
    if AddOnLoaded(c[1]) then return c[1], c[2] end
  end
end

---------------------------------------------------------------- chat
-- Chat: the result of something the player asked for (a sale, a group moved), and this add-on's notices.
function ns.Print(msg)
  local text = "|cffffd100" .. L.NAME .. ":|r " .. msg
  if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then DEFAULT_CHAT_FRAME:AddMessage(text) else print(text) end
end

-- A refusal ("not now", "nothing to do") is said where the game says its own: the red line at the top.
function ns.Fail(msg)
  if UIErrorsFrame and UIErrorsFrame.AddMessage then UIErrorsFrame:AddMessage(msg, 1, 0.1, 0.1) else ns.Print(msg) end
end

-- Own errors are written to chat once per message instead of vanishing (the game hides add-on errors).
local reported = {}
function ns.Safe(label, fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then
    local key = label .. tostring(err)
    if not reported[key] then
      reported[key] = true
      ns.Print(L.F("CHAT_ERROR", label, tostring(err)))
    end
  end
  return ok
end

---------------------------------------------------------------- events
local frame = CreateFrame("Frame")
local handlers = {}
function ns.On(event, fn)
  if not handlers[event] then
    handlers[event] = {}
    pcall(frame.RegisterEvent, frame, event)   -- an event this client lacks must not stop the load
  end
  table.insert(handlers[event], fn)
end
frame:SetScript("OnEvent", function(_, event, ...)
  local list = handlers[event]
  if not list then return end
  for i = 1, #list do ns.Safe(event, list[i], event, ...) end
end)

-- Runs fn once on the next frame (several requests in one frame run it once).
local pending, ticker = {}, CreateFrame("Frame")
ticker:Hide()
ticker:SetScript("OnUpdate", function(self)
  self:Hide()
  local list = pending
  pending = {}
  for fn, label in pairs(list) do ns.Safe(label, fn) end
end)
function ns.NextFrame(label, fn)
  pending[fn] = label
  ticker:Show()
end

-- Work that moves protected buttons waits for the end of combat.
local afterCombat = {}
function ns.AfterCombat(label, fn)
  if not InCombatLockdown() then return ns.Safe(label, fn) end
  afterCombat[fn] = label
end
ns.On("PLAYER_REGEN_ENABLED", function()
  local list = afterCombat
  afterCombat = {}
  for fn, label in pairs(list) do ns.Safe(label, fn) end
end)

---------------------------------------------------------------- start-up
-- ADDON_LOADED: the saved data is here; what needs it before the windows exist (the language, the
-- settings section) runs now.
ns.On("ADDON_LOADED", function(_, name)
  if name ~= ADDON then return end
  ns.InitDB()
end)

-- PLAYER_LOGIN: every add-on has loaded, so a conflicting one is known by now.
ns.On("PLAYER_LOGIN", function()
  if not ns.db then ns.InitDB() end
  local _, shown = ns.FindConflict()
  if shown then
    ns.active = false
    ns.Print(L.F("CHAT_CONFLICT", shown, shown))
    return
  end
  ns.active = true
  for _, fn in ipairs(ns.startup or {}) do ns.Safe("start", fn) end
end)

-- Modules add their start-up work here; it runs only when no other bag add-on is loaded.
function ns.OnStart(fn)
  ns.startup = ns.startup or {}
  table.insert(ns.startup, fn)
end

SLASH_SHELFCONTROL1 = "/shelf"
SlashCmdList.SHELFCONTROL = function(arg)
  arg = (arg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if arg == "bag" or arg == "bags" then
    if not ns.active then
      local _, shown = ns.FindConflict()
      ns.Print(L.F("CHAT_OFF", shown or "?"))
    elseif ns.bag then
      ns.bag:Toggle("player")
    end
    return
  end
  if arg == "help" or arg == "?" then ns.Print(L.CHAT_HELP); return end
  if arg == "perf" then ns.PrintPerf(); return end
  if arg == "debug" then ns.PrintDebug(); return end
  if ns.OpenSettings then ns.OpenSettings() end
end

-- /shelf perf: what the last layout of every window cost (UI\Window.lua measures each one), so
-- that «the bag is slow» is a number.
function ns.PrintPerf()
  local any = false
  for _, w in ipairs(ns.windows or {}) do
    local p = w.perf
    if p then
      any = true
      ns.Print(L.F("CHAT_PERF", w.opts.title, p.items, p.scan + p.layout + p.draw, p.scan, p.layout, p.draw))
    end
  end
  if not any then ns.Print(L.CHAT_PERF_NONE) end
end

-- /shelf debug: what grouping sees right now, so an unmerged bag in the game names its cause at once.
function ns.PrintDebug()
  local handNames = { bank = L.HAND_BANK, trade = L.HAND_TRADE, mail = L.HAND_MAIL, auction = L.HAND_AUCTION }
  local by = ns.HandingBy and ns.HandingBy() or nil
  local bag = ns.bag
  local stacks = bag and bag.stacks and #bag.stacks or 0
  local units = bag and bag.units and #bag.units or 0
  ns.Print(L.F("CHAT_DEBUG",
    ns.Opt("merge") and L.DBG_ON or L.DBG_OFF,
    (ns.MergeNow and ns.MergeNow()) and L.DBG_YES or L.DBG_NO,
    (by and handNames[by]) or L.DBG_NONE,
    stacks, units,
    (bag and bag.pending) and L.DBG_YES or L.DBG_NO,
    (InCombatLockdown and InCombatLockdown()) and L.DBG_YES or L.DBG_NO))
end
