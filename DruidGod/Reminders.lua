local _, ns = ...
local L = ns.L

-- Mark of the Wild and Thorns: an icon above your character when one is missing (grey) or in its
-- last minutes (in colour, with the time left under it). They share one look and one place: side
-- by side, always centred on one point, and dragged together. A click casts it on you. The game
-- doesn't let addons show, hide or move a button that casts during a fight, so the icons are plain
-- frames that come and go any time, and the click is a secure button laid on top of them, out of
-- combat only (as HunterGod's row does)
local SIZE, GAP = 40, 10
local DEFAULT_POINT = { "CENTER", "CENTER", 0, 200 }

-- Every rank of each buff: the name covers them all, the ids say whether you know it
local SPELLS = {
	mark = { 1126, 5232, 6756, 5234, 8907, 9884, 9885 }, -- Mark of the Wild
	gift = { 21849, 21850 }, -- Gift of the Wild: it counts as the Mark
	thorns = { 467, 782, 1075, 8914, 9756, 9910 }, -- Thorns
}
ns.REMINDER_SPELLS = SPELLS
local SLOT = { mark = "mark", gift = "mark", thorns = "thorns" }
local SLOTS = { "mark", "thorns" }
-- How long each lasts until the game says otherwise (Forever made the Mark an hour)
local DURATION = { mark = 3600, gift = 3600, thorns = 600 }

local db
local byName = {} -- buff name -> key
local known = {}
-- By slot: GetTime() when it runs out (math.huge for no end), false when it isn't on you,
-- nil while the addon hasn't seen your buffs yet
local ends = {}
local wearing = {} -- by slot: the key of the buff that's on you
local lasts = {} -- by key: how long it lasts, as the game said last time
local inCombat = false

local members = {} -- in order, left to right: { key, frame, spell, tooltip, x, click }
local fighting = false -- from the start of a fight: updates mustn't bring a button back
local group = CreateFrame("Frame", "DruidGodReminders", UIParent)
group:SetSize(SIZE, SIZE)

-- A black line one pixel wide around the outside: four strips, the top and bottom ones a pixel
-- longer each way to close the corners. A line one UI unit wide is less than a pixel at most UI
-- scales, and Forever drew it on some sides and not others
local styled = {}
local function Edges(frame)
	local px = ns.OnePixel(frame)
	local top, bottom, left, right = unpack(frame.lines)
	top:ClearAllPoints()
	top:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", -px, 0)
	top:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", px, 0)
	top:SetHeight(px)
	bottom:ClearAllPoints()
	bottom:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", -px, 0)
	bottom:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT", px, 0)
	bottom:SetHeight(px)
	left:ClearAllPoints()
	left:SetPoint("TOPRIGHT", frame, "TOPLEFT", 0, 0)
	left:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", 0, 0)
	left:SetWidth(px)
	right:ClearAllPoints()
	right:SetPoint("TOPLEFT", frame, "TOPRIGHT", 0, 0)
	right:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", 0, 0)
	right:SetWidth(px)
end

local function Style(frame)
	frame:SetSize(SIZE, SIZE)
	frame.lines = {}
	for i = 1, 4 do
		frame.lines[i] = frame:CreateTexture(nil, "BORDER")
		frame.lines[i]:SetColorTexture(0, 0, 0, 1)
	end
	frame.icon = frame:CreateTexture(nil, "ARTWORK")
	frame.icon:SetAllPoints()
	frame.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	-- The time left, fine, under the icon
	frame.text = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	frame.text:SetPoint("TOP", frame, "BOTTOM", 0, -4)
	frame.text:SetTextColor(1, 0.78, 0.45)
	styled[#styled + 1] = frame
end

local function Overlay_OnEnter(self)
	local m = self.member
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	if m.tooltip then m.tooltip(GameTooltip) end
	local line = m.clickLine and m.clickLine() or format(L.CLICK_CAST, self.spell or "?")
	GameTooltip:AddLine(line, 1, 0.62, 0.3)
	GameTooltip:Show()
end

-- The secure buttons follow the icons, out of combat
local function Sync()
	if fighting or InCombatLockdown() then return end
	for _, m in ipairs(members) do
		local click = m.click
		local spell = db and db.click and m.frame:IsShown() and not ns.unlocked and m.spell()
		if spell then
			if click.x ~= m.x then
				click:ClearAllPoints()
				click:SetPoint("CENTER", group, "CENTER", m.x, 0)
				click.x = m.x
			end
			if click:GetAttribute("spell1") ~= spell then click:SetAttribute("spell1", spell) end
			-- On you, or on the one in your group it's for
			local unit = m.unit and m.unit() or "player"
			if click:GetAttribute("unit1") ~= unit then click:SetAttribute("unit1", unit) end
			click.spell = spell
			click:Show()
		else
			click:Hide()
		end
	end
end

-- Side by side, centred on the group's point
local function Layout()
	local shown = {}
	for _, m in ipairs(members) do
		if m.frame:IsShown() then shown[#shown + 1] = m end
	end
	local total = #shown * SIZE + max(#shown - 1, 0) * GAP
	local x = (SIZE - total) / 2
	for _, m in ipairs(shown) do
		if m.x ~= x then
			m.frame:ClearAllPoints()
			m.frame:SetPoint("CENTER", group, "CENTER", x, 0)
			m.x = x
		end
		x = x + SIZE + GAP
	end
	group:SetSize(max(total, SIZE), SIZE)
	group:SetShown(#shown > 0 or (ns.unlocked and ns.IsDruid()))
	Sync()
end

-- A reminder joins the row. spell: what a click casts while it shows; tooltip: lines above the click's
local function Add(key, spell, tooltip, unit)
	local frame = CreateFrame("Frame", "DruidGodReminder" .. key, group)
	frame:Hide()
	Style(frame)
	local m = { key = key, frame = frame, spell = spell, tooltip = tooltip, unit = unit }
	local click = CreateFrame("Button", "DruidGodReminderClick" .. key, UIParent, "SecureActionButtonTemplate")
	click:SetSize(SIZE, SIZE)
	click:SetFrameStrata("MEDIUM")
	click:SetFrameLevel(10)
	click:RegisterForClicks("AnyUp", "AnyDown")
	-- Only the left button casts, and on you, not on whoever you have targeted
	click:SetAttribute("type1", "spell")
	click:SetAttribute("unit1", "player")
	click:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	click:SetScript("OnEnter", Overlay_OnEnter)
	click:SetScript("OnLeave", GameTooltip_Hide)
	click:Hide()
	click.member = m
	m.click = click
	members[#members + 1] = m
	return m
end

local function Learn()
	wipe(byName)
	for key, ids in pairs(SPELLS) do
		local name = ns.SpellName(ids[1])
		if name then byName[name] = key end
		known[key] = ns.Knows(ids)
	end
end

local function AurasHidden()
	return C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()
end

-- Reads your buffs; false when the game hides them (in combat, in Forever). Then what you
-- cast keeps the count
local function Scan()
	if AurasHidden() or not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return false end
	local found = {}
	for i = 1, 40 do
		local aura = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
		if not aura then break end
		if ns.IsSecret(aura) or ns.IsSecret(aura.name) or ns.IsSecret(aura.expirationTime) then return false end
		local key = byName[aura.name]
		local slot = key and SLOT[key]
		if slot and not found[slot] then
			local duration = aura.duration
			if type(duration) == "number" and not ns.IsSecret(duration) and duration > 0 then lasts[key] = duration end
			local expires = aura.expirationTime
			found[slot] = { key = key, ends = type(expires) == "number" and expires > 0 and expires or math.huge }
		end
	end
	for _, slot in ipairs(SLOTS) do
		ends[slot] = found[slot] and found[slot].ends or false
		wearing[slot] = found[slot] and found[slot].key
	end
	return true
end

local function Clock(seconds)
	seconds = floor(seconds)
	if seconds >= 3600 then
		return format("%d:%02d:%02d", floor(seconds / 3600), floor(seconds % 3600 / 60), seconds % 60)
	end
	return format("%d:%02d", floor(seconds / 60), seconds % 60)
end

-- Free to put a buff on: alive, not on a flight
local function Free()
	if ns.Dead() then return false end
	return not (UnitOnTaxi and UnitOnTaxi("player"))
end

-- What a slot should show now: the seconds left (0 when it's missing), or nil for nothing
local function Due(slot)
	if not (db.enabled and db[slot] and known[slot]) then return end
	if inCombat and not db.combat then return end
	local e = ends[slot]
	if e == nil then return end -- your buffs not seen yet
	if e == false then return 0 end
	local left = e - GetTime()
	if left > db.warnMinutes * 60 then return end
	return max(left, 0)
end

local byKey = {}
local gatherPick -- the gathering tracking the reminder shows: { key, spell, icon }, or nil
local groupPick -- the group's missing buff: GroupBuffs.lua's { spell, icon, count, unit, text, click }

-- The form you fight in, missing: in a fight (after 2 seconds in caster form: a quick heal or a
-- shift isn't it) or about to pull, in caster form when you fight as a cat, a bear or a moonkin. The
-- one you fight in is the one you pick, or (auto) the one you spent most of your last fight in: a
-- healer who ends up in caster form gets no reminder. A click takes it, out of combat
local FORMS = { cat = { 768 }, bear = { 9634, 5487 }, moonkin = { 24858 } } -- Dire Bear before Bear
ns.FIGHT_FORMS = FORMS
local GRACE = 2
local formSpell -- what a click casts: the form's name
local formTime = {} -- in this fight: seconds spent in each shape
local casterSince -- in a fight, since when you're in caster form
local formNames -- form spell name -> cat | bear | moonkin | travel

-- The shape you're in now: cat | bear | moonkin | travel (travel or aquatic) | none (caster form)
local function Shape()
	local powerType = ns.PowerType()
	if powerType == ns.POWER.energy then return "cat" end
	if powerType == ns.POWER.rage then return "bear" end
	local spell = ns.ActiveForm()
	if not spell then return "none" end
	if not formNames then
		formNames = {}
		for kind, ids in pairs({ moonkin = { 24858 }, travel = { 783, 1066 } }) do
			for _, id in ipairs(ids) do
				local name = ns.SpellName(id)
				if name then formNames[name] = kind end
			end
		end
	end
	return formNames[ns.SpellName(spell) or ""] or "travel"
end
ns.Shape = Shape

-- The form you fight in: the one you picked, or the one of your last fight; nil for none
local function WantedForm()
	local o = ns.db.form
	local want = o.choice == "auto" and o.lastForm or o.choice
	if want and FORMS[want] then return want end
end

-- About to pull: an enemy you can attack targeted, out of combat. Then the reminder shows too, and a
-- click fixes it, as the game lets that click work only out of a fight
local function AboutToPull()
	if not UnitExists("target") then return false end
	local hostile = UnitCanAttack("player", "target")
	if ns.IsSecret(hostile) or not hostile then return false end
	local dead = UnitIsDeadOrGhost("target")
	return not (dead and not ns.IsSecret(dead))
end

local function FormDue(now)
	local o = ns.db.form
	local want = WantedForm()
	if not (o.enabled and want and ns.IsDruid() and Free()) then return end
	if IsMounted and IsMounted() then return end
	local spell = ns.KnownSpell(FORMS[want])
	if not spell or Shape() ~= "none" then return end
	if inCombat then
		if not casterSince or now - casterSince < GRACE then return end
	elseif not AboutToPull() then
		return
	end
	return spell
end

function ns.UpdateReminders()
	if not db then return end
	-- Another class: nothing, not even the samples to drag (its own ...God shows its reminders)
	if not ns.IsDruid() then
		gatherPick, groupPick, formSpell = nil, nil, nil
		for _, m in ipairs(members) do m.frame:Hide() end
		Layout()
		return
	end
	for _, slot in ipairs(SLOTS) do
		local frame = byKey[slot].frame
		local left
		if ns.unlocked then
			if db[slot] then left = slot == "mark" and 0 or 95 end -- samples to drag
		elseif ns.IsDruid() and Free() then
			left = Due(slot)
		end
		if left then
			-- Grey while it's missing, in colour with its time left while it runs out
			local key = wearing[slot] or slot
			frame.icon:SetTexture(ns.SpellIcon(SPELLS[key == "gift" and "gift" or slot][1]))
			frame.icon:SetDesaturated(left == 0)
			frame.text:SetText(left > 0 and Clock(left) or "")
			frame:Show()
		else
			frame:Hide()
		end
	end
	-- Herbalism or Mining without Find Herbs or Find Minerals on, out in the world (Gathering.lua
	-- says which): its icon, grey, and a click puts it on. Not in a fight
	local gather = byKey.gather.frame
	if ns.unlocked then
		gatherPick = ns.db.gather.enabled and { icon = ns.SpellIcon(ns.GATHER[1].spell) } or nil
	elseif ns.IsDruid() and not inCombat and Free() then
		gatherPick = ns.GatherReminder()
	else
		gatherPick = nil
	end
	if gatherPick then
		gather.icon:SetTexture(gatherPick.icon)
		gather.icon:SetDesaturated(true)
		gather.text:SetText("")
		gather:Show()
	else
		gather:Hide()
	end
	-- In a group, someone without your Mark (GroupBuffs.lua): its icon, how many lack it, and a click
	-- casts it on the first of them in range. Out of combat
	local party = byKey.group.frame
	if ns.unlocked then
		groupPick = ns.db.groupBuffs.enabled and { icon = ns.SpellIcon(SPELLS.mark[1]), count = 2 } or nil
	elseif ns.IsDruid() and not inCombat and Free() then
		groupPick = ns.GroupBuffReminders()[1]
	else
		groupPick = nil
	end
	if groupPick then
		party.icon:SetTexture(groupPick.icon)
		party.icon:SetDesaturated(false)
		party.text:SetText(tostring(groupPick.count))
		party:Show()
	else
		party:Hide()
	end
	local form = byKey.form.frame
	local now = GetTime()
	local spell
	if ns.unlocked then
		spell = ns.db.form.enabled and FORMS.cat[1] or nil
	else
		spell = FormDue(now)
	end
	formSpell = spell and ns.SpellName(spell)
	if spell then
		form.icon:SetTexture(ns.SpellIcon(spell))
		form.icon:SetDesaturated(true)
		form.text:SetText("")
		form:Show()
	else
		form:Hide()
	end
	Layout()
end

-- In a fight: how long in each shape, and since when in caster form
local function TrackShape(dt)
	if not inCombat then return end
	local shape = Shape()
	formTime[shape] = (formTime[shape] or 0) + dt
	if shape == "none" then
		casterSince = casterSince or GetTime()
	else
		casterSince = nil
	end
end

-- The fight is over: the shape you spent most of it in is the one you fight in (travel doesn't count)
local function FightOver()
	local best, most = nil, 0
	for _, shape in ipairs({ "cat", "bear", "moonkin", "none" }) do
		if (formTime[shape] or 0) > most then best, most = shape, formTime[shape] end
	end
	if best then ns.db.form.lastForm = best ~= "none" and best or nil end
	wipe(formTime)
	casterSince = nil
end
ns.FormFightOver, ns.TrackShape = FightOver, TrackShape -- for the tests

-- Gathering.lua says when your tracking changes or you go in or out of an instance
function ns.GatherChanged()
	if db then ns.UpdateReminders() end
end

-- What a click casts: the buff the reminder is for, on you
local function Spell(slot)
	return function()
		return known[slot] and ns.SpellName(SPELLS[slot][1])
	end
end

for _, slot in ipairs(SLOTS) do
	byKey[slot] = Add(slot, Spell(slot), function(tip)
		tip:AddLine(ns.SpellName(SPELLS[slot][1]) or slot, 1, 1, 1)
		local left = byKey[slot].frame.text:GetText()
		if left and left ~= "" then tip:AddLine(left, 1, 0.78, 0.45) end
	end)
end
byKey.gather = Add("gather", function() return gatherPick and gatherPick.spell end, function(tip)
	tip:AddLine(L.GATHER_MISSING, 1, 1, 1)
end)
byKey.group = Add("group", function() return groupPick and groupPick.unit and groupPick.spell end, function(tip)
	if groupPick and groupPick.text then tip:AddLine(groupPick.text, 1, 1, 1) end
end, function() return groupPick and groupPick.unit end)
byKey.group.clickLine = function() return groupPick and groupPick.click end
-- GroupBuffs.lua says when your group or its buffs change
ns.GroupBuffsChanged = function() if db then ns.UpdateReminders() end end
byKey.form = Add("form", function() return formSpell end, function(tip)
	tip:AddLine(format(L.FORM_MISSING, formSpell or "?"), 1, 1, 1)
end)

-- A cast of one of them: out of combat your buffs say whether it went on you (it can go on anyone);
-- in combat they're hidden, so it's taken as being on you
local function Cast(spellID)
	local key = byName[ns.SpellName(spellID) or ""]
	if not key then return end
	if Scan() then return end
	local slot = SLOT[key]
	ends[slot] = GetTime() + (lasts[key] or DURATION[key])
	wearing[slot] = key
end

-- /druidgod buffs: what the addon sees
local function Describe(slot)
	if not known[slot] then return L.BUFF_NOT_KNOWN end
	local e = ends[slot]
	if e == nil then return L.BUFF_UNKNOWN end
	if e == false then return L.BUFF_NONE end
	local name = ns.SpellName(SPELLS[wearing[slot] or slot][1]) or slot
	if e == math.huge then return format(L.BUFF_ON, name) end
	local left = Clock(max(e - GetTime(), 0))
	-- The buff's name only when it isn't the one the line is about: the Gift for the Mark
	if wearing[slot] == "gift" then return format(L.BUFF_LEFT, name, left) end
	return format(L.BUFF_TIME, left)
end

local function BuffsReport()
	Learn()
	local seen = Scan()
	ns.Print(format(L.BUFFS_REPORT, ns.SpellName(SPELLS.mark[1]) or "Mark of the Wild", Describe("mark"),
		ns.SpellName(SPELLS.thorns[1]) or "Thorns", Describe("thorns")))
	local want = WantedForm()
	ns.Print(format(L.FORM_REPORT, want and (ns.SpellName(FORMS[want][#FORMS[want]]) or want) or L.FORM_NONE))
	if ns.FoodReport then ns.FoodReport() end
	if not seen then
		ns.Print(L.BUFFS_HIDDEN)
		return
	end
	local names = {}
	for i = 1, 40 do
		local aura = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
		if not aura then break end
		names[#names + 1] = aura.name
	end
	ns.Print(format(L.BUFFS_SEEN, #names > 0 and table.concat(names, ", ") or L.BUFF_NONE))
	ns.UpdateReminders()
end
ns.commands.buffs = BuffsReport
ns.commands.bufos = BuffsReport

-- /druidgod gather: the gathering tracking reminder on or off
local function GatherToggle()
	ns.db.gather.enabled = not ns.db.gather.enabled
	ns.Print(ns.db.gather.enabled and L.GATHER_ON or L.GATHER_OFF)
	ns.UpdateReminders()
end
ns.commands.gather = GatherToggle
ns.commands.recoleccion = GatherToggle
ns.commands["recolección"] = GatherToggle

-- For the tests
function ns.ReminderState(slot)
	return { frame = byKey[slot].frame, click = byKey[slot].click, ends = ends[slot], wearing = wearing[slot], group = group }
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, unit, _, spellID)
	if event == "PLAYER_LOGIN" then
		db = ns.db.reminders
		for _, frame in ipairs(styled) do ns.UseFont(frame.text, ns.THIN_FONT, 17, "OUTLINE") end
		ns.Movable(group, "reminders", DEFAULT_POINT, L.REMINDERS_NAME)
		table.insert(ns.refreshers, ns.UpdateReminders)
		inCombat = UnitAffectingCombat("player") and true or false
		Learn()
		Scan()
		self:RegisterUnitEvent("UNIT_AURA", "player")
		self:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
		self:RegisterEvent("PLAYER_REGEN_DISABLED")
		self:RegisterEvent("PLAYER_REGEN_ENABLED")
		self:RegisterEvent("SPELLS_CHANGED")
		-- Dying, coming back, flights: when a buff can be put on
		for _, name in ipairs({ "PLAYER_LEVEL_UP", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST",
			"PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED",
			"PLAYER_TARGET_CHANGED", "UPDATE_SHAPESHIFT_FORM", "PLAYER_MOUNT_DISPLAY_CHANGED" }) do
			pcall(self.RegisterEvent, self, name)
		end
		-- The time left ticks on its own
		local since = 0
		self:SetScript("OnUpdate", function(_, dt)
			since = since + dt
			if since < 0.25 then return end
			TrackShape(since)
			since = 0
			ns.UpdateReminders()
		end)
	elseif event == "UNIT_AURA" then
		Scan()
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		if unit ~= "player" or not spellID or ns.IsSecret(spellID) then return end
		Cast(spellID)
	elseif event == "PLAYER_REGEN_DISABLED" then
		-- The last moment the game lets the buttons go: none left to click in the fight
		inCombat, fighting = true, true
		-- Let go of the row too: a button still anchored to it can't follow it in the fight
		for _, m in ipairs(members) do
			m.click:Hide()
			m.click:ClearAllPoints()
			m.click.x = nil
		end
		wipe(formTime)
		casterSince = Shape() == "none" and GetTime() or nil
	elseif event == "PLAYER_REGEN_ENABLED" then
		inCombat, fighting = false, false
		FightOver()
		Scan()
	elseif event == "SPELLS_CHANGED" or event == "PLAYER_LEVEL_UP" then
		Learn()
	elseif event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" then
		-- The screen's pixel changes with the UI scale and the window's size
		for _, frame in ipairs(styled) do Edges(frame) end
	end
	ns.UpdateReminders()
end)

-- The edges once the frames know their scale
local edgesDone = CreateFrame("Frame")
edgesDone:RegisterEvent("PLAYER_LOGIN")
edgesDone:SetScript("OnEvent", function()
	for _, frame in ipairs(styled) do Edges(frame) end
end)
