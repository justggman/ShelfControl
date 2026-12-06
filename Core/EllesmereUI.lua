-- EllesmereUI: the two things the add-on takes from EllesmereUI when the player has it. The add-on works
-- the same without it; this is the only file that knows that add-on's names.
--   the font he picked there, as a choice for the numbers on cells (its public function GetFontPath)
--   the currencies he ticked in its bag, as the footer's currencies until he picks his own (its saved
--   data, read only: EllesmereUIDB.chars[character].bagCurrency = { [currency id] = place })
local _, ns = ...
local E = {}
ns.EUI = E

function E.FontPath()
  local eui = EllesmereUI
  if type(eui) ~= "table" or type(eui.GetFontPath) ~= "function" then return nil end
  local ok, path = pcall(eui.GetFontPath)
  return ok and type(path) == "string" and path ~= "" and path or nil
end

-- Currency ids in the order of that bag; nothing when there is no such data.
function E.Currencies()
  local ids = {}
  local db = EllesmereUIDB
  local guid = UnitGUID and UnitGUID("player")
  local char = type(db) == "table" and type(db.chars) == "table" and guid and db.chars[guid]
  local tracked = type(char) == "table" and char.bagCurrency
  if type(tracked) ~= "table" then return ids end
  local list = {}
  for id, place in pairs(tracked) do
    if type(id) == "number" and place then table.insert(list, { id = id, place = tonumber(place) or 0 }) end
  end
  table.sort(list, function(a, b)
    if a.place ~= b.place then return a.place < b.place end
    return a.id < b.id
  end)
  for _, e in ipairs(list) do table.insert(ids, e.id) end
  return ids
end
