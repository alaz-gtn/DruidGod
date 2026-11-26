local _, ns = ...
local L = ns.L

-- The druid's procs, drawn around you:
-- - Clearcasting (Omen of Clarity, trained at level 20 in Forever: your next spell or ability costs
--   nothing): leaves rising up both sides of you, a gust of them as it comes, then calmer
-- - Eclipse (Balance talent: each Wrath makes your next two Starfires faster, up to four charges): a
--   crescent moon over your head, with its charges in it. It comes down onto you with a flash, then
--   glows softly while it lasts
-- - Nature's Grace (Balance talent: a spell crit makes you cast 10% faster for 3 sec): a ring of
--   golden rays at your feet, turning
-- - Poised (trained at level 32: at full energy out of combat, your next cat ability costs 10 less):
--   three claw marks at your feet. It lasts until you use it: no countdown
-- - Nature's Swiftness (Restoration talent, on a 3 minute cooldown: your next Nature spell is
--   instant): a green swirl round your waist, until you cast
-- - Innervate (trained at level 40; with Dreamstate you also get it when you cast it on someone
--   else): blue motes rising up through you, with its 20 seconds
-- Each one only once you know what gives it: a build doesn't see what it can't get.
-- Forever keeps your buffs from addons in combat, so the game shows them itself, as HunterGod's procs,
-- MageGod's lightning and ForeverAuras do: an aura container watches your buffs for each proc, the
-- drawing goes inside its button, and the game plays the animations it's given: the burst once as the
-- buff comes, the calm ones over and over while it's on. Nothing in there can be touched in combat;
-- the addon only builds it, and fits it to your settings out of combat
local MEDIA = "Interface\\AddOns\\DruidGod\\media\\"
local HEIGHT = 500
local SIDE_WIDTH = 110 -- room for a column of leaves and its glow
local MOON_Y = 165 -- the moon, over your head
local RING_Y = -150 -- the rays and the claw marks, on the ground at your feet
local SWIRL_Y = -55 -- the swirl, round your waist
local TIMER_Y = -200 -- the leaves' seconds, under your feet
local TIMER2_Y = -228 -- Innervate's, under those
local RISE = { 1.7, 2.0 } -- one round of each column's leaves while it lasts: apart, so they don't move as one
local GUST = 0.55 -- one round of the gust as it comes: it plays three, the last one fading out
local TURN = 3.2 -- the rays going a twelfth of the way round
local SPIN = 1.6 -- the swirl going a third of the way round
local DRIFT = 2.6 -- one round of the motes rising
local LAND = 0.3 -- the moon coming down onto you
local BREATH = 1.3 -- each half of a glow's breath
local TEST_SECONDS = 5
local DEFAULT_POINT = { "CENTER", "CENTER", 0, -20 } -- a little under the middle, around your character

-- spells: the buff each proc leaves on you; source: what you must know for it to come (a talent or a
-- trained spell); seconds: how long the buff lasts, for the sample's countdown; endless: it lasts
-- until you use it, so it has no countdown and an aura with no end isn't taken for a passive
local EFFECTS = {
	{ key = "clearcasting", spells = { 16870 }, source = { 16864 }, seconds = 15 },
	{ key = "eclipse", spells = { 408255, 441260 }, source = { 408248 }, seconds = 15, charges = 2 },
	{ key = "grace", spells = { 16886 }, source = { 16880 }, seconds = 3 },
	{ key = "poised", spells = { 1328827 }, source = { 1328829 }, endless = true },
	{ key = "swiftness", spells = { 17116 }, source = { 17116 }, endless = true },
	{ key = "innervate", spells = { 29166 }, source = { 29166 }, seconds = 20 },
}
local byKey = {}
ns.PROC_KEYS, ns.PROC_SPELLS, ns.PROC_SOURCES = {}, {}, {}
for _, e in ipairs(EFFECTS) do
	byKey[e.key] = e
	e.default, e.sourceSet = {}, {}
	for _, id in ipairs(e.spells) do e.default[id] = true end
	for _, id in ipairs(e.source) do e.sourceSet[id] = true end
	ns.PROC_KEYS[#ns.PROC_KEYS + 1] = e.key
	ns.PROC_SPELLS[e.key] = e.spells
	ns.PROC_SOURCES[e.key] = e.source[1] -- for the options' icons
end

-- You know what gives it: the talent learned, or the spell trained
local function Known(e)
	return ns.Knows(e.source)
end
function ns.ProcKnown(key)
	return Known(byKey[key])
end

local db
local place, spot -- where it all goes (the box you drag), and the samples you see while moving it or trying it
local pending -- something to do once the fight is over
local formatter -- how the game writes the seconds left: a plain number, rounded up
local arts = {} -- every drawing, to fit them to your settings

local function SpellName(id)
	local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
	if name and not ns.IsSecret(name) then return name end
end

-- "Clearcasting", "Eclipse", "Nature's Grace": its spells' names as the game writes them
function ns.ProcName(key)
	local names, seen = {}, {}
	for _, id in ipairs(byKey[key].spells) do
		local name = SpellName(id)
		if name and not seen[name] then
			seen[name] = true
			names[#names + 1] = name
		end
	end
	return #names > 0 and table.concat(names, " / ") or key
end

local function Width()
	return 2 * db.gap + SIDE_WIDTH
end

-- A colour taken toward white: the core of a light is nearly white whatever its colour
local function Mix(c, toWhite)
	return c.r + (1 - c.r) * toWhite, c.g + (1 - c.g) * toWhite, c.b + (1 - c.b) * toWhite
end

-- Your colour, the space between the leaves' sides and the strength of each layer
local function Fit(art)
	local color = db[art.key].color
	for _, entry in ipairs(art.tinted) do
		pcall(entry[1].SetVertexColor, entry[1], Mix(color, entry[2]))
	end
	for _, entry in ipairs(art.placed) do
		local texture, side, y = entry[1], entry[2], entry[3]
		pcall(texture.ClearAllPoints, texture)
		pcall(texture.SetPoint, texture, "CENTER", art.parent, "CENTER", side * db.gap, y)
	end
	pcall(art.calm.SetAlpha, art.calm, db.calm / 100)
	pcall(art.strike.SetAlpha, art.strike, db.alpha / 100)
	-- The seconds left: the range's font, outlined, in a lighter shade of the colour; the moon's a
	-- little smaller
	local font = ns.FONTS and ns.FONTS[ns.db.range.font]
	if art.timer then
		local size = art.key == "eclipse" and max(floor(db.timerSize * 0.8), 10) or db.timerSize
		pcall(ns.UseFont, art.timer, font, size, "OUTLINE")
		pcall(art.timer.SetTextColor, art.timer, Mix(color, 0.55))
		pcall(art.timer.SetShown, art.timer, db.timer and not art.noTimer)
	end
	if art.count then
		pcall(ns.UseFont, art.count, font, max(floor(db.timerSize * 1.1), 12), "THICKOUTLINE")
		pcall(art.count.SetTextColor, art.count, Mix(color, 0.8))
	end
end

-- 12, 11 ... 1: whole seconds rounded up, as a countdown goes. Without it the game writes "12 s"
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

-- Drawing pieces. The textures rest invisible and only a playing animation shows them, so if the
-- game doesn't play them nothing shows, not a still picture. side: -1 left, 1 right, 0 the middle
local function Tex(art, layer, file, drawLayer, sublevel, side, y, w, h, toWhite)
	local t = layer:CreateTexture(nil, drawLayer, nil, sublevel)
	t:SetTexture(MEDIA .. file)
	t:SetBlendMode("ADD")
	t:SetSize(w, h)
	t:SetAlpha(0)
	art.tinted[#art.tinted + 1] = { t, toWhite }
	art.placed[#art.placed + 1] = { t, side, y }
	return t
end

-- Animations go to two lists: shown (they loop while the buff is on) and assigned (once, as it comes)
local function Group(art, list, loop)
	local group = art.parent:CreateAnimationGroup()
	if loop then group:SetLooping("REPEAT") end
	list[#list + 1] = group
	return group
end

local function Fade(group, target, from, to, order, seconds)
	local a = group:CreateAnimation("Alpha")
	a:SetTarget(target)
	a:SetFromAlpha(from)
	a:SetToAlpha(to)
	a:SetOrder(order)
	a:SetDuration(seconds)
end

local function Grow(group, target, from, to, order, seconds)
	local a = group:CreateAnimation("Scale")
	a:SetTarget(target)
	a:SetOrigin("CENTER", 0, 0)
	a:SetOrder(order)
	a:SetDuration(seconds)
	if a.SetScaleFrom then
		a:SetScaleFrom(from, from)
		a:SetScaleTo(to, to)
	else
		a:SetScale(to / from, to / from)
	end
end

-- The sixteen pictures of a sheet in turn
local function Flip(group, target, order, seconds)
	local a = group:CreateAnimation("FlipBook")
	a:SetTarget(target)
	a:SetOrder(order)
	a:SetDuration(seconds)
	a:SetFlipBookRows(4)
	a:SetFlipBookColumns(4)
	a:SetFlipBookFrames(16)
	a:SetFlipBookFrameWidth(0)
	a:SetFlipBookFrameHeight(0)
end

-- Clearcasting: a column of leaves on each side of you
local function Leaves(art)
	local function Column(layer, side)
		return Tex(art, layer, "proc_aura", "BACKGROUND", 0, side, 0, 80, 300, 0),
			Tex(art, layer, "leaf_glow", "ARTWORK", 0, side, 0, 72, 290, 0),
			Tex(art, layer, "leaf_core", "ARTWORK", 1, side, 0, 72, 290, 0.55)
	end
	-- While it lasts: the leaves rising and their glow breathing slowly
	local breath = Group(art, art.shown, true)
	for i, side in ipairs({ -1, 1 }) do
		local glow, leafGlow, leafCore = Column(art.calm, side)
		local rise = Group(art, art.shown, true)
		for _, leaf in ipairs({ leafGlow, leafCore }) do
			Flip(rise, leaf, 1, RISE[i])
			Fade(rise, leaf, 1, 1, 1, RISE[i]) -- what shows it
		end
		Fade(breath, glow, 0.3, 0.7, 1, BREATH)
		Fade(breath, glow, 0.7, 0.3, 2, BREATH)
	end
	-- As it comes: a flash, the leaves at full and faster for over a second, and then they fade into
	-- the calm
	local gusts, glows, flashes = Group(art, art.assigned), Group(art, art.assigned), Group(art, art.assigned)
	for _, side in ipairs({ -1, 1 }) do
		local glow, leafGlow, leafCore = Column(art.strike, side)
		local flash = Tex(art, art.strike, "proc_aura", "OVERLAY", 0, side, 0, 110, 360, 0.35)
		for order = 1, 3 do
			for _, leaf in ipairs({ leafGlow, leafCore }) do
				Flip(gusts, leaf, order, GUST)
				Fade(gusts, leaf, 1, order < 3 and 1 or 0, order, GUST)
			end
		end
		Fade(glows, glow, 0, 0.9, 1, 0.1)
		Fade(glows, glow, 0.9, 0.9, 2, 2 * GUST - 0.1)
		Fade(glows, glow, 0.9, 0, 3, GUST)
		Fade(flashes, flash, 0, 1, 1, 0.07)
		Grow(flashes, flash, 0.5, 1, 1, 0.07)
		Fade(flashes, flash, 1, 0, 2, 0.45)
		Grow(flashes, flash, 1, 1.5, 2, 0.45)
	end
	-- The seconds it has left, under your feet
	art.timer = art.parent:CreateFontString(nil, "OVERLAY")
	art.timer:SetPoint("TOP", art.parent, "CENTER", 0, TIMER_Y)
end

-- Eclipse: a crescent moon over your head, its charges in it
local function Moon(art)
	local function Disc(layer)
		return Tex(art, layer, "proc_spot", "BACKGROUND", 0, 0, MOON_Y, 190, 190, 0),
			Tex(art, layer, "moon_glow", "ARTWORK", 0, 0, MOON_Y, 128, 128, 0),
			Tex(art, layer, "moon_core", "ARTWORK", 1, 0, MOON_Y, 128, 128, 0.7)
	end
	-- While it lasts: the moon still, its glow breathing
	local halo, glow, core = Disc(art.calm)
	local still = Group(art, art.shown, true)
	Fade(still, core, 1, 1, 1, BREATH)
	local breath = Group(art, art.shown, true)
	Fade(breath, glow, 0.5, 1, 1, BREATH)
	Fade(breath, glow, 1, 0.5, 2, BREATH)
	Fade(breath, halo, 0.15, 0.45, 1, BREATH)
	Fade(breath, halo, 0.45, 0.15, 2, BREATH)
	-- As it comes: the moon comes down onto you from big, a flash as it lands, and then it fades into
	-- the calm
	local landHalo, landGlow, landCore = Disc(art.strike)
	local flash = Tex(art, art.strike, "proc_spot", "OVERLAY", 0, 0, MOON_Y, 260, 260, 0.4)
	local land = Group(art, art.assigned)
	for _, part in ipairs({ landGlow, landCore }) do
		Grow(land, part, 2, 1, 1, LAND)
		Fade(land, part, 0, 1, 1, LAND)
		Fade(land, part, 1, 1, 2, 0.8)
		Fade(land, part, 1, 0, 3, 0.6)
	end
	local glows = Group(art, art.assigned)
	Fade(glows, landHalo, 0, 0.9, 1, LAND)
	Fade(glows, landHalo, 0.9, 0.9, 2, 0.8)
	Fade(glows, landHalo, 0.9, 0, 3, 0.6)
	local flashes = Group(art, art.assigned)
	Fade(flashes, flash, 0, 0, 1, LAND) -- waits for the moon to land
	Fade(flashes, flash, 0, 1, 2, 0.07)
	Grow(flashes, flash, 0.5, 1, 2, 0.07)
	Fade(flashes, flash, 1, 0, 3, 0.5)
	Grow(flashes, flash, 1, 1.6, 3, 0.5)
	-- Its charges in the body of the moon, and the seconds it has left under it
	art.count = art.parent:CreateFontString(nil, "OVERLAY")
	art.count:SetPoint("CENTER", art.parent, "CENTER", -10, MOON_Y - 6)
	art.timer = art.parent:CreateFontString(nil, "OVERLAY")
	art.timer:SetPoint("TOP", art.parent, "CENTER", 0, MOON_Y - 62)
end

-- Nature's Grace: a ring of golden rays at your feet. It lasts three seconds: no countdown
local function Sun(art)
	local function Ring(layer)
		return Tex(art, layer, "proc_spot", "BACKGROUND", 0, 0, RING_Y, 300, 120, 0),
			Tex(art, layer, "sun_glow", "ARTWORK", 0, 0, RING_Y, 256, 128, 0),
			Tex(art, layer, "sun_core", "ARTWORK", 1, 0, RING_Y, 256, 128, 0.6)
	end
	-- While it lasts: the rays going slowly round, their glow breathing
	local glow, rayGlow, rayCore = Ring(art.calm)
	local turn = Group(art, art.shown, true)
	for _, ray in ipairs({ rayGlow, rayCore }) do
		Flip(turn, ray, 1, TURN)
		Fade(turn, ray, 1, 1, 1, TURN)
	end
	local breath = Group(art, art.shown, true)
	Fade(breath, glow, 0.3, 0.75, 1, BREATH / 2)
	Fade(breath, glow, 0.75, 0.3, 2, BREATH / 2)
	-- As it comes: the rays burst out from you, and a flash
	local burstGlow, burstGlowRays, burstCore = Ring(art.strike)
	local flash = Tex(art, art.strike, "proc_spot", "OVERLAY", 0, 0, RING_Y, 340, 140, 0.4)
	local burst = Group(art, art.assigned)
	for _, ray in ipairs({ burstGlowRays, burstCore }) do
		Grow(burst, ray, 0.4, 1, 1, 0.2)
		Fade(burst, ray, 0, 1, 1, 0.2)
		Fade(burst, ray, 1, 1, 2, 0.5)
		Fade(burst, ray, 1, 0, 3, 0.5)
	end
	local glows = Group(art, art.assigned)
	Fade(glows, burstGlow, 0, 0.9, 1, 0.2)
	Fade(glows, burstGlow, 0.9, 0, 2, 1)
	local flashes = Group(art, art.assigned)
	Fade(flashes, flash, 0, 1, 1, 0.07)
	Grow(flashes, flash, 0.5, 1, 1, 0.07)
	Fade(flashes, flash, 1, 0, 2, 0.45)
	Grow(flashes, flash, 1, 1.5, 2, 0.45)
	art.noTimer = true
end

-- Poised: three claw marks on the ground at your feet. It lasts until you use it: no countdown
local function Claws(art)
	local function Marks(layer)
		return Tex(art, layer, "proc_spot", "BACKGROUND", 0, 0, RING_Y, 260, 110, 0),
			Tex(art, layer, "claw_glow", "ARTWORK", 0, 0, RING_Y, 256, 128, 0),
			Tex(art, layer, "claw_core", "ARTWORK", 1, 0, RING_Y, 256, 128, 0.6)
	end
	-- While it lasts: the marks still, their glow breathing
	local spot, glow, core = Marks(art.calm)
	local still = Group(art, art.shown, true)
	Fade(still, core, 1, 1, 1, BREATH)
	local breath = Group(art, art.shown, true)
	Fade(breath, glow, 0.4, 0.9, 1, BREATH)
	Fade(breath, glow, 0.9, 0.4, 2, BREATH)
	Fade(breath, spot, 0.1, 0.35, 1, BREATH)
	Fade(breath, spot, 0.35, 0.1, 2, BREATH)
	-- As it comes: the marks slash in, a flash, and then they fade into the calm
	local _, slashGlow, slashCore = Marks(art.strike)
	local flash = Tex(art, art.strike, "proc_spot", "OVERLAY", 0, 0, RING_Y, 300, 120, 0.4)
	local slash = Group(art, art.assigned)
	for _, part in ipairs({ slashGlow, slashCore }) do
		Grow(slash, part, 1.5, 1, 1, 0.12)
		Fade(slash, part, 0, 1, 1, 0.12)
		Fade(slash, part, 1, 1, 2, 0.6)
		Fade(slash, part, 1, 0, 3, 0.5)
	end
	local flashes = Group(art, art.assigned)
	Fade(flashes, flash, 0, 1, 1, 0.07)
	Grow(flashes, flash, 0.5, 1, 1, 0.07)
	Fade(flashes, flash, 1, 0, 2, 0.45)
	Grow(flashes, flash, 1, 1.5, 2, 0.45)
	art.noTimer = true
end

-- Nature's Swiftness: a green swirl round your waist, until you cast
local function Swirl(art)
	local function Ring(layer)
		return Tex(art, layer, "proc_spot", "BACKGROUND", 0, 0, SWIRL_Y, 300, 140, 0),
			Tex(art, layer, "swirl_glow", "ARTWORK", 0, 0, SWIRL_Y, 280, 140, 0),
			Tex(art, layer, "swirl_core", "ARTWORK", 1, 0, SWIRL_Y, 280, 140, 0.6)
	end
	-- While it lasts: the swirl going round, its glow breathing
	local glow, swirlGlow, swirlCore = Ring(art.calm)
	local spin = Group(art, art.shown, true)
	for _, part in ipairs({ swirlGlow, swirlCore }) do
		Flip(spin, part, 1, SPIN)
		Fade(spin, part, 1, 1, 1, SPIN)
	end
	local breath = Group(art, art.shown, true)
	Fade(breath, glow, 0.15, 0.4, 1, BREATH)
	Fade(breath, glow, 0.4, 0.15, 2, BREATH)
	-- As it comes: the swirl whips round fast and wide, closing in on you, with a flash
	local _, burstGlow, burstCore = Ring(art.strike)
	local flash = Tex(art, art.strike, "proc_spot", "OVERLAY", 0, 0, SWIRL_Y, 320, 150, 0.4)
	local burst = Group(art, art.assigned)
	for order = 1, 3 do
		for _, part in ipairs({ burstGlow, burstCore }) do
			Flip(burst, part, order, 0.3)
			Fade(burst, part, order == 1 and 0 or 1, order < 3 and 1 or 0, order, 0.3)
			if order == 1 then Grow(burst, part, 1.8, 1, 1, 0.3) end
		end
	end
	local flashes = Group(art, art.assigned)
	Fade(flashes, flash, 0, 1, 1, 0.07)
	Grow(flashes, flash, 0.5, 1, 1, 0.07)
	Fade(flashes, flash, 1, 0, 2, 0.45)
	Grow(flashes, flash, 1, 1.5, 2, 0.45)
	art.noTimer = true
end

-- Innervate: blue motes rising up through you, with the seconds it has left
local function Motes(art)
	local function Column(layer)
		return Tex(art, layer, "proc_aura", "BACKGROUND", 0, 0, 0, 130, 330, 0),
			Tex(art, layer, "mote_glow", "ARTWORK", 0, 0, 0, 150, 300, 0),
			Tex(art, layer, "mote_core", "ARTWORK", 1, 0, 0, 150, 300, 0.6)
	end
	-- While it lasts: the motes drifting up, their glow breathing
	local glow, moteGlow, moteCore = Column(art.calm)
	local drift = Group(art, art.shown, true)
	for _, part in ipairs({ moteGlow, moteCore }) do
		Flip(drift, part, 1, DRIFT)
		Fade(drift, part, 1, 1, 1, DRIFT)
	end
	local breath = Group(art, art.shown, true)
	Fade(breath, glow, 0.15, 0.4, 1, BREATH)
	Fade(breath, glow, 0.4, 0.15, 2, BREATH)
	-- As it comes: a rush of them, faster, and a flash
	local _, rushGlow, rushCore = Column(art.strike)
	local flash = Tex(art, art.strike, "proc_aura", "OVERLAY", 0, 0, 0, 170, 360, 0.35)
	local rush = Group(art, art.assigned)
	for order = 1, 2 do
		for _, part in ipairs({ rushGlow, rushCore }) do
			Flip(rush, part, order, 0.8)
			Fade(rush, part, 1, order < 2 and 1 or 0, order, 0.8)
		end
	end
	local flashes = Group(art, art.assigned)
	Fade(flashes, flash, 0, 1, 1, 0.07)
	Grow(flashes, flash, 0.5, 1, 1, 0.07)
	Fade(flashes, flash, 1, 0, 2, 0.45)
	Grow(flashes, flash, 1, 1.4, 2, 0.45)
	-- Its seconds, under the leaves' ones
	art.timer = art.parent:CreateFontString(nil, "OVERLAY")
	art.timer:SetPoint("TOP", art.parent, "CENTER", 0, TIMER2_Y)
end

local DRAW = { clearcasting = Leaves, eclipse = Moon, grace = Sun, poised = Claws, swiftness = Swirl, innervate = Motes }

-- A proc's drawing inside parent, centred on it, in two layers: the strike and the calm
local function Draw(parent, key)
	local art = { parent = parent, key = key, shown = {}, assigned = {}, tinted = {}, placed = {} }
	for _, layer in ipairs({ "calm", "strike" }) do
		local frame = CreateFrame("Frame", nil, parent)
		frame:SetAllPoints(parent)
		art[layer] = frame
	end
	DRAW[key](art)
	arts[#arts + 1] = art
	if db then Fit(art) end
	return art
end

-- The container's button: the drawing goes in, and its animations to the game
local function Dress(button, box, e)
	button:SetAllPoints(box)
	button:EnableMouse(false)
	local art = Draw(button, e.key)
	art.live = true
	art.ready = pcall(function()
		for _, group in ipairs(art.shown) do button:AddAuraShownAnimation(group) end
		for _, group in ipairs(art.assigned) do button:AddAuraAssignedAnimation(group) end
	end)
	-- The time left is secret in combat: the game fills the text in itself
	if art.timer then
		local options = Formatter() and { textFormatter = Formatter() }
		if not (pcall(button.SetDurationText, button, art.timer, options)
			or options and pcall(button.SetDurationText, button, art.timer)) then
			art.noTimer = true
			art.timer:Hide()
		end
	end
	-- And the charges
	if art.count and not pcall(button.SetApplicationCount, button, art.count) then art.count:Hide() end
	e.dressed = art
end

local function Passive(id)
	if not (C_Spell and C_Spell.IsSpellPassive) then return false end
	local passive = C_Spell.IsSpellPassive(id)
	if ns.IsSecret(passive) then return false end
	return passive == true
end

-- The spells a proc watches: Forever's, and any other the addon saw by those names, less the ones it
-- saw always on (a passive, not the proc)
local function WatchList(e)
	local spells, ids = {}, {}
	local function Add(id)
		if spells[id] or db.ignored[id] or Passive(id) then return end
		spells[id] = true
		ids[#ids + 1] = id
	end
	for _, id in ipairs(e.spells) do Add(id) end
	for id, key in pairs(db.learned) do
		if key == e.key then Add(id) end
	end
	table.sort(ids)
	return spells, table.concat(ids, ", ")
end

-- The samples: while you move the displays (the procs you have on) and for a few seconds when you
-- try one
local function ShowSample(e, show)
	if show == e.sampleShown then return end
	e.sampleShown = show
	if show then e.sampleStart = GetTime() end
	e.sampleFrame:SetShown(show)
	for _, list in ipairs({ e.sample.shown, e.sample.assigned }) do
		for _, group in ipairs(list) do
			if show then group:Play() else group:Stop() end
		end
	end
end

function ns.UpdateProcsSample()
	if not spot then return end
	local any = false
	for _, e in ipairs(EFFECTS) do
		-- While moving the displays, only the ones your build can get; trying one shows it anyway
		local show = (ns.unlocked and db[e.key].enabled and ns.IsDruid() and Known(e)) or GetTime() < (e.testUntil or 0)
		ShowSample(e, show and true or false)
		any = any or show
	end
	spot:SetShown(any and true or false)
end

-- Shows a proc's sample a moment (or all of them), as you change how it looks
function ns.PeekProcs(key)
	if not ns.IsDruid() then return end
	for _, e in ipairs(EFFECTS) do
		if not key or key == e.key then e.testUntil = max(e.testUntil or 0, GetTime() + TEST_SECONDS) end
	end
	ns.UpdateProcsSample()
	C_Timer.After(TEST_SECONDS + 0.1, ns.UpdateProcsSample)
end

-- And its burst again, as if the buff had just come
function ns.TestProcs(key)
	if not ns.IsDruid() then return end
	for _, e in ipairs(EFFECTS) do
		if not key or key == e.key then
			if e.sampleShown then
				e.sampleStart = GetTime()
				for _, group in ipairs(e.sample.assigned) do
					group:Stop()
					group:Play()
				end
			end
			e.testUntil = GetTime() + TEST_SECONDS
		end
	end
	ns.UpdateProcsSample()
	C_Timer.After(TEST_SECONDS + 0.1, ns.UpdateProcsSample)
end

function ns.StyleProcs()
	if not place then return end
	local scale, width = db.size / 100, Width()
	local fight = InCombatLockdown()
	spot:SetScale(scale)
	spot:SetSize(width, HEIGHT)
	for _, art in ipairs(arts) do
		if art.live and fight then pending = true else Fit(art) end
	end
	-- What the game shows, and the box it hangs from, can't be touched in a fight
	if fight then
		pending = true
	else
		place:SetSize(width * scale, HEIGHT * scale)
		ns.PlaceFrame(place)
		if place.mover then place.mover:SetSize(width * scale + 16, HEIGHT * scale + 16) end
		for _, e in ipairs(EFFECTS) do
			if e.holder then
				e.holder:SetScale(scale)
				e.holder:SetSize(width, HEIGHT)
				e.holder:SetShown(db[e.key].enabled and Known(e) and true or false)
			end
		end
	end
	ns.UpdateProcsSample()
end

function ns.SetProcsSize(size)
	db.size = size
	ns.StyleProcs()
end

-- Where it is, from the middle of the screen. A place saved by dragging may hang from another
-- corner: then it's measured
local function Measure()
	local x, y = place:GetCenter()
	local cx, cy = UIParent:GetCenter()
	if not (x and cx) or ns.IsSecret(x) or ns.IsSecret(y) then return end
	return floor(x - cx + 0.5), floor(y - cy + 0.5)
end

function ns.ProcsOffset()
	local p = ns.db.positions.procs
	if p and p[1] == "CENTER" and p[2] == "CENTER" then return p[3], p[4] end
	if p and place then
		local x, y = Measure()
		if x then return x, y end
	end
	return DEFAULT_POINT[3], DEFAULT_POINT[4]
end

function ns.MoveProcs(x, y)
	ns.db.positions.procs = { "CENTER", "CENTER", x, y }
	ns.StyleProcs()
end

-- Built out of combat. A list that changes builds a new one; containers can't be thrown away, so
-- the old one is switched off
local function Build(e)
	if InCombatLockdown() then
		pending = true
		return
	end
	if e.broken or not (ns.IsDruid() and CustomAuraContainerAuraProcessingPolicy and C_UnitAuras) then return end
	local spells, list = WatchList(e)
	if list == e.watching then return end
	if e.container then
		pcall(e.container.SetEnabled, e.container, false)
		e.holder:Hide()
		e.holder, e.container, e.watching, e.dressed = nil, nil, nil, nil
	end
	if list == "" then return end
	local box = CreateFrame("Frame", nil, UIParent)
	box:SetSize(Width(), HEIGHT)
	box:SetFrameStrata("BACKGROUND")
	box:SetPoint("CENTER", place, "CENTER")
	local ok, aurasBox = pcall(CreateFrame, "AuraContainer", nil, box, "CustomAuraContainerTemplate")
	if not ok or not aurasBox then
		e.broken = true
		return
	end
	aurasBox:SetAllPoints(box)
	aurasBox:SetEnabled(false)
	aurasBox:SetAuraProcessingPolicy(CustomAuraContainerAuraProcessingPolicy.None)
	if not pcall(aurasBox.AddAuraSlot, aurasBox, "DruidGodProc" .. e.key, "HELPFUL", {
		candidateFilters = { includeSpellIDs = spells },
		initializeFrame = function(button) Dress(button, box, e) end,
	}) then
		e.broken = true
		return
	end
	aurasBox:SetUnit("player")
	aurasBox:SetEnabled(true)
	e.holder, e.container, e.watching = box, aurasBox, list
	ns.StyleProcs()
end

local function BuildAll()
	for _, e in ipairs(EFFECTS) do Build(e) end
end

-- Out of combat the addon can read your buffs: one of these procs with another number joins its
-- list, and one that never ends (a passive) leaves it
local function Learn()
	if C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret() then return end
	if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return end
	local byName = {}
	for _, e in ipairs(EFFECTS) do
		for _, id in ipairs(e.spells) do
			local name = SpellName(id)
			if name then byName[name] = e end
		end
	end
	local changed = {}
	for i = 1, 40 do
		local aura = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
		if not aura or ns.IsSecret(aura) then break end
		local name, id, duration = aura.name, aura.spellId, aura.duration
		local e = not (ns.IsSecret(name) or ns.IsSecret(id) or ns.IsSecret(duration)) and byName[name]
		-- The talent's own aura (Poised's, always on) is never the proc
		if e and type(id) == "number" and not e.sourceSet[id] then
			if type(duration) == "number" and (duration > 0 or e.endless) then
				if db.ignored[id] then
					db.ignored[id] = nil
					changed[e] = true
				end
				if not e.default[id] and db.learned[id] ~= e.key then
					db.learned[id] = e.key
					changed[e] = true
				end
			elseif not db.ignored[id] then
				db.ignored[id] = true
				changed[e] = true
			end
		end
	end
	for e in pairs(changed) do Build(e) end
end

-- /druidgod procs: shows them and says what each watches
local function Report()
	ns.TestProcs()
	if not ns.IsDruid() then return end
	for _, e in ipairs(EFFECTS) do
		local name = ns.ProcName(e.key)
		if not Known(e) then
			ns.Print(format(L.PROCS_NOT_KNOWN, name, ns.SpellName(e.source[1]) or "?"))
		elseif not e.container then
			ns.Print(format(L.PROCS_NOT_READY, name))
		elseif e.dressed and not e.dressed.ready then
			ns.Print(format(L.PROCS_REFUSED, name))
		else
			ns.Print(format(L.PROCS_WATCHING, name, e.watching))
		end
	end
end
ns.commands.procs = Report

-- For the tests
function ns.ProcsState(key)
	local e = byKey[key]
	return { holder = e.holder, container = e.container, dressed = e.dressed, sample = e.sample,
		sampleFrame = e.sampleFrame, place = place, spot = spot }
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event)
	if event == "PLAYER_LOGIN" then
		self:UnregisterEvent("PLAYER_LOGIN") -- built once
		db = ns.db.procs
		place = CreateFrame("Frame", "DruidGodProcs", UIParent)
		place:SetSize(Width(), HEIGHT)
		spot = CreateFrame("Frame", nil, place)
		spot:SetPoint("CENTER")
		spot:SetFrameStrata("BACKGROUND")
		spot:Hide()
		for _, e in ipairs(EFFECTS) do
			e.sampleFrame = CreateFrame("Frame", nil, spot)
			e.sampleFrame:SetAllPoints(spot)
			e.sampleFrame:Hide()
			e.sample = Draw(e.sampleFrame, e.key)
			if e.sample.count then e.sample.count:SetText(e.charges) end
		end
		-- Their countdowns: as the real ones would go, from the moment each sample shows
		spot:SetScript("OnUpdate", function()
			local now = GetTime()
			for _, e in ipairs(EFFECTS) do
				if e.sampleShown and e.sample.timer and e.seconds then
					e.sample.timer:SetText(format("%d", max(ceil(e.seconds - (now - e.sampleStart)), 1)))
				end
			end
		end)
		ns.Movable(place, "procs", DEFAULT_POINT, L.PROCS_NAME)
		-- Dragged: kept as an offset from the middle, as the options set it
		place.mover:HookScript("OnDragStop", function()
			local x, y = Measure()
			if x then ns.MoveProcs(x, y) end
			if ns.RefreshOptionsPage then ns.RefreshOptionsPage("procs") end
		end)
		table.insert(ns.refreshers, ns.StyleProcs)
		self:RegisterUnitEvent("UNIT_AURA", "player")
		self:RegisterEvent("PLAYER_REGEN_ENABLED")
		-- A talent learned or reset: what your build can get changes
		self:RegisterEvent("SPELLS_CHANGED")
		Learn()
		BuildAll()
		ns.StyleProcs()
	elseif event == "UNIT_AURA" then
		Learn()
	elseif event == "SPELLS_CHANGED" then
		ns.StyleProcs()
	elseif event == "PLAYER_REGEN_ENABLED" then
		Learn()
		if pending then
			pending = false
			BuildAll()
			ns.StyleProcs()
		end
	end
end)
