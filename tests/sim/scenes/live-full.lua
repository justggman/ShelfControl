-- A full bag: the cell of the free slots says 0 and still leads to «Свободные ячейки».
local K = SC_KIT
local ns = K.NS()
local Live = ns.Live
ns.SetLanguage("ruRU")
-- every free slot of every bag takes one more of the first item
local id = SC_SIM_BAGDATA.slots[1].id
for bag = 0, Enum.BagIndex.ReagentBag do
  for slot = 1, SC_SIM.sizes[bag] or 0 do
    if not SC_SIM.content[bag][slot] then SC_SIM.content[bag][slot] = { id = id, count = 1 } end
  end
end
K.OpenBag()
Live.Enter()
Live.Pick("free")
Live.Show("free")
