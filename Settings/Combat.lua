-- Combat: in a fight the bag must take every click itself, so the tools that lie over it (the pipette,
-- picking an item by a click) stand aside until it ends. Everything else in the settings works in a fight.
--   Combat.On()   a fight is on
local _, ns = ...
local Setup = ns.Setup

local Combat = {}
Setup.Combat = Combat

local fight     -- the game tells of a fight a moment before InCombatLockdown says so

function Combat.On() return (fight or InCombatLockdown()) and true or false end

ns.On("PLAYER_REGEN_DISABLED", function() fight = true; Setup.Refresh() end)
ns.On("PLAYER_REGEN_ENABLED", function() fight = nil; ns.NextFrame("setup", Setup.Refresh) end)
