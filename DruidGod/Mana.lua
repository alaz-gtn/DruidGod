local _, ns = ...
local L = ns.L

-- Two thin bars, one over the other, dragged together:
-- - Your mana while you're a bear or a cat. The game shows your rage or energy then, and in Forever
--   each shape costs over half your base mana, so a mark shows where you have enough to take the
--   form again (it turns red while you don't).
-- - The five-second rule, as MageGod has it. A spell that costs mana (a shapeshift too) stops what
--   your Spirit gives back for five seconds, and each new one starts the five again. After that your
--   mana comes back in ticks, every two seconds. Grey and emptying while you wait, then blue,
--   filling up to each tick.
local WAIT, TICK = 5, 2
local BEAT = 0.3 -- how far off the two-second beat a tick may still come (the server's lag)
local GAP = 3 -- between the two bars
local MANA = ns.POWER.mana
-- The MP5 label beside the rule's bar: grey while you wait, green while your mana comes back
local LABEL_WAIT = { 0.75, 0.75, 0.75 }
local LABEL_REGEN = { 0.3, 1, 0.3 }
-- The forms that cost mana to take, in case the game doesn't say which one you're in
local FORMS = { bear = 5487, dire = 9634, cat = 768 }

local db, holder, formBar, ruleBar
local waitEnds = 0 -- GetTime() when Spirit gives mana back again
local lastTick -- GetTime() of the last tick seen
local lastGain -- what it gave
local offBeat -- GetTime() of a gain off the beat: another one two seconds later moves the beat
local lastMana -- your mana, the last time the game let the addon read it
local knownMax -- and your most
local inCombat = false
local fullCurve -- your mana as a share to 0 when it's full and 1 when not, for when it's hidden
local lowCurve, lowShare -- 1 while your mana is under the form's cost, 0 from it on
local costs = {} -- by form spell: its mana cost, as the game said last time it would

local function Positive(v)
	if ns.IsSecret(v) then return true end
	return type(v) == "number" and v > 0
end

-- What a spell costs in mana: a number, true when the game hides it, or nil for nothing
local function ManaCost(spellID)
	if not (C_Spell and C_Spell.GetSpellPowerCost) then return end
	local list = C_Spell.GetSpellPowerCost(spellID)
	if ns.IsSecret(list) then return true end
	if type(list) ~= "table" then return end
	for _, c in ipairs(list) do
		if ns.IsSecret(c.type) or ns.IsSecret(c.cost) then return true end
		if c.type == MANA and (Positive(c.cost) or Positive(c.costPerSec)) then return c.cost end
	end
end

-- The form you're in, and what taking it again costs
local function FormSpell()
	local spellID = ns.ActiveForm()
	if spellID then return spellID end
	local powerType = ns.PowerType()
	if powerType == ns.POWER.energy then return FORMS.cat end
	if powerType == ns.POWER.rage then
		return ns.Knows({ FORMS.dire }) and FORMS.dire or FORMS.bear
	end
end

local function FormCost(spellID)
	if not spellID then return end
	local cost = ManaCost(spellID)
	if type(cost) == "number" then costs[spellID] = cost end
	return costs[spellID]
end

local function ReadCosts()
	for _, id in pairs(FORMS) do FormCost(id) end
	FormCost(ns.ActiveForm())
end

-- Your mana went up: a tick when it keeps the two-second beat. A potion, a gem or a drink comes
-- off it and doesn't move it, unless two gains in a row come two seconds apart
local function Gained(now, gain)
	if lastTick then
		if now - lastTick <= BEAT then
			-- Two gains in the same tick (your Spirit and a drink): one tick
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
	local mana = UnitPower("player", MANA)
	if ns.IsSecret(mana) then
		lastMana = nil
		return
	end
	if lastMana and mana > lastMana then Gained(GetTime(), mana - lastMana) end
	lastMana = mana
	local most = UnitPowerMax("player", MANA)
	if not ns.IsSecret(most) and most and most > 0 then knownMax = most end
end

-- The thin black edge and the dark back of each bar
local function Bar(name)
	local bar = CreateFrame("StatusBar", name, holder)
	bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	bar:SetMinMaxValues(0, 1)
	bar.edge = bar:CreateTexture(nil, "BACKGROUND", nil, -1)
	bar.edge:SetColorTexture(0, 0, 0, 1)
	local back = bar:CreateTexture(nil, "BACKGROUND")
	back:SetAllPoints()
	back:SetColorTexture(0.05, 0.04, 0.03, 0.8)
	bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	bar.text:SetPoint("CENTER")
	bar.text:SetShadowOffset(1, -1)
	bar.text:SetShadowColor(0, 0, 0, 1)
	bar:Hide()
	return bar
end

function ns.StyleMana()
	if not holder then return end
	local px = ns.OnePixel(holder)
	local size = max(floor(db.height * 0.9), 10)
	for _, bar in ipairs({ formBar, ruleBar }) do
		bar:SetSize(db.width, db.height)
		bar.edge:ClearAllPoints()
		bar.edge:SetPoint("TOPLEFT", -px, px)
		bar.edge:SetPoint("BOTTOMRIGHT", px, -px)
		ns.ThinFont(bar.text, size)
	end
	ns.ThinFont(ruleBar.label, size)
	-- MP5 sits against the rule bar's left end, their black edges one line between them
	ruleBar.tag:SetSize(ceil(ruleBar.label:GetStringWidth() or 0) + 8, db.height)
	ruleBar.tag:ClearAllPoints()
	ruleBar.tag:SetPoint("RIGHT", ruleBar, "LEFT", -px, 0)
	ruleBar.tagEdge:ClearAllPoints()
	ruleBar.tagEdge:SetPoint("TOPLEFT", -px, px)
	ruleBar.tagEdge:SetPoint("BOTTOMRIGHT", px, -px)
	-- The cost mark: two screen pixels wide, the bar's height
	formBar.mark:SetSize(2 * px, db.height)
	formBar.markLow:SetSize(2 * px, db.height)
	local c = db.colors.mana
	formBar:SetStatusBarColor(c.r, c.g, c.b)
	holder:SetSize(db.width, db.height * 2 + GAP)
end

-- The cost mark where your mana covers the form again; red while it doesn't
local function PlaceMark(cost, most)
	local share = cost and most and most > 0 and min(cost / most, 1)
	local show = db.formCost and share and share > 0
	formBar.mark:SetShown(show or false)
	formBar.low:SetShown(show or false)
	if not show then return end
	local x = db.width * share
	formBar.mark:ClearAllPoints()
	formBar.mark:SetPoint("CENTER", formBar, "LEFT", x, 0)
	formBar.markLow:ClearAllPoints()
	formBar.markLow:SetPoint("CENTER", formBar, "LEFT", x, 0)
	if share ~= lowShare and C_CurveUtil and C_CurveUtil.CreateCurve then
		lowShare = share
		lowCurve = C_CurveUtil.CreateCurve()
		if Enum and Enum.LuaCurveType then lowCurve:SetType(Enum.LuaCurveType.Step or Enum.LuaCurveType.Linear) end
		lowCurve:AddPoint(0, 1)
		lowCurve:AddPoint(max(share - 0.0001, 0), 1)
		lowCurve:AddPoint(share, 0)
		lowCurve:AddPoint(1, 0)
	end
	return share
end

local function UpdateForm(now)
	if ns.unlocked then
		-- A sample to drag and size
		formBar:SetMinMaxValues(0, 1000)
		formBar:SetValue(620)
		formBar.text:SetText(db.formText and "620" or "")
		PlaceMark(550, 1000)
		formBar.low:SetAlpha(0)
		return db.form
	end
	if not (db.form and ns.IsDruid() and ns.InFeralForm()) or ns.Dead() then return false end
	local mana, most = UnitPower("player", MANA), UnitPowerMax("player", MANA)
	if ns.IsSecret(most) then most = knownMax end
	formBar:SetMinMaxValues(0, most or 1)
	formBar:SetValue(mana)
	if db.formText then formBar.text:SetFormattedText("%d", mana) else formBar.text:SetText("") end
	local cost = FormCost(FormSpell())
	local share = PlaceMark(cost, most)
	if share then
		if ns.IsSecret(mana) then
			-- Hidden in a fight: the game itself says whether it's under the cost, through the transparency
			if lowCurve and UnitPowerPercent then formBar.low:SetAlpha(UnitPowerPercent("player", MANA, false, lowCurve)) end
		else
			formBar.low:SetAlpha(mana < cost and 1 or 0)
		end
	end
	return true
end

local function PaintRule(waiting, value, text)
	local color = db.colors[waiting and "wait" or "regen"]
	ruleBar:SetStatusBarColor(color.r, color.g, color.b)
	ruleBar:SetValue(value)
	ruleBar.text:SetText(db.text and text or "")
	local labelColor = waiting and LABEL_WAIT or LABEL_REGEN
	ruleBar.label:SetTextColor(labelColor[1], labelColor[2], labelColor[3])
	ruleBar.tag:SetShown(db.label)
end

local function UpdateRule(now)
	ruleBar:SetAlpha(1)
	if ns.unlocked then
		PaintRule(true, 0.64, "3.2")
		return db.rule
	end
	if not (db.rule and ns.IsDruid()) or ns.Dead() or (db.onlyCombat and not inCombat) then return false end
	local mana, most = UnitPower("player", MANA), UnitPowerMax("player", MANA)
	if ns.IsSecret(mana) or ns.IsSecret(most) then
		-- Hidden in a fight: the game still hides the bar at full mana, through its transparency
		if fullCurve and UnitPowerPercent then ruleBar:SetAlpha(UnitPowerPercent("player", MANA, false, fullCurve)) end
	elseif not most or most <= 0 or mana >= most then
		return false
	end
	if now < waitEnds then
		local left = waitEnds - now
		PaintRule(true, left / WAIT, format("%.1f", left))
	else
		local value = 1
		if db.ticks and lastTick then value = ((now - lastTick) % TICK) / TICK end
		PaintRule(false, value, lastGain and format("+%d", lastGain) or "")
	end
	return true
end

function ns.UpdateMana()
	if not holder then return end
	if not ns.IsDruid() then
		holder:Hide()
		return
	end
	local now = GetTime()
	local form, rule = UpdateForm(now), UpdateRule(now)
	formBar:SetShown(form)
	ruleBar:SetShown(rule)
	-- The rule's bar under your mana, or in its place when that one isn't up
	ruleBar:ClearAllPoints()
	if form then
		ruleBar:SetPoint("TOPLEFT", formBar, "BOTTOMLEFT", 0, -GAP)
	else
		ruleBar:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
	end
	holder:SetShown(form or rule)
end

-- For the tests
function ns.ManaState()
	return { holder = holder, form = formBar, rule = ruleBar, costs = costs }
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, unit, power, spellID)
	if event == "PLAYER_LOGIN" then
		self:UnregisterEvent("PLAYER_LOGIN")
		db = ns.db.mana
		holder = CreateFrame("Frame", "DruidGodMana", UIParent)
		holder:SetSize(160, 23)
		holder:Hide()
		formBar = Bar("DruidGodFormMana")
		formBar:SetPoint("TOPLEFT")
		-- The mark where your mana covers the form again: white, and red over it while it doesn't
		formBar.mark = formBar:CreateTexture(nil, "OVERLAY")
		formBar.mark:SetColorTexture(1, 1, 1, 0.9)
		formBar.low = CreateFrame("Frame", nil, formBar)
		formBar.low:SetAllPoints()
		formBar.low:SetFrameLevel(formBar:GetFrameLevel() + 2)
		formBar.markLow = formBar.low:CreateTexture(nil, "OVERLAY")
		formBar.markLow:SetColorTexture(1, 0.2, 0.15, 1)
		ruleBar = Bar("DruidGodManaRule")
		ruleBar.tag = CreateFrame("Frame", nil, ruleBar)
		ruleBar.tagEdge = ruleBar.tag:CreateTexture(nil, "BACKGROUND", nil, -1)
		ruleBar.tagEdge:SetColorTexture(0, 0, 0, 1)
		local tagBack = ruleBar.tag:CreateTexture(nil, "BACKGROUND")
		tagBack:SetAllPoints()
		tagBack:SetColorTexture(0.05, 0.04, 0.03, 0.9)
		ruleBar.label = ruleBar.tag:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		ruleBar.label:SetPoint("CENTER")
		ruleBar.label:SetText(L.MANA_LABEL)
		ruleBar.label:SetShadowOffset(1, -1)
		ruleBar.label:SetShadowColor(0, 0, 0, 1)
		local since = 0
		holder:SetScript("OnUpdate", function(_, dt)
			since = since + dt
			if since < 0.03 then return end
			since = 0
			ns.UpdateMana()
		end)
		if C_CurveUtil and C_CurveUtil.CreateCurve then
			fullCurve = C_CurveUtil.CreateCurve()
			if Enum and Enum.LuaCurveType then fullCurve:SetType(Enum.LuaCurveType.Linear) end
			fullCurve:AddPoint(0, 1)
			fullCurve:AddPoint(0.999, 1)
			fullCurve:AddPoint(1, 0)
		end
		inCombat = UnitAffectingCombat("player") and true or false
		ns.StyleMana()
		ns.Movable(holder, "mana", { "CENTER", "CENTER", 0, -175 }, L.MANA_NAME)
		table.insert(ns.refreshers, function() ns.StyleMana() ns.UpdateMana() end)
		self:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
		self:RegisterUnitEvent("UNIT_POWER_UPDATE", "player")
		self:RegisterUnitEvent("UNIT_POWER_FREQUENT", "player")
		self:RegisterUnitEvent("UNIT_MAXPOWER", "player")
		self:RegisterUnitEvent("UNIT_DISPLAYPOWER", "player")
		self:RegisterEvent("PLAYER_REGEN_DISABLED")
		self:RegisterEvent("PLAYER_REGEN_ENABLED")
		self:RegisterEvent("SPELLS_CHANGED")
		for _, name in ipairs({ "UPDATE_SHAPESHIFT_FORM", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST",
			"PLAYER_LEVEL_UP", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
			pcall(self.RegisterEvent, self, name)
		end
		ReadCosts()
		PowerChanged()
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		if unit ~= "player" or not spellID or ns.IsSecret(spellID) then return end
		if ManaCost(spellID) then waitEnds = GetTime() + WAIT end
	elseif event == "UNIT_POWER_UPDATE" or event == "UNIT_POWER_FREQUENT" then
		if not ns.IsSecret(power) and power ~= "MANA" then return end
		PowerChanged()
	elseif event == "PLAYER_REGEN_DISABLED" then
		inCombat = true
	elseif event == "PLAYER_REGEN_ENABLED" then
		inCombat = false
		ReadCosts()
		PowerChanged()
	elseif event == "SPELLS_CHANGED" or event == "PLAYER_LEVEL_UP" or event == "UPDATE_SHAPESHIFT_FORM"
		or event == "UNIT_MAXPOWER" or event == "UNIT_DISPLAYPOWER" then
		-- Talents change what a form costs, and a new level your base mana
		ReadCosts()
		PowerChanged()
	elseif event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" then
		-- A screen pixel is another size now
		ns.StyleMana()
	end
	ns.UpdateMana()
end)
