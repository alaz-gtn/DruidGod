"""Loads the addon against a mocked WoW API (LuaJIT = Lua 5.1) and checks its behaviour.

Usage: python -I test_addon.py <DruidGod folder> [enUS|esES]
Needs: pip install lupa
"""
import re
import sys
from pathlib import Path

from lupa.luajit21 import LuaRuntime

ADDON = Path(sys.argv[1])
LOCALE = sys.argv[2] if len(sys.argv) > 2 else "enUS"
lua = LuaRuntime(unpack_returned_tuples=True)

printed = []
lua.globals().py_print = lambda *a: printed.append(" ".join(str(x) for x in a))
lua.globals().LOCALE = LOCALE

MOCKS = r'''
print = function(...) local t = {} for i = 1, select("#", ...) do t[#t+1] = tostring((select(i, ...))) end py_print(table.concat(t, " ")) end
format = string.format; strlower = string.lower; strupper = string.upper; max = math.max; min = math.min; abs = math.abs
floor = math.floor; ceil = math.ceil
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
GetLocale = function() return LOCALE end
-- A value the game hides from addons
SECRET = {}
-- A hidden value that still carries what it hides, for the game's own setters to use
function Hidden(v) return { hidden = v } end
local function Unwrap(v) if type(v) == "table" and v.hidden ~= nil then return v.hidden end return v end
issecretvalue = function(v) return v == SECRET or (type(v) == "table" and v.hidden ~= nil) end

SPELLS = {
  [1126] = "Mark of the Wild", [5232] = "Mark of the Wild", [9885] = "Mark of the Wild",
  [21849] = "Gift of the Wild", [21850] = "Gift of the Wild",
  [467] = "Thorns", [782] = "Thorns", [9910] = "Thorns",
  [19705] = "Well Fed",
  [5176] = "Wrath", [8921] = "Moonfire", [2912] = "Starfire", [339] = "Entangling Roots", [770] = "Faerie Fire",
  [768] = "Cat Form", [5487] = "Bear Form", [9634] = "Dire Bear Form",
  [16979] = "Feral Charge (Bear)", [999555] = "Feral Charge (Cat)",
  [16864] = "Omen of Clarity", [16870] = "Clearcasting",
  [408248] = "Eclipse", [408255] = "Eclipse", [441260] = "Eclipse",
  [16880] = "Nature's Grace", [16886] = "Nature's Grace",
  [29166] = "Innervate", [5217] = "Tiger's Fury", [6807] = "Maul",
  [1328827] = "Poised", [1328829] = "Poised", [17116] = "Nature's Swiftness",
  [2383] = "Find Herbs", [2580] = "Find Minerals",
  [17] = "Power Word: Shield", [10901] = "Power Word: Shield",
  [17543] = "Fire Protection", [17544] = "Frost Protection",
  [20484] = "Rebirth", [20739] = "Rebirth", [1225503] = "Reagent Economy",
  [6229] = "Shadow Ward", [11426] = "Ice Barrier",
  [3561] = "Teleport: Stormwind", [1459] = "Arcane Intellect", [17031] = "Rune of Teleportation",
  [22812] = "Barkskin", [5211] = "Bash", [1079] = "Rip", [1328617] = "Lacerate", [24858] = "Moonkin Form",
}
-- How far each spell reaches
REACH = { Wrath = 30, Moonfire = 30, Starfire = 30, ["Entangling Roots"] = 30, ["Faerie Fire"] = 30,
  ["Feral Charge (Bear)"] = 25, ["Feral Charge (Cat)"] = 25 }

-- Game state the tests change
G = { class = "DRUID", level = 20, known = {}, auras = {}, auraTimes = {}, secret = false, combat = false,
      now = 100, timers = {}, target = nil, dist = 27, secretRange = false, uncached = {}, items = {},
      group = false, threat = nil, plate = nil, speed = {}, cursor = { 0, 100 }, dead = false, bags = {},
      epoch = 1000000, mainHand = 900, secretMana = false, secretEnergy = false, tipsLoading = false,
      powerType = 0, power = { [0] = 1000, [1] = 0, [3] = 100 }, powerMax = { [0] = 1000, [1] = 100, [3] = 100 },
      form = 0, forms = {} }
-- What each spell costs in mana (Maul costs rage: nothing here)
MANA_COSTS = { [5176] = 10, [8921] = 25, [1126] = 20, [467] = 35, [768] = 550, [5487] = 550, [9634] = 550 }
UnitPowerType = function() return G.powerType end
UnitPower = function(_, kind)
  kind = kind or G.powerType
  local v = G.power[kind] or 0
  if (kind == 0 and G.secretMana) or (kind == 3 and G.secretEnergy) then return Hidden(v) end
  return v
end
UnitPowerMax = function(_, kind) return G.powerMax[kind or G.powerType] end
-- A screen pixel is half a UI unit here
PixelUtil = { GetPixelToUIUnitFactor = function() return 0.5 end }
C_CurveUtil = { CreateCurve = function()
  local c = { points = {} }
  function c:SetType() end
  function c:AddPoint(x, y) table.insert(self.points, { x, y }) end
  return c
end }
local function EvalCurve(c, x)
  local p = c.points
  if x <= p[1][1] then return p[1][2] end
  for i = 2, #p do if x <= p[i][1] then local a, b = p[i - 1], p[i] return a[2] + (b[2] - a[2]) * (x - a[1]) / (b[1] - a[1]) end end
  return p[#p][2]
end
UnitPowerPercent = function(_, kind, _, curve)
  local share = G.power[kind] / G.powerMax[kind]
  local v = curve and EvalCurve(curve, share) or share
  if (kind == 0 and G.secretMana) or (kind == 3 and G.secretEnergy) then return Hidden(v) end
  return v
end
-- The forms on your bar: { icon, active, castable, spellID }
GetShapeshiftForm = function() return G.form end
GetShapeshiftFormInfo = function(i) local f = G.forms[i] if f then return f[1], f[2], f[3], f[4] end end
time = function() return G.epoch end
GetInventoryItemID = function(_, slot) if slot == 16 then return G.mainHand end end
GetInventoryItemTexture = function(_, slot) if slot == 16 and G.mainHand then return "staff" end end
UnitAttackSpeed = function() return 2.5 end
-- Swing timers: the range the game reports, and its own setting
SWING_RANGE, SWING_CHECKS = {}, {}
C_SwingTimer = { EnableRangeCheck = function(t, on) SWING_CHECKS[t] = on end,
  IsTargetWithinSwingRange = function(t) return SWING_RANGE[t] end }
CVARS = { showSwingTimer = "1" }
C_CVar = { GetCVar = function(n) return CVARS[n] end, SetCVar = function(n, v) CVARS[n] = v end }
-- Food in the bags: by bag, { itemID, count }; what each one's tooltip says
NUM_BAG_SLOTS = 4
FOODS = { [700] = "Roast Raptor", [701] = "Freshly Baked Bread", [703] = "Roasted Boar Meat" }
ITEM_SPELL_TRIGGER_ONUSE = "Use:"
FOOD_TIPS = {
  [700] = "Use: Restores 1392 health over 27 sec. If you spend at least 10 seconds eating you will become well fed and gain 12 Stamina and Spirit for 15 min.",
  [701] = "Use: Restores 552 health over 24 sec. Must remain seated while eating.",
  -- As Forever words it
  [703] = "Use: Restores 58 health over 18 sec.  Must remain seated while eating.  If you spend at least 10 sec eating, you will become well fed and gain 1 Strength for 15 min.  Additionally, experience gained from kills is increased by 5%. (1 Sec Cooldown)",
}
C_Container = {
  GetContainerNumSlots = function(bag) return G.bags[bag] and #G.bags[bag] or 0 end,
  GetContainerNumFreeSlots = function(bag) if bag == 0 then return FREE_SLOTS, 0 end return 0, 0 end,
  GetContainerItemInfo = function(bag, slot) local it = G.bags[bag] and G.bags[bag][slot] if it then return { itemID = it[1], stackCount = it[2] } end end,
}
C_TooltipInfo = { GetBagItem = function(bag, slot)
  local it = G.bags[bag] and G.bags[bag][slot]
  if not it then return end
  if G.tipsLoading then return { lines = { { leftText = FOODS[it[1]] } } } end
  return { lines = { { leftText = FOODS[it[1]] }, { leftText = FOOD_TIPS[it[1]] } } }
end }

UnitClass = function() return "Class", G.class end
UnitLevel = function() return G.level end
GetMaxPlayerLevel = function() return 60 end
UnitRace = function() return "Night Elf", "NightElf" end
GetTime = function() return G.now end
IsPlayerSpell = function(id) return G.known[id] or false end
local function KnownByName(name) for id in pairs(G.known) do if G.known[id] and SPELLS[id] == name then return true end end end
PASSIVE = {}
SECRET_COSTS = false
C_Spell = {
  GetSpellName = function(id) return SPELLS[id] end,
  IsSpellPassive = function(id) return PASSIVE[id] or false end,
  GetSpellTexture = function(id) return id end,
  GetSpellInfo = function(name) if KnownByName(name) then return { name = name, maxRange = REACH[name] } end end,
  GetSpellPowerCost = function(id)
    if SECRET_COSTS then return SECRET end
    local c = MANA_COSTS[id] if c then return { { type = 0, cost = c, costPerSec = 0 } } end return {}
  end,
  IsSpellInRange = function(spell, unit)
    if unit and unit:find("^party") then return not (G.far and G.far[unit]) end
    if G.secretRange then return SECRET end
    if REACH[spell] and KnownByName(spell) then return G.dist <= REACH[spell] end
  end,
}
C_Spell.GetSpellCooldown = function(id) return COOLDOWNS[id] end
C_Spell.GetSpellCooldownDuration = function(id)
  local cd = COOLDOWNS[id]
  return { IsZero = function() if cd and cd.secretZero then return SECRET end return not (cd and cd.isActive and not cd.gcd) end }
end
G.LOC = 0
C_LossOfControl = { GetActiveLossOfControlDataCount = function() return G.LOC end }
C_Spell.IsSpellUsable = function(id) return not UNUSABLE[id] end
C_UnitAuras = { GetAuraDataByIndex = function(unit, i)
  if G.secret then return SECRET end
  if unit ~= "player" then local list = G.party[unit] local n = list and list[i] if n then return { name = n } end return end
  local name = G.auras[i] if not name then return end
  local t = G.auraTimes[name]
  return { name = name, expirationTime = t and t[1] or 0, duration = t and t[2] or 0, spellId = t and t[3] } end }
C_Secrets = { ShouldAurasBeSecret = function() return G.secret end }
C_NamePlate = { GetNamePlateForUnit = function() return G.plate end }
UnitExists = function(u)
  if u == "target" then return G.target ~= nil end
  if u:find("^party") or u:find("^raid") then return G.party[u] ~= nil end
  return true
end
G.party = {}
IsInRaid = function() return false end
UnitIsUnit = function(a, b) return a == b end
UnitIsConnected = function() return true end
UnitName = function(u) return u end
-- Gear: by slot, { now, most }; free slots in the backpack; a merchant who repairs
DURABILITY = {}
GetInventoryItemDurability = function(slot) local d = DURABILITY[slot] if d then return d[1], d[2] end end
FREE_SLOTS = 20
CanMerchantRepair = function() return G.canRepair end
UnitCanAttack = function() return G.target and G.target.hostile end
UnitIsDead = function() return false end
UnitIsDeadOrGhost = function() return G.dead end
UnitOnTaxi = function() return G.taxi end
IsInInstance = function() return G.instance, G.instance and "party" or "none" end
-- The minimap's tracking list: { name, spellID, active, type }
G.tracking = {}
C_Minimap = {
  GetNumTrackingTypes = function() return #G.tracking end,
  GetTrackingInfo = function(i) return G.tracking[i] end,
}
UnitGetTotalAbsorbs = function() return G.absorb end
IsMounted = function() return G.mounted end
-- Spell cooldowns, by spell: what C_Spell.GetSpellCooldown hands over; spells you can't use now
COOLDOWNS, UNUSABLE = {}, {}
-- What the target casts: the eleven values UnitCastingInfo gives, or nil; the same for a channel
CAST, CHANNEL = nil, nil
UnitCastingInfo = function() if CAST then return unpack(CAST, 1, 11) end end
UnitChannelInfo = function() if CHANNEL then return unpack(CHANNEL, 1, 11) end end
UnitAffectingCombat = function() return G.combat end
InCombatLockdown = function() return G.combat end
CheckInteractDistance = function(_, i) if G.secretRange then return SECRET end return G.dist <= (i == 3 and 8 or 28) end
GetUnitSpeed = function(u) return G.speed[u] or 0 end
IsInGroup = function() return G.group end
UnitDetailedThreatSituation = function() if G.threat then return G.threat[1], G.threat[2], G.threat[3], G.threat[4] end end
C_Item = {
  GetItemInfo = function(id) if ITEM_YARDS[id] then return "range item" end end,
  IsItemDataCachedByID = function(id) return not G.uncached[id] end,
  IsItemInRange = function(id)
    if G.secretRange then return SECRET end
    if G.uncached[id] or not ITEM_YARDS[id] then return nil end
    return G.dist <= ITEM_YARDS[id]
  end,
  RequestLoadItemDataByID = function() end,
  GetItemCount = function(id) return G.items[id] or 0 end,
  GetItemNameByID = function(id) return FOODS[id] or ITEM_NAMES[id] or "item " .. id end,
  GetItemIconByID = function(id) return id * 10 end,
  GetItemInfoInstant = function(id) if FOODS[id] then return id, "t", "s", "", 0, 0, 5 end return id, "t", "s", "", 0, 15, 0 end,
}
ITEM_YARDS = {}
ITEM_NAMES = { [17034] = "Maple Seed", [17035] = "Stranglethorn Seed", [17021] = "Wild Berries" }
-- A merchant's goods, by item
MERCHANT = {}
GetMerchantNumItems = function() return #MERCHANT end
GetMerchantItemID = function(i) return MERCHANT[i] end
function BuildItemYards(ns) for _, step in ipairs(ns.RANGE_ITEMS) do for _, id in ipairs(step[2]) do ITEM_YARDS[id] = step[1] end end end
C_Timer = { After = function(t, f) table.insert(G.timers, f) end, NewTicker = function() return { Cancel = function() end } end }
function RunTimers() local t = G.timers G.timers = {} for _, f in ipairs(t) do f() end end
GetCursorPosition = function() return G.cursor[1], G.cursor[2] end

-- Frames and textures: the methods the tests look at keep their state, the rest do nothing
local function Texture() local t = { shown = true } setmetatable(t, { __index = function(_, k) return function(self, ...)
  if k == "SetShown" then self.shown = (...) and true or false
  elseif k == "Hide" then self.shown = false elseif k == "Show" then self.shown = true
  elseif k == "IsShown" then return self.shown
  elseif k == "SetTexture" then self.tex = ... elseif k == "SetDesaturated" then self.desat = ...
  elseif k == "SetColorTexture" or k == "SetTextColor" or k == "SetVertexColor" then self.color = { ... }
  elseif k == "SetText" then
    -- As in the game: a text with no font can't be written
    if rawget(self, "isFont") and not rawget(self, "font") then error("FontString:SetText(): Font not set", 2) end
    self.text = ...
  elseif k == "GetStringWidth" then return #tostring(self.text or "") * 6
  elseif k == "SetFormattedText" then
    if rawget(self, "isFont") and not rawget(self, "font") then error("FontString:SetFormattedText(): Font not set", 2) end
    local args = { ... }
    for i = 2, #args do if issecretvalue(args[i]) then self.hiddenText = true end args[i] = Unwrap(args[i]) end
    self.text = format(unpack(args))
  elseif k == "SetFont" then self.font = { ... }
  elseif k == "SetFontObject" then local o = ... self.fontObject = o self.font = o and o.font self.color = nil
  elseif k == "GetTextColor" then if rawget(self, "color") then return unpack(self.color) end
  elseif k == "SetPoint" then self.points = rawget(self, "points") or {} table.insert(self.points, { ... })
  elseif k == "ClearAllPoints" then self.points = {}
  elseif k == "SetSize" then self.width, self.height = ...
  elseif k == "SetWidth" then self.width = ... elseif k == "SetHeight" then self.height = ...
  elseif k == "SetAlpha" then self.alpha = ...
  elseif k == "GetText" then return self.text
  elseif k == "CreateAnimationGroup" then return CreateFrame("Frame") end
end end }) return t end
NAMED = {}
-- Secure frames, and what an addon tried to do to them in a fight
SECURE, BLOCKED = {}, {}
function Protected(frame)
  for _, s in ipairs(SECURE) do
    local p = s
    while p do
      if rawequal(p, frame) then return true end
      p = rawget(p, "parent")
    end
  end
  return false
end

function CreateFrame(kind, name, parent, template)
  local f = { scripts = {}, events = {}, kind = kind, parent = parent, template = template, shown = true, attrs = {}, width = 100 }
  setmetatable(f, { __index = function(_, k)
    if k:match("^Create") then return function() return CreateFrame("Frame") end end
    if k:match("^%u") then return function() end end
  end })
  function f:SetScript(n, fn) self.scripts[n] = fn end
  function f:GetScript(n) return self.scripts[n] end
  function f:RegisterEvent(e) self.events[e] = true end
  function f:RegisterUnitEvent(e) self.events[e] = true end
  function f:UnregisterEvent(e) self.events[e] = nil end
  function f:CreateTexture() local t = Texture() t.owner = self DRAWN[#DRAWN + 1] = t return t end
  -- A text made with a template has that template's font; one made without has none until it's given one
  function f:CreateFontString(_, _, template)
    local t = Texture() t.isFont = true if template then t.font = { template } end
    t.owner = self DRAWN[#DRAWN + 1] = t
    return t
  end
  function f:SetAlpha(a) self.alpha = Unwrap(a) self.hiddenAlpha = issecretvalue(a) end
  -- The game sets an alpha from a boolean, even a secret one
  function f:SetAlphaFromBoolean(b, yes, no) if Unwrap(b) then self.alpha = yes else self.alpha = no end end
  function f:SetStatusBarColor(...) self.barColor = { ... } end
  function f:SetShown(v) self.shown = v and true or false end
  function f:Hide() self.shown = false end function f:Show() self.shown = true end
  function f:IsShown() return self.shown end
  function f:IsVisible() return self.shown end
  function f:SetChecked(v) self.checked = v and true or false end
  function f:GetChecked() return self.checked end
  function f:GetFrameLevel() return 1 end
  function f:GetParent() return self.parent end
  function f:SetPoint(...) self.point = { ... } end
  function f:GetPoint() local p = self.point return p[1], p[2], p[3], p[4], p[5] end
  function f:SetSize(w, h) self.width, self.height = w, h end
  function f:SetWidth(w) self.width = w end
  function f:SetHeight(h) self.height = h end
  function f:HookScript(n, fn) self.hooks = self.hooks or {} self.hooks[n] = fn end
  function f:GetWidth() return self.width end
  function f:GetHeight() return self.height end
  function f:GetCenter() return 0, 0 end
  function f:GetEffectiveScale() return 1 end
  function f:SetText(t) self.text = t end
  function f:GetText() return self.text end
  function f:SetValue(v) self.value = Unwrap(v) self.hiddenValue = issecretvalue(v) end
  function f:SetMinMaxValues(a, b) self.minmax = { Unwrap(a), Unwrap(b) } end
  function f:SetAttribute(k, v) self.attrs[k] = v end
  function f:GetAttribute(k) return self.attrs[k] end
  function f:SetScale(s) self.scale = s end
  function f:Play() self.playing = true end
  function f:Stop() self.playing = false end
  function f:IsPlaying() return self.playing end
  -- Forever's aura container: one slot, whose button the addon dresses; the game plays what it's given
  if kind == "AuraContainer" then
    function f:SetEnabled(v) self.enabled = v end
    function f:SetUnit(u) self.unit = u end
    function f:UpdateAllAuras() self.updated = (self.updated or 0) + 1 end
    function f:AddAuraSlot(key, filter, options)
      self.slot = { key = key, filter = filter, options = options }
      local button = CreateFrame("Button", nil, self)
      button.shownAnims, button.assignedAnims = {}, {}
      function button:AddAuraShownAnimation(g) table.insert(self.shownAnims, g) end
      function button:AddAuraAssignedAnimation(g) table.insert(self.assignedAnims, g) end
      function button:SetDurationText(text, opts) self.durationText = { text = text, options = opts } end
      function button:SetApplicationCount(text) self.countText = text end
      self.button = button
      options.initializeFrame(button)
    end
  end
  FRAMES = FRAMES or {} table.insert(FRAMES, f)
  if name then NAMED[name] = f f.name = name end
  -- As in the game: in a fight a secure button, and any frame holding one, can't be shown, hidden,
  -- moved or changed by an addon (the game blocks it). Recorded in BLOCKED, the tests fail on it
  if type(template) == "string" and template:find("Secure") then SECURE[#SECURE + 1] = f end
  for _, method in ipairs({ "Show", "Hide", "SetShown", "SetAttribute", "SetPoint", "ClearAllPoints", "SetParent", "SetSize" }) do
    local orig = rawget(f, method)
    if orig then
      f[method] = function(self, ...)
        if InCombatLockdown() and not ENTERING_COMBAT and Protected(self) then
          local info = debug.getinfo(2, "Sl")
          if info and info.source:sub(1, 1) == "@" then
            BLOCKED[#BLOCKED + 1] = info.source:sub(2) .. ":" .. tostring(info.currentline) .. " " .. method .. " on " .. tostring(name or "a secure frame")
          end
        end
        return orig(self, ...)
      end
    end
  end
  return f
end
-- Font objects: one per name, the last font set on it counts
FONT_OBJECTS = {}
function CreateFont(name)
  local f = { name = name }
  function f:SetFont(...) self.font = { ... } end
  function f:GetFont() return unpack(self.font) end
  FONT_OBJECTS[name] = f
  return f
end
UIParent = CreateFrame("Frame")
Minimap = CreateFrame("Frame")
ChatFrame1 = CreateFrame("Frame")
Minimap.width = 140
GameFontNormal = { GetFont = function() return "font" end }
UISpecialFrames = {}
CustomAuraContainerAuraProcessingPolicy = { None = 0 }
Enum = { NumericRuleFormatRounding = { Up = 2 }, PowerType = { Mana = 0, Rage = 1, Energy = 3 } }
C_StringUtil = { CreateNumericRuleFormatter = function()
  return { SetBreakpoints = function(self, rules) self.rules = rules end }
end }
ColorPickerFrame = { SetupColorPickerAndShow = function(self, info) COLOR_INFO = info end, GetColorRGB = function() return 0, 0, 1 end }
SOUNDKIT = { IG_MAINMENU_OPTION_CHECKBOX_ON = 1 }
PlaySound = function() end
TOOLTIP = {}
GameTooltip = { SetOwner = function() TOOLTIP = {} end, AddLine = function(_, s) table.insert(TOOLTIP, s) end, Show = function() end }
GameTooltip_Hide = function() end
SlashCmdList = {}
-- Talent reset: the trainer's options, the game's price dialog, the gold and the server's clock
GOSSIP_OPTIONS = {}
C_GossipInfo = { GetOptions = function() return GOSSIP_OPTIONS end, SelectOption = function() end }
GossipFrame = CreateFrame("Frame")
POPUPS = {}
StaticPopup_FindVisible = function(which) return POPUPS[which] end
GetMoney = function() return G.money or 0 end
GetServerTime = function() return G.server or 0 end
date = os.date
ConfirmTalentWipe = function() end
hooksecurefunc = function(a, b, c)
  local t, key, fn = _G, a, b
  if type(a) == "table" then t, key, fn = a, b, c end
  local orig = t[key]
  t[key] = function(...) local r = { orig(...) } fn(...) return unpack(r) end
end

function ShownChildren(parent)
  local t = {}
  for _, f in ipairs(FRAMES) do if f.parent == parent and f.shown then t[#t + 1] = f end end
  return t
end
function Same(a, b) return rawequal(a, b) end
-- What's drawn on screen: textures and texts with something in them, shown, on a frame shown all the
-- way up, and not see-through. skip: a frame whose drawing doesn't count (the minimap button)
DRAWN = {}
function Visible(f) while f do if not f.shown then return false end f = f.parent end return true end
function Drawn(skip)
  local out = {}
  for _, t in ipairs(DRAWN) do
    local o, under = t.owner, false
    local g = o
    while g do if rawequal(g, skip) then under = true break end g = g.parent end
    local content = rawget(t, "tex") or rawget(t, "color") or (rawget(t, "text") and t.text ~= "")
    if not under and t.shown and rawget(t, "alpha") ~= 0 and content and Visible(o) then
      local g2 = o
      while g2 and not rawget(g2, "name") do g2 = g2.parent end
      out[#out + 1] = (g2 and g2.name or "?") .. ": " .. tostring(rawget(t, "text") or rawget(t, "tex") or "colour")
    end
  end
  return out
end
function Fire(event, ...) for _, f in ipairs(FRAMES) do if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end end end
function GlobalNames() local t = {} for k in pairs(_G) do t[k] = true end return t end
'''
lua.execute(MOCKS)

COMBAT_WRAP = '''
-- PLAYER_REGEN_DISABLED is the last moment the game lets an addon change its secure buttons
ENTERING_COMBAT = false
local fire = Fire
Fire = function(event, ...)
  ENTERING_COMBAT = event == "PLAYER_REGEN_DISABLED"
  fire(event, ...)
  ENTERING_COMBAT = false
end
-- and, as in the game, while it runs there's no lockdown yet
local lockdown = InCombatLockdown
InCombatLockdown = function() return not ENTERING_COMBAT and lockdown() end
'''
lua.execute(COMBAT_WRAP)
before = set(lua.globals().GlobalNames().keys())

load = lua.eval('function(src, name) return assert(loadstring(src, "@" .. name)) end')
ns = lua.table()
toc = Path(ADDON, "DruidGod.toc").read_text(encoding="utf-8")
files = re.findall(r"^(\w+\.lua)$", toc, re.M)
for fname in files:
    load(Path(ADDON, fname).read_text(encoding="utf-8"), fname)("DruidGod", ns)

G = lua.globals()
S = G.G  # the game state
G.BuildItemYards(ns)
L = ns.L
es = LOCALE in ("esES", "esMX")
fails = []


def check(cond, msg):
    print(("OK   " if cond else "FAIL ") + msg)
    if not cond:
        fails.append(msg)


check(len(files) == 23 and all(Path(ADDON, f).exists() for f in files), f"the TOC lists its {len(files)} files and they're there")
leaked = set(G.GlobalNames().keys()) - before - {"SLASH_DRUIDGOD1", "SLASH_DRUIDGOD2"}
check(not leaked, f"no stray globals: {sorted(leaked)}")
G.SPELLS[999555] = L.FERAL_CHARGE_CAT  # the cat's charge, as the game names it in this language


def slash(arg):
    printed.clear()
    G.SlashCmdList.DRUIDGOD(arg)
    return list(printed)


def know(*ids, on=True):
    for i in ids:
        S.known[i] = on
    G.Fire("SPELLS_CHANGED")


def auras(**times):
    """auras(name=(seconds left, duration[, spell id])) puts those buffs on you"""
    S.auras = lua.table(*[n.replace("_", " ").replace("Natures", "Nature's") for n in times])
    S.auraTimes = lua.table()
    for n, (left, *rest) in times.items():
        S.auraTimes[n.replace("_", " ").replace("Natures", "Nature's")] = lua.table(S.now + left if left else 0, *rest)
    G.Fire("UNIT_AURA", "player")


def rgb(color):
    return tuple(round(c, 2) for c in list(color.values())[:3])


# ---------------------------------------------------------------- Login: a level 20 druid
S.known = lua.table()
for i in (1126, 467, 5176, 8921, 768, 5487, 16979, 16864):
    S.known[i] = True
G.Fire("ADDON_LOADED", "DruidGod")
G.Fire("PLAYER_LOGIN")
db = G.DruidGodDB
check(db.reminders.enabled and db.mana.form and db.energy.enabled and db.procs.clearcasting.enabled and db.swing.enabled
      and db.range.enabled and db.version == 2 and db.interrupt.size == 30, "settings filled in from the defaults")
check(G.SLASH_DRUIDGOD1 == "/druidgod" and G.SLASH_DRUIDGOD2 == "/druida", "/druidgod and /druida")
for size, want in ((40, 30), (50, 50)):
    old = lua.table(interrupt=lua.table(size=size), version=1)
    ns.MigrateSettings(old, False)
    check(old.interrupt.size == want and old.version == 2, f"settings from 1.0.1, interrupt at {size}: now {old.interrupt.size}")
slash("")
check(G.NAMED["DruidGodOptions"] is not None and G.NAMED["DruidGodOptions"].shown, "/druidgod opens the options")
slash("")
check(not G.NAMED["DruidGodOptions"].shown, "and closes them")

# ---------------------------------------------------------------- Mark of the Wild and Thorns
mark, thorns = ns.ReminderState("mark"), ns.ReminderState("thorns")
group = mark.group


def reminders():
    out = []
    for key in ("mark", "thorns"):
        f = ns.ReminderState(key).frame
        if f.shown:
            out.append((f.icon.tex, bool(f.icon.desat), f.text.text))
    return out


check(reminders() == [(1126, True, ""), (467, True, "")], f"neither on you: both, grey: {reminders()}")
mx, tx = mark.frame.point[4], thorns.frame.point[4]
check(mx == -25 and tx == 25 and G.Same(mark.frame.point[2], group), f"side by side, centred: {mx}, {tx}")
mclick, tclick = mark.click, thorns.click
check(mclick.shown and mclick.attrs.type1 == "spell" and mclick.attrs.spell1 == "Mark of the Wild"
      and mclick.attrs.unit1 == "player" and tclick.attrs.spell1 == "Thorns", "a click casts it, on you")
check(G.Same(mclick.parent, G.UIParent) and mclick.point[4] == -25, "the buttons sit over the icons, apart from them")
check(mark.frame.text.font[1] == "Fonts\\ARIALN.TTF" and mark.frame.text.font[2] == 17, "the time in the game's thin font")
lines = [list(t.points[1].values()) for t in mark.frame.lines.values()]
check(lines[0][0] == "BOTTOMLEFT" and lines[0][3] == -0.5 and mark.frame.lines[1].height == 0.5,
      f"a black edge one screen pixel thin: {lines[0]}")
auras(Mark_of_the_Wild=(3500, 3600), Thorns=(500, 600))
check(reminders() == [] and not group.shown and not mclick.shown, "both on: nothing")
auras(Mark_of_the_Wild=(90, 3600), Thorns=(500, 600))
check(reminders() == [(1126, False, "1:30")] and mark.frame.point[4] == 0, f"the Mark in its last 2 minutes: in colour, with its time, centred: {reminders()}")
db.reminders.warnMinutes = 1
ns.UpdateReminders()
check(reminders() == [], "warning only in the last minute: not yet")
db.reminders.warnMinutes = 2
auras(Gift_of_the_Wild=(3000, 3600), Thorns=(500, 600))
check(reminders() == [], "the Gift of the Wild counts as the Mark")
auras(Gift_of_the_Wild=(60, 3600), Thorns=(500, 600))
check(reminders() == [(21849, False, "1:00")], f"and running out, with its own icon: {reminders()}")
auras(Mark_of_the_Wild=(3500, 3600))
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 467)
check(reminders() == [(467, True, "")], "Thorns cast on someone else out of combat: still missing on you")

# In combat Forever hides your buffs
S.combat = True
G.Fire("PLAYER_REGEN_DISABLED")
S.secret = True
G.Fire("UNIT_AURA", "player")
check(reminders() == [] and not tclick.shown, "a fight starts: the reminders and their buttons go")
db.reminders.combat = True
ns.UpdateReminders()
check(reminders() == [(467, True, "")] and not tclick.shown, "with 'also in combat': Thorns shows, but nothing to click")
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 467)
check(reminders() == [] and ns.ReminderState("thorns").ends == S.now + 600,
      "Thorns cast in a fight: taken as on you, for the 10 minutes the game said last")
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", G.SECRET)
check(reminders() == [], "a hidden spell id is left alone")
S.now = S.now + 540
ns.UpdateReminders()
check(reminders() == [(467, False, "1:00")], f"and runs out again: {reminders()}")
db.reminders.combat = False
S.combat, S.secret = False, False
auras(Mark_of_the_Wild=(3000, 3600), Thorns=(600, 600))
G.Fire("PLAYER_REGEN_ENABLED")
check(reminders() == [], "out of combat the buffs are read again")
auras()
check(mclick.shown and tclick.shown, "and the buttons are back")
db.reminders.click = False
ns.UpdateReminders()
check(not mclick.shown and reminders() != [], "clicking can be turned off")
db.reminders.click = True
db.reminders.thorns = False
ns.UpdateReminders()
check(reminders() == [(1126, True, "")], "Thorns can be left out")
db.reminders.thorns = True
know(467, on=False)
check(reminders() == [(1126, True, "")], "Thorns not learned: no reminder for it")
know(467)
S.dead = True
ns.UpdateReminders()
check(reminders() == [], "dead: no reminders")
S.dead = False
S.taxi = True
ns.UpdateReminders()
check(reminders() == [], "nor on a flight")
S.taxi = False
auras(Mark_of_the_Wild=(3000, 3600), Thorns=(500, 600))

# ---------------------------------------------------------------- Food
food = ns.FoodState()
frow, fmenu, flist = food.row, food.menu, food.list
check(frow.shown and frow.text.text == L.FOOD_MISSING and frow.icon.desat, "not Well Fed: the small food reminder")
check(flist.shown and flist.point[1] == "LEFT" and G.Same(flist.point[2], G.ChatFrame1) and frow.point[1] == "TOPLEFT",
      "beside the chat until you move it, at the top of its list")
check(frow.stripe.color[1] == 1 and abs(frow.stripe.color[2] - 0.49) < 0.01, "an orange stripe: the druid's look")
S.bags = lua.table_from({0: lua.table_from([lua.table(700, 5), lua.table(701, 10), lua.table(703, 2)])})
G.Fire("BAG_UPDATE_DELAYED")


def click_row():
    for down in (True, False):
        frow.hooks.OnClick(frow, "LeftButton", down)


check(frow.attrs["type"] is None and frow.attrs["item"] is None, "two kinds of XP food: the click doesn't eat either")
click_row()


def menu_rows():
    return [(r.text.text, r.attrs["type"], r.attrs["item"]) for r in G.ShownChildren(fmenu).values()] if fmenu.shown else []


check(menu_rows() == [("Roast Raptor  x5", "item", "item:700"), ("Roasted Boar Meat  x2", "item", "item:703")],
      f"a click: your food that makes you Well Fed, not the bread: {menu_rows()}")
entry = list(G.ShownChildren(fmenu).values())[0]
for down in (True, False):
    entry.hooks.OnClick(entry, "LeftButton", down)
check(not fmenu.shown, "you pick one: the list goes")
click_row()
G.Fire("PLAYER_REGEN_DISABLED")
check(not fmenu.shown, "a fight starts: the list goes")
S.combat = True
ns.UpdateFood()
check(not frow.shown, "no food reminder in combat")
S.combat = False
G.Fire("PLAYER_REGEN_ENABLED")
check(frow.shown, "back after it")
# Only one kind of XP food: the click eats it, no list to pick it from
click_row()
check(fmenu.shown, "the list open again")
S.bags = lua.table_from({0: lua.table_from([lua.table(700, 5), lua.table(701, 10)])})
G.Fire("BAG_UPDATE_DELAYED")
check(not fmenu.shown and frow.shown and frow.text.text == L.FOOD_MISSING
      and frow.attrs["type"] == "item" and frow.attrs["item"] == "item:700",
      f"one kind left: the open list goes, and the row eats it ({frow.attrs['type']}, {frow.attrs['item']})")
click_row()
check(not fmenu.shown, "a click on it: no list")
frow.scripts.OnEnter(frow)
check(L.CLICK_EAT in list(G.TOOLTIP.values()), f"its tooltip says the click eats it: {list(G.TOOLTIP.values())}")
ns.SetUnlocked(True)
check(frow.shown and frow.attrs["type"] is None, "moving the displays: the sample row eats nothing")
ns.SetUnlocked(False)
check(frow.attrs["item"] == "item:700", "and eats again once locked")
S.bags = lua.table_from({0: lua.table_from([lua.table(700, 5), lua.table(703, 2)])})
G.Fire("BAG_UPDATE_DELAYED")
check(frow.attrs["type"] is None and frow.attrs["item"] is None, "two kinds again: back to the list")
click_row()
check(len(menu_rows()) == 2, f"which opens: {menu_rows()}")
click_row()
S.bags = lua.table()
G.Fire("BAG_UPDATE_DELAYED")
click_row()
check(menu_rows() == [(L.NO_XP_FOOD, None, None)], f"none in the bags: it says so: {menu_rows()}")
click_row()
auras(Mark_of_the_Wild=(3000, 3600), Thorns=(500, 600), Well_Fed=(800, 900))
check(not frow.shown, "Well Fed: gone")
auras(Mark_of_the_Wild=(3000, 3600), Thorns=(500, 600))
S.level = 60
ns.UpdateFood()
check(not frow.shown, "at level 60 there's no XP to gain: no food reminder")
S.level = 20
db.food.enabled = False
ns.UpdateFood()
check(not frow.shown, "it can be turned off")
db.food.enabled = True
out = slash("bufos" if es else "buffs")
print("     /druidgod buffs:", out)
check(len(out) == 4 and "Mark of the Wild" in out[0] and "Thorns" in out[0] and out[1] == L.PREFIX + L.FORM_REPORT % L.FORM_NONE
      and out[2] == L.PREFIX + L.FOOD_REPORT % (L.FOOD_OFF, L.BUFF_NONE) and "Thorns" in out[3], "/druidgod buffs says what it sees")
S.secret = True
out = slash("buffs")
check(out[-1] == L.PREFIX + L.BUFFS_HIDDEN, "and that the game hides them in combat")
S.secret = False
auras(Mark_of_the_Wild=(3000, 3600), Thorns=(500, 600), Well_Fed=(800, 900))

# ---------------------------------------------------------------- Reagents running low (Reagents.lua)
auras(Mark_of_the_Wild=(3000, 3600), Thorns=(500, 600))  # not Well Fed: the food row first


def reagent_rows():
    return [(r.text.text, r.item, bool(r.icon.desat)) for r in food.reagents.values() if r.shown] if flist.shown else []


check(db.reagents.enabled and reagent_rows() == [], "no Rebirth yet: no reagent to remind of")
S["items"][17034] = 0
know(20484)
check(reagent_rows() == [(ns.REAGENT_TEXT.NONE % "Maple Seed", 17034, True)], f"Rebirth learned, no Maple Seed: under the food row, grey ({reagent_rows()})")
seed_row = list(food.reagents.values())[0]
check(seed_row.point[3] == -24 and frow.shown and seed_row.width == frow.width == flist.width,
      "stacked under the food row, all as long as the longest")
seed_row.scripts.OnEnter(seed_row)
check(list(G.TOOLTIP.values())[-1] == ns.REAGENT_TEXT.FOR % "Rebirth", "its tooltip says what spends it")
S["items"][17034] = 1
G.Fire("BAG_UPDATE_DELAYED")
check(reagent_rows() == [(ns.REAGENT_TEXT.LOW % ("Maple Seed", 1), 17034, False)], f"one left: in colour, with the count ({reagent_rows()})")
S["items"][17034] = 5
G.Fire("BAG_UPDATE_DELAYED")
check(reagent_rows() == [], "enough of them: nothing")
know(20739)
check(reagent_rows() == [(ns.REAGENT_TEXT.NONE % "Stranglethorn Seed", 17035, True)],
      f"Rebirth rank 2 learned: its seed, not the one before ({reagent_rows()})")
G.MERCHANT = lua.table(17035)
printed.clear()
G.Fire("MERCHANT_SHOW")
check(printed == [L.PREFIX + ns.REAGENT_TEXT.VENDOR % ("Stranglethorn Seed", 0)], f"a vendor that sells it: a line in the chat ({printed})")
G.MERCHANT = lua.table()
S.combat = True
G.Fire("PLAYER_REGEN_DISABLED")
check(reagent_rows() == [] and not flist.shown, "in combat: no reminders beside the chat")
S.combat = False
G.Fire("PLAYER_REGEN_ENABLED")
check(len(reagent_rows()) == 1, "back after it")
know(1225503)
check(reagent_rows() == [], "with the legacy talent Reagent Economy: seeds are no longer needed")
know(1225503, on=False)
db.reagents.enabled = False
ns.RefreshReagents()
check(reagent_rows() == [], "it can be turned off")
db.reagents.enabled = True
know(20484, 20739, on=False)
auras(Mark_of_the_Wild=(3000, 3600), Thorns=(500, 600), Well_Fed=(800, 900))
check(not flist.shown, "nothing to remind: the list goes")

# ---------------------------------------------------------------- Gear and bags (Repair.lua)
check(db.repair.enabled and db.repair.low == 25 and db.repair.bags == 2, "gear and bags: on, under 25%, 2 free slots or fewer")
G.DURABILITY[5] = lua.table(10, 100)
G.Fire("UPDATE_INVENTORY_DURABILITY")
check(reagent_rows() == [(ns.REPAIR_TEXT.WORN % 10, None, False)] and flist.shown,
      f"a piece at 10%: beside the chat ({reagent_rows()})")
G.FREE_SLOTS = 1
G.Fire("BAG_UPDATE_DELAYED")
check([r[0] for r in reagent_rows()] == [ns.REPAIR_TEXT.WORN % 10, ns.REPAIR_TEXT.BAGS % 1], f"and one free slot left: {reagent_rows()}")
repair_row = list(food.reagents.values())[0]
check(repair_row.icon.tex == "Interface\\Icons\\Trade_BlackSmithing", "with the anvil's icon")
S.canRepair = True
printed.clear()
G.Fire("MERCHANT_SHOW")
check(printed == [L.PREFIX + ns.REPAIR_TEXT.VENDOR % 10], f"a merchant who repairs says so in the chat ({printed})")
S.canRepair = False
S.combat = True
G.Fire("PLAYER_REGEN_DISABLED")
check(reagent_rows() == [], "not in a fight")
S.combat = False
G.Fire("PLAYER_REGEN_ENABLED")
db.repair.enabled = False
ns.RefreshRepair()
check(reagent_rows() == [], "it can be turned off")
db.repair.enabled = True
G.DURABILITY[5] = None
G.FREE_SLOTS = 20
G.Fire("BAG_UPDATE_DELAYED")
check(not flist.shown, "mended and emptied: the list goes")

# ---------------------------------------------------------------- Your group without your Mark (GroupBuffs.lua)
grp = ns.ReminderState("group")
check(db.groupBuffs.enabled and not grp.frame.shown, "alone: nothing")
S.group = True
S.party = lua.table_from({"party1": lua.table("Mark of the Wild"), "party2": lua.table("Thorns"), "party3": lua.table()})
G.Fire("GROUP_ROSTER_UPDATE")
check(grp.frame.shown and grp.frame.text.text == "2" and grp.frame.icon.tex == 1126 and not grp.frame.icon.desat,
      f"two in your group without your Mark: its icon and how many ({grp.frame.text.text})")
check(grp.click.shown and grp.click.attrs.spell1 == "Mark of the Wild" and grp.click.attrs.unit1 == "party2",
      f"a click casts it on the first of them ({grp.click.attrs.unit1})")
check(mclick.attrs.unit1 == "player", "your own Mark's click is still on you")
S.far = lua.table_from({"party2": True})
G.Fire("UNIT_AURA", "party2")
check(grp.click.attrs.unit1 == "party3", "the first one out of range: on the next")
S.far = None
S.party.party2 = lua.table("Gift of the Wild")
G.Fire("UNIT_AURA", "party2")
check(grp.frame.text.text == "1" and grp.click.attrs.unit1 == "party3", "the Gift of the Wild counts: one left")
grp.click.scripts.OnEnter(grp.click)
check(list(G.TOOLTIP.values())[-1] == ns.GROUP_BUFF_TEXT.CLICK % "party3", "its tooltip says whom the click is for")
S.combat = True
G.Fire("PLAYER_REGEN_DISABLED")
check(not grp.frame.shown and not grp.click.shown, "not in a fight")
S.combat = False
G.Fire("PLAYER_REGEN_ENABLED")
check(grp.frame.shown, "back after it")
db.groupBuffs.enabled = False
ns.RefreshGroupBuffs()
check(not grp.frame.shown, "it can be turned off")
db.groupBuffs.enabled = True
S.party = lua.table()
S.group = False
G.Fire("GROUP_ROSTER_UPDATE")
check(not grp.frame.shown, "the group gone: gone")

# ---------------------------------------------------------------- Herbalism or Mining: their tracking
gath = ns.ReminderState("gather")
check(db.gather.enabled, "the gathering tracking reminder is on by default")
G.Fire("MINIMAP_UPDATE_TRACKING")
check(not gath.frame.shown, "no gathering profession: no reminder")


def tracking(*rows):
    S.tracking = lua.table(*[lua.table(name=n, spellID=i, active=a, type="spell") for n, i, a in rows])
    G.Fire("MINIMAP_UPDATE_TRACKING")


tracking(("Find Herbs", 2383, False))
know(2383)
check(gath.frame.shown and gath.frame.icon.tex == 2383 and gath.frame.icon.desat and gath.frame.point[4] == 0,
      "a herbalist without Find Herbs on: its icon in the row, grey, centred")
check(gath.click.shown and gath.click.attrs.spell1 == "Find Herbs", "a click turns it on")
check(gath.frame.lines[1].height == 0.5, "with the same thin black edge")
tracking(("Find Herbs", 2383, True))
check(not gath.frame.shown and db.gather.last == "herbs", "Find Herbs on: gone, and it remembers it was herbs")
know(2580)
tracking(("Find Herbs", 2383, False), ("Find Minerals", 2580, True))
check(not gath.frame.shown and db.gather.last == "minerals", "herbalist and miner: Find Minerals on counts too")
tracking(("Find Herbs", 2383, False), ("Find Minerals", 2580, False))
check(gath.frame.shown and gath.frame.icon.tex == 2580 and gath.click.attrs.spell1 == "Find Minerals",
      "both off: the one you had on last, Find Minerals")
auras(Thorns=(500, 600), Well_Fed=(800, 900))
check(reminders() == [(1126, True, "")] and gath.frame.point[4] == 25, "beside the Mark when that's missing too, the row centred")
auras(Mark_of_the_Wild=(3000, 3600), Thorns=(500, 600), Well_Fed=(800, 900))
S.instance = True
G.Fire("PLAYER_ENTERING_WORLD")
check(not gath.frame.shown, "in a dungeon, raid or battleground: no reminder")
S.instance = False
S.taxi = True
ns.UpdateReminders()
check(not gath.frame.shown, "nor on a flight")
S.taxi = False
S.combat = True
G.Fire("PLAYER_REGEN_DISABLED")
check(not gath.frame.shown, "nor in a fight")
S.combat = False
G.Fire("PLAYER_REGEN_ENABLED")
check(gath.frame.shown, "back after it")
S.tracking[1].active = G.SECRET
G.Fire("MINIMAP_UPDATE_TRACKING")
check(not gath.frame.shown, "the game hides the tracking list: no guessing")
tracking(("Find Herbs", 2383, False), ("Find Minerals", 2580, False))
out = slash("recoleccion" if es else "gather")
check(not db.gather.enabled and not gath.frame.shown and out == [L.PREFIX + L.GATHER_OFF], "/druidgod gather turns it off")
slash("gather")
check(db.gather.enabled and gath.frame.shown, "and on again")
know(2383, 2580, on=False)
tracking()
check(not gath.frame.shown, "no gathering profession left: gone")

# ---------------------------------------------------------------- The shield bar: potions and others' shields
shb = ns.ShieldState().bar
shs = next(f for f in G.FRAMES.values() if f.kind == "StatusBar" and G.Same(f.parent, shb))
S.absorb = 0
ns.UpdateShield()
check(not shb.shown, "no shield: no bar")
S.absorb = 900
auras(Mark_of_the_Wild=(3000, 3600), Thorns=(500, 600), Well_Fed=(800, 900), Fire_Protection=(120, 120, 17543))
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 17543)
G.RunTimers()
check(shb.shown and list(shs.minmax.values()) == [0, 900] and shs.value == 900 and shb.text.text == "900"
      and shb.time.text == "2:00", f"a Fire Protection Potion: a full bar and its two minutes ({shb.text.text}, {shb.time.text})")
check(rgb(shs.barColor) == (1, 0.42, 0.1) and shb.icon.tex == 17543, "in fire's colour, with its icon")
S.absorb = 400
S.now = S.now + 30
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
check(shs.value == 400 and shb.time.text == "90", f"hits taken: 400 left, 90 s ({shb.time.text})")
S.absorb = 0
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
check(not shb.shown, "used up: the bar goes")
S.absorb = 300
auras(Mark_of_the_Wild=(3000, 3600), Thorns=(500, 600), Well_Fed=(800, 900), Power_Word_Shield=(30, 30, 10901))
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
check(shb.shown and shb.time.text == "30" and rgb(shs.barColor) == (1, 0.92, 0.6),
      "a priest's Power Word: Shield, out of combat: it shows too, in its own colour")
S.absorb = 0
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
auras(Mark_of_the_Wild=(3000, 3600), Thorns=(500, 600), Well_Fed=(800, 900))
S.combat, S.secret = True, True
G.Fire("PLAYER_REGEN_DISABLED")
S.absorb = G.Hidden(500)
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 17544)
G.RunTimers()
check(shb.shown and shs.hiddenValue and shb.text.hiddenText and shb.text.text == "500" and rgb(shs.barColor) == (0.45, 0.75, 1),
      "in combat, hidden: a Frost Protection Potion still shows, the game filling the bar in")
S.now = S.now + 121
ns.UpdateShield()
check(not shb.shown, "after its two minutes it goes")
S.combat, S.secret = False, False
G.Fire("PLAYER_REGEN_ENABLED")
S.absorb = 0
db.shield.potions = False
S.absorb = 700
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 17543)
G.RunTimers()
auras(Mark_of_the_Wild=(3000, 3600), Thorns=(500, 600), Well_Fed=(800, 900), Fire_Protection=(120, 120, 17543))
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
check(not shb.shown, "potions left out: nothing")
db.shield.potions = True
S.absorb = 0
auras(Mark_of_the_Wild=(3000, 3600), Thorns=(500, 600), Well_Fed=(800, 900))
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
db.shield.width, db.shield.height = 250, 20
ns.RefreshAll()
sedge = [list(pt.values()) for pt in shb.edge.points.values()]
check(shb.width == 250 and shb.height == 20 and sedge == [["TOPLEFT", -0.5, 0.5], ["BOTTOMRIGHT", 0.5, -0.5]]
      and shb.tag.width == 20, f"its size is yours, with a black edge one screen pixel thin and the icon's tag: {sedge}")
db.shield.width, db.shield.height = 160, 14
ns.RefreshAll()
keys = [sh.key for sh in ns.SHIELDS.values()]
check(all(k in keys for k in ("barrier", "manaShield", "fireWard", "frostWard", "shadowWard", "sacrifice", "powerWord",
                              "fire", "frost", "nature", "shadow", "arcane", "holy")) and all(db.shield.colors[k] for k in keys),
      "it knows every class's shield and the potions, each with its colour")
S.absorb = 250
auras(Mark_of_the_Wild=(3000, 3600), Thorns=(500, 600), Well_Fed=(800, 900), Shadow_Ward=(20, 30, 6229))
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
check(shb.shown and rgb(shs.barColor) == (0.62, 0.4, 1), "a warlock's Shadow Ward, should one ever be on you: in its colour")
S.absorb = 0
auras(Mark_of_the_Wild=(3000, 3600), Thorns=(500, 600), Well_Fed=(800, 900))
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")

# ---------------------------------------------------------------- Mana as a bear or a cat
ms = ns.ManaState()
mholder, formbar, rule = ms.holder, ms.form, ms.rule
ns.UpdateMana()
check(not mholder.shown and not formbar.shown, "caster form, full mana, out of combat: nothing")


def shift(kind):
    """Into bear, cat or caster form"""
    forms = {"bear": (1, 1, 5487, 132276), "cat": (3, 2, 768, 132115), "caster": (0, 0, None, None)}
    power, index, spell, icon = forms[kind]
    S.powerType, S.form = power, index
    S.forms = lua.table_from([lua.table(132276, index == 1, True, 5487), lua.table(132115, index == 2, True, 768)])
    G.Fire("UPDATE_SHAPESHIFT_FORM")
    G.Fire("UNIT_DISPLAYPOWER", "player")


S.power[0] = 700
G.Fire("UNIT_POWER_UPDATE", "player", "MANA")
shift("bear")
check(mholder.shown and formbar.shown and formbar.value == 700 and list(formbar.minmax.values()) == [0, 1000]
      and formbar.text.text == "700", f"a bear: your mana on a bar ({formbar.value}, {formbar.text.text})")
mark_pt = list(formbar.mark.points[1].values())
check(formbar.mark.shown and mark_pt[0] == "CENTER" and mark_pt[2] == "LEFT" and abs(mark_pt[3] - 88) < 1e-9,
      f"a mark where it covers the Bear Form again (550 of 1000: 55% along): {mark_pt}")
check(formbar.low.alpha == 0 and formbar.mark.width == 1 and formbar.mark.height == 10, "enough mana: the mark stays white, two screen pixels wide")
check(rgb(formbar.barColor) == (0.25, 0.55, 1), "in mana blue")
S.power[0] = 400
G.Fire("UNIT_POWER_UPDATE", "player", "MANA")
check(formbar.value == 400 and formbar.low.alpha == 1, "under the cost: the mark goes red")
check(not rule.shown, "out of combat the five-second rule stays away")
S.secretMana = True
S.combat = True
G.Fire("PLAYER_REGEN_DISABLED")
G.Fire("UNIT_POWER_UPDATE", "player", "MANA")
check(formbar.shown and formbar.hiddenValue and formbar.value == 400 and formbar.text.hiddenText and formbar.text.text == "400",
      "in a fight Forever may hide your mana: the game fills the bar and its number in itself")
check(formbar.low.hiddenAlpha and formbar.low.alpha == 1, "and says through the transparency whether it's under the cost")
S.power[0] = 600
ns.UpdateMana()
check(formbar.low.hiddenAlpha and formbar.low.alpha == 0, "over it: white")
G.SECRET_COSTS = True
shift("cat")
check(formbar.shown and abs(list(formbar.mark.points[1].values())[3] - 88) < 1e-9,
      "a cat, the cost hidden too: the one the game said before")
G.SECRET_COSTS = False
S.secretMana = False
S.combat = False
G.Fire("PLAYER_REGEN_ENABLED")
MANA_COSTS = G.MANA_COSTS
MANA_COSTS[768] = 385  # Natural Shapeshifter: 30% less
G.Fire("SPELLS_CHANGED")
check(abs(list(formbar.mark.points[1].values())[3] - 61.6) < 1e-9, "a talent makes the cat cheaper: the mark moves")
MANA_COSTS[768] = 550
G.Fire("SPELLS_CHANGED")
db.mana.formCost = False
ns.UpdateMana()
check(not formbar.mark.shown and not formbar.low.shown, "the mark can go")
db.mana.formCost = True
db.mana.formText = False
ns.UpdateMana()
check(formbar.text.text == "", "and the number")
db.mana.formText = True
shift("caster")
check(not formbar.shown, "back in caster form: the game shows your mana itself")

# The five-second rule
db.mana.onlyCombat = False
# Mana back up while the game hid it: no gain seen, so no tick yet
S.secretMana = True
S.power[0] = 900
G.Fire("UNIT_POWER_UPDATE", "player", "MANA")
S.secretMana = False
G.Fire("UNIT_POWER_UPDATE", "player", "MANA")
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 5176)
check(rule.shown and rgb(rule.barColor) == (0.45, 0.5, 0.62) and rule.value == 1 and rule.text.text == "5.0",
      f"a Wrath: grey, five seconds to wait ({rule.text.text})")
check(rule.label.text == "MP5" and rule.tag.shown and G.Same(rule.point[2], mholder), "MP5 beside it, at the top while no form bar")
S.now = S.now + 2
ns.UpdateMana()
check(abs(rule.value - 0.6) < 1e-9 and rule.text.text == "3.0", "two seconds on: three to go")
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 6807)
check(rule.text.text == "3.0", "Maul costs rage, not mana: it doesn't start them again")
shift("bear")
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 5487)
check(rule.text.text == "5.0" and G.Same(rule.point[2], formbar) and rule.point[5] == -3,
      "taking Bear Form costs mana: the five start again, and the rule's bar goes under your mana")
S.now = S.now + 5
ns.UpdateMana()
check(rgb(rule.barColor) == (0.38, 0.56, 0.7) and rule.text.text == "", "after them: blue, your mana comes back")
S.power[0] = 915
G.Fire("UNIT_POWER_UPDATE", "player", "MANA")
check(rule.value == 0 and rule.text.text == "+15", f"a tick: what it gave ({rule.text.text})")
S.now = S.now + 1
ns.UpdateMana()
check(abs(rule.value - 0.5) < 1e-9, "filling up to the next one")
S.power[0] = 1000
G.Fire("UNIT_POWER_UPDATE", "player", "MANA")
check(not rule.shown and formbar.shown, "full mana: the rule's bar goes, your mana as a bear stays")
db.mana.onlyCombat = True
db.mana.width, db.mana.height = 220, 12
ns.RefreshAll()
check(formbar.width == 220 and rule.width == 220 and rule.height == 12 and mholder.height == 27,
      f"width and height for both: {formbar.width}x{rule.height}")
edge = [list(pt.values()) for pt in formbar.edge.points.values()]
check(edge == [["TOPLEFT", -0.5, 0.5], ["BOTTOMRIGHT", 0.5, -0.5]], f"a black edge one screen pixel thin: {edge}")
db.mana.width, db.mana.height = 160, 10
ns.RefreshAll()
db.mana.form = False
ns.UpdateMana()
check(not mholder.shown, "the bear's mana bar can be turned off")
db.mana.form = True
shift("caster")

# ---------------------------------------------------------------- The energy tick, as a cat
en = ns.EnergyState().bar
ns.UpdateEnergy()
check(not en.shown, "not a cat: no energy tick")
shift("cat")
S.power[3] = 40
G.Fire("UNIT_POWER_UPDATE", "player", "ENERGY")
check(not en.shown, "a cat, but no tick seen yet: nothing")
S.now = S.now + 0.7
S.power[3] = 60
G.Fire("UNIT_POWER_UPDATE", "player", "ENERGY")
check(en.shown and en.value == 0 and en.text.text == "2.0", f"a tick: the bar starts again ({en.text.text})")
S.now = S.now + 0.5
ns.UpdateEnergy()
check(abs(en.value - 0.25) < 1e-9 and en.text.text == "1.5", f"half a second on: a quarter ({en.text.text})")
spark = list(en.spark.points[1].values())
check(spark[0] == "CENTER" and spark[2] == "LEFT" and abs(spark[3] - 40) < 1e-9, f"a bright line at the end of the fill: {spark}")
S.power[3] = 100
S.now = S.now + 0.3  # Tiger's Fury: off the beat
G.Fire("UNIT_POWER_UPDATE", "player", "ENERGY")
check(not en.shown, "full energy: hidden")
db.energy.hideFull = False
ns.UpdateEnergy()
check(en.shown and abs(en.value - 0.4) < 1e-9, f"a jump off the beat doesn't move it ({en.value})")
db.energy.hideFull = True
S.power[3] = 30
G.Fire("UNIT_POWER_UPDATE", "player", "ENERGY")
S.now = S.now + 1.2  # on the beat
S.power[3] = 50
G.Fire("UNIT_POWER_UPDATE", "player", "ENERGY")
check(en.value == 0, "the next tick, on the beat")
S.secretEnergy = True
S.now = S.now + 3
G.Fire("UNIT_POWER_UPDATE", "player", "ENERGY")
check(en.shown and abs(en.value - 0.5) < 1e-9, "energy hidden in a fight: the beat goes on from the last tick seen")
S.secretEnergy = False
G.Fire("UNIT_POWER_UPDATE", "player", "ENERGY")
out = slash("energia" if es else "energylog")
S.now = S.now + 1
S.power[3] = 70
G.Fire("UNIT_POWER_UPDATE", "player", "ENERGY")
check(out == [L.PREFIX + L.ENERGY_LOG_ON] and printed and "+20" in printed[-1], f"/druidgod energylog: each gain in the chat ({printed})")
slash("energylog")
db.energy.onlyCombat = True
ns.UpdateEnergy()
check(not en.shown, "only in combat, if you like")
db.energy.onlyCombat = False
shift("bear")
check(not en.shown, "a bear has no energy: gone")
shift("caster")

# ---------------------------------------------------------------- Swing timer
sw = ns.SwingState()
sholder, sbar = sw.holder, sw.bar
check(G.CVARS.showSwingTimer == "0" and db.swing.restoreBlizzard, "the game's swing timer off at login: this one does the job")
check(G.SWING_CHECKS[0], "the game asked to report your reach")
ns.UpdateSwing()
check(not sholder.shown, "no swing yet: no bar")
G.Fire("PLAYER_SWING", 2.5, 0)
check(sholder.shown and sbar.time.text == "2.5" and sbar.tag.tex == "staff", "a swing: the bar, with your staff's icon")
S.now = S.now + 1
ns.UpdateSwing()
check(sbar.time.text == "1.5" and abs(sbar.fill.width - 72) < 1e-9, f"filling as the next one comes ({sbar.fill.width})")
shift("bear")
check(sbar.tag.tex == 132276, "as a bear: the bear's icon")
G.Fire("PLAYER_SWING", 2.0, 2)
check(sbar.time.text == "1.5", "a ranged swing isn't a druid's")
G.Fire("PLAYER_SWING", G.SECRET, 0)
check(sbar.time.text == "1.5", "a hidden one is left alone")
G.Fire("PLAYER_SWING_RANGE_UPDATE", 0, False, True)
ns.UpdateSwing()
check(sholder.alpha == 0.55, "out of reach: dimmed and grey")
G.Fire("PLAYER_SWING_RANGE_UPDATE", 0, True, True)
ns.UpdateSwing()
check(sholder.alpha == 1, "in reach again")
S.now = S.now + 4
ns.UpdateSwing()
check(not sholder.shown, "you stopped: it goes a moment later")
shift("caster")
db.swing.onlyForms = True
G.Fire("PLAYER_SWING", 2.5, 0)
check(not sholder.shown, "only as a bear or a cat, if you like")
db.swing.onlyForms = False
ns.UpdateSwing()
check(sholder.shown, "or with your staff too")
db.swing.width, db.swing.height, db.swing.icon = 240, 20, False
ns.StyleSwing()
check(sholder.width == 240 and not sbar.tag.shown, "its size is yours, and the icon can go")
db.swing.width, db.swing.height, db.swing.icon = 180, 14, True
ns.StyleSwing()
S.combat = True
db.swing.hideBlizzard = False
ns.SwingBlizzard()
check(G.CVARS.showSwingTimer == "0", "in a fight the game's setting waits")
S.combat = False
G.Fire("PLAYER_REGEN_ENABLED")
check(G.CVARS.showSwingTimer == "1" and not db.swing.restoreBlizzard, "and then the game's is back, as it was")
db.swing.hideBlizzard = True
ns.SwingBlizzard()
S.now = S.now + 10
ns.UpdateSwing()
out = slash("golpes" if es else "swing")
check(sholder.shown, "/druidgod swing: the bar, swinging")
S.now = S.now + 7
G.RunTimers()
check(not sholder.shown, "and gone a few seconds later")

# ---------------------------------------------------------------- Range
rng = G.NAMED["DruidGodRange"]
S.target = lua.table(hostile=True)
yd = L.YARDS
db.range.display = "bracket"


def range_at(dist):
    S.dist = dist
    ns.UpdateRange()
    return f"{rng.text.text} {rng.unit.text}" if rng.shown else None


def colour():
    return tuple(round(c, 2) for c in rng.text.color.values())[:3]


check(range_at(3) == f"0-5 {yd}" and colour() == (1, 0.2, 0.2), f"caster, 3 yd: on you, red ({rng.text.text})")
check(range_at(18) == f"15-20 {yd}" and colour() == (0.3, 1, 0.3) and not rng.glow.shown, f"18 yd: in Wrath's reach, green ({rng.text.text})")
check(range_at(27) == f"25-28 {yd}" and colour() == (0.45, 0.8, 1) and rng.glow.shown, f"27 yd: its last 5 yards, glowing ({rng.text.text})")
check(range_at(33) == f"30-35 {yd}" and colour() == (0.6, 0.6, 0.6), f"33 yd: out of reach, grey ({rng.text.text})")
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 8921)
check(db.range.lastSpell == "moonfire", "the range follows the last of your spells you cast")
shift("bear")
check(range_at(3) == f"0-5 {yd}" and colour() == (0.3, 1, 0.3), f"a bear, 3 yd: in reach, green ({rng.text.text})")
check(range_at(6) == f"5-8 {yd}" and colour() == (1, 0.82, 0), f"6 yd: too close to charge, yellow ({rng.text.text})")
check(range_at(12) == f"10-15 {yd}" and colour() == (1, 0.55, 0.1), f"12 yd: Feral Charge reaches, orange ({rng.text.text})")
check(range_at(30) == f"28-30 {yd}" and colour() == (1, 0.82, 0), f"30 yd: beyond the charge, yellow ({rng.text.text})")
G.SWING_RANGE[0] = True
check(range_at(6) == f"0-5 {yd}" and colour() == (0.3, 1, 0.3), "the game's own swing reach wins over the 5 yard check")
G.SWING_RANGE[0] = None
know(16979, on=False)
check(range_at(12) is not None and colour() == (1, 0.82, 0), "no Feral Charge learned: just close in")
know(16979)
shift("cat")
check(range_at(12) is not None and colour() == (1, 0.82, 0), "a cat without the talent's charge: close in")
know(999555)
check(range_at(12) is not None and colour() == (1, 0.55, 0.1), "with it, the cat's charge")
db.range.showState = True
range_at(12)
check(rng.state.text == L.RANGE.charge, f"its state under it: {rng.state.text}")
db.range.showState = False
shift("caster")
S.secretRange = True
check(range_at(20) is None, "the game hides the range: nothing shown")
S.secretRange = False
db.range.display = "number"
check(range_at(18) is not None and rng.text.text.isdigit(), f"one number: {rng.text.text}")
out = slash("rango" if es else "range")
check(len(out) == 2 and "Moonfire" in out[0], f"/druidgod range: {out}")
shift("bear")
out = slash("range")
check(len(out) == 3 and "Feral Charge (Bear)" in out[1], f"as a bear it says what Feral Charge says too: {out[1]}")
shift("caster")
slash("meters")
check(db.range.units == "meters" and range_at(18) is not None and rng.unit.text == L.METERS, "metres")
slash("yards")

# Aggro
thr = G.NAMED["DruidGodThreat"]
S.threat = lua.table(False, 1, 95, 95)
ns.UpdateThreat()
check(not thr.shown, "solo: nothing to say")
S.group = True
ns.UpdateThreat()
check(thr.shown and thr.text.text == L.THREAT % 95, f"in a group at 95%: {thr.text.text}")
S.threat = lua.table(True, 3, 100, 130)
ns.UpdateThreat()
check(thr.shown and thr.text.text == L.THREAT_PULLED, "you pulled it")
shift("bear")
ns.UpdateThreat()
check(not thr.shown, "as a bear the aggro is yours to keep: no warning")
shift("caster")
S.threat = lua.table(G.SECRET, G.SECRET, G.SECRET, G.SECRET)
ns.UpdateThreat()
check(not thr.shown, "hidden threat: nothing")
S.threat = None
S.group = False
S.target = None

# ---------------------------------------------------------------- Your fighting form
fm = ns.ReminderState("form")
check(db.form.enabled and db.form.choice == "auto" and not db.form.lastForm, "the form reminder is on, following your last fight")
S.combat = True
G.Fire("PLAYER_REGEN_DISABLED")
S.now = S.now + 5
ns.UpdateReminders()
check(not fm.frame.shown, "no fight seen yet: no form to remind of")
shift("cat")
ns.TrackShape(20)
shift("caster")
ns.TrackShape(3)
S.combat = False
G.Fire("PLAYER_REGEN_ENABLED")
check(db.form.lastForm == "cat", f"a fight spent mostly as a cat: the cat is your fighting form ({db.form.lastForm})")
S.combat = True
G.Fire("PLAYER_REGEN_DISABLED")
ns.UpdateReminders()
check(not fm.frame.shown, "the next fight in caster form: not straight away (a quick heal isn't it)")
S.now = S.now + 3
ns.UpdateReminders()
check(fm.frame.shown and fm.frame.icon.tex == 768 and fm.frame.icon.desat and not fm.click.shown,
      "two seconds on: Cat Form, grey, nothing to click in the fight")
shift("cat")
ns.UpdateReminders()
check(not fm.frame.shown, "a cat again: gone")
ns.TrackShape(10)
S.combat = False
G.Fire("PLAYER_REGEN_ENABLED")
shift("caster")
ns.UpdateReminders()
check(not fm.frame.shown, "out of a fight, nothing targeted: nothing")
S.target = lua.table(hostile=True)
G.Fire("PLAYER_TARGET_CHANGED")
check(fm.frame.shown and fm.click.shown and fm.click.attrs.spell1 == "Cat Form", "an enemy targeted before the pull: a click takes Cat Form")
S.mounted = True
ns.UpdateReminders()
check(not fm.frame.shown, "not while mounted")
S.mounted = False
db.form.choice = "bear"
ns.UpdateReminders()
check(fm.frame.icon.tex == 5487 and fm.click.attrs.spell1 == "Bear Form", "Bear Form picked: that one (no Dire Bear Form yet)")
db.form.choice = "moonkin"
ns.UpdateReminders()
check(not fm.frame.shown, "Moonkin Form picked but not learned: nothing")
db.form.choice = "auto"
S.combat = True
G.Fire("PLAYER_REGEN_DISABLED")
ns.TrackShape(30)
S.combat = False
G.Fire("PLAYER_REGEN_ENABLED")
check(db.form.lastForm is None and not fm.frame.shown, "a fight healing in caster form: no fighting form, no reminder")
db.form.lastForm = "cat"
db.form.enabled = False
ns.UpdateReminders()
check(not fm.frame.shown, "it can be turned off")
db.form.enabled = True
db.form.lastForm = None
S.target = None
G.Fire("PLAYER_TARGET_CHANGED")

# ---------------------------------------------------------------- Ready again: the pulse
ps = ns.PulseState()
pplace, part, poller = ps.place, ps.art, ps.poller


def cooldown(spell, **kw):
    G.COOLDOWNS[spell] = lua.table(**kw)


def poll():
    poller.scripts.OnUpdate(poller, 0.2)


watch = {w.key: w for w in ps.watch.values()}
check(watch["rebirth"].spell is None and watch["innervate"].spell is None, "Rebirth and Innervate not learned: not watched")
know(29166, 22812, 5211)
check(watch["innervate"].spell == 29166 and watch["barkskin"].spell == 22812, "learned: watched")
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 29166)
cooldown(29166, isActive=True, duration=360, startTime=S.now, isOnGCD=False)
G.Fire("SPELL_UPDATE_COOLDOWN")
check(poller.shown and not pplace.shown, "Innervate cast: its cooldown is watched")
S.now = S.now + 360
cooldown(29166, isActive=False, duration=0, startTime=0, isOnGCD=False)
poll()
check(pplace.shown and part.icon.tex == 29166, "ready again: its icon big in the middle")
pplace.scripts.OnUpdate(pplace, 0)
S.now = S.now + 2
pplace.scripts.OnUpdate(pplace, 0)
check(not pplace.shown, "and gone in under a second")
# Another spell's global cooldown on Barkskin is not Barkskin coming back
cooldown(22812, isActive=True, duration=1.5, startTime=S.now, isOnGCD=True)
G.Fire("SPELL_UPDATE_COOLDOWN")
S.now = S.now + 1.5
cooldown(22812, isActive=False, duration=0, startTime=0, isOnGCD=False)
poll()
check(not pplace.shown, "a global cooldown ending: no pulse")
# In combat the times are hidden, but not whether it's cooling down
S.combat = True
cooldown(22812, isActive=True, duration=G.SECRET, startTime=G.SECRET, isOnGCD=G.SECRET, secretZero=True)
G.Fire("SPELL_UPDATE_COOLDOWN")
for _ in range(40):
    S.now = S.now + 1.5
    poll()
cooldown(22812, isActive=False, duration=G.SECRET, startTime=G.SECRET, isOnGCD=G.SECRET, secretZero=True)
poll()
check(pplace.shown and part.icon.tex == 22812, "Barkskin back after a minute in a fight, its time hidden: the pulse")
S.now = S.now + 2
pplace.scripts.OnUpdate(pplace, 0)
# Only Barkskin to go by for now: what the game says of the global cooldown itself (61304)
know(29166, 5211, on=False)
# In combat, instant spells one after another: the global cooldown never stops, and the game
# won't say whose cooldown it is (its timer may even count the global one)
def gcd(active):
    G.COOLDOWNS[61304] = lua.table(isActive=active, duration=G.SECRET, startTime=G.SECRET)


def hidden_gcd(**kw):
    cooldown(22812, isActive=True, duration=G.SECRET, startTime=G.SECRET, isOnGCD=G.SECRET, **kw)


for _ in range(5):
    gcd(True)
    hidden_gcd()
    G.Fire("SPELL_UPDATE_COOLDOWN")
    for _ in range(7):
        S.now = S.now + 0.2
        poll()
gcd(False)
cooldown(22812, isActive=False, duration=G.SECRET, startTime=G.SECRET, isOnGCD=G.SECRET)
poll()
check(not pplace.shown, "in combat, five global cooldowns in a row: no pulse")
# Barkskin cast in a fight, unseen: once the global cooldown is over it still cools down, so it's its own
for kw in ({}, {"secretZero": True}):
    G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", G.SECRET)
    gcd(True)
    hidden_gcd(**kw)
    G.Fire("SPELL_UPDATE_COOLDOWN")
    S.now = S.now + 1.5
    gcd(False)
    poll()
    for i in range(40):
        gcd(i % 2 == 0)
        S.now = S.now + 1.5
        poll()
    cooldown(22812, isActive=False, duration=G.SECRET, startTime=G.SECRET, isOnGCD=G.SECRET, **kw)
    gcd(True)
    poll()
    check(pplace.shown and part.icon.tex == 22812,
          "in combat, Barkskin back after a minute, even under other global cooldowns: the pulse"
          + (" (its timer hidden too)" if kw else ""))
    S.now = S.now + 2
    pplace.scripts.OnUpdate(pplace, 0)
G.COOLDOWNS[61304] = None
# A mob silences you: every spell shows cooling down for 4 s, and none of them was
S.LOC = 1
for _ in range(20):
    hidden_gcd()
    S.now = S.now + 0.2
    poll()
S.LOC = 0
cooldown(22812, isActive=False, duration=G.SECRET, startTime=G.SECRET, isOnGCD=G.SECRET)
poll()
check(not pplace.shown, "a silence ending: no pulse")
S.LOC = 1
cooldown(22812, isActive=True, duration=4, startTime=S.now, isOnGCD=False)
G.Fire("SPELL_UPDATE_COOLDOWN")
for _ in range(20):
    S.now = S.now + 0.2
    poll()
S.LOC = 0  # the game says it's over a moment before the spells
S.now = S.now + 0.2
poll()
cooldown(22812, isActive=False, duration=0, startTime=0, isOnGCD=False)
S.now = S.now + 0.1
poll()
check(not pplace.shown, "a silence ending, its time showing: no pulse")
# Barkskin already cooling down when the silence comes: it still pulses when it's back
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 22812)
cooldown(22812, isActive=True, duration=60, startTime=S.now, isOnGCD=False)
G.Fire("SPELL_UPDATE_COOLDOWN")
S.LOC = 1
S.now = S.now + 4
poll()
S.LOC = 0
S.now = S.now + 56
cooldown(22812, isActive=False, duration=0, startTime=0, isOnGCD=False)
poll()
check(pplace.shown and part.icon.tex == 22812, "cooling down before a silence: its pulse still comes")
S.now = S.now + 2
pplace.scripts.OnUpdate(pplace, 0)
# Silenced in its last seconds: it comes back while the silence still holds every spell
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 22812)
cooldown(22812, isActive=True, duration=60, startTime=S.now, isOnGCD=False)
G.Fire("SPELL_UPDATE_COOLDOWN")
S.now = S.now + 57
poll()
S.LOC = 1
for _ in range(15):
    S.now = S.now + 0.2
    poll()
cooldown(22812, isActive=False, duration=0, startTime=0, isOnGCD=False)
S.now = S.now + 0.2
poll()
S.LOC = 0
check(pplace.shown and part.icon.tex == 22812, "back while still silenced: its pulse comes")
S.now = S.now + 2
pplace.scripts.OnUpdate(pplace, 0)
# Innervate, Barkskin and Bash known, and Wrath, which has no cooldown of its own: the global
# cooldown shows all of them cooling down, and the game may not say a thing about it (no 61304)
know(29166, 5211)
G.COOLDOWNS[61304] = None
SHARED = (29166, 22812, 5211, 5176)


def all_cooling(active, only=None):
    for i in only or SHARED:
        G.COOLDOWNS[i] = lua.table(isActive=active, duration=G.SECRET, startTime=G.SECRET, isOnGCD=G.SECRET)


def four_gcds():
    for _ in range(4):
        all_cooling(True)
        G.Fire("SPELL_UPDATE_COOLDOWN")
        for _ in range(7):
            S.now = S.now + 0.2
            poll()
    all_cooling(False)
    G.Fire("SPELL_UPDATE_COOLDOWN")


four_gcds()
check(not pplace.shown, "in combat, four global cooldowns in a row, the game saying nothing of them: no pulse")
# The global one never running, as the game says: still all of them at once, so not theirs
G.COOLDOWNS[61304] = lua.table(isActive=False, duration=0, startTime=0)
four_gcds()
check(not pplace.shown, "the game says the global cooldown isn't running, and all of them cool down together: no pulse")
G.COOLDOWNS[61304] = None
# Barkskin cast in the fight, unseen: once the others are ready it still cools down
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", G.SECRET)
all_cooling(True)
G.Fire("SPELL_UPDATE_COOLDOWN")
S.now = S.now + 1.5
all_cooling(False, (29166, 5211, 5176))
poll()
check(watch["barkskin"].own and not pplace.shown, "Barkskin cooling down with the others ready: its own")
for _ in range(10):
    S.now = S.now + 1
    poll()
all_cooling(False, (22812,))
poll()
check(pplace.shown and part.icon.tex == 22812, "Barkskin back: its pulse")
S.now = S.now + 2
pplace.scripts.OnUpdate(pplace, 0)
# Barkskin the only one of them you know: Wrath alone tells the global cooldown
know(29166, 5211, on=False)
SHARED = (22812, 5176)
four_gcds()
check(not pplace.shown, "only Barkskin known, Wrath cooling down with it: no pulse")
know(29166, 5211)
SHARED = (29166, 22812, 5211, 5176)
for i in (29166, 22812, 5211):
    cooldown(i, isActive=False, duration=0, startTime=0, isOnGCD=False)
G.COOLDOWNS[5176] = None
S.combat = False
cooldown(5211, isActive=True, duration=60, startTime=S.now, isOnGCD=False)
G.Fire("SPELL_UPDATE_COOLDOWN")
S.now = S.now + 60
cooldown(5211, isActive=False, duration=0)
poll()
check(not pplace.shown, "Bash is off by default: no pulse for it")
out = slash("listo" if es else "pulse")
check(pplace.shown, "/druidgod pulse shows it")
S.now = S.now + 2
pplace.scripts.OnUpdate(pplace, 0)
ns.SetUnlocked(True)
check(pplace.shown, "moving the displays shows it to drag")
ns.SetUnlocked(False)
check(not pplace.shown, "locked: hidden")

# ---------------------------------------------------------------- Your effects on your target
dst = ns.DebuffsState()
dbox = dst.container
check(dbox is not None and dbox.unit == "target" and dbox.slot.filter == "HARMFUL|PLAYER",
      "an aura container on your target's debuffs, yours only")
dwatched = sorted(dbox.slot.options.candidateFilters.includeSpellIDs.keys())
check(8921 in dwatched and 9835 in dwatched and 1079 not in dwatched and 339 not in dwatched,
      "Moonfire's ranks watched; Rip and Entangling Roots not learned, so not")
button = dbox.button
art = button.art
check(G.Same(button.durationText.text, art.timer) and G.Same(button.countText, art.count),
      "the game writes the seconds and the stacks")
epoint = list(art.edge.points[1].values())
check(epoint[0] == "TOPLEFT" and epoint[3] == 0 and art.edge.width == 28 and list(art.edge.color.values()) == [0, 0, 0, 1],
      f"the first icon at the row's start, 28 across, on a black edge: {epoint}")
ipoint = list(art.icon.points[1].values())
check(ipoint[3] == 0.5 and ipoint[4] == -0.5, "the picture inset a screen pixel: a thin black frame")
know(1079)
dbox2 = ns.DebuffsState().container
check(not G.Same(dbox2, dbox) and not dbox.enabled and 1079 in dbox2.slot.options.candidateFilters.includeSpellIDs.keys(),
      "Rip learned: a new container watches it too, the old one is off")
S.combat = True
know(1328617)
check(G.Same(ns.DebuffsState().container, dbox2), "Lacerate learned in a fight: it waits")
S.combat = False
G.Fire("PLAYER_REGEN_ENABLED")
dbox3 = ns.DebuffsState().container
check(1328617 in dbox3.slot.options.candidateFilters.includeSpellIDs.keys(), "and is watched once the fight is over")
G.Fire("PLAYER_TARGET_CHANGED")
check(dbox3.updated and dbox3.updated >= 1, "a new target: its auras read again")
db.debuffs.spells.moonfire = False
ns.StyleDebuffs()
check(8921 not in ns.DebuffsState().container.slot.options.candidateFilters.includeSpellIDs.keys(), "Moonfire left out")
db.debuffs.spells.moonfire = True
ns.StyleDebuffs()
db.debuffs.enabled = False
ns.StyleDebuffs()
check(ns.DebuffsState().container is None, "turned off: nothing watched")
db.debuffs.enabled = True
ns.StyleDebuffs()
out = slash("dots" if es else "debuffs")
check(len(out) == 1 and "Moonfire" in out[0] and "Rip" in out[0] and "Lacerate" in out[0], f"/druidgod debuffs: {out}")
ns.SetUnlocked(True)
dsample = ns.DebuffsState().sample
check(dsample.shown and len(list(dsample.icons.values())) == 3 and dsample.icons[3].count.text == "3",
      "moving the displays: three sample icons, Lacerate with its stacks")
ns.SetUnlocked(False)
check(not ns.DebuffsState().sample.shown, "locked: hidden")

# ---------------------------------------------------------------- Interrupt, as a bear
its = ns.InterruptState()
itf = its.frame
S.target = lua.table(hostile=True)
S.dist = 3
shift("bear")
cooldown(5211, isActive=False, duration=0)
ns.UpdateInterrupt()
check(not itf.shown, "the target isn't casting: nothing")
G.CAST = lua.table("Fireball", "Fireball", 1, 0, 3000, False, "guid", False, 133, None, 0)
ns.UpdateInterrupt()
check(itf.shown and itf.icon.tex == 5211 and G.Same(itf.point[2], its.spot), "it casts, Bash ready in melee: Bash's icon, where you put it")
check(itf.text.text == L.INTERRUPT, "with the word under it")
S.plate = G.CreateFrame("Frame")
S.plate.UnitFrame = False  # a nameplate without the game's health bar: the warning goes by the plate
G.Fire("PLAYER_TARGET_CHANGED")
check(G.Same(itf.point[2], S.plate) and itf.point[3] == "RIGHT", "beside the target's nameplate when it has one")
S.plate = None
G.CAST = lua.table(G.SECRET, G.SECRET, G.SECRET, G.SECRET, G.SECRET, False, G.SECRET, G.Hidden(False), G.SECRET, None, 0)
ns.UpdateInterrupt()
check(itf.shown and itf.inner.alpha == 1, "in a fight most of the cast is hidden, but not that there is one: still the warning")
G.CAST = lua.table(G.SECRET, G.SECRET, G.SECRET, G.SECRET, G.SECRET, False, G.SECRET, G.Hidden(True), G.SECRET, None, 0)
G.Fire("UNIT_SPELLCAST_NOT_INTERRUPTIBLE", "target")
check(itf.shown and itf.inner.alpha == 0, "a cast it hides can't be cut (Throw Bone): the game itself hides the icon")
G.CAST = lua.table(G.SECRET, G.SECRET, G.SECRET, G.SECRET, G.SECRET, False, G.SECRET, G.Hidden(False), G.SECRET, None, 0)
G.Fire("UNIT_SPELLCAST_INTERRUPTIBLE", "target")
check(itf.shown and itf.inner.alpha == 1, "and shows it again when it can be cut")
G.CAST = lua.table("Fireball", "Fireball", 1, 0, 3000, False, "guid", True, 133, None, 0)
ns.UpdateInterrupt()
check(not itf.shown, "a cast that can't be interrupted, when the game says so: nothing")
G.CAST = lua.table("Smelting", "Smelting", 1, 0, 3000, True, "guid", False, 2656, None, 0)
ns.UpdateInterrupt()
check(not itf.shown, "a tradeskill: nothing")
G.CAST = lua.table(G.SECRET, G.SECRET, G.SECRET, G.SECRET, G.SECRET, G.SECRET, G.SECRET, G.SECRET, G.SECRET, None, 0)
ns.UpdateInterrupt()
check(not itf.shown, "a game that hides even that: no guessing")
G.CAST = None
G.CHANNEL = lua.table("Arcane Missiles", "Arcane Missiles", 1, 0, 3000, False, False, 5143, False, 0, None)
ns.UpdateInterrupt()
check(itf.shown, "a channel counts too")
cooldown(5211, isActive=True, duration=60)
ns.UpdateInterrupt()
check(not itf.shown, "Bash cooling down, in melee: nothing")
S.dist = 12
cooldown(16979, isActive=False, duration=0)
ns.UpdateInterrupt()
check(itf.shown and itf.icon.tex == 16979, "12 yards away, Feral Charge ready: its icon")
G.UNUSABLE[16979] = True
ns.UpdateInterrupt()
check(not itf.shown, "not enough rage for it: nothing")
G.UNUSABLE[16979] = None
shift("cat")
ns.UpdateInterrupt()
check(not itf.shown, "a cat has no interrupt")
shift("bear")
db.interrupt.enabled = False
ns.UpdateInterrupt()
check(not itf.shown, "it can be turned off")
db.interrupt.enabled = True
G.CHANNEL = None
ns.UpdateInterrupt()
shift("caster")
S.target = None
S.dist = 27
know(29166, on=False)  # the procs below start from a level 20 without Innervate

# ---------------------------------------------------------------- Procs, drawn around you
MEDIA = "Interface\\AddOns\\DruidGod\\media\\"
KEYS = ["clearcasting", "eclipse", "grace", "poised", "swiftness", "innervate"]


def boxes():
    return [f for f in G.FRAMES.values() if f.kind == "AuraContainer" and f.unit == "player"]


def watched(b):
    return sorted(b.slot.options.candidateFilters.includeSpellIDs.keys())


def proc(key):
    return ns.ProcsState(key)


def drawn(st, name):
    return [e[1].tex for e in st.dressed.tinted.values()].count(MEDIA + name)


cc, ec, gr = proc("clearcasting"), proc("eclipse"), proc("grace")
check(len(boxes()) == 6, "an aura container for each proc, built at login")
lists = {k: watched(proc(k).container) for k in KEYS}
check(lists == {"clearcasting": [16870], "eclipse": [408255, 441260], "grace": [16886], "poised": [1328827],
                "swiftness": [17116], "innervate": [29166]}, f"each watches its buff: {lists}")
check(all(b.slot.filter == "HELPFUL" and b.unit == "player" and b.enabled for b in boxes()), "they watch your buffs")
for key in KEYS:
    st = proc(key)
    button = st.container.button
    check(st.dressed.ready and len(button.shownAnims) > 0 and len(button.assignedAnims) > 0,
          f"{key}: the game gets the calm to loop and the burst for when it comes")
check(drawn(cc, "leaf_glow") == 4 and drawn(cc, "leaf_core") == 4, "Clearcasting: two columns of leaves, calm and burst")
gaps = {e[1].points[1][4] * e[2] for e in cc.dressed.placed.values()}
check(gaps == {140} and {e[2] for e in cc.dressed.placed.values()} == {-1, 1}, f"140 out from the middle on each side: {gaps}")
check(rgb(cc.dressed.tinted[2][1].color) == (0.55, 1, 0.5), "in spring green")
check(drawn(ec, "moon_core") == 2 and all(e[1].points[1][5] == 165 for e in ec.dressed.placed.values()),
      "Eclipse: a moon over your head")
check(G.Same(ec.container.button.countText, ec.dressed.count), "with its charges, which the game writes in")
etimer = ec.container.button.durationText
check(etimer and G.Same(etimer.text, ec.dressed.timer) and etimer.options.textFormatter.rules[2].format == "%d",
      "and its seconds, whole and rounded up")
check(drawn(gr, "sun_core") == 2 and all(e[1].points[1][5] == -150 for e in gr.dressed.placed.values()),
      "Nature's Grace: golden rays at your feet")
check(gr.container.button.durationText is None and gr.dressed.noTimer, "three seconds: no countdown")
po, sw_, inn = proc("poised"), proc("swiftness"), proc("innervate")
check(drawn(po, "claw_core") == 2 and all(e[1].points[1][5] == -150 for e in po.dressed.placed.values())
      and po.container.button.durationText is None, "Poised: claw marks at your feet, and no countdown: it lasts until you use it")
check(drawn(sw_, "swirl_core") == 2 and all(e[1].points[1][5] == -55 for e in sw_.dressed.placed.values())
      and sw_.container.button.durationText is None, "Nature's Swiftness: a swirl round your waist, no countdown")
itimer = inn.container.button.durationText
check(drawn(inn, "mote_core") == 2 and itimer and list(inn.dressed.timer.points[1].values())[4] == -228,
      "Innervate: motes rising, its seconds under the leaves'")
check(rgb(po.dressed.tinted[2][1].color) == (1, 0.86, 0.25) and rgb(inn.dressed.tinted[2][1].color) == (0.35, 0.6, 1),
      "each in its own colour: the energy's yellow, mana blue")
check(cc.dressed.calm.alpha == 0.2 and cc.dressed.strike.alpha == 0.6, "the burst at 60%, the calm at 20%, as HunterGod's")
place = cc.place
check(place.point[1] == "CENTER" and place.point[5] == -20 and cc.holder.scale == 0.4, "around you, small: at 40%")
check(not cc.spot.shown, "the samples are hidden")

# Only what your build can get: each one once you know what gives it
shown = {k: bool(proc(k).holder.shown) for k in KEYS}
check(shown == {"clearcasting": True, "eclipse": False, "grace": False, "poised": False, "swiftness": False,
                "innervate": False}, f"a level 20 with Omen of Clarity and no talents: only Clearcasting ({shown})")
know(408248)
check(proc("eclipse").holder.shown and not proc("grace").holder.shown, "the Eclipse talent learned: its moon is on")
know(408248, on=False)
check(not proc("eclipse").holder.shown, "talents reset: off again")
know(408248, 16880, 1328829, 17116, 29166)
check(all(proc(k).holder.shown for k in KEYS), "everything learned: all six on")

auras(Mark_of_the_Wild=(3000, 3600), Thorns=(500, 600), Well_Fed=(800, 900), Clearcasting=(10, 15, 999001))
new = proc("clearcasting").container
check(not G.Same(new, cc.container) and 999001 in watched(new) and not cc.container.enabled,
      f"Clearcasting with another number: a new container watches it too, the old one is off: {watched(new)}")
check(db.procs.learned[999001] == "clearcasting", "and it's remembered")
auras(Mark_of_the_Wild=(3000, 3600), Thorns=(500, 600), Well_Fed=(800, 900), Eclipse=(0, 0, 408248))
check(not db.procs.ignored[408248] and not db.procs.learned[408248] and 408248 not in watched(proc("eclipse").container),
      "the Eclipse talent's own aura is never the proc")
auras(Mark_of_the_Wild=(3000, 3600), Eclipse=(0, 0, 999009))
check(db.procs.ignored[999009] and 999009 not in watched(proc("eclipse").container), "another Eclipse that never ends: a passive, left out")
auras(Mark_of_the_Wild=(3000, 3600), Poised=(0, 0, 999010))
check(db.procs.learned[999010] == "poised" and 999010 in watched(proc("poised").container),
      "a Poised with another number and no end: still Poised, which lasts until you use it")
auras(Mark_of_the_Wild=(3000, 3600), Poised=(0, 0, 1328829))
check(not db.procs.learned[1328829] and 1328829 not in watched(proc("poised").container), "but never the passive that gives it")
built = len(boxes())
S.combat = True
auras(Mark_of_the_Wild=(3000, 3600), Natures_Grace=(3, 3, 999002))
check(len(boxes()) == built, "in combat it waits")
S.combat = False
G.Fire("PLAYER_REGEN_ENABLED")
check(len(boxes()) == built + 1 and 999002 in watched(proc("grace").container), "and builds it when the fight is over")
auras(Mark_of_the_Wild=(3000, 3600), Thorns=(500, 600), Well_Fed=(800, 900))

out = slash("procs")
st = proc("eclipse")
check(st.spot.shown and all(g.playing for g in st.sample.shown.values()), "/druidgod procs shows the samples, playing")
check(len(out) == 6 and "16870, 999001" in out[0] and "408255, 441260" in out[1], f"and says what each watches: {out}")
check(st.sample.count.text == 2, "the moon's sample with two charges")
st.spot.scripts.OnUpdate(st.spot, 0.1)
first, ifirst = st.sample.timer.text, proc("innervate").sample.timer.text
S.now = S.now + 3
st.spot.scripts.OnUpdate(st.spot, 0.1)
check(first == "15" and st.sample.timer.text == "12" and ifirst == "20", f"the samples count down as the buff would: {first}, {st.sample.timer.text}, {ifirst}")
S.now = S.now + 5
G.RunTimers()
check(not st.spot.shown, "a few seconds later they're gone")
know(17116, on=False)
out = slash("procs")
check(out[4] == L.PREFIX + L.PROCS_NOT_KNOWN % ("Nature's Swiftness", "Nature's Swiftness"), f"what you don't know, it says: {out[4]}")
S.now = S.now + 6
G.RunTimers()
ns.SetUnlocked(True)
check(st.spot.shown and proc("eclipse").sampleFrame.shown and not proc("swiftness").sampleFrame.shown,
      "moving the displays shows the ones your build gets, to drag")
ns.SetUnlocked(False)
check(not st.spot.shown, "locked: hidden again")
know(17116)

# ---------------------------------------------------------------- Moving the displays
shift("caster")
S.target = lua.table(hostile=True)
ns.SetUnlocked(True)
check(len(reminders()) == 2 and frow.shown and mholder.shown and formbar.shown and rule.shown and en.shown
      and sholder.shown and rng.shown and thr.shown and shb.shown, "unlocked: samples of everything to drag")
check(reminders() == [(1126, True, ""), (467, False, "1:35")], f"the reminders' samples: {reminders()}")
check(not mclick.shown, "the cast buttons stay out of the way")
check(all(f.mover.shown for f in ns.movers.values()), "each with its handle")
ns.SetUnlocked(False)
check(reminders() == [] and not frow.shown and not mholder.shown and not en.shown and not sholder.shown and not thr.shown
      and not shb.shown, "locked: back to what's real")
S.combat = True
out = slash("unlock")
check(not ns.unlocked and out[0] == L.PREFIX + L.NOT_IN_COMBAT, "not in combat")
S.combat = False
S.target = None

# ---------------------------------------------------------------- Options
ns.ToggleOptions()
win, pages = ns.OptionsWindow()
page = {p.key: p for p in pages.values()}
check(set(page.keys()) == {"buffs", "mana", "procs", "swing", "range", "target", "threat"}, f"pages: {list(page.keys())}")


def controls(key):
    ns.ShowOptionsPage(key)
    return {c.setting: c for c in page[key].controls.values()}


def toggle(c, value):
    c.checked = value
    c.scripts.OnClick(c)


bc = controls("buffs")
mark_opt = bc[L.OPT_MARK % ("Mark of the Wild", "Gift of the Wild")]
toggle(mark_opt, False)
check(not db.reminders.mark and reminders() == [], f"the Mark's switch: {reminders()}")
toggle(mark_opt, True)
check(bc["Thorns"] is not None and bc[L.OPT_FOOD_ON] is not None and bc[L.OPT_RESPEC] is not None,
      "Thorns, the food and the trainer have theirs")
ropt = bc[L.OPT_REAGENTS % "Reagent Economy"]
toggle(ropt, False)
check(not db.reagents.enabled, "the reagents' switch")
toggle(ropt, True)
gbopt = bc[L.OPT_GROUP_BUFFS % "Mark of the Wild"]
toggle(gbopt, False)
check(not db.groupBuffs.enabled, "the group's switch")
toggle(gbopt, True)
rlow = bc[L.OPT_REPAIR_LOW]
rlow.scripts.OnValueChanged(rlow, 40)
check(db.repair.low == 40 and bc[L.OPT_REPAIR] is not None and bc[L.OPT_REPAIR_BAGS] is not None,
      "gear and bags: their switch and lines")
rlow.scripts.OnValueChanged(rlow, 25)
gopt = bc[L.OPT_GATHER % ("Find Herbs", "Find Minerals")]
toggle(gopt, False)
check(not db.gather.enabled, "the gathering reminder's switch")
toggle(gopt, True)
toggle(bc[L.OPT_SHIELD_POTIONS], False)
check(not db.shield.potions and bc[L.OPT_SHIELD] is not None, "the shield bar's switches")
toggle(bc[L.OPT_SHIELD_POTIONS], True)
pwcolor = bc[L.OPT_SHIELD_COLOR_OF % "Power Word: Shield"]
pwcolor.scripts.OnClick(pwcolor)
G.COLOR_INFO.swatchFunc()
check(tuple(db.shield.colors.powerWord[k] for k in "rgb") == (0, 0, 1), "and Power Word: Shield's colour")
G.COLOR_INFO.cancelFunc()
mc = controls("mana")
toggle(mc[L.OPT_FORM_COST], False)
check(not db.mana.formCost, "the cost mark's switch works")
toggle(mc[L.OPT_FORM_COST], True)
check(all(mc.get(k) is not None for k in (L.OPT_FORM_MANA, L.OPT_MANA, L.OPT_MANA_TICKS, L.OPT_ENERGY, L.OPT_ENERGY_FULL,
      L.OPT_ENERGY_COLOR, L.OPT_FORM_COLOR)), "the mana page: your mana in form, the five seconds and the energy tick")
ecolor = mc[L.OPT_ENERGY_COLOR]
ecolor.scripts.OnClick(ecolor)
G.COLOR_INFO.swatchFunc()
check(rgb(en.barColor) == (0, 0, 1), "the energy bar's colour is yours to pick")
G.COLOR_INFO.cancelFunc()
check(rgb(en.barColor) == (1, 0.86, 0.25), "or to put back")
pc = controls("procs")
cname = "Clearcasting"
switch = pc[L.OPT_PROC_CLEARCASTING % cname]
toggle(switch, False)
check(not db.procs.clearcasting.enabled and not ns.ProcsState("clearcasting").holder.shown, "Clearcasting switched off: the game shows nothing")
toggle(switch, True)
check(ns.ProcsState("clearcasting").holder.shown, "and on again")
size = pc[L.OPT_PROCS_SIZE]
size.scripts.OnValueChanged(size, 80)
check(db.procs.size == 80 and ns.ProcsState("eclipse").holder.scale == 0.8 and ns.ProcsState("eclipse").spot.shown,
      "bigger, shown a moment as it changes")
size.scripts.OnValueChanged(size, 40)
y = pc[L.OPT_PROCS_Y]
y.scripts.OnValueChanged(y, -60)
check(tuple(db.positions.procs.values()) == ("CENTER", "CENTER", 0, -60) and place.point[5] == -60, "down or up from the options")
gap = pc[L.OPT_PROCS_GAP]
gap.scripts.OnValueChanged(gap, 200)
check({e[1].points[1][4] * e[2] for e in ns.ProcsState("clearcasting").dressed.placed.values()} == {200}, "and the leaves' gap")
S.combat = True
gap.scripts.OnValueChanged(gap, 220)
check({e[1].points[1][4] * e[2] for e in ns.ProcsState("clearcasting").dressed.placed.values()} == {200},
      "in a fight the game's drawing can't be touched")
S.combat = False
G.Fire("PLAYER_REGEN_ENABLED")
check({e[1].points[1][4] * e[2] for e in ns.ProcsState("clearcasting").dressed.placed.values()} == {220}, "the fight over, it's fitted")
tries = [c for c in page["procs"].controls.values() if c.setting == L.OPT_PROC_TEST]
check(len(tries) == 6, "a button to try each one")
sc = controls("swing")
width = sc[L.OPT_WIDTH]
width.scripts.OnValueChanged(width, 260)
check(db.swing.width == 260 and sholder.width == 260 + 14 + 3 and sholder.shown, "the swing bar wider, shown swinging as you change it")
width.scripts.OnValueChanged(width, 180)
rc = controls("range")
spell = rc[L.OPT_RANGE_SPELL]
spell.scripts.OnClick(spell)
check(db.range.spell == "wrath" and spell.text == "Wrath", f"range spell: {spell.text}")
db.range.spell = "auto"
check(all(L.RANGE[s] in rc for s in ("melee", "ranged", "far", "out", "hit", "charge", "approach")), "a preview sample for each state")
tgc = controls("target")
check(all(tgc.get(k) is not None for k in (L.OPT_DEBUFFS, L.OPT_INTERRUPT, "Moonfire", "Rip", "Lacerate")),
      "a Target page: your effects, one by one, and the interrupt")
toggle(tgc["Rip"], False)
check(not db.debuffs.spells.rip, "each effect can be left out")
toggle(tgc["Rip"], True)
toggle(tgc[L.OPT_INTERRUPT], False)
check(not db.interrupt.enabled, "and the interrupt")
toggle(tgc[L.OPT_INTERRUPT], True)
pc2 = controls("procs")
check(pc2.get(L.OPT_PULSE) is not None and pc2.get("Innervate") is not None and pc2.get("Bash") is not None,
      "the Procs page has the pulse, with a switch for each cooldown")
toggle(pc2["Bash"], True)
check(db.pulse.spells.bash, "Bash's pulse turned on")
toggle(pc2["Bash"], False)
bc2 = controls("buffs")
fchoice = bc2[L.OPT_FORM_CHOICE]
fchoice.scripts.OnClick(fchoice)
check(db.form.choice == "cat" and fchoice.text == "Cat Form", f"the fighting form, picked: {fchoice.text}")
db.form.choice = "auto"
tc = controls("threat")
check(tc.get(L.OPT_THREAT) is not None, "the aggro page")
win.Hide(win)

# ---------------------------------------------------------------- Talent reset price at the trainer
rs = ns.RespecState()
rnote = rs.note
S.server, S.money = 1795600000, 500000
G.GOSSIP_OPTIONS = lua.eval('{ { gossipOptionID = 101, name = "I am here for training." }, { gossipOptionID = 102, name = "I wish to unlearn my class or legacy talents." } }')
G.Fire("GOSSIP_SHOW")
check(rnote.shown and G.Same(rnote.anchor, G.GossipFrame), "your class trainer: a note under its window")
check((L.RESPEC_UNKNOWN % "DruidGod") in rnote.body.text and rnote.title.text == L.RESPEC_TITLE, "no reset written down yet: it says so")
check(abs(rnote.title.color[1] - 1) < 1e-9 and abs(rnote.title.color[2] - 0.49) < 1e-9, "in the druid's orange")
G.Fire("GOSSIP_CLOSED")
check(not rnote.shown, "it goes with the window")
G.C_GossipInfo.SelectOption(102)
G.POPUPS.CONFIRM_TALENT_WIPE = G.CreateFrame("Frame")
G.Fire("CONFIRM_TALENT_WIPE", 10000, 0)
G.RunTimers()
check(rnote.shown and db.respec.options[102], "the price dialog: the note under it, and the option is learnt")
G.ConfirmTalentWipe()
S.money = 490000
G.Fire("PLAYER_MONEY")
check(rs.records["0"] and G.DruidGodCharDB.respec["0"].paid == 10000, "the gold went: the reset is written down for this character")
out = slash("talentos" if es else "respec")
check(len(out) >= 3 and L.RESPEC_TITLE in out[0], f"/druidgod respec says it anywhere: {out}")
G.POPUPS.CONFIRM_TALENT_WIPE = None
rnote.Hide(rnote)

# ---------------------------------------------------------------- Not a druid
S["class"] = "MAGE"
auras()
S.target = lua.table(hostile=True)
S.power[0] = 500
ns.RefreshAll()
G.Fire("PLAYER_SWING", 2.5, 0)
S.absorb = 500
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
check(reminders() == [] and not frow.shown and range_at(18) is None and not mholder.shown and not sholder.shown
      and not shb.shown, "a mage sees none of it")
S.absorb = 0
S["class"] = "DRUID"
S.power[0] = 1000
S.target = None

out = slash("help")
check(len(out) == len(list(L.HELP.values())) and out[0].startswith(L.HELP[1]), "help lists the commands")
out = slash("boton" if es else "button")
check(db.minimapButton.hide and not G.NAMED["DruidGodMinimapButton"].shown, "the minimap button can be hidden")
slash("button")
check(G.NAMED["DruidGodMinimapButton"].shown, "and shown again")

# ---------------------------------------------------------------- Another class: nothing of DruidGod's on screen
# The user has every ...God installed: in a mage, DruidGod mustn't draw anything over MageGod's. A clean
# Lua, a fresh login as a mage with everything that would call for a reminder, then moving the displays


def fresh_login(cls):
    rt = LuaRuntime(unpack_returned_tuples=True)
    said = []
    rt.globals().py_print = lambda *a: said.append(" ".join(str(x) for x in a))
    rt.globals().LOCALE = LOCALE
    rt.execute(MOCKS)
    rt.execute(COMBAT_WRAP)
    g = rt.globals()
    st = g.G
    st["class"] = cls
    st.known = rt.table()
    for i in (1459, 3561, 2383, 1126, 467, 5176, 8921, 768, 5487, 16979, 16864, 29166, 20484):
        st.known[i] = True
    ld = rt.eval('function(src, name) return assert(loadstring(src, "@" .. name)) end')
    n = rt.table()
    for fname in files:
        ld(Path(ADDON, fname).read_text(encoding="utf-8"), fname)("DruidGod", n)
    g.BuildItemYards(n)
    # Everything that calls for a reminder: no food buff, worn gear, bags with 2 free slots, no
    # reagents, a group missing its buffs, herbalism with its tracking off, an enemy targeted
    st.auras = rt.table()
    g.DURABILITY[5] = rt.table(10, 100)
    g.FREE_SLOTS = 2
    st.items = rt.table()
    st.group = True
    st.party = rt.table_from({"party1": rt.table()})
    st.tracking = rt.table(rt.table(name="Find Herbs", spellID=2383, active=False, type="spell"))
    st.target = rt.table(hostile=True)
    st.absorb = 500
    st.powerType, st.form = 1, 1
    st.forms = rt.table_from([rt.table(132276, True, True, 5487)])
    g.Fire("ADDON_LOADED", "DruidGod")
    g.Fire("PLAYER_LOGIN")
    for event in ("MINIMAP_UPDATE_TRACKING", "GROUP_ROSTER_UPDATE", "BAG_UPDATE_DELAYED", "UPDATE_INVENTORY_DURABILITY",
                  "PLAYER_ENTERING_WORLD", "UNIT_ABSORB_AMOUNT_CHANGED", "UPDATE_SHAPESHIFT_FORM"):
        g.Fire(event, "player")
    g.Fire("PLAYER_SWING", 2.5, 0)
    n.RefreshAll()
    return rt, g, n, said


rt2, g2, ns2, said2 = fresh_login("MAGE")
button2 = g2.NAMED["DruidGodMinimapButton"]
check(len(list(ns2.RepairReminders().values())) == 2 and len(list(ns2.ReagentReminders().values())) == 1
      and len(list(ns2.GroupBuffReminders().values())) == 1 and ns2.GatherReminder() is not None,
      "a mage with worn gear, bags almost full, no runes, a group without Arcane Intellect and herbs untracked")
drawn = list(g2.Drawn(button2).values())
check(drawn == [], f"DruidGod draws nothing of it on a mage: {drawn}")
check(button2.shown, "only its minimap button")
# A merchant who repairs and sells runes, with gear at 40%; then a talent reset at the trainer
g2.G.canRepair = True
g2.DURABILITY[5] = rt2.table(40, 100)
g2.MERCHANT = rt2.table(17031)
g2.Fire("UPDATE_INVENTORY_DURABILITY")
g2.Fire("MERCHANT_SHOW")
g2.G.server, g2.G.money = 1795600000, 500000
g2.POPUPS.CONFIRM_TALENT_WIPE = g2.CreateFrame("Frame")
g2.Fire("CONFIRM_TALENT_WIPE", 10000, 0)
g2.RunTimers()
g2.ConfirmTalentWipe()
g2.G.money = 490000
g2.Fire("PLAYER_MONEY")
check(said2 == [], f"nor writes in the chat at a merchant or a talent reset (MageGod says it): {said2}")
ns2.SetUnlocked(True)
drawn = list(g2.Drawn(button2).values())
check(not ns2.unlocked and said2 == [L.PREFIX + L.OTHER_CLASS], f"moving the displays is refused, saying why: {said2}")
check(drawn == [], f"nor while moving the displays: no samples, no boxes: {drawn}")
del said2[:]
g2.SlashCmdList.DRUIDGOD("unlock")
check(not ns2.unlocked and said2 == [L.PREFIX + L.OTHER_CLASS], "the same with the command")
del said2[:]
g2.SlashCmdList.DRUIDGOD("bufos" if es else "buffs")
check(len(said2) >= 2, f"a command you type still answers on a mage: {said2[:1]}")
for word in ("procs", "swing", "pulse", "debuffs", "buffs", "range"):
    g2.SlashCmdList.DRUIDGOD(word)
g2.G.now = g2.G.now + 1
drawn = list(g2.Drawn(button2).values())
check(drawn == [], f"nor when its tests are asked for: {drawn}")
ns2.SetUnlocked(False)
# The same login as a druid draws plenty: the check above does see things
rt3, g3, ns3, said3 = fresh_login("DRUID")
normal3 = list(g3.Drawn(g3.NAMED["DruidGodMinimapButton"]).values())
check(any(d.startswith("DruidGodFood") for d in normal3) and any(d.startswith("DruidGodRemindergroup") for d in normal3)
      and any(d.startswith("DruidGodRemindergather") for d in normal3),
      f"the same conditions as a druid, without moving anything: the food, gear and reagents list and its reminders show ({len(normal3)} pieces)")
ns3.SetUnlocked(True)
drawn3 = list(g3.Drawn(g3.NAMED["DruidGodMinimapButton"]).values())
check(len(drawn3) > 20, f"as a druid the same login draws its displays ({len(drawn3)} pieces)")

# Every text has its Spanish, save the ones that read the same
if es:
    lua.globals().LOCALE = "enUS"
    en_ns = lua.table()
    load(Path(ADDON, "Locales.lua").read_text(encoding="utf-8"), "Locales.lua")("DruidGod", en_ns)
    lua.globals().LOCALE = LOCALE
    same_ok = {"PREFIX", "YARDS", "METERS", "MANA_LABEL", "PROCS_NAME", "TAB_PROCS", "FOOD_OFF", "RANGE_NO",
               "RESPEC_MINUTES", "RESPEC_HOURS", "THREAT", "BUFFS_REPORT"}
    same = sorted(k for k, v in en_ns.L.items() if isinstance(v, str) and L[k] == v and k not in same_ok)
    check(not same, f"every text has its Spanish: {same}")

# Nothing the addon ran left a global behind (the test's own mocks aside)
mocks = {"COLOR_INFO", "TOOLTIP", "DruidGodDB", "DruidGodCharDB"}
leaked = set(G.GlobalNames().keys()) - before - mocks - {"SLASH_DRUIDGOD1", "SLASH_DRUIDGOD2"}
check(not leaked, f"no stray globals after running it all: {sorted(leaked)}")

print()
blocked = sorted(set(G.BLOCKED.values()))
# ---------------------------------------------------------------- At a merchant: repair and buy reagents (shared files)
# (ClassGods/test_vendor_block.py: the same block in every ...God harness)
lua.execute('''
G.bought = {}
G.prices = {}
GetMerchantNumItems = function() return #G.merchant end
GetMerchantItemID = function(i) return G.merchant[i] end
GetMerchantItemInfo = function(i) local id = G.merchant[i] return "item " .. id, 0, G.prices[id] or 100, 1, -1, true end
GetMerchantItemMaxStack = function() return 20 end
BuyMerchantItem = function(i, n)
  local id = G.merchant[i]
  table.insert(G.bought, n)
  G.items[id] = (G.items[id] or 0) + n
  G.money = G.money - (G.prices[id] or 100) * n
end
GetMoney = function() return G.money or 0 end
GetRepairAllCost = function() return G.repairCost or 0, (G.repairCost or 0) > 0 end
RepairAllItems = function() G.repaired = (G.repaired or 0) + 1 G.money = G.money - G.repairCost G.repairCost = 0 end
CanMerchantRepair = function() return G.repairs end
GetCoinTextureString = nil
''')
if S["items"] is None:
    S["items"] = lua.table()
S.merchant = lua.table()
VT = ns.REPAIR_TEXT
me = {"HunterGod": "HUNTER", "MageGod": "MAGE", "WarriorGod": "WARRIOR", "PaladinGod": "PALADIN", "RogueGod": "ROGUE",
      "PriestGod": "PRIEST", "ShamanGod": "SHAMAN", "WarlockGod": "WARLOCK", "DruidGod": "DRUID"}[Path(ADDON).resolve().name]
S["class"] = me
other = "PRIEST" if me != "PRIEST" else "MAGE"
check(db.repair.auto is False and VT.OPT_AUTO, "repairing at a merchant: an option, off by default")
S.repairs, S.repairCost, S.money, S.repaired = True, 12345, 100000, 0
printed.clear()
G.Fire("MERCHANT_SHOW")
check(S.repaired == 0, "off: it doesn't repair")
db.repair.auto = True
printed.clear()
G.Fire("MERCHANT_SHOW")
check(S.repaired == 1 and S.money == 100000 - 12345 and len(printed) == 1 and VT.REPAIRED % "1g 23s 45c" in printed[0],
      f"on: it repairs everything and says what it cost: {list(printed)}")
printed.clear()
G.Fire("MERCHANT_SHOW")
check(S.repaired == 1, "nothing worn: it doesn't repair again")
S.repairCost, S.money = 50000, 1000
printed.clear()
G.Fire("MERCHANT_SHOW")
check(S.repaired == 1 and len(printed) == 1 and VT.SHORT % "5g 0s 0c" in printed[0],
      f"not enough money: says so and doesn't repair: {list(printed)}")
S.money = 100000
S.repairs = False
printed.clear()
G.Fire("MERCHANT_SHOW")
check(S.repaired == 1 and not printed, "a merchant who doesn't repair: nothing")
S.repairs = True
S["class"] = other
printed.clear()
G.Fire("MERCHANT_SHOW")
check(S.repaired == 1 and not printed, "another class: this addon doesn't repair (that class's own does)")
S["class"] = me
S.repairs, S.repairCost = False, 0
db.repair.auto = False

own = ns.REAGENTS[me] if ns.REAGENTS else None
r = None
if own:
    for i in range(1, len(own) + 1):
        if own[i].vendor and own[i].stock and G.C_Spell.GetSpellName(own[i].spells[1]):
            r = own[i]
            break
if r:
    RT2 = ns.REAGENT_TEXT
    check(db.reagents.buy is False and RT2.OPT_BUY, "buying reagents: an option, off by default")
    # Only its spell known: a better rank would take over
    for i in range(1, len(own) + 1):
        for j in range(1, len(own[i].spells) + 1):
            S.known[own[i].spells[j]] = None
    know(r.spells[1])
    G.Fire("SPELLS_CHANGED")
    S["items"][r.item] = 2
    S.merchant = lua.table(159, r.item)
    S.money = 1000000
    printed.clear()
    G.Fire("MERCHANT_SHOW")
    check(len(S.bought) == 0, "off: it doesn't buy")
    db.reagents.buy = True
    printed.clear()
    G.Fire("MERCHANT_SHOW")
    want = r.stock - 2
    check(S["items"][r.item] == r.stock and sum(S.bought[i] for i in range(1, len(S.bought) + 1)) == want
          and all(S.bought[i] <= 20 for i in range(1, len(S.bought) + 1)),
          f"on: it buys up to {r.stock}, at most a stack at a time: {S['items'][r.item]}")
    money = f"{want * 100 // 10000}g {want * 100 // 100 % 100}s 0c"
    check(len(printed) == 1 and RT2.BOUGHT.split("%d")[0] in printed[0] and money in printed[0],
          f"and says what it bought and spent: {list(printed)}")
    bought = len(S.bought)
    printed.clear()
    G.Fire("MERCHANT_SHOW")
    check(len(S.bought) == bought and not printed, "enough already: nothing")
    S["items"][r.item] = 0
    S.money = 250
    printed.clear()
    G.Fire("MERCHANT_SHOW")
    check(S["items"][r.item] == 2, f"only what the money pays for: {S['items'][r.item]}")
    S.money = 0
    S["items"][r.item] = 0
    printed.clear()
    G.Fire("MERCHANT_SHOW")
    check(S["items"][r.item] == 0 and len(printed) == 1 and RT2.SHORT.split("%s")[0] in printed[0],
          f"no money: says so: {list(printed)}")
    S.money = 1000000
    S["class"] = other
    printed.clear()
    G.Fire("MERCHANT_SHOW")
    check(S["items"][r.item] == 0, "another class: this addon doesn't buy")
    S["class"] = me
    db.reagents.enabled = False
    G.Fire("MERCHANT_SHOW")
    check(S["items"][r.item] == r.stock, "it buys with the low reagent reminder off too")
    db.reagents.enabled = True
    db.reagents.buy = False
    know(r.spells[1], on=False)
    G.Fire("SPELLS_CHANGED")
    S["items"][r.item] = 0
    S.merchant = lua.table()
    G.Fire("BAG_UPDATE_DELAYED")

# ---------------------------------------------------------------- Reagent vendors on the world map (shared files)
# (ClassGods/test_reagentmap_block.py: the same block in every ...God harness that spends reagents)
lua.execute('''
HBD_PINS_WORLDMAP_SHOW_PARENT = 1
local pinsLib = {
  AddWorldMapIconMap = function(_, ref, pin, m, x, y) G.mapPins = (G.mapPins or 0) + 1 G.lastPin = pin end,
  RemoveAllWorldMapIcons = function() G.mapPins = 0 end,
}
LibStub = setmetatable({}, { __call = function(_, name) if name == "HereBeDragons-Pins-2.0" then return pinsLib end end })
UnitFactionGroup = function() return G.faction or "Alliance" end
''')
MT = ns.REAGENT_MAP_TEXT
me = {"MageGod": "MAGE", "PriestGod": "PRIEST", "DruidGod": "DRUID", "PaladinGod": "PALADIN", "RogueGod": "ROGUE",
      "ShamanGod": "SHAMAN", "WarlockGod": "WARLOCK"}[Path(ADDON).resolve().name]
S["class"] = me
own = ns.REAGENTS[me]
r = None
for i in range(1, len(own) + 1):
    if own[i].vendor and G.C_Spell.GetSpellName(own[i].spells[1]):
        r = own[i]
        break
check(db.reagents.map is True and MT.OPT_MAP, "reagent vendors on the map: an option, on by default")
for i in range(1, len(own) + 1):
    for j in range(1, len(own[i].spells) + 1):
        S.known[own[i].spells[j]] = None
G.Fire("SPELLS_CHANGED")
ns.RefreshReagentMap()
check(S.mapPins == 0, f"none of its spells known: no vendors on the map ({S.mapPins})")
know(r.spells[1])
G.Fire("SPELLS_CHANGED")
vendors = ns.REAGENT_VENDORS


def expected(side):
    n = 0
    for _, v in vendors.items():
        sells = any(v["items"][k] == r.item for k in range(1, len(v["items"]) + 1))
        if sells and v.side in (side, "B"):
            n += 1
    return n


S.faction = "Alliance"
ns.RefreshReagentMap()
check(S.mapPins == expected("A") and S.mapPins > 0, f"its spell known: the Alliance vendors of {r.item} ({S.mapPins})")
pin = S.lastPin
check(pin["items"][1] == r.item, "the pin is that reagent")
S.faction = "Horde"
ns.RefreshReagentMap()
check(S.mapPins == expected("H") and S.mapPins > 0, f"a Horde character: the Horde ones ({S.mapPins})")
S.faction = None
db.reagents.map = False
ns.RefreshReagentMap()
check(S.mapPins == 0, "turned off: none")
db.reagents.map = True
S["class"] = "HUNTER"
ns.RefreshReagentMap()
check(S.mapPins == 0, "another class: this addon draws none")
S["class"] = me
S.known[1225503] = True
G.Fire("SPELLS_CHANGED")
ns.RefreshReagentMap()
check(S.mapPins == 0, "with Reagent Economy: none")
S.known[1225503] = None
know(r.spells[1], on=False)
G.Fire("SPELLS_CHANGED")
lua.execute("LibStub = nil")

# ---------------------------------------------------------------- The tracking reminder, left to FarmGod (shared file)
# (ClassGods/test_gather_block.py: the same block in every ...God harness)
lua.execute('''
G.gatherSaved = { minimap = C_Minimap, know = IsPlayerSpell, inside = IsInInstance, taxi = UnitOnTaxi, blocked = false }
C_Minimap = { GetNumTrackingTypes = function() return 1 end,
  GetTrackingInfo = function(i) return { name = "Find Herbs", spellID = 2383, active = false } end }
IsPlayerSpell = function(id) return id == 2383 end
IsInInstance = function() return false, "none" end
UnitOnTaxi = function() return false end
''')
gather_db = ns.db.gather
gather_was = gather_db.enabled
gather_db.enabled = True
gather_blocked = ns.GatherBlocked
ns.GatherBlocked = None
check(ns.GatherReminder() is not None, "Find Herbs off out in the world: the tracking reminder")
lua.execute("FarmGod_ShowsGather = function() return true end")
check(ns.GatherReminder() is None, "FarmGod shows that reminder itself: this addon leaves it, never two")
lua.execute("FarmGod_ShowsGather = function() return false end")
check(ns.GatherReminder() is not None, "FarmGod's turned off: the reminder is back here")
lua.execute('''
FarmGod_ShowsGather = nil
C_Minimap, IsPlayerSpell, IsInInstance, UnitOnTaxi = G.gatherSaved.minimap, G.gatherSaved.know, G.gatherSaved.inside, G.gatherSaved.taxi
''')
ns.GatherBlocked = gather_blocked
gather_db.enabled = gather_was

# ---------------------------------------------------------------- Missing buffs your group can give (shared file)
# (ClassGods/test_groupneeds_block.py: the same block in every ...God harness)
me = {"HunterGod": "HUNTER", "MageGod": "MAGE", "WarriorGod": "WARRIOR", "PaladinGod": "PALADIN", "RogueGod": "ROGUE",
      "PriestGod": "PRIEST", "ShamanGod": "SHAMAN", "WarlockGod": "WARLOCK", "DruidGod": "DRUID"}[Path(ADDON).resolve().name]
party = [c if c != me else "WARRIOR" for c in ("MAGE", "PRIEST", "DRUID", "PALADIN")]
lua.execute('''
local saved = { IsInInstance = IsInInstance, IsInGroup = IsInGroup, IsInRaid = IsInRaid, UnitExists = UnitExists,
  UnitIsUnit = UnitIsUnit, UnitClass = UnitClass, aura = C_UnitAuras.GetAuraDataByIndex, SendChatMessage = SendChatMessage,
  UnitIsDeadOrGhost = UnitIsDeadOrGhost, InCombatLockdown = InCombatLockdown, name = C_Spell.GetSpellName }
G.needs = { party = {}, buffs = {}, inside = false, sent = {} }
IsInInstance = function() return G.needs.inside, G.needs.inside and (G.needs.kind or "party") or "none" end
IsInGroup = function() return #G.needs.party > 0 end
IsInRaid = function() return G.needs.raid and true or false end
UnitExists = function(u) local i = type(u) == "string" and (u:match("^party(%d)$") or u:match("^raid(%d+)$")) if i then return G.needs.party[tonumber(i)] ~= nil end return saved.UnitExists(u) end
UnitIsUnit = function(a, b) return a == b end
UnitClass = function(u)
  if u == "player" then return "X", G.needs.class end
  local i = type(u) == "string" and (u:match("^party(%d)$") or u:match("^raid(%d+)$"))
  if i then return "X", G.needs.party[tonumber(i)] end
  return saved.UnitClass(u)
end
C_UnitAuras.GetAuraDataByIndex = function(u, i, f)
  if u ~= "player" then return saved.aura(u, i, f) end
  local n = G.needs.buffs[i]
  if n then return { name = n } end
end
C_Spell.GetSpellName = function(id) return saved.name(id) or ("spell " .. id) end
SendChatMessage = function(msg, channel) table.insert(G.needs.sent, msg .. "|" .. channel) end
UnitIsDeadOrGhost = function() return false end
InCombatLockdown = function() return G.needs.combat end
function G.RestoreNeeds()
  IsInInstance, IsInGroup, IsInRaid, UnitExists = saved.IsInInstance, saved.IsInGroup, saved.IsInRaid, saved.UnitExists
  UnitIsUnit, UnitClass, C_UnitAuras.GetAuraDataByIndex = saved.UnitIsUnit, saved.UnitClass, saved.aura
  SendChatMessage, UnitIsDeadOrGhost, InCombatLockdown, C_Spell.GetSpellName = saved.SendChatMessage, saved.UnitIsDeadOrGhost, saved.InCombatLockdown, saved.name
end
''')
N = S.needs
N["class"] = me
NT = ns.GROUP_NEEDS_TEXT
check(db.groupNeeds.enabled is True and NT.OPT and NT.OPT_ANYWHERE, "the missing buffs row: an option, on by default")
st = ns.GroupNeedsState()
gbar = st.bar


def shown():
    ns.UpdateGroupNeeds()
    bs = st.buttons
    return [bs[i].entry.key for i in range(1, len(bs) + 1) if bs[i].shown] if gbar.shown else []


def name_of(i):
    return G.C_Spell.GetSpellName(i)


want = [k for k, c in (("intellect", "MAGE"), ("fortitude", "PRIEST"), ("mark", "DRUID"), ("blessing", "PALADIN"))
        if c in party and c != me and not (k == "intellect" and me in ("WARRIOR", "ROGUE"))]
N.party = lua.table(*party)
check(shown() == [], "in a group, out in the world: nothing")
N.inside = True
check(shown() == want, f"in a dungeon with {party}: what they can give you ({shown()})")
N.buffs = lua.table(name_of(21562))
check("fortitude" not in shown(), "Prayer of Fortitude on you: Fortitude isn't missing")
N.buffs = lua.table()
first = [b for b in (st.buttons[i] for i in range(1, len(st.buttons) + 1)) if b.shown and b.entry.key != "blessing"][0]
first.scripts.OnClick(first)
check(list(N.sent.values()) == [NT.ASK % first.entry.name + "|PARTY"], f"a click asks for it in the party chat: {list(N.sent.values())}")
first.scripts.OnClick(first)
check(len(N.sent) == 1, "a second click right away: not asked again")
S.now = S.now + 11
first.scripts.OnClick(first)
check(len(N.sent) == 2, "after a while: asked again")
if "blessing" in want:
    pal = [b for b in (st.buttons[i] for i in range(1, len(st.buttons) + 1)) if b.shown and b.entry.key == "blessing"][0]
    pal.scripts.OnClick(pal)
    check(st.menu.shown, "the blessing: a click opens the blessings")
    kings = st.menu.rows[3]
    kings.scripts.OnClick(kings)
    check(not st.menu.shown and db.groupNeeds.blessing == "kings" and list(N.sent.values())[-1] == NT.ASK % name_of(20217) + "|PARTY",
          f"picking Kings asks for it and remembers it: {list(N.sent.values())[-1]}")
    N.buffs = lua.table(name_of(25898))
    check("blessing" not in shown(), "Greater Blessing of Kings on you, one paladin: no blessing missing")
    # Two paladins in the party, Kings (the one picked) on you: the other one, not Kings again
    N.party = lua.table("PALADIN", "PALADIN")
    shown()
    bl = [b for b in (st.buttons[i] for i in range(1, len(st.buttons) + 1)) if b.shown and b.entry.key == "blessing"]
    check(len(bl) == 1 and bl[0].entry.name != name_of(20217), "two paladins, Kings on you: asks for another blessing, not Kings")
    # A raid with more paladins than blessings you'd carry: one on you is enough (14 Dec 2026)
    N.raid = True
    N.party = lua.table("PALADIN", "PALADIN", "PALADIN", "PALADIN", "PALADIN")
    check("blessing" not in shown(), "a raid with five paladins, one blessing on you: nothing asked")
    N.buffs = lua.table()
    check("blessing" in shown(), "a raid, no blessing on you: asked")
    N.raid = None
    N.party = lua.table(*party)
    N.buffs = lua.table()
    db.groupNeeds.blessing = "wisdom"
N.combat = True
check(shown() == [], "in a fight: nothing")
N.combat = None
db.groupNeeds.enabled = False
check(shown() == [], "turned off: nothing")
db.groupNeeds.enabled = True
N.inside = False
db.groupNeeds.anywhere = True
check(shown() == want, "with 'also outside': out in the world too")
# 20 Dec: the row came up in battlegrounds, where the group is a raid too
N.inside = True
for kind in ("pvp", "arena"):
    N.kind = kind
    db.groupNeeds.anywhere = True
    check(shown() == [], f"in a battleground or arena ({kind}), even with 'also outside': nothing")
    db.groupNeeds.anywhere = False
    check(shown() == [], f"in a battleground or arena ({kind}): nothing")
N.kind = "raid"
check(shown() == want, "in a raid: the row")
N.kind = None
check(shown() == want, "back in a dungeon: the row again")
N["class"] = "HUNTER" if me != "HUNTER" else "MAGE"
check(shown() == [], "another class's character: this addon draws nothing")
N["class"] = me
N.party = lua.table()
check(shown() == [], "alone: nothing")
S.RestoreNeeds()
ns.UpdateGroupNeeds()

check(not blocked, f"nothing secure touched in a fight (the game blocks it): {blocked}")

print(f"{len(fails)} failed" if fails else "all passed")
sys.exit(1 if fails else 0)
