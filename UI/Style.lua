-- Style: draws the add-on's windows in WoW Forever's own style, with the theme the player chose (Themes\,
-- one file each): the theme gives the fonts, colours and art, this file the window chrome from the game's
-- own art (the NineSlice layout "HeldBagLayout" with the portrait, the search box, coin box and red close
-- button atlases). Every art piece is optional: a client without it gets a plain fallback.
-- The members of the theme in use are read through this table (St.FONT, St.GOLD, St.UI...). The theme is
-- picked once the saved settings are read and stays until the interface is loaded again, so a file reads
-- them when it draws, never into a local while it loads.
local _, ns = ...
local St = {}
ns.Style = St

---------------------------------------------------------------- themes
-- The registered themes: ids in the order the .toc lists their files, and the names the settings show.
ns.THEMES, ns.THEME_NAMES = {}, {}
local themes, meta = {}, {}
setmetatable(St, meta)

-- A theme file calls this while it loads. The first theme is the default, and the one in use until the
-- saved settings are read.
function ns.RegisterTheme(id, theme)
  themes[id] = theme
  table.insert(ns.THEMES, id)
  ns.THEME_NAMES[id] = theme.name
  if not meta.__index then
    meta.__index = theme
    ns.DEFAULTS.theme = id
  end
end

-- The theme of this session: «id», or the default one when no theme has that id (its file was removed).
function ns.UseTheme(id)
  if not themes[id] then id = ns.DEFAULTS.theme end
  ns.theme, meta.__index = id, themes[id]
end
ns.On("ADDON_LOADED", function(_, name)
  if name == ns.ADDON then ns.UseTheme(ns.Opt("theme")) end
end)

-- Bags that take only some things, by type (Scan.BagType), in the order of the settings page. A free
-- slot of such a bag is the ordinary slot art multiplied by the colour of its type (white changes
-- nothing, a paler colour tints less); these are the colours until the player picks his own. They are
-- the defaults of that setting, not a part of a theme.
St.BAG_TYPES = { "herb", "enchant", "mining", "leather", "soul", "ammo", "reagent", "other" }
St.BAG_COLORS = {
  herb = { 0.62, 1.00, 0.55 }, enchant = { 0.60, 0.74, 1.00 }, mining = { 1.00, 0.62, 0.52 },
  leather = { 1.00, 0.80, 0.50 }, soul = { 0.78, 0.60, 1.00 }, ammo = { 1.00, 0.95, 0.50 },
  reagent = { 0.55, 0.95, 0.95 }, other = { 1.00, 0.66, 0.90 },
}

local function HasAtlas(name)
  return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil
end
St.HasAtlas = HasAtlas

function St.Text(parent, font, color, layer)
  local fs = parent:CreateFontString(nil, layer or "OVERLAY", font or St.FONT)
  if color then fs:SetTextColor(color[1], color[2], color[3]) end
  fs:SetShadowOffset(1, -1)
  fs:SetShadowColor(0, 0, 0, 1)
  return fs
end

-- The numbers on items, at «size»: the theme's font for them when it gives one (a theme made for another
-- add-on may take that add-on's font, there only while it is installed), else the game's number font.
function St.NumberFont(fs, size)
  if not (fs and fs.SetFont) then return end
  local path, _, flags
  if NumberFontNormal and NumberFontNormal.GetFont then path, _, flags = NumberFontNormal:GetFont() end
  if St.NumberFontFile then path = St.NumberFontFile() or path end
  fs:SetFont(path or "Fonts\\ARIALN.TTF", size, flags or "OUTLINE")
end

-- The game's small arrow (it points right): on a folded group's label.
St.ARROW = "Interface\\ChatFrame\\ChatFrameExpandArrow"

-- The game's round "exchange" button, in place of a group's «+» where a click moves the group to the
-- other window. Its art is 46 px, close to a cell on the screen, so it fills the cell as an item icon
-- does: drawn smaller it is resampled and looks soft beside the item icons.
function St.SwapIcon(tex)
  if HasAtlas("Garr_SwapIcon") then tex:SetAtlas("Garr_SwapIcon") else tex:SetTexture(St.ARROW) end
end

-- Background of an empty slot (also used for gaps, reserves and «Пусто»).
function St.SlotBackground(tex)
  if HasAtlas("bags-item-slot64") then tex:SetAtlas("bags-item-slot64") else tex:SetTexture(St.EMPTY_SLOT) end
end

-- Window background: the game's rock texture darkened, with black at 25% on top. How solid it is is a
-- setting.
function St.ApplyBackground(f)
  local o = ns.Opt("bgOpacity") / 100
  f.bg:SetAlpha(o)
  f.bgTint:SetColorTexture(0, 0, 0, f.muted and St.MUTE.tint or 0.25)
  f.bgTint:SetAlpha(o)
end

-- The colour of a bag type: the player's own, else the default.
function St.BagColor(btype)
  local own = ns.db and ns.db.settings.bagColors
  local c = type(own) == "table" and type(own[btype]) == "table" and own[btype]
            or St.BAG_COLORS[btype] or St.BAG_COLORS.other
  return c[1], c[2], c[3]
end

local function Rock(f, shade)
  local bg = f:CreateTexture(nil, "BACKGROUND", nil, -8)
  bg:SetPoint("TOPLEFT", 3, -3)
  bg:SetPoint("BOTTOMRIGHT", -3, 3)
  bg:SetTexture(St.ROCK, "REPEAT", "REPEAT")
  bg:SetHorizTile(true)
  bg:SetVertTile(true)
  bg:SetVertexColor(shade, shade, shade)
  return bg
end

St.BAND_Y = -(3 + 1 + 10) * 0.8
St.TITLE_LEFT = 38     -- a title that does not fit in the middle starts here, after the portrait

-- The title stands in the middle of the band unless it would run into the slot count (a narrow window,
-- a long title): then it starts after the portrait and is cut short before the count.
function St.FitTitle(f)
  local t, count = f.title, f.slotCount
  t:SetWidth(0)
  local tw, w = t:GetStringWidth() or 0, f:GetWidth() or 0
  local countLeft = w - 34 - (count:GetStringWidth() or 0) - 8
  t:ClearAllPoints()
  if w / 2 + tw / 2 <= countLeft then
    t:SetPoint("CENTER", f, "TOP", 0, St.BAND_Y)
    return
  end
  t:SetPoint("LEFT", f, "TOPLEFT", St.TITLE_LEFT, St.BAND_Y)
  t:SetJustifyH("LEFT")
  t:SetWordWrap(false)
  t:SetWidth(math.max(20, math.min(tw, countLeft - St.TITLE_LEFT)))
end

-- Window frame: background, the game's held-bag border with a round portrait, title and slot count.
function St.Window(f, title, portrait)
  f.bg = Rock(f, 0.55)
  local tint = f:CreateTexture(nil, "BACKGROUND", nil, -7)
  tint:SetAllPoints(f.bg)
  f.bgTint = tint
  St.ApplyBackground(f)

  local border = CreateFrame("Frame", nil, f)
  border:SetFrameLevel(f:GetFrameLevel() + 40)
  local ok = false
  if NineSliceUtil and NineSliceUtil.GetLayout and NineSliceUtil.ApplyLayout then
    local layout = NineSliceUtil.GetLayout("HeldBagLayout")
    if layout then
      ok = pcall(function()
        border:SetScale(0.8)
        border:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -3)
        border:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, -4)
        NineSliceUtil.ApplyLayout(border, layout)
      end)
    end
  end
  if not ok then
    border:SetScale(1)
    border:SetAllPoints(f)
    for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT", 0, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", 0, 1 },
                            { "TOPLEFT", "BOTTOMLEFT", 1, 0 }, { "TOPRIGHT", "BOTTOMRIGHT", 1, 0 } }) do
      local t = border:CreateTexture(nil, "BORDER")
      t:SetColorTexture(0.45, 0.36, 0.22, 1)
      t:SetPoint(side[1])
      t:SetPoint(side[2])
      if side[3] == 1 then t:SetWidth(2) else t:SetHeight(2) end
    end
  end
  f.border = border

  -- The portrait is a region of the border frame, so its numbers are in the border's own units and are
  -- the ones the game gives the portrait of a bag in this very border (ContainerFrame.lua:
  -- SetPortraitTextureSizeAndOffset(36, -4, 1); PortraitFrameBaseTemplate: the round mask is 2 px
  -- narrower at each side and ends 4 px above the bottom).
  local icon = border:CreateTexture(nil, "ARTWORK")
  local mask = border:CreateMaskTexture()
  mask:SetTexture(St.ROUND_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
  if ok then
    icon:SetSize(36, 36)
    icon:SetPoint("TOPLEFT", border, "TOPLEFT", -4, 1)
    mask:SetPoint("TOPLEFT", icon, "TOPLEFT", 2, 0)
    mask:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", -2, 4)
  else
    icon:SetSize(32, 32)
    icon:SetPoint("TOPLEFT", border, "TOPLEFT", 4, -4)
    mask:SetAllPoints(icon)
  end
  icon:SetTexture(portrait)
  icon:AddMaskTexture(mask)
  f.portrait, f.portraitMask = icon, mask

  -- Title and count above the border: the border's title band would cover them. They stand in the
  -- middle of that band whatever the font: the game's own title of a frame with this border is 20 high
  -- and 1 below the border's top (PortraitFrameTemplate, TitleContainer), and the border here is drawn at
  -- 0.8 of its size, 3 below the window's top.
  local BAND_Y = St.BAND_Y
  local top = CreateFrame("Frame", nil, f)
  top:SetAllPoints(f)
  top:SetFrameLevel(border:GetFrameLevel() + 2)
  f.top = top
  local t = St.Text(top, St.FONT, St.GOLD)
  t:SetPoint("CENTER", f, "TOP", 0, BAND_Y)
  t:SetText(title)
  f.title = t
  local count = St.Text(top, "GameFontHighlightSmall", { 0.87, 0.77, 0.59 })
  count:SetPoint("RIGHT", f, "TOPRIGHT", -34, BAND_Y)
  f.slotCount = count

  local close = St.CloseButton(top)
  close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -3)
  f.closeButton = close
  return f
end

-- The game's red close button.
function St.CloseButton(parent)
  local close = CreateFrame("Button", nil, parent)
  close:SetSize(24, 24)
  if HasAtlas("RedButton-Exit") then
    close:SetNormalAtlas("RedButton-Exit")
    if HasAtlas("RedButton-exit-pressed") then close:SetPushedAtlas("RedButton-exit-pressed") end
    if HasAtlas("RedButton-Highlight") then close:SetHighlightAtlas("RedButton-Highlight", "ADD") end
  else
    close:SetNormalTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Up")
    close:SetPushedTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Down")
    close:SetHighlightTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight", "ADD")
  end
  return close
end

-- A small panel that belongs to a window (the keyring above the bag): the same rock, darker, in a thin
-- border of the game's tooltip kind.
function St.Panel(f)
  f.bg = Rock(f, 0.35)
  local edge = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
  edge:SetAllPoints(f)
  if edge.SetBackdrop then
    edge:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14 })
    edge:SetBackdropBorderColor(0.66, 0.53, 0.34, 1)
  end
  f.edge = edge
  return f
end

-- Search box of the game (magnifier, placeholder «Поиск», clear button).
function St.Search(parent)
  local ok, box = pcall(CreateFrame, "EditBox", nil, parent, "SearchBoxTemplate")
  if not ok or not box then
    box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
  end
  box:SetAutoFocus(false)
  box:SetHeight(20)
  if box.Instructions then box.Instructions:SetText(ns.L.SEARCH) end
  return box
end

-- Round tool button: a game icon in a round frame, with a tooltip.
function St.RoundButton(parent, icon, tip, sub)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(27, 27)
  local art = b:CreateTexture(nil, "ARTWORK")
  art:SetSize(19, 19)
  art:SetPoint("CENTER")
  art:SetTexture(icon)
  local mask = b:CreateMaskTexture()
  mask:SetAllPoints(art)
  mask:SetTexture(St.ROUND_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
  art:AddMaskTexture(mask)
  b.icon = art
  local ring = b:CreateTexture(nil, "OVERLAY")
  ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  ring:SetSize(46, 46)
  ring:SetPoint("TOPLEFT", -1, 1)
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  hl:SetAllPoints(b)
  hl:SetBlendMode("ADD")
  St.Tooltip(b, tip, sub)
  return b
end

-- Simple tooltip: a yellow title and optional grey lines (a function may give them at show time).
function St.Tooltip(frame, title, lines)
  frame:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local t = type(title) == "function" and title(self) or title
    GameTooltip:SetText(t or "", 1, 0.82, 0)
    local l = type(lines) == "function" and lines(self) or lines
    if type(l) == "string" then l = { l } end
    for _, s in ipairs(l or {}) do GameTooltip:AddLine(s, 0.85, 0.85, 0.85, true) end
    GameTooltip:Show()
  end)
  frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Footer: the game's coin box with the chosen currencies on the left, money on the right and the lock
-- at the end of the row.
function St.Footer(f)
  local footer = CreateFrame("Frame", nil, f)
  footer:SetHeight(24)
  footer:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 8, 7)
  footer:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 7)
  if HasAtlas("common-coinbox-left") and HasAtlas("common-coinbox-right") and HasAtlas("_common-coinbox-center") then
    local l = footer:CreateTexture(nil, "BACKGROUND")
    l:SetAtlas("common-coinbox-left")
    l:SetPoint("TOPLEFT"); l:SetPoint("BOTTOMLEFT"); l:SetWidth(8)
    local r = footer:CreateTexture(nil, "BACKGROUND")
    r:SetAtlas("common-coinbox-right")
    r:SetPoint("TOPRIGHT"); r:SetPoint("BOTTOMRIGHT"); r:SetWidth(8)
    local m = footer:CreateTexture(nil, "BACKGROUND")
    m:SetAtlas("_common-coinbox-center")
    m:SetHorizTile(true)
    m:SetPoint("TOPLEFT", l, "TOPRIGHT"); m:SetPoint("BOTTOMRIGHT", r, "BOTTOMLEFT")
  else
    local bg = footer:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.025, 0.02, 0.015, 0.8)
  end
  -- the lock: a crisp padlock of the game, faint grey while the window is free and gold while it is locked
  local lock = CreateFrame("Button", nil, footer)
  lock:SetSize(13, 16)
  lock:SetPoint("RIGHT", footer, "RIGHT", -9, 0)
  lock.tex = lock:CreateTexture(nil, "ARTWORK")
  lock.tex:SetAllPoints()
  if HasAtlas(St.LOCK_ATLAS) then
    lock.tex:SetAtlas(St.LOCK_ATLAS)
  else
    lock.tex:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-LOCK")
  end
  lock.tex:SetDesaturated(true)
  footer.lock = lock
  local money = St.Text(footer, "GameFontHighlightSmall")
  money:SetPoint("RIGHT", lock, "LEFT", -10, 0)
  footer.money = money
  local cur = St.Text(footer, "GameFontHighlightSmall")
  cur:SetPoint("LEFT", footer, "LEFT", 10, 0)
  cur:SetJustifyH("LEFT")
  footer.currencies = cur
  return footer
end

-- A window that is not live (a snapshot) is darker and colder than a live one: the rock grey and dim,
-- the frame and the coin box grey, the portrait as it is; its item icons dimmed (St.ShadeIcon). By colour,
-- not by transparency, so the world does not show through it.
St.MUTE = { rock = { 0.45, 0.48, 0.53 }, tint = 0.35, frame = { 0.55, 0.57, 0.6 }, icon = 0.6, quest = 0.75 }

-- The colour of a mark or a word in a window that is not live: as light as c, grey and a little cold.
local greyed = {}
function St.Grey(c)
  local g = greyed[c]
  if not g then
    local l = 0.3 * c[1] + 0.59 * c[2] + 0.11 * c[3]
    g = { l * 0.94, l * 0.98, l * 1.06, c[4] }
    greyed[c] = g
  end
  return g
end

local function Grey(regions, c, skip)
  for _, r in ipairs(regions) do
    if r ~= skip and r:GetObjectType() == "Texture" then
      r:SetDesaturated(true)
      r:SetVertexColor(c[1], c[2], c[3])
    end
  end
end

function St.Mute(f, footer)
  f.muted = true
  f.bg:SetDesaturated(true)
  f.bg:SetVertexColor(St.MUTE.rock[1], St.MUTE.rock[2], St.MUTE.rock[3])
  Grey({ f.border:GetRegions() }, St.MUTE.frame, f.portrait)
  if footer then Grey({ footer:GetRegions() }, St.MUTE.frame) end
  St.ApplyBackground(f)
end

-- The icon of an item in a window that is not live: darker, its colours kept, so it is still easy to tell;
-- the gold border of a quest item dimmed with it.
function St.ShadeIcon(btn)
  local icon = btn and btn.icon
  if not icon then return end
  local s, q = St.MUTE.icon, St.MUTE.quest
  icon:SetAlpha(1)
  icon:SetVertexColor(s, s, s)
  if btn.IconQuestTexture then btn.IconQuestTexture:SetVertexColor(q, q, q) end
end

function St.SetLock(lock, locked)
  lock.tex:SetDesaturated(not locked)
  local c = locked and St.GOLD or nil
  if c then lock.tex:SetVertexColor(c[1], c[2], c[3]) else lock.tex:SetVertexColor(1, 1, 1) end
  lock.tex:SetAlpha(locked and 1 or 0.4)
end

-- Money with coin icons, as the game writes it.
function St.Money(copper)
  copper = copper or 0
  if GetCoinTextureString then return GetCoinTextureString(copper) end
  if GetMoneyString then return GetMoneyString(copper, true) end
  return tostring(copper)
end

---------------------------------------------------------------- currencies of the footer
-- What the player tracks already, before he chose anything in the settings: the currencies the theme
-- takes from the add-on it is made for, if any, then the ones shown on the game's backpack.
function St.DefaultCurrencies()
  local ids, seen = St.TrackedCurrencies and St.TrackedCurrencies() or {}, {}
  for _, id in ipairs(ids) do seen[id] = true end
  if C_CurrencyInfo and C_CurrencyInfo.GetBackpackCurrencyInfo then
    for i = 1, 10 do
      local info = C_CurrencyInfo.GetBackpackCurrencyInfo(i)
      if not info then break end
      local id = info.currencyTypesID
      if id and not seen[id] then
        table.insert(ids, id)
        seen[id] = true
      end
    end
  end
  return ids
end

-- The currencies of the footer, in order: the player's own choice once he made one in the settings.
function St.CurrencyList()
  local own = ns.cdb and ns.cdb.currencies
  if type(own) == "table" then return own end
  return St.DefaultCurrencies()
end

-- «icon number» for each currency of the list that this character knows.
function St.Currencies()
  local parts = {}
  if C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo then
    for _, id in ipairs(St.CurrencyList()) do
      local info = C_CurrencyInfo.GetCurrencyInfo(id)
      if info and info.name then
        local icon = info.iconFileID and ("|T" .. info.iconFileID .. ":14:14:0:0|t ") or ""
        table.insert(parts, icon .. tostring(info.quantity or 0))
      end
    end
  end
  return table.concat(parts, "   ")
end
