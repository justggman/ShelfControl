-- The bag with three items the game calls new.
local filled = SC_KIT.FilledSlots()
for _, i in ipairs({ 1, 2, 30 }) do
  local s = filled[i]
  if s then SC_SIM.new[s[1] .. ":" .. s[2]] = true end
end
SC_KIT.OpenBag()
