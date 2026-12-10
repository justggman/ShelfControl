-- The bag after an item was dropped on the label of another group, in Russian: the question «this one or all like it».
local K = SC_KIT
local ns = K.NS()
ns.SetLanguage("ruRU")
ShelfControlDB.settings.view = "headers"     -- the labels of groups stand in «Sections»
K.OpenBag()
local bag = ns.bag
local _, b, s = K.ItemOf(bag, "alchemy")
C_Container.PickupContainerItem(b, s)
K.Label(bag, "vendor"):GetScript("OnReceiveDrag")(K.Label(bag, "vendor"))
K.Run(0.2)
