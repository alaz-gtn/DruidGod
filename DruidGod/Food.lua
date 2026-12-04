local _, ns = ...
local L = ns.L

-- Small reminders stacked beside the chat, out of combat, all as long as the longest (as MageGod's):
-- - When you aren't Well Fed: in Forever cooked food also gives +5% XP from kills. Clicking it opens
--   the list of the XP food in your bags; a click on one eats it. With only one kind in your bags
--   the click eats that one, no list to pick it from. Eating is a protected action, so the row and
--   the list's rows are the game's secure buttons: they only change out of combat
-- - Your reagents running low (Reagents.lua, the family's shared file): the seeds for your best
--   Rebirth and what your Gift of the Wild spends. The tooltip says what spends it
-- - Your gear wearing out and your bags filling up (Repair.lua, shared too)
local WELL_FED = 19705 -- every Well Fed has this name
local ROW, ROW_GAP = 22, 2
-- The druid's look: a dark bar with an orange stripe on its left, the icon in a thin orange frame
-- and the text in a light, warm white
local ACCENT = ns.ACCENT
local TEXT = { 1, 0.9, 0.78 }

local db
local wellFedName
-- Well Fed in lower case: what the game calls it, and the English and your language's words in
-- case Forever names the buff otherwise
local fedWords = { "well fed" }
local fed -- true / false, or nil while your buffs haven't been seen
local inCombat = false
local xpFood = {} -- by item: true / false, once its tooltip has been read
local foodStock = {} -- { id, count }, in the order of your bags
local list -- the stack beside the chat: the food row, then the reagents running low
local row, menu
local menuRows = {}
local reagentRows = {}

local function Learn()
	wellFedName = ns.SpellName(WELL_FED)
	fedWords = { "well fed", strlower(L.WELL_FED) }
	if wellFedName then fedWords[#fedWords + 1] = strlower(wellFedName) end
end

local function IsFedName(name)
	if type(name) ~= "string" or ns.IsSecret(name) then return false end
	local low = strlower(name)
	for _, word in ipairs(fedWords) do
		if low == word then return true end
	end
	return false
end

-- Your buffs, when the game shows them (not in combat, in Forever)
local function Scan()
	if C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret() then return end
	if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return end
	for i = 1, 40 do
		local aura = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
		if not aura then break end
		if ns.IsSecret(aura) or ns.IsSecret(aura.name) then return end
		if IsFedName(aura.name) then
			fed = true
			return
		end
	end
	fed = false
end

local function ItemIcon(item)
	return C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(item) or GetItemIcon and GetItemIcon(item)
end

-- Food whose tooltip promises Well Fed. Each item is looked at once its tooltip has loaded
local function IsXPFood(id, bag, slot)
	if xpFood[id] ~= nil then return xpFood[id] end
	local getInfo = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
	local classID, subclassID = select(6, getInfo(id))
	-- Food & Drink only
	if classID ~= 0 or subclassID ~= 5 then
		xpFood[id] = false
		return false
	end
	if not (C_TooltipInfo and C_TooltipInfo.GetBagItem) then return false end
	local data = C_TooltipInfo.GetBagItem(bag, slot)
	if type(data) ~= "table" or type(data.lines) ~= "table" then return false end
	local use = strlower(ITEM_SPELL_TRIGGER_ONUSE or "Use:")
	local loaded = false
	for _, line in ipairs(data.lines) do
		local text = line.leftText
		if type(text) == "string" and not ns.IsSecret(text) then
			local low = strlower(text)
			for _, word in ipairs(fedWords) do
				if low:find(word, 1, true) then
					xpFood[id] = true
					return true
				end
			end
			-- What eating it does, written out: the game has its text
			if low:sub(1, #use) == use and #low > #use + 8 then loaded = true end
		end
	end
	-- Read before the game had loaded what it does: looked at again next time, not written off
	if loaded then xpFood[id] = false end
	return false
end

local function ScanFood()
	wipe(foodStock)
	if not (C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemInfo) then return end
	local byID = {}
	for bag = 0, NUM_BAG_SLOTS or 4 do
		for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			local id = type(info) == "table" and info.itemID
			if id and not ns.IsSecret(id) and IsXPFood(id, bag, slot) then
				local entry = byID[id]
				if not entry then
					entry = { id = id, count = 0 }
					byID[id] = entry
					foodStock[#foodStock + 1] = entry
				end
				local count = info.stackCount
				entry.count = entry.count + (type(count) == "number" and not ns.IsSecret(count) and count or 1)
			end
		end
	end
end

-- One bar of the look: back, stripe, icon in its frame, text
local function Dress(b)
	b.back = b:CreateTexture(nil, "BACKGROUND")
	b.back:SetAllPoints()
	b.back:SetColorTexture(0.06, 0.04, 0.02, 0.85)
	b.stripe = b:CreateTexture(nil, "BORDER")
	b.stripe:SetPoint("TOPLEFT")
	b.stripe:SetPoint("BOTTOMLEFT")
	b.stripe:SetWidth(2)
	b.stripe:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 1)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetPoint("LEFT", 6, 0)
	b.icon:SetSize(ROW - 6, ROW - 6)
	b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.edge = b:CreateTexture(nil, "BORDER")
	b.edge:SetPoint("TOPLEFT", b.icon, -1, 1)
	b.edge:SetPoint("BOTTOMRIGHT", b.icon, 1, -1)
	b.edge:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.9)
	b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	b.text:SetPoint("LEFT", b.icon, "RIGHT", 7, 0)
	b.text:SetShadowOffset(1, -1)
	b.text:SetShadowColor(0, 0, 0, 1)
	b.text:SetTextColor(TEXT[1], TEXT[2], TEXT[3])
end

local function MenuRow_OnEnter(self)
	if not self.itemID then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	if GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.itemID) end
	GameTooltip:AddLine(L.CLICK_EAT, 1, 0.62, 0.3)
	GameTooltip:Show()
end

local function MenuRow(i)
	local b = menuRows[i]
	if b then return b end
	b = CreateFrame("Button", "DruidGodFoodMenu" .. i, menu, "SecureActionButtonTemplate")
	b:RegisterForClicks("AnyUp", "AnyDown")
	Dress(b)
	b:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2", "ADD")
	b:SetScript("OnEnter", MenuRow_OnEnter)
	b:SetScript("OnLeave", GameTooltip_Hide)
	-- Once you've picked one the list goes (the game has eaten it by then)
	b:HookScript("OnClick", function(self, _, down)
		if not down and self.itemID and not InCombatLockdown() then menu:Hide() end
	end)
	menuRows[i] = b
	return b
end

local function FillMenu()
	local list = {}
	for _, f in ipairs(foodStock) do
		local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(f.id)
		list[#list + 1] = { id = f.id, text = format("%s  x%d", name or "?", f.count), icon = ItemIcon(f.id) }
	end
	if #list == 0 then list[1] = { text = L.NO_XP_FOOD, icon = ns.SpellIcon(WELL_FED) } end
	local width = 120
	for i, r in ipairs(list) do
		local b = MenuRow(i)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", 0, -(i - 1) * (ROW + ROW_GAP))
		b:SetHeight(ROW)
		ns.ThinFont(b.text, 13)
		b.text:SetText(r.text)
		b.icon:SetTexture(r.icon)
		b.icon:SetDesaturated(r.id == nil)
		b.itemID = r.id
		local use = r.id and ("item:" .. r.id) or nil
		if b:GetAttribute("type") ~= (use and "item" or nil) then b:SetAttribute("type", use and "item" or nil) end
		if b:GetAttribute("item") ~= use then b:SetAttribute("item", use) end
		width = max(width, b.text:GetStringWidth() + ROW + 24)
		b:Show()
	end
	for i = 1, #list do menuRows[i]:SetWidth(width) end
	for i = #list + 1, #menuRows do menuRows[i]:Hide() end
	menu:SetSize(width, #list * (ROW + ROW_GAP) - ROW_GAP)
end

local function ToggleMenu()
	if InCombatLockdown() or ns.unlocked then return end
	if menu:IsShown() then
		menu:Hide()
		return
	end
	ScanFood()
	FillMenu()
	menu:ClearAllPoints()
	menu:SetPoint("TOPLEFT", row, "TOPRIGHT", 4, 0)
	menu:Show()
end
ns.ToggleFoodMenu = ToggleMenu

local function Missing()
	if not (db.enabled and ns.IsDruid()) or inCombat or ns.Dead() then return false end
	if UnitOnTaxi and UnitOnTaxi("player") then return false end
	local maxLevel = GetMaxPlayerLevel and GetMaxPlayerLevel() or 60
	if UnitLevel("player") >= maxLevel then return false end
	return fed == false
end

-- A reagent running low: its icon, how many are left, and what spends it in the tooltip; or your
-- gear or bags, in words
local function Reagent_OnEnter(self)
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	if self.item and GameTooltip.SetItemByID then
		GameTooltip:SetItemByID(self.item)
	else
		GameTooltip:AddLine(self.text:GetText() or "", 1, 1, 1)
	end
	if self.uses then GameTooltip:AddLine(self.uses, 1, 0.62, 0.3) end
	GameTooltip:Show()
end

local function ReagentRow(i)
	local b = reagentRows[i]
	if b then return b end
	b = CreateFrame("Frame", nil, list)
	b:SetHeight(ROW)
	Dress(b)
	b:EnableMouse(true)
	b:SetScript("OnEnter", Reagent_OnEnter)
	b:SetScript("OnLeave", GameTooltip_Hide)
	reagentRows[i] = b
	return b
end

-- What the rows under the food show: your gear and bags, then your reagents running low, out of
-- combat; samples while you move the displays
local function Reagents()
	local list = {}
	if ns.unlocked then
		if ns.db.repair.enabled then
			list[#list + 1] = { icon = "Interface\\Icons\\Trade_BlackSmithing", text = format(ns.REPAIR_TEXT.WORN, 18) }
		end
		if ns.db.reagents.enabled then
			local T, seed = ns.REAGENT_TEXT, 17034 -- Maple Seed
			local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(seed) or "Maple Seed"
			list[#list + 1] = { item = seed, count = 1, text = format(T.LOW, name, 1),
				uses = format(T.FOR, ns.SpellName(20484) or "Rebirth") }
		end
		return list
	end
	if not ns.IsDruid() or inCombat or ns.Dead() then return list end
	for _, r in ipairs(ns.RepairReminders and ns.RepairReminders() or {}) do list[#list + 1] = r end
	for _, r in ipairs(ns.ReagentReminders and ns.ReagentReminders() or {}) do list[#list + 1] = r end
	return list
end

function ns.UpdateFood()
	if not db then return end
	-- The food row is one of the game's secure buttons, and the stack holds it: in a fight neither
	-- can change. It all went when the fight started, and comes back once it's over
	if InCombatLockdown() then return end
	-- Another class: nothing, not even the samples (its own ...God shows its food, gear and reagents)
	if not ns.IsDruid() then
		menu:Hide()
		list:Hide()
		return
	end
	local food = ns.unlocked and db.enabled or not ns.unlocked and Missing()
	local reagents = Reagents()
	local y, width = 0, 120
	if food then
		-- Only one XP food in your bags: the click eats it, no list to pick it from. The list it had
		-- open goes
		local id = not ns.unlocked and #foodStock == 1 and foodStock[1].id or nil
		local use = id and ("item:" .. id) or nil
		if row:GetAttribute("type") ~= (use and "item" or nil) then row:SetAttribute("type", use and "item" or nil) end
		if row:GetAttribute("item") ~= use then row:SetAttribute("item", use) end
		row.itemID = id
		if id then menu:Hide() end
		ns.ThinFont(row.text, 13)
		row.text:SetText(L.FOOD_MISSING)
		width = max(width, row.text:GetStringWidth() + ROW + 24)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", 0, 0)
		row:Show()
		y = ROW + ROW_GAP
	else
		menu:Hide()
		row:Hide()
	end
	for i, r in ipairs(reagents) do
		local b = ReagentRow(i)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", 0, -y)
		ns.ThinFont(b.text, 13)
		b.text:SetText(r.text)
		b.icon:SetTexture(r.item and ItemIcon(r.item) or r.icon)
		-- None left: grey
		b.icon:SetDesaturated(r.count == 0)
		b.item, b.uses = r.item, r.uses
		width = max(width, b.text:GetStringWidth() + ROW + 24)
		b:Show()
		y = y + ROW + ROW_GAP
	end
	for i = #reagents + 1, #reagentRows do reagentRows[i]:Hide() end
	-- All as long as the longest, so they stack as one block
	row:SetWidth(width)
	for i = 1, #reagents do reagentRows[i]:SetWidth(width) end
	list:SetSize(width, max(y - ROW_GAP, ROW))
	list:SetShown(food or #reagents > 0)
end
-- Reagents.lua and Repair.lua say when your bags, gear or spells change
ns.ReagentsChanged = ns.UpdateFood
ns.RepairChanged = ns.UpdateFood

-- /druidgod buffs: whether you're Well Fed, and the XP food you carry
function ns.FoodReport()
	local maxLevel = GetMaxPlayerLevel and GetMaxPlayerLevel() or 60
	local state = fed == nil and L.BUFF_UNKNOWN or fed and L.FOOD_ON
		or UnitLevel("player") >= maxLevel and L.FOOD_MAX_LEVEL or L.FOOD_OFF
	-- The food it took for not giving XP gets a fresh look
	for id, yes in pairs(xpFood) do
		if not yes then xpFood[id] = nil end
	end
	ScanFood()
	local stock = {}
	for _, f in ipairs(foodStock) do
		local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(f.id)
		stock[#stock + 1] = format("%s x%d", name or ("item " .. f.id), f.count)
	end
	ns.Print(format(L.FOOD_REPORT, state, #stock > 0 and table.concat(stock, ", ") or L.BUFF_NONE))
end

-- For the tests
function ns.FoodState()
	return { list = list, row = row, menu = menu, rows = menuRows, reagents = reagentRows, fed = fed }
end

list = CreateFrame("Frame", "DruidGodFood", UIParent)
list:SetSize(150, ROW)
list:Hide()
-- Until you move it, beside the chat, out of the way
function list:placeDefault()
	if not ChatFrame1 then return false end
	self:ClearAllPoints()
	self:SetPoint("LEFT", ChatFrame1, "RIGHT", 25, 0)
	return true
end

row = CreateFrame("Button", "DruidGodFoodRow", list, "SecureActionButtonTemplate")
row:SetSize(150, ROW)
row:Hide()
Dress(row)
row.icon:SetDesaturated(true)
row:RegisterForClicks("AnyUp", "AnyDown")
-- With one kind of XP food the game eats it (the button's item); with more, the list to pick from
row:HookScript("OnClick", function(self, _, down)
	if not down and not self.itemID then ToggleMenu() end
end)
row:SetScript("OnEnter", function(self)
	if self.itemID then return MenuRow_OnEnter(self) end
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	GameTooltip:AddLine(L.FOOD_MISSING, 1, 1, 1)
	GameTooltip:AddLine(L.CLICK_FOOD, 1, 0.62, 0.3)
	GameTooltip:Show()
end)
row:SetScript("OnLeave", GameTooltip_Hide)

menu = CreateFrame("Frame", "DruidGodFoodMenu", UIParent)
menu:SetSize(120, ROW)
menu:SetFrameStrata("DIALOG")
menu:Hide()

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, unit)
	if event == "PLAYER_LOGIN" then
		db = ns.db.food
		row.icon:SetTexture(ns.SpellIcon(WELL_FED))
		ns.Movable(list, "food", { "CENTER", "CENTER", 0, 125 }, L.FOOD_NAME)
		table.insert(ns.refreshers, ns.UpdateFood)
		inCombat = UnitAffectingCombat("player") and true or false
		Learn()
		Scan()
		ScanFood()
		self:RegisterUnitEvent("UNIT_AURA", "player")
		self:RegisterEvent("PLAYER_REGEN_DISABLED")
		self:RegisterEvent("PLAYER_REGEN_ENABLED")
		self:RegisterEvent("BAG_UPDATE_DELAYED")
		self:RegisterEvent("SPELLS_CHANGED")
		for _, name in ipairs({ "PLAYER_LEVEL_UP", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST",
			"PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED" }) do
			pcall(self.RegisterEvent, self, name)
		end
	elseif event == "UNIT_AURA" then
		Scan()
	elseif event == "PLAYER_REGEN_DISABLED" then
		inCombat = true
		-- Before the game locks its buttons for the fight
		menu:Hide()
	elseif event == "PLAYER_REGEN_ENABLED" then
		inCombat = false
		Scan()
	elseif event == "BAG_UPDATE_DELAYED" then
		ScanFood()
		if menu:IsShown() and not InCombatLockdown() then FillMenu() end
	elseif event == "SPELLS_CHANGED" then
		Learn()
	end
	ns.UpdateFood()
end)
