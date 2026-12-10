-- «Банк»: the bank's window - the bag's, or its own size, corner and place.
local _, ns = ...
local Setup, T = ns.Setup, ns.L
local Rows = Setup.Rows
local Catalog = Setup.Catalog

local Bank = ns.Class(Setup.SettingsPage)
Setup.RegisterPage("bank", Bank)

function Bank:Init(window, tab)
  Setup.SettingsPage.Init(self, window, tab)
  -- with the banker away the bank as it was last seen stands by while the page is open
  self.frame:SetScript("OnShow", function() ns.Alts.PreviewBank(true) end)
  self.frame:SetScript("OnHide", function() ns.Alts.PreviewBank(false) end)
end

function Bank:Phrase()
  if ns.bankOpen or ns.Alts.BankShown() then return nil end
  return T.SET_BANK_UNSEEN
end

-- «Как было изначально» forgets the bank's sleeping values too.
function Bank:Action()
  return { text = T.SET_AS_FIRST, pale = not Catalog.BankHasOwn(),
           onClick = function() Catalog.ForgetBank() end }
end

function Bank:Link(text, tab)
  return self:Add(Rows.Action:New(self:Body(), { kind = "quiet", text = T[text],
    onClick = function() Setup.Open(tab) end }), 2)
end

function Bank:Build()
  self:Left()
  self:Head("SET_SEC_BANK")
  for _, id in ipairs({ "bankSame", "bank.cols", "bank.scale", "bank.pins" }) do self:Set(id) end

  self:Right()
  self:Head("SET_PLACE")
  self:Set("bank.lock")
  self:Set("bank.anchor")
  -- the bank always has a place of its own, so this never sleeps; the bank seen from afar goes back too
  self:Add(Rows.Action:New(self:Body(), { text = T.SET_BACK_BANK_PLACE,
    onClick = function() ns.ResetPosition("bank"); Setup.Refresh() end,
    why = function() return ns.InPlace("bank") and "SET_WHY_IN_PLACE" or nil end }))

  self:Full()
  self:Head("SET_MORE_BANK")
  self:Link("SET_TO_BG", "window")
  self:Link("SET_TO_SWAP_CELL", "cells")
  self:Link("SET_TO_OPEN_BANK", "window")
end
