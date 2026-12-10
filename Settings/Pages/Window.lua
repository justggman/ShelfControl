-- «Окно»: the bag's window - its size and background, where it stands, what opens it, and what its top
-- and bottom rows show.
local _, ns = ...
local Kit, Setup, T = ns.UIKit, ns.Setup, ns.L
local C, S = Kit.C, Kit.S
local Rows = Setup.Rows

---------------------------------------------------------------- the currencies of the bottom row
-- A list with ticks: which currencies the bottom row shows. They are the character's, not the
-- profile's, so the row has no «Вернуть».
local Currencies = ns.Class(Kit.Widget)

function Currencies:Init(parent)
  Kit.Widget.Init(self, parent)
  local f = self.frame
  self.label = Kit.Text(f, 12, C.text)
  self.label:SetText(T.OPT_CURRENCIES)
  self.drop = Kit.Drop:New(f, { width = 200, checks = true, search = true,
    items = function()
      local items = {}
      for _, c in ipairs(ns.CurrencyItems()) do
        items[#items + 1] = c.isHeader and { text = c.label, heading = true }
          or { text = c.label, value = c.key, icon = c.icon, checked = ns.CurrencyShown(c.key) }
      end
      return items
    end,
    onPick = function(item) ns.SetCurrencyShown(item.value, not item.checked) end })
  self:OnHover(function(over) self:Hovered(over) end)
  self.drop:OnHover(function(over) self:Hovered(over) end)
end

function Currencies:Hovered()
  if self.frame:IsMouseOver() then Setup.Highlight.Show("money") else Setup.Highlight.Clear() end
end

function Currencies:Refresh()
  self.drop:SetText(T.SET_CHOSEN:format(#ns.Style.CurrencyList()))
end

function Currencies:Fit(width, narrow)
  local f = self.frame
  local under = narrow or width < Rows.Setting.NARROW_UNDER
  self.label:ClearAllPoints()
  self.drop:ClearPoints()
  if under then
    self.label:SetPoint("TOPLEFT", f, "TOPLEFT", Rows.Setting.LABEL_X, -3)
    self.drop:Point("TOPLEFT", f, "TOPLEFT", Rows.Setting.LABEL_X, -20)
    return 17 + S.ROW
  end
  self.label:SetPoint("TOPLEFT", f, "TOPLEFT", Rows.Setting.LABEL_X, -8)
  self.drop:Point("TOPLEFT", f, "TOPLEFT", Rows.Setting.CONTROL_X, -3)
  return S.ROW
end

---------------------------------------------------------------- the page
local Window = ns.Class(Setup.SettingsPage)
Setup.RegisterPage("window", Window)

function Window:Build()
  local body = self:Body()
  self:Left()
  self:Head("SET_SEC_WINDOW")
  self:Set("scale")
  self:Set("bgOpacity")
  self:Head("SET_PLACE")
  self:Set("lock")
  self:Set("anchor")
  self:Add(Rows.Action:New(body, { text = T.SET_BACK_PLACE,
    onClick = function() ns.ResetPosition("bag"); Setup.Refresh() end,
    why = function() return ns.InPlace("bag") and "SET_WHY_IN_PLACE" or nil end }))

  self:Right()
  self:Head("SET_TOP_BOTTOM")
  self:Set("pins")
  self:Set("footerMoney")
  self:Add(Currencies:New(body))

  self:Full()

  self:Head("OPT_OPEN_WITH")
  self:Line(ns.OPEN_WITH, { cols = 4, narrowCols = 2, gap = 4 })

  self:Head("SET_MORE_WINDOW")
  self:Add(Rows.Action:New(body, { kind = "quiet", text = T.SET_TO_BANK,
    onClick = function() Setup.Open("bank") end }), 2)
end
