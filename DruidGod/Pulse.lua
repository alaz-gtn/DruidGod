local _, ns = ...
local L = ns.L

-- When one of your big cooldowns is back: its icon big in the middle of the screen, fading fast.
-- MageGod's pulse for Blink, for a list of spells, as RogueGod has it. In combat Forever hides how
-- long a cooldown has left, but not whether it is running: the pulse comes when a spell goes from
-- cooling down to ready, if that was its own cooldown and not the global one. Only the spells you
-- know, and only the ones you pick
local WATCH = {
	{ key = "innervate", ids = { 29166 } }, -- 6 min
	{ key = "rebirth", ids = { 20484, 20739, 20742, 20747, 20748 } }, -- 30 min
	{ key = "swiftness", ids = { 17116 } }, -- Nature's Swiftness, 3 min
	{ key = "tranquility", ids = { 740, 8918, 9862, 9863 } }, -- 5 min
	{ key = "barkskin", ids = { 22812 } }, -- 1 min
	{ key = "frenzied", ids = { 22842, 22895, 22896 } }, -- Frenzied Regeneration, 3 min
	{ key = "challengingRoar", ids = { 5209 } }, -- 10 min
	{ key = "dash", ids = { 1850, 9821 } }, -- 5 min
	{ key = "bash", ids = { 5211, 6798, 8983 } }, -- 1 min
	{ key = "enrage", ids = { 5229 } }, -- 1 min
	{ key = "tigersFury", ids = { 5217, 6793, 9845, 9846 } }, -- 30 sec
	{ key = "feralCharge", ids = { 16979 } }, -- 15 sec
	{ key = "swiftmend", ids = { 18562 } }, -- 15 sec
}
ns.PULSE_WATCH = WATCH
local DEFAULT_POINT = { "CENTER", "CENTER", 0, 70 }
local GCD_MAX = 2.5 -- no global cooldown lasts this long: a longer wait was the spell's own
local POLL = 0.1
-- The pulse: it pops in, holds, and fades while it grows
local POP, HOLD, FADE = 0.12, 0.3, 0.55
local SHINE = 0.5
local STAR = "Interface\\Cooldown\\star4"

local db
local place, art
local playing -- when the pulse started
local showing -- the spell it shows

local function Draw(parent)
	local a = {}
	a.shine = parent:CreateTexture(nil, "BACKGROUND")
	a.shine:SetPoint("CENTER")
	a.shine:SetTexture(STAR)
	a.shine:SetBlendMode("ADD")
	a.shine:SetAlpha(0)
	a.box = CreateFrame("Frame", nil, parent)
	a.box:SetPoint("CENTER")
	a.edge = a.box:CreateTexture(nil, "BACKGROUND")
	a.edge:SetColorTexture(0, 0, 0, 1)
	a.icon = a.box:CreateTexture(nil, "ARTWORK")
	a.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	a.edge:SetAllPoints(a.box)
	return a
end

-- Is it cooling down? nil when the game won't say
local function Cooling(spell)
	local info = C_Spell.GetSpellCooldown(spell)
	if type(info) ~= "table" or ns.IsSecret(info) then return nil end
	local active = info.isActive
	if active == nil or ns.IsSecret(active) then
		local duration = info.duration
		if duration == nil or ns.IsSecret(duration) then return nil end
		active = duration > 0
	end
	return active and true or false, info
end
ns.SpellCooling = Cooling

-- Is the global cooldown running? nil when the game won't say. While it runs, any spell shows as
-- cooling down: that alone says nothing about its own cooldown
local GCD_SPELL = 61304
local function GlobalRunning()
	local info = C_Spell.GetSpellCooldown(GCD_SPELL)
	if type(info) ~= "table" or ns.IsSecret(info) then return nil end
	local active = info.isActive
	if active == nil or ns.IsSecret(active) then
		local duration = info.duration
		if duration == nil or ns.IsSecret(duration) then return nil end
		active = duration > 0
	end
	return active and true or false
end

-- Silenced, stunned, or your school locked out: the game shows every spell cooling down until it
-- ends, and that says nothing about their own cooldowns. nil when the game won't say
local function Locked(spell)
	if C_Spell.GetSpellLossOfControlCooldown then
		local _, duration = C_Spell.GetSpellLossOfControlCooldown(spell)
		if type(duration) == "number" and not ns.IsSecret(duration) and duration > 0 then return true end
	end
	if C_LossOfControl and C_LossOfControl.GetActiveLossOfControlDataCount then
		local count = C_LossOfControl.GetActiveLossOfControlDataCount()
		if type(count) == "number" and not ns.IsSecret(count) then return count > 0 end
	end
end

-- Is that its own cooldown and not the global one? nil when the game won't say. What the game says
-- outright goes first; then what the others say (alone, from Alone below); its timer only last,
-- since in a fight it may count the global one with no way to tell
local function Own(spell, info, alone)
	local duration = info.duration
	if duration and not ns.IsSecret(duration) then return duration > GCD_MAX end
	local gcd = info.isOnGCD
	if gcd ~= nil and not ns.IsSecret(gcd) then return not gcd end
	if alone ~= nil then return alone end
	if C_Spell.GetSpellCooldownDuration then
		local timer = C_Spell.GetSpellCooldownDuration(spell, true)
		local zero = timer and timer.IsZero and timer:IsZero()
		-- While the global one runs this may count it too: it can't tell then
		if zero ~= nil and not ns.IsSecret(zero) then
			if not zero and GlobalRunning() ~= false then return nil end
			return not zero
		end
	end
end

-- These wait for the global cooldown, and a silence shows them all cooling down at once. One of
-- them ready says none of that is running, so another one still cooling down is on its own
-- cooldown. Wrath goes with them as a yardstick: no cooldown of its own, and every druid knows it
-- from level 1. Never one off the global cooldown (Nature's Swiftness, Enrage, Feral Charge, Tiger's
-- Fury, Dash): ready while it runs, it would take the global one for a spell's own. Read once per
-- look, for all of them
local SHARED = { innervate = true, rebirth = true, tranquility = true, barkskin = true, frenzied = true,
	challengingRoar = true, bash = true, swiftmend = true }
local WRATH = { 5176 }
local wrath -- the rank you know
local coolingNow = {}

-- Is it cooling down on its own? true: another one is ready. false: all of them are cooling down,
-- the others not on their own cooldowns either. nil when it can't tell (only one of them known)
local function Alone(key)
	if not SHARED[key] then return nil end
	local any = false
	for _, w in ipairs(WATCH) do
		if w.key ~= key and SHARED[w.key] then
			local c = coolingNow[w.key]
			if c == false then return true end
			if c == true and not (w.real or w.own) then any = true end
		end
	end
	local c = coolingNow.wrath
	if c == false then return true end
	if c == true then any = true end
	if any then return false end
end

-- How it looks t seconds in: its alpha, its size, and the shine's
local function Frame(t)
	local alpha, scale
	if t < POP then
		alpha, scale = t / POP, 0.6 + 0.4 * t / POP
	elseif t < POP + HOLD then
		alpha, scale = 1, 1
	else
		local f = min((t - POP - HOLD) / FADE, 1)
		alpha, scale = 1 - f, 1 + 0.3 * f
	end
	local shine = t < SHINE and (1 - t / SHINE) * 0.9 or 0
	return alpha, scale, shine, 0.8 + 1.2 * min(t / SHINE, 1)
end

local function Paint(alpha, scale, shine, shineScale)
	local size = db.size
	art.box:SetAlpha(alpha * db.alpha / 100)
	art.box:SetSize(size * scale, size * scale)
	local px = ns.OnePixel(place)
	art.icon:ClearAllPoints()
	art.icon:SetPoint("TOPLEFT", art.box, "TOPLEFT", px, -px)
	art.icon:SetPoint("BOTTOMRIGHT", art.box, "BOTTOMRIGHT", -px, px)
	art.shine:SetAlpha(shine * db.alpha / 100)
	art.shine:SetSize(size * 1.6 * shineScale, size * 1.6 * shineScale)
end

local function FirstWatched()
	for _, w in ipairs(WATCH) do
		if db.spells[w.key] then return w end
	end
	return WATCH[1]
end

-- While unlocked it stays up to be dragged
local function Rest()
	if playing then return end
	place:SetSize(db.size, db.size)
	if ns.unlocked and db.enabled and ns.IsDruid() then
		local w = FirstWatched()
		art.icon:SetTexture(ns.SpellIcon(w.spell or w.ids[1]))
		place:Show()
		Paint(1, 1, 0, 1)
	else
		place:Hide()
	end
end

local function Animate()
	local t = GetTime() - playing
	if t >= POP + HOLD + FADE then
		playing = nil
		Rest()
		return
	end
	Paint(Frame(t))
end

-- The pulse for a spell (by its id)
function ns.PulseSpell(spell)
	showing = spell
	art.icon:SetTexture(ns.SpellIcon(spell))
	art.shine:SetVertexColor(db.color.r, db.color.g, db.color.b)
	playing = GetTime()
	place:SetSize(db.size, db.size)
	place:Show()
	Paint(Frame(0))
end

function ns.StylePulse()
	if not place then return end
	art.shine:SetVertexColor(db.color.r, db.color.g, db.color.b)
	Rest()
end

-- Checks whether one spell is back
local function Check(w, now)
	if not w.spell then return end
	local cooling, info = Cooling(w.spell)
	if cooling == nil then
		w.blind = w.blind or now
		return
	end
	-- After a stretch where the game wouldn't say, what it says now may be old news
	local stale = w.blind and now - w.blind > 1
	w.blind = nil
	-- Half a second more: the game may say the silence is over a moment before the spells
	if cooling and not w.real and Locked(w.spell) then w.lockedAt = now end
	if cooling and not w.real and w.lockedAt and now - w.lockedAt < 0.5 then
		-- What it shows now may be the silence's: its wait starts again when that is over
		w.own, w.since = false, now
	elseif cooling then
		local alone
		if not w.real and not w.own then alone = Alone(w.key) end
		local own = not w.own and Own(w.spell, info, alone)
		if own then w.own, w.real = true, true end
		-- Only the global cooldown, as the game says: its time doesn't count. Spells cast one after
		-- another chain them for longer than any one, and that isn't the spell's own coming back.
		-- In combat it may not say whose it is: while the global one runs, the wait doesn't start
		local global = not w.own and own == nil and GlobalRunning()
		if w.own then
			w.since = w.since or now
			w.real = true
		elseif own == false or global and not w.real then
			w.since = now -- the global one, or maybe: its wait starts afresh
		else
			w.since = w.since or now
			if global == false then w.real = true end -- the global one is over and it still cools down
		end
	elseif w.since then
		if not stale and (w.own or now - w.since > GCD_MAX) and db.enabled and db.spells[w.key] and ns.IsDruid()
			and not ns.Dead() then
			ns.PulseSpell(w.spell)
		end
		w.since, w.own, w.real, w.lockedAt = nil, false, nil, nil
	elseif w.own and w.castAt and now - w.castAt > 1 then
		w.own, w.real = false, nil -- the cast never showed a cooldown
	end
end

local function Busy(w)
	return w.since or w.own
end

-- One look at all of them: is any still to come back?
local function Look()
	for _, w in ipairs(WATCH) do
		local c
		if SHARED[w.key] and w.spell then c = Cooling(w.spell) end
		coolingNow[w.key] = c
	end
	local c
	if wrath then c = Cooling(wrath) end
	coolingNow.wrath = c
	local now, any = GetTime(), false
	for _, w in ipairs(WATCH) do
		Check(w, now)
		any = any or Busy(w)
	end
	return any
end

-- Watched often only while one is cooling down, or just cast
local poller = CreateFrame("Frame")
poller:Hide()
local waited = 0
poller:SetScript("OnUpdate", function(self, elapsed)
	waited = waited + elapsed
	if waited < POLL then return end
	waited = 0
	if not Look() then self:Hide() end
end)

local function Watch()
	if Look() then poller:Show() end
end

local function Resolve()
	for _, w in ipairs(WATCH) do
		w.spell = ns.KnownSpell(w.ids)
	end
	wrath = ns.KnownSpell(WRATH)
end

-- The spell's name as the game writes it
function ns.PulseName(key)
	for _, w in ipairs(WATCH) do
		if w.key == key then return ns.SpellName(w.ids[1]) or key end
	end
	return key
end

-- /druidgod pulse: shows it
local function Test()
	if not ns.IsDruid() then return end
	local w = FirstWatched()
	ns.PulseSpell(w.spell or w.ids[1])
end
ns.TestPulse = Test
ns.commands.pulse = Test
ns.commands.listo = Test

-- For the tests
function ns.PulseState()
	return { place = place, art = art, watch = WATCH, poller = poller, showing = showing }
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, unit, _, spellID)
	if event == "PLAYER_LOGIN" then
		self:UnregisterEvent("PLAYER_LOGIN") -- built once
		db = ns.db.pulse
		place = CreateFrame("Frame", "DruidGodPulse", UIParent)
		place:SetFrameStrata("HIGH")
		place:SetSize(db.size, db.size)
		place:Hide()
		art = Draw(place)
		place:SetScript("OnUpdate", function()
			if playing then Animate() end
		end)
		ns.Movable(place, "pulse", DEFAULT_POINT, L.PULSE_NAME)
		table.insert(ns.refreshers, ns.StylePulse)
		Resolve()
		self:RegisterEvent("SPELL_UPDATE_COOLDOWN")
		self:RegisterEvent("SPELLS_CHANGED")
		self:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
		ns.StylePulse()
		Watch()
	elseif event == "SPELLS_CHANGED" then
		Resolve()
		Watch()
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		if unit ~= "player" or not spellID or ns.IsSecret(spellID) then return end
		local name = ns.SpellName(spellID)
		for _, w in ipairs(WATCH) do
			-- The same spell, maybe under another number
			if w.spell and (spellID == w.spell or (name and name == ns.SpellName(w.spell))) then
				w.own, w.castAt = true, GetTime()
			end
		end
		Watch()
	elseif event == "SPELL_UPDATE_COOLDOWN" then
		Watch()
	end
end)
