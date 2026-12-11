-- «Pinned», «shelves»: an item pinned by hand is on the cursor, so the «+» of the strip is «×» with its tooltip.
local ns = SC_KIT.NS()
ns.SetLanguage("ruRU")
ShelfControlDB.settings.view = "shelves"
SC_KIT.OpenBag()
local pins = ns.Store.Pins(ns.cdb, "bag")
for i = 1, 3 do ns.Store.Pin(pins, ns.bag.stacks[i].itemID) end
ns.RelayoutAll()
local st = ns.bag.stacks[1]
C_Container.PickupContainerItem(st.bag, st.slot)
A_Admin.FireEvent("CURSOR_CHANGED")
for _, c in ipairs(ns.bag.cells) do
  if c:IsShown() and c.data and c.data.kind == "addpin" then
    A_Admin.SetMouseOverFrame(c)
    c:GetScript("OnEnter")(c)
  end
end
