local _, ns = ...
local L = ns.L

-- In Cat Form, when the next energy tick comes. In Classic your energy comes back in ticks every two
-- seconds, whatever you do; knowing when the next one lands tells you whether to wait for it before
-- a Shred. The bar fills up to each tick, with the seconds left. Ticks are read from your energy going
-- up on the two-second beat; a jump off the beat (taking the form, Tiger's Fury, Shifting Power)
-- doesn't move it. Should Forever hide your energy in a fight, the beat goes on from the last tick seen
local TICK = 2
local BEAT = 0.3 -- how far off the beat a tick may still come (the server's lag)
local ENERGY = ns.POWER.energy

local db, bar
local lastTick -- GetTime() of the last tick seen
local lastGain -- what it gave
local offBeat -- GetTime() of a gain off the beat: another one two seconds later moves the beat
local lastEnergy
local inCombat = false
local logging = false

-- Your energy went up: a tick when it keeps the two-second beat
local function Gained(now, gain)
	if logging then ns.Print(format(L.ENERGY_LOG, now, gain, lastTick and (now - lastTick) % TICK or -1)) end
	if lastTick then
		if now - lastTick <= BEAT then
			lastGain = (lastGain or 0) + gain
			return
		end
		local into = (now - lastTick) % TICK
		if into > BEAT and into < TICK - BEAT then
			if offBeat and abs(now - offBeat - TICK) <= BEAT then
				lastTick, lastGain, offBeat = now, gain, nil
			else
				offBeat = now
			end
			return
		end
	end
	lastTick, lastGain, offBeat = now, gain, nil
end

local function PowerChanged()
	local energy = UnitPower("player", ENERGY)
	if ns.IsSecret(energy) then
		lastEnergy = nil
		return
	end
	-- Only as a cat: out of it the number isn't your energy coming back
	if ns.PowerType() ~= ENERGY then
		lastEnergy = nil
		return
	end
	if lastEnergy and energy > lastEnergy then Gained(GetTime(), energy - lastEnergy) end
	lastEnergy = energy
end

function ns.StyleEnergy()
	if not bar then return end
	bar:SetSize(db.width, db.height)
	local px = ns.OnePixel(bar)
	bar.edge:ClearAllPoints()
	bar.edge:SetPoint("TOPLEFT", -px, px)
	bar.edge:SetPoint("BOTTOMRIGHT", px, -px)
	bar.spark:SetSize(2 * px, db.height)
	local c = db.color
	bar:SetStatusBarColor(c.r, c.g, c.b)
	ns.ThinFont(bar.text, max(floor(db.height * 1.6), 10))
end

local function Full()
	local energy, most = UnitPower("player", ENERGY), UnitPowerMax("player", ENERGY)
	if ns.IsSecret(energy) or ns.IsSecret(most) then return false end
	return most and most > 0 and energy >= most
end

local function Paint(value, left)
	bar:SetValue(value)
	bar.spark:ClearAllPoints()
	bar.spark:SetPoint("CENTER", bar, "LEFT", db.width * value, 0)
	bar.text:SetText(db.text and left and format("%.1f", left) or "")
end

function ns.UpdateEnergy()
	if not bar then return end
	if not ns.IsDruid() then
		bar:Hide()
		return
	end
	if ns.unlocked then
		Paint(0.6, 0.8) -- a sample to drag and size
		bar:SetShown(db.enabled)
		return
	end
	if not (db.enabled and ns.IsDruid() and ns.PowerType() == ENERGY and lastTick) or ns.Dead()
		or (db.onlyCombat and not inCombat) or (db.hideFull and Full()) then
		bar:Hide()
		return
	end
	local into = (GetTime() - lastTick) % TICK
	Paint(into / TICK, TICK - into)
	bar:Show()
end

-- /druidgod energylog: each energy gain in the chat, with where it fell on the beat, to see
-- Forever's rhythm
ns.commands.energylog = function()
	logging = not logging
	ns.Print(logging and L.ENERGY_LOG_ON or L.ENERGY_LOG_OFF)
end
ns.commands.energia = ns.commands.energylog

-- For the tests
function ns.EnergyState()
	return { bar = bar, lastTick = lastTick, lastGain = lastGain }
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, unit, power)
	if event == "PLAYER_LOGIN" then
		self:UnregisterEvent("PLAYER_LOGIN")
		db = ns.db.energy
		bar = CreateFrame("StatusBar", "DruidGodEnergy", UIParent)
		bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
		bar:SetMinMaxValues(0, 1)
		bar:Hide()
		bar.edge = bar:CreateTexture(nil, "BACKGROUND", nil, -1)
		bar.edge:SetColorTexture(0, 0, 0, 1)
		local back = bar:CreateTexture(nil, "BACKGROUND")
		back:SetAllPoints()
		back:SetColorTexture(0.05, 0.04, 0.03, 0.8)
		-- A bright line at the end of what's filled
		bar.spark = bar:CreateTexture(nil, "OVERLAY")
		bar.spark:SetColorTexture(1, 1, 1, 0.85)
		-- The seconds to the next tick, beside the bar's right end
		bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		bar.text:SetPoint("LEFT", bar, "RIGHT", 4, 0)
		bar.text:SetShadowOffset(1, -1)
		bar.text:SetShadowColor(0, 0, 0, 1)
		local since = 0
		bar:SetScript("OnUpdate", function(_, dt)
			since = since + dt
			if since < 0.03 then return end
			since = 0
			ns.UpdateEnergy()
		end)
		inCombat = UnitAffectingCombat("player") and true or false
		ns.StyleEnergy()
		ns.Movable(bar, "energy", { "CENTER", "CENTER", 0, -205 }, L.ENERGY_NAME)
		table.insert(ns.refreshers, function() ns.StyleEnergy() ns.UpdateEnergy() end)
		self:RegisterUnitEvent("UNIT_POWER_UPDATE", "player")
		self:RegisterUnitEvent("UNIT_POWER_FREQUENT", "player")
		self:RegisterUnitEvent("UNIT_DISPLAYPOWER", "player")
		self:RegisterEvent("PLAYER_REGEN_DISABLED")
		self:RegisterEvent("PLAYER_REGEN_ENABLED")
		for _, name in ipairs({ "UPDATE_SHAPESHIFT_FORM", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
			pcall(self.RegisterEvent, self, name)
		end
		PowerChanged()
	elseif event == "UNIT_POWER_UPDATE" or event == "UNIT_POWER_FREQUENT" then
		if not ns.IsSecret(power) and power ~= "ENERGY" then return end
		PowerChanged()
	elseif event == "UNIT_DISPLAYPOWER" or event == "UPDATE_SHAPESHIFT_FORM" then
		-- Into or out of the cat: the energy you had isn't a gain
		lastEnergy = nil
		PowerChanged()
	elseif event == "PLAYER_REGEN_DISABLED" then
		inCombat = true
	elseif event == "PLAYER_REGEN_ENABLED" then
		inCombat = false
		PowerChanged()
	elseif event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" then
		ns.StyleEnergy()
	end
	ns.UpdateEnergy()
end)
