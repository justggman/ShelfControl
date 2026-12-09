-- The part «Деньги и валюты» with the list of the currencies open.
local K = SC_KIT
local ns = K.NS()
local Live = ns.Live
ns.SetLanguage("ruRU")
ns.cdb.currencies = { 1792, 3402 }
K.OpenBag()
Live.Enter()
Live.Pick("money")
for _, row in ipairs(ns.Live.panel.page.rows) do
  if row.d.kind == "checks" then row.drop:Click() end
end
