extends SceneTree
## Stands street lamps in the towns and camps, so they're lit at night: each
## land's own (LANDS), along the roads through them and by the people and doors
## the light of fires and other lamps doesn't reach. They go in the zones'
## layouts as `placed` entries named "Street lamp", moved and added to in the
## zone editor like any other; run again, this replaces those it named:
##   <console exe> --headless --path C:/ai-rpg -s res://tools/zones/place_lamps.gd -- [zone ...]

const LANDS := { "farmland": "lamp_iron", "snow": "lamp_stone", "desert": "lamp_brazier", "dead": "lamp_crooked", "elven": "lamp_moon", "plains": "lamp_totem" }
const NAME := "Street lamp"
## A town is people near each other: at least this many within these yards.
const PEOPLE := 4
const PEOPLE_WITHIN := 45.0
## Yards of road round a town's people that are lit, and between its lamps.
const ROAD_REACH := 26.0
const ROAD_EVERY := 16.0
## Least yards between lamps, and to a fire burning outside.
const APART := 11.0
const FROM_FIRES := 7.0
## People and doors with no light this near get a lamp.
const DARK := 10.0
## Ground in a town this far from any light gets one.
const DARK_GROUND := 13.0


func _initialize() -> void:
	await process_frame
	var only := OS.get_cmdline_user_args()
	var world_script: Script = load("res://scenes/levels/world.gd")
	for continent: String in world_script.CONTINENTS:
		for zone_name: String in world_script.CONTINENTS[continent]:
			var path: String = world_script.CONTINENTS[continent][zone_name]
			var key := path.get_base_dir().get_file()
			if ResourceLoader.exists(path) and (only.is_empty() or key in only):
				await _light(path, key)
	quit()


func _light(path: String, key: String) -> void:
	var file := "res://data/zones/%s.tres" % key
	var layout: Resource = load(file)
	var kept: Array = layout.placed.filter(func(entry: Resource) -> bool: return entry.name != NAME)
	layout.placed.assign(kept)
	var holder := Node3D.new()
	root.add_child(holder)
	var zone: Node3D = load(path).instantiate()
	holder.add_child(zone)
	for i in 4:
		await physics_frame
	var people: Array[Vector2] = []
	for npc: Node3D in zone.find_children("*", "Npc", true, false):
		people.append(Vector2(npc.global_position.x, npc.global_position.z))
	var town := people.filter(func(a: Vector2) -> bool:
		return people.filter(func(b: Vector2) -> bool: return a.distance_to(b) < PEOPLE_WITHIN).size() >= PEOPLE)
	# What burns outside already.
	var lights: Array[Vector2] = []
	for fire: Node3D in zone.find_children("*", "Fire", true, false):
		var at := Vector2(fire.global_position.x, fire.global_position.z)
		if not zone.is_cleared(at):
			lights.append(at)
	var width: float = zone.get("ROAD_WIDTH") if zone.get("ROAD_WIDTH") != null else 2.6
	var lines: Array = []
	for road: Resource in layout.roads:
		lines.append([road.points, width])
	if key == "aldgate":
		for street: Array in load("res://scenes/levels/aldgate/aldgate_city.gd").STREETS:
			if street[1] < 30.0:
				lines.append([PackedVector2Array(street[0]), street[1] / 2.0 - 1.4])
		# Along the Harbour's quay, back from its edge.
		lines.append([PackedVector2Array([Vector2(-1144, 336), Vector2(-1152, 420), Vector2(-1181, 466)]), -0.9])
	var lamps: Array[Vector2] = []
	var space := zone.get_world_3d().direct_space_state
	var fits := func(at: Vector2, apart: float) -> bool:
		if lamps.any(func(other: Vector2) -> bool: return other.distance_to(at) < apart) or lights.any(func(other: Vector2) -> bool: return other.distance_to(at) < FROM_FIRES):
			return false
		if people.any(func(other: Vector2) -> bool: return other.distance_to(at) < 1.8) or zone.is_cleared(at):
			return false
		for line: Array in lines:
			if _from(at, line[0]) < line[1] + 0.2:
				return false
		# On level, dry, open ground with nothing standing there.
		var y: float = zone.ground_height(at.x, at.y)
		for k in 4:
			var beside := at + Vector2.RIGHT.rotated(TAU * k / 4.0) * 1.0
			if absf(zone.ground_height(beside.x, beside.y) - y) > 0.45:
				return false
		var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, y + 30.0, at.y), Vector3(at.x, y - 1.0, at.y), 1)
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or absf(hit.position.y - y) > 0.3:
			return false
		var body := PhysicsShapeQueryParameters3D.new()
		var ball := SphereShape3D.new()
		ball.radius = 0.75
		body.shape = ball
		body.transform.origin = Vector3(at.x, y + 1.6, at.y)
		body.collision_mask = 1
		return space.intersect_shape(body, 1).is_empty()
	# Along the roads, by turns on either side.
	for line: Array in lines:
		var points: PackedVector2Array = line[0]
		var side := 1.0
		var left := ROAD_EVERY / 2.0
		for i in points.size() - 1:
			var along := points[i + 1] - points[i]
			var length := along.length()
			while left < length:
				var on := points[i] + along / length * left
				if town.any(func(at: Vector2) -> bool: return at.distance_to(on) < ROAD_REACH) or key == "aldgate":
					for try: float in [side, -side]:
						var at: Vector2 = on + along.orthogonal() / length * try * (line[1] + 0.9)
						if fits.call(at, APART):
							lamps.append(at)
							side = -try
							break
				left += ROAD_EVERY
			left -= length
	# By people and doors still in the dark.
	var dark: Array[Vector2] = []
	for at: Vector2 in town:
		if not zone.is_cleared(at):
			dark.append(at)
	for room: Array in zone.rooms:
		var door: Vector3 = room[0] * Vector3(room[2], 0, room[1].y + 1.5)
		var at := Vector2(door.x, door.z)
		if town.any(func(one: Vector2) -> bool: return one.distance_to(at) < ROAD_REACH):
			dark.append(at)
	for at: Vector2 in dark:
		if (lamps + lights).any(func(other: Vector2) -> bool: return other.distance_to(at) < DARK):
			continue
		var found := false
		for away: float in [2.5, 3.5, 5.0, 6.5]:
			for k in 12:
				var beside := at + Vector2.RIGHT.rotated(TAU * k / 12.0 + at.x) * away
				if not found and fits.call(beside, APART * 0.7):
					lamps.append(beside)
					found = true
	# And the ground among them that's still dark.
	for at: Vector2 in town:
		for k in 17:
			var beside := (at + (Vector2.RIGHT.rotated(TAU * k / 8.0) * (5.0 if k < 8 else 10.0) if k < 16 else Vector2.ZERO)).snapped(Vector2.ONE)
			if not (lamps + lights).any(func(other: Vector2) -> bool: return other.distance_to(beside) < DARK_GROUND) and fits.call(beside, DARK_GROUND):
				lamps.append(beside)
	var kind: String = LANDS.get(layout.climate, "lamp_iron")
	var placed_script: Script = load("res://scripts/content/zone_placed.gd")
	for at in lamps:
		var entry: Resource = placed_script.new()
		entry.name = NAME
		entry.kind = kind
		entry.at = at.snapped(Vector2.ONE * 0.1)
		entry.size = placed_script.SIZES[kind]
		# Turned a little any way, the same each time.
		entry.turn = snappedf(fposmod(at.x * 7.3 + at.y * 3.1, 360.0), 1.0)
		layout.placed.append(entry)
	ResourceSaver.save(layout, file)
	print("LAMPS %s: %d %s, %d people in towns, %d fires outside" % [key, lamps.size(), kind, town.size(), lights.size()])
	holder.queue_free()
	for i in 4:
		await process_frame


static func _from(at: Vector2, line: PackedVector2Array) -> float:
	var nearest := INF
	for i in line.size() - 1:
		nearest = minf(nearest, at.distance_to(Geometry2D.get_closest_point_to_segment(at, line[i], line[i + 1])))
	return nearest
