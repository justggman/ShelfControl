-- For the add-on's page (run with -Demo): a cooking ingredient dropped on the label «For the vendor», the question
-- «this one or all like it».
local K = SC_KIT
local ns = K.NS()
K.OnlyAddOn()
ShelfControlDB.settings.view = "headers"     -- the labels of groups stand in «Sections»
K.OpenBag()
local bag = ns.bag
local _, b, s = K.ItemOf(bag, "cooking")
C_Container.PickupContainerItem(b, s)
K.Label(bag, "vendor"):GetScript("OnReceiveDrag")(K.Label(bag, "vendor"))
K.Run(0.2)
