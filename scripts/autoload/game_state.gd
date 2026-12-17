extends CharacterProfile
## The player's character, progress and items, saved to disk. Lives outside
## the scene so it survives the restart after death.
## Item stacks are dictionaries: { "id": item id, "count": n, "bound": bool },
## or {} for an empty slot. Inventory rules live in Inventory.
## Each character has a save file in user://characters/, picked on the
## character select screen. Pass `-- --save=<path>` on the command line to play
## one character from that file instead, or `-- --profile=<dir>` to keep the
## characters and login settings in another folder. Both keep tests away from
## the real saves.

signal inventory_changed
signal spells_changed
signal money_changed
signal quests_changed
signal friends_changed
signal professions_changed
## Quest progress lines ("Burrowling Runt slain: 3/10") for the HUD.
signal quest_message(text: String)
## A quest taken and one handed in (escorts set off on the first; the Thunder
## Ale barrel goes unguarded on the second).
signal quest_accepted(id: int)
signal quest_turned_in(id: int)

## The classic backpack has 16 slots, plus four bag slots.
static var BACKPACK_SLOTS := 16
static var BAG_SLOTS := 4
const ACTION_SLOTS := 12
## The extra action bars after the main one, as their options and key binding
## names say them ("bar_" + name, name + "_1"...). Each has ACTION_SLOTS slots,
## kept in action_bar after the main bar's, in this order.
const EXTRA_BARS := ["bottom_left", "bottom_right", "right", "right_2"]
const ALL_SLOTS := ACTION_SLOTS * (1 + 4)
## Where the single save lived before there were several characters.
const OLD_SAVE_PATH := "user://character.json"
## Classic name rules (ObjectMgr::CheckPlayerName in CMaNGOS): 2 to 12 letters.
static var NAME_MIN := 2
static var NAME_MAX := 12
const ERR_NAME_EMPTY := "Enter a name for your character."
const ERR_NAME_SHORT := "Names must be at least 2 characters long."
const ERR_NAME_LONG := "Names must be no more than 12 characters long."
const ERR_NAME_LETTERS := "Names can only contain letters."
const ERR_NAME_TAKEN := "That name is unavailable."
## Bump when the save format changes, and convert older saves in _apply_save.
static var SAVE_VERSION := 2
## What the last unlearning of talents cost, in copper (Talents.reset_cost).
var talent_reset_cost := 0

## Name, race, class, level, XP, proficiencies, equipment and known spells
## are in CharacterProfile.
## Money in copper. Changing it emits money_changed.
var money := 0:
	set(value):
		money = value
		money_changed.emit()
## The bags in the four bag slots.
var bags: Array[Dictionary] = []
## Contents of the backpack (index 0) and each bag (1 to 4).
var containers: Array = []
## Where the player was and how they were doing when last saved:
## { "position": [x, y, z], "facing": radians, "health": n, "mana": n }.
## Empty for a new character.
var player_state: Dictionary = {}
## The world around the player: { "corpses": { enemy name: corpse state },
## "left_behind": [corpse states] } (Enemy.saved_corpses).
var world_state: Dictionary = {}
## Quests in the log by id: { "kills": [count per kill objective] }. QuestLog
## holds the rules.
var quests: Dictionary = {}
## Ids of quests turned in.
var quests_done: Array[int] = []
## Recently sold stacks (newest first), with "price" in copper. Not saved:
## classic clears buyback on logout.
var buyback: Array[Dictionary] = []
## Spell id in each of the 12 action bar slots, or 0 for empty.
var action_bar: Array[int] = []
## Names of the playerbots in the player's party, kept across logging out.
var party: Array[String] = []
## The friends list (the Social window): player names.
var friends: Array[String] = []
## The zones this character has been in (names), lifting the world map's fog.
var explored_zones: Array[String] = []
## A Ranger's pet (Pet.record: PetDB.new_record, with "out" while called),
## its stabled pets, the stable slots bought, and the pet abilities the Ranger
## can teach (from taming beasts and the pet trainer).
var pet: Dictionary = {}
var stable: Array = []
var stable_slots := 0
var pet_spells: Array[int] = []
## Items of mods that aren't on (or were taken out of the bags and gear for
## that), held in the Mod Items window until their mod is on again and
## they're taken back: stacks as saved, their `id` a number when their mod
## is on and its name ("@mod:name") when it isn't, with the item's `name`.
var mod_items: Array = []
## What the save held of mods that aren't on, kept out of the game and saved
## again as it was: spells, action bar slots, talents, quests...
var _mod_kept: Dictionary = {}
signal mod_items_changed

## The current character's save file; empty until one is picked.
var save_path := ""
## Set by `--save=`: play that one file, with no character select.
var single_save := false
## `-- --resume=<name>` skips the login and enters the world as that character,
## as the developer console's reload command does after restarting.
var resume_name := ""
## Holds characters/, settings.cfg, options.cfg and playerbots.json: user://
## for released games, DEV_PROFILE for editor and debug runs, so developing
## never touches the saves of the game as players get it. Set by `--profile=`,
## and by the launcher's `--launcher-profile=` (a profile's own folder in it).
var profile_dir := "user://"
var characters_dir := "user://characters"
const DEV_PROFILE := "user://dev/"
## Launcher profiles' folders, under the profile folder, and the main one's id
## (the launcher's Main profile, which the saves from before profiles join).
const PROFILES := "profiles"
const MAIN_PROFILE := "main"
## What the developer profile starts with, copied from the release profile.
const PROFILE_FILES := ["settings.cfg", "options.cfg", "playerbots.json"]
## When the current character was created, to keep the character list in order.
var _created := 0


func _init() -> void:
	# Release builds ignore the test arguments: they always use the player's
	# own saves.
	var args := OS.get_cmdline_user_args() if OS.is_debug_build() else PackedStringArray()
	if OS.is_debug_build():
		_use_dev_profile()
	for arg in args:
		if arg.begins_with("--save="):
			save_path = arg.trim_prefix("--save=")
			single_save = true
		elif arg.begins_with("--profile="):
			profile_dir = arg.trim_prefix("--profile=")
			characters_dir = profile_dir.path_join("characters")
		elif arg.begins_with("--resume="):
			resume_name = arg.trim_prefix("--resume=")
	_use_launcher_profile()
	_reset_items()


## A launcher profile's own characters, options and bots (release builds take
## it too, as the launcher always passes it): `--launcher-profile=<id>` puts
## them in profiles/<id>/ under the usual folder. The first time the main
## profile is played, the saves from before profiles move into its folder.
func _use_launcher_profile() -> void:
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--launcher-profile="):
			continue
		var id := arg.trim_prefix("--launcher-profile=")
		if id == "" or not id.is_valid_filename():
			return
		var base := profile_dir
		profile_dir = base.path_join(PROFILES).path_join(id) + "/"
		characters_dir = profile_dir.path_join("characters")
		if id == MAIN_PROFILE and not DirAccess.dir_exists_absolute(profile_dir):
			_move_profile(base, profile_dir)
		DirAccess.make_dir_recursive_absolute(characters_dir)
		return


## Moves a profile's saves (characters/, the PROFILE_FILES and the save from
## before character select) from one folder to another.
static func _move_profile(from: String, to: String) -> void:
	DirAccess.make_dir_recursive_absolute(to)
	for file: String in PROFILE_FILES + [OLD_SAVE_PATH.get_file()]:
		if FileAccess.file_exists(from.path_join(file)):
			DirAccess.rename_absolute(from.path_join(file), to.path_join(file))
	if DirAccess.dir_exists_absolute(from.path_join("characters")):
		DirAccess.rename_absolute(from.path_join("characters"), to.path_join("characters"))


func _ready() -> void:
	Mods.write_log(profile_dir)
	if single_save:
		# A character needing a mod that isn't on is never started over.
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path)) if FileAccess.file_exists(save_path) else null
		if saved is Dictionary and _needed_mod(saved) != "":
			push_error("%s needs the %s mod; pass --mod=%s" % [save_path, Mods.title_of(_needed_mod(saved)), _needed_mod(saved)])
			get_tree().quit.call_deferred(1)
			return
		if not load_from_disk():
			char_name = "Hero"
			_test_character()
			Inventory.start_character(self)
			_start_spells()
	else:
		_move_old_save()


## `-- --test-character=<race>,<class>` (developer runs, a `--save=` file
## that doesn't exist yet): the new character's race and class, by number, as
## tools/tests/run_checks.py starts each check.
func _test_character() -> void:
	if not Settings.developer_tools():
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--test-character="):
			var parts := arg.trim_prefix("--test-character=").split(",")
			race = int(parts[0]) as ClassicData.Race
			if parts.size() > 1:
				char_class = int(parts[1]) as ClassicData.CharClass


## Whether a character has been picked or created this session.
func has_character() -> bool:
	return not save_path.is_empty()


# Characters.

## A summary of every saved character, oldest first:
## [{ "name", "race", "class", "level", "path" }].
func list_characters() -> Array[Dictionary]:
	var characters: Array[Dictionary] = []
	for file in DirAccess.get_files_at(characters_dir):
		if not file.ends_with(".json"):
			continue
		var path := characters_dir.path_join(file)
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		# Characters of classic's scrapped classes go to the Recycle Bin
		# (ClassicData.REMOVED_CLASSES), so they can still be got back.
		if data is Dictionary and _of_removed_class(data):
			var trashed := OS.move_to_trash(ProjectSettings.globalize_path(path))
			print("%s, a scrapped class's character, %s" % [data.get("name", file), "moved to the Recycle Bin" if trashed == OK else "couldn't be moved to the Recycle Bin"])
			continue
		if data is Dictionary and data.has("name"):
			characters.append({
				"name": str(data.name), "race": Mods.read_race(data.race), "class": Mods.read_class(data["class"]),
				# The mod a character needs and isn't on ("" when it's playable).
				"needs": _needed_mod(data),
				"level": int(data.level), "path": path, "created": int(data.get("created", 0)),
				"appearance": data.get("appearance", {}), "equipment": _read_equipment(Mods.without_names(Mods.numbers_in(data.get("equipment", {})))),
			})
	characters.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.created < b.created)
	return characters


## Whether a saved character is of one of classic's scrapped classes.
static func _of_removed_class(data: Dictionary) -> bool:
	var saved_class: Variant = data.get("class")
	return (saved_class is float or saved_class is int) and int(saved_class) in ClassicData.REMOVED_CLASSES


## The mod a saved character's class or race comes from when that mod isn't
## on, else "".
static func _needed_mod(data: Dictionary) -> String:
	for key in ["race", "class"]:
		if Mods.is_name(data.get(key)) and Mods.read_class(data[key]) <= 0:
			return Mods.mod_of_name(data[key])
	return ""


## Classic name formatting: the first letter capitalized, the rest lower case.
static func format_name(name: String) -> String:
	name = name.strip_edges().to_lower()
	return name.left(1).to_upper() + name.substr(1)


## Returns an error message, or "" when the name can be used.
func check_name(name: String) -> String:
	name = format_name(name)
	if name.is_empty():
		return ERR_NAME_EMPTY
	if name.length() < NAME_MIN:
		return ERR_NAME_SHORT
	if name.length() > NAME_MAX:
		return ERR_NAME_LONG
	var letters := RegEx.create_from_string("^[A-Za-z]+$")
	if letters.search(name) == null:
		return ERR_NAME_LETTERS
	if FileAccess.file_exists(_character_path(name)):
		return ERR_NAME_TAKEN
	return ""


## Makes a new level 1 character and saves it. Returns an error message, or "".
func create_character(name: String, new_race: ClassicData.Race, new_class: ClassicData.CharClass, look := {}) -> String:
	var error := check_name(name)
	if not error.is_empty():
		return error
	char_name = format_name(name)
	race = new_race
	char_class = new_class
	appearance = look.duplicate()
	_created = int(Time.get_unix_time_from_system())
	save_path = _character_path(char_name)
	_start_fresh()
	save_to_disk()
	return ""


## Makes a saved character the current one. Returns false if it can't be read.
func select_character(path: String) -> bool:
	save_path = path
	return load_from_disk()


func delete_character(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	if path == save_path:
		save_path = ""


func _character_path(name: String) -> String:
	return characters_dir.path_join(name.to_lower() + ".json")


## Editor and debug runs keep their own profile. The first time, it starts as
## a copy of the release profile (characters, options, login and playerbots),
## after which the two go their own ways.
func _use_dev_profile() -> void:
	profile_dir = DEV_PROFILE
	characters_dir = DEV_PROFILE.path_join("characters")
	if DirAccess.dir_exists_absolute(DEV_PROFILE):
		return
	DirAccess.make_dir_recursive_absolute(characters_dir)
	# The release profile: the launcher's main profile's, else the saves from
	# before profiles.
	var release := "user://".path_join(PROFILES).path_join(MAIN_PROFILE) + "/"
	if not DirAccess.dir_exists_absolute(release):
		release = "user://"
	for file: String in PROFILE_FILES:
		if FileAccess.file_exists(release + file):
			DirAccess.copy_absolute(release + file, DEV_PROFILE + file)
	if DirAccess.dir_exists_absolute(release + "characters"):
		for file in DirAccess.get_files_at(release + "characters"):
			DirAccess.copy_absolute(release + "characters/" + file, characters_dir.path_join(file))


## The save from before character select becomes a character named Hero.
func _move_old_save() -> void:
	DirAccess.make_dir_recursive_absolute(characters_dir)
	var old := profile_dir.path_join(OLD_SAVE_PATH.get_file())
	if not FileAccess.file_exists(old):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(old))
	if data is Dictionary and not data.has("name"):
		data.name = "Hero"
		var file := FileAccess.open(_character_path("Hero"), FileAccess.WRITE)
		if file:
			file.store_string(JSON.stringify(data, "\t"))
			file.close()
			DirAccess.remove_absolute(old)


## The key binding action for an action bar slot: ability_1... for the main
## bar, bottom_left_1... for the extra ones.
static func slot_action(slot: int) -> String:
	var bar := slot / ACTION_SLOTS
	var name: String = "ability" if bar == 0 else EXTRA_BARS[bar - 1]
	return "%s_%d" % [name, slot % ACTION_SLOTS + 1]


## Whether an action bar is shown: the main one (0) always, the others by option.
static func bar_shown(bar: int) -> bool:
	return bar == 0 or bool(Settings.get_value("bar_" + EXTRA_BARS[bar - 1]))


## The slots of the bars that are shown, main bar first.
static func shown_slots() -> Array[int]:
	var slots: Array[int] = []
	for bar in 1 + EXTRA_BARS.size():
		if bar_shown(bar):
			for i in ACTION_SLOTS:
				slots.append(bar * ACTION_SLOTS + i)
	return slots


## Classic starting spells, plus Attack, laid out on the action bar.
func _start_spells() -> void:
	known_spells.assign([SpellDB.ATTACK, SpellDB.SHOOT] + SpellDB.start_spells(race, char_class))
	talents = {}
	talent_reset_cost = 0
	action_bar.clear()
	action_bar.resize(ALL_SLOTS)
	action_bar.fill(0)
	# Stances have the stance bar, and passives (Parry) no button; Shoot is in
	# the spellbook, for those who carry a ranged weapon.
	var slot := 0
	for id in known_spells:
		var spell := SpellDB.get_spell(id)
		if id != SpellDB.SHOOT and not SpellDB.is_stance_bar_spell(spell) and not SpellDB.is_passive(spell):
			action_bar[slot] = id
			slot += 1


func add_item(id: int, count: int, bound := false) -> int:
	return Inventory.add_item(id, count, bound)


func free_slots() -> int:
	return Inventory.free_slots()


func total_slots() -> int:
	var total := 0
	for container: Array in containers:
		total += container.size()
	return total


## Writes the save to a temporary file first, so a crash mid-write can't
## destroy the previous save.
func save_to_disk() -> bool:
	var data := {
		"version": SAVE_VERSION,
		"name": char_name,
		"created": _created,
		"race": Mods.saved_race(race),
		"class": Mods.saved_class(char_class),
		"appearance": appearance,
		"level": level,
		"xp": xp,
		"money": money,
		"proficiencies": proficiencies,
		"equipment": Mods.names_in(_labelled(equipment)),
		"bags": Mods.names_in(_labelled(bags)),
		"containers": Mods.names_in(_labelled(containers)),
		"player": Mods.names_in(player_state),
		"world": Mods.names_in(world_state),
		"spells": Mods.names_in(known_spells) + _mod_kept.get("spells", []),
		"talents": _with_kept(Mods.names_in(talents), "talents"),
		"talent_reset_cost": talent_reset_cost,
		"professions": professions,
		"action_bar": _saved_action_bar(),
		"quests": _with_kept(Mods.names_in(quests), "quests"),
		"quests_done": Mods.names_in(quests_done) + _mod_kept.get("quests_done", []),
		"party": party,
		"friends": friends,
		"explored_zones": explored_zones,
		"pet": _mod_kept.get("pet", Mods.names_in(_live_pet_record())),
		"stable": Mods.names_in(stable) + _mod_kept.get("stable", []),
		"stable_slots": stable_slots,
		"pet_spells": Mods.names_in(pet_spells) + _mod_kept.get("pet_spells", []),
		"mod_items": Mods.names_in(mod_items),
	}
	var temp_path := save_path + ".tmp"
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		push_error("Couldn't write save %s: %s" % [temp_path, error_string(FileAccess.get_open_error())])
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	var error := DirAccess.rename_absolute(temp_path, save_path)
	if error != OK:
		push_error("Couldn't replace save %s: %s" % [save_path, error_string(error)])
		return false
	return true


## Items with their names where they're a mod's (shown in Mod Items when
## that mod is off).
static func _labelled(value: Variant) -> Variant:
	if value is Array:
		return (value as Array).map(_labelled)
	if value is Dictionary and value.has("id") and value.has("count"):
		var stack: Dictionary = value.duplicate()
		if Mods.is_mod_number(int(stack.id)):
			stack.name = str(ItemDB.get_item(int(stack.id)).get("name", ""))
		# An off mod's enchant on the game's item, kept as it was.
		if stack.has("mod_enchant"):
			stack.enchant = stack.mod_enchant
			stack.erase("mod_enchant")
		return stack
	if value is Dictionary:
		var out := {}
		for key: Variant in value:
			out[key] = _labelled(value[key])
		return out
	return value


## A saved table with what was kept of off mods' added back.
func _with_kept(saved: Dictionary, what: String) -> Dictionary:
	var out := saved.duplicate()
	out.merge(_mod_kept.get(what, {}))
	return out


## The action bar to save: off mods' spells back in the slots they had
## (unless something else went there since).
func _saved_action_bar() -> Array:
	var out: Array = Mods.names_in(action_bar)
	var kept: Dictionary = _mod_kept.get("action_bar", {})
	for slot: String in kept:
		if int(slot) < out.size() and int(out[int(slot)]) == 0:
			out[int(slot)] = kept[slot]
	return out


## Returns false when there's no save, or it can't be read.
func load_from_disk() -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not data is Dictionary or int(data.get("version", 0)) > SAVE_VERSION:
		push_error("Ignoring unreadable save %s" % save_path)
		return false
	if _needed_mod(data) != "":
		push_error("%s needs the %s mod, which isn't on" % [save_path, Mods.title_of(_needed_mod(data))])
		return false
	# A scrapped class's character isn't played (character select trashes it).
	if _of_removed_class(data):
		push_error("%s is of a class that was removed" % save_path)
		return false
	_apply_save(data)
	return true


## Starts the current character over at level 1, keeping name, race and class.
func reset_character() -> void:
	_start_fresh()
	save_to_disk()


## The pet's record as it is now: the live pet's, when it's out.
func _live_pet_record() -> Dictionary:
	var player := get_tree().get_first_node_in_group("player") as PlayerUnit if is_inside_tree() else null
	if player and player.pet and is_instance_valid(player.pet):
		pet = player.pet.saved_record()
	return pet


func _start_fresh() -> void:
	level = 1
	xp = 0
	money = 0
	player_state = {}
	world_state = {}
	quests = {}
	quests_done.clear()
	party.clear()
	friends.clear()
	explored_zones.clear()
	pet = {}
	stable = []
	stable_slots = 0
	pet_spells.clear()
	professions = {}
	buyback.clear()
	_reset_items()
	Inventory.start_character(self)
	_start_spells()


func _apply_save(data: Dictionary) -> void:
	char_name = str(data.get("name", "Hero"))
	_created = int(data.get("created", 0))
	buyback.clear()
	race = Mods.read_race(data.race) as ClassicData.Race
	char_class = Mods.read_class(data["class"]) as ClassicData.CharClass
	# Mods' content saved by name, as this run's numbers; what belongs to
	# mods that aren't on is kept aside (and its items go to Mod Items).
	data = Mods.numbers_in(data)
	_mod_kept = {}
	mod_items = Array(data.get("mod_items", [])).filter(func(stack: Variant) -> bool: return stack is Dictionary)
	for stack: Dictionary in mod_items:
		stack.count = int(stack.get("count", 1))
		if not Mods.is_name(stack.id):
			stack.id = int(stack.id)
	appearance = data.get("appearance", {}) if data.get("appearance") is Dictionary else {}
	level = clampi(int(data.level), 1, ClassicData.MAX_LEVEL)
	xp = int(data.xp)
	money = int(data.money)
	proficiencies.assign(data.proficiencies)
	# JSON turns ints into floats and dictionary keys into strings.
	equipment = {}
	for slot: String in data.equipment:
		var worn := _read_stack(data.equipment[slot])
		if not worn.is_empty():
			equipment[int(slot)] = worn
	bags.assign(data.bags.map(_read_stack))
	containers = data.containers.map(func(container: Array) -> Array: return container.map(_read_stack))
	player_state = Mods.without_names(data.get("player", {}))
	world_state = data.get("world", {})
	quests = {}
	var saved_quests: Dictionary = data.get("quests", {})
	for id: String in saved_quests:
		var saved: Dictionary = saved_quests[id]
		if Mods.is_name(id):
			_keep("quests", {}).set(id, saved)
			continue
		quests[int(id)] = {
			"kills": saved.kills.map(func(count: float) -> int: return int(count)),
			# Objects used and spells cast on things (QuestLog.credit_object).
			"objects": saved.get("objects", []).map(func(count: float) -> int: return int(count)),
		}
		if saved.has("explored"):
			quests[int(id)].explored = bool(saved.explored)
		# Events, time left and failure (QuestLog.complete_event, tick, fail).
		if saved.has("event"):
			quests[int(id)].event = bool(saved.event)
		if saved.has("time_left"):
			quests[int(id)].time_left = float(saved.time_left)
		if saved.get("failed", false):
			quests[int(id)].failed = true
	quests_done.assign(_numbers_only(data.get("quests_done", []), "quests_done"))
	party.assign(data.get("party", []))
	friends.assign(data.get("friends", []))
	explored_zones.assign(data.get("explored_zones", []))
	pet = data.get("pet", {}) if data.get("pet") is Dictionary else {}
	if Mods.has_names(pet):
		_mod_kept.pet = pet
		pet = {}
	stable = []
	for kept_pet: Variant in data.get("stable", []):
		if Mods.has_names(kept_pet):
			_keep("stable", []).append(kept_pet)
		else:
			stable.append(kept_pet)
	stable_slots = int(data.get("stable_slots", 0))
	pet_spells.assign(_numbers_only(data.get("pet_spells", []), "pet_spells"))
	# Saves from before spells existed start with the class's starting spells.
	if data.has("spells"):
		known_spells.assign(_numbers_only(data.spells, "spells"))
		var bar: Array = data.action_bar.duplicate()
		for i in bar.size():
			if Mods.is_name(bar[i]):
				_keep("action_bar", {})[str(i)] = bar[i]
				bar[i] = 0
		action_bar.assign(bar.map(func(id: Variant) -> int: return int(id)))
		# Saves from before the extra bars have only the main bar's slots.
		if action_bar.size() < ALL_SLOTS:
			var had := action_bar.size()
			action_bar.resize(ALL_SLOTS)
			for i in range(had, ALL_SLOTS):
				action_bar[i] = 0
		# Everyone knows Shoot (characters from before it had none).
		if not SpellDB.SHOOT in known_spells:
			known_spells.append(SpellDB.SHOOT)
		# Older characters started with passives (Parry) on the bar.
		for i in action_bar.size():
			if action_bar[i] > 0 and SpellDB.is_passive(SpellDB.get_spell(action_bar[i])):
				action_bar[i] = 0
	else:
		_start_spells()
	# Ranks in each talent; saves from before talents have none.
	talents = {}
	var saved_talents: Dictionary = data.get("talents", {})
	for key: String in saved_talents:
		if Mods.is_name(key):
			_keep("talents", {})[key] = saved_talents[key]
		else:
			talents[key] = int(saved_talents[key])
	talent_reset_cost = int(data.get("talent_reset_cost", 0))
	professions = Professions.read_saved(data.get("professions", {}))
	Talents.validate(self)
	mod_items_changed.emit()


## What was kept of off mods' content of one kind (made when first needed).
func _keep(what: String, empty: Variant) -> Variant:
	if not _mod_kept.has(what):
		_mod_kept[what] = empty
	return _mod_kept[what]


## A saved list of numbers as numbers; names of off mods' content kept aside.
func _numbers_only(saved: Array, what: String) -> Array:
	var out := []
	for value: Variant in saved:
		if Mods.is_name(value):
			_keep(what, []).append(value)
		else:
			out.append(int(value))
	return out


## Saved equipment ({ "slot": stack }) as Inventory.Slot -> stack.
func _read_equipment(saved) -> Dictionary:
	var out := {}
	if saved is Dictionary:
		for slot: String in saved:
			var worn := _read_stack(saved[slot])
			if not worn.is_empty():
				out[int(slot)] = worn
	return out


func _read_stack(stack: Dictionary) -> Dictionary:
	# An off mod's item goes to Mod Items until the mod is on again.
	if Mods.is_name(stack.get("id")):
		mod_items.append(stack.duplicate())
		return {}
	# Items no longer in the game (arrows and shot) are gone.
	if stack.is_empty() or ItemDB.get_item(int(stack.get("id", 0))).is_empty():
		return {}
	var read := { "id": int(stack.id), "count": int(stack.count), "bound": bool(stack.get("bound", false)) }
	if stack.has("durability"):
		read.durability = int(stack.durability)
	# Its enchant (Enchanting).
	if stack.has("enchant"):
		# An off mod's enchant is kept on it, unseen, and saved again.
		if Mods.is_name(stack.enchant):
			read.mod_enchant = stack.enchant
		else:
			read.enchant = int(stack.enchant)
	return read


func _reset_items() -> void:
	proficiencies.clear()
	equipment = {}
	bags.clear()
	bags.resize(BAG_SLOTS)
	bags.fill({})
	containers = [[], [], [], [], []]
	containers[0].resize(BACKPACK_SLOTS)
	containers[0].fill({})
