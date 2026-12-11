-- «Ячейки»: the size of a cell and what is seen in it - stacks, free slots, the colours of special bags.
local _, ns = ...
local Setup, T = ns.Setup, ns.L
local Catalog = Setup.Catalog

local Cells = ns.Class(Setup.SettingsPage)
Setup.RegisterPage("cells", Cells)

function Cells:Phrase() return T.SET_CELLS_PHRASE end

local function Colors()
  local ids = {}
  for _, btype in ipairs(ns.Style.BAG_TYPES) do ids[#ids + 1] = "bagColor." .. btype end
  return ids
end

function Cells:Build()
  self:Left()
  self:Head("SET_SEC_CELL")
  self:Set("cell")
  self:Set("countSize")
  self:Head("SET_SAME_ITEMS")
  self:Set("merge", nil, { noName = true })
  self:Set("mergeSingles")
  self:Set("newItems")

  self:Right()
  self:Head("SET_FREE")
  self:Set("emptyPlace", nil, { noName = true })
  self:Set("emptyInline")
  self:Set("reserve")
  self:Set("swapCell")

  self:Full()

  local colors = Colors()
  self:Head("SET_BAG_COLORS", {
    text = T.SET_BACK_COLORS,
    shown = function()
      for _, id in ipairs(colors) do if Catalog.Get(id):Changed() then return true end end
      return false
    end,
    onClick = function()
      for _, id in ipairs(colors) do Catalog.Get(id):Reset() end
    end,
  })
  self:Set("bagTint")
  self:Line(colors, { cols = 4, narrowCols = 2, gap = 4 })
end
