# 1.3.9

- **No missing buffs in battlegrounds**: the row of buffs your group can give you no longer shows in battlegrounds or arenas, where the group is a raid too, even with the "also outside" option on.

# 1.3.8

- Missing buffs row: in a raid a blessing is only asked for while you carry none (with more paladins than blessings it asked all the time), and if the blessing you picked is already on you it offers one you lack.

# 1.3.7

- **Fixed**: Alaindia, the reagent vendor in Darnassus, was marked on the map in the Temple of the Moon; she stands by the bank.

# 1.3.6

- **One gathering reminder, not two**: with FarmGod installed and its tracking reminder on, this addon leaves that reminder to FarmGod, so Find Herbs or Find Minerals is never asked for twice. Without FarmGod, or with its reminder off, it shows here as before.

# 1.3.5

- **One click less for your XP food**: with only one kind of it in your bags, clicking the "No XP from food" reminder eats it right away, without opening the list. Its tooltip shows the food. With two kinds or more, the click opens the list to pick from, as before; if you're down to one with the list open, it closes.

# 1.3.4

- **No more false "ready again" pulses in combat when the game won't tell about the global cooldown**: casting spell after spell could still make Barkskin, Innervate and the rest pulse without being used. Now they are checked together, with Wrath (no cooldown of its own) as a yardstick: when all of them are cooling down at once it's the global cooldown; one still cooling down while the others are ready is on its own cooldown, and still pulses when it's back.

# 1.3.3

- **No more Lua errors in a group** ("Auras cannot be accessed when secret"): when a party member was fighting and you weren't, the game hides their buffs, and asking for them is an error in Forever. Now the addon checks first and leaves that member out until the fight is over.

# 1.3.2

- **No false pulses after a silence** (or a stun, or a school lockout): while it lasts the game shows every spell cooling down, and when it ended Barkskin, Innervate and the rest pulsed as if back. Now that time doesn't count; a spell that was really cooling down still pulses when it's back, even if it comes back while you're still silenced.

# 1.3.1

- **No more false "ready again" pulses in combat** (Barkskin, Innervate, Tiger's Fury and the rest): casting instant spells one after another kept the global cooldown running non-stop, and since the game hides cooldown times in a fight, that looked like those spells cooling down. Now the global cooldown is checked on its own and its time doesn't count; a spell you really cast still pulses when it's back.

# 1.3.0

- **Missing buffs row** in dungeons and raids: a small row with the buffs your group can give you and you don't have (Arcane Intellect with a mage in the group, Fortitude with a priest, Mark of the Wild with a druid, a blessing per paladin). Click one to ask for it in the group chat ("Missing Arcane Intellect"); the paladin's lets you pick the blessing to ask for, and remembers it. Your own class's buffs are left out, and nothing in combat. Drag it with Move displays; an option turns it off, another shows it outside dungeons too.

# 1.2.0

- **Reagent vendors on the world map**: the vendors who sell the reagents of the spells you know (the seeds for Rebirth, the herbs for Gift of the Wild), only your faction's, each pin with the reagent's icon. Hover one for what it has of yours and how many you carry; click it for a waypoint (TomTom's if you have it). None with Reagent Economy. An option in the reagents section turns it off. Data from QuestieDB. If you update with the game open, restart it: the addon brings a new Libs folder.

# 1.1.1

- **Group buffs (Mark of the Wild) only for who you can buff now**: a party member in another city, out of sight or out of range no longer counts, so being grouped with someone far away doesn't nag you. It looks again every couple of seconds while you're in a group (out of combat), so the reminder comes as soon as they walk up.

# 1.1.0

- **Repair at a merchant** (an option, off by default): talking to a merchant who repairs fixes everything you wear and carry with your money, and says in the chat what it cost; without enough money it says so. Only this class's addon does it, so with every ...God addon on you pay once.
- **Buy your reagents at a merchant** (an option, off by default): a merchant who sells one you spend tops you up to a handful (10 runes, 20 powders, candles or feathers, 5 seeds...), only for the spells you know and not with Reagent Economy; it buys only what your money pays for and says in the chat what it bought and spent. Works with the low reagent reminder off too.
- **Cooldown pulses**: casting several spells in a row (your buffs from the reminders, say) no longer makes spells that weren't cooling down pulse as if they had come back: a global cooldown's time no longer counts.

# 1.0.2

- The interrupt warning no longer shows for casts that can't be interrupted (a Ravager's Throw Bone, say), even in a fight, when the game keeps that from addons: the game itself hides the icon then. It also follows a cast that becomes interruptible, or stops being so.
- The interrupt warning is smaller by default (30). If you had changed its size, yours stays.

# 1.0.1

- With another class DruidGod shows nothing at all: no reminders, nothing to move (Move displays tells you it's for a druid), and no lines in the chat at merchants or when you reset your talents. The commands you type still answer. Handy if you have the whole family of addons installed: each class sees only its own.

# 1.0.0

First release, in English and Spanish:

- **Reminders above you**, a click puts them on: Mark of the Wild (an hour in Forever) and Thorns, Find Herbs or Find Minerals out in the world, your fighting form when you're in caster form in a fight, and who in your group is missing your Mark (a click casts it on them).
- **Your procs drawn around you**, small and quiet, each only once you know what gives it: Clearcasting, Eclipse with its charges, Nature's Grace, Poised, Nature's Swiftness and Innervate.
- **Your big cooldowns ready again**, big in the middle: Innervate, Rebirth, Nature's Swiftness, Tranquility, Barkskin and more, one switch each.
- **Your effects on your target** with their seconds: Moonfire, Insect Swarm, Rip, Rake, Lacerate with its stacks and more.
- **Interrupt** as a bear: your target casting, with Bash or Feral Charge ready and in reach.
- **Your mana as a bear or a cat**, with a mark where you can afford the form again; the five-second rule; the energy tick in Cat Form.
- **Shield bar** for protection potions and shields others put on you, knowing every class's shield.
- **Swing timer**, **range to your target** (with Feral Charge's reach as a bear or a cat) and an **aggro warning** in groups.
- Beside the chat: not Well Fed, reagents running low (unless you have Reagent Economy), gear wearing out and bags filling up.
- At your trainer: when the talent reset price drops.
