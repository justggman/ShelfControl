-- Entry: the ways into the settings from outside the bag - /shelf and the add-on's page in the game's
-- Options (Esc - Options - AddOns). Both open the settings window (Settings\Window.lua).
local _, ns = ...
local T = ns.L

-- With another bag add-on in charge there is no bag to set up: the chat says which add-on that is, as
-- /shelf bag does.
function ns.OpenSettings()
  if ns.active and ns.bag then return ns.Setup.Open() end
  local _, shown = ns.FindConflict()
  ns.Print(T.F("CHAT_OFF", shown or "?"))
end

local function RegisterGamePage()
  if not (type(Settings) == "table" and type(Settings.RegisterCanvasLayoutCategory) == "function"
          and type(Settings.RegisterAddOnCategory) == "function") then return end
  local panel = CreateFrame("Frame", ns.PREFIX .. "Options")
  panel.name = T.NAME
  local title = ns.Style.Text(panel, "GameFontHighlightHuge")
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText(T.NAME)
  local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  open:SetSize(220, 26)
  open:SetPoint("TOPLEFT", 16, -52)
  open:SetText(T.BTN_SETTINGS)
  open:SetScript("OnClick", function()
    if SettingsPanel and SettingsPanel:IsShown() and HideUIPanel then pcall(HideUIPanel, SettingsPanel) end
    ns.OpenSettings()
  end)
  local ok, cat = pcall(Settings.RegisterCanvasLayoutCategory, panel, panel.name)
  if ok and type(cat) == "table" then pcall(Settings.RegisterAddOnCategory, cat) end
end

-- The game's page exists even when another bag add-on keeps this one off: its button then says why.
ns.On("PLAYER_LOGIN", function() ns.Safe("settings", RegisterGamePage) end)
