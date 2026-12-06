-- Locales: the strings every file reads (ns.L), in the language the player chose.
-- A language is a file of this folder that fills ns.LOCALES.<code>; to add one, copy enUS.lua, list the
-- file in the .toc before this one and name the language below. A missing string shows in English, and a
-- key that no language has shows as the key itself.
local _, ns = ...

-- The languages of the settings list, and how each calls itself.
ns.LANGUAGES = { "enUS", "ruRU" }
ns.LANGUAGE_NAMES = { enUS = "English", ruRU = "\208\160\209\131\209\129\209\129\208\186\208\184\208\185" }   -- «Русский»

local L = {}
setmetatable(L, { __index = function(_, k) return k end })
ns.L = L

-- L.F("ST_SOLD", n, money) = string.format(L.ST_SOLD, n, money)
local function F(key, ...) return string.format(L[key], ...) end

-- Fills ns.L in place (the files keep the table). code: a language of ns.LOCALES, or anything else
-- ("auto", nil) for the game's own language. The windows and the settings pages take their texts when
-- they are built, so a change while the game runs is complete after the interface is reloaded.
function ns.SetLanguage(code)
  if not ns.LOCALES[code] then code = GetLocale and GetLocale() or "enUS" end
  if not ns.LOCALES[code] then code = "enUS" end
  for k in pairs(L) do L[k] = nil end
  for k, v in pairs(ns.LOCALES.enUS) do L[k] = v end
  if code ~= "enUS" then
    for k, v in pairs(ns.LOCALES[code]) do L[k] = v end
  end
  L.F = F
  ns.language = code
end

-- Until the saved settings are read (Core\DB.lua, ns.InitDB): the game's language.
ns.SetLanguage(nil)
