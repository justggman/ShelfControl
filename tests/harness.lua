-- Loader of the add-on's files that hold its rules (groups, layout, stock, bag types, saved data) in
-- Lua 5.1 outside the game, for tests\run_test.py. Of the game only what those files touch while they
-- load is here: a frame that takes any call, the slash command table, the locale. Nothing of the game is
-- imitated: what needs the game (windows, item buttons, events) is checked in wow-ui-sim (tests\sim).
local addonDir, tocName, pure = ...

local Any = setmetatable({}, { __index = function() return function() end end })
function CreateFrame() return Any end
SlashCmdList = {}
locale = "enUS"
function GetLocale() return locale end

-- The files are loaded in the order the .toc lists them, as the client does; of them, the ones named
-- in «pure» (a list separated by spaces).
local wanted = {}
for name in pure:gmatch("%S+") do wanted[name] = true end
addonNS = {}
loaded = {}
function LoadAddon()
  for line in io.lines(addonDir .. "\\" .. tocName) do
    line = line:gsub("^\239\187\191", ""):gsub("%s+$", "")
    if line:match("%.lua$") and not line:match("^#") and wanted[line] then
      local chunk = assert(loadfile(addonDir .. "\\" .. line))
      chunk((tocName:gsub("%.toc$", "")), addonNS)
      loaded[#loaded + 1] = line
    end
  end
end
