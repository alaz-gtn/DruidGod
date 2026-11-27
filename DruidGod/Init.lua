local addonName, ns = ...
local L = ns.L

-- The druid's orange (#FF7C0A)
ns.ACCENT = { 1, 0.49, 0.04 }

-- Settings: whatever is missing from the saved ones is filled in from here
local defaults = {
	-- Mark of the Wild (an hour in Forever) and Thorns (ten minutes): missing, or in their last minutes
	reminders = {
		enabled = true,
		mark = true,
		thorns = true,
		warnMinutes = 2, -- the reminder shows this long before a buff ends
		combat = false, -- in a fight the reminders would only get in the way
		click = true, -- clicking a reminder casts it on you, out of combat
	},
	-- Not Well Fed: in Forever cooked food also gives +5% XP from kills
	food = { enabled = true },
	-- In a fight (or about to pull) in caster form when you fight as a bear, a cat or a moonkin. choice:
	-- auto (the form you ended your last fight in) | cat | bear | moonkin. lastForm: that form
	form = { enabled = true, choice = "auto" },
	-- Your big cooldowns: the icon big in the middle each time one is ready again (Pulse.lua)
	pulse = {
		enabled = true,
		size = 70,
		alpha = 90, -- %
		color = { r = 1, g = 0.62, b = 0.25 }, -- the shine behind it
		spells = { innervate = true, rebirth = true, swiftness = true, tranquility = true, barkskin = true,
			frenzied = true, challengingRoar = true, dash = true, bash = false, enrage = false,
			tigersFury = false, feralCharge = false, swiftmend = false },
	},
	-- Your effects on your target, with their seconds, in a row of small icons (Debuffs.lua)
	debuffs = {
		enabled = true,
		size = 28,
		spells = { moonfire = true, insectSwarm = true, rip = true, rake = true, pounce = true, lacerate = true,
			faerieFire = true, demoralizing = true, roots = true, hibernate = true },
	},
	-- As a bear: your target casting, with Bash or Feral Charge ready and in reach (Interrupt.lua)
	interrupt = { enabled = true, size = 30 }, -- small, as the family's (40 in 1.0.0 and 1.0.1)
	-- Herbalism or Mining: Find Herbs or Find Minerals off out in the world (Gathering.lua). last: the
	-- one you had on last
	gather = { enabled = true },
	-- Seeds for Rebirth and berries or thornroot for Gift of the Wild running low, beside the chat with
	-- the food reminder (Reagents.lua). Not with the legacy talent Reagent Economy
	reagents = { enabled = true, buy = false, map = true },
	-- In a group, who is missing your Mark of the Wild (GroupBuffs.lua): in the reminders' row
	groupBuffs = { enabled = true },
	-- Gear under this % or bags with this many free slots or fewer (Repair.lua): beside the chat
	repair = { enabled = true, low = 25, bags = 2, auto = false },
	groupNeeds = { enabled = true, anywhere = false, blessing = "wisdom" },
	-- What's left of a shield on you: a protection potion, or one someone else put on you (a priest's)
	shield = {
		enabled = true, width = 160, height = 14, text = true, time = true,
		icon = true, -- the shield's icon on a tag at its left end, as the mana bar has MP5
		color = { r = 0.85, g = 0.8, b = 0.65 }, -- a shield the addon can't tell
		-- Every class's shield in its own colour (as each of the family's addons has it); the
		-- protection potions in their school's
		colors = {
			barrier = { r = 0.52, g = 0.78, b = 0.92 }, -- a mage's Ice Barrier
			manaShield = { r = 0.6, g = 0.5, b = 1 },
			fireWard = { r = 1, g = 0.5, b = 0.15 },
			frostWard = { r = 0.75, g = 0.95, b = 1 },
			shadowWard = { r = 0.62, g = 0.4, b = 1 }, -- a warlock's
			sacrifice = { r = 0.42, g = 0.3, b = 0.78 }, -- the Voidwalker's
			powerWord = { r = 1, g = 0.92, b = 0.6 },
			fire = { r = 1, g = 0.42, b = 0.1 },
			frost = { r = 0.45, g = 0.75, b = 1 },
			nature = { r = 0.4, g = 0.85, b = 0.3 },
			shadow = { r = 0.62, g = 0.38, b = 0.85 },
			arcane = { r = 0.85, g = 0.55, b = 1 },
			holy = { r = 1, g = 0.85, b = 0.35 },
		},
		potions = true, -- the protection potions: each absorbs a school's damage for 2 minutes
	},
	-- At the class trainer: when the talent reset price drops. The trainer options seen to lead to the reset
	respec = { enabled = true, options = {} },
	-- Your mana while you're a bear or a cat (the game shows rage or energy then), and the five-second rule
	mana = {
		form = true, -- the bar with your mana while shapeshifted
		formCost = true, -- a mark where you have enough to take the form again
		formText = true,
		rule = true, -- the five-second rule
		onlyCombat = true, -- the five-second rule out of a fight only gets in the way
		width = 160, height = 10,
		text = true, ticks = true, label = true,
		colors = {
			mana = { r = 0.25, g = 0.55, b = 1 }, -- the game's mana blue
			wait = { r = 0.45, g = 0.5, b = 0.62 }, -- the five seconds without regen
			regen = { r = 0.38, g = 0.56, b = 0.7 }, -- your mana coming back: a quiet blue
		},
	},
	-- In Cat Form: when the next energy tick comes
	energy = {
		enabled = true, width = 160, height = 6, text = true,
		onlyCombat = false,
		hideFull = true, -- at full energy a tick gives nothing
		color = { r = 1, g = 0.86, b = 0.25 },
	},
	-- The procs, drawn around you: leaves rising up both sides with Clearcasting, a moon over your
	-- head with Eclipse, a ring of golden light at your feet with Nature's Grace, claw marks at your
	-- feet with Poised, a green swirl round you with Nature's Swiftness, blue motes rising with
	-- Innervate. Each only once you know what gives it
	procs = {
		size = 40, -- %: around your character, not over half the screen
		gap = 140, -- from the middle to each side of the leaves
		alpha = 60, -- the burst as it procs, %
		calm = 20, -- afterwards, while it lasts: fainter, %
		timer = true, -- the seconds they have left
		timerSize = 20,
		clearcasting = { enabled = true, color = { r = 0.55, g = 1, b = 0.5 } },
		eclipse = { enabled = true, color = { r = 0.62, g = 0.76, b = 1 } },
		grace = { enabled = true, color = { r = 1, g = 0.8, b = 0.3 } },
		poised = { enabled = true, color = { r = 1, g = 0.86, b = 0.25 } }, -- the energy's yellow
		swiftness = { enabled = true, color = { r = 0.4, g = 1, b = 0.6 } },
		innervate = { enabled = true, color = { r = 0.35, g = 0.6, b = 1 } }, -- mana blue
		learned = {}, -- other spells the addon saw by those names: which proc each is
		ignored = {}, -- ones it saw always on: a passive, not the proc
	},
	-- One bar for your swings: you fight in melee as a bear or a cat (and with a staff at low level)
	swing = {
		enabled = true,
		onlyForms = false, -- only as a bear or a cat
		hideBlizzard = true, -- the game's own swing timer off while this shows
		width = 180, height = 14,
		time = true, icon = true,
		color = { r = 1, g = 0.62, b = 0.25 },
	},
	range = {
		enabled = true,
		spell = "auto", -- auto (the last one you cast) | wrath | moonfire | starfire | roots | faerie
		lastSpell = nil,
		threat = true,
		threatPct = 90, -- warn from this % of the tank's threat, as the game's tooltip shows it
		onlyCombat = false,
		style = "text", -- text | icon | both
		anchor = "plate", -- plate | free
		plateSide = "top", -- top | bottom | left | right
		plateGap = 2,
		units = "yards", -- yards | meters
		display = "number", -- number | bracket
		font = "fredoka", -- fredoka | changa | game
		showState = false,
		farGlow = true, -- glowing in the last 5 yards of your reach
		textSize = 26,
		colors = {
			-- In caster form
			melee = { r = 1, g = 0.2, b = 0.2 },
			ranged = { r = 0.3, g = 1, b = 0.3 },
			far = { r = 0.45, g = 0.8, b = 1 },
			out = { r = 0.6, g = 0.6, b = 0.6 },
			-- As a bear or a cat: melee is where you want to be
			hit = { r = 0.3, g = 1, b = 0.3 },
			charge = { r = 1, g = 0.55, b = 0.1 },
			approach = { r = 1, g = 0.82, b = 0 },
		},
	},
	minimapButton = { hide = false, angle = 225 },
	positions = {},
}
ns.DEFAULTS = defaults

local function Fill(saved, default)
	for k, v in pairs(default) do
		if saved[k] == nil then
			saved[k] = type(v) == "table" and Fill({}, v) or v
		elseif type(v) == "table" and type(saved[k]) == "table" then
			Fill(saved[k], v)
		end
	end
	return saved
end

-- Every ...God addon loads on every character: with another class this one keeps quiet in the chat
-- (the family's shared files write at merchants through here, and that class's own ...God says it
-- already), unless you typed one of its commands (as MageGod's)
function ns.Print(msg)
	if not (ns.inCommand or ns.IsDruid()) then return end
	print(L.PREFIX .. msg)
end

-- Fonts as shared font objects, one per file, size and outline, applied with SetFontObject.
-- Each text loading the font file itself (SetFont on the FontString) left some texts undrawn in
-- Forever: FarmGod's tabs, 23 Nov 2026, had their text, shown, at full alpha and with a width,
-- and nothing on screen. The game's font goes in first, so a font that can't load still shows
local fontObjects, fontCount = {}, 0
ns.THIN_FONT = "Fonts\\ARIALN.TTF" -- the game's narrow font, for small numbers that shouldn't weigh
function ns.UseFont(fontString, file, size, flags)
	local gameFont = GameFontNormal:GetFont()
	file, flags = file or gameFont, flags or ""
	local key = file .. "|" .. size .. "|" .. flags
	local font = fontObjects[key]
	if not font then
		fontCount = fontCount + 1
		font = CreateFont("DruidGodFont" .. fontCount)
		font:SetFont(gameFont, size, flags)
		font:SetFont(file, size, flags)
		fontObjects[key] = font
	end
	-- The font object brings its own colour and shadow: the text keeps the ones it had
	local r, g, b, a = fontString:GetTextColor()
	local sx, sy = fontString:GetShadowOffset()
	local sr, sg, sb, sa = fontString:GetShadowColor()
	fontString:SetFontObject(font)
	if r then fontString:SetTextColor(r, g, b, a) end
	if sx then fontString:SetShadowOffset(sx, sy) end
	if sr then fontString:SetShadowColor(sr, sg, sb, sa) end
end

-- The addon's round font over the game's one, in case it can't load (a new file needs the
-- game restarted)
ns.FONTS = {
	fredoka = "Interface\\AddOns\\DruidGod\\media\\FredokaOne-Regular.ttf",
	changa = "Interface\\AddOns\\DruidGod\\media\\Changa-Bold.ttf",
}
function ns.FancyFont(fontString, size, flags)
	ns.UseFont(fontString, ns.FONTS[ns.db.range.font], size, flags)
end

-- The thin letters of the bars: the game's narrow Arial, with no outline
function ns.ThinFont(fontString, size)
	ns.UseFont(fontString, ns.THIN_FONT, size, "")
end

-- Forever hides some values from addons during combat
function ns.IsSecret(value)
	return issecretvalue and issecretvalue(value) or false
end

function ns.IsDruid()
	return select(2, UnitClass("player")) == "DRUID"
end

function ns.SpellName(id)
	if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
	return (GetSpellInfo(id))
end

function ns.SpellIcon(id)
	if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(id) end
	return GetSpellTexture(id)
end

-- The spell you know of these ranks, or nil. Forever may give a spell other ids: then the
-- spellbook answers for its name (as RogueGod's)
function ns.KnownSpell(ids)
	for _, id in ipairs(ids) do
		local known
		if IsPlayerSpell then known = IsPlayerSpell(id) elseif IsSpellKnown then known = IsSpellKnown(id) end
		if known and not ns.IsSecret(known) then return id end
	end
	local name = ns.SpellName(ids[1])
	local info = name and C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(name)
	if type(info) == "table" and not ns.IsSecret(info) then
		local id = info.spellID
		if id and not ns.IsSecret(id) then return id end
		return ids[1]
	end
end

-- Do you know any of these ranks? Forever may give a spell other ids: then the spellbook
-- answers for its name
function ns.Knows(ids)
	for _, id in ipairs(ids) do
		local known
		if IsPlayerSpell then known = IsPlayerSpell(id) elseif IsSpellKnown then known = IsSpellKnown(id) end
		if known and not ns.IsSecret(known) then return true end
	end
	local name = ns.SpellName(ids[1])
	if name and C_Spell and C_Spell.GetSpellInfo then
		local info = C_Spell.GetSpellInfo(name)
		return type(info) == "table" and not ns.IsSecret(info)
	end
	return false
end

function ns.Dead()
	local dead = UnitIsDeadOrGhost("player")
	if ns.IsSecret(dead) then return false end
	return dead and true or false
end

-- The shapes. As a bear you have rage and as a cat energy; in caster form, travel, aquatic and
-- moonkin form you keep your mana. So the power the game gives you says whether you're feral
ns.POWER = {
	mana = Enum and Enum.PowerType and Enum.PowerType.Mana or 0,
	rage = Enum and Enum.PowerType and Enum.PowerType.Rage or 1,
	energy = Enum and Enum.PowerType and Enum.PowerType.Energy or 3,
}
function ns.PowerType()
	local powerType = UnitPowerType("player")
	if ns.IsSecret(powerType) then return nil end
	return powerType
end

-- Bear or cat (true), another shape or none (false), or nil when the game doesn't say
function ns.InFeralForm()
	local powerType = ns.PowerType()
	if powerType == nil then return nil end
	return powerType ~= ns.POWER.mana
end

-- The form you're in: its spell and icon, or nil in caster form
function ns.ActiveForm()
	if not (GetShapeshiftForm and GetShapeshiftFormInfo) then return end
	local index = GetShapeshiftForm()
	if not index or ns.IsSecret(index) or index == 0 then return end
	local icon, _, _, spellID = GetShapeshiftFormInfo(index)
	if ns.IsSecret(spellID) then spellID = nil end
	if ns.IsSecret(icon) then icon = nil end
	return spellID, icon
end

-- An aura container on a unit, watching these spells (a set of ids) through one slot: the game
-- shows the auras itself, secret or not, in the buttons dress fits out. nil when the game won't make
-- one or take the slot (RogueGod's helper)
function ns.AuraContainer(parent, key, filter, spells, unit, dress)
	if not (CustomAuraContainerAuraProcessingPolicy and C_UnitAuras) then return end
	local ok, box = pcall(CreateFrame, "AuraContainer", nil, parent, "CustomAuraContainerTemplate")
	if not ok or not box then return end
	box:SetAllPoints(parent)
	box:SetEnabled(false)
	box:SetAuraProcessingPolicy(CustomAuraContainerAuraProcessingPolicy.None)
	if not pcall(box.AddAuraSlot, box, key, filter, {
		candidateFilters = { includeSpellIDs = spells },
		initializeFrame = dress,
	}) then
		return
	end
	box:SetUnit(unit)
	box:SetEnabled(true)
	return box
end

-- One pixel of the screen in a frame's own units: an edge one UI unit wide comes out blurry, or
-- not at all, depending on your UI scale
function ns.OnePixel(frame)
	if not (PixelUtil and PixelUtil.GetPixelToUIUnitFactor) then return 1 end
	local scale = frame:GetEffectiveScale()
	if ns.IsSecret(scale) or not scale or scale <= 0 then return 1 end
	return PixelUtil.GetPixelToUIUnitFactor() / scale
end

-- Each module adds the function that redraws it; the options call them all
ns.refreshers = {}
function ns.RefreshAll()
	for _, refresh in ipairs(ns.refreshers) do
		refresh()
	end
end

-- Displays the player can drag around while they are unlocked
ns.movers = {}
ns.unlocked = false

function ns.PlaceFrame(frame)
	local p = ns.db.positions[frame.moverKey]
	-- Some displays sit next to something of the game's until you move them
	if not p and frame.placeDefault and frame:placeDefault() then return end
	p = p or frame.defaultPoint
	frame:ClearAllPoints()
	frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
end

-- While unlocked each display gets a box on top of it, big enough to grab
local function SizeHandle(frame)
	local w, h = frame:GetWidth() or 0, frame:GetHeight() or 0
	if ns.IsSecret(w) or ns.IsSecret(h) then w, h = 0, 0 end
	frame.mover:SetSize(max(w + 16, 140), max(h + 16, 44))
end

function ns.Movable(frame, key, defaultPoint, label)
	frame.moverKey = key
	frame.defaultPoint = defaultPoint
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	local handle = CreateFrame("Frame", nil, frame)
	handle:SetPoint("CENTER")
	handle:SetFrameLevel(frame:GetFrameLevel() + 20)
	handle:EnableMouse(true)
	handle:RegisterForDrag("LeftButton")
	handle:SetScript("OnDragStart", function()
		if not InCombatLockdown() then frame:StartMoving() end
	end)
	handle:SetScript("OnDragStop", function()
		frame:StopMovingOrSizing()
		local point, _, relPoint, x, y = frame:GetPoint()
		if x and not ns.IsSecret(x) then
			ns.db.positions[key] = { point, relPoint, x, y }
		end
	end)
	local box = handle:CreateTexture(nil, "BACKGROUND")
	box:SetAllPoints()
	box:SetColorTexture(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 0.35)
	local name = handle:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	name:SetPoint("CENTER")
	name:SetText(label)
	handle:Hide()
	frame.mover = handle
	ns.movers[key] = frame
	ns.PlaceFrame(frame)
	-- With another class the addon shows nothing: not even the spots displays hang from
	if not ns.IsDruid() then frame:Hide() end
end

function ns.SetUnlocked(on)
	-- Another class: nothing to move, and it says why, whichever way you asked (the options' button,
	-- the minimap button or the command)
	if on and not ns.IsDruid() then
		print(L.PREFIX .. L.OTHER_CLASS)
		return
	end
	if InCombatLockdown() then
		ns.Print(L.NOT_IN_COMBAT)
		return
	end
	ns.unlocked = on
	if not on then
		for _, frame in pairs(ns.movers) do ns.PlaceFrame(frame) end
	end
	ns.RefreshAll() -- while unlocked the displays show a sample, so the boxes fit them
	for _, frame in pairs(ns.movers) do
		SizeHandle(frame)
		frame.mover:SetShown(on and ns.IsDruid())
	end
	ns.Print(on and L.UNLOCKED or L.LOCKED)
end

-- Slash command words: each module adds its own
ns.commands = {}

local function Help()
	for _, line in ipairs(L.HELP) do
		print(line)
	end
end

ns.commands.unlock = function() ns.SetUnlocked(true) end
ns.commands.desbloquear = ns.commands.unlock
ns.commands.lock = function() ns.SetUnlocked(false) end
ns.commands.bloquear = ns.commands.lock
ns.commands.help = Help
ns.commands.ayuda = Help

SLASH_DRUIDGOD1 = "/druidgod"
SLASH_DRUIDGOD2 = "/druida"
SlashCmdList.DRUIDGOD = function(msg)
	local word = strlower(strtrim(msg or ""))
	if word == "" then
		if ns.ToggleOptions then ns.ToggleOptions() end
		return
	end
	local command = ns.commands[word]
	if command then
		-- What a command says is said, whatever the class
		ns.inCommand = true
		local ok, err = pcall(command, word)
		ns.inCommand = false
		if not ok then error(err, 0) end
	else
		Help()
	end
end

-- Settings saved by an older version, brought up to date. 2 (1.0.2): the interrupt warning at 30, not
-- 40; one left at 40 takes the smaller size, one made another size stays
local SETTINGS_VERSION = 2
function ns.MigrateSettings(saved, fresh)
	if not fresh and (saved.version or 1) < 2 and type(saved.interrupt) == "table" and saved.interrupt.size == 40 then
		saved.interrupt.size = defaults.interrupt.size
	end
	saved.version = SETTINGS_VERSION
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, name)
	if name ~= addonName then return end
	local fresh = DruidGodDB == nil
	DruidGodDB = Fill(DruidGodDB or {}, defaults)
	ns.db = DruidGodDB
	ns.MigrateSettings(DruidGodDB, fresh)
	self:UnregisterEvent("ADDON_LOADED")
end)
