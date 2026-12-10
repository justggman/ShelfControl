-- Look: what every part of the settings window is drawn with - the colours (the theme's table SETTINGS),
-- the sizes of the mock-ups, the fonts, and the two strokes everything is made of: a flat fill and a thin
-- frame. Nothing here knows what a setting is.
local _, ns = ...
local St = ns.Style

local Kit = {}
ns.UIKit = Kit

-- Kit.C.accent: a colour of the theme in use. Read when a thing is drawn, never while a file loads: the
-- theme is picked only once the saved settings are read.
Kit.C = setmetatable({}, { __index = function(_, name) return St.SETTINGS[name] end })

-- The sizes of the mock-ups (docs\design\settings-rework-2\style), in the window's own units.
Kit.S = {
  WIDE = 700, NARROW = 302, HEIGHT = 640,
  HEADER = 38, RAIL = 156, RAIL_NARROW = 40, TAB = 42,
  PAD = 16, PAD_NARROW = 10,
  CONTROL = 22,           -- the height of a button, a field, a list
  ROW = 28,               -- a row of one setting
  PALE = 0.42,            -- what is there but does nothing now
}

---------------------------------------------------------------- fonts
-- The game's own typeface (so every language the game has is drawn) at the sizes of the mock-ups; the
-- game's ready fonts stop at 10 and 12, and the window shows no text smaller than 11.
local fonts = {}
function Kit.Font(size)
  local font = fonts[size]
  if font then return font end
  font = CreateFont(ns.PREFIX .. "SettingsFont" .. size)
  local path, _, flags = GameFontHighlight:GetFont()
  font:SetFont(path or "Fonts\\FRIZQT__.TTF", size, flags or "")
  font:SetShadowOffset(1, -1)
  font:SetShadowColor(0, 0, 0, 1)
  fonts[size] = font
  return font
end

function Kit.SetColor(region, color, alpha)
  if region:GetObjectType() == "FontString" then
    region:SetTextColor(color[1], color[2], color[3], alpha or 1)
  else
    region:SetColorTexture(color[1], color[2], color[3], alpha or 1)
  end
end

-- A line of text. One line unless the caller lets it wrap.
function Kit.Text(parent, size, color, layer)
  local fs = parent:CreateFontString(nil, layer or "OVERLAY")
  fs:SetFontObject(Kit.Font(size or 12))
  fs:SetJustifyH("LEFT")
  fs:SetWordWrap(false)
  Kit.SetColor(fs, color or Kit.C.text)
  return fs
end

---------------------------------------------------------------- strokes
-- A flat fill over the whole frame.
function Kit.Fill(frame, color, layer, alpha)
  local t = frame:CreateTexture(nil, layer or "BACKGROUND")
  t:SetAllPoints(frame)
  Kit.SetColor(t, color, alpha)
  return t
end

-- A fill that goes from one colour to another: "VERTICAL" from the bottom to the top, "HORIZONTAL" from
-- the left to the right. A colour is { r, g, b } and its alpha. g:Set(from, fromAlpha, to, toAlpha).
function Kit.Gradient(frame, way, layer, sub)
  local t = frame:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
  t:SetAllPoints(frame)
  function t:Set(from, fromAlpha, to, toAlpha)
    fromAlpha, toAlpha = fromAlpha or 1, toAlpha or 1
    self:SetColorTexture(1, 1, 1, 1)
    if self.SetGradient and CreateColor then
      self:SetGradient(way, CreateColor(from[1], from[2], from[3], fromAlpha), CreateColor(to[1], to[2], to[3], toAlpha))
    else
      self:SetColorTexture((from[1] + to[1]) / 2, (from[2] + to[2]) / 2, (from[3] + to[3]) / 2, (fromAlpha + toAlpha) / 2)
    end
  end
  return t
end

-- A flat rectangle at a place of the frame (x from its left, y down from its top).
function Kit.Rect(frame, x, y, w, h, color, layer, sub)
  local t = frame:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
  t:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y)
  t:SetSize(w, h)
  Kit.SetColor(t, color)
  return t
end

-- A frame of «thick» lines inside the frame's edge. border:SetColor(color), border:SetShown(on).
local Border = ns.Class()

function Border:Init(frame, color, thick, layer, sub)
  thick = thick or 1
  self.lines = {}
  local function Line(a, b, w, h)
    local t = frame:CreateTexture(nil, layer or "BORDER", nil, sub or 0)
    t:SetPoint(a, frame, a)
    t:SetPoint(b, frame, b)
    if w then t:SetWidth(w) else t:SetHeight(h) end
    self.lines[#self.lines + 1] = t
  end
  Line("TOPLEFT", "TOPRIGHT", nil, thick)
  Line("BOTTOMLEFT", "BOTTOMRIGHT", nil, thick)
  Line("TOPLEFT", "BOTTOMLEFT", thick, nil)
  Line("TOPRIGHT", "BOTTOMRIGHT", thick, nil)
  self:SetColor(color or Kit.C.line)
end

function Border:SetColor(color, alpha)
  for _, t in ipairs(self.lines) do Kit.SetColor(t, color, alpha) end
end

function Border:SetShown(on)
  for _, t in ipairs(self.lines) do t:SetShown(on) end
end

function Kit.Border(frame, color, thick, layer, sub) return Border:New(frame, color, thick, layer, sub) end

-- One line along an edge of the frame ("TOP", "BOTTOM", "LEFT", "RIGHT").
function Kit.EdgeLine(frame, side, color, thick)
  local t = frame:CreateTexture(nil, "BORDER")
  local across = side == "TOP" or side == "BOTTOM"
  t:SetPoint(across and (side .. "LEFT") or ("TOP" .. side), frame)
  t:SetPoint(across and (side .. "RIGHT") or ("BOTTOM" .. side), frame)
  if across then t:SetHeight(thick or 1) else t:SetWidth(thick or 1) end
  Kit.SetColor(t, color or Kit.C.line)
  return t
end
