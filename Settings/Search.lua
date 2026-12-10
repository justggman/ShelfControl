-- Search: «Найти настройку» of the header. A word is looked for in every setting of the catalog: its
-- name, the names of its choices and what its tooltip tells. The tabs show how many each has, the page
-- of the first one opens (the open page stays when it has one), a found row is filled and the word in
-- its name is gold. Nothing found: a page of one line that sends the word on to «Сортировка».
--   Search.Typed(window, text)     the player typed in the box
--   Search.Clear(window)           no search any more (the window closed)
--   Search.Found(setting)          the search found this setting
--   Search.Gold(text)              the text with the word in gold
--   Search.Text()                  the word as it was typed
--   Search.Opened(page)            a tab's page was opened: its found rows are unfolded and in view
local _, ns = ...
local Kit, Setup = ns.UIKit, ns.Setup
local T = ns.L
local Catalog = Setup.Catalog

local Search = {}
Setup.Search = Search

local typed           -- the word as the player typed it; nil: no search
local word            -- the same in small letters
local found = {}      -- setting id -> true

local function Has(text)
  return text ~= nil and ns.Lower(text):find(word, 1, true) ~= nil
end

local function Matches(s)
  if Has(s:Name()) then return true end
  for _, c in ipairs(s.choices or {}) do
    if Has(Catalog.ChoiceText(c)) then return true end
  end
  for _, key in ipairs(s.tip or {}) do
    if Has(T[key]) then return true end
  end
  return false
end

-- The settings that have the word, counted by tab.
local function Look()
  local hits = {}
  found = {}
  for _, s in ipairs(Catalog.list) do
    if s.tab and s:Shown() and Matches(s) then
      found[s.id] = true
      hits[s.tab] = (hits[s.tab] or 0) + 1
    end
  end
  return hits
end

function Search.Text() return typed end
function Search.Found(s) return found[s.id] == true end

function Search.Gold(text)
  if not word then return text end
  local from, to = ns.Lower(text):find(word, 1, true)
  if not from then return text end
  local c = Kit.C.picked
  return ("%s|cff%02x%02x%02x%s|r%s"):format(text:sub(1, from - 1), c[1] * 255, c[2] * 255, c[3] * 255,
                                               text:sub(from, to), text:sub(to + 1))
end

-- The page that stands in place of the tab's page now: what a search with nothing found says.
function Search.Cover(window)
  if not typed or next(window.hits or {}) then return nil end
  window.notFound = window.notFound or Setup.NotFoundPage:New(window)
  return window.notFound
end

function Search.Typed(window, text)
  Setup.Pipette.Stop(window)
  text = strtrim(text or "")
  typed = text ~= "" and text or nil
  word = typed and ns.Lower(typed)
  if not typed then
    found, window.hits = {}, nil
    return window:Cover(nil)
  end
  local hits = Look()
  window.hits = hits
  if not next(hits) then return window:Cover(Search.Cover(window)) end
  local tab = window.tab
  if not hits[tab] then
    for _, t in ipairs(Setup.TABS) do
      if hits[t.id] then tab = t.id; break end
    end
  end
  window:Select(tab)
end

function Search.Clear(window)
  typed, word, found = nil, nil, {}
  window.hits = nil
  window.header:ClearSearch()
  if window.cover and window.cover == window.notFound then window:Cover(nil) end
end

function Search.Opened(page)
  if not typed or not page.tab then return end
  local first
  for _, s in ipairs(Catalog.Of(page.tab.id)) do
    if found[s.id] then
      local row, outer = page:Unfold(s.id)
      first = first or (row and outer)
    end
  end
  if first then page:Reveal(first) end
end
