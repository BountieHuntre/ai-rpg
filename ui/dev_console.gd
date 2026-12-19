class_name DevConsole
extends Control
## Developer console, toggled with the ` key (under Esc). Type `help` for the
## commands. Items and spells can be given by id or by (part of) their name.
## Sizes are in HUD units (1/270 of the window height), times the UI scale.

static var FONT_SIZE := 7
static var HEIGHT := 110.0
static var MAX_LINES := 200
const BACK := Color(0.02, 0.02, 0.05, 0.88)
const ECHO := Color(0.6, 0.8, 1)
const ERROR := Color(1, 0.4, 0.35)

const COMMANDS := {
	"help": ["", "List the commands."],
	"seams": ["", "How far apart the built zones' ground lies along their shared borders."],
	"concept": ["<name>", "How closely the built ground follows a zone concept's drawn shapes (docs/concepts/zones/<name>/shapes.json)."],
	"additem": ["<id or name> [count]", "Put items in your bags."],
	"money": ["<copper, or 1g2s3c>", "Give money (negative takes it)."],
	"level": ["<1-60>", "Set your level (or your targeted playerbot's)."],
	"xp": ["<amount>", "Gain experience."],
	"heal": ["", "Full health and mana."],
	"god": ["", "Toggle taking no damage."],
	"fly": ["", "Toggle flying: Space climbs, X sinks, and right-drag the camera to fly where it looks."],
	"kill": ["", "Kill your target."],
	"learn": ["<id or name>", "Learn a spell (the highest rank for a name)."],
	"trainall": ["", "Learn every spell your class trainer teaches at your level, for free (party bots too)."],
	"resettalents": ["", "Take back every talent point, for free."],
	"bis": ["", "Put on the best gear in the game for your class and level (BiS)."],
	"reset": ["confirm", "Start this character over at level 1 (keeps name, race and class)."],
	"speed": ["<multiplier>", "Scale your run speed (1 is normal)."],
	"tele": ["<place> | <zone> | <x> <z> | spawn", "Teleport to a named place (tele wexford, tele cathedral), a zone's graveyard (tele harrowfield), a map point, or your race's start; one that isn't loaded here reloads the game there."],
	"places": ["[zone | all]", "List the places tele goes to: this zone's, another's or all."],
	"time": ["[0-24 | dawn | day | dusk | night | stop | auto]", "Say the time of day, or go to an hour or a part of the day; stop holds it there, auto lets it run."],
	"weather": ["[fair | rain | storm | snow | blizzard | sandstorm | mist | lightning | auto]", "Say each land's weather, or keep one kind, at once, in every land that can have it; lightning strikes once, auto lets each land have its own again."],
	"clouds": ["[0-1 | auto]", "Set how cloudy it is, 0 clear, 0.35 fair, 0.65 cloudy, 0.85 overcast, 1 a storm; auto lets the sky wander on its own again."],
	"pos": ["", "Show your position."],
	"editmodel": ["<model>", "Open a character or creature model in Blender with the AI RPG panel (sliders, Rebuild and Export)."],
	"rebuildzone": ["", "Build the zone you're in again in place, from its scripts and layout on disk."],
	"editzone": ["", "Open the zone you're in in Blender to edit (ZoneEdits); Reload Game after saving there."],
	"repair": ["", "Repair all your gear for free."],
	"respawn": ["", "Bring back every dead creature."],
	"spawn": ["[level] [normal | elite | boss] [name]", "Spawn a random creature ahead of you, just outside its aggro range (your level and normal if left out; one whose name holds the words given, if any)."],
	"save": ["", "Save the game now."],
	"clear": ["", "Clear the console."],
	"reload": ["", "Save, restart the game and come back in, picking up any changes."],
	"mods": ["", "List the content mods on and any problems they have (also in mods.log)."],
	"shipdefaults": ["[keys | clear]", "Make your current options the defaults release builds start with (editor only); keys includes key bindings."],
	"bots": ["", "List the playerbots in the world."],
	"invite": ["[name]", "Invite a playerbot (or your target) to your party."],
	"uninvite": ["<name>", "Remove a playerbot from your party."],
	"disband": ["", "Remove every playerbot from your party."],
	"summon": ["", "Bring your party's bots to you."],
	"randomizebots": ["", "Delete every playerbot but your party and friends, and make new random ones."],
	"givebags": ["", "Put a 48-slot bag in every bag slot (what the old bags held stays)."],
	"profession": ["<name> [1-4]", "Learn a profession (herbalism, mining, skinning, enchanting), or up to a rank of it, for free (your targeted playerbot's when one is targeted)."],
	"unlearnprofession": ["<name>", "Forget a profession, its skill and recipes."],
	"skill": ["<profession> <1-300>", "Set a profession's skill (its cap rises to fit)."],
	"maxprofessions": ["", "Every known profession at its rank's cap."],
	"learnrecipes": ["[profession]", "Learn every recipe of your professions, or of one."],
	"proftools": ["", "Put every profession's tools in your bags (Mining Pick, Skinning Knife, the rods)."],
	"profmats": ["<recipe>", "Put a recipe's reagents and tools in your bags."],
	"nodes": ["[herb | ore | name]", "Put a herb or ore node of this zone's kinds (or the one named) just ahead of you."],
	"respawnnodes": ["", "Bring back every emptied herb and ore node now."],
}

var _player: Player
var _world: World
## Creatures made by "spawn", for their names.
var _spawned := 0
const SPAWN_RANKS := { "normal": Enemy.RANK_NORMAL, "elite": Enemy.RANK_ELITE, "boss": Enemy.RANK_BOSS }
var _save: Callable
var _bots: BotManager
## The sky's clouds (main.gd), for the `clouds` command.
var clouds: Clouds
## The hour (main.gd), for the `time` command.
var day: DayCycle
## The lands' weather (main.gd), for the `weather` command.
var weather: Weather
var _ui_scale := 1.0
var _log := RichTextLabel.new()
var _entry := LineEdit.new()
var _history: Array[String] = []
var _history_index := 0


func setup(player: Player, world: World, save: Callable, bots: BotManager = null) -> void:
	_player = player
	_world = world
	_save = save
	_bots = bots
	add_to_group("dev_console")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := ColorRect.new()
	panel.color = BACK
	panel.name = "Panel"
	add_child(panel)
	_log.scroll_following = true
	_log.selection_enabled = true
	_log.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_child(_log)
	_entry.placeholder_text = "Type a command, or help"
	_entry.text_submitted.connect(_on_submitted)
	_entry.gui_input.connect(_on_input_key)
	panel.add_child(_entry)
	get_viewport().size_changed.connect(_layout)
	_layout()
	visible = false
	# A "tele" to a place that wasn't loaded: on to it, once the world's
	# collision is there.
	var place := str(GameState.player_state.get("tele", ""))
	if not place.is_empty() and Settings.developer_tools():
		GameState.player_state.erase("tele")
		for i in 3:
			await get_tree().physics_frame
		run("tele " + place)
	_print("Developer console. Type help for the commands.", ECHO)


func _layout() -> void:
	var window := get_viewport_rect().size
	_ui_scale = Settings.hud_scale(window.y)
	var panel: ColorRect = get_node("Panel")
	panel.size = Vector2(window.x, HEIGHT * _ui_scale)
	var line := roundi((FONT_SIZE + 5) * _ui_scale)
	_log.position = Vector2(4, 2) * _ui_scale
	_log.size = Vector2(window.x - 8 * _ui_scale, panel.size.y - line - 4 * _ui_scale)
	_log.add_theme_font_size_override("normal_font_size", roundi(FONT_SIZE * _ui_scale))
	_entry.position = Vector2(2 * _ui_scale, panel.size.y - line - _ui_scale)
	_entry.size = Vector2(window.x - 4 * _ui_scale, line)
	_entry.add_theme_font_size_override("font_size", roundi(FONT_SIZE * _ui_scale))


func is_open() -> bool:
	return visible


func toggle() -> void:
	visible = not visible
	_player.typing = visible
	if visible:
		_entry.grab_focus.call_deferred()
	else:
		_entry.release_focus()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.physical_keycode == KEY_QUOTELEFT:
		# No console in release builds.
		if not Settings.developer_tools():
			return
		# Typed into another text box, it's only typing.
		if Settings.typing() and get_viewport().gui_get_focus_owner() != _entry:
			return
		# The Developer options can turn the console off; it can always close.
		if visible or Settings.get_value("dev_console"):
			toggle()
		get_viewport().set_input_as_handled()
	elif visible and key and key.pressed and key.physical_keycode == KEY_ESCAPE:
		toggle()
		get_viewport().set_input_as_handled()


## Up and Down step through earlier commands.
func _on_input_key(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or _history.is_empty():
		return
	if key.physical_keycode == KEY_UP:
		_history_index = maxi(_history_index - 1, 0)
	elif key.physical_keycode == KEY_DOWN:
		_history_index = mini(_history_index + 1, _history.size())
	else:
		return
	_entry.text = _history[_history_index] if _history_index < _history.size() else ""
	_entry.caret_column = _entry.text.length()
	_entry.accept_event()


func _on_submitted(text: String) -> void:
	_entry.clear()
	text = text.strip_edges()
	if text.is_empty():
		return
	_history.append(text)
	_history_index = _history.size()
	_print("> " + text, Color(0.8, 0.8, 0.8))
	run(text)


## Runs one command line, prints its result here and returns it (errors start
## with "!"). The Options window's Developer tab runs commands through this too.
func run(text: String) -> String:
	var words := text.split(" ", false)
	if words.is_empty():
		return ""
	var command := words[0].to_lower()
	var args := words.slice(1)
	if not COMMANDS.has(command):
		var unknown := "!Unknown command \"%s\". Type help for the list." % command
		_print(unknown, ERROR, true)
		return unknown
	var result: String = call("_cmd_" + command, args)
	if not result.is_empty():
		_print(result, ERROR if result.begins_with("!") else Color.WHITE, result.begins_with("!"))
	return result


func player() -> Player:
	return _player


func _print(text: String, color: Color, strip_mark := false) -> void:
	if strip_mark:
		text = text.substr(1)
	_log.push_color(color)
	_log.add_text(text + "\n")
	_log.pop()
	if _log.get_paragraph_count() > MAX_LINES:
		_log.remove_paragraph(0)


# Commands. Each returns text to show; text starting with "!" is an error.

func _cmd_help(_args: PackedStringArray) -> String:
	var lines := PackedStringArray()
	for name: String in COMMANDS:
		lines.append(" ".join([name, COMMANDS[name][0]]).strip_edges() + " - " + COMMANDS[name][1])
	return "\n".join(lines)


func _cmd_additem(args: PackedStringArray) -> String:
	if args.is_empty():
		return "!Usage: additem <id or name> [count]"
	var count := 1
	if args.size() > 1 and args[-1].is_valid_int():
		count = maxi(int(args[-1]), 1)
		args = args.slice(0, -1)
	var id := _find_item(" ".join(args))
	if id == 0:
		return "!No item matches \"%s\"." % " ".join(args)
	var left := Inventory.add_item(id, count)
	var name: String = ItemDB.get_item(id).name
	if left >= count:
		return "!Your bags are full."
	return "Added %d %s (%d)%s." % [count - left, name, id, ", bags full" if left > 0 else ""]


func _find_item(query: String) -> int:
	if query.is_valid_int():
		return int(query) if not ItemDB.get_item(int(query)).is_empty() else 0
	ItemDB.get_item(0)
	return _best_match(ItemDB._items, query, "name")


func _cmd_money(args: PackedStringArray) -> String:
	if args.is_empty():
		return "You have %s." % ItemDB.money_text(GameState.money)
	var copper := _parse_money("".join(args))
	if copper == 0:
		return "!Usage: money <copper, or 1g2s3c>"
	GameState.money = maxi(GameState.money + copper, 0)
	return "You have %s." % ItemDB.money_text(GameState.money)


static func _parse_money(text: String) -> int:
	text = text.to_lower()
	if text.is_valid_int():
		return int(text)
	var sign := -1 if text.begins_with("-") else 1
	var total := 0
	var regex := RegEx.create_from_string("(\\d+)([gsc])")
	for found in regex.search_all(text):
		total += int(found.get_string(1)) * { "g": 10000, "s": 100, "c": 1 }[found.get_string(2)]
	return total * sign


func _cmd_level(args: PackedStringArray) -> String:
	if args.is_empty() or not args[0].is_valid_int():
		return "!Usage: level <1-%d>" % ClassicData.MAX_LEVEL
	var level := clampi(int(args[0]), 1, ClassicData.MAX_LEVEL)
	# A targeted playerbot is levelled instead of the player.
	var bot := _player.targeting.target as Bot
	if bot:
		bot.profile.level = level
		bot.profile.xp = 0
		bot.stats.refresh()
		bot.combatant.health = bot.combatant.max_health
		if bot.combatant.has_mana():
			bot.combatant.mana = bot.combatant.max_mana
		bot.progression.leveled_up.emit(level)
		return "%s is now level %d." % [bot.profile.char_name, level]
	GameState.level = level
	GameState.xp = 0
	_player.stats.refresh()
	_player.combatant.health = _player.combatant.max_health
	if _player.combatant.has_mana():
		_player.combatant.mana = _player.combatant.max_mana
	_player.progression.leveled_up.emit(level)
	return "You are now level %d." % level


func _cmd_xp(args: PackedStringArray) -> String:
	if args.is_empty() or not args[0].is_valid_int():
		return "!Usage: xp <amount>"
	_player.progression.add_xp(int(args[0]))
	return "Level %d, %d / %d XP." % [GameState.level, GameState.xp, _player.progression.xp_to_next()]


func _cmd_heal(_args: PackedStringArray) -> String:
	var c := _player.combatant
	if not c.is_alive():
		return "!You are dead."
	c.health = c.max_health
	c.mana = c.max_mana
	return "Fully healed."


func _cmd_god(_args: PackedStringArray) -> String:
	_player.combatant.invulnerable = not _player.combatant.invulnerable
	return "God mode %s." % ("on" if _player.combatant.invulnerable else "off")


func _cmd_fly(_args: PackedStringArray) -> String:
	_player.flying = not _player.flying
	_player.velocity = Vector3.ZERO
	return "Flying %s." % ("on: Space climbs, X sinks" if _player.flying else "off")


func _cmd_kill(_args: PackedStringArray) -> String:
	var target := _player.targeting.target_combatant()
	if target == null or not target.is_alive():
		return "!You have no living target."
	target.take_damage(target.health, _player.combatant)
	return "Killed %s." % target.display_name


func _cmd_learn(args: PackedStringArray) -> String:
	if args.is_empty():
		return "!Usage: learn <id or name>"
	var query := " ".join(args)
	var id := 0
	if query.is_valid_int():
		id = int(query) if not SpellDB.get_spell(int(query)).is_empty() else 0
	else:
		id = _best_match(SpellDB._get_data().spells, query, "SpellName", "SpellLevel")
	if id == 0:
		return "!No spell matches \"%s\"." % query
	var learned := SpellCaster.learn([id])
	if learned.is_empty():
		return "You already know %s." % SpellDB.full_name(SpellDB.get_spell(id))
	return "Learned %s (%d)." % [learned[0], id]


## Everything the class trainer would teach now, rank by rank, as if trained
## in order: the trainer's own rules (level, previous rank, race), no cost.
func _cmd_trainall(_args: PackedStringArray) -> String:
	var lines: Array[String] = [_train_player()]
	# Party bots learn everything their class trains at their level too.
	for member: Node in Party.members:
		var bot := member as Bot
		if bot == null:
			continue
		var before := bot.profile.known_spells.duplicate()
		bot.trained_level = bot.profile.level
		bot.learn_spells()
		bot.stats.refresh()
		var learned: Array[String] = []
		for id: int in bot.profile.known_spells:
			if not id in before:
				learned.append(SpellDB.full_name(SpellDB.get_spell(id)))
		lines.append("%s learned %d spell%s%s" % [bot.profile.char_name, learned.size(), "" if learned.size() == 1 else "s",
			": %s." % ", ".join(learned) if not learned.is_empty() else "."])
	return "
".join(lines)


func _train_player() -> String:
	var list := SpellDB.class_trainer_list(GameState.char_class, GameState.race)
	if list.is_empty():
		return "!Your class has no trainer spells yet."
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.level) < int(b.level))
	var learned: Array[String] = []
	# Learning a rank can make the next one available, so go round until nothing changes.
	var changed := true
	while changed:
		changed = false
		for entry: Dictionary in list:
			if TrainerWindow.entry_state(entry)[0] == "available":
				learned.append_array(SpellCaster.learn(entry.spells))
				changed = true
	if learned.is_empty():
		return "Nothing new to learn at level %d." % GameState.level
	GameState.inventory_changed.emit()
	return "Learned %d spell%s: %s." % [learned.size(), "" if learned.size() == 1 else "s", ", ".join(learned)]


func _cmd_bis(_args: PackedStringArray) -> String:
	var lines: Array[String] = [_bis_line(BestGear.equip_best(), "You're", "You")]
	# Party bots gear up too, by their own builds.
	for member: Node in Party.members:
		var bot := member as Bot
		if bot == null:
			continue
		var result := BestGear.equip_best(bot.profile, bot.bag)
		bot.stats.refresh()
		lines.append(_bis_line(result, "%s is" % bot.profile.char_name, bot.profile.char_name))
	return "
".join(lines)


func _bis_line(result: Dictionary, who_is: String, who: String) -> String:
	var equipped: Array = result.equipped
	var note := " (%d left off: no bag room for what they'd replace)" % result.no_room if result.no_room > 0 else ""
	var build := " for %s" % result.tree if not str(result.tree).is_empty() else ""
	if equipped.is_empty():
		return "%s already in the best gear%s%s." % [who_is, build, note]
	return "%s equipped %d item%s%s: %s%s." % [who, equipped.size(), "" if equipped.size() == 1 else "s", build, ", ".join(equipped), note]


func _cmd_resettalents(_args: PackedStringArray) -> String:
	var spent := Talents.spent(GameState)
	Talents.reset(GameState)
	GameState.inventory_changed.emit()
	return "Took back %d talent point%s." % [spent, "" if spent == 1 else "s"]


## Every bag slot gets the biggest bag (48 slots), for testing the bag window;
## what a bag held before stays in it, as the new one is bigger.
func _cmd_givebags(_args: PackedStringArray) -> String:
	var biggest := WorldDrops.bag(48)
	for i in GameState.BAG_SLOTS:
		GameState.bags[i] = { "id": biggest, "count": 1 }
		Inventory._resize_container(i + 1, int(ItemDB.get_item(biggest).ContainerSlots))
	GameState.inventory_changed.emit()
	return "Four 48-slot bags in your bag slots."


# Professions.

## Whose professions a command changes: the targeted playerbot's, else yours.
func _prof_profile() -> CharacterProfile:
	var bot := _player.targeting.target as Bot
	return bot.profile if bot else GameState


func _prof_who(profile: CharacterProfile) -> String:
	return "You" if profile == GameState else profile.char_name


func _cmd_profession(args: PackedStringArray) -> String:
	if args.is_empty():
		return "!Usage: profession <herbalism | mining | skinning | enchanting> [1-4]"
	var name := Professions.find(args[0])
	if name.is_empty():
		return "!No profession called %s." % args[0]
	var profile := _prof_profile()
	var rank := clampi(int(args[1]), 1, 4) if args.size() > 1 and args[1].is_valid_int() else maxi(Professions.rank_of(profile, name) + 1, 1)
	if Professions.rank_of(profile, name) >= rank:
		return "!%s already know %s %s." % [_prof_who(profile), Professions.rank_name(name, rank), Professions.title(name)]
	if not Professions.knows(profile, name) and Professions.known(profile).size() >= Professions.MAX_PRIMARY:
		return "!%s already know two professions." % _prof_who(profile)
	for r in range(Professions.rank_of(profile, name) + 1, rank + 1):
		Professions.learn_rank(profile, name, r)
	GameState.inventory_changed.emit()
	return "%s learned %s %s (%d/%d)." % [_prof_who(profile), Professions.rank_name(name, rank), Professions.title(name),
		Professions.value(profile, name), Professions.max_value(profile, name)]


func _cmd_unlearnprofession(args: PackedStringArray) -> String:
	var name := Professions.find(args[0]) if not args.is_empty() else ""
	var profile := _prof_profile()
	if name.is_empty() or not Professions.knows(profile, name):
		return "!Usage: unlearnprofession <a profession you know>"
	Professions.unlearn(profile, name)
	GameState.inventory_changed.emit()
	return "%s forgot %s." % [_prof_who(profile), Professions.title(name)]


func _cmd_skill(args: PackedStringArray) -> String:
	if args.size() < 2 or not args[1].is_valid_int():
		return "!Usage: skill <profession> <1-300>"
	var name := Professions.find(args[0])
	var profile := _prof_profile()
	if name.is_empty() or not Professions.knows(profile, name):
		return "!%s don't know %s." % [_prof_who(profile), args[0]]
	Professions.set_value(profile, name, int(args[1]))
	return "%s: %d/%d." % [Professions.title(name), Professions.value(profile, name), Professions.max_value(profile, name)]


func _cmd_maxprofessions(_args: PackedStringArray) -> String:
	var profile := _prof_profile()
	if Professions.known(profile).is_empty():
		return "!%s know no professions." % _prof_who(profile)
	Professions.max_all(profile)
	return ", ".join(Professions.known(profile).map(func(n: String) -> String:
		return "%s %d/%d" % [Professions.title(n), Professions.value(profile, n), Professions.max_value(profile, n)]))


func _cmd_learnrecipes(args: PackedStringArray) -> String:
	var profile := _prof_profile()
	var only := Professions.find(args[0]) if not args.is_empty() else ""
	if not args.is_empty() and only.is_empty():
		return "!No profession called %s." % args[0]
	var learned := Professions.learn_all_recipes(profile, only)
	return "%s learned %d recipe%s." % [_prof_who(profile), learned.size(), "" if learned.size() == 1 else "s"]


## Every profession's tools: the gathering tools and the Enchanting rods its
## recipes need.
func _cmd_proftools(_args: PackedStringArray) -> String:
	var tools := {}
	for name: String in ProfessionDB.NAMES:
		for id: Variant in ProfessionDB.profession(name).get("tools", []):
			tools[int(id)] = true
		for recipe_id in ProfessionDB.recipes_of(name):
			for id: Variant in ProfessionDB.recipe(recipe_id).get("tools", []):
				tools[int(id)] = true
	var given: Array[String] = []
	for id: int in tools:
		if Inventory.count_item(id) == 0 and GameState.add_item(id, 1) == 0:
			given.append(str(ItemDB.get_item(id).get("name", id)))
	GameState.inventory_changed.emit()
	return "Gave %s." % ", ".join(given) if not given.is_empty() else "!You have every tool already (or no room)."


func _cmd_profmats(args: PackedStringArray) -> String:
	if args.is_empty():
		return "!Usage: profmats <recipe name or spell id>"
	var query := " ".join(args)
	var id := int(query) if query.is_valid_int() else 0
	if id == 0:
		var recipes := {}
		for name: String in ProfessionDB.NAMES:
			for recipe_id in ProfessionDB.recipes_of(name):
				recipes[str(recipe_id)] = SpellDB.get_spell(recipe_id)
		id = _best_match(recipes, query, "SpellName")
	var recipe := ProfessionDB.recipe(id)
	if recipe.is_empty():
		return "!No recipe called %s." % query
	var given: Array[String] = []
	for pair: Array in recipe.get("reagents", []):
		GameState.add_item(int(pair[0]), int(pair[1]))
		given.append("%dx %s" % [int(pair[1]), ItemDB.get_item(int(pair[0])).get("name", pair[0])])
	for tool: Variant in recipe.get("tools", []):
		if Inventory.count_item(int(tool)) == 0:
			GameState.add_item(int(tool), 1)
			given.append(str(ItemDB.get_item(int(tool)).get("name", tool)))
	GameState.inventory_changed.emit()
	return "%s: %s." % [SpellDB.full_name(SpellDB.get_spell(id)), ", ".join(given)]


## A herb or ore node ahead, of this zone's kinds or the one named.
func _cmd_nodes(args: PackedStringArray) -> String:
	var zone := _world.zone_at(_player.global_position)
	if zone == null or zone.gather_field == null:
		return "!No herbs or ore here."
	var query := " ".join(args).to_lower()
	var kind := "ore" if query == "ore" else "herb"
	var entry := 0
	if query != "" and query != "herb" and query != "ore":
		for id: String in ProfessionDB.data().nodes:
			var node: Dictionary = ProfessionDB.data().nodes[id]
			if str(node.name).to_lower().contains(query):
				entry = int(id)
				kind = str(node.kind)
				break
		if entry == 0:
			return "!No herb or ore called %s." % query
	else:
		entry = zone.gather_field._pick(kind)
	var thing := GatherNode.new()
	thing.kind = kind
	thing.entry = entry
	thing.field = zone.gather_field
	var forward := Vector3(-sin(_player.facing), 0, -cos(_player.facing))
	var at := _player.global_position + forward * 3.0
	thing.position = Vector3(at.x, zone.ground_height(at.x, at.z), at.z) - zone.gather_field.global_position
	zone.gather_field.add_child(thing)
	return "%s ahead (needs %s %d)." % [thing.node_name(), Professions.title(thing.profession()), thing.skill_needed()]


func _cmd_respawnnodes(_args: PackedStringArray) -> String:
	var count := 0
	for zone in _world.zones:
		if zone.gather_field:
			count += zone.gather_field.respawn_all()
	return "Brought back %d herb and ore node%s." % [count, "" if count == 1 else "s"]


## Starts the character over, as Shift+F12 does. Asks for "confirm" first.
func _cmd_reset(args: PackedStringArray) -> String:
	if args.is_empty() or args[0] != "confirm":
		return "!This starts %s over at level 1: items, money, quests and spells are lost. Type \"reset confirm\" to do it." % GameState.char_name
	GameState.reset_character()
	get_tree().reload_current_scene.call_deferred()
	return "Starting %s over." % GameState.char_name


## The id of the entry whose `field` matches the query: an exact name first,
## then the shortest name containing it. Ties go to the highest `rank_field`.
func _best_match(table: Dictionary, query: String, field: String, rank_field := "") -> int:
	query = query.to_lower()
	var best := 0
	var best_score := INF
	for key: String in table:
		var name := str(table[key].get(field, "")).to_lower()
		if not name.contains(query):
			continue
		var rank := int(table[key].get(rank_field, 0)) if not rank_field.is_empty() else 0
		# Exact match, then shorter name, then higher rank.
		var score := (0.0 if name == query else 1e6) + name.length() * 1000.0 - rank
		if score < best_score:
			best = int(key)
			best_score = score
	return best


func _cmd_speed(args: PackedStringArray) -> String:
	if args.is_empty() or not args[0].is_valid_float():
		return "Speed is x%.2f." % _player.speed_scale
	_player.speed_scale = clampf(float(args[0]), 0.1, 20.0)
	return "Speed is x%.2f." % _player.speed_scale


func _cmd_weather(args: PackedStringArray) -> String:
	if weather == null:
		return "There's no weather here."
	if not args.is_empty():
		var kind := args[0].to_lower()
		if kind == "auto":
			weather.force("")
		elif kind == "lightning":
			weather.strike()
			return "Lightning."
		elif Weather.NAMES.has(kind):
			weather.force(kind)
		else:
			return "!Usage: weather [%s | lightning | auto]" % " | ".join(Weather.NAMES.keys())
	return weather.report()


func _cmd_time(args: PackedStringArray) -> String:
	if day == null:
		return "There's no sky here."
	if not args.is_empty():
		var what := args[0].to_lower()
		# "21:30" as 21.5.
		if what.count(":") == 1 and what.replace(":", "").is_valid_int():
			what = str(float(what.get_slice(":", 0)) + float(what.get_slice(":", 1)) / 60.0)
		if what == "auto" or what == "stop":
			day.stopped = what == "stop"
		elif DayCycle.PARTS.has(what) or what.is_valid_float():
			day.hour = DayCycle.PARTS[what] if DayCycle.PARTS.has(what) else fposmod(float(what), 24.0)
			day.update()
			if clouds != null:
				clouds.settle()
		else:
			return "!Usage: time [0-24 | 21:30 | dawn | day | dusk | night | stop | auto]"
	return "%s, %s%s." % [day.clock(), day.part().to_lower(), " (always day: the Day and Night option is off)" if not day.on else " (stopped)" if day.stopped else ""]


func _cmd_clouds(args: PackedStringArray) -> String:
	if clouds == null:
		return "There's no sky here."
	if not args.is_empty() and args[0] == "auto":
		clouds.hold(-1.0)
	elif not args.is_empty() and args[0].is_valid_float():
		clouds.hold(clampf(float(args[0]), 0.0, 1.0), true)
	return "Cloudiness %.2f (%s)." % [clouds.cloudiness, "held" if clouds.is_held() else "wandering on its own"]


func _cmd_tele(args: PackedStringArray) -> String:
	var at := _world.start_zone_here(GameState.race).graveyard + Vector3.UP * 0.5
	if args.size() == 2 and args[0].is_valid_float() and args[1].is_valid_float():
		var x := float(args[0])
		var z := float(args[1])
		at = Vector3(x, _world.height_at(x, z) + 0.5, z)
	elif args.is_empty():
		return "!Usage: tele <place>, tele <zone>, tele <x> <z>, or tele spawn (places lists the places)"
	elif args.size() != 1 or args[0].to_lower() != "spawn":
		var wanted := _plain(" ".join(args))
		var found: Zone = null
		for zone in _world.zones:
			if _plain(zone.zone_name).begins_with(wanted):
				found = zone
		if found:
			at = found.graveyard + Vector3.UP * 0.5
		else:
			# A zone not built here (another continent, or zones not yet
			# joined to these): saved there, and the game reloaded to build it.
			for zone_name in World.all_zone_names():
				if _plain(zone_name).begins_with(wanted) and World.zone_exists(zone_name):
					return _change_continent(zone_name)
			var place := _find_place(wanted)
			if place.is_empty():
				return "!No place called \"%s\" (places lists them)." % " ".join(args)
			return _go_to_place(place[0], place[1])
	_put_player(at)
	return "Teleported to %.1f, %.1f." % [at.x, at.z]


## For each pair of zones here sharing a border, the most their heights
## differ along it (every 2.5 yards), and where: their ground must meet.
func _cmd_seams(_args: PackedStringArray) -> String:
	var worst := {}
	for zone in _world.zones:
		var rect := zone.square_rect()
		var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
		for side in 4:
			var a: Vector2 = corners[side]
			var b: Vector2 = corners[(side + 1) % 4]
			var out := (a - b).orthogonal().normalized()
			var count := int(a.distance_to(b) / 2.5)
			for i in count + 1:
				var point := a.lerp(b, float(i) / count)
				for other in _world.zones:
					if other == zone or not (other.in_square(point + out) or other.in_square(point - out)):
						continue
					var pair := "%s / %s" % [zone.zone_name, other.zone_name]
					var gap := absf(zone.height_at(point.x, point.y) - other.height_at(point.x, point.y))
					if gap >= float(worst.get(pair, [-1.0])[0]):
						worst[pair] = [gap, point]
	var lines := PackedStringArray()
	var most := 0.0
	for pair: String in worst:
		lines.append("%s: %.3f at %s" % [pair, worst[pair][0], worst[pair][1]])
		most = maxf(most, worst[pair][0])
	lines.insert(0, "Most apart: %.2f" % most)
	return "No zones here share a border." if lines.is_empty() else "\n".join(lines)


## How much of a concept's drawn floor the built ground keeps at least this
## share of, inside and round each shape, for it to match.
static var CONCEPT_MATCH := 0.9
## Yards in from a floor's outline its inside is sampled, and out from it its
## walls are, so the rim's own wander counts for nothing.
static var CONCEPT_INSET := 3.0
static var CONCEPT_OUTSET := 7.0
## How far a built road may run from the concept's drawn line (concept).
static var CONCEPT_ROAD := 25.0
## How near its drawn line a river's water must lie (the concept command).
static var CONCEPT_RIVER := 12.0


## Compares the built ground with the shapes a zone concept's drawing wrote
## (`shapes.json`): each floor's inside must be level at its floor's height
## (the first floor's middle, plus its `rise`), the ground just outside its
## outline walled (2 yards higher) wherever no other shape or way lies, each
## way's line level at the floor, and a platform level. A building's outline
## only covers what lies under it.
func _cmd_concept(args: PackedStringArray) -> String:
	if args.is_empty():
		return "!Name a concept: concept ironmaw"
	var path := "res://docs/concepts/zones/%s/shapes.json" % args[0]
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		return "!No shapes at %s." % path
	var zone: Zone = null
	for each in _world.zones:
		if each.zone_name == data.zone:
			zone = each
	if zone == null:
		return "!%s isn't built here." % data.zone
	var lines := PackedStringArray()
	var all_good := true
	# A zone's places, roads, passes and water (drawn as spots and lines).
	var shapes: Array = []
	for shape: Dictionary in data.shapes:
		if shape.kind in ["place", "road", "pass", "water", "river"]:
			var result := _concept_spot(zone, shape)
			all_good = all_good and not result.ends_with(CONCEPT_OFF)
			lines.append(result)
		else:
			shapes.append(shape)
	var outlines: Array = []
	for shape: Dictionary in shapes:
		var points := PackedVector2Array()
		for p: Array in shape.get("outline", shape.get("line", [])):
			points.append(Vector2(p[0], p[1]))
		outlines.append(points)
	var floor_y := 0.0
	if not outlines.is_empty():
		var first: PackedVector2Array = outlines[0]
		var middle := Vector2.ZERO
		for p in first:
			middle += p
		middle /= first.size()
		floor_y = zone.height_at(middle.x, middle.y)
	var inside_any := func(point: Vector2, skip: int, margin: float) -> bool:
		for i in shapes.size():
			if i == skip:
				continue
			var line: PackedVector2Array = outlines[i]
			if shapes[i].has("line"):
				for k in line.size() - 1:
					if point.distance_to(Geometry2D.get_closest_point_to_segment(point, line[k], line[k + 1])) < float(shapes[i].half) + margin:
						return true
			elif Geometry2D.is_point_in_polygon(point, line) or _outline_distance(point, line) < margin:
				return true
		return false
	for i in shapes.size():
		var shape: Dictionary = shapes[i]
		var outline: PackedVector2Array = outlines[i]
		var want := floor_y + float(shape.get("rise", 0.0))
		var inside := [0, 0]
		var walled := [0, 0]
		var missed := Vector2.INF
		if shape.kind == "building":
			# Only there to cover what's under it.
			continue
		if shape.has("line"):
			if shape.kind == "way":
				for k in outline.size() - 1:
					var steps := int(outline[k].distance_to(outline[k + 1]) / 2.0)
					for j in steps + 1:
						var p := outline[k].lerp(outline[k + 1], float(j) / maxi(steps, 1))
						inside[1] += 1
						if absf(zone.height_at(p.x, p.y) - want) < 0.6:
							inside[0] += 1
		else:
			var box := Rect2(outline[0], Vector2.ZERO)
			for p in outline:
				box = box.expand(p)
			var heights: Array[float] = []
			for x in range(int(box.position.x), int(box.end.x) + 1, 2):
				for z in range(int(box.position.y), int(box.end.y) + 1, 2):
					var p := Vector2(x, z)
					if not Geometry2D.is_point_in_polygon(p, outline) or _outline_distance(p, outline) < CONCEPT_INSET:
						continue
					# A shape drawn later covers this one.
					var covered := false
					for j in range(i + 1, shapes.size()):
						if not shapes[j].has("line") and Geometry2D.is_point_in_polygon(p, outlines[j] as PackedVector2Array):
							covered = true
					if covered:
						continue
					var h := zone.height_at(p.x, p.y)
					heights.append(h)
					inside[1] += 1
					if shape.kind == "floor" and absf(h - want) < 0.6:
						inside[0] += 1
			if shape.kind == "platform" and not heights.is_empty():
				heights.sort()
				var mid: float = heights[heights.size() / 2]
				for h in heights:
					if absf(h - mid) < 0.6:
						inside[0] += 1
			if shape.kind == "floor":
				for k in outline.size():
					var a := outline[k]
					var b := outline[(k + 1) % outline.size()]
					var normal := (b - a).orthogonal().normalized()
					var p := (a + b) / 2.0 + normal * CONCEPT_OUTSET
					if Geometry2D.is_point_in_polygon(p, outline):
						p = (a + b) / 2.0 - normal * CONCEPT_OUTSET
					if inside_any.call(p, i, 2.0):
						continue
					walled[1] += 1
					if zone.height_at(p.x, p.y) > want + 2.0:
						walled[0] += 1
					elif missed == Vector2.INF:
						missed = p
		var line := shape.name as String
		var good := true
		if inside[1] > 0:
			var share: float = float(inside[0]) / inside[1]
			good = good and share >= CONCEPT_MATCH
			line += ": %s %d%%" % ["level" if shape.kind != "way" else "floor along it", roundi(share * 100.0)]
		if walled[1] > 0:
			var share: float = float(walled[0]) / walled[1]
			good = good and share >= CONCEPT_MATCH
			line += ", walled round it %d%%" % roundi(share * 100.0)
		if inside[1] == 0 and walled[1] == 0:
			line += ": not measured"
		if not good:
			line += CONCEPT_OFF
			if missed != Vector2.INF:
				line += " (open at %.0f, %.0f)" % [missed.x, missed.y]
		all_good = all_good and good
		lines.append(line)
	lines.insert(0, "All shapes match the concept." if all_good else "!Some shapes are off the concept (under %d%%)." % roundi(CONCEPT_MATCH * 100.0))
	return "\n".join(lines)


const CONCEPT_OFF := "  <- off the concept"


## A concept's spot or line against the zone: a place in its layout by that
## name within its drawn circle; a road the zone's roads (or a pass) follow
## within CONCEPT_ROAD yards all along; a pass whose line crosses near the
## drawn spot, open or shut as drawn; an oasis or lake whose middle is under
## its water.
func _concept_spot(zone: Zone, shape: Dictionary) -> String:
	var name := str(shape.name)
	match str(shape.kind):
		"place":
			var at := Vector2(shape.at[0], shape.at[1])
			for place: Array in zone.places:
				if str(place[0]).to_lower() == name.to_lower():
					var off := (place[1] as Vector2).distance_to(at)
					if off <= float(shape.radius):
						return "%s: placed %.0f yards from where it's drawn" % [name, off]
					return "%s: %.0f yards from where it's drawn%s" % [name, off, CONCEPT_OFF]
			return "%s: not in the zone's places%s" % [name, CONCEPT_OFF]
		"road":
			var built: Array = []
			var roads: Variant = zone.get("ROADS")
			if roads is Array:
				built = roads
			for each: Dictionary in zone.passes():
				built.append(each.line)
			var drawn: Array = shape.line
			var near := 0
			var count := 0
			var worst := Vector2.ZERO
			var worst_off := 0.0
			for k in drawn.size() - 1:
				var a := Vector2(drawn[k][0], drawn[k][1])
				var b := Vector2(drawn[k + 1][0], drawn[k + 1][1])
				var steps := maxi(1, int(a.distance_to(b) / 10.0))
				for j in steps + 1:
					var p := a.lerp(b, float(j) / steps)
					var best := INF
					for line: Array in built:
						best = minf(best, Zone.distance_to_line(p, line))
					count += 1
					if best <= CONCEPT_ROAD:
						near += 1
					elif best > worst_off:
						worst_off = best
						worst = p
			var share := float(near) / maxi(count, 1)
			var text := "%s: on its line %d%%" % [name, roundi(share * 100.0)]
			if share < CONCEPT_MATCH:
				text += " (%.0f yards off at %.0f, %.0f)%s" % [worst_off, worst.x, worst.y, CONCEPT_OFF]
			return text
		"pass":
			var at := Vector2(shape.at[0], shape.at[1])
			for each: Dictionary in zone.passes():
				if Zone.distance_to_line(at, each.line) < 30.0:
					var open := not Zone.shut(each)
					if open == bool(shape.get("open", true)):
						return "%s: %s as drawn" % [name, "open" if open else "shut"]
					return "%s: %s, drawn %s%s" % [name, "open" if open else "shut", "shut" if open else "open", CONCEPT_OFF]
			return "%s: no pass there%s" % [name, CONCEPT_OFF]
		"water":
			var at := Vector2(shape.at[0], shape.at[1])
			var level: float = zone.get("WATER_LEVEL") if zone.get("WATER_LEVEL") != null else Zone.SEA_LEVEL
			var wet := 0
			var spots := [at]
			for k in 8:
				spots.append(at + Vector2.from_angle(TAU * k / 8.0) * float(shape.radius) * 0.4)
			for p: Vector2 in spots:
				if zone.height_at(p.x, p.y) < level:
					wet += 1
			var text := "%s: under water %d of %d" % [name, wet, spots.size()]
			return text if wet == spots.size() else text + CONCEPT_OFF
		"river":
			# Water within CONCEPT_RIVER yards of the drawn line all along it,
			# where its land is the zone's.
			var level: float = zone.get("WATER_LEVEL") if zone.get("WATER_LEVEL") != null else Zone.SEA_LEVEL
			var drawn: Array = shape.line
			var wet := 0
			var count := 0
			var worst := Vector2.INF
			for k in drawn.size() - 1:
				var a := Vector2(drawn[k][0], drawn[k][1])
				var b := Vector2(drawn[k + 1][0], drawn[k + 1][1])
				var steps := maxi(1, int(a.distance_to(b) / 10.0))
				for j in steps:
					var p := a.lerp(b, float(j) / steps)
					if not zone.on_land(p) and not zone.in_square(p):
						continue
					count += 1
					var found := false
					for r: float in [0.0, CONCEPT_RIVER * 0.5, CONCEPT_RIVER]:
						for d in (1 if r == 0.0 else 8):
							var q := p + Vector2.from_angle(TAU * d / 8.0) * r
							if zone.height_at(q.x, q.y) < level:
								found = true
								break
						if found:
							break
					if found:
						wet += 1
					elif worst == Vector2.INF:
						worst = p
			var share := float(wet) / maxi(count, 1)
			var text := "%s: water along it %d%%" % [name, roundi(share * 100.0)]
			if share < CONCEPT_MATCH:
				text += " (dry at %.0f, %.0f)%s" % [worst.x, worst.y, CONCEPT_OFF]
			return text
	return "%s: not measured" % name


static func _outline_distance(point: Vector2, outline: PackedVector2Array) -> float:
	var nearest := INF
	for k in outline.size():
		nearest = minf(nearest, point.distance_to(Geometry2D.get_closest_point_to_segment(point, outline[k], outline[(k + 1) % outline.size()])))
	return nearest


func _cmd_places(args: PackedStringArray) -> String:
	var wanted := _plain(" ".join(args))
	var lines := PackedStringArray()
	for zone_name in World.all_zone_names():
		if not World.zone_exists(zone_name):
			continue
		# Unasked, the zone you're in; "all" for every zone.
		if wanted.is_empty() and zone_name != _world.zone_at(_player.global_position).zone_name:
			continue
		if not wanted.is_empty() and wanted != "all" and not _plain(zone_name).begins_with(wanted):
			continue
		lines.append("%s: %s" % [zone_name, ", ".join(places_of(zone_name).map(func(place: ZonePlace) -> String: return place.name))])
	return "!No zone called \"%s\"." % " ".join(args) if lines.is_empty() else "\n".join(lines)


## The named places of a zone's layout, whether it's built here or not.
static func places_of(zone_name: String) -> Array:
	for which: String in World.CONTINENTS:
		if World.CONTINENTS[which].has(zone_name):
			var layout := ZoneLayouts.of(str(World.CONTINENTS[which][zone_name]).get_file().get_basename())
			return layout.places if layout else []
	return []


## A name as "tele" compares it: lower case, no "the" and no apostrophes.
static func _plain(text: String) -> String:
	return text.to_lower().strip_edges().trim_prefix("the ").replace("'", "")


## [zone name, ZonePlace] of the place a name means, or []: the same name
## first, then one starting with it, then one holding it; zones built here
## before the others.
func _find_place(wanted: String) -> Array:
	var best := []
	var best_score := 0
	for zone_name in World.all_zone_names():
		if not World.zone_exists(zone_name):
			continue
		for place: ZonePlace in places_of(zone_name):
			var plain := _plain(place.name)
			var score := 6 if plain == wanted else (4 if plain.begins_with(wanted) else (2 if plain.contains(wanted) else 0))
			if score > 0 and _world.zone_named(zone_name):
				score += 1
			if score > best_score:
				best_score = score
				best = [zone_name, place]
	return best


## To a named place: at once in the zones built here, else saved in its zone
## and the game reloaded there, which goes on to the place (setup).
func _go_to_place(zone_name: String, place: ZonePlace) -> String:
	var zone := _world.zone_named(zone_name)
	if zone == null:
		return _change_continent(zone_name, place.name)
	# A cave's place is before its mouth, facing in.
	for cave in zone.caves:
		if cave.name == place.name:
			var out := Vector2(sin(float(cave.facing)), cos(float(cave.facing)))
			_put_player(_standing_spot(cave.mouth + out * CAVE_DOORSTEP, 4.0))
			_player.facing = atan2(out.x, out.y)
			return "Teleported to %s (%s)." % [place.name, zone_name]
	_put_player(_standing_spot(place.center, place.radius))
	return "Teleported to %s (%s)." % [place.name, zone_name]


## The Developer tab's Teleport: to a zone's nth place, or its graveyard (-1).
func tele_to(zone_name: String, index: int) -> String:
	var places := places_of(zone_name)
	return run("tele " + zone_name) if index < 0 or index >= places.size() else _go_to_place(zone_name, places[index])


func zone_name() -> String:
	return _world.zone_at(_player.global_position).zone_name


func _put_player(at: Vector3) -> void:
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()


## Yards before a cave's mouth "tele" puts you.
static var CAVE_DOORSTEP := 7.0
## Yards a raised floor (a keep's terrace, a pier) may stand over the ground
## for "tele" to put you on it; higher is taken for a roof.
static var TELE_HIGHEST_FLOOR := 9.0


## The nearest place to a point with room to stand: on open dry ground close
## by, else on a low floor over it, else on dry ground further out.
func _standing_spot(around: Vector2, radius: float) -> Vector3:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.5
	shape.height = 1.9
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = shape
	ask.collision_mask = 1
	var space := _player.get_world_3d().direct_space_state
	for pass_: Array in [[12.0, 0.0], [12.0, TELE_HIGHEST_FLOOR], [radius + 60.0, 0.0]]:
		var reach := 0.0
		while reach <= pass_[0]:
			var around_it := 1 if reach == 0.0 else 12
			for turn in around_it:
				var point := around + Vector2.from_angle(TAU * turn / around_it) * reach
				var ground := _world.height_at(point.x, point.y)
				if pass_[1] == 0.0 and ground < _world.zone_at(Vector3(point.x, 0, point.y)).spawn_water + 0.2:
					continue
				var up := 0.0
				while up <= pass_[1]:
					ask.transform.origin = Vector3(point.x, ground + up + 1.35, point.y)
					if space.intersect_shape(ask, 1).is_empty():
						return Vector3(point.x, ground + up + 0.4, point.y)
					up += 0.5
			reach += 2.0
	return Vector3(around.x, _world.height_at(around.x, around.y) + 0.5, around.y)


## A random creature (one whose name holds any other words given) at a level and rank, straight ahead
## and 8 yards beyond the range it would attack from. It stands still, and its
## corpse is gone for good after 5 minutes (it isn't saved).
func _cmd_spawn(args: PackedStringArray) -> String:
	var level := GameState.level
	var rank := Enemy.RANK_NORMAL
	var named: PackedStringArray = []
	for arg in args:
		var word := arg.to_lower()
		if word.is_valid_int():
			level = clampi(int(word), 1, ClassicData.MAX_LEVEL + 3)
		elif SPAWN_RANKS.has(word):
			rank = SPAWN_RANKS[word]
		else:
			named.append(word)
	var entries := Enemy.creature_entries()
	# Only creatures whose names hold every other word given ("spawn zombie").
	if not named.is_empty():
		entries = entries.filter(func(entry: int) -> bool:
			var name_text := str(Enemy.creature_data(entry).get("Name", "")).to_lower()
			return Array(named).all(func(word: String) -> bool: return name_text.contains(word)))
		if entries.is_empty():
			return "!No creature is called \"%s\"." % " ".join(named)
	if entries.is_empty() or _world == null:
		return "!No creatures to spawn here."
	var enemy: Enemy = AshfordVale.ENEMY_SCENE.instantiate()
	enemy.creature_entry = entries.pick_random()
	enemy.level_override = level
	enemy.rank_override = rank
	enemy.temporary = true
	enemy.respawn_override = 300.0
	enemy.wander_override = 0.0
	_spawned += 1
	enemy.name = "Spawned_%d" % _spawned
	# Classic aggro range: 20 yards at the same level, a yard less per level
	# you're above it, a yard more per level below (Enemy.aggro_radius).
	var reach := maxf(20.0 - maxi(GameState.level - level, -25), 5.0) + 8.0
	var at := _player.global_position
	for turn in 8:
		var angle := _player.facing + turn * TAU / 8.0
		var point := _player.global_position + Basis(Vector3.UP, angle) * Vector3.FORWARD * reach
		if _world.height_at(point.x, point.z) > AshfordVale.WATER_LEVEL + 0.3:
			at = Vector3(point.x, _world.height_at(point.x, point.z) + 0.1, point.z)
			break
	enemy.position = at
	var zone := _world.zone_at(at)
	var creatures := zone.get_node_or_null("Creatures") if zone else null
	(creatures if creatures else _world).add_child(enemy)
	if _bots:
		_bots.creatures_changed()
	var kind := "" if rank == Enemy.RANK_NORMAL else (" boss" if rank == Enemy.RANK_BOSS else " elite")
	return "Spawned a level %d%s %s %d yards away." % [enemy.level, kind, enemy.combatant.display_name, roundi(_player.global_position.distance_to(at))]


## Exports the zone you're in for Blender and opens it there with the zone
## edit script (tools/zones/zone_edit.py), whose Save Edits writes the zone's
## edit layers; the game shows them after a reload.
func _cmd_editzone(_args: PackedStringArray) -> String:
	var zone := _world.zone_at(_player.global_position)
	if zone == null:
		return "You're in no zone."
	var out := ZoneEdits.export(zone)
	if not DirAccess.dir_exists_absolute(out):
		return out
	if not FileAccess.file_exists(ZoneEdits.BLENDER):
		return "Exported to %s, but Blender isn't at %s." % [out, ZoneEdits.BLENDER]
	var script := ProjectSettings.globalize_path("res://tools/zones/zone_edit.py")
	OS.create_process(ZoneEdits.BLENDER, ["--python", script, "--", out])
	return "Opening %s in Blender. Save Edits there, then Reload Game." % zone.zone_name


## The character and creature models there are: each assets/models/<name>/
## folder holding <name>.glb.
static func model_names() -> Array[String]:
	var names: Array[String] = []
	for folder in DirAccess.get_directories_at("res://assets/models"):
		if FileAccess.file_exists("res://assets/models/%s/%s.glb" % [folder, folder]):
			names.append(folder)
	names.sort()
	return names


## Where a model's build keeps its .blend: tools/models/human/ for the races
## (races.json), else tools/models/beasts/.
static func model_blend(model: String) -> String:
	var races = JSON.parse_string(FileAccess.get_file_as_string("res://tools/models/human/races.json"))
	var folder := "human" if races is Dictionary and races.has(model) else "beasts"
	return ProjectSettings.globalize_path("res://tools/models/%s/%s.blend" % [folder, model])


## Opens a model in Blender with tools/models/model_panel.py: its .blend
## when one has been built, else an empty file the panel builds it in.
func _cmd_editmodel(args: PackedStringArray) -> String:
	if args.is_empty():
		return "!Name a model: " + ", ".join(model_names())
	var model := args[0].to_lower()
	if not model in model_names():
		return "!No model %s. Models: %s" % [model, ", ".join(model_names())]
	if not FileAccess.file_exists(ZoneEdits.BLENDER):
		return "!Blender isn't at %s." % ZoneEdits.BLENDER
	var panel := ProjectSettings.globalize_path("res://tools/models/model_panel.py")
	var blend := model_blend(model)
	var arguments: PackedStringArray = []
	if FileAccess.file_exists(blend):
		arguments.append(blend)
	arguments.append_array(["--python", panel, "--", model])
	OS.create_process(ZoneEdits.BLENDER, arguments)
	return "Opening %s in Blender: the AI RPG tab in the sidebar (N). Rebuild and Export there, then Reload Game." % model


func _cmd_rebuildzone(_args: PackedStringArray) -> String:
	var zone := _world.zone_at(_player.global_position)
	if zone == null:
		return "You're in no zone."
	ZoneLayouts.reload_file(ZoneLayouts.DIR + zone.layout_key() + ".tres")
	var started := Time.get_ticks_msec()
	var fresh := _world.rebuild_zone(zone)
	if not fresh:
		return "!Couldn't rebuild %s." % zone.zone_name
	return "Rebuilt %s (%.1f s)." % [fresh.zone_name, (Time.get_ticks_msec() - started) / 1000.0]


func _cmd_pos(_args: PackedStringArray) -> String:
	var p := _player.global_position
	return "x %.1f  y %.1f  z %.1f  facing %d°" % [p.x, p.y, p.z, roundi(rad_to_deg(_player.facing))]


func _cmd_repair(_args: PackedStringArray) -> String:
	var money := GameState.money
	GameState.money += Inventory.repair_all_cost()
	var error := Inventory.repair_all()
	GameState.money = money
	return "!" + error if not error.is_empty() else "All gear repaired."


func _cmd_respawn(_args: PackedStringArray) -> String:
	var count := 0
	for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.state == Enemy.State.DEAD and not enemy.left_behind:
			enemy.respawn_at = 0.0
			count += 1
	return "Respawning %d creatures." % count


func _cmd_shipdefaults(args: PackedStringArray) -> String:
	if "clear" in args:
		return Settings.clear_shipped()
	return Settings.write_shipped("keys" in args)


func _cmd_bots(_args: PackedStringArray) -> String:
	if _bots == null or _bots.bots().is_empty():
		return "No playerbots in the world."
	var lines := PackedStringArray()
	for bot in _bots.bots():
		var where := "party" if Party.is_member(bot) else "%d yd away" % _player.global_position.distance_to(bot.global_position)
		lines.append("%s: level %d %s %s, %s%s" % [
			bot.profile.char_name, bot.profile.level, ClassicData.RACE_NAMES[bot.profile.race],
			ClassicData.CLASS_NAMES[bot.profile.char_class], where, "" if bot.combatant.is_alive() else ", dead",
		])
	return "\n".join(lines)


## A bot named in the arguments, or the targeted one.
func _bot_from(args: PackedStringArray) -> Bot:
	if args.is_empty():
		return _player.targeting.target as Bot
	return _bots.find_bot(args[0]) if _bots else null


func _cmd_invite(args: PackedStringArray) -> String:
	var bot := _bot_from(args)
	if bot == null:
		return "!No such playerbot. Target one, or give a name (see bots)."
	Party.invite(bot)
	return "Invited %s." % bot.profile.char_name


func _cmd_uninvite(args: PackedStringArray) -> String:
	var bot := _bot_from(args)
	if bot == null or not Party.is_member(bot):
		return "!That playerbot isn't in your party."
	Party.remove(bot)
	return "Removed %s." % bot.profile.char_name


func _cmd_disband(_args: PackedStringArray) -> String:
	Party.disband()
	return "Party disbanded."


func _cmd_summon(_args: PackedStringArray) -> String:
	for bot in Party.members:
		bot.global_position = _player.global_position + Vector3(randf_range(-2, 2), 0.5, randf_range(-2, 2))
		bot.velocity = Vector3.ZERO
	return "Summoned %d bots." % Party.members.size()


func _cmd_randomizebots(_args: PackedStringArray) -> String:
	if _bots == null or not Settings.get_value("bots_enabled"):
		return "!Playerbots are turned off (Options, Playerbots)."
	var deleted := _bots.randomize_bots()
	var made := _bots.bots().filter(func(bot: Bot) -> bool: return not Party.is_member(bot)).size()
	return "Deleted %d bots; %d random bots in the world now (your party and friends kept)." % [deleted, made]


func _cmd_save(_args: PackedStringArray) -> String:
	_save.call()
	return "Saved."


## Saves, starts a fresh copy of the game with the same arguments plus
## `--resume` for this character, and quits, so every change on disk (scripts,
## scenes, data, settings) is picked up. Runs started from the editor lose
## their debugger connection.
## Saves the player at a zone's graveyard on another continent and reloads
## the game, which builds that continent.
func _change_continent(zone_name: String, place := "") -> String:
	_save.call()
	var old_state := GameState.player_state
	GameState.player_state = {
		"continent": World.continent_of(zone_name), "graveyard": zone_name,
		"auras": GameState.player_state.get("auras", []), "item_cooldowns": GameState.player_state.get("item_cooldowns", {}),
	}
	for sky in ["weather", "day", "clouds"]:
		if old_state.has(sky):
			GameState.player_state[sky] = old_state[sky]
	if not place.is_empty():
		GameState.player_state["tele"] = place
	GameState.save_to_disk()
	var pid := OS.create_process(OS.get_executable_path(), restart_args())
	if pid <= 0:
		return "!Couldn't start a new copy of the game."
	get_tree().quit.call_deferred()
	return "Travelling to %s..." % (zone_name if place.is_empty() else place)


func _cmd_mods(_args: PackedStringArray) -> String:
	Mods.write_log(GameState.profile_dir)
	return Mods.report()


func _cmd_reload(_args: PackedStringArray) -> String:
	_save.call()
	var pid := OS.create_process(OS.get_executable_path(), restart_args())
	if pid <= 0:
		return "!Couldn't start a new copy of the game."
	get_tree().quit.call_deferred()
	return "Reloading..."


## The command line for the restarted game: this one's, without the editor's
## debugger, plus `--resume` for the current character.
static func restart_args() -> PackedStringArray:
	var engine_args := PackedStringArray()
	var skip := false
	for arg in OS.get_cmdline_args():
		if skip:
			skip = false
			continue
		# The editor's debugger session doesn't carry over to the new process.
		if arg in ["--remote-debug", "--editor-pid"]:
			skip = true
			continue
		engine_args.append(arg)
	var user_args := PackedStringArray()
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--resume="):
			user_args.append(arg)
	# One-save runs go straight into the world anyway.
	if not GameState.single_save:
		user_args.append("--resume=" + GameState.char_name)
	var args := engine_args
	# Godot takes --path out of the arguments it reports. Running from the
	# project folder (not an exported build), point the new copy at it.
	var project := ProjectSettings.globalize_path("res://")
	if not "--path" in args and not project.is_empty() and FileAccess.file_exists("res://project.godot"):
		args.insert(0, project)
		args.insert(0, "--path")
	if not user_args.is_empty():
		args.append("--")
		args.append_array(user_args)
	return args


func _cmd_clear(_args: PackedStringArray) -> String:
	_log.clear()
	return ""
