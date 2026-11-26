local _, ns = ...
local L = ns.L

-- As a bear: your target is casting, and Bash (in melee) or Feral Charge (8 to 25 yards) is ready
-- and in reach. A clear warning beside the target's nameplate: the spell's icon with a red edge
-- breathing and the word under it. A cat or a caster has no interrupt.
-- Whether the target is casting: UnitCastingInfo and UnitChannelInfo can be secret in a fight, but
-- some of what they give never is (isTradeskill, as Forever's own documentation marks it), and they
-- give nothing at all when the unit isn't casting. Whether the cast can be interrupted can be
-- secret in a fight: then the game itself shows or hides the icon (SetAlphaFromBoolean on a frame
-- inside the warning; the breathing goes on the outer one, as an alpha animation can't share a frame
-- with a secret alpha). Ready: whether the cooldown is running is public in combat
local BASH = { 5211, 6798, 8983 }
local CHARGE = { 16979 } -- Feral Charge (Bear), trained at level 20 in Forever
local POLL = 0.1
local DEFAULT_POINT = { "CENTER", "CENTER", 0, 160 }

local db, frame, spot
local elapsed = 0

-- Is the target casting: true, false, or nil when the game won't say. And can it be cut: true,
-- false, or the game's secret "can't be cut" (as MageGod's Counterspell and ShamanGod's warning)
local function Casting()
	if not UnitExists("target") then return false end
	for _, info in ipairs({ { UnitCastingInfo, 6, 8 }, { UnitChannelInfo, 6, 7 } }) do
		local get, tradeskill, locked = info[1], info[2], info[3]
		if get then
			-- In PvP the game may keep the unit from addons: then it says nothing
			-- (r[1] is pcall's own answer: the game's values start at r[2])
			local r = { pcall(get, "target") }
			if not r[1] then return nil end
			local skill = r[tradeskill + 1]
			if skill ~= nil then
				if ns.IsSecret(skill) then return nil end
				if not skill then
					local cannot = r[locked + 1]
					if ns.IsSecret(cannot) then return true, cannot end
					return true, cannot ~= true
				end
			end
		end
	end
	return false
end

local function Ready(spell)
	if not spell then return false end
	local cooling = ns.SpellCooling and ns.SpellCooling(spell)
	if cooling ~= false then return false end -- cooling down, or the game won't say
	if C_Spell and C_Spell.IsSpellUsable then
		local usable = C_Spell.IsSpellUsable(spell)
		if usable ~= nil and not ns.IsSecret(usable) and not usable then return false end
	end
	return true
end

-- The interrupt to use now: Bash in melee, Feral Charge from 8 to 25 yards
local function Pick()
	if ns.PowerType() ~= ns.POWER.rage then return end
	local state = ns.RangeState and ns.RangeState("target")
	local bash = ns.KnownSpell(BASH)
	if state == "hit" and Ready(bash) then return bash end
	local charge = ns.KnownSpell(CHARGE)
	if state == "charge" and Ready(charge) then return charge end
end

-- Beside the target's nameplate, at its health bar's right; where you put it when there's none
local function Place()
	local plate = not ns.unlocked and C_NamePlate and C_NamePlate.GetNamePlateForUnit
		and C_NamePlate.GetNamePlateForUnit("target")
	if frame.plate == (plate or false) then return end
	frame.plate = plate or false
	frame:ClearAllPoints()
	if plate then
		local bar = ns.PlateBar and ns.PlateBar(plate) or plate
		frame:SetPoint("LEFT", bar, "RIGHT", 8, 0)
	else
		frame:SetPoint("CENTER", spot)
	end
end

local function Show(spell, cuttable)
	-- Whether it can be cut, as the game says even when it keeps it from the addon: the game shows or
	-- hides the icon itself (the secret is "can't be cut": true hides it)
	frame.inner:SetAlpha(1)
	if ns.IsSecret(cuttable) then pcall(frame.inner.SetAlphaFromBoolean, frame.inner, cuttable, 0, 1) end
	frame.icon:SetTexture(ns.SpellIcon(spell))
	Place()
	frame:Show()
	if not frame.breath:IsPlaying() then frame.breath:Play() end
end

function ns.UpdateInterrupt()
	if not frame then return end
	if not ns.IsDruid() then
		frame.breath:Stop()
		frame:Hide()
		return
	end
	if ns.unlocked then
		if db.enabled then
			Show(BASH[1]) -- a sample to drag
		else
			frame:Hide()
		end
		return
	end
	local spell, cuttable
	if db.enabled and ns.IsDruid() and not ns.Dead() then
		local hostile = UnitCanAttack("player", "target")
		if ns.IsSecret(hostile) then hostile = true end
		local casting
		casting, cuttable = Casting()
		-- A secret can't be compared: only a plain "no" leaves it out here
		if hostile and casting and (ns.IsSecret(cuttable) or cuttable) then spell = Pick() end
	end
	if spell then
		Show(spell, cuttable)
	else
		frame.breath:Stop()
		frame:Hide()
	end
end

function ns.StyleInterrupt()
	if not frame then return end
	local size = db.size
	frame:SetSize(size, size)
	local px = ns.OnePixel(frame)
	frame.icon:ClearAllPoints()
	frame.icon:SetPoint("TOPLEFT", px * 2, -px * 2)
	frame.icon:SetPoint("BOTTOMRIGHT", -px * 2, px * 2)
	ns.UseFont(frame.text, ns.FONTS[ns.db.range.font], max(floor(size * 0.32), 10), "THICKOUTLINE")
	frame.text:SetText(L.INTERRUPT)
	frame.plate = nil
	ns.UpdateInterrupt()
end

-- For the tests
function ns.InterruptState()
	return { frame = frame, spot = spot }
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event)
	if event == "PLAYER_LOGIN" then
		self:UnregisterEvent("PLAYER_LOGIN")
		db = ns.db.interrupt
		-- The spot you drag; the warning itself hangs from the nameplate when there is one
		spot = CreateFrame("Frame", "DruidGodInterruptSpot", UIParent)
		spot:SetSize(db.size, db.size)
		frame = CreateFrame("Frame", "DruidGodInterrupt", UIParent)
		frame:SetFrameStrata("HIGH")
		frame:Hide()
		-- A red edge that breathes, the icon inside it, the word under it. All of it on an inner frame,
		-- whose alpha the game may set from a secret
		frame.inner = CreateFrame("Frame", nil, frame)
		frame.inner:SetAllPoints()
		frame.edge = frame.inner:CreateTexture(nil, "BACKGROUND")
		frame.edge:SetAllPoints()
		frame.edge:SetColorTexture(1, 0.15, 0.1, 1)
		frame.icon = frame.inner:CreateTexture(nil, "ARTWORK")
		frame.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		frame.text = frame.inner:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		frame.text:SetPoint("TOP", frame, "BOTTOM", 0, -2)
		frame.text:SetTextColor(1, 0.3, 0.2)
		frame.breath = frame:CreateAnimationGroup()
		frame.breath:SetLooping("BOUNCE")
		local fade = frame.breath:CreateAnimation("Alpha")
		fade:SetFromAlpha(1)
		fade:SetToAlpha(0.55)
		fade:SetDuration(0.3)
		ns.Movable(spot, "interrupt", DEFAULT_POINT, L.INTERRUPT_NAME)
		table.insert(ns.refreshers, ns.StyleInterrupt)
		for _, name in ipairs({ "PLAYER_TARGET_CHANGED", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP",
			"UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_INTERRUPTED",
			"UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE",
			"UPDATE_SHAPESHIFT_FORM" }) do
			pcall(self.RegisterEvent, self, name) -- an event the game doesn't have would stop the file
		end
		-- Cooldowns and reach change on their own while the target casts
		self:SetScript("OnUpdate", function(_, dt)
			elapsed = elapsed + dt
			if elapsed < POLL then return end
			elapsed = 0
			ns.UpdateInterrupt()
		end)
		ns.StyleInterrupt()
		return
	end
	ns.UpdateInterrupt()
end)
