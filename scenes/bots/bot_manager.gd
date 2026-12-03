class_name BotManager
extends Node
## Keeps the playerbots in the world by the Playerbots options: random bots
## hunting around the zone, and the player's party members beside the player.
## Bots are lasting characters, like a server's bot accounts: their names,
## races, classes, levels, XP, and where they were and how they were doing,
## are kept in playerbots.json in the profile folder (beside the `--save=`
## file in tests), shared by every character.

## A bot came or went: the HUD watches its health and shows its name.
signal bots_changed

const FILE_NAME := "playerbots.json"
const BOT_SCENE := preload("res://scenes/bots/bot.tscn")
## Bots are of the player's faction, so they're friendly.
static var ALLIANCE: Array:
	get: return ClassicData.ALLIANCE
static var HORDE: Array:
	get: return ClassicData.HORDE
## Seconds to wait after an option changes, so dragging a slider doesn't
## make and remove bots at every step.
static var SYNC_DELAY := 0.4
## Options that change which bots are in the world.
const WORLD_OPTIONS := ["bots_enabled", "bot_count", "bot_min_level", "bot_max_level"]

## player_needs(), and when it was worked out (msec).
var _player_needs: Dictionary = {}
var _player_needs_at := 0
var _player: Player
var _world: World
## Saved bots: { "name", "race", "class", "level", "xp", "state" }, the
## state from Bot.saved_state().
var _roster: Array[Dictionary] = []
## Bots in the world by name.
var _bots: Dictionary = {}
var _sync_queued := false
var _chatter := BotChatter.new()
var _creatures: Array = []
## Where the player is this frame, for bots asking whether they're far off.
var _player_at := Vector3.ZERO


func setup(player: Player, world: World) -> void:
	_player = player
	_world = world
	world.zone_rebuilt.connect(_on_zone_rebuilt)
	_load_roster()
	_chatter.name = "BotChatter"
	add_child(_chatter)
	_chatter.setup(self)
	Party.clear_for_reload()
	sync()
	Settings.changed.connect(_on_setting_changed)
	Party.changed.connect(_number_party)


## Detours round obstacles, and free places for bots standing in one.
var paths := BotPaths.new(self)


func _ready() -> void:
	add_to_group("bot_manager")


## A party bot says something in party chat.
func party_say(bot: Bot, text: String) -> void:
	_chatter.party(bot, text)


func space_state() -> PhysicsDirectSpaceState3D:
	return _world.get_world_3d().direct_space_state


## A saved bot by name, whatever its case, or {}.
func entry(bot_name: String) -> Dictionary:
	for saved in _roster:
		if str(saved.name).to_lower() == bot_name.to_lower():
			return saved
	return {}


func min_level() -> int:
	return mini(Settings.get_value("bot_min_level"), Settings.get_value("bot_max_level"))


func max_level() -> int:
	return maxi(Settings.get_value("bot_min_level"), Settings.get_value("bot_max_level"))


func bots() -> Array[Bot]:
	var list: Array[Bot] = []
	for bot: Bot in _bots.values():
		list.append(bot)
	return list


## A bot in the world by name, whatever its case, or null.
func find_bot(bot_name: String) -> Bot:
	for key: String in _bots:
		if key.to_lower() == bot_name.to_lower():
			return _bots[key]
	return null


func _on_setting_changed(key: String) -> void:
	if key in WORLD_OPTIONS and not _sync_queued:
		_sync_queued = true
		get_tree().create_timer(SYNC_DELAY).timeout.connect(func() -> void:
			_sync_queued = false
			sync()
		)


## Brings the world's bots in line with the options and the saved party.
func sync() -> void:
	if not Settings.get_value("bots_enabled"):
		for bot_name: String in _bots.keys():
			_despawn(bot_name)
		Party.clear_for_reload()
		bots_changed.emit()
		return
	# The party first, beside the player.
	for bot_name in GameState.party:
		var entry := _entry(bot_name)
		if entry.is_empty():
			continue
		var bot: Bot = _bots.get(entry.name)
		if bot == null:
			bot = _spawn(entry, _near_player())
		Party.restore(bot)
	# Then random bots that fit the options, making new ones as needed.
	var wanted: int = Settings.get_value("bot_count")
	var random := _bots.keys().filter(func(bot_name: String) -> bool: return not Party.is_member(_bots[bot_name]))
	for bot_name: String in random.duplicate():
		if not _fits(_entry(bot_name)) or random.size() > wanted:
			_despawn(bot_name)
			random.erase(bot_name)
	for entry in _roster:
		if random.size() >= wanted:
			break
		if not _bots.has(entry.name) and _fits(entry):
			_spawn(entry, hunting_spot(int(entry.level), [], _player.global_position))
			random.append(entry.name)
	while random.size() < wanted:
		var entry := _new_entry()
		_spawn(entry, hunting_spot(int(entry.level), [], _player.global_position))
		random.append(entry.name)
	save_roster()
	_number_party()
	bots_changed.emit()


## Replaces the random bots with new ones (developer tool): every bot but
## the party's and the player's friends is deleted, roster entry and all, and
## sync makes as many new ones as the options ask for, with new names, races,
## classes and levels. Returns how many were deleted.
func randomize_bots() -> int:
	var keep: Array[String] = []
	for bot_name in GameState.party + GameState.friends:
		keep.append(str(bot_name).to_lower())
	for bot_name: String in _bots.keys():
		if not bot_name.to_lower() in keep:
			_despawn(bot_name)
	var before := _roster.size()
	_roster.assign(_roster.filter(func(entry: Dictionary) -> bool: return str(entry.name).to_lower() in keep))
	var deleted := before - _roster.size()
	sync()
	return deleted


## Whether a saved bot can be a random bot under the current options. Bots
## below the level range move up to it; ones above it wait in the roster.
func _fits(entry: Dictionary) -> bool:
	# Bots of races and classes not finished yet wait in the roster.
	if not ClassicData.is_playable(int(entry.race), int(entry["class"])):
		return false
	if int(entry.race) not in _races():
		return false
	if int(entry.level) < min_level():
		entry.level = min_level()
		entry.xp = 0
	return int(entry.level) <= max_level()


## The playable races of the player's faction (all playable ones for a
## player of a race nobody can make now).
func _races() -> Array:
	var faction: Array = HORDE if GameState.race in HORDE else ALLIANCE
	var playable := faction.filter(func(r: int) -> bool: return r in ClassicData.PLAYABLE_RACES)
	return playable if not playable.is_empty() else ClassicData.PLAYABLE_RACES


## A new bot of the player's faction: a random playable race and class
## (ClassicData.is_playable), a level in the range, and a name nobody has.
func _new_entry() -> Dictionary:
	var race: int = _races().pick_random()
	var classes: Array = ClassicData.CLASS_NAMES.keys().filter(func(c: int) -> bool: return ClassicData.is_playable(race, c))
	var entry := {
		"name": _new_name(), "race": race, "class": classes.pick_random(),
		"level": randi_range(min_level(), max_level()), "xp": 0,
	}
	_roster.append(entry)
	return entry


func _new_name() -> String:
	var taken := _roster.map(func(entry: Dictionary) -> String: return str(entry.name).to_lower())
	taken.append(GameState.char_name.to_lower())
	for npc in get_tree().get_nodes_in_group("npcs"):
		taken.append(str(npc.npc_name).to_lower())
	for attempt in 200:
		var bot_name: String = FrontEnd.NAME_STARTS.pick_random() + FrontEnd.NAME_ENDS.pick_random()
		if not bot_name.to_lower() in taken and GameState.check_name(bot_name).is_empty():
			return bot_name
	return "Bot%d" % (_roster.size() + 1)


func _entry(bot_name: String) -> Dictionary:
	for entry in _roster:
		if str(entry.name) == bot_name:
			return entry
	return {}


func _spawn(entry: Dictionary, at: Vector3) -> Bot:
	var profile := CharacterProfile.new()
	profile.name = "Profile"
	profile.char_name = entry.name
	profile.race = int(entry.race) as ClassicData.Race
	profile.char_class = int(entry["class"]) as ClassicData.CharClass
	profile.level = clampi(int(entry.level), 1, ClassicData.MAX_LEVEL)
	profile.xp = int(entry.xp)
	if entry.get("appearance") is Dictionary:
		profile.appearance = entry.appearance
	profile.professions = Professions.read_saved(entry.get("professions", {}))
	_equip_starting_gear(profile)
	_restore_equipment(profile, entry.get("equipment", {}))
	var bot: Bot = BOT_SCENE.instantiate()
	bot.name = "Bot_%s" % entry.name
	bot.profile = profile
	bot.manager = self
	bot.quests = BotQuests.from_dict(Mods.without_names(entry.get("quests", {})))
	bot.bag = BotBag.from_dict(entry.get("bag", {}))
	_hold_mod_items(entry)
	_give_back_mod_items(entry, bot.bag)
	bot.add_child(profile)
	_world.get_parent().add_child(bot)
	bot.global_position = at
	bot.facing = randf() * TAU
	bot.progression.level_cap = max_level()
	bot.restore_state(Mods.without_names(entry.get("state", {})))
	bot.progression.leveled_up.connect(_chatter.on_level.bind(bot))
	bot.revived.connect(_chatter.on_revived.bind(bot))
	bot.arrived.connect(_chatter.on_arrived.bind(bot))
	if Party.is_member(bot) or entry.name in GameState.party:
		bot.progression.level_cap = ClassicData.MAX_LEVEL
	_bots[entry.name] = bot
	return bot


## Bots wear their race and class's starting gear.
static func _equip_starting_gear(profile: CharacterProfile) -> void:
	var kit := ClassicData.starting_kit(profile.race, profile.char_class)
	profile.proficiencies.assign(kit.proficiencies)
	for item_entry: Array in kit.items:
		var id := int(item_entry[0])
		if int(item_entry[1]) != 1:
			continue
		var item := ItemDB.get_item(id)
		for slot: Inventory.Slot in Inventory.SLOTS_FOR_TYPE.get(int(item.InventoryType), []):
			if not profile.equipment.has(slot):
				profile.equipment[slot] = { "id": id, "count": 1, "bound": true }
				break


## Gear a bot was wearing when saved (from the "bis" command, say) goes back
## on over its starting gear.
static func _restore_equipment(profile: CharacterProfile, saved: Dictionary) -> void:
	if saved.is_empty():
		return
	profile.equipment.clear()
	for key: String in saved:
		var stack: Dictionary = saved[key]
		var id := int(stack.get("id", 0))
		if not ItemDB.get_item(id).is_empty():
			profile.equipment[int(key)] = { "id": id, "count": maxi(int(stack.get("count", 1)), 1), "bound": bool(stack.get("bound", false)) }
			if stack.has("enchant"):
				profile.equipment[int(key)].enchant = int(stack.enchant)


static func _saved_equipment(profile: CharacterProfile) -> Dictionary:
	var saved := {}
	for slot: int in profile.equipment:
		var stack: Dictionary = profile.equipment[slot]
		if not stack.is_empty():
			saved[str(slot)] = { "id": int(stack.id), "count": int(stack.get("count", 1)), "bound": bool(stack.get("bound", false)) }
			if stack.has("enchant"):
				saved[str(slot)].enchant = int(stack.enchant)
	return saved


func _despawn(bot_name: String) -> void:
	var bot: Bot = _bots.get(bot_name)
	_bots.erase(bot_name)
	if bot == null:
		return
	_store(bot)
	for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
		enemy.forget(bot.combatant)
	if Party.is_member(bot):
		Party.members.erase(bot)
		Party.changed.emit()
	if _player and _player.targeting.target == bot:
		_player.targeting.set_target(null)
	bot.queue_free()


## Copies a bot's level, XP and state back into the roster.
func _store(bot: Bot) -> void:
	var entry := _entry(bot.profile.char_name)
	if not entry.is_empty():
		_hold_mod_items(entry)
		entry.level = bot.profile.level
		entry.xp = bot.profile.xp
		entry.state = bot.saved_state()
		entry.quests = bot.quests.to_dict()
		entry.bag = bot.bag.to_dict()
		entry.equipment = _saved_equipment(bot.profile)
		entry.professions = bot.profile.professions
		if not bot.profile.appearance.is_empty():
			entry.appearance = bot.profile.appearance


## Items of mods that aren't on, in a bot's saved bag or gear, are held in
## its roster entry (`mod_items`) until their mod is on again.
static func _hold_mod_items(entry: Dictionary) -> void:
	var held: Array = entry.get("mod_items", [])
	var bag: Variant = entry.get("bag", {})
	if bag is Dictionary:
		var kept := []
		for stack: Variant in bag.get("stacks", []):
			if stack is Dictionary and Mods.is_name(stack.get("id")):
				held.append(stack)
			else:
				kept.append(stack)
		bag.stacks = kept
	var worn: Variant = entry.get("equipment", {})
	if worn is Dictionary:
		for slot: Variant in worn.keys():
			if worn[slot] is Dictionary and Mods.is_name(worn[slot].get("id")):
				held.append(worn[slot])
				worn.erase(slot)
	entry.mod_items = held


## Gives a bot back the held items whose mods are on again.
static func _give_back_mod_items(entry: Dictionary, bag: BotBag) -> void:
	var still := []
	for stack: Dictionary in entry.get("mod_items", []):
		if Mods.is_name(stack.get("id")) or ItemDB.get_item(int(stack.id)).is_empty():
			still.append(stack)
		else:
			var given := stack.duplicate()
			if Mods.is_name(given.get("enchant")):
				given.erase("enchant")
			bag.add_stack(given)
	entry.mod_items = still


func _number_party() -> void:
	for i in Party.members.size():
		Party.members[i].party_slot = i


## A point beside the player, for party members joining the world.
func _near_player() -> Vector3:
	var angle := _player.facing + PI + randf_range(-0.8, 0.8)
	return _player.global_position + Basis(Vector3.UP, angle) * Vector3.FORWARD * 2.5 + Vector3.UP * 0.3


## Waypoints from one point to another: through the pass when they're in
## different zones, through the gate of any walled place (the zones'
## enclosures) that one end is inside and the other isn't, then the point
## itself.
func route(from: Vector3, to: Vector3) -> Array[Vector3]:
	var from_zone := _world.zone_at(from)
	var to_zone := _world.zone_at(to)
	if from_zone != to_zone:
		var pass_points := _world.pass_between(from_zone, to_zone)
		if not pass_points.is_empty():
			# Already partway along the pass: join it where it's nearest,
			# rather than going back to its start.
			var flat_from := Vector2(from.x, from.z)
			var nearest := 0
			var nearest_distance := INF
			for i in pass_points.size() - 1:
				var a: Vector2 = pass_points[i]
				var b: Vector2 = pass_points[i + 1]
				var t := clampf((flat_from - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
				var distance := flat_from.distance_to(a + (b - a) * t)
				if distance < nearest_distance:
					nearest_distance = distance
					nearest = i
			if nearest_distance < Zone.PASS_FLOOR + Zone.PASS_SIDES:
				pass_points = pass_points.slice(nearest + 1)
			var path: Array[Vector3] = []
			for point in pass_points:
				path.append(Vector3(point.x, _world.height_at(point.x, point.y), point.y))
			var points := _route_in_zone(from, path[0])
			points.append_array(path.slice(1))
			points.append_array(_route_in_zone(path[path.size() - 1], to))
			return points
	return _route_in_zone(from, to)


## Walled places can lie inside others (the priory's chapel inside its
## walls): out through the innermost door first, in through the outermost
## gate first, and round any walls a leg between gates would cut through.
func _route_in_zone(from: Vector3, to: Vector3) -> Array[Vector3]:
	var leaving := []
	var entering := []
	for walls: Array in _world.enclosures():
		var inside_from := _within(walls, from)
		if inside_from == _within(walls, to):
			continue
		var area: float = (walls[2] - walls[0]) * (walls[3] - walls[1])
		(leaving if inside_from else entering).append([area, walls])
	leaving.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	entering.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var flat: Array[Vector2] = [Vector2(from.x, from.z)]
	for each: Array in leaving:
		flat.append_array([each[1][5], each[1][4]])
	for each: Array in entering:
		flat.append_array([each[1][4], each[1][5]])
	flat.append(Vector2(to.x, to.z))
	var points: Array[Vector3] = []
	for i in range(1, flat.size()):
		var a := flat[i - 1]
		var b := flat[i]
		for walls: Array in _world.enclosures():
			if _within(walls, Vector3(a.x, 0, a.y)) or _within(walls, Vector3(b.x, 0, b.y)):
				continue
			var corners: Array[Vector2] = []
			if b == walls[4]:
				corners = _around(walls, a, b)
			elif a == walls[4]:
				corners = _around(walls, b, a)
				corners.reverse()
			for point in corners:
				points.append(Vector3(point.x, _world.height_at(point.x, point.y, from.y), point.y))
		if i < flat.size() - 1:
			points.append(Vector3(b.x, _world.height_at(b.x, b.y, from.y), b.y))
	points.append(to)
	return points


## Yards kept clear of the walls when going round them.
static var WALL_MARGIN := 4.0


## Corners to go round a walled place from a point outside it to its gate,
## when the straight way would run into the walls: the nearer corner on the
## gate's side, and before it the corner behind that if that's blocked too.
func _around(walls: Array, from: Vector2, gate: Vector2) -> Array[Vector2]:
	var corners: Array[Vector2] = []
	if not _crosses(walls, from, gate):
		return corners
	var left: float = walls[0] - WALL_MARGIN
	var right: float = walls[2] + WALL_MARGIN
	var near_z: float = walls[3] + WALL_MARGIN if gate.y > walls[3] else walls[1] - WALL_MARGIN
	var far_z: float = walls[1] - WALL_MARGIN if gate.y > walls[3] else walls[3] + WALL_MARGIN
	var x := left if absf(from.x - left) < absf(from.x - right) else right
	var corner := Vector2(x, near_z)
	if _crosses(walls, from, corner):
		corners.append(Vector2(x, far_z))
	corners.append(corner)
	return corners


## Whether a straight line between two points passes through the walls
## (with a margin).
static func _crosses(walls: Array, a: Vector2, b: Vector2) -> bool:
	var low := Vector2(walls[0] - 1.5, walls[1] - 1.5)
	var high := Vector2(walls[2] + 1.5, walls[3] + 1.5)
	var box := [low, Vector2(high.x, low.y), high, Vector2(low.x, high.y)]
	for i in 4:
		if Geometry2D.segment_intersects_segment(a, b, box[i], box[(i + 1) % 4]) != null:
			return true
	return false


static func _within(walls: Array, point: Vector3) -> bool:
	return point.x > walls[0] and point.z > walls[1] and point.x < walls[2] and point.z < walls[3]


## A zone built again (World.rebuild_zone): its creatures, and the path
## cells found round its buildings, are worked out afresh.
func _on_zone_rebuilt(_zone: Zone) -> void:
	_creatures.clear()
	_far_units.clear()
	_far_cursor = 0
	_creature_grid.clear()
	_spawn_entries.clear()
	paths.forget()


## The zone's creatures. They're placed once and respawn in place, so the
## list is made once.
func creatures() -> Array:
	if _creatures.is_empty():
		_creatures = get_tree().get_nodes_in_group("enemies")
	return _creatures


## Far bots and creatures (more than Bot.FAR from the player, bots not in
## the party or a trade) are ticked here instead of every frame: in turn,
## each at most FAR_RATE times a second, until FAR_BUDGET microseconds of
## the frame are used. However many there are, they cost about the same
## frame time; with more of them each is ticked less often (its step is
## capped at FAR_MAX_STEP seconds, so a crowded world's far side runs slow).
static var FAR_BUDGET := 3000
static var FAR_RATE := 10.0
static var FAR_MAX_STEP := 0.5
var _clock := 0.0
var _far_units: Array[Node] = []
var _far_cursor := 0


func _physics_process(delta: float) -> void:
	if _player:
		_player_at = _player.global_position
	_clock += delta
	_far_units.clear()
	for bot: Bot in _bots.values():
		var was_far := bot._far
		bot.set_far(far_from_player(bot.global_position) and not Party.is_member(bot) and not bot.trading)
		if bot._far:
			if not was_far:
				bot.far_clock = _clock
			_far_units.append(bot)
	_creature_grid.clear()
	for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
		var key := Vector2i(floori(enemy.global_position.x / GRID), floori(enemy.global_position.z / GRID))
		if not _creature_grid.has(key):
			_creature_grid[key] = []
		_creature_grid[key].append(enemy)
		var was_far := enemy.is_far()
		enemy.set_far(far_from_player(enemy.global_position))
		if enemy.is_far():
			if not was_far:
				enemy.far_clock = _clock
			if enemy.state != Enemy.State.DEAD:
				_far_units.append(enemy)
	far_schedule()


## Creatures by square of the world, GRID yards on a side, made once a
## physics frame, for bots looking for something to fight.
static var GRID := 50.0
var _creature_grid: Dictionary = {}


## The creatures in the squares within `radius` of a point (some further).
func creatures_near(point: Vector3, radius: float) -> Array:
	var near := []
	var low := Vector2i(floori((point.x - radius) / GRID), floori((point.z - radius) / GRID))
	var high := Vector2i(floori((point.x + radius) / GRID), floori((point.z + radius) / GRID))
	for x in range(low.x, high.x + 1):
		for z in range(low.y, high.y + 1):
			for enemy in _creature_grid.get(Vector2i(x, z), []):
				if is_instance_valid(enemy):
					near.append(enemy)
	return near


## Ticks far units in turn within the frame's budget.
func far_schedule() -> void:
	var count := _far_units.size()
	if count == 0:
		return
	var start := Time.get_ticks_usec()
	for k in count:
		if Time.get_ticks_usec() - start > FAR_BUDGET:
			break
		_far_cursor = (_far_cursor + 1) % count
		var unit: Node = _far_units[_far_cursor]
		var waited: float = _clock - unit.far_clock
		if waited < 1.0 / FAR_RATE:
			continue
		unit.far_clock = _clock
		unit.far_tick(minf(waited, FAR_MAX_STEP))


func far_from_player(point: Vector3) -> bool:
	return point.distance_squared_to(_player_at) > Bot.FAR * Bot.FAR


## The ground's height at a point.
func ground_height(x: float, z: float, near_y := NAN) -> float:
	return _world.height_at(x, z, near_y)


## The named place a point is in (the zone's PLACES), or "".
func place_at(point: Vector3) -> String:
	for place: Array in _places():
		if Vector2(point.x, point.z).distance_to(place[1]) <= float(place[2]):
			return place[0]
	return ""


## A named place by name: [name, center, radius], or [].
func place_named(place_name: String) -> Array:
	for place: Array in _places():
		if place[0] == place_name:
			return place
	return []


## Where a named place is, from the middle of its zone's settlement (the
## priory, Wexford): "west", "southeast"...
func direction_of(place_name: String) -> String:
	for place: Array in _places():
		if place[0] == place_name:
			var zone := _world.zone_at(Vector3(place[1].x, 0, place[1].y))
			var offset: Vector2 = place[1] - zone.hub
			# -Z is north.
			var angle := fposmod(rad_to_deg(atan2(offset.x, -offset.y)), 360.0)
			return ["north", "northeast", "east", "southeast", "south", "southwest", "west", "northwest"][roundi(angle / 45.0) % 8]
	return ""


## The settlement of the zone a named place is in ("the priory", "Wexford"),
## which direction_of measures from.
func hub_of(place_name: String) -> String:
	for place: Array in _places():
		if place[0] == place_name:
			return _world.zone_at(Vector3(place[1].x, 0, place[1].y)).hub_name
	return ""


func place_names() -> Array:
	return _places().map(func(place: Array) -> String: return place[0])


## The named place where a creature spawns nearest a point, or "".
func spawn_place(entry: int, near: Vector3) -> String:
	var best := ""
	var best_distance := INF
	for spawn: Array in _spawns():
		if int(spawn[0]) != entry:
			continue
		var center: Vector2 = spawn[1]
		var distance := center.distance_to(Vector2(near.x, near.z))
		if distance < best_distance:
			best_distance = distance
			best = place_at(Vector3(center.x, 0, center.y))
	return best


func _places() -> Array:
	return _world.places()


## Creature entries the zone spawns.
## What the player's quests underway still need: { "creatures": creature
## entries to kill or that drop a wanted item, "items": quest items } as sets.
## Random bots leave these alone (Bot._can_hunt, _nearest_chest); party bots
## help. Worked out at most once a second.
func player_needs() -> Dictionary:
	var now := Time.get_ticks_msec()
	if not _player_needs.is_empty() and now - _player_needs_at < 1000:
		return _player_needs
	_player_needs_at = now
	var creatures := {}
	var items := {}
	for id: int in GameState.quests:
		var quest := QuestDB.get_quest(id)
		var lines := QuestLog.objective_lines(id)
		for i in quest.kills.size():
			if not lines[i][1]:
				creatures[int(quest.kills[i][0])] = true
		for j in quest.items.size():
			if not lines[quest.kills.size() + j][1]:
				items[int(quest.items[j][0])] = true
	if not items.is_empty():
		for entry: int in spawn_entries():
			var loot := int(Enemy.creature_data(entry).get("LootId", 0))
			if LootTable.quest_items(loot).any(func(item: int) -> bool: return items.has(item)):
				creatures[entry] = true
	_player_needs = { "creatures": creatures, "items": items }
	return _player_needs


func spawn_entries() -> Array:
	if _spawn_entries.is_empty():
		for spawn: Array in _spawns():
			if not int(spawn[0]) in _spawn_entries:
				_spawn_entries.append(int(spawn[0]))
	return _spawn_entries


var _spawn_entries := []


func _spawns() -> Array:
	return _world.spawns()


## The name of the zone a point is in.
func zone_name_at(point: Vector3) -> String:
	return _world.zone_at(point).zone_name


func has_zone(zone_name: String) -> bool:
	return _world.zone_named(zone_name) != null


## Whether one can walk from one point to the other (World.reachable).
func reachable(from: Vector3, to: Vector3) -> bool:
	return _world.reachable(from, to)


## The zone the player is in.
func player_zone() -> String:
	return _world.zone_at(_player.global_position).zone_name if _player else ""


## Where the dead come back in the zone a point is in.
func graveyard_at(point: Vector3) -> Vector3:
	return _world.zone_at(point).graveyard


## Somewhere in a creature spawn area: one of the creatures a quest wants if
## given, or else one suited to a level, creatures from three levels below to
## one above, or the nearest in level if none fit.
func hunting_spot(level: int, wanted: Array[int] = [], near := Vector3.INF) -> Vector3:
	# Only where it can walk to from `near` (every zone if not given).
	var spawns := _spawns()
	if near != Vector3.INF:
		spawns = spawns.filter(func(spawn: Array) -> bool:
			var at: Vector2 = spawn[1]
			return _world.reachable(near, Vector3(at.x, 0, at.y)))
	var quest_spawns := spawns.filter(func(spawn: Array) -> bool: return int(spawn[0]) in wanted)
	if not quest_spawns.is_empty():
		spawns = quest_spawns
	var suited := []
	var closest := []
	var closest_gap := 1000
	for spawn: Array in spawns:
		var data := Enemy.creature_data(int(spawn[0]))
		var low := int(data.get("MinLevel", 1))
		var high := int(data.get("MaxLevel", 1))
		if high >= level - 3 and low <= level + 1:
			suited.append(spawn)
		var gap := mini(absi(low - level), absi(high - level))
		if gap < closest_gap:
			closest_gap = gap
			closest = [spawn]
		elif gap == closest_gap:
			closest.append(spawn)
	var pool := suited if not suited.is_empty() else closest
	if not quest_spawns.is_empty():
		pool = quest_spawns
	if pool.is_empty():
		return _world.zones[0].graveyard
	var spawn: Array = pool.pick_random()
	var center: Vector2 = spawn[1]
	var reach: float = spawn[2] * sqrt(randf()) * 0.8
	var angle := randf() * TAU
	var x := center.x + cos(angle) * reach
	var z := center.y + sin(angle) * reach
	return Vector3(x, _world.height_at(x, z) + 0.3, z)


func _load_roster() -> void:
	_roster.clear()
	var path := Settings.folder().path_join(FILE_NAME)
	if not FileAccess.file_exists(path):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Array:
		return
	var removed: Array[String] = []
	for saved in data:
		# Bots of classic's scrapped classes are deleted, and leave the party
		# and the friends list (ClassicData.REMOVED_CLASSES).
		if saved is Dictionary and saved.has("name") and (saved.get("class") is float or saved.get("class") is int) and int(saved["class"]) in ClassicData.REMOVED_CLASSES:
			removed.append(str(saved.name).to_lower())
			continue
		if saved is Dictionary and saved.has("name"):
			# Mods' content is saved by name (Mods.names_in): this run's
			# numbers, and names kept for mods that aren't on. A bot of an off
			# mod's race or class (0 here) waits in the roster.
			var entry: Dictionary = Mods.numbers_in(saved)
			_roster.append({
				"name": str(entry.name), "race": Mods.read_race(saved.race), "class": Mods.read_class(saved["class"]),
				"saved_race": saved.race, "saved_class": saved["class"],
				"level": int(entry.level), "xp": int(entry.get("xp", 0)),
				"state": entry.get("state", {}),
				"quests": entry.get("quests", {}),
				"bag": entry.get("bag", {}),
				"equipment": entry.get("equipment", {}),
				"appearance": entry.get("appearance", {}),
				"professions": entry.get("professions", {}),
				"mod_items": entry.get("mod_items", []),
			})
	if not removed.is_empty():
		GameState.party.assign(GameState.party.filter(func(n: String) -> bool: return not n.to_lower() in removed))
		GameState.friends.assign(GameState.friends.filter(func(n: String) -> bool: return not n.to_lower() in removed))
		save_roster()


func save_roster() -> void:
	for bot: Bot in _bots.values():
		_store(bot)
	var saved := []
	for entry in _roster:
		var out: Dictionary = Mods.names_in(entry)
		out.race = Mods.saved_race(int(entry.race)) if int(entry.race) > 0 else entry.get("saved_race", 0)
		out["class"] = Mods.saved_class(int(entry["class"])) if int(entry["class"]) > 0 else entry.get("saved_class", 0)
		out.erase("saved_race")
		out.erase("saved_class")
		saved.append(out)
	var file := FileAccess.open(Settings.folder().path_join(FILE_NAME), FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(saved, "\t"))
