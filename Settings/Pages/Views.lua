-- A tab that is several pages deep: a list, and the page of one thing of the list with a way back
-- («Группы»: all groups -> one group). The tab is one page of the window; what it shows now is a view.
--   local Groups = ns.Class(Setup.ViewsPage);  Groups.HOME = "list";  Groups.KINDS = { list = List, group = Group }
--   page:Go("group", id)     opens a view at a thing; page:Go() goes home
-- A view is a child of Setup.View:
--   function Group:Build()        self:Add(row, gap) for each row, once
--   function Group:Valid(target)  false: the thing is no more, the tab goes home
--   function Group:Opened(target) the view was gone to (not: drawn again)
--   function Group:Prepare()      before every draw; may set self.rows anew (a list of changing length)
--   function Group:Drawn(fresh)   after every draw; fresh: the first one since it was gone to
--   function Group:Title() / Phrase() / Action() / Back()   as of a page
local _, ns = ...
local Setup, T = ns.Setup, ns.L

---------------------------------------------------------------- a view
local View = ns.Class()
Setup.View = View

function View:Init(page)
  self.page, self.rows = page, {}
end

function View:Body() return self.page:Body() end

function View:Add(row, gap)
  row.gap = gap or 0
  self.rows[#self.rows + 1] = row
  return row
end

function View:Go(name, target) self.page:Go(name, target) end

function View:Build() end
function View:Valid() return true end
function View:Prepare() end
function View:Opened() end
function View:Drawn() end
function View:Title() return T[self.page.tab.name] end
function View:Phrase() return nil end
function View:Action() return nil end
function View:Back() return nil end

---------------------------------------------------------------- the page of views
local Views = ns.Class(Setup.Page)
Setup.ViewsPage = Views

function Views:Init(window, tab)
  Setup.Page.Init(self, window, tab)
  self.views, self.at, self.all = {}, self.HOME, {}
end

function Views:ViewOf(name)
  local view = self.views[name]
  if not view then
    view = self.KINDS[name]:New(self)
    self.views[name] = view
    view:Build()
  end
  return view
end

function Views:Go(name, target)
  self.at, self.target, self.fresh = name or self.HOME, target, true
  Setup.Refresh()
end

function Views:Title() return self.view:Title() end
function Views:Phrase() return self.view:Phrase() end
function Views:Action() return self.view:Action() end
function Views:Back() return self.view:Back() end

function Views:Refresh()
  local view = self:ViewOf(self.at)
  if not view:Valid(self.target) then
    self.at, self.target, self.fresh = self.HOME, nil, true
    view = self:ViewOf(self.at)
  end
  local fresh = self.fresh
  self.fresh = nil
  self.view, view.target = view, self.target
  if fresh then view:Opened(self.target) end
  view:Prepare()
  -- the view's own rows come; the rows of whatever was shown before go away (a row that stays is not
  -- hidden even for a moment: a box being typed in would lose the keyboard)
  local now = {}
  for _, row in ipairs(view.rows) do now[row] = true end
  for row in pairs(self.all) do
    if not now[row] then row:SetShown(false) end
  end
  self.rows = view.rows
  for _, row in ipairs(self.rows) do
    self.all[row] = true
    row:SetShown(true)
  end
  Setup.Page.Refresh(self)
  if fresh then self.scroll:ScrollTo(0) end
  view:Drawn(fresh)
end
