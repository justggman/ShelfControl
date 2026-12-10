-- What the window shows when «Найти настройку» found nothing: one line, and the way on - the word may
-- be a thing of the bag, and where a thing goes is asked in «Сортировка».
local _, ns = ...
local Setup, T = ns.Setup, ns.L
local Rows = Setup.Rows

local NotFound = ns.Class(Setup.Page)
Setup.NotFoundPage = NotFound

function NotFound:Title() return T.SET_SEARCH end

function NotFound:Build()
  self.note = self:Add(Rows.Note:New(self:Body(), {
    text = function() return T.SET_SEARCH_NONE:format(Setup.Search.Text() or "") end,
    button = function() return T.SET_SEARCH_SORTING:format(Setup.Search.Text() or "") end,
    onClick = function()
      local word = Setup.Search.Text()
      Setup.Search.Clear(self.window)
      Setup.SortingPage.Ask(word)
    end }))
end
