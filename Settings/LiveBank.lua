-- LiveBank: the settings mode at a banker, and in a fight. It adds to the panel of Settings\LivePanel.lua:
-- the tab «Банк», the bank's own pages with «Настроить банк отдельно» above them, the strip «Идёт бой»
-- and the mark «после боя» on a row whose change waits for the end of the fight.
--
-- The bank differs from the bag only in what ns.PER_WINDOW names (columns, scale, the pinned strip, the
-- corner) and in its place and lock; on a bank page those rows come first, the rest stands under
-- «Общее с сумкой» and is the bag's.
local _, ns = ...
local St, T, Kit = ns.Style, ns.L, ns.SettingsKit
local Live = ns.Live
local Rows, LOOK, W = Live.Rows, Live.LOOK, Live.ROW_W

local RED = { 0.95, 0.35, 0.3 }
local function Color(fs, c) fs:SetTextColor(c[1], c[2], c[3]) end

---------------------------------------------------------------- rows
-- «Общее с сумкой»: what stands under it is not the bank's own.
function Rows.caption(page, d)
  local row = CreateFrame("Frame", nil, page)
  row.d, row.h = d, LOOK.heading
  row:SetSize(W, row.h)
  row.label = St.Text(row, St.FONT_SMALL, St.UI.dim)
  row.label:SetPoint("BOTTOMLEFT", 0, 7)
  row.label:SetText(T[d.label])
  local line = row:CreateTexture(nil, "ARTWORK")
  line:SetColorTexture(St.UI.edge[1], St.UI.edge[2], St.UI.edge[3], 1)
  line:SetHeight(1)
  line:SetPoint("BOTTOMLEFT", 0, 2)
  line:SetPoint("BOTTOMRIGHT", 0, 2)
  function row:Refresh() end
  return row
end

local function OnOff(v) return v and T.LIVE_ON or T.LIVE_OFF end
local function OwnOff() return ns.Opt("bankSame") and T.LIVE_BANK_OWN_FIRST or nil end

-- The row of the bag's part that sets this key.
local function BagRow(part, key)
  for _, d in ipairs(Live.Part(part).rows) do
    if d.key == key then return d end
  end
end

-- A row bound to the bank's own value of a setting; idle until the bank is set up separately.
local function Own(kind, key, row)
  row.kind, row.key = kind, key
  row.get = function() return ns.Opt(key, "bank") end
  row.set = function(v) ns.SetOpt(key, v, "bank") end
  row.default = ns.DEFAULTS[key]
  row.off = OwnOff
  if kind == "switch" then row.text = OnOff end
  if kind == "slider" then
    local lim = ns.LIMITS[key]
    row.min, row.max, row.step = lim[1], lim[2], lim[3]
    row.text = function(v) return lim[3] < 1 and string.format("%.2f", v) or tostring(v) end
  end
  return row
end

---------------------------------------------------------------- the bank's parts
local SHARED = { kind = "caption", label = "LIVE_BANK_SHARED" }

local function BankParts()
  local anchor = BagRow("window", "anchor")
  return {
    window = {
      Own("slider", "scale", { label = "OPT_SCALE" }),
      { kind = "heading", label = "OPT_POSITION" },
      { kind = "switch", label = "OPT_LOCK", default = false, text = OnOff, off = OwnOff,
        get = function() return ns.IsLocked("bank") end, set = function(v) ns.bank:SetLocked(v) end },
      Own("drop", "anchor", { label = "LIVE_ANCHOR", tip = "OPT_ANCHOR_TIP", choices = anchor.choices, text = anchor.text }),
      { kind = "button", label = "OPT_POS_RESET", click = function() ns.ResetPosition("bank"); Live.Dock() end },
      SHARED,
      BagRow("window", "bgOpacity"),
    },
    layout = {
      Own("slider", "cols", { label = "OPT_COLS" }),
      SHARED,
      BagRow("layout", "view"),
      BagRow("layout", "shelfStays"),
      BagRow("layout", "groupGap"),
    },
    pins = {
      Own("switch", "pins", { label = "OPT_PINS", tip = "OPT_PINS_TIP" }),
    },
  }
end

-- Parts with nothing of the bank's own: the bag's rows under «Общее с сумкой», without the part's reset.
local ALL_SHARED = { cells = true, free = true, special = true, money = true }
local function SharedRows(part)
  local rows = { SHARED }
  for _, d in ipairs(part.rows) do
    if d.kind ~= "reset" then rows[#rows + 1] = d end
  end
  return rows
end

-- The list of the parts as the bank has it.
local function RootRows(own)
  local rows = { { kind = "note", label = "LIVE_BANK_HINT", bright = true },
                 { kind = "heading", label = "LIVE_BANK_PARTS" } }
  local function Add(part, badge)
    rows[#rows + 1] = { kind = "part", part = badge and { id = part.id, name = part.name, badge = badge } or part }
  end
  for _, part in ipairs(Live.PARTS) do
    if own[part.id] then
      Add(part, part.id == "pins" and function()
        if not ns.Opt("pins", "bank") then return T.LIVE_BADGE_OFF end
      end or function() end)
    end
  end
  rows[#rows + 1] = SHARED
  for _, part in ipairs(Live.PARTS) do
    if part.list == "bag" and not own[part.id] then Add(part) end
  end
  for _, list in ipairs(Live.LISTS) do
    if list.id ~= "bag" then
      rows[#rows + 1] = { kind = "heading", label = list.label }
      for _, part in ipairs(Live.PARTS) do
        if part.list == list.id then Add(part) end
      end
    end
  end
  return rows
end

-- The rows of a page as the bank has it; nil: the page is the bag's own (the part is not about a window).
local bankParts
local function BankRows(id)
  bankParts = bankParts or BankParts()
  if not id then return RootRows(bankParts) end
  if bankParts[id] then return bankParts[id] end
  local part = Live.Part(id)
  if ALL_SHARED[id] and part and part.rows then return SharedRows(part) end
end

---------------------------------------------------------------- «после боя»
local function LateTag(row)
  local t = CreateFrame("Frame", nil, row)
  t.text = St.Text(t, St.FONT_SMALL, RED)
  t.text:SetPoint("CENTER")
  t.text:SetText(T.LIVE_LATE)
  t:SetSize(math.ceil(t.text:GetStringWidth()) + 10, 14)
  Kit.Edge(t, RED)
  return t
end

-- Every row of a setting marks itself when it is changed in a fight. A switch whose name leaves no room
-- for the mark beside it grows by a line for it.
local function Tagged(page)
  if page.tagged then return page end
  page.tagged = true
  for _, row in ipairs(page.rows) do
    if row.d.key and row.Set then
      local set = row.Set
      row.base = row.h
      function row:Set(...)
        Live.Late(self.d)
        return set(self, ...)
      end
    end
  end
  local refresh = page.Refresh
  function page:Refresh()
    for _, row in ipairs(self.rows) do
      if row.base then
        local late = Live.IsLate(row.d)
        if late and not row.late then row.late = LateTag(row) end
        if row.late then
          row.late:SetShown(late)
          local x = (row.d.indent and LOOK.indent or 0)
          local beside = x + row.label:GetStringWidth() + 8
          local room = W - (row.switch and 46 or row.number and LOOK.number[1] + 8 or 0)
          local under = late and beside + row.late:GetWidth() > room
          row.late:ClearAllPoints()
          if under then
            row.late:SetPoint("BOTTOMLEFT", x, 2)
          else
            row.late:SetPoint("LEFT", row.label, "LEFT", beside - x, 0)
          end
          row.h = row.base + (under and 14 or 0)
          row:SetHeight(row.h)
        end
      end
    end
    refresh(self)
  end
  return page
end

---------------------------------------------------------------- the panel
local build = Live.BuildPanel
function Live.BuildPanel()
  local p = build()
  local pad = LOOK.pad
  local tabs = p.tabs

  -- «Сумка | Банк»: the tab of the window being set up is lit; «Банк» is idle away from a banker
  local function Tab(over, ctx)
    local b = CreateFrame("Button", nil, tabs)
    b:SetAllPoints(over)
    over.text:Hide()
    over:SetAlpha(1)
    b.fill = Kit.Fill(b, St.UI.field)
    Kit.Edge(b)
    b.text = St.Text(b, St.FONT_SMALL, St.UI.dim)
    b.text:SetPoint("CENTER")
    b.text:SetText(over.text:GetText())
    b:SetScript("OnClick", function() Live.SetContext(ctx) end)
    function b:Paint()
      local on = Live.ctx == ctx
      local c = on and St.UI.on or St.UI.field
      self.fill:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
      Color(self.text, on and St.UI.accent or St.UI.dim)
      self:SetAlpha((ctx == "bank" and not Live.BankOpen()) and 0.6 or 1)
    end
    return b
  end
  tabs.bagTab = Tab(tabs.bag, "bag")
  tabs.bankTab = Tab(tabs.bank, "bank")
  tabs.bankTab:SetScript("OnEnter", function(self)
    if Live.BankOpen() then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(T.LIVE_TAB_BANK, 1, 0.82, 0)
    GameTooltip:AddLine(T.LIVE_BANK_TIP, 0.85, 0.85, 0.85, true)
    GameTooltip:Show()
  end)
  tabs.bankTab:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- «Идёт бой»
  local banner = CreateFrame("Frame", nil, p)
  p.banner = banner
  Kit.Fill(banner, { 0.3, 0.07, 0.06, 1 })
  Kit.Edge(banner, RED)
  banner.text = St.Text(banner, St.FONT_SMALL, { 1, 0.8, 0.75 })
  banner.text:SetPoint("LEFT", 8, 0)
  banner.text:SetWidth(W - 16)
  banner.text:SetJustifyH("LEFT")
  banner.text:SetText(T.LIVE_COMBAT_NOTE)
  banner:SetSize(W, math.ceil(banner.text:GetStringHeight()) + 10)
  banner:Hide()

  -- «Настроить банк отдельно»: on every page of the bank, above its rows
  local own = CreateFrame("Button", nil, p)
  p.bankOwn = own
  own:SetSize(W, 30)
  local hl = own:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(St.UI.hover[1], St.UI.hover[2], St.UI.hover[3], St.UI.hover[4])
  own.label = St.Text(own, St.FONT, St.UI.text)
  own.label:SetPoint("LEFT", 0, 0)
  own.label:SetText(T.LIVE_BANK_OWN)
  own.switch = Kit.Switch(own)
  own.switch:SetPoint("RIGHT", 0, 0)
  local line = own:CreateTexture(nil, "ARTWORK")
  line:SetColorTexture(St.UI.edge[1], St.UI.edge[2], St.UI.edge[3], 1)
  line:SetHeight(1)
  line:SetPoint("BOTTOMLEFT", -8, 0)
  line:SetPoint("BOTTOMRIGHT", 8, 0)
  own:SetScript("OnClick", function()
    ns.SetOpt("bankSame", not ns.Opt("bankSame"))
    Live.status = nil
    Live.Dock()
    Live.Refresh()
  end)
  own:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(T.LIVE_BANK_OWN, 1, 0.82, 0)
    GameTooltip:AddLine(T.LIVE_BANK_OWN_TIP, 0.85, 0.85, 0.85, true)
    GameTooltip:Show()
  end)
  own:SetScript("OnLeave", function() GameTooltip:Hide() end)
  own:Hide()

  -- the bank's pages are its own; the others are the bag's
  local page, bankPages = p.Page, {}
  function p:Page(id)
    local rows = Live.ctx == "bank" and BankRows(id) or nil
    if not rows then return Tagged(page(self, id)) end
    local key = id or "root"
    bankPages[key] = bankPages[key] or Tagged(Live.BuildPage(self, id and Live.Part(id) or nil, rows))
    return bankPages[key]
  end

  local refresh = p.Refresh
  function p:Refresh()
    local top = LOOK.head
    banner:SetShown(Live.InCombat())
    if banner:IsShown() then
      banner:ClearAllPoints()
      banner:SetPoint("TOPLEFT", pad, -(top - 2))
      top = top + banner:GetHeight() + 4
    end
    own:SetShown(Live.ctx == "bank")
    if own:IsShown() then
      own:ClearAllPoints()
      own:SetPoint("TOPLEFT", pad, -(top - 6))
      own.switch:Set(not ns.Opt("bankSame"))
      top = top + 30
    end
    self.scroll:ClearAllPoints()
    self.scroll:SetPoint("TOPLEFT", pad, -top)
    self.scroll:SetPoint("BOTTOMRIGHT", -pad, LOOK.foot + 26)
    self.bar:ClearAllPoints()
    self.bar:SetPoint("TOPRIGHT", self, "TOPRIGHT", -3, -top)
    refresh(self)
    tabs.bagTab:Paint()
    tabs.bankTab:Paint()
  end
  return p
end
