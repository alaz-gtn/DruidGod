local _, ns = ...

-- English first; the Spanish client overwrites what it has
local L = {
	PREFIX = "|cffff7c0aDruidGod:|r ",
	SUBTITLE = "Quality of life for druids",
	YARDS = "yd",
	METERS = "m",
	NOT_IN_COMBAT = "not in combat: try again when the fight is over.",
	UNLOCKED = "displays unlocked: drag them where you want them. /druidgod lock when you're done.",
	LOCKED = "displays locked.",
	OTHER_CLASS = "only for a druid: on this character it stays hidden.",

	-- Reminders
	REMINDERS_NAME = "Mark and Thorns",
	CLICK_CAST = "Click: cast %s on you",
	BUFFS_REPORT = "%s: %s; %s: %s.",
	BUFFS_SEEN = "buffs on you: %s",
	BUFFS_HIDDEN = "the game hides your buffs in combat: try again out of it.",
	BUFF_LEFT = "%s, %s left",
	BUFF_TIME = "%s left",
	BUFF_ON = "%s, no end",
	BUFF_NONE = "none",
	BUFF_UNKNOWN = "not seen yet",
	BUFF_NOT_KNOWN = "not learned",

	-- Food
	FOOD_NAME = "Food and reagents",
	FOOD_MISSING = "No XP from food",
	CLICK_FOOD = "Click: your XP food",
	CLICK_EAT = "Click: eat it",
	NO_XP_FOOD = "No XP food in your bags",
	WELL_FED = "Well Fed",
	FOOD_REPORT = "Well Fed: %s; XP food in your bags: %s",
	FOOD_ON = "yes",
	FOOD_OFF = "no",
	FOOD_MAX_LEVEL = "no (no XP to gain at your level)",

	-- Your fighting form
	FORM_MISSING = "Not in %s",
	FORM_REPORT = "the form you fight in: %s.",
	FORM_NONE = "none (you fight in caster form)",

	-- Ready again
	PULSE_NAME = "Ready again",

	-- Your target
	DEBUFFS_NAME = "Your effects on the target",
	DEBUFFS_WATCHING = "on your target: %s.",
	DEBUFFS_NONE = "none of your effects on the target to watch: you don't know them, or they're off.",
	INTERRUPT = "Interrupt!",
	INTERRUPT_NAME = "Interrupt",

	-- Gathering tracking
	GATHER_MISSING = "Not tracking herbs or minerals",
	GATHER_ON = "gathering tracking reminder on.",
	GATHER_OFF = "gathering tracking reminder off.",

	-- Shield bar
	SHIELD_NAME = "Shield",

	-- Mana and energy
	MANA_NAME = "Mana",
	MANA_LABEL = "MP5",
	ENERGY_NAME = "Energy tick",
	ENERGY_LOG = "%.2f: energy +%d (%.2f s into the 2-second beat)",
	ENERGY_LOG_ON = "energy log on: each gain goes to the chat. /druidgod energylog again to stop it.",
	ENERGY_LOG_OFF = "energy log off.",

	-- Procs
	PROCS_NAME = "Procs",
	PROCS_WATCHING = "%s: watching spells %s.",
	PROCS_NOT_READY = "%s isn't set up yet: the addon builds it out of combat.",
	PROCS_NOT_KNOWN = "%s: you don't know %s, so it stays hidden.",
	PROCS_REFUSED = "the game didn't take the animations for %s, so it won't show.",

	-- Swing timer
	SWING_NAME = "Swing timer",

	-- Range
	RANGE = {
		melee = "Melee",
		ranged = "In range",
		far = "Max range",
		out = "Out of range",
		hit = "In reach",
		charge = "Charge",
		approach = "Close in",
	},
	FERAL_CHARGE_CAT = "Feral Charge (Cat)", -- as the game names it
	RANGE_NO_TARGET = "no target.",
	RANGE_REPORT = "%s at %d-%d yd; %s reaches %d yd and says %s.",
	RANGE_CHARGE = "%s says %s.",
	RANGE_STEPS = "range checks: ",
	RANGE_LOADING = "(some range items not loaded yet)",
	RANGE_YES = "yes",
	RANGE_NO = "no",
	UNITS_SET = "range in %s.",
	THREAT = "AGGRO %d%%",
	THREAT_PULLED = "YOU HAVE AGGRO!",
	THREAT_NAME = "Aggro",

	-- Talent reset price, under the class trainer's window
	SEC_RESPEC = "Class trainer",
	OPT_RESPEC = "When the talent reset price drops, under your trainer's window",
	RESPEC_HINT = "Blizzard doesn't publish it: players report a step up with each reset (1, 5, 10, then 5 g more up to 50 g) and a step down for each week since the last one. The price the trainer asks is the real one.",
	RESPEC_TITLE = "Talent reset",
	RESPEC_CLASS = "Class talents",
	RESPEC_LEGACY = "Legacy talents",
	RESPEC_LAST = "Last one %s ago, for %s",
	RESPEC_NOW = "Now: %s",
	RESPEC_NOW_ABOUT = "Now: about %s",
	RESPEC_DROPS = "Drops to %s %s (in %s)",
	RESPEC_LOWEST = "It's at its lowest",
	RESPEC_ASKED = "The trainer asked %s, %s ago",
	RESPEC_UNKNOWN = "%s doesn't know when you last reset yet: it writes it down the next time you pay for one.",
	RESPEC_TODAY = "today at %s",
	RESPEC_TOMORROW = "tomorrow at %s",
	RESPEC_ON = "on %s at %s",
	RESPEC_WEEKDAYS = { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" },
	RESPEC_MINUTES = "%d min",
	RESPEC_HOURS = "%d h",
	RESPEC_DAYS = "%d days",

	-- Options
	TAB_BUFFS = "Reminders",
	TAB_MANA = "Mana & energy",
	TAB_PROCS = "Procs",
	TAB_SWING = "Swing timer",
	TAB_RANGE = "Range",
	TAB_THREAT = "Aggro",
	SEC_BUFFS = "Your buffs",
	OPT_REMINDERS_ON = "Remind me of the buffs I'm missing",
	OPT_MARK = "%s (or %s)",
	OPT_WARN_TIME = "Warn before it ends (minutes)",
	OPT_IN_COMBAT = "Also in combat",
	OPT_CLICK = "Click a reminder to cast it on me (out of combat)",
	REMINDERS_HINT = "In Forever the Mark lasts an hour and Thorns ten minutes. Grey while it's missing, in colour with its time in its last minutes. Out of combat the addon reads your buffs; in a fight Forever hides them, so a Mark or Thorns you cast then is taken as being on you.",
	SEC_FORM = "Your fighting form",
	OPT_FORM = "Remind me of my form when I fight in caster form",
	OPT_FORM_CHOICE = "Which form",
	FORM_AUTO = "The one I spent my last fight in",
	FORM_HINT = "In a fight after 2 seconds in caster form (a quick heal doesn't count), or with an enemy targeted before the pull; a click takes the form, out of combat. With the one of your last fight, a healer who fights in caster form gets no reminder.",
	SEC_FOOD = "Food",
	OPT_FOOD_ON = "A small reminder when I'm not Well Fed (+5% XP from kills)",
	SEC_GROUP = "Group, gear and bags",
	OPT_GROUP_BUFFS = "In a group, who is missing your %s (a click casts it on them)",
	OPT_REPAIR = "Remind me when my gear wears out or my bags fill up",
	OPT_REPAIR_LOW = "Gear under (%)",
	OPT_REPAIR_BAGS = "Free bag slots, at most",
	GROUP_HINT = "Out of combat. The group's goes in the row with your reminders, with how many lack it; a click casts it on the first of them in range, and the next click on the next. Gear and bags go beside the chat, and a merchant who repairs says in the chat how worn your gear is.",
	SEC_REAGENTS = "Reagents",
	OPT_REAGENTS = "Remind me when my reagents run low (seeds for Rebirth, berries or thornroot for Gift of the Wild), unless I have %s",
	SEC_GATHER = "Gathering tracking",
	OPT_GATHER = "Herbalism or Mining: remind me to turn on %s or %s out in the world",
	SEC_SHIELD = "Shields",
	OPT_SHIELD = "A bar with what's left of a shield on me: a protection potion, or one someone else put on me",
	OPT_SHIELD_POTIONS = "Protection potions, in their school's colour",
	OPT_SHIELD_TEXT = "Show how much it still absorbs",
	OPT_SHIELD_TIME = "Show the time it has left",
	OPT_SHIELD_ICON = "The shield's icon beside it",
	OPT_SHIELD_COLOR_OF = "Colour of %s",
	OPT_SHIELD_COLOR = "Colour of any other shield",
	SHIELD_HINT = "Druids have no shield of their own in Forever: this is for the protection potions (each absorbs one school's damage for 2 minutes) and the shields others put on you, like a priest's Power Word: Shield, which the addon tells out of combat. It knows every class's shield, each in its own colour. The game only gives the total of every shield on you: with two at once the bar shows both, in the colour of the last one.",
	SEC_FORM_MANA = "Your mana as a bear or a cat",
	OPT_FORM_MANA = "A bar with my mana while I'm a bear or a cat",
	OPT_FORM_COST = "A mark where I have enough to take the form again",
	OPT_FORM_TEXT = "Show the number",
	OPT_FORM_COLOR = "Its colour",
	FORM_MANA_HINT = "As a bear or a cat the game shows your rage or energy, not your mana. In Forever each shape costs over half your base mana: the white mark is what taking this form again costs, and it turns red while you can't afford it. In a fight Forever may hide your mana; the bar still shows it, as the game fills it in itself.",
	SEC_MANA = "The five-second rule",
	OPT_MANA = "A bar for the five-second rule: when my mana comes back",
	OPT_ONLY_COMBAT = "Only in combat",
	OPT_MANA_TEXT = "Show the seconds left, and what each tick gives",
	OPT_MANA_TICKS = "Then fill it up to each tick (every 2 seconds)",
	OPT_MANA_LABEL = "MP5 beside it: grey while waiting, green while it comes back",
	OPT_MANA_WAIT_COLOR = "Its colour while you wait",
	OPT_MANA_REGEN_COLOR = "Its colour while your mana comes back",
	OPT_WIDTH = "Width",
	OPT_HEIGHT = "Height",
	MANA_HINT = "A spell that costs mana (a shapeshift too) stops your Spirit regen for 5 seconds, and each one starts them again. Grey: waiting. Blue: your mana is coming back. It hides at full mana. Both mana bars move together with the Move displays button, and the width and height are for both.",
	SEC_ENERGY = "Energy tick",
	OPT_ENERGY = "In Cat Form, a bar up to the next energy tick",
	OPT_ENERGY_FULL = "Hide it at full energy",
	OPT_ENERGY_TEXT = "Show the seconds to the next tick",
	OPT_ENERGY_COLOR = "Its colour",
	ENERGY_HINT = "In Classic your energy comes back in ticks every 2 seconds, whatever you do. The ticks are read from your energy going up on that beat; a jump off it (taking the form, Tiger's Fury) doesn't move it. Not checked in Forever yet: /druidgod energylog writes each gain in the chat, to see its rhythm.",
	OPT_PROC_CLEARCASTING = "Leaves rising around me while %s is up",
	OPT_PROC_ECLIPSE = "A moon over my head while %s is up, with its charges",
	OPT_PROC_GRACE = "Golden rays at my feet while %s is up",
	OPT_PROC_POISED = "Claw marks at my feet while %s is up",
	OPT_PROC_SWIFTNESS = "A green swirl round me while %s is up",
	OPT_PROC_INNERVATE = "Blue motes rising through me while %s is on me",
	PROC_NEEDS_CLEARCASTING = "Needs %s, which Forever teaches at your trainer from level 20. Moonkin Form doubles its chance.",
	PROC_NEEDS_ECLIPSE = "Needs the Balance talent %s.",
	PROC_NEEDS_GRACE = "Needs the Balance talent %s.",
	PROC_NEEDS_POISED = "Needs %s, trained at level 32. In Cat Form, at full energy and out of combat; it lasts until your next ability.",
	PROC_NEEDS_SWIFTNESS = "Needs the Restoration talent %s. It lasts until your next Nature spell.",
	PROC_NEEDS_INNERVATE = "Needs %s, trained at level 40: yours on yourself, another druid's, or with the Balance talent Dreamstate when you cast it on someone else.",
	OPT_PROC_COLOR = "Its colour",
	OPT_PROC_TEST = "See how it looks",
	TRY = "Try it",
	SEC_PROCS_LOOK = "Size and place",
	SEC_PULSE = "Ready again",
	OPT_PULSE = "The icon big in the middle each time one of these is ready again",
	OPT_PULSE_ALPHA = "Strength (%)",
	OPT_PULSE_COLOR = "Colour of the shine behind it",
	OPT_PULSE_TEST = "See it",
	PULSE_HINT = "Only the ones you know. It pops up and fades in under a second. In combat Forever hides how long a cooldown has left, but not whether it's running, so it shows in fights too; the global cooldown doesn't count. Drag it with Move displays.",
	TAB_TARGET = "Target",
	SEC_DEBUFFS = "Your effects on your target",
	OPT_DEBUFFS = "A row of small icons with my effects on my target and their seconds",
	DEBUFFS_HINT = "Only yours, and only the ones you know. The game itself shows them, with their seconds and Lacerate's stacks, so they work in combat; changes made in a fight wait until it's over. They sit where you put them with Move displays: what the game draws can't be moved in a fight, so it couldn't follow the nameplate when you switch targets.",
	SEC_INTERRUPT = "Interrupt",
	OPT_INTERRUPT = "As a bear, warn me when my target casts and Bash or Feral Charge is ready and in reach",
	INTERRUPT_HINT = "Beside the target's nameplate (where you put it when it has none). Bash in melee, Feral Charge from 8 to 25 yards. A cat or a caster has no interrupt. Whether the target is casting comes from what the game never hides; whether that cast can be interrupted may be hidden in a fight, and then it warns anyway.",
	OPT_PROCS_SIZE = "Size (%)",
	OPT_PROCS_X = "Left or right",
	OPT_PROCS_Y = "Down or up",
	OPT_PROCS_GAP = "Space between the two sides of the leaves",
	OPT_PROCS_ALPHA = "Strength of the burst as it procs (%)",
	OPT_PROCS_CALM = "Strength afterwards, while it lasts (%)",
	OPT_PROCS_TIMER = "The seconds they have left",
	OPT_PROCS_TIMER_SIZE = "Size of the numbers",
	OPT_PROCS_TEST = "See them all",
	PROCS_HINT = "Each one only shows once you know what gives it, so each build sees its own. The game itself shows them, so they work in combat too; changes made in a fight wait until it's over. You can also drag them with the Move displays button.",
	SEC_SWING = "Swing timer",
	OPT_SWING_ON = "A bar for my melee swings",
	OPT_SWING_FORMS = "Only as a bear or a cat",
	OPT_SWING_BLIZZARD = "Hide the game's own swing timer",
	OPT_SWING_TIME = "Show the seconds to the next swing",
	OPT_SWING_ICON = "My form's icon (or my weapon's) beside it",
	OPT_SWING_COLOR = "Its colour",
	OPT_SWING_TEST = "See how it looks",
	SWING_HINT = "It shows while you attack and goes a moment after you stop; grey while your target is out of reach. Forever tells addons each swing itself, so it works in combat too.",
	SEC_DISTANCE = "Distance",
	OPT_RANGE_ON = "Show the range to your target",
	OPT_SHOW_STATE = "Show the state under the number",
	OPT_FAR = "Glow in the last 5 yards of your reach",
	OPT_RANGE_SPELL = "Spell that measures it",
	RANGE_SPELL_AUTO = "The last one you cast",
	SEC_LOOK = "Look",
	OPT_DISPLAY = "Show",
	DISPLAY = { number = "One number (32 yd)", bracket = "Between two checks (30-35 yd)" },
	OPT_UNITS = "Units",
	UNITS = { yards = "Yards", meters = "Metres" },
	OPT_FONT = "Font",
	FONTS = { fredoka = "Fredoka", changa = "Changa", game = "The game's" },
	OPT_STYLE = "Style",
	STYLE = { text = "Number", icon = "Colour square", both = "Both" },
	OPT_POSITION = "Where",
	POSITION = { plate = "On the target's nameplate", free = "Where I put it" },
	OPT_PLATE_SIDE = "Side of the nameplate",
	PLATE_SIDE = { top = "Above", bottom = "Below", left = "Left", right = "Right" },
	OPT_PLATE_GAP = "Distance from the nameplate",
	OPT_SIZE = "Size",
	PREVIEW_HINT = "Click a state to change its colour",
	PREVIEW_CASTER = "Caster form",
	PREVIEW_FERAL = "Bear or cat",
	SEC_THREAT = "Aggro in groups",
	OPT_THREAT = "Warn me before I pull aggro off the tank",
	OPT_THREAT_PCT = "From (% of the tank's threat)",
	THREAT_HINT = "Solo you always have the aggro, so this only shows in a group. Never as a bear: then the aggro is yours to keep.",
	UNLOCK = "Move displays",
	LOCK = "Lock displays",
	OPT_MINIMAP_BUTTON = "Minimap button",

	-- Minimap button
	TIP_LEFT = "Left click: options",
	TIP_RIGHT_UNLOCK = "Right click: move the displays",
	TIP_RIGHT_LOCK = "Right click: lock the displays",
	TIP_DRAG = "Drag: move this button",

	HELP = {
		"|cffff7c0aDruidGod|r commands:",
		"  /druidgod  - options (or click the minimap button)",
		"  /druidgod unlock | lock  - move the displays",
		"  /druidgod buffs  - what the addon sees of your buffs and your XP food",
		"  /druidgod procs  - try the procs and see what each one watches",
		"  /druidgod swing  - try the swing timer",
		"  /druidgod range  - what each range check says about your target",
		"  /druidgod meters | yards  - the range in metres or yards",
		"  /druidgod energylog  - each energy gain in the chat, to check the tick",
		"  /druidgod respec  - when the talent reset price drops",
		"  /druidgod gather  - turn on or off the reminder for Find Herbs or Find Minerals (Herbalism or Mining)",
		"  /druidgod pulse  - try the pulse for a cooldown ready again",
		"  /druidgod debuffs  - which of your effects on the target it watches",
		"  /druidgod button  - show or hide the minimap button",
	},
}

if GetLocale() == "esES" or GetLocale() == "esMX" then
	L.SUBTITLE = "Mejoras para druidas"
	L.NOT_IN_COMBAT = "no en combate: vuelve a probar cuando acabe la pelea."
	L.UNLOCKED = "avisos desbloqueados: arrástralos donde quieras. /druida bloquear cuando acabes."
	L.LOCKED = "avisos bloqueados."
	L.OTHER_CLASS = "solo para un druida: en este personaje no se muestra."

	L.REMINDERS_NAME = "Marca y Espinas"
	L.CLICK_CAST = "Clic: lanzarte %s"
	L.BUFFS_SEEN = "bufos que llevas: %s"
	L.BUFFS_HIDDEN = "el juego esconde tus bufos en combate: vuelve a probar fuera de él."
	L.BUFF_LEFT = "%s, le quedan %s"
	L.BUFF_TIME = "le quedan %s"
	L.BUFF_ON = "%s, sin final"
	L.BUFF_NONE = "nada"
	L.BUFF_UNKNOWN = "aún sin ver"
	L.BUFF_NOT_KNOWN = "sin aprender"

	L.FOOD_NAME = "Comida y reactivos"
	L.FOOD_MISSING = "Sin exp de comida"
	L.CLICK_FOOD = "Clic: tu comida de exp"
	L.CLICK_EAT = "Clic: comerla"
	L.NO_XP_FOOD = "No llevas comida de exp"
	L.WELL_FED = "Bien alimentado"
	L.FOOD_REPORT = "Bien alimentado: %s; comida de exp en tus bolsas: %s"
	L.FOOD_ON = "sí"
	L.FOOD_OFF = "no"
	L.FOOD_MAX_LEVEL = "no (a tu nivel ya no ganas experiencia)"

	L.FORM_MISSING = "Sin %s"
	L.FORM_REPORT = "la forma en la que peleas: %s."
	L.FORM_NONE = "ninguna (peleas en forma humanoide)"

	L.PULSE_NAME = "Listo otra vez"

	L.DEBUFFS_NAME = "Tus efectos en el objetivo"
	L.DEBUFFS_WATCHING = "en tu objetivo: %s."
	L.DEBUFFS_NONE = "ninguno de tus efectos en el objetivo que vigilar: no los conoces o están quitados."
	L.INTERRUPT = "¡Interrumpe!"
	L.INTERRUPT_NAME = "Interrupción"

	L.GATHER_MISSING = "Sin rastrear hierbas ni minerales"
	L.GATHER_ON = "aviso de rastreo de recolección activado."
	L.GATHER_OFF = "aviso de rastreo de recolección desactivado."

	L.SHIELD_NAME = "Escudo"

	L.MANA_NAME = "Maná"
	L.ENERGY_NAME = "Tick de energía"
	L.ENERGY_LOG = "%.2f: energía +%d (a %.2f s del ritmo de 2 segundos)"
	L.ENERGY_LOG_ON = "registro de energía activado: cada subida sale en el chat. /druida energia otra vez para pararlo."
	L.ENERGY_LOG_OFF = "registro de energía desactivado."

	L.PROCS_NAME = "Procs"
	L.PROCS_WATCHING = "%s: vigilando los hechizos %s."
	L.PROCS_NOT_READY = "%s aún no está montado: el addon lo monta fuera de combate."
	L.PROCS_NOT_KNOWN = "%s: no conoces %s, así que no sale."
	L.PROCS_REFUSED = "el juego no aceptó las animaciones de %s, así que no saldrá."

	L.SWING_NAME = "Barra de golpe"

	L.RANGE = {
		melee = "Cuerpo a cuerpo",
		ranged = "A distancia",
		far = "Al límite",
		out = "Fuera de alcance",
		hit = "Al alcance",
		charge = "Carga",
		approach = "Acércate",
	}
	L.FERAL_CHARGE_CAT = "Carga feral (felino)"
	L.RANGE_NO_TARGET = "no tienes objetivo."
	L.RANGE_REPORT = "%s a %d-%d yd; %s llega a %d yd y dice %s."
	L.RANGE_CHARGE = "%s dice %s."
	L.RANGE_STEPS = "comprobaciones: "
	L.RANGE_LOADING = "(faltan por cargar algunos objetos de distancia)"
	L.RANGE_YES = "sí"
	L.RANGE_NO = "no"
	L.UNITS_SET = "distancia en %s."
	L.THREAT = "AGRO %d%%"
	L.THREAT_PULLED = "¡TIENES EL AGRO!"
	L.THREAT_NAME = "Agro"

	L.SEC_RESPEC = "Instructor de clase"
	L.OPT_RESPEC = "Cuándo baja el precio de reiniciar talentos, bajo la ventana del instructor"
	L.RESPEC_HINT = "Blizzard no lo publica: los jugadores cuentan que sube un escalón con cada reinicio (1, 5, 10 y luego 5 g más hasta 50 g) y baja uno por cada semana desde el último. El precio que pide el instructor es el real."
	L.RESPEC_TITLE = "Reinicio de talentos"
	L.RESPEC_CLASS = "Talentos de clase"
	L.RESPEC_LEGACY = "Talentos de legado"
	L.RESPEC_LAST = "El último, hace %s, por %s"
	L.RESPEC_NOW = "Ahora: %s"
	L.RESPEC_NOW_ABOUT = "Ahora: unos %s"
	L.RESPEC_DROPS = "Baja a %s %s (en %s)"
	L.RESPEC_LOWEST = "Ya está en lo más bajo"
	L.RESPEC_ASKED = "El instructor te pidió %s hace %s"
	L.RESPEC_UNKNOWN = "%s aún no sabe cuándo reiniciaste por última vez: lo apunta la próxima vez que pagues uno."
	L.RESPEC_TODAY = "hoy a las %s"
	L.RESPEC_TOMORROW = "mañana a las %s"
	L.RESPEC_ON = "el %s a las %s"
	L.RESPEC_WEEKDAYS = { "domingo", "lunes", "martes", "miércoles", "jueves", "viernes", "sábado" }
	L.RESPEC_MINUTES = "%d min"
	L.RESPEC_HOURS = "%d h"
	L.RESPEC_DAYS = "%d días"

	L.TAB_BUFFS = "Recordatorios"
	L.TAB_MANA = "Maná y energía"
	L.TAB_PROCS = "Procs"
	L.TAB_SWING = "Barra de golpe"
	L.TAB_RANGE = "Distancia"
	L.TAB_THREAT = "Agro"
	L.SEC_BUFFS = "Tus bufos"
	L.OPT_REMINDERS_ON = "Recordarme los bufos que me faltan"
	L.OPT_MARK = "%s (o %s)"
	L.OPT_WARN_TIME = "Avisar antes de que se acabe (minutos)"
	L.OPT_IN_COMBAT = "También en combate"
	L.OPT_CLICK = "Hacer clic en un recordatorio para lanzármelo (fuera de combate)"
	L.REMINDERS_HINT = "En Forever la Marca dura una hora y Espinas diez minutos. En gris cuando te falta y en color, con lo que le queda, en sus últimos minutos. Fuera de combate el addon lee tus bufos; en combate Forever los esconde, así que una Marca o unas Espinas que lances entonces se dan por puestas en ti."
	L.SEC_FORM = "Tu forma de pelea"
	L.OPT_FORM = "Recordarme mi forma cuando peleo en forma humanoide"
	L.OPT_FORM_CHOICE = "Qué forma"
	L.FORM_AUTO = "En la que pasé mi última pelea"
	L.FORM_HINT = "En combate tras 2 segundos en forma humanoide (una cura rápida no cuenta), o con un enemigo seleccionado antes de tirar; un clic toma la forma, fuera de combate. Con la de tu última pelea, un sanador que pelea en forma humanoide no recibe el aviso."
	L.SEC_FOOD = "Comida"
	L.OPT_FOOD_ON = "Un aviso pequeño cuando no llevo Bien alimentado (+5% de exp por muerte)"
	L.SEC_GROUP = "Grupo, equipo y bolsas"
	L.OPT_GROUP_BUFFS = "En grupo, quién no tiene tu %s (con un clic se lo lanzas)"
	L.OPT_REPAIR = "Avisarme cuando se me gaste el equipo o se me llenen las bolsas"
	L.OPT_REPAIR_LOW = "Equipo por debajo de (%)"
	L.OPT_REPAIR_BAGS = "Huecos libres en las bolsas, como mucho"
	L.GROUP_HINT = "Fuera de combate. El del grupo va en la fila de tus avisos, con cuántos no lo tienen; un clic se lo lanza al primero de ellos que esté a tiro, y el siguiente clic al siguiente. El equipo y las bolsas van junto al chat, y un vendedor que repara dice en el chat cómo está tu equipo."
	L.SEC_REAGENTS = "Reactivos"
	L.OPT_REAGENTS = "Avisarme cuando me queden pocos reactivos (semillas para Renacer, bayas o raíz de espina salvaje para Regalo de lo salvaje), salvo si tengo %s"
	L.SEC_GATHER = "Rastreo de recolección"
	L.OPT_GATHER = "Herboristería o Minería: recordarme poner %s o %s fuera de mazmorras"
	L.SEC_SHIELD = "Escudos"
	L.OPT_SHIELD = "Una barra con lo que le queda a un escudo que llevo: una poción de protección o uno que me ponga otro"
	L.OPT_SHIELD_POTIONS = "Las pociones de protección, del color de su escuela"
	L.OPT_SHIELD_TEXT = "Mostrar cuánto absorbe todavía"
	L.OPT_SHIELD_TIME = "Mostrar el tiempo que le queda"
	L.OPT_SHIELD_ICON = "El icono del escudo al lado"
	L.OPT_SHIELD_COLOR_OF = "Color de %s"
	L.OPT_SHIELD_COLOR = "Color de cualquier otro escudo"
	L.SHIELD_HINT = "El druida no tiene escudos propios en Forever: esto es para las pociones de protección (cada una absorbe el daño de una escuela durante 2 minutos) y los escudos que te ponen otros, como el Palabra de poder: escudo de un sacerdote, que el addon reconoce fuera de combate. Reconoce los escudos de todas las clases, cada uno con su color. El juego solo da el total de todos los escudos que llevas: con dos a la vez la barra muestra los dos, del color del último."
	L.SEC_FORM_MANA = "Tu maná en forma de oso o felino"
	L.OPT_FORM_MANA = "Una barra con mi maná mientras soy oso o felino"
	L.OPT_FORM_COST = "Una marca donde me llega para volver a tomar la forma"
	L.OPT_FORM_TEXT = "Mostrar el número"
	L.OPT_FORM_COLOR = "Su color"
	L.FORM_MANA_HINT = "En forma de oso o felino el juego enseña tu ira o tu energía, no tu maná. En Forever cada forma cuesta más de la mitad de tu maná base: la marca blanca es lo que cuesta volver a tomar esta forma, y se pone roja mientras no te llega. En combate Forever puede esconder tu maná; la barra lo sigue enseñando, porque la rellena el propio juego."
	L.SEC_MANA = "La regla de los 5 segundos"
	L.OPT_MANA = "Una barra para la regla de los 5 segundos: cuándo vuelve mi maná"
	L.OPT_ONLY_COMBAT = "Solo en combate"
	L.OPT_MANA_TEXT = "Mostrar los segundos que faltan y lo que da cada tick"
	L.OPT_MANA_TICKS = "Después, llenarla hasta cada tick (cada 2 segundos)"
	L.OPT_MANA_LABEL = "MP5 al lado: gris mientras esperas, verde mientras vuelve"
	L.OPT_MANA_WAIT_COLOR = "Su color mientras esperas"
	L.OPT_MANA_REGEN_COLOR = "Su color mientras vuelve el maná"
	L.OPT_WIDTH = "Ancho"
	L.OPT_HEIGHT = "Alto"
	L.MANA_HINT = "Un hechizo que gasta maná (también cambiar de forma) corta la regeneración del Espíritu 5 segundos, y cada uno los vuelve a empezar. Gris: esperando. Azul: el maná vuelve. Se esconde con el maná lleno. Las dos barras de maná se mueven juntas con el botón Mover avisos, y el ancho y el alto son para las dos."
	L.SEC_ENERGY = "Tick de energía"
	L.OPT_ENERGY = "En forma felina, una barra hasta el próximo tick de energía"
	L.OPT_ENERGY_FULL = "Esconderla con la energía llena"
	L.OPT_ENERGY_TEXT = "Mostrar los segundos hasta el próximo tick"
	L.OPT_ENERGY_COLOR = "Su color"
	L.ENERGY_HINT = "En Classic la energía vuelve a golpes cada 2 segundos, hagas lo que hagas. Los ticks se leen de las subidas de energía que caen en ese ritmo; un salto fuera de él (tomar la forma, Furia del tigre) no lo mueve. Aún sin comprobar en Forever: /druida energia escribe cada subida en el chat, para ver su ritmo."
	L.OPT_PROC_CLEARCASTING = "Hojas subiendo a mi alrededor mientras dure %s"
	L.OPT_PROC_ECLIPSE = "Una luna sobre mi cabeza mientras dure %s, con sus cargas"
	L.OPT_PROC_GRACE = "Rayos dorados a mis pies mientras dure %s"
	L.OPT_PROC_POISED = "Zarpazos a mis pies mientras dure %s"
	L.OPT_PROC_SWIFTNESS = "Un remolino verde a mi alrededor mientras dure %s"
	L.OPT_PROC_INNERVATE = "Chispas azules subiendo mientras llevo %s"
	L.PROC_NEEDS_CLEARCASTING = "Necesita %s, que en Forever se aprende en el instructor desde el nivel 20. En forma de lechúcico salta el doble."
	L.PROC_NEEDS_ECLIPSE = "Necesita el talento de Equilibrio %s."
	L.PROC_NEEDS_GRACE = "Necesita el talento de Equilibrio %s."
	L.PROC_NEEDS_POISED = "Necesita %s, que se aprende a nivel 32. En forma felina, con la energía llena y fuera de combate; dura hasta tu siguiente habilidad."
	L.PROC_NEEDS_SWIFTNESS = "Necesita el talento de Restauración %s. Dura hasta tu siguiente hechizo de naturaleza."
	L.PROC_NEEDS_INNERVATE = "Necesita %s, que se aprende a nivel 40: el tuyo sobre ti, el de otro druida, o con el talento de Equilibrio Estado onírico cuando se lo lanzas a otro."
	L.OPT_PROC_COLOR = "Su color"
	L.OPT_PROC_TEST = "Ver cómo queda"
	L.TRY = "Probar"
	L.SEC_PROCS_LOOK = "Tamaño y sitio"
	L.SEC_PULSE = "Listo otra vez"
	L.OPT_PULSE = "El icono en grande en el centro cada vez que uno de estos vuelve a estar listo"
	L.OPT_PULSE_ALPHA = "Intensidad (%)"
	L.OPT_PULSE_COLOR = "Color del destello de detrás"
	L.OPT_PULSE_TEST = "Verlo"
	L.PULSE_HINT = "Solo los que conoces. Aparece de golpe y se desvanece en menos de un segundo. En combate Forever esconde cuánto le falta a un hechizo, pero no si está en reutilización, así que también sale en las peleas; la reutilización global no cuenta. Arrástralo con Mover avisos."
	L.TAB_TARGET = "Objetivo"
	L.SEC_DEBUFFS = "Tus efectos en el objetivo"
	L.OPT_DEBUFFS = "Una fila de iconos pequeños con mis efectos en mi objetivo y sus segundos"
	L.DEBUFFS_HINT = "Solo los tuyos, y solo de lo que conoces. Los muestra el propio juego, con sus segundos y las acumulaciones de Lacerar, así que salen en combate; lo que cambies en una pelea se aplica al acabar. Van donde los pongas con Mover avisos: lo que dibuja el juego no se puede mover en combate, así que no podría seguir a la placa al cambiar de objetivo."
	L.SEC_INTERRUPT = "Interrupción"
	L.OPT_INTERRUPT = "En forma de oso, avisarme cuando mi objetivo lanza algo y tengo Azote o Carga feral listos y a tiro"
	L.INTERRUPT_HINT = "Junto a la placa del objetivo (donde lo pongas si no tiene). Azote cuerpo a cuerpo y Carga feral de 8 a 25 yardas. En felino o en forma humanoide no hay interrupción. Que el objetivo está lanzando sale de lo que el juego nunca esconde; si ese hechizo se puede interrumpir puede ir oculto en combate, y entonces avisa igual."
	L.OPT_PROCS_SIZE = "Tamaño (%)"
	L.OPT_PROCS_X = "Izquierda o derecha"
	L.OPT_PROCS_Y = "Abajo o arriba"
	L.OPT_PROCS_GAP = "Separación entre los dos lados de las hojas"
	L.OPT_PROCS_ALPHA = "Intensidad al salir (%)"
	L.OPT_PROCS_CALM = "Intensidad después, mientras dura (%)"
	L.OPT_PROCS_TIMER = "Los segundos que les quedan"
	L.OPT_PROCS_TIMER_SIZE = "Tamaño de los números"
	L.OPT_PROCS_TEST = "Verlos todos"
	L.PROCS_HINT = "Cada uno solo sale cuando conoces lo que lo da, así que cada build ve los suyos. Los muestra el propio juego, así que también salen en combate; lo que cambies en una pelea se aplica al acabar. También puedes arrastrarlos con el botón Mover avisos."
	L.SEC_SWING = "Barra de golpe"
	L.OPT_SWING_ON = "Una barra para mis golpes cuerpo a cuerpo"
	L.OPT_SWING_FORMS = "Solo en forma de oso o felino"
	L.OPT_SWING_BLIZZARD = "Ocultar la barra de golpe del juego"
	L.OPT_SWING_TIME = "Mostrar los segundos hasta el siguiente golpe"
	L.OPT_SWING_ICON = "El icono de mi forma (o de mi arma) al lado"
	L.OPT_SWING_COLOR = "Su color"
	L.OPT_SWING_TEST = "Ver cómo queda"
	L.SWING_HINT = "Sale mientras atacas y se va un momento después de parar; gris mientras tu objetivo está fuera de alcance. Forever avisa a los addons de cada golpe, así que también funciona en combate."
	L.SEC_DISTANCE = "Distancia"
	L.OPT_RANGE_ON = "Mostrar la distancia a tu objetivo"
	L.OPT_SHOW_STATE = "Mostrar el estado debajo del número"
	L.OPT_FAR = "Brillar en las últimas 5 yardas de tu alcance"
	L.OPT_RANGE_SPELL = "Hechizo que la mide"
	L.RANGE_SPELL_AUTO = "El último que lanzaste"
	L.SEC_LOOK = "Aspecto"
	L.OPT_DISPLAY = "Mostrar"
	L.DISPLAY = { number = "Un número (32 yd)", bracket = "Entre dos comprobaciones (30-35 yd)" }
	L.OPT_UNITS = "Unidades"
	L.UNITS = { yards = "Yardas", meters = "Metros" }
	L.OPT_FONT = "Letra"
	L.FONTS = { fredoka = "Fredoka", changa = "Changa", game = "La del juego" }
	L.OPT_STYLE = "Estilo"
	L.STYLE = { text = "Número", icon = "Cuadrado de color", both = "Los dos" }
	L.OPT_POSITION = "Dónde"
	L.POSITION = { plate = "En la placa del objetivo", free = "Donde yo la ponga" }
	L.OPT_PLATE_SIDE = "Lado de la placa"
	L.PLATE_SIDE = { top = "Encima", bottom = "Debajo", left = "Izquierda", right = "Derecha" }
	L.OPT_PLATE_GAP = "Separación de la placa"
	L.OPT_SIZE = "Tamaño"
	L.PREVIEW_HINT = "Haz clic en un estado para cambiar su color"
	L.PREVIEW_CASTER = "Forma humanoide"
	L.PREVIEW_FERAL = "Oso o felino"
	L.SEC_THREAT = "Agro en grupo"
	L.OPT_THREAT = "Avisarme antes de quitarle el agro al tanque"
	L.OPT_THREAT_PCT = "Desde (% de la amenaza del tanque)"
	L.THREAT_HINT = "Solo siempre tienes tú el agro, así que esto solo sale en grupo. Nunca en forma de oso: entonces el agro es tuyo."
	L.UNLOCK = "Mover avisos"
	L.LOCK = "Bloquear avisos"
	L.OPT_MINIMAP_BUTTON = "Botón del minimapa"

	L.TIP_LEFT = "Clic izquierdo: opciones"
	L.TIP_RIGHT_UNLOCK = "Clic derecho: mover los avisos"
	L.TIP_RIGHT_LOCK = "Clic derecho: bloquear los avisos"
	L.TIP_DRAG = "Arrastrar: mover este botón"

	L.HELP = {
		"Comandos de |cffff7c0aDruidGod|r (/druidgod o /druida):",
		"  /druida  - opciones (o clic en el botón del minimapa)",
		"  /druida desbloquear | bloquear  - mover los avisos",
		"  /druida bufos  - lo que el addon ve de tus bufos y tu comida de exp",
		"  /druida procs  - probar los procs y ver qué vigila cada uno",
		"  /druida golpes  - probar la barra de golpe",
		"  /druida rango  - qué dice cada comprobación de distancia de tu objetivo",
		"  /druida metros | yardas  - la distancia en metros o en yardas",
		"  /druida energia  - cada subida de energía en el chat, para comprobar el tick",
		"  /druida talentos  - cuándo baja el precio de reiniciar talentos",
		"  /druida recoleccion  - activar o quitar el aviso de Buscar hierbas o Buscar minerales (Herboristería o Minería)",
		"  /druida listo  - probar el aviso de un cooldown que vuelve",
		"  /druida dots  - qué efectos tuyos en el objetivo vigila",
		"  /druida boton  - mostrar u ocultar el botón del minimapa",
	}
end

ns.L = L
