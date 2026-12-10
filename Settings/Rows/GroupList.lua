-- GroupList: the rows of sections and groups in «Группы» - a tick (shown on the bag or not), the name,
-- how many things it holds now and what it catches in a few words. The pointer on a row lights the group
-- on the bag; a click opens its page; a row dragged onto another takes its place (a group dropped on a
-- section goes into that section).
--   local list = Rows.GroupList:New(body, { onOpen(entry), onFold(entry) })
--   local rows = list:Show({ GroupList.Pinned(), GroupList.Section(id, folded), GroupList.Group(id), ... })
--   -> the rows in use. «Pinned» stands above the sections and is not dragged.
local _, ns = ...
local Kit, Setup, G, T = ns.UIKit, ns.Setup, ns.Groups, ns.L
local C, S = Kit.C, Kit.S
local Rows = Setup.Rows

local H, CHECK_X, NAME_X, INDENT = 24, 20, 42, 14

---------------------------------------------------------------- one row
local Row = ns.Class(Kit.Widget)

local function Grip(f)
  local lines = {}
  for i = 1, 3 do lines[i] = Kit.Rect(f, 3, 6 + i * 3, 10, 1, C.mute) end
  return lines
end

function Row:Init(parent, list)
  Kit.Widget.Init(self, parent, "Button")
  self.list = list
  local f = self.frame
  f:SetHeight(H)
  self.glow = Kit.Fill(f, C.rowHover, "BACKGROUND")
  self.glow:Hide()
  Kit.EdgeLine(f, "BOTTOM", C.line)
  self.grip = Grip(f)
  self.fold = Kit.Widget:New(f, "Button")
  self.fold.frame:SetSize(16, H)
  self.fold.frame:SetPoint("LEFT", 0, 0)
  self.arrow = Kit.Arrow(self.fold.frame)
  self.arrow:SetPoint("CENTER", 0, 0)
  self.fold.frame:SetScript("OnClick", function() list.opts.onFold(self.entry) end)
  self.check = Kit.Check:New(f, { onChange = function(on) list:Tick(self.entry, on) end })
  self.check:Point("LEFT", f, "LEFT", CHECK_X, 0)
  self.check:Tip(function() return self.entry.locked and self.entry.name end,
                 function() return self.entry.locked end)
  self.name = Kit.Text(f, 12, C.text)
  self.count = Kit.Text(f, 12, C.title)
  self.count:SetJustifyH("RIGHT")
  self.line = Kit.Text(f, 11, C.dim)
  self.more = Kit.Text(f, 12, C.dim)
  self.more:SetText("›")
  self.more:SetPoint("RIGHT", -4, 0)
  -- where a dragged row would land
  self.mark = f:CreateTexture(nil, "OVERLAY")
  self.mark:SetHeight(2)
  Kit.SetColor(self.mark, C.picked)
  self.mark:Hide()

  local function Hovered()
    local over = f:IsVisible() and f:IsMouseOver()
    self.glow:SetShown(over)
    if list.drag then return end
    local kind = self.entry.kind
    if over and kind == "p" then
      Setup.Highlight.Show("pins")
    elseif over then
      Setup.Highlight.Show("groups", kind == "s" and { section = self.entry.id } or { group = self.entry.id })
    else
      Setup.Highlight.Clear()
    end
  end
  self:OnHover(Hovered)
  self:Tip(function() return self.cut and self.entry.name end, function() return self.cut and self.entry.line end)
  self.check:OnHover(Hovered)
  self.fold:OnHover(Hovered)
  f:SetScript("OnClick", function() list.opts.onOpen(self.entry) end)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function() list:DragStart(self) end)
  f:SetScript("OnDragStop", function() list:DragStop() end)
  f:SetScript("OnHide", function() if list.drag == self then list:DragStop(true) end end)
end

function Row:Set(entry)
  self.entry = entry
  local section = entry.kind == "s"
  for _, line in ipairs(self.grip) do line:SetShown(entry.kind == "g") end
  self.fold:SetShown(section and entry.folded ~= nil)
  self.arrow:Turn(not entry.folded)
  self.check:SetChecked(entry.on)
  self.check:SetPale(entry.locked ~= nil)
  self.name:SetText(entry.name)
  Kit.SetColor(self.name, entry.kind ~= "g" and C.title or C.text, entry.on and 1 or 0.6)
  self.count:SetText(entry.count)
  Kit.SetColor(self.count, entry.count > 0 and C.title or C.mute)
  self.line:SetText(entry.line or "")
  self.cut = false
  self:Mark(nil)
  self.frame:SetAlpha(1)
end

-- side: "TOP" or "BOTTOM" - the edge a dragged row would land at; nil: none.
function Row:Mark(side)
  self.mark:SetShown(side ~= nil)
  if not side then return end
  self.mark:ClearAllPoints()
  self.mark:SetPoint(side .. "LEFT", self.frame, side .. "LEFT", 0, 0)
  self.mark:SetPoint(side .. "RIGHT", self.frame, side .. "RIGHT", 0, 0)
end

function Row:Fit(width)
  local f = self.frame
  local x = NAME_X + (self.entry.kind == "g" and INDENT or 0)
  local wide = width >= 380
  local mid = wide and math.floor(width * 0.46) or (width - 18)
  self.name:ClearAllPoints()
  self.name:SetPoint("LEFT", f, "LEFT", x, 0)
  self.name:SetWidth(mid - 30 - x)
  self.count:ClearAllPoints()
  self.count:SetPoint("RIGHT", f, "LEFT", mid, 0)
  self.count:SetWidth(28)
  self.line:SetShown(wide)
  if wide then
    self.line:ClearAllPoints()
    self.line:SetPoint("LEFT", f, "LEFT", mid + 10, 0)
    self.line:SetWidth(width - mid - 10 - 18)
    self:FitLine(width - mid - 10 - 18)
  end
  return H
end

-- The line says as many of the ways as its place holds, then how many more there are; the pointer on
-- the row says them all.
function Row:FitLine(width)
  local entry, fs = self.entry, self.line
  local parts = entry.parts or { entry.line or "" }
  self.cut = false
  for keep = #parts, 1, -1 do
    local text = table.concat(parts, ", ", 1, keep)
    if keep < #parts then text = T.SET_SUM_MORE:format(text, #parts - keep) end
    fs:SetText(text)
    if fs:GetStringWidth() <= width then return end
    self.cut = true
  end
  fs:SetText(entry.short or "")
end

---------------------------------------------------------------- the list
local List = ns.Class()
Rows.GroupList = List

function List:Init(body, opts)
  self.body, self.opts, self.pool, self.rows = body, opts, {}, {}
  -- while a row is dragged: which row the pointer is on
  self.watch = CreateFrame("Frame", nil, body)
  self.watch:Hide()
  self.watch:SetScript("OnUpdate", function() self:DragOver() end)
end

function List.Section(id, folded)
  local on = ns.SectionOn(id)
  return { key = "s:" .. id, kind = "s", id = id, name = G.SectionName(id), on = on, folded = folded,
           count = Setup.GroupsModel.SectionCount(id), line = T.SET_GROUPS_N:format(#ns.SectionGroups(id)),
           locked = id == G.SectionOf(G.MISC) and T.SET_MISC_STAYS or nil }
end

function List.Group(id)
  local Model = Setup.GroupsModel
  local on = G.IsOn(id)
  local parts = on and Model.Parts(id) or nil
  return { key = "g:" .. id, kind = "g", id = id, name = G.GroupName(id), on = on,
           count = Model.Count(id), line = Model.Line(id), parts = parts,
           short = on and T.SET_SUM_RULES:format(#parts) or T.SET_GROUP_HIDDEN,
           locked = id == G.MISC and T.SET_MISC_STAYS or nil }
end

-- «Pinned»: shown or not is the setting «pins» of the bag.
function List.Pinned()
  local Model, id = Setup.GroupsModel, G.PINNED
  local parts = Model.Parts(id)
  return { key = "p:" .. id, kind = "p", id = id, name = G.GroupName(id), on = ns.Opt("pins") == true,
           count = Model.Count(id), line = Model.Line(id), parts = parts, short = T.SET_SUM_RULES:format(#parts) }
end

-- Draws the entries; -> the rows that show them, in their order.
function List:Show(entries)
  self.rows = {}
  for i, entry in ipairs(entries) do
    local row = self.pool[i]
    if not row then
      row = Row:New(self.body, self)
      self.pool[i] = row
    end
    row:Set(entry)
    row.at = i
    self.rows[i] = row
  end
  for i = #entries + 1, #self.pool do self.pool[i]:SetShown(false) end
  return self.rows
end

function List:Tick(entry, on)
  if entry.kind == "p" then
    Setup.Catalog.Get("pins"):Set(on)
  elseif entry.kind == "s" then
    ns.SetSectionOn(entry.id, on)
  else
    ns.SetGroupOn(entry.id, on)
  end
  Setup.Refresh()
end

---------------------------------------------------------------- dragging a row
function List:DragStart(row)
  if Setup.Combat.On() or row.entry.kind == "p" then return end
  self.drag, self.onto = row, nil
  row.frame:SetAlpha(0.5)
  Setup.Highlight.Clear()
  self.watch:Show()
end

function List:DragOver()
  local drag, onto = self.drag, nil
  for _, row in ipairs(self.rows) do
    if row ~= drag and row:IsShown() and row.frame:IsMouseOver() and ns.CanMoveRow(drag.entry.key, row.entry.key, true) then
      onto = row
    end
  end
  if onto == self.onto then return end
  if self.onto then self.onto:Mark(nil) end
  self.onto = onto
  -- it lands after the row when it goes down the list, before it when it goes up
  if onto then onto:Mark(onto.at > drag.at and "BOTTOM" or "TOP") end
end

function List:DragStop(cancel)
  local drag, onto = self.drag, self.onto
  if not drag then return end
  self.drag, self.onto = nil, nil
  self.watch:Hide()
  drag.frame:SetAlpha(1)
  if onto then onto:Mark(nil) end
  if onto and not cancel then
    ns.MoveRow(drag.entry.key, onto.entry.key, true)
    Setup.Refresh()
  end
end
