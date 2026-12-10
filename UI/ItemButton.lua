-- ItemButton: the game's own item button (ContainerFrameItemButtonTemplate) in a frame of ours, so that
-- a click does what the game does (use, equip, sell at a vendor, move to the bank, split a stack) and the
-- glow of a new item is the game's own.
--
-- What that template is like, read in the client's own files (Blizzard_UIPanels_Game\Mainline\
-- ContainerFrame.xml and .lua): the button is hidden until shown, its shop-item highlight
-- (BattlepayItemTexture) is visible until hidden, and its slot is (bag = the parent's ID, slot = its own
-- ID). The game's bag shows the button and hides the highlight itself; a window of our own has to do both.
--
-- Combat: these buttons are created before a fight and are moved, bound to another slot, shown or hidden
-- only out of combat. What they show (icon, number, border) may change at any time.
local _, ns = ...
local St = ns.Style

ns.BUTTON = 37       -- the size the game draws its item button for; a cell of another size scales the button
ns.SNAPSHOT_ALPHA = 0.85   -- the icons of a snapshot: readable, only a little paler than live ones

local function SetTex(btn, tex)
  if SetItemButtonTexture then SetItemButtonTexture(btn, tex) elseif btn.SetItemButtonTexture then btn:SetItemButtonTexture(tex) end
end
local function SetCount(btn, n)
  if SetItemButtonCount then SetItemButtonCount(btn, n) elseif btn.SetItemButtonCount then btn:SetItemButtonCount(n) end
end
local function SetQuality(btn, q, link)
  if btn.SetItemButtonQuality then btn:SetItemButtonQuality(q, link)
  elseif SetItemButtonQuality then SetItemButtonQuality(btn, q, link) end
end

-- The glow of a new item. show: the button asks the game whether its slot holds a new item
-- (C_NewItems.IsNewItem) and lights or puts out its own glow; the game's button also puts it out when the
-- pointer comes over it. Not show (a window with no news, the setting off, an emptied slot): out.
function ns.NewItemGlow(btn, show, quality)
  if show and btn.UpdateNewItem then btn:UpdateNewItem(quality); return end
  if btn.BattlepayItemTexture then btn.BattlepayItemTexture:Hide() end
  if btn.NewItemTexture then btn.NewItemTexture:Hide() end
  if btn.flashAnim and btn.flashAnim:IsPlaying() then btn.flashAnim:Stop() end
  if btn.newitemglowAnim and btn.newitemglowAnim:IsPlaying() then btn.newitemglowAnim:Stop() end
end

-- An item button of the game in a holder frame of ours, shown and with nothing glowing. The template
-- gives the button a frame level of its own (10) whatever its parent's is: it is put right above its holder.
function ns.ItemButton(holder)
  local ok, btn = pcall(CreateFrame, "ItemButton", nil, holder, "ContainerFrameItemButtonTemplate")
  if not ok or not btn then btn = CreateFrame("Button", nil, holder, "ContainerFrameItemButtonTemplate") end
  btn:SetFrameLevel(holder:GetFrameLevel() + 1)
  btn:ClearAllPoints()
  btn:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
  btn:Show()
  ns.NewItemGlow(btn, false)
  return btn
end

-- The same button for a cell that only shows an item no slot of the player's is behind (a snapshot of
-- another character's bags, the bank away from the banker): the game's template, since the game has no
-- other item button (it has no "ItemButtonTemplate"), with its own handlers taken off, so that a click
-- uses, picks up or sells nothing. The window sets the few it needs (tooltip, a link into the chat).
-- Made, moved and shown only out of combat, as the other cells.
local DISPLAY_OFF = { "OnClick", "PreClick", "PostClick", "OnDragStart", "OnDragStop", "OnReceiveDrag",
  "OnEnter", "OnLeave", "OnUpdate", "OnEvent", "OnShow", "OnHide", "OnMouseDown", "OnMouseUp" }
function ns.DisplayItemButton(holder)
  local btn = ns.ItemButton(holder)
  for _, s in ipairs(DISPLAY_OFF) do
    if btn:HasScript(s) then btn:SetScript(s, nil) end
  end
  if btn.UnregisterAllEvents then btn:UnregisterAllEvents() end
  btn.UpdateTooltip = nil      -- the game's tooltip asks it again and again: it would show a slot of the bag
  btn:RegisterForDrag()
  btn:RegisterForClicks("LeftButtonUp")
  return btn
end

-- What an item button shows: icon, count, quality border. No icon: an empty slot, which the game's
-- button draws itself (its own empty-slot art). The button is also told whether it holds an item, as
-- the game's bag tells it: its own handlers ask (the inspect cursor, the gamepad actions).
-- total: the number to write when it is not the slot's own count (the sum of the stacks one cell stands
-- for). The button itself keeps the slot's count: the game's «split stack» asks the button for it.
function ns.FillItemButton(btn, icon, count, quality, link, locked, total)
  if btn.SetHasItem then btn:SetHasItem(icon) end
  SetTex(btn, icon)
  SetCount(btn, icon and count or 0)
  if icon and total and total ~= count and btn.Count then
    btn.Count:SetText(total)
    btn.Count:Show()
  end
  if SetItemButtonDesaturated then SetItemButtonDesaturated(btn, locked and true or false) end
  SetQuality(btn, icon and quality or nil, icon and link or nil)
end

-- The button is drawn for 37 px; in a cell of another size it is scaled as a whole (border, glow and
-- number with it), and the number is given the size that makes it «size» on the screen.
function ns.SizeItemButton(btn, cell, countSize)
  local scale = cell / ns.BUTTON
  btn:SetScale(scale)
  if btn.Count then St.NumberFont(btn.Count, countSize / scale) end
end
