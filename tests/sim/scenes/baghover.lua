-- The player's key held and the pointer over the free cell of the herb bag: everything that does not lie
-- in that bag is dim.
SC_KIT.OpenBag()
local bag = SC_KIT.NS().bag
local cell = SC_KIT.Cell(bag, function(d) return d.kind == "empty" and d.btype == "herb" end)
A_Admin.SetAltKeyDown(true)
A_Admin.SetMouseOverFrame(cell)
cell:GetScript("OnEnter")(cell)
