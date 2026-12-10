-- Combat: in a fight the game lets nothing in a window move or change size, so most settings take
-- effect when it ends (ns.OnSettingChanged). Until then the window shows both: what is chosen and what
-- the bag still has.
--   Combat.On()              a fight is on
--   Combat.Active(setting)   the value the bag has now, the key of why it is not the chosen one (or nil)
local _, ns = ...
local Setup = ns.Setup

local Combat = {}
Setup.Combat = Combat

local fight     -- the game tells of a fight a moment before it locks the windows
local held      -- setting id -> its value when the fight began

function Combat.On() return (fight or InCombatLockdown()) and true or false end

function Combat.Active(setting)
  local value, why = setting:Forced()
  if why then return value, why end
  if held and not setting.now and Combat.On() then
    local was = held[setting.id]
    if was ~= nil and not Setup.Catalog.Same(was, setting:Get()) then return was, "SET_AFTER_COMBAT" end
  end
  return setting:Get(), nil
end

function Combat.Begin()
  fight, held = true, {}
  for _, s in ipairs(Setup.Catalog.list) do
    if not s.now then held[s.id] = s:Get() end
  end
  Setup.Refresh()
end

function Combat.End()
  fight, held = nil, nil
  -- the windows are laid out by the same event: the settings are drawn once that is done
  ns.NextFrame("setup", Setup.Refresh)
end

ns.On("PLAYER_REGEN_DISABLED", Combat.Begin)
ns.On("PLAYER_REGEN_ENABLED", Combat.End)
