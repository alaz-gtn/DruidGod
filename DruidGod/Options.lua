local addonName, ns = ...
local L = ns.L

-- A dark window with a menu down the side, in the druid's class colour. Square pieces
-- only: Forever's client draws icons cut round with a mask as stripes
local WIDTH, HEIGHT = 660, 580
local SIDE = 170 -- the menu
local TOP = 60 -- the title bar
local PAGE_WIDTH = WIDTH - SIDE - 40
local ACCENT = ns.ACCENT
local TEXT = { 0.95, 0.93, 0.9 }
local MUTED = { 0.64, 0.6, 0.56 }
local window, scroll, scrollBar
local tabs, pages = {}, {}

local function SpellName(id)
	return C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id) or GetSpellInfo and GetSpellInfo(id)
end

local function SpellIcon(id, fallback)
	return C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id)
		or GetSpellTexture and GetSpellTexture(id) or fallback
end

-- Drawing pieces

local function Rect(parent, layer, r, g, b, a, sublevel)
	local t = parent:CreateTexture(nil, layer, nil, sublevel)
	t:SetColorTexture(r, g, b, a or 1)
	return t
end

-- A white block, to tint with SetVertexColor
local function Block(parent, layer, width, height)
	local t = Rect(parent, layer, 1, 1, 1)
	t:SetSize(width, height)
	return t
end

local function Icon(parent, size, texture, coords)
	local t = parent:CreateTexture(nil, "ARTWORK")
	t:SetSize(size, size)
	t:SetTexture(texture)
	t:SetTexCoord(unpack(coords or { 0.08, 0.92, 0.08, 0.92 }))
	return t
end

-- The addon's round font, over the game's in case it can't load
local function Fancy(fs, size, flags)
	ns.UseFont(fs, ns.FONTS.fredoka, size, flags)
end

local function Text(parent, template, color)
	local fs = parent:CreateFontString(nil, "ARTWORK", template or "GameFontHighlight")
	fs:SetTextColor(unpack(color or TEXT))
	fs:SetJustifyH("LEFT")
	return fs
end

-- A faint light behind a button while the mouse is on it
local function Highlight(button, alpha)
	local hl = button:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, alpha or 0.04)
end

-- An on/off switch for a CheckButton; returns the function that draws it
local function Switch(button, width, height)
	local track = Block(button, "ARTWORK", width, height)
	local knob = Block(button, "OVERLAY", height - 4, height - 4)
	local function Paint()
		local on = button:GetChecked()
		if on then track:SetVertexColor(unpack(ACCENT)) else track:SetVertexColor(0.3, 0.26, 0.22) end
		local shade = on and 1 or 0.7
		knob:SetVertexColor(shade, shade, shade)
		knob:ClearAllPoints()
		knob:SetPoint(on and "RIGHT" or "LEFT", track, on and "RIGHT" or "LEFT", on and -2 or 2, 0)
	end
	return track, Paint
end

local function Click()
	if SOUNDKIT then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
end

-- Controls: each one is a row of the page and knows how to read its setting back (Refresh)

-- A row with its text on the left, as tall as the text needs
local function Row(page, y, kind, text, textWidth, minHeight)
	local row = CreateFrame(kind, nil, page)
	local label = Text(row)
	label:SetPoint("LEFT", 10, 0)
	label:SetWidth(textWidth)
	label:SetText(text)
	local height = max(minHeight or 30, ceil(label:GetStringHeight() or 0) + 14)
	row:SetSize(PAGE_WIDTH, height)
	row:SetPoint("TOPLEFT", 0, y)
	row.label = label
	return row, y - height
end

local function Section(page, y, text)
	local title = page:CreateFontString(nil, "ARTWORK")
	Fancy(title, 14)
	title:SetTextColor(unpack(ACCENT))
	title:SetPoint("TOPLEFT", 10, y - 12)
	title:SetText(text)
	local line = Rect(page, "ARTWORK", ACCENT[1], ACCENT[2], ACCENT[3], 0.25)
	line:SetHeight(1)
	line:SetPoint("LEFT", title, "RIGHT", 10, 0)
	line:SetPoint("RIGHT", page, "RIGHT", -10, 0)
	return y - 36
end

-- A muted explanation under the controls
local function Hint(page, y, text)
	local hint = Text(page, "GameFontHighlightSmall", MUTED)
	hint:SetPoint("TOPLEFT", 10, y - 6)
	hint:SetWidth(PAGE_WIDTH - 20)
	hint:SetText(text)
	return y - 16 - ceil(hint:GetStringHeight() or 30)
end

local function Check(page, y, text, get, set, icon, coords)
	local row
	row, y = Row(page, y, "CheckButton", text, PAGE_WIDTH - (icon and 92 or 66))
	Highlight(row)
	if icon then
		local picture = Icon(row, 18, icon, coords)
		picture:SetPoint("LEFT", 10, 0)
		row.label:SetPoint("LEFT", 36, 0)
	end
	local switch, Paint = Switch(row, 34, 18)
	switch:SetPoint("RIGHT", -10, 0)
	row:SetScript("OnClick", function(self)
		set(self:GetChecked() and true or false)
		Paint()
		Click()
	end)
	row.Refresh = function()
		row:SetChecked(get())
		Paint()
	end
	row.setting = text
	table.insert(page.controls, row)
	return y
end

local function Slider(page, y, text, low, high, step, get, set)
	local row
	row, y = Row(page, y, "Frame", text, PAGE_WIDTH - 236)
	local value = Text(row, "GameFontHighlight", ACCENT)
	value:SetPoint("RIGHT", -10, 0)
	value:SetWidth(40)
	value:SetJustifyH("RIGHT")
	local slider = CreateFrame("Slider", nil, row)
	slider:SetOrientation("HORIZONTAL")
	slider:SetSize(150, 18)
	slider:SetPoint("RIGHT", -58, 0)
	slider:EnableMouse(true)
	local track = Rect(slider, "BACKGROUND", 0.3, 0.26, 0.22)
	track:SetSize(150, 4)
	track:SetPoint("CENTER")
	local thumb = Block(slider, "OVERLAY", 10, 16)
	slider:SetThumbTexture(thumb)
	local fill = Rect(slider, "ARTWORK", unpack(ACCENT))
	fill:SetHeight(4)
	fill:SetPoint("LEFT")
	fill:SetPoint("RIGHT", thumb, "CENTER")
	slider:SetMinMaxValues(low, high)
	slider:SetValueStep(step)
	if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
	slider:SetScript("OnValueChanged", function(self, v)
		v = floor(v / step + 0.5) * step
		value:SetText(v)
		if not self.loading then set(v) end
	end)
	slider.Refresh = function()
		slider.loading = true
		slider:SetValue(get())
		value:SetText(get())
		slider.loading = false
	end
	slider.setting = text
	table.insert(page.controls, slider)
	return y
end

-- One of a few values, with arrows to go through them: { { value, text, font =, icon = }, ... }
local function Choice(page, y, text, choices, get, set)
	local row
	row, y = Row(page, y, "Frame", text, PAGE_WIDTH - 280, 34)
	local box = CreateFrame("Button", nil, row)
	box:SetSize(250, 26)
	box:SetPoint("RIGHT", -10, 0)
	Rect(box, "BACKGROUND", 1, 1, 1, 0.06):SetAllPoints()
	Highlight(box)
	local value = box:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	value:SetPoint("LEFT", 26, 0)
	value:SetPoint("RIGHT", -26, 0)
	value:SetWordWrap(false)
	box:SetFontString(value)
	local picture = Icon(box, 16)
	local function Pick(step)
		local at = 1
		for i, c in ipairs(choices) do
			if c[1] == get() then at = i end
		end
		set(choices[(at - 1 + step) % #choices + 1][1])
		box.Refresh()
		Click()
	end
	box:SetScript("OnClick", function() Pick(1) end)
	for _, side in ipairs({ { "LEFT", "<", -1 }, { "RIGHT", ">", 1 } }) do
		local arrow = CreateFrame("Button", nil, box)
		arrow:SetSize(26, 26)
		arrow:SetPoint(side[1])
		local glyph = arrow:CreateFontString(nil, "ARTWORK")
		Fancy(glyph, 15)
		glyph:SetPoint("CENTER")
		glyph:SetText(side[2])
		glyph:SetTextColor(unpack(MUTED))
		arrow:SetScript("OnEnter", function() glyph:SetTextColor(unpack(ACCENT)) end)
		arrow:SetScript("OnLeave", function() glyph:SetTextColor(unpack(MUTED)) end)
		arrow:SetScript("OnClick", function() Pick(side[3]) end)
	end
	box.Refresh = function()
		for _, c in ipairs(choices) do
			if c[1] == get() then
				-- A font choice is written in that font
				ns.UseFont(value, c.font, c.font and 14 or 13)
				box:SetText(c[2])
				picture:SetShown(c.icon ~= nil)
				if c.icon then
					picture:SetTexture(c.icon)
					picture:ClearAllPoints()
					picture:SetPoint("RIGHT", value, "CENTER", -floor((value:GetStringWidth() or 0) / 2) - 5, 0)
				end
			end
		end
	end
	box.setting = text
	table.insert(page.controls, box)
	return y
end

local function PickColor(color, changed)
	local old = { r = color.r, g = color.g, b = color.b }
	local function apply()
		color.r, color.g, color.b = ColorPickerFrame:GetColorRGB()
		changed()
	end
	local function cancel()
		color.r, color.g, color.b = old.r, old.g, old.b
		changed()
	end
	if ColorPickerFrame.SetupColorPickerAndShow then
		ColorPickerFrame:SetupColorPickerAndShow({ r = color.r, g = color.g, b = color.b, swatchFunc = apply, cancelFunc = cancel })
	else
		ColorPickerFrame.hasOpacity = false
		ColorPickerFrame.func, ColorPickerFrame.cancelFunc = apply, cancel
		ColorPickerFrame:SetColorRGB(color.r, color.g, color.b)
		ColorPickerFrame:Hide()
		ColorPickerFrame:Show()
	end
end

-- A row with a square of colour on the right: click it to pick another
local function Swatch(page, y, text, color, changed)
	local row
	row, y = Row(page, y, "Button", text, PAGE_WIDTH - 66)
	Highlight(row)
	local edge = Rect(row, "ARTWORK", 0, 0, 0, 1)
	edge:SetSize(36, 20)
	edge:SetPoint("RIGHT", -10, 0)
	local square = Rect(row, "OVERLAY", color.r, color.g, color.b, 1)
	square:SetSize(34, 18)
	square:SetPoint("CENTER", edge)
	row.Refresh = function() square:SetColorTexture(color.r, color.g, color.b, 1) end
	row:SetScript("OnClick", function()
		Click()
		PickColor(color, function()
			changed()
			row.Refresh()
		end)
	end)
	row.setting = text
	table.insert(page.controls, row)
	return y
end

-- A row that does something when you click it, its word on the right
local function Action(page, y, text, word, run)
	local row
	row, y = Row(page, y, "Button", text, PAGE_WIDTH - 130)
	Highlight(row)
	local label = Text(row, "GameFontHighlight", ACCENT)
	label:SetPoint("RIGHT", -10, 0)
	label:SetJustifyH("RIGHT")
	label:SetText(word)
	row:SetScript("OnClick", function()
		Click()
		run()
	end)
	row.Refresh = function() end
	row.setting = text
	table.insert(page.controls, row)
	return y
end

-- The range display as it will look, one sample per state, in two rows (caster form, and bear or
-- cat): click one to change its colour
local SAMPLES = { melee = { 0, 5, 3 }, ranged = { 15, 20, 18 }, far = { 25, 30, 28 }, out = { 35, 40, 37 },
	hit = { 0, 5, 3 }, charge = { 10, 15, 12 }, approach = { 25, 30, 28 } }
local SAMPLE_ROWS = { { "melee", "ranged", "far", "out" }, { "hit", "charge", "approach" } }

local function Preview(page, y, changed)
	local range = ns.db.range
	local card = CreateFrame("Frame", nil, page)
	card:SetSize(PAGE_WIDTH - 20, 180)
	card:SetPoint("TOPLEFT", 10, y - 4)
	Rect(card, "BACKGROUND", 0, 0, 0, 0.35):SetAllPoints()
	local hint = Text(card, "GameFontHighlightSmall", MUTED)
	hint:SetPoint("BOTTOM", 0, 6)
	hint:SetText(L.PREVIEW_HINT)
	for rowIndex, row in ipairs(SAMPLE_ROWS) do
		local caption = Text(card, "GameFontHighlightSmall", ACCENT)
		caption:SetPoint("TOPLEFT", 8, -4 - (rowIndex - 1) * 78)
		caption:SetText(rowIndex == 1 and L.PREVIEW_CASTER or L.PREVIEW_FERAL)
		for place, state in ipairs(row) do
			local s = SAMPLES[state]
			local sample = CreateFrame("Button", nil, card)
			Highlight(sample, 0.06)
			local glow = sample:CreateTexture(nil, "BACKGROUND")
			local glowReady = glow:SetTexture(ns.GLOW) ~= false
			glow:SetBlendMode("ADD")
			glow:SetPoint("CENTER", sample, "CENTER", 0, 4)
			local square = sample:CreateTexture(nil, "ARTWORK")
			local number = sample:CreateFontString(nil, "ARTWORK")
			local unit = sample:CreateFontString(nil, "ARTWORK")
			local label = Text(sample, "GameFontHighlightSmall", MUTED)
			label:SetPoint("BOTTOM", 0, 2)
			label:SetText(L.RANGE[state])
			sample.number, sample.unit, sample.glow = number, unit, glow
			sample.Refresh = function()
				local cell = (PAGE_WIDTH - 20) / #SAMPLE_ROWS[1]
				sample:SetSize(cell - 8, 60)
				sample:ClearAllPoints()
				sample:SetPoint("TOPLEFT", (place - 1) * cell + 4, -16 - (rowIndex - 1) * 78)
				local c = range.colors[state]
				local size = min(range.textSize, 20)
				local font = ns.FONTS[range.font]
				ns.UseFont(number, font, size, "THICKOUTLINE")
				ns.UseFont(unit, font, max(floor(size * 0.5), 8), "OUTLINE")
				number:SetText(ns.RangeNumber(s[1], s[2], s[3]))
				unit:SetText(range.units == "meters" and L.METERS or L.YARDS)
				number:SetTextColor(c.r, c.g, c.b)
				unit:SetTextColor(c.r, c.g, c.b)
				square:SetColorTexture(c.r, c.g, c.b)
				-- Text, a colour square or both, centred together
				local showText, showSquare = range.style ~= "icon", range.style ~= "text"
				number:SetShown(showText)
				unit:SetShown(showText)
				square:SetShown(showSquare)
				local side = floor(size * 0.7)
				local width = (showSquare and side or 0) + (showSquare and showText and 6 or 0)
					+ (showText and (number:GetStringWidth() or 0) + 3 + (unit:GetStringWidth() or 0) or 0)
				local x = -width / 2
				square:SetSize(side, side)
				square:ClearAllPoints()
				square:SetPoint("LEFT", sample, "CENTER", x, 6)
				if showSquare then x = x + side + 6 end
				number:ClearAllPoints()
				number:SetPoint("LEFT", sample, "CENTER", x, 6)
				unit:ClearAllPoints()
				unit:SetPoint("BOTTOMLEFT", number, "BOTTOMRIGHT", 3, 2)
				glow:SetShown(state == "far" and range.farGlow and glowReady)
				glow:SetVertexColor(c.r, c.g, c.b, 0.7)
				glow:SetSize(width + size * 2, size * 2.4)
			end
			sample:SetScript("OnClick", function() PickColor(range.colors[state], changed) end)
			sample.setting = L.RANGE[state]
			table.insert(page.controls, sample)
		end
	end
	return y - 192
end

-- Pages and the menu

local function UpdateScrollBar()
	local range, height = scroll:GetVerticalScrollRange() or 0, scroll:GetHeight() or 0
	if range < 1 or height < 1 then
		scrollBar:Hide()
		return
	end
	local thumb = max(height * height / (height + range), 30)
	scrollBar.thumb:SetHeight(thumb)
	scrollBar.thumb:ClearAllPoints()
	scrollBar.thumb:SetPoint("TOP", 0, -(scroll:GetVerticalScroll() or 0) / range * (height - thumb))
	scrollBar:Show()
end

local function NewPage(key, title, icon, coords)
	local page = CreateFrame("Frame", nil, scroll)
	page:SetSize(PAGE_WIDTH, 10)
	page:Hide()
	page.controls = {}
	page.key = key
	pages[#pages + 1] = page
	local tab = CreateFrame("Button", nil, window)
	tab:SetSize(SIDE, 38)
	tab:SetPoint("TOPLEFT", 0, -TOP - 12 - (#pages - 1) * 40)
	Highlight(tab)
	tab.selected = Rect(tab, "BACKGROUND", ACCENT[1], ACCENT[2], ACCENT[3], 0.12)
	tab.selected:SetAllPoints()
	tab.bar = Rect(tab, "ARTWORK", unpack(ACCENT))
	tab.bar:SetPoint("TOPLEFT")
	tab.bar:SetPoint("BOTTOMLEFT")
	tab.bar:SetWidth(3)
	tab.icon = Icon(tab, 22, icon, coords)
	tab.icon:SetPoint("LEFT", 18, 0)
	tab.label = tab:CreateFontString(nil, "ARTWORK")
	Fancy(tab.label, 15)
	tab.label:SetPoint("LEFT", tab.icon, "RIGHT", 10, 0)
	tab.label:SetText(title)
	tab:SetScript("OnClick", function()
		ns.ShowOptionsPage(key)
		Click()
	end)
	tab.key = key
	tabs[#tabs + 1] = tab
	return page, -4
end

-- The page is as tall as what's on it, so the window scrolls when it doesn't fit
local function Done(page, y)
	page:SetHeight(-y + 12)
end

function ns.ShowOptionsPage(key)
	for i, page in ipairs(pages) do
		local on = page.key == key
		local tab = tabs[i]
		page:SetShown(on)
		tab.selected:SetShown(on)
		tab.bar:SetShown(on)
		tab.label:SetTextColor(unpack(on and TEXT or MUTED))
		if on then
			scroll:SetScrollChild(page)
			scroll:SetVerticalScroll(0)
			for _, control in ipairs(page.controls) do control.Refresh() end
		end
	end
	window.page = key
	UpdateScrollBar()
end

local function RefreshPage(key)
	for _, page in ipairs(pages) do
		if page.key == key and page:IsShown() then
			for _, control in ipairs(page.controls) do control.Refresh() end
		end
	end
end
ns.RefreshOptionsPage = RefreshPage

local function BuildWindow()
	window = CreateFrame("Frame", "DruidGodOptions", UIParent)
	window:SetSize(WIDTH, HEIGHT)
	window:SetPoint("CENTER")
	window:SetFrameStrata("HIGH")
	window:SetToplevel(true)
	window:EnableMouse(true)
	window:SetMovable(true)
	window:SetClampedToScreen(true)
	window:RegisterForDrag("LeftButton")
	window:SetScript("OnDragStart", window.StartMoving)
	window:SetScript("OnDragStop", window.StopMovingOrSizing)
	table.insert(UISpecialFrames, "DruidGodOptions") -- Escape closes it

	local edge = Rect(window, "BACKGROUND", 0, 0, 0, 0.9, -8)
	edge:SetPoint("TOPLEFT", -1, 1)
	edge:SetPoint("BOTTOMRIGHT", 1, -1)
	Rect(window, "BACKGROUND", 0.08, 0.07, 0.06, 0.97, -7):SetAllPoints()
	local side = Rect(window, "BACKGROUND", 0.055, 0.048, 0.04, 0.98, -6)
	side:SetPoint("TOPLEFT")
	side:SetPoint("BOTTOMLEFT")
	side:SetWidth(SIDE)
	local head = Rect(window, "BACKGROUND", 0.055, 0.048, 0.04, 0.98, -6)
	head:SetPoint("TOPLEFT")
	head:SetPoint("TOPRIGHT")
	head:SetHeight(TOP)
	local headLine = Rect(window, "ARTWORK", ACCENT[1], ACCENT[2], ACCENT[3], 0.5)
	headLine:SetPoint("TOPLEFT", 0, -TOP)
	headLine:SetPoint("TOPRIGHT", 0, -TOP)
	headLine:SetHeight(1)
	local sideLine = Rect(window, "ARTWORK", 1, 1, 1, 0.06)
	sideLine:SetPoint("TOPLEFT", SIDE, -TOP - 1)
	sideLine:SetPoint("BOTTOMLEFT", SIDE, 0)
	sideLine:SetWidth(1)

	local logo = window:CreateTexture(nil, "ARTWORK")
	logo:SetSize(38, 38)
	logo:SetPoint("TOPLEFT", 16, -11)
	logo:SetTexture("Interface\\AddOns\\DruidGod\\media\\icon")
	local title = window:CreateFontString(nil, "ARTWORK")
	Fancy(title, 22)
	title:SetTextColor(unpack(TEXT))
	title:SetPoint("TOPLEFT", logo, "TOPRIGHT", 12, -1)
	title:SetText("DruidGod")
	local GetMetadata = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
	local version = GetMetadata and GetMetadata(addonName, "Version")
	local subtitle = Text(window, "GameFontHighlightSmall", MUTED)
	subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 1, -2)
	subtitle:SetText(version and L.SUBTITLE .. "  ·  v" .. version or L.SUBTITLE)

	local close = CreateFrame("Button", nil, window)
	close:SetSize(32, 32)
	close:SetPoint("TOPRIGHT", -12, -14)
	Highlight(close, 0.08)
	local cross = close:CreateFontString(nil, "ARTWORK")
	cross:SetFont(GameFontNormal:GetFont(), 22, "")
	cross:SetPoint("CENTER", 0, 1)
	cross:SetText("×")
	cross:SetTextColor(unpack(MUTED))
	close:SetScript("OnEnter", function() cross:SetTextColor(1, 0.4, 0.35) end)
	close:SetScript("OnLeave", function() cross:SetTextColor(unpack(MUTED)) end)
	close:SetScript("OnClick", function() window:Hide() end)

	scroll = CreateFrame("ScrollFrame", nil, window)
	scroll:SetPoint("TOPLEFT", SIDE + 16, -TOP - 8)
	scroll:SetPoint("BOTTOMRIGHT", -24, 10)
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(self, delta)
		local range = self:GetVerticalScrollRange() or 0
		self:SetVerticalScroll(min(max((self:GetVerticalScroll() or 0) - delta * 40, 0), range))
		UpdateScrollBar()
	end)
	scroll:SetScript("OnScrollRangeChanged", UpdateScrollBar)
	scrollBar = CreateFrame("Frame", nil, window)
	scrollBar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 10, 0)
	scrollBar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 10, 0)
	scrollBar:SetWidth(4)
	Rect(scrollBar, "BACKGROUND", 1, 1, 1, 0.06):SetAllPoints()
	scrollBar.thumb = Rect(scrollBar, "ARTWORK", ACCENT[1], ACCENT[2], ACCENT[3], 0.6)
	scrollBar.thumb:SetWidth(4)
	scrollBar:Hide()
end

local function Build()
	local db = ns.db
	BuildWindow()
	local spells = ns.REMINDER_SPELLS

	-- Reminders: Mark of the Wild, Thorns, food and the trainer
	local rem = db.reminders
	local page, y = NewPage("buffs", L.TAB_BUFFS, SpellIcon(spells.mark[1], "Interface\\Icons\\Spell_Nature_Regeneration"))
	local function Reminders() ns.UpdateReminders() end
	y = Section(page, y, L.SEC_BUFFS)
	y = Check(page, y, L.OPT_REMINDERS_ON, function() return rem.enabled end, function(v) rem.enabled = v Reminders() end)
	y = Check(page, y, format(L.OPT_MARK, SpellName(spells.mark[1]) or "Mark of the Wild", SpellName(spells.gift[1]) or "Gift of the Wild"),
		function() return rem.mark end, function(v) rem.mark = v Reminders() end, SpellIcon(spells.mark[1]))
	y = Check(page, y, SpellName(spells.thorns[1]) or "Thorns",
		function() return rem.thorns end, function(v) rem.thorns = v Reminders() end, SpellIcon(spells.thorns[1]))
	y = Slider(page, y, L.OPT_WARN_TIME, 1, 10, 1, function() return rem.warnMinutes end,
		function(v) rem.warnMinutes = v Reminders() end)
	y = Check(page, y, L.OPT_IN_COMBAT, function() return rem.combat end, function(v) rem.combat = v Reminders() end)
	y = Check(page, y, L.OPT_CLICK, function() return rem.click end, function(v) rem.click = v Reminders() end)
	y = Hint(page, y, L.REMINDERS_HINT)
	local form = db.form
	y = Section(page, y, L.SEC_FORM)
	y = Check(page, y, L.OPT_FORM, function() return form.enabled end, function(v) form.enabled = v Reminders() end,
		SpellIcon(768, "Interface\\Icons\\Ability_Druid_CatForm"))
	local forms = ns.FIGHT_FORMS
	y = Choice(page, y, L.OPT_FORM_CHOICE, {
		{ "auto", L.FORM_AUTO },
		{ "cat", SpellName(forms.cat[1]) or "Cat Form", icon = SpellIcon(forms.cat[1]) },
		{ "bear", SpellName(forms.bear[2]) or "Bear Form", icon = SpellIcon(forms.bear[2]) },
		{ "moonkin", SpellName(forms.moonkin[1]) or "Moonkin Form", icon = SpellIcon(forms.moonkin[1]) },
	}, function() return form.choice end, function(v) form.choice = v Reminders() end)
	y = Hint(page, y, L.FORM_HINT)
	y = Section(page, y, L.SEC_FOOD)
	y = Check(page, y, L.OPT_FOOD_ON, function() return db.food.enabled end, function(v) db.food.enabled = v ns.UpdateFood() end,
		SpellIcon(19705))
	y = Section(page, y, L.SEC_GROUP)
	y = Check(page, y, format(L.OPT_GROUP_BUFFS, SpellName(spells.mark[1]) or "Mark of the Wild"),
		function() return db.groupBuffs.enabled end, function(v) db.groupBuffs.enabled = v ns.RefreshGroupBuffs() end,
		SpellIcon(spells.gift[1]))
	y = Check(page, y, L.OPT_REPAIR, function() return db.repair.enabled end,
		function(v) db.repair.enabled = v ns.RefreshRepair() end, "Interface\\Icons\\Trade_BlackSmithing")
	y = Slider(page, y, L.OPT_REPAIR_LOW, 5, 75, 5, function() return db.repair.low end,
		function(v) db.repair.low = v ns.RefreshRepair() end)
	y = Slider(page, y, L.OPT_REPAIR_BAGS, 0, 10, 1, function() return db.repair.bags end,
		function(v) db.repair.bags = v ns.RefreshRepair() end)
	y = Check(page, y, ns.REPAIR_TEXT.OPT_AUTO, function() return db.repair.auto end, function(v) db.repair.auto = v end,
		"Interface\\Icons\\INV_Misc_Coin_02")
	y = Check(page, y, ns.GROUP_NEEDS_TEXT.OPT, function() return db.groupNeeds.enabled end,
		function(v) db.groupNeeds.enabled = v ns.UpdateGroupNeeds() end)
	y = Check(page, y, ns.GROUP_NEEDS_TEXT.OPT_ANYWHERE, function() return db.groupNeeds.anywhere end,
		function(v) db.groupNeeds.anywhere = v ns.UpdateGroupNeeds() end)
	y = Hint(page, y, L.GROUP_HINT)
	y = Section(page, y, L.SEC_REAGENTS)
	y = Check(page, y, format(L.OPT_REAGENTS, SpellName(1225503) or "Reagent Economy"),
		function() return db.reagents.enabled end, function(v) db.reagents.enabled = v ns.RefreshReagents() end,
		C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(17034) or "Interface\\Icons\\INV_Misc_Food_02")
	y = Check(page, y, ns.REAGENT_TEXT.OPT_BUY, function() return db.reagents.buy end, function(v) db.reagents.buy = v end)
	y = Check(page, y, ns.REAGENT_MAP_TEXT.OPT_MAP, function() return db.reagents.map end, function(v) db.reagents.map = v ns.RefreshReagentMap() end)
	y = Section(page, y, L.SEC_GATHER)
	y = Check(page, y, format(L.OPT_GATHER, SpellName(2383) or "Find Herbs", SpellName(2580) or "Find Minerals"),
		function() return db.gather.enabled end, function(v) db.gather.enabled = v Reminders() end,
		SpellIcon(2580, "Interface\\Icons\\Spell_Nature_Earthquake"))
	local shield = db.shield
	local function ShieldChanged()
		ns.StyleShield()
		ns.UpdateShield()
	end
	y = Section(page, y, L.SEC_SHIELD)
	y = Check(page, y, L.OPT_SHIELD, function() return shield.enabled end, function(v) shield.enabled = v ShieldChanged() end,
		SpellIcon(17543, "Interface\\Icons\\INV_Potion_24"))
	y = Check(page, y, L.OPT_SHIELD_POTIONS, function() return shield.potions end,
		function(v) shield.potions = v ShieldChanged() end)
	y = Slider(page, y, L.OPT_WIDTH, 60, 400, 5, function() return shield.width end,
		function(v) shield.width = v ShieldChanged() end)
	y = Slider(page, y, L.OPT_HEIGHT, 6, 40, 1, function() return shield.height end,
		function(v) shield.height = v ShieldChanged() end)
	y = Check(page, y, L.OPT_SHIELD_TEXT, function() return shield.text end, function(v) shield.text = v ShieldChanged() end)
	y = Check(page, y, L.OPT_SHIELD_TIME, function() return shield.time end, function(v) shield.time = v ShieldChanged() end)
	y = Check(page, y, L.OPT_SHIELD_ICON, function() return shield.icon end, function(v) shield.icon = v ShieldChanged() end)
	y = Swatch(page, y, format(L.OPT_SHIELD_COLOR_OF, SpellName(17) or "Power Word: Shield"), shield.colors.powerWord, ShieldChanged)
	y = Swatch(page, y, L.OPT_SHIELD_COLOR, shield.color, ShieldChanged)
	y = Hint(page, y, L.SHIELD_HINT)
	y = Section(page, y, L.SEC_RESPEC)
	y = Check(page, y, L.OPT_RESPEC, function() return db.respec.enabled end, function(v) db.respec.enabled = v end,
		"Interface\\Icons\\INV_Misc_Coin_01")
	y = Hint(page, y, L.RESPEC_HINT)
	Done(page, y)

	-- Mana and energy: your mana as a bear or a cat, the five-second rule, the energy tick
	local mana = db.mana
	local function ManaChanged()
		ns.StyleMana()
		ns.UpdateMana()
	end
	page, y = NewPage("mana", L.TAB_MANA, SpellIcon(768, "Interface\\Icons\\Ability_Druid_CatForm"))
	y = Section(page, y, L.SEC_FORM_MANA)
	y = Check(page, y, L.OPT_FORM_MANA, function() return mana.form end, function(v) mana.form = v ManaChanged() end,
		SpellIcon(5487, "Interface\\Icons\\Ability_Racial_BearForm"))
	y = Check(page, y, L.OPT_FORM_COST, function() return mana.formCost end, function(v) mana.formCost = v ManaChanged() end)
	y = Check(page, y, L.OPT_FORM_TEXT, function() return mana.formText end, function(v) mana.formText = v ManaChanged() end)
	y = Swatch(page, y, L.OPT_FORM_COLOR, mana.colors.mana, ManaChanged)
	y = Hint(page, y, L.FORM_MANA_HINT)
	y = Section(page, y, L.SEC_MANA)
	y = Check(page, y, L.OPT_MANA, function() return mana.rule end, function(v) mana.rule = v ManaChanged() end,
		SpellIcon(29166, "Interface\\Icons\\Spell_Nature_Lightning"))
	y = Check(page, y, L.OPT_ONLY_COMBAT, function() return mana.onlyCombat end,
		function(v) mana.onlyCombat = v ManaChanged() end)
	y = Check(page, y, L.OPT_MANA_TEXT, function() return mana.text end, function(v) mana.text = v ManaChanged() end)
	y = Check(page, y, L.OPT_MANA_TICKS, function() return mana.ticks end, function(v) mana.ticks = v ManaChanged() end)
	y = Check(page, y, L.OPT_MANA_LABEL, function() return mana.label end, function(v) mana.label = v ManaChanged() end)
	y = Swatch(page, y, L.OPT_MANA_WAIT_COLOR, mana.colors.wait, ManaChanged)
	y = Swatch(page, y, L.OPT_MANA_REGEN_COLOR, mana.colors.regen, ManaChanged)
	y = Slider(page, y, L.OPT_WIDTH, 60, 400, 5, function() return mana.width end,
		function(v) mana.width = v ManaChanged() end)
	y = Slider(page, y, L.OPT_HEIGHT, 4, 30, 1, function() return mana.height end,
		function(v) mana.height = v ManaChanged() end)
	y = Hint(page, y, L.MANA_HINT)
	local energy = db.energy
	local function EnergyChanged()
		ns.StyleEnergy()
		ns.UpdateEnergy()
	end
	y = Section(page, y, L.SEC_ENERGY)
	y = Check(page, y, L.OPT_ENERGY, function() return energy.enabled end, function(v) energy.enabled = v EnergyChanged() end,
		SpellIcon(5217, "Interface\\Icons\\Ability_Mount_JungleTiger"))
	y = Check(page, y, L.OPT_ONLY_COMBAT, function() return energy.onlyCombat end,
		function(v) energy.onlyCombat = v EnergyChanged() end)
	y = Check(page, y, L.OPT_ENERGY_FULL, function() return energy.hideFull end,
		function(v) energy.hideFull = v EnergyChanged() end)
	y = Check(page, y, L.OPT_ENERGY_TEXT, function() return energy.text end, function(v) energy.text = v EnergyChanged() end)
	y = Swatch(page, y, L.OPT_ENERGY_COLOR, energy.color, EnergyChanged)
	y = Slider(page, y, L.OPT_WIDTH, 60, 400, 5, function() return energy.width end,
		function(v) energy.width = v EnergyChanged() end)
	y = Slider(page, y, L.OPT_HEIGHT, 2, 20, 1, function() return energy.height end,
		function(v) energy.height = v EnergyChanged() end)
	y = Hint(page, y, L.ENERGY_HINT)
	Done(page, y)

	-- Procs: what each looks like, where and how strong. Each change shows the sample a moment
	local procs = db.procs
	local function ProcsChanged()
		ns.StyleProcs()
		ns.PeekProcs()
	end
	page, y = NewPage("procs", L.TAB_PROCS, SpellIcon(ns.PROC_SOURCES.clearcasting, "Interface\\Icons\\Spell_Nature_CrystalBall"))
	for _, key in ipairs(ns.PROC_KEYS) do
		local name = ns.ProcName(key)
		local function Changed()
			ns.StyleProcs()
			ns.PeekProcs(key)
		end
		y = Section(page, y, name)
		y = Check(page, y, format(L["OPT_PROC_" .. strupper(key)], name), function() return procs[key].enabled end,
			function(v) procs[key].enabled = v Changed() end, SpellIcon(ns.PROC_SPELLS[key][1], SpellIcon(ns.PROC_SOURCES[key])))
		y = Swatch(page, y, L.OPT_PROC_COLOR, procs[key].color, Changed)
		y = Action(page, y, L.OPT_PROC_TEST, L.TRY, function() ns.TestProcs(key) end)
		-- What it needs: without it, it never shows
		y = Hint(page, y, format(L["PROC_NEEDS_" .. strupper(key)], SpellName(ns.PROC_SOURCES[key]) or "?"))
	end
	y = Section(page, y, L.SEC_PROCS_LOOK)
	y = Slider(page, y, L.OPT_PROCS_SIZE, 20, 200, 5, function() return procs.size end,
		function(v) ns.SetProcsSize(v) ns.PeekProcs() end)
	y = Slider(page, y, L.OPT_PROCS_X, -600, 600, 5, function() return (ns.ProcsOffset()) end,
		function(v) ns.MoveProcs(v, select(2, ns.ProcsOffset())) ns.PeekProcs() end)
	y = Slider(page, y, L.OPT_PROCS_Y, -400, 400, 5, function() return select(2, ns.ProcsOffset()) end,
		function(v) ns.MoveProcs((ns.ProcsOffset()), v) ns.PeekProcs() end)
	y = Slider(page, y, L.OPT_PROCS_GAP, 40, 400, 5, function() return procs.gap end,
		function(v) procs.gap = v ProcsChanged() end)
	y = Slider(page, y, L.OPT_PROCS_ALPHA, 10, 100, 5, function() return procs.alpha end,
		function(v) procs.alpha = v ProcsChanged() end)
	y = Slider(page, y, L.OPT_PROCS_CALM, 0, 100, 5, function() return procs.calm end,
		function(v) procs.calm = v ProcsChanged() end)
	y = Check(page, y, L.OPT_PROCS_TIMER, function() return procs.timer end,
		function(v) procs.timer = v ProcsChanged() end)
	y = Slider(page, y, L.OPT_PROCS_TIMER_SIZE, 12, 40, 1, function() return procs.timerSize end,
		function(v) procs.timerSize = v ProcsChanged() end)
	y = Action(page, y, L.OPT_PROCS_TEST, L.TRY, function() ns.TestProcs() end)
	y = Hint(page, y, L.PROCS_HINT)
	-- Your big cooldowns ready again: the pulse
	local pulse = db.pulse
	local function PulseChanged()
		ns.StylePulse()
		ns.TestPulse()
	end
	y = Section(page, y, L.SEC_PULSE)
	y = Check(page, y, L.OPT_PULSE, function() return pulse.enabled end, function(v) pulse.enabled = v ns.StylePulse() end)
	for _, w in ipairs(ns.PULSE_WATCH) do
		y = Check(page, y, ns.PulseName(w.key), function() return pulse.spells[w.key] end,
			function(v) pulse.spells[w.key] = v end, SpellIcon(w.ids[1]))
	end
	y = Slider(page, y, L.OPT_SIZE, 30, 160, 5, function() return pulse.size end, function(v) pulse.size = v PulseChanged() end)
	y = Slider(page, y, L.OPT_PULSE_ALPHA, 20, 100, 5, function() return pulse.alpha end, function(v) pulse.alpha = v PulseChanged() end)
	y = Swatch(page, y, L.OPT_PULSE_COLOR, pulse.color, PulseChanged)
	y = Action(page, y, L.OPT_PULSE_TEST, L.TRY, ns.TestPulse)
	y = Hint(page, y, L.PULSE_HINT)
	Done(page, y)

	-- Swing timer
	local swing = db.swing
	local function SwingChanged()
		ns.StyleSwing()
		ns.TestSwing()
	end
	page, y = NewPage("swing", L.TAB_SWING, SpellIcon(6807, "Interface\\Icons\\Ability_Druid_Maul"))
	y = Section(page, y, L.SEC_SWING)
	y = Check(page, y, L.OPT_SWING_ON, function() return swing.enabled end,
		function(v) swing.enabled = v ns.SwingBlizzard() ns.UpdateSwing() end)
	y = Check(page, y, L.OPT_SWING_FORMS, function() return swing.onlyForms end,
		function(v) swing.onlyForms = v ns.UpdateSwing() end)
	y = Check(page, y, L.OPT_SWING_BLIZZARD, function() return swing.hideBlizzard end,
		function(v) swing.hideBlizzard = v ns.SwingBlizzard() end)
	y = Slider(page, y, L.OPT_WIDTH, 60, 400, 5, function() return swing.width end,
		function(v) swing.width = v SwingChanged() end)
	y = Slider(page, y, L.OPT_HEIGHT, 6, 40, 1, function() return swing.height end,
		function(v) swing.height = v SwingChanged() end)
	y = Check(page, y, L.OPT_SWING_TIME, function() return swing.time end, function(v) swing.time = v SwingChanged() end)
	y = Check(page, y, L.OPT_SWING_ICON, function() return swing.icon end, function(v) swing.icon = v SwingChanged() end)
	y = Swatch(page, y, L.OPT_SWING_COLOR, swing.color, SwingChanged)
	y = Action(page, y, L.OPT_SWING_TEST, L.TRY, ns.TestSwing)
	y = Hint(page, y, L.SWING_HINT)
	Done(page, y)

	-- Range
	local range = db.range
	local function RangeChanged()
		ns.StyleRange()
		ns.UpdateRange()
		RefreshPage("range") -- the preview follows
	end
	page, y = NewPage("range", L.TAB_RANGE, SpellIcon(ns.RANGE_SPELLS.wrath, "Interface\\Icons\\Spell_Nature_AbolishMagic"))
	y = Preview(page, y, RangeChanged)
	y = Section(page, y, L.SEC_DISTANCE)
	y = Check(page, y, L.OPT_RANGE_ON, function() return range.enabled end, function(v) range.enabled = v RangeChanged() end)
	local rangeSpells = { { "auto", L.RANGE_SPELL_AUTO } }
	for _, key in ipairs(ns.RANGE_SPELL_ORDER) do
		local id = ns.RANGE_SPELLS[key]
		rangeSpells[#rangeSpells + 1] = { key, SpellName(id) or key, icon = SpellIcon(id) }
	end
	y = Choice(page, y, L.OPT_RANGE_SPELL, rangeSpells, function() return range.spell end,
		function(v) range.spell = v RangeChanged() end)
	y = Check(page, y, L.OPT_ONLY_COMBAT, function() return range.onlyCombat end, function(v) range.onlyCombat = v RangeChanged() end)
	y = Check(page, y, L.OPT_SHOW_STATE, function() return range.showState end, function(v) range.showState = v RangeChanged() end)
	y = Check(page, y, L.OPT_FAR, function() return range.farGlow end, function(v) range.farGlow = v RangeChanged() end)
	y = Section(page, y, L.SEC_LOOK)
	y = Choice(page, y, L.OPT_DISPLAY, { { "number", L.DISPLAY.number }, { "bracket", L.DISPLAY.bracket } },
		function() return range.display end, function(v) range.display = v RangeChanged() end)
	y = Choice(page, y, L.OPT_UNITS, { { "yards", L.UNITS.yards }, { "meters", L.UNITS.meters } },
		function() return range.units end, function(v) range.units = v RangeChanged() end)
	y = Choice(page, y, L.OPT_FONT, {
		{ "fredoka", L.FONTS.fredoka, font = ns.FONTS.fredoka },
		{ "changa", L.FONTS.changa, font = ns.FONTS.changa },
		{ "game", L.FONTS.game },
	}, function() return range.font end, function(v) range.font = v RangeChanged() end)
	y = Choice(page, y, L.OPT_STYLE, { { "text", L.STYLE.text }, { "icon", L.STYLE.icon }, { "both", L.STYLE.both } },
		function() return range.style end, function(v) range.style = v RangeChanged() end)
	y = Choice(page, y, L.OPT_POSITION, { { "plate", L.POSITION.plate }, { "free", L.POSITION.free } },
		function() return range.anchor end, function(v) range.anchor = v RangeChanged() end)
	y = Choice(page, y, L.OPT_PLATE_SIDE, {
		{ "top", L.PLATE_SIDE.top }, { "bottom", L.PLATE_SIDE.bottom },
		{ "left", L.PLATE_SIDE.left }, { "right", L.PLATE_SIDE.right },
	}, function() return range.plateSide end, function(v) range.plateSide = v RangeChanged() end)
	y = Slider(page, y, L.OPT_PLATE_GAP, -20, 60, 1, function() return range.plateGap end,
		function(v) range.plateGap = v RangeChanged() end)
	y = Slider(page, y, L.OPT_SIZE, 12, 48, 1, function() return range.textSize end, function(v) range.textSize = v RangeChanged() end)
	Done(page, y)

	-- Your target: your effects on it, and the interrupt
	local debuffs, interrupt = db.debuffs, db.interrupt
	local function DebuffsChanged()
		ns.StyleDebuffs()
	end
	page, y = NewPage("target", L.TAB_TARGET, SpellIcon(8921, "Interface\\Icons\\Spell_Nature_StarFall"))
	y = Section(page, y, L.SEC_DEBUFFS)
	y = Check(page, y, L.OPT_DEBUFFS, function() return debuffs.enabled end, function(v) debuffs.enabled = v DebuffsChanged() end)
	for _, f in ipairs(ns.DEBUFF_FAMILIES) do
		local id = f.source and f.source[1] or f.ids[1]
		y = Check(page, y, SpellName(f.ids[1]) or f.key, function() return debuffs.spells[f.key] end,
			function(v) debuffs.spells[f.key] = v DebuffsChanged() end, SpellIcon(id))
	end
	y = Slider(page, y, L.OPT_SIZE, 18, 48, 1, function() return debuffs.size end, function(v) debuffs.size = v DebuffsChanged() end)
	y = Hint(page, y, L.DEBUFFS_HINT)
	y = Section(page, y, L.SEC_INTERRUPT)
	y = Check(page, y, L.OPT_INTERRUPT, function() return interrupt.enabled end,
		function(v) interrupt.enabled = v ns.UpdateInterrupt() end, SpellIcon(5211, "Interface\\Icons\\Ability_Druid_Bash"))
	y = Slider(page, y, L.OPT_SIZE, 24, 80, 2, function() return interrupt.size end,
		function(v) interrupt.size = v ns.StyleInterrupt() end)
	y = Hint(page, y, L.INTERRUPT_HINT)
	Done(page, y)

	-- Aggro
	page, y = NewPage("threat", L.TAB_THREAT, "Interface\\Icons\\Ability_Warrior_Challange")
	y = Section(page, y, L.SEC_THREAT)
	y = Check(page, y, L.OPT_THREAT, function() return range.threat end, function(v) range.threat = v ns.UpdateThreat() end)
	y = Slider(page, y, L.OPT_THREAT_PCT, 50, 100, 5, function() return range.threatPct end, function(v) range.threatPct = v ns.UpdateThreat() end)
	y = Hint(page, y, L.THREAT_HINT)
	Done(page, y)

	-- At the foot of the menu: moving the displays and the minimap button
	local unlock = CreateFrame("Button", nil, window)
	unlock:SetSize(SIDE - 28, 30)
	unlock:SetPoint("BOTTOMLEFT", 14, 46)
	Rect(unlock, "BACKGROUND", ACCENT[1], ACCENT[2], ACCENT[3], 0.14):SetAllPoints()
	Highlight(unlock, 0.08)
	local unlockText = unlock:CreateFontString(nil, "ARTWORK")
	Fancy(unlockText, 13)
	unlockText:SetTextColor(unpack(ACCENT))
	unlock:SetFontString(unlockText)
	unlock:SetScript("OnClick", function()
		ns.SetUnlocked(not ns.unlocked)
		unlock:SetText(ns.unlocked and L.LOCK or L.UNLOCK)
	end)
	window.unlockButton = unlock
	local minimap = CreateFrame("CheckButton", nil, window)
	minimap:SetSize(SIDE - 20, 26)
	minimap:SetPoint("BOTTOMLEFT", 10, 12)
	Highlight(minimap)
	local switch, Paint = Switch(minimap, 28, 16)
	switch:SetPoint("LEFT", 4, 0)
	local minimapLabel = Text(minimap, "GameFontHighlightSmall", MUTED)
	minimapLabel:SetPoint("LEFT", switch, "RIGHT", 8, 0)
	minimapLabel:SetPoint("RIGHT", -4, 0)
	minimapLabel:SetText(L.OPT_MINIMAP_BUTTON)
	minimap:SetScript("OnClick", function(self)
		db.minimapButton.hide = not self:GetChecked()
		ns.UpdateMinimapButton()
		Paint()
		Click()
	end)
	window.minimapCheck = minimap
	window:SetScript("OnShow", function()
		minimap:SetChecked(not db.minimapButton.hide)
		Paint()
		unlock:SetText(ns.unlocked and L.LOCK or L.UNLOCK)
	end)
	window:Hide()
end

function ns.ToggleOptions(key)
	if not window then Build() end
	if window:IsShown() and not key then
		window:Hide()
		return
	end
	window:Show()
	ns.ShowOptionsPage(key or window.page or "buffs")
end

-- For the tests
function ns.OptionsWindow()
	return window, pages
end

ns.commands.options = function() ns.ToggleOptions() end
ns.commands.opciones = ns.commands.options
ns.commands.config = ns.commands.options
