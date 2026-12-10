-- Field: a box to type in.
--   Kit.Field:New(parent, { hint, search, onTyped, onCommit, onEnter, max })
-- hint: the pale words shown while it is empty; search: a magnifier at the left and a «×» that clears it;
-- onTyped(text) at every letter; onCommit(text) at Enter or when the box is left (Escape puts the old text
-- back and tells nobody). onEnter(text): at Enter only, before onCommit.
local _, ns = ...
local Kit = ns.UIKit
local C, S = Kit.C, Kit.S

local Field = ns.Class(Kit.Widget)
Kit.Field = Field

-- The game leaves the keyboard in a box until Enter or Escape: a click elsewhere would not give it back
-- and the player's keys would go on being typed. So a click outside the box that has the keyboard takes
-- it away.
local focused
ns.On("GLOBAL_MOUSE_DOWN", function()
  if focused and not focused.frame:IsMouseOver() then focused.frame:ClearFocus() end
end)

-- The game's own magnifier of its search boxes.
local function Magnifier(frame)
  local icon = frame:CreateTexture(nil, "ARTWORK")
  icon:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
  icon:SetSize(14, 14)
  icon:SetPoint("LEFT", 5, -2)
  icon:SetVertexColor(C.fieldEdge[1], C.fieldEdge[2], C.fieldEdge[3])
end

function Field:Init(parent, opts)
  Kit.Widget.Init(self, parent, "EditBox")
  opts = opts or {}
  self.onTyped, self.onCommit, self.kept = opts.onTyped, opts.onCommit, ""
  local f = self.frame
  f:SetHeight(S.CONTROL)
  f:SetAutoFocus(false)
  f:SetFontObject(Kit.Font(12))
  f:SetTextColor(C.text[1], C.text[2], C.text[3])
  f:SetJustifyH("LEFT")
  if opts.max then f:SetMaxLetters(opts.max) end
  local left = opts.search and 22 or 7
  f:SetTextInsets(left, opts.search and 18 or 7, 0, 0)
  Kit.Fill(f, C.well)
  self.border = Kit.Border(f, C.line)
  self.hint = Kit.Text(f, 12, C.mute)
  self.hint:SetPoint("LEFT", left, 0)
  self.hint:SetPoint("RIGHT", -4, 0)
  self.hint:SetText(opts.hint or "")
  if opts.search then
    Magnifier(f)
    self.clear = CreateFrame("Button", nil, f)
    self.clear:SetSize(16, S.CONTROL)
    self.clear:SetPoint("RIGHT", -1, 0)
    local x = Kit.Text(self.clear, 14, C.dim)
    x:SetPoint("CENTER", 0, 1)
    x:SetText("\195\151")   -- «×»
    self.clear:SetScript("OnClick", function()
      self:SetText("")
      f:ClearFocus()
      self:Typed()
    end)
  end

  f:SetScript("OnEnterPressed", function()
    if opts.onEnter then ns.Safe("settings", opts.onEnter, self:Text()) end
    self:Commit()
    f:ClearFocus()
  end)
  f:SetScript("OnEscapePressed", function()
    f:SetText(self.kept)
    f:ClearFocus()
    self:Typed()
  end)
  f:SetScript("OnEditFocusGained", function() focused = self; self:Paint() end)
  f:SetScript("OnEditFocusLost", function()
    if focused == self then focused = nil end
    self:Commit()
    self:Paint()
  end)
  f:SetScript("OnTextChanged", function(_, byUser)
    self:Paint()
    if byUser then self:Typed() end
  end)
  self:Paint()
end

function Field:Text() return self.frame:GetText() or "" end

-- Puts a text in the box without telling anybody (the box shows what is so).
function Field:SetText(text)
  self.kept = text or ""
  self.frame:SetText(self.kept)
  self.frame:SetCursorPosition(0)
  self:Paint()
end

function Field:Typed()
  if self.onTyped then ns.Safe("settings", self.onTyped, self:Text()) end
end

function Field:Commit()
  local text = self:Text()
  if text == self.kept then return end
  self.kept = text
  if self.onCommit then ns.Safe("settings", self.onCommit, text) end
end

function Field:Paint()
  local text, has = self:Text(), self.frame:HasFocus()
  self.hint:SetShown(text == "" and not has)
  self.border:SetColor((has or text ~= "") and C.fieldEdge or C.line)
  if self.clear then self.clear:SetShown(text ~= "") end
end
