class_name World
extends Node3D
## One continent's zones, side by side, with the sky and sun they share. The
## game has two continents (docs/world/), each a world of its own: only the
## zones of the continent the character is on are built (CONTINENTS), as
## children made when the World enters the tree. A point belongs to the zone
## whose square holds it. What's asked of "the world" (the ground's height,
## named places, creature spawns, walled places) is answered from the zone in
## question, or from all of them together.

## Each continent's zones: zone name -> scene. A zone whose scene isn't there
## yet is left out.
const CONTINENTS := {
	"aldmark": {
		"Ashford Vale": "res://scenes/levels/ashford_vale/ashford_vale.tscn",
		"Harrowfield": "res://scenes/levels/harrowfield/harrowfield.tscn",
		"Gravesend": "res://scenes/levels/gravesend/gravesend.tscn",
		"Duskmoor Glades": "res://scenes/levels/duskmoor/duskmoor.tscn",
		"Frosthollow": "res://scenes/levels/frosthollow/frosthollow.tscn",
		"Highpeak": "res://scenes/levels/highpeak/highpeak.tscn",
		"Aldgate": "res://scenes/levels/aldgate/aldgate.tscn",
		"The Dunmarch": "res://scenes/levels/dunmarch/dunmarch.tscn",
	},
	"kareth": {
		"Emberhollow": "res://scenes/levels/emberhollow/emberhollow.tscn",
		"Redsand Coast": "res://scenes/levels/redsand_coast/redsand_coast.tscn",
		"Sunfold Camp": "res://scenes/levels/sunfold/sunfold.tscn",
		"The Tallgrass": "res://scenes/levels/tallgrass/tallgrass.tscn",
		"Mossglen": "res://scenes/levels/mossglen/mossglen.tscn",
		"Eldergrove Isle": "res://scenes/levels/eldergrove/eldergrove.tscn",
		"Ironmaw Hold": "res://scenes/levels/ironmaw/ironmaw.tscn",
		"The Sunburnt Steppe": "res://scenes/levels/sunburnt_steppe/sunburnt_steppe.tscn",
	},
}
const DEFAULT_CONTINENT := "aldmark"
## Zones joined by a pass (Zone.PASSES). Only the zones joined to the one the
## character is in, directly or through others, are built: a continent's
## other zones can't be walked to until the zones between are built (the
## dev console's tele reloads the game to reach them).
const LINKS := [
	["Ashford Vale", "Harrowfield"], ["Harrowfield", "Aldgate"], ["Harrowfield", "The Dunmarch"], ["Gravesend", "Duskmoor Glades"], ["Frosthollow", "Highpeak"],
	["Emberhollow", "Redsand Coast"], ["Redsand Coast", "Ironmaw Hold"], ["Sunfold Camp", "The Tallgrass"], ["Mossglen", "Eldergrove Isle"],
	["Redsand Coast", "The Sunburnt Steppe"], ["The Tallgrass", "The Sunburnt Steppe"],
]
## Where each race begins: Humans in Ashford Vale, Dwarves and Gnomes in
## Frosthollow, Wood Elves in Mossglen on Kareth; Orcs and Trolls in
## Emberhollow, the Undead in Gravesend and Hornkin at Sunfold Camp.
## A start whose zone isn't built yet falls back to Ashford Vale.
const START_ZONES := {
	ClassicData.Race.HUMAN: "Ashford Vale", ClassicData.Race.DWARF: "Frosthollow",
	ClassicData.Race.GNOME: "Frosthollow", ClassicData.Race.NIGHT_ELF: "Mossglen",
	ClassicData.Race.ORC: "Emberhollow", ClassicData.Race.TROLL: "Emberhollow",
	ClassicData.Race.UNDEAD: "Gravesend", ClassicData.Race.TAUREN: "Sunfold Camp",
}
const FALLBACK_START := "Ashford Vale"

var zones: Array[Zone] = []
## Yards across the open sea's tiles past the built zones (_build_ocean).
static var OCEAN_TILE := 100.0
## The open sea's floor (_build_ocean).
static var OCEAN_FLOOR_COLOR := Color(0.36, 0.34, 0.27)
## A zone was built again in place (rebuild_zone): what kept its parts (the
## minimap's picture, bots' path cells) works them out again.
signal zone_rebuilt(zone: Zone)
## The continent built here (CONTINENTS).
var continent := DEFAULT_CONTINENT
## The world in play, for what needs the ground's height without a path to it.
static var current: World


func _enter_tree() -> void:
	current = self
	if zones.is_empty():
		build(continent_for(GameState.player_state, GameState.race), zone_for(GameState.player_state, GameState.race))


## Makes the zones of a continent joined to a zone (once, before any are
## there): all of them if the zone isn't on it.
func build(which: String, around := "") -> void:
	# The sun doesn't light the caves' rock (Zone.CAVE_RENDER_LAYER).
	var sun := get_node_or_null("Sun") as DirectionalLight3D
	if sun:
		sun.light_cull_mask &= ~Zone.CAVE_RENDER_LAYER
	continent = which if CONTINENTS.has(which) else DEFAULT_CONTINENT
	var wanted := region_of(around)
	for zone_name: String in CONTINENTS[continent]:
		var path: String = CONTINENTS[continent][zone_name]
		if ResourceLoader.exists(path) and (continent_of(around) != continent or zone_name in wanted):
			add_child(load(path).instantiate())


## Builds a zone again in place from its scene, script and layout as they are
## on disk now (ContentWatch, when its layout is saved; the `rebuildzone`
## command), while the game goes on: the old zone is taken out, the new one
## put in its place, its corpses kept by name, and nothing outside it left
## holding its creatures, NPCs or nodes (targets, auras its creatures cast).
## Anyone standing in it is lifted onto the new ground where it's higher.
## Returns the new zone, or null if it isn't one of this world's.
func rebuild_zone(old: Zone) -> Zone:
	var path: String = CONTINENTS.get(continent, {}).get(old.zone_name, "")
	if path == "" or not zones.has(old):
		return null
	var started := Time.get_ticks_msec()
	var corpses := Enemy.saved_corpses(old.find_children("*", "Enemy", true, false))
	var units := get_tree().get_nodes_in_group("player_units") + get_tree().get_nodes_in_group("pets")
	for unit: Node in units:
		if not old.is_ancestor_of(unit):
			_forget_nodes_of(unit, old)
	var index := zones.find(old)
	var child_index := old.get_index()
	zones.erase(old)
	remove_child(old)
	old.queue_free()
	_regions.clear()
	var fresh: Zone = load(path).instantiate()
	add_child(fresh)
	move_child(fresh, child_index)
	zones.erase(fresh)
	zones.insert(index, fresh)
	Enemy.restore_corpses(fresh.find_children("*", "Enemy", true, false), corpses, self)
	for unit: Node in units:
		var body := unit as Node3D
		if body and fresh.contains(Vector2(body.global_position.x, body.global_position.z)):
			var ground := fresh.ground_height(body.global_position.x, body.global_position.z, body.global_position.y)
			if body.global_position.y < ground:
				body.global_position.y = ground
	zone_rebuilt.emit(fresh)
	print("Rebuilt %s in %d ms" % [fresh.zone_name, Time.get_ticks_msec() - started])
	return fresh


## Clears what a unit (the player, a bot, a pet, and their parts and helpers)
## holds of a zone about to go: properties pointing at its nodes, such nodes
## in arrays, and auras its creatures cast.
static func _forget_nodes_of(unit: Node, zone: Node) -> void:
	var objects: Array[Object] = [unit]
	objects.append_array(unit.find_children("*", "", true, false))
	var seen := {}
	while not objects.is_empty():
		var object: Object = objects.pop_back()
		if seen.has(object):
			continue
		seen[object] = true
		if object is Combatant:
			var combatant := object as Combatant
			for i in range(combatant.auras.size() - 1, -1, -1):
				var caster = combatant.auras[i].get("caster")
				if is_instance_valid(caster) and caster is Node and zone.is_ancestor_of(caster):
					combatant.auras.remove_at(i)
					combatant.forget_aura_types()
		for property in object.get_property_list():
			if not property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				continue
			var value = object.get(property.name)
			if typeof(value) == TYPE_OBJECT and is_instance_valid(value):
				if value is Node and zone.is_ancestor_of(value):
					object.set(property.name, null)
				elif value is RefCounted and not value is Resource:
					objects.append(value)
			elif value is Array and not (value as Array).is_read_only():
				var list := value as Array
				for i in range(list.size() - 1, -1, -1):
					var item = list[i]
					if typeof(item) == TYPE_OBJECT and is_instance_valid(item) and item is Node and zone.is_ancestor_of(item):
						list.remove_at(i)


## The zones joined to a zone by passes (LINKS), itself included.
static func region_of(zone_name: String) -> Array[String]:
	var region: Array[String] = [zone_name]
	var grew := true
	while grew:
		grew = false
		for link: Array in LINKS:
			if (link[0] in region) != (link[1] in region):
				region.append(link[1] if link[0] in region else link[0])
				grew = true
	return region


## The zone a saved player is in: the save's zone, else where the dead come
## back, else the race's start.
static func zone_for(player_state: Dictionary, race: int) -> String:
	for key in ["zone", "graveyard"]:
		if player_state.has(key) and zone_exists(str(player_state[key])):
			return str(player_state[key])
	return start_zone(race)


## Whether a zone's scene exists (it's built).
static func zone_exists(zone_name: String) -> bool:
	var which := continent_of(zone_name)
	return which != "" and ResourceLoader.exists(CONTINENTS[which][zone_name])


## The continent a zone is on, or "" for none.
static func continent_of(zone_name: String) -> String:
	for which: String in CONTINENTS:
		for each: String in CONTINENTS[which]:
			if each.to_lower() == zone_name.to_lower():
				return which
	return ""


## Every zone's name, on every continent, built or not.
static func all_zone_names() -> Array[String]:
	var names: Array[String] = []
	for which: String in CONTINENTS:
		for each: String in CONTINENTS[which]:
			names.append(each)
	return names


## The zone a race begins in (built).
static func start_zone(race: int) -> String:
	var zone_name := start_zone_wanted(race)
	return zone_name if zone_exists(zone_name) else FALLBACK_START


## The zone a race begins in, built or not: a mod race's own (its race
## file's "start_zone", a zone's name), else the race it follows'.
static func start_zone_wanted(race: int) -> String:
	if ClassicData.mod_races.has(race):
		var own := str(ClassicData.mod_races[race].start_zone)
		if own != "" and continent_of(own) != "":
			return own
		return str(START_ZONES.get(ClassicData.rules_race(race), FALLBACK_START))
	return str(START_ZONES.get(race, FALLBACK_START))


## The continent a saved player is on: the save's, else the race's start's
## for a new character, else (saves from before continents) Aldmark.
static func continent_for(player_state: Dictionary, race: int) -> String:
	if player_state.has("continent") and CONTINENTS.has(str(player_state.continent)):
		return str(player_state.continent)
	if player_state.is_empty():
		return continent_of(start_zone(race))
	return DEFAULT_CONTINENT


## The continent a saved player belongs on, whether its zones are here or
## not (continent_for falls back to a built start): what the loading screen
## fetches the pack of (Packs) when it's missing.
static func wanted_continent(player_state: Dictionary, race: int) -> String:
	if player_state.is_empty():
		var start := continent_of(start_zone_wanted(race))
		return start if start != "" else DEFAULT_CONTINENT
	return continent_for(player_state, race)


## Whether one can walk between two points: their zones joined by passes,
## directly or through others (a continent's zones aren't all joined yet).
func reachable(from: Vector3, to: Vector3) -> bool:
	# Usually every zone here is joined to the rest (the world builds a
	# region at a time), and there's nothing to look up.
	if _regions.is_empty():
		_region(zones[0])
		_one_region = zones.all(func(zone: Zone) -> bool: return _regions.get(zone) == zones[0])
	if _one_region:
		return true
	var a := zone_at(from)
	var b := zone_at(to)
	return a == b or _region(a) == _region(b)


## The zones joined to a zone by passes, as the first of them (cached).
var _regions: Dictionary = {}
var _one_region := false


func _region(zone: Zone) -> Zone:
	if _regions.is_empty():
		for start in zones:
			if _regions.has(start):
				continue
			var queue: Array[Zone] = [start]
			_regions[start] = start
			while not queue.is_empty():
				var here: Zone = queue.pop_back()
				for other in zones:
					if not _regions.has(other) and not pass_between(here, other).is_empty():
						_regions[other] = start
						queue.append(other)
	return _regions.get(zone, zone)


## The race's start zone here, or else the first zone built.
func start_zone_here(race: int) -> Zone:
	var zone := zone_named(start_zone(race))
	return zone if zone else zones[0]


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	_build_ocean()


## The open sea round the built zones: out SEA_BEYOND yards past them, and
## within their grids the sea no built zone has (a zone not built here, or
## none). Each built zone draws its own sea (Zone._build_sea).
func _build_ocean() -> void:
	var points := PackedVector3Array()
	var built: Array[String] = []
	var boxes: Array[Rect2] = []
	for zone in zones:
		built.append(zone.zone_name)
		boxes.append(zone.bounds_rect())
	if boxes.is_empty():
		return
	var all := boxes[0]
	for box in boxes:
		all = all.merge(box)
	var outer := all.grow(Zone.SEA_BEYOND)
	# Outside every zone's box: the plane cut along the boxes' edges.
	var xs: Array[float] = [outer.position.x, outer.end.x]
	var zs: Array[float] = [outer.position.y, outer.end.y]
	for box in boxes:
		xs.append_array([box.position.x, box.end.x])
		zs.append_array([box.position.y, box.end.y])
	xs.sort()
	zs.sort()
	for i in xs.size() - 1:
		for j in zs.size() - 1:
			var a := Vector2(xs[i], zs[j])
			var b := Vector2(xs[i + 1], zs[j + 1])
			if b.x - a.x < 0.01 or b.y - a.y < 0.01:
				continue
			var middle := (a + b) / 2.0
			if not boxes.all(func(box: Rect2) -> bool: return not box.has_point(middle)):
				continue
			# In tiles, each sea only where the nearest edge of a zone's grid
			# is sea (inland zones' sides stay as they were).
			var across := ceili((b.x - a.x) / OCEAN_TILE)
			var down := ceili((b.y - a.y) / OCEAN_TILE)
			for ti in across:
				for tj in down:
					var low := a + (b - a) * Vector2(float(ti) / across, float(tj) / down)
					var high := a + (b - a) * Vector2(float(ti + 1) / across, float(tj + 1) / down)
					if _sea_beyond((low + high) / 2.0):
						Zone.sea_quad(points, low, high)
	# Within the boxes: sea cells belonging to no built zone, once each.
	var done := {}
	for zone in zones:
		var land: ZoneLand = zone.land
		if land == null:
			continue
		for r in land.rows:
			for c in land.cols:
				var v := land.code(c, r)
				if v & ZoneLand.SEA_BIT == 0:
					continue
				var owner := v & 0x7F
				if owner != 0 and land.zones[owner - 1] in built:
					continue
				var low := land.origin + Vector2(c, r) * land.step
				var key := Vector2i(roundi(low.x), roundi(low.y))
				if done.has(key):
					continue
				done[key] = true
				Zone.sea_quad(points, low, low + Vector2.ONE * land.step)
	var view := Zone.sea_view(points)
	if view == null:
		return
	view.name = "Ocean"
	add_child(view)
	# Its floor, as deep as the zones' sea floor, so the water looks the same.
	var bed := points.duplicate()
	for i in bed.size():
		bed[i].y = Zone.SEA_FLOOR
	var normals := PackedVector3Array()
	normals.resize(bed.size())
	normals.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = bed
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var floor_view := MeshInstance3D.new()
	floor_view.name = "OceanFloor"
	floor_view.mesh = mesh
	floor_view.material_override = Props.material(OCEAN_FLOOR_COLOR)
	floor_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_view)


## Whether the open sea goes on at a point outside the built zones: the
## nearest edge of a zone's land grid is sea there.
func _sea_beyond(point: Vector2) -> bool:
	var best: Zone = null
	var best_distance := INF
	for zone in zones:
		var box := zone.bounds_rect()
		var inside := point.clamp(box.position, box.end)
		var distance := inside.distance_to(point)
		if distance < best_distance:
			best_distance = distance
			best = zone
	if best == null or best.land == null:
		return false
	var box := best.bounds_rect().grow(-best.land.step / 2.0)
	return best.land.is_sea(point.clamp(box.position, box.end))


func _init() -> void:
	child_entered_tree.connect(func(node: Node) -> void:
		if node is Zone and not zones.has(node):
			zones.append(node)
	)


## The zone a point is in: the one whose square holds it, else the nearest.
func zone_at(point: Vector3) -> Zone:
	var flat := Vector2(point.x, point.z)
	var best: Zone = null
	var best_distance := INF
	for zone in zones:
		if zone.contains(flat):
			return zone
		var distance := zone.center.distance_to(flat)
		if distance < best_distance:
			best_distance = distance
			best = zone
	return best


## Classic's spell focus for forges (RequiresSpellFocus 3): the zones' forges.
static var FORGE_FOCUS := 3


## Whether a spell focus (RequiresSpellFocus) is within its reach of a
## point: a moonwell for filling a phial, a well for cleansing it.
func spell_focus_near(focus: int, point: Vector3) -> bool:
	for zone in zones:
		# Forges (Smelting) are the zones' own.
		if focus == FORGE_FOCUS:
			for forge: Vector2 in zone.forges:
				if Vector2(point.x, point.z).distance_to(forge) <= Zone.FORGE_RADIUS:
					return true
		for spec: Array in zone.spell_focuses:
			var data := GameObject.data(int(spec[0]))
			if int(data.get("focus", -1)) == focus and Vector2(point.x, point.z).distance_to(spec[1]) <= float(data.get("radius", 10.0)):
				return true
	return false


func zone_named(zone_name: String) -> Zone:
	for zone in zones:
		if zone.zone_name.to_lower() == zone_name.to_lower():
			return zone
	return null


## The ground's height; with `near_y` a cave's floor where that's nearer
## (for units walking without collision).
func height_at(x: float, z: float, near_y := NAN) -> float:
	return zone_at(Vector3(x, 0, z)).ground_height(x, z, near_y)


func set_clutter(level: String) -> void:
	for zone in zones:
		zone.set_clutter(level)


## Every zone's named places, spawns and walled places.
func places() -> Array:
	var all := []
	for zone in zones:
		all.append_array(zone.places)
	return all


func spawns() -> Array:
	var all := []
	for zone in zones:
		all.append_array(zone.spawns)
	return all


func enclosures() -> Array:
	var all := []
	for zone in zones:
		all.append_array(zone.enclosures)
	return all


## The points of the pass between two zones, from the first to the second,
## or empty if no pass joins them.
func pass_between(from: Zone, to: Zone) -> Array[Vector2]:
	for each: Dictionary in Zone.PASSES.get(continent, []):
		var line: Array = each.line
		var first: Vector2 = line[0]
		var last: Vector2 = line[line.size() - 1]
		var points: Array[Vector2] = []
		points.assign(line)
		if from.contains(first) and to.contains(last):
			return points
		if from.contains(last) and to.contains(first):
			points.reverse()
			return points
	return []
