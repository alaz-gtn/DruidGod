local _, ns = ...
local L = ns.L

-- Your effects on your target, in a row of small icons with a thin black edge, each with the
-- seconds it has left: Moonfire, Insect Swarm, Rip, Rake, Pounce's bleed, Lacerate with its
-- stacks, Faerie Fire, Demoralizing Roar, Entangling Roots, Hibernate. Only yours, and only of the
-- spells you know and leave on. Forever keeps auras from addons in combat, so the game shows them
-- itself, as HunterGod's Freezing Trap counter and RogueGod's Death Mark: an aura container on your
-- target's debuffs (HARMFUL|PLAYER: yours only), whose buttons the addon dresses as icons, and the
-- game writes the seconds and the stacks. It sits where you put it, as RogueGod's does: what the game
-- draws can't be moved in a fight, so it couldn't follow the nameplate when you switch targets
local FAMILIES = {
	{ key = "moonfire", ids = { 8921, 8924, 8925, 8926, 8927, 8928, 8929, 9833, 9834, 9835 } },
	{ key = "insectSwarm", ids = { 5570, 24974, 24975, 24976, 24977 } },
	{ key = "rip", ids = { 1079, 9492, 9493, 9752, 9894, 9896, 1289141 } },
	{ key = "rake", ids = { 1822, 1823, 1824, 9904, 1289140 } },
	-- The bleed Pounce leaves; known by Pounce itself
	{ key = "pounce", ids = { 9007, 9824, 9826 }, source = { 9005, 9823, 9827 } },
	-- Forever's: the talent and its trained ranks
	{ key = "lacerate", ids = { 1328617, 1328616, 414644, 1235826, 1235827 } },
	{ key = "faerieFire", ids = { 770, 778, 9749, 9907 } },
	{ key = "demoralizing", ids = { 99, 1735, 9490, 9747, 9898 } },
	{ key = "roots", ids = { 339, 1062, 5195, 5196, 9852, 9853 } },
	{ key = "hibernate", ids = { 2637, 18657, 18658 } },
}
ns.DEBUFF_FAMILIES = FAMILIES
local MAX = 6 -- icons in the row: the box the game's container hangs from can't grow in a fight
local GAP = 3
local DEFAULT_POINT = { "CENTER", "CENTER", 0, 120 } -- above you, under the reminders
local SAMPLE = { "moonfire", "rip", "lacerate" }

local db
local place, holder, container, watching
local sample
local pending
local formatter
local index = 0 -- buttons dressed so far in this container: each one's place in the row

-- 12, 11 ... 1: whole seconds rounded up, as a countdown goes
local function Formatter()
	if formatter == nil then
		formatter = false
		local rounding = Enum and Enum.NumericRuleFormatRounding
		if rounding and C_StringUtil and C_StringUtil.CreateNumericRuleFormatter then
			local ok, made = pcall(C_StringUtil.CreateNumericRuleFormatter)
			if ok and made and pcall(made.SetBreakpoints, made, {
				{ threshold = 0, format = "" },
				{ threshold = 0.000001, format = "%d", step = 1, rounding = rounding.Up },
			}) then
				formatter = made
			end
		end
	end
	return formatter or nil
end

local function Width()
	return MAX * (db.size + GAP) - GAP
end

-- One icon: its black edge, the picture inset a screen pixel, the seconds over it, the stacks in a
-- corner. A font from the start: the game may write the seconds before the addon styles it
local function Icon(parent, i)
	local a = {}
	local px = ns.OnePixel(parent)
	a.edge = parent:CreateTexture(nil, "BACKGROUND")
	a.edge:SetColorTexture(0, 0, 0, 1)
	a.icon = parent:CreateTexture(nil, "ARTWORK")
	a.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	a.timer = parent:CreateFontString(nil, "OVERLAY")
	ns.UseFont(a.timer, ns.FONTS[ns.db.range.font], max(floor(db.size * 0.5), 10), "OUTLINE")
	a.timer:SetTextColor(1, 1, 1)
	a.count = parent:CreateFontString(nil, "OVERLAY")
	ns.UseFont(a.count, ns.THIN_FONT, max(floor(db.size * 0.45), 9), "OUTLINE")
	a.count:SetTextColor(1, 0.82, 0.3)
	local x = (i - 1) * (db.size + GAP)
	pcall(function()
		a.edge:SetPoint("TOPLEFT", parent, "TOPLEFT", x, 0)
		a.edge:SetSize(db.size, db.size)
		a.icon:SetPoint("TOPLEFT", a.edge, "TOPLEFT", px, -px)
		a.icon:SetPoint("BOTTOMRIGHT", a.edge, "BOTTOMRIGHT", -px, px)
		a.timer:SetPoint("CENTER", a.edge, "CENTER", 0, 0)
		a.count:SetPoint("BOTTOMRIGHT", a.edge, "BOTTOMRIGHT", -1, 1)
	end)
	return a
end

-- A button of the game's container: dressed as the next icon in the row. The game fills in which
-- aura it shows: its picture, its seconds and its stacks
local function Dress(button)
	index = index + 1
	button:EnableMouse(false)
	local a = Icon(button, index)
	pcall(button.SetAllPoints, button, holder)
	pcall(button.SetIcon, button, a.icon)
	local options = Formatter() and { textFormatter = Formatter() }
	if not (pcall(button.SetDurationText, button, a.timer, options)
		or options and pcall(button.SetDurationText, button, a.timer)) then
		a.timer:Hide()
	end
	if not pcall(button.SetApplicationCount, button, a.count) then a.count:Hide() end
	button.art = a
end

-- The spells watched: those of the families you know and leave on
local function WatchList()
	local spells, ids = {}, {}
	for _, f in ipairs(FAMILIES) do
		if db.spells[f.key] and ns.Knows(f.source or f.ids) then
			for _, id in ipairs(f.ids) do
				if not spells[id] then
					spells[id] = true
					ids[#ids + 1] = id
				end
			end
		end
	end
	table.sort(ids)
	return spells, table.concat(ids, ",")
end

-- Built out of combat. A list that changes builds a new one; containers can't be thrown away, so
-- the old one is switched off
local function Build()
	if InCombatLockdown() then
		pending = true
		return
	end
	if not ns.IsDruid() then return end
	local spells, list = WatchList()
	if not db.enabled then list = "" end
	if list == watching then return end
	if container then
		pcall(container.SetEnabled, container, false)
		holder:Hide()
		holder, container = nil, nil
	end
	watching = list
	if list == "" then return end
	local box = CreateFrame("Frame", nil, UIParent)
	box:SetFrameStrata("MEDIUM")
	box:SetSize(Width(), db.size)
	box:SetPoint("LEFT", place, "LEFT")
	holder, index = box, 0
	-- Only your own; a game that won't take that shows anyone's
	container = ns.AuraContainer(box, "DruidGodDebuffs", "HARMFUL|PLAYER", spells, "target", Dress)
		or ns.AuraContainer(box, "DruidGodDebuffs", "HARMFUL", spells, "target", Dress)
	if not container then
		holder = nil
		box:Hide()
	end
end

-- The samples while you move the displays: three icons with made-up seconds
local function Samples()
	if not sample then
		sample = CreateFrame("Frame", nil, place)
		sample:SetAllPoints(place)
		sample.icons = {}
	end
	local byKey = {}
	for _, f in ipairs(FAMILIES) do byKey[f.key] = f end
	for i, key in ipairs(SAMPLE) do
		local a = sample.icons[i]
		if not a then
			a = Icon(sample, i)
			sample.icons[i] = a
		end
		a.icon:SetTexture(ns.SpellIcon(byKey[key].ids[1]))
		a.timer:SetText(({ "9", "14", "11" })[i])
		a.count:SetText(key == "lacerate" and "3" or "")
	end
	sample:SetShown(ns.unlocked and db.enabled and ns.IsDruid() and true or false)
end

function ns.StyleDebuffs()
	if not place then return end
	if InCombatLockdown() then
		pending = true
		return
	end
	place:SetSize(Width(), db.size)
	-- A new size: the icons are made again
	if sample then
		sample:Hide()
		sample = nil
	end
	if container and holder and (holder.size ~= db.size) then watching = nil end
	Build()
	if holder then holder.size = db.size end
	Samples()
end

-- /druidgod debuffs: what it watches
local function Report()
	if not ns.IsDruid() then return end
	local names = {}
	for _, f in ipairs(FAMILIES) do
		if db.spells[f.key] and ns.Knows(f.source or f.ids) then names[#names + 1] = ns.SpellName(f.ids[1]) or f.key end
	end
	ns.Print(#names > 0 and format(L.DEBUFFS_WATCHING, table.concat(names, ", ")) or L.DEBUFFS_NONE)
end
ns.commands.debuffs = Report
ns.commands.dots = Report

-- For the tests
function ns.DebuffsState()
	return { place = place, holder = holder, container = container, watching = watching, sample = sample }
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event)
	if event == "PLAYER_LOGIN" then
		self:UnregisterEvent("PLAYER_LOGIN")
		db = ns.db.debuffs
		place = CreateFrame("Frame", "DruidGodDebuffs", UIParent)
		place:SetSize(Width(), db.size)
		ns.Movable(place, "debuffs", DEFAULT_POINT, L.DEBUFFS_NAME)
		table.insert(ns.refreshers, ns.StyleDebuffs)
		self:RegisterEvent("SPELLS_CHANGED")
		self:RegisterEvent("PLAYER_REGEN_ENABLED")
		self:RegisterEvent("PLAYER_TARGET_CHANGED")
		ns.StyleDebuffs()
	elseif event == "SPELLS_CHANGED" then
		Build()
	elseif event == "PLAYER_REGEN_ENABLED" then
		if pending then
			pending = false
			ns.StyleDebuffs()
		end
	elseif event == "PLAYER_TARGET_CHANGED" then
		-- The game reads a unit's auras again only when they change: a new target is read now
		if container then pcall(container.UpdateAllAuras, container) end
	end
end)
