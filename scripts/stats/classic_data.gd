class_name ClassicData
extends RefCounted
## Classic WoW (patch 1.12) player tables and class constants.
## See data/classic/SOURCE.md for where the numbers come from.

## SPELLSWORD, FALCONER, GRAVECALLER and LANTERNBEARER are the game's own
## classes (no classic one has their numbers: classic 1.12 never used 6 or
## 10, and its stop at 11; mods' classes take numbers from 14,
## Mods.CLASS_NUMBERS_FROM).
enum CharClass { WARRIOR = 1, PALADIN = 2, HUNTER = 3, ROGUE = 4, PRIEST = 5, FALCONER = 6, SHAMAN = 7, MAGE = 8, WARLOCK = 9, SPELLSWORD = 10, DRUID = 11, GRAVECALLER = 12, LANTERNBEARER = 13 }
enum Race { HUMAN = 1, ORC = 2, DWARF = 3, NIGHT_ELF = 4, UNDEAD = 5, TAUREN = 6, GNOME = 7, TROLL = 8 }
enum Stat { STRENGTH, AGILITY, STAMINA, INTELLECT, SPIRIT }

static var MAX_LEVEL := 60
const TABLES_PATH := "res://data/classic/player_tables.json"
const CHARACTERS_PATH := "res://data/classic/characters.json"
## The game's own classes' data (tools/class_designs/build_class_data.py), in
## spells.json's shape plus their player tables and starting kits: SpellDB
## and ClassicData merge it over the classic data.
const CLASS_FILES := ["res://data/classes/spellsword.json", "res://data/classes/falconer.json", "res://data/classes/gravecaller.json", "res://data/classes/lanternbearer.json"]

## The game's own classes (the enum keeps classic's numbers, which the data,
## saves and mods use; classic's classes were scrapped, so only the game's
## own are named). Mods' classes are added at load (static vars for that).
static var CLASS_NAMES := {
	CharClass.SPELLSWORD: "Spellsword",
	CharClass.FALCONER: "Falconer",
	CharClass.GRAVECALLER: "Gravecaller",
	CharClass.LANTERNBEARER: "Lanternbearer",
}
## Classic's classes, scrapped: characters and bots of them are deleted
## (GameState.list_characters, BotManager).
const REMOVED_CLASSES := [CharClass.WARRIOR, CharClass.PALADIN, CharClass.HUNTER, CharClass.ROGUE,
	CharClass.PRIEST, CharClass.SHAMAN, CharClass.MAGE, CharClass.WARLOCK, CharClass.DRUID]


## A class's name for many of them: Spellswords.
static func class_plural(char_class: int) -> String:
	if mod_classes.has(char_class):
		return str(mod_classes[char_class].plural)
	return CLASS_NAMES.get(char_class, "") + "s"
static var RACE_NAMES := {
	Race.HUMAN: "Human", Race.ORC: "Orc", Race.DWARF: "Dwarf", Race.NIGHT_ELF: "Wood Elf",
	Race.UNDEAD: "Undead", Race.TAUREN: "Hornkin", Race.GNOME: "Gnome", Race.TROLL: "Troll",
}
const STAT_NAMES := ["Strength", "Agility", "Stamina", "Intellect", "Spirit"]
## The two factions' races, as character creation lists them.
static var ALLIANCE := [Race.HUMAN, Race.DWARF, Race.NIGHT_ELF, Race.GNOME]
static var HORDE := [Race.ORC, Race.UNDEAD, Race.TAUREN, Race.TROLL]
## Races finished enough to play (a character model, HumanoidModel.RACE_MODELS):
## the only ones character creation offers and bots are made as.
static var PLAYABLE_RACES := [Race.HUMAN, Race.ORC, Race.DWARF, Race.NIGHT_ELF, Race.UNDEAD, Race.TAUREN, Race.GNOME, Race.TROLL]

## Mods' classes and races (classes/*.json and races/*.json in a mod), by
## number: what they're called, the class or race they follow (`like`: its
## rules and stats wherever the game keys them by class or race) and their
## own choices. Read when this script loads, after Packs has set up Mods.
static var mod_classes: Dictionary = {}
static var mod_races: Dictionary = {}
static var _mods_read := _read_mod_definitions()


static func _read_mod_definitions() -> bool:
	for pair: Array in Mods.files_in("classes"):
		var def: Variant = Mods.json_of(pair[0], pair[1])
		var what := "%s: %s" % [Mods.title_of(pair[0]), pair[1]]
		if not def is Dictionary or int(def.get("id", 0)) <= 0:
			Mods.warnings.append("%s: a class needs an \"id\" (a name such as \"@knight\")" % what)
			continue
		var like := _class_number(def.get("like", "spellsword"))
		if like <= 0 or mod_classes.has(like) or not CLASS_NAMES.has(like):
			Mods.warnings.append("%s: \"like\" must be one of the game's classes (%s)" % [what, ", ".join(CLASS_NAMES.values())])
			continue
		var id := int(def.id)
		var title := str(def.get("name", "Adventurer"))
		mod_classes[id] = { "id": id, "mod": pair[0], "file": pair[1].get_file().get_basename(), "name": title,
			"plural": str(def.get("plural", title + "s")), "description": str(def.get("description", "")),
			"like": like, "power": str(def.get("power", "")), "stats": _five(def.get("stats", [])),
			"races": Array(def.get("races", [])).map(func(r: Variant) -> int: return _race_number(r)),
			"kit": def.get("kit", {}), "roles": Array(def.get("roles", ["Damage"])),
			"trainer": str(def.get("trainer", "mod_%d" % id)), "design": def.get("design", {}),
			"start_spells": Array(def.get("start_spells", [])).map(func(v: Variant) -> int: return int(v)),
			"bot_trees": Array(def.get("bot_trees", [0, 1, 2])).map(func(v: Variant) -> int: return int(v)) }
		CLASS_NAMES[id] = title
	for pair: Array in Mods.files_in("races"):
		var def: Variant = Mods.json_of(pair[0], pair[1])
		var what := "%s: %s" % [Mods.title_of(pair[0]), pair[1]]
		if not def is Dictionary or int(def.get("id", 0)) <= 0:
			Mods.warnings.append("%s: a race needs an \"id\" (a name such as \"@emberfolk\")" % what)
			continue
		var like := _race_number(def.get("like", "human"))
		if like <= 0 or mod_races.has(like):
			Mods.warnings.append("%s: \"like\" must be one of the game's races (%s)" % [what, ", ".join(RACE_NAMES.values())])
			continue
		var id := int(def.id)
		var side := str(def.get("side", "alliance" if like in ALLIANCE else "horde")).to_lower()
		mod_races[id] = { "id": id, "mod": pair[0], "name": str(def.get("name", "Wanderer")),
			"description": str(def.get("description", "")), "like": like, "side": side,
			"model": str(def.get("model", "")), "look": def.get("look", {}), "scale": def.get("scale", 1.0),
			"start_zone": str(def.get("start_zone", "")), "stats": _five(def.get("stats", [])),
			"classes": Array(def.get("classes", [])).map(func(c: Variant) -> int: return _class_number(c)) }
		RACE_NAMES[id] = mod_races[id].name
		(ALLIANCE if side == "alliance" else HORDE).append(id)
		PLAYABLE_RACES.append(id)
	return true


static func _five(values: Variant) -> Array:
	var out := [0, 0, 0, 0, 0]
	if values is Array:
		for i in mini(values.size(), 5):
			out[i] = int(values[i])
	return out


## A class by its number, the game's name ("Spellsword") or the enum's
## ("SPELLSWORD"); 0 when there's none.
static func _class_number(value: Variant) -> int:
	if value is float or value is int:
		return int(value)
	var text := str(value).strip_edges()
	for id: int in CLASS_NAMES:
		if str(CLASS_NAMES[id]).to_lower() == text.to_lower():
			return id
	var key := text.to_upper().replace(" ", "_").replace("-", "_")
	if CharClass.has(key):
		return CharClass[key]
	return 0


static func _race_number(value: Variant) -> int:
	if value is float or value is int:
		return int(value)
	var text := str(value).strip_edges()
	for id: int in RACE_NAMES:
		if str(RACE_NAMES[id]).to_lower() == text.to_lower():
			return id
	var key := text.to_upper().replace(" ", "_").replace("-", "_")
	if Race.has(key):
		return Race[key]
	return 0


## The game's class whose rules a class follows: a mod class's `like`, else
## itself.
static func rules_class(char_class: int) -> int:
	return int(mod_classes[char_class].like) if mod_classes.has(char_class) else char_class


## The game's race whose rules a race follows: a mod race's `like`, else
## itself.
static func rules_race(race: int) -> int:
	return int(mod_races[race].like) if mod_races.has(race) else race


## Whether a class fights on rage (mod classes whose `power` is "rage"; the
## Spellsword uses mana).
static func uses_rage(char_class: int) -> bool:
	return mod_classes.has(char_class) and mod_classes[char_class].power == "rage"


## The mod a class or race comes from, or "" for the game's own.
static func mod_of_class(char_class: int) -> String:
	return str(mod_classes[char_class].mod) if mod_classes.has(char_class) else ""


static func mod_of_race(race: int) -> String:
	return str(mod_races[race].mod) if mod_races.has(race) else ""


## A race's description for character creation, a mod's own or "".
static func race_description(race: int) -> String:
	return str(mod_races[race].description) if mod_races.has(race) else ""


static func class_description(char_class: int) -> String:
	return str(mod_classes[char_class].description) if mod_classes.has(char_class) else ""

static var _tables: Dictionary
static var _characters: Dictionary


## Whether new characters and bots may be this race and class: a playable
## race, and a class with spells (SpellDB.classes_with_spells).
static func is_playable(race: int, char_class: int) -> bool:
	# SpellDB is loaded here rather than named, so ClassicData doesn't depend
	# on it (scripts run with -s compile before the autoloads it reaches).
	var spell_db: GDScript = load("res://scripts/spells/spell_db.gd")
	return race in PLAYABLE_RACES and char_class in spell_db.classes_with_spells() and is_allowed(race, char_class)


static func base_stats(race: Race, char_class: CharClass, level: int) -> Array:
	var key := "%d-%d" % [race, char_class]
	if _get_tables().level_stats.has(key):
		return _get_tables().level_stats[key][_index(level)]
	# A mod's race or class: the races' and classes' they follow, with their
	# own differences on top.
	var stats: Array = _get_tables().level_stats[_rules_key(race, char_class)][_index(level)].duplicate()
	for def: Variant in [mod_races.get(race), mod_classes.get(char_class)]:
		if def is Dictionary:
			for i in 5:
				stats[i] = maxi(1, int(stats[i]) + int(def.stats[i]))
	return stats


static func base_health(char_class: CharClass, level: int) -> int:
	return int(_get_tables().class_stats[str(rules_class(char_class))][_index(level)][0])


static func base_mana(char_class: CharClass, level: int) -> int:
	var mana := int(_get_tables().class_stats[str(rules_class(char_class))][_index(level)][1])
	# A mod class on mana following one without: the Spellsword's.
	if mana == 0 and mod_classes.has(char_class) and mod_classes[char_class].power == "mana":
		mana = int(_get_tables().class_stats[str(CharClass.SPELLSWORD)][_index(level)][1])
	return mana


## XP needed to go from this level to the next. Zero at the level cap.
static func xp_to_next(level: int) -> int:
	if level >= MAX_LEVEL:
		return 0
	return int(_get_tables().xp_to_next[level - 1])


static func _index(level: int) -> int:
	return clampi(level, 1, MAX_LEVEL) - 1


## Whether classic allows this race and class together (Human Paladin yes,
## Orc Paladin no). Every allowed pair has base stats in player_levelstats.
static func is_allowed(race: Race, char_class: CharClass) -> bool:
	if _get_tables().level_stats.has("%d-%d" % [race, char_class]):
		return true
	if not mod_races.has(race) and not mod_classes.has(char_class):
		return false
	# A mod's race or class: within its own lists, and only where the race
	# and class it follows go together.
	if mod_races.has(race) and not mod_races[race].classes.is_empty() and not char_class in mod_races[race].classes:
		return false
	if mod_classes.has(char_class) and not mod_classes[char_class].races.is_empty() and not race in mod_classes[char_class].races:
		return false
	# Named in a mod's own list: allowed (on the Man-at-Arms' stats where the
	# race doesn't take the class followed).
	if mod_races.has(race) and char_class in mod_races[race].classes or mod_classes.has(char_class) and race in mod_classes[char_class].races:
		return true
	return _get_tables().level_stats.has("%d-%d" % [rules_race(race), rules_class(char_class)])


## The game's race and class whose stats and kit a pair takes: those its
## race and class follow, else the race's Man-at-Arms'.
static func _rules_key(race: int, char_class: int) -> String:
	var key := "%d-%d" % [rules_race(race), rules_class(char_class)]
	return key if _get_tables().level_stats.has(key) else "%d-%d" % [rules_race(race), CharClass.WARRIOR]


## A new character's items ([[id, count], ...]) and proficiencies
## ("item class:subclass") for this race and class.
static func starting_kit(race: Race, char_class: CharClass) -> Dictionary:
	if _characters.is_empty():
		_characters = Mods.read_json(CHARACTERS_PATH)
		for extra in class_files():
			_characters.merge(extra.get("characters", {}), true)
	var key := "%d-%d" % [race, char_class]
	if _characters.has(key):
		return _characters[key]
	# A mod's race or class: the kit of those it follows, with a mod class's
	# own items in place of theirs.
	var kit: Dictionary = _characters.get(_rules_key(race, char_class), { "items": [], "proficiencies": [] }).duplicate(true)
	if mod_classes.has(char_class) and mod_classes[char_class].kit is Dictionary:
		var own: Dictionary = mod_classes[char_class].kit
		for field in ["items", "proficiencies"]:
			if own.has(field):
				kit[field] = own[field]
	return kit


static func _get_tables() -> Dictionary:
	if _tables.is_empty():
		_tables = Mods.read_json(TABLES_PATH)
		for extra in class_files():
			_tables.level_stats.merge(extra.get("level_stats", {}), true)
			_tables.class_stats.merge(extra.get("class_stats", {}), true)
	return _tables


static var _class_files: Array = []


## The game's own classes' data files, read once.
static func class_files() -> Array:
	if _class_files.is_empty():
		for path: String in CLASS_FILES:
			if FileAccess.file_exists(path):
				_class_files.append(Mods.read_json(path))
	return _class_files


# Factions, following FactionTemplateEntry in CMaNGOS (DBCStructure.h). Creature
# reputation isn't kept, so this is the plain template-to-template reaction.

const FACTIONS_PATH := "res://data/classic/factions.json"
## CMaNGOS CREATURE_EXTRA_FLAG_NO_AGGRO_ON_SIGHT: hostile, but only fights back.
const EXTRA_FLAG_NO_AGGRO_ON_SIGHT := 0x2

enum Reaction { HOSTILE, NEUTRAL, FRIENDLY }

static var _factions: Dictionary


## How a creature's faction template regards a player of this race.
static func creature_reaction(creature_faction: int, race: Race) -> Reaction:
	var key := Vector2i(creature_faction, race)
	if not _reactions.has(key):
		_reactions[key] = _work_out_reaction(creature_faction, race)
	return _reactions[key]


## Faction and race -> Reaction, worked out once: creatures ask all the time.
static var _reactions: Dictionary = {}


static func _work_out_reaction(creature_faction: int, race: Race) -> Reaction:
	var creature := _template(creature_faction)
	var player := _template(int(_get_factions().races.get(str(rules_race(race)), 1)))
	if _is_hostile(creature, player):
		return Reaction.HOSTILE
	if _is_friendly(creature, player):
		return Reaction.FRIENDLY
	return Reaction.NEUTRAL


## Whether a creature attacks players of this race on sight. Only creatures
## hostile to them do, and not those flagged to wait until attacked.
static func aggressive(creature: Dictionary, race: Race) -> bool:
	if int(creature.get("ExtraFlags", 0)) & EXTRA_FLAG_NO_AGGRO_ON_SIGHT:
		return false
	return creature_reaction(int(creature.get("Faction", 0)), race) == Reaction.HOSTILE


## FactionTemplateEntry::IsHostileTo: named enemies and friends first, then
## the enemy group mask against the other's group.
static func _is_hostile(this: Dictionary, other: Dictionary) -> bool:
	if int(other.faction) > 0:
		if int(other.faction) in this.enemies:
			return true
		if int(other.faction) in this.friends:
			return false
	return int(this.enemy_group) & int(other.group) != 0


## FactionTemplateEntry::IsFriendlyTo.
static func _is_friendly(this: Dictionary, other: Dictionary) -> bool:
	if int(other.faction) > 0:
		if int(other.faction) in this.enemies:
			return false
		if int(other.faction) in this.friends:
			return true
	return int(this.friend_group) & int(other.group) != 0 or int(this.group) & int(other.friend_group) != 0


static func _template(id: int) -> Dictionary:
	return _get_factions().templates.get(str(id), { "faction": 0, "group": 0, "friend_group": 0, "enemy_group": 0, "enemies": [], "friends": [] })


static func _get_factions() -> Dictionary:
	if _factions.is_empty():
		_factions = Mods.read_json(FACTIONS_PATH)
	return _factions
