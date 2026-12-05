extends Node
## Samples each built zone as the game builds it, for its painted zone map
## (tools/world/paint_zone_maps.py): over the zone's land (Zone.bounds_rect)
## at a few yards a pixel, the ground's height, whose land it is, water, the
## ground's layers (dirt, cobbles, rock, forest floor), and the buildings seen
## from above (each building's highest triangle's colour); with its trees,
## rocks and cacti, its places and its square. One region of zones joined by
## passes is built at a time, as the game builds them.
##   <console exe> --headless --path C:/ai-rpg res://tools/world/export_zone_maps.tscn [-- --zone=ashford_vale,harrowfield]
## Writes build/zone_maps/<zone key>.json and .bin (per pixel: f32 height,
## then bytes: land, water, dirt, cobbles, rock, forest, building r, g, b, and
## 1 under a building, 2 under a small prop such as a crate or a stall).

const OUT_DIR := "res://build/zone_maps/"
## The picture's pixels along its longer side, near enough: the yards a pixel
## are rounded up to a half yard.
static var PICTURE_PIXELS := 720.0
## Land codes in the .bin.
const HIGHLAND := 0
const OWN := 1
const OTHER := 2
const SEA := 3
## Building pieces drawn as small props, not buildings.
const SMALL_KINDS := ["sign", "crate", "barrel", "bale", "box", "cylinder", "stall", "well", "flag", "door", "anvil", "fence", "cart", "post"]


func _ready() -> void:
	var only := PackedStringArray()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--zone="):
			only = arg.trim_prefix("--zone=").split(",")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	Nature.keep_transforms = true
	BuildingKit.keep_pieces = true
	var done := {}
	for continent: String in World.CONTINENTS:
		for zone_name: String in World.CONTINENTS[continent]:
			if done.has(zone_name):
				continue
			var wanted := World.region_of(zone_name).filter(func(each: String) -> bool:
				return only.is_empty() or ZoneEdits.key_for(each) in only)
			if wanted.is_empty():
				for each in World.region_of(zone_name):
					done[each] = true
				continue
			GameState.player_state = { "continent": continent, "zone": zone_name }
			var world: World = load("res://scenes/levels/world.tscn").instantiate()
			add_child(world)
			for i in 3:
				await get_tree().process_frame
			for zone: Zone in world.zones:
				done[zone.zone_name] = true
				if only.is_empty() or ZoneEdits.key_for(zone.zone_name) in only:
					_export(zone)
			world.queue_free()
			await get_tree().process_frame
	get_tree().quit()


func _export(zone: Zone) -> void:
	var started := Time.get_ticks_msec()
	var key := ZoneEdits.key_for(zone.zone_name)
	var area := zone.bounds_rect()
	var yards := ceilf(maxf(area.size.x, area.size.y) / PICTURE_PIXELS * 2.0) / 2.0
	var cols := ceili(area.size.x / yards)
	var rows := ceili(area.size.y / yards)
	var land := zone.zone_land()
	var water_level := -INF
	var water_node := zone.get_node_or_null("Water") as Node3D
	if water_node:
		water_level = water_node.position.y
	var square := Rect2(zone.center - Vector2.ONE * zone.size / 2.0, Vector2.ONE * zone.size)
	var roofs := _roofs(zone, area.position, yards, cols, rows)
	var bytes := PackedByteArray()
	bytes.resize(cols * rows * 14)
	for r in rows:
		for c in cols:
			var point := area.position + Vector2(c + 0.5, r + 0.5) * yards
			var i := (r * cols + c) * 14
			var y := zone.ground_height(point.x, point.y)
			bytes.encode_float(i, y)
			var code := OWN
			var sea := false
			if land:
				var at := land.cell_of(point)
				var v := land.code(at.x, at.y)
				sea = v < 0 or v & ZoneLand.SEA_BIT != 0
				var who := v & 0x7F if v >= 0 else -1
				code = SEA if sea else HIGHLAND if who == 0 else OWN if who == ZoneLand.OWN else OTHER
			elif not square.has_point(point):
				code = OTHER
			bytes[i + 4] = code
			var wet := false
			if square.has_point(point) and y < water_level:
				wet = true
			elif sea or (land and zone.by_sea(point) and y < Zone.SEA_LEVEL):
				wet = y < Zone.SEA_LEVEL + 0.05
				# Sea cells by foreign land rise into the edge mountains: ours.
				if sea and not wet:
					bytes[i + 4] = OWN
			bytes[i + 5] = 1 if wet else 0
			if zone._ground_weights.is_valid():
				var step := 1.0
				var normal := Vector3(zone.ground_height(point.x - step, point.y) - zone.ground_height(point.x + step, point.y), 2.0 * step,
					zone.ground_height(point.x, point.y - step) - zone.ground_height(point.x, point.y + step)).normalized()
				var layers: Color = zone._ground_weights.call(point.x, point.y, y, normal)
				bytes[i + 6] = clampi(roundi(layers.r * 255.0), 0, 255)
				bytes[i + 7] = clampi(roundi(layers.g * 255.0), 0, 255)
				bytes[i + 8] = 255 if zone.shows_rock(point, y, zone._ground_weights) else clampi(roundi(layers.b * 100.0), 0, 100)
				bytes[i + 9] = clampi(roundi(layers.a * 255.0), 0, 255)
			var roof: Variant = roofs.get(r * cols + c)
			if roof != null:
				var colour: Color = roof[1]
				bytes[i + 10] = maxi(colour.r8, 1)
				bytes[i + 11] = colour.g8
				bytes[i + 12] = colour.b8
				bytes[i + 13] = 2 if roof[2] else 1
	var trees: Array = []
	for body_name in ["Trees", "Rocks", "Cacti"]:
		var body := zone.get_node_or_null(body_name)
		if body == null:
			continue
		for view: MultiMeshInstance3D in body.find_children("*", "MultiMeshInstance3D", true, false):
			var kind := _kind_of(view.multimesh.mesh, body_name)
			var list: Array = view.multimesh.get_meta("transforms", [])
			for each: Transform3D in list:
				var at := view.global_transform * each
				if area.has_point(Vector2(at.origin.x, at.origin.z)):
					trees.append([snappedf(at.origin.x, 0.1), snappedf(at.origin.z, 0.1), kind, snappedf(at.basis.get_scale().y, 0.01)])
	var buildings := _buildings(zone, area)
	var marks := _marks(zone, area)
	var places: Array = []
	for place: Array in zone.places:
		var at: Vector2 = place[1]
		places.append([place[0], at.x, at.y, place[2]])
	var header := {
		"name": zone.zone_name, "key": key, "continent": zone.continent,
		"origin": [area.position.x, area.position.y], "yards": yards, "cols": cols, "rows": rows,
		"square": [square.position.x, square.position.y, square.size.x, square.size.y],
		"water_level": water_level if water_level > -INF else null, "sea_level": Zone.SEA_LEVEL,
		"trees": trees, "buildings": buildings, "marks": marks, "places": places, "hub": [zone.hub.x, zone.hub.y],
	}
	var base := ProjectSettings.globalize_path(OUT_DIR + key)
	var file := FileAccess.open(base + ".json", FileAccess.WRITE)
	file.store_string(JSON.stringify(header))
	file.close()
	file = FileAccess.open(base + ".bin", FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
	print("export_zone_maps: %s %dx%d at %.1f yards, %d trees, %d ms" % [zone.zone_name, cols, rows, yards, trees.size(), Time.get_ticks_msec() - started])


## Each pixel's building seen from above: [height, colour] of the highest
## triangle over it, from the zone's building pieces (BuildingKit.keep_pieces).
func _roofs(zone: Zone, origin: Vector2, yards: float, cols: int, rows: int) -> Dictionary:
	var out := {}
	for piece: Dictionary in zone.building_pieces:
		var move: Transform3D = piece.get("move", Transform3D.IDENTITY)
		var small := str(piece.get("kind", "")) in SMALL_KINDS
		var surfaces: Dictionary = piece.get("surfaces", {})
		if surfaces.is_empty():
			# A baked solid (a great tree, a bower, a tipi): its outline.
			var hull: PackedVector2Array = piece.get("hull", PackedVector2Array())
			if hull.size() >= 3:
				_fill(out, hull, 0.0, _baked_colour(str(piece.get("kind", ""))), small, origin, yards, cols, rows)
			continue
		for colour: Color in surfaces:
			var points: PackedVector3Array = surfaces[colour][0]
			for t in range(0, points.size() - 2, 3):
				var a := move * points[t]
				var b := move * points[t + 1]
				var c := move * points[t + 2]
				var flat := PackedVector2Array([Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)])
				_fill(out, flat, maxf(a.y, maxf(b.y, c.y)), colour, small, origin, yards, cols, rows)
	return out


func _fill(out: Dictionary, polygon: PackedVector2Array, height: float, colour: Color, small: bool, origin: Vector2, yards: float, cols: int, rows: int) -> void:
	var box := Rect2(polygon[0], Vector2.ZERO)
	for p in polygon:
		box = box.expand(p)
	var c0 := maxi(floori((box.position.x - origin.x) / yards), 0)
	var c1 := mini(floori((box.end.x - origin.x) / yards), cols - 1)
	var r0 := maxi(floori((box.position.y - origin.y) / yards), 0)
	var r1 := mini(floori((box.end.y - origin.y) / yards), rows - 1)
	for r in range(r0, r1 + 1):
		for c in range(c0, c1 + 1):
			var p := origin + Vector2(c + 0.5, r + 0.5) * yards
			if not Geometry2D.is_point_in_polygon(p, polygon):
				continue
			var i := r * cols + c
			var old: Variant = out.get(i)
			if old == null or height >= float(old[0]):
				out[i] = [height, colour, small and (old == null or bool(old[2]))]


## Landmarks for the map's markers: [kind, x, z, facing, name]. Cave mouths
## ("lair" or "den", facing the way the cave runs in), campfires out in the
## open ("camp"), the graveyard, forges, spell focuses ("well": moonwells,
## wells) and where each pass crosses the zone's border ("pass", facing out
## of the zone, named for the zone beyond).
func _marks(zone: Zone, area: Rect2) -> Array:
	var out: Array = []
	for cave: Dictionary in zone.caves:
		var mouth: Vector2 = cave.mouth
		out.append([str(cave.kind), snappedf(mouth.x, 0.1), snappedf(mouth.y, 0.1), snappedf(float(cave.facing), 0.01), str(cave.get("name", ""))])
	for fire: Node3D in zone.find_children("Campfire*", "Node3D", true, false):
		var at := fire.global_position
		if absf(at.y - zone.height_at(at.x, at.z)) > 3.0:
			continue
		out.append(["camp", snappedf(at.x, 0.1), snappedf(at.z, 0.1), 0.0, ""])
	if zone.graveyard != Vector3.ZERO:
		out.append(["graveyard", snappedf(zone.graveyard.x, 0.1), snappedf(zone.graveyard.z, 0.1), 0.0, ""])
	for forge in zone.forges:
		out.append(["forge", snappedf(forge.x, 0.1), snappedf(forge.y, 0.1), 0.0, ""])
	for focus: Array in zone.spell_focuses:
		var at: Vector2 = focus[1]
		out.append(["well", snappedf(at.x, 0.1), snappedf(at.y, 0.1), 0.0, ""])
	var square := Rect2(zone.center - Vector2.ONE * zone.size / 2.0, Vector2.ONE * zone.size)
	var world := zone.get_parent() as World
	for pass_data: Dictionary in zone.passes():
		var line: Array = pass_data.line
		var first: Vector2 = line[0]
		var last: Vector2 = line[line.size() - 1]
		var inside := square.has_point(first)
		if inside == square.has_point(last):
			continue
		var beyond := last if inside else first
		# The crossing: where the line meets the border it names.
		var crossing := beyond
		for i in line.size() - 1:
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			if square.has_point(a) != square.has_point(b):
				var t := 0.5
				if pass_data.has("x"):
					t = (float(pass_data.x) - a.x) / (b.x - a.x) if b.x != a.x else 0.5
				elif pass_data.has("z"):
					t = (float(pass_data.z) - a.y) / (b.y - a.y) if b.y != a.y else 0.5
				crossing = a.lerp(b, clampf(t, 0.0, 1.0))
		var other: Zone = world.zone_at(Vector3(beyond.x, 0, beyond.y)) if world else null
		var out_way := (beyond - crossing).normalized()
		# A shut pass (Zone.shut) names the zone it will lead to; "shut" last.
		var beyond_name := other.zone_name if other and other != zone else String(pass_data.get("to", ""))
		out.append(["pass", snappedf(crossing.x, 0.1), snappedf(crossing.y, 0.1), snappedf(out_way.angle(), 0.01),
			beyond_name, "shut" if Zone.shut(pass_data) else ""])
	return out.filter(func(m: Array) -> bool: return area.has_point(Vector2(m[1], m[2])))


## Each building (not small props): [kind, middle x, z, width, depth, turn,
## height, roof r, g, b], from its triangles: the box round them turned to
## its longest wall, the roof's colour its highest triangle's.
func _buildings(zone: Zone, area: Rect2) -> Array:
	var out: Array = []
	for piece: Dictionary in zone.building_pieces:
		var kind := str(piece.get("kind", ""))
		if kind in SMALL_KINDS:
			continue
		var move: Transform3D = piece.get("move", Transform3D.IDENTITY)
		var surfaces: Dictionary = piece.get("surfaces", {})
		var flat := PackedVector2Array()
		var top := -INF
		var roof := Color(0.5, 0.45, 0.4)
		var low := INF
		for colour: Color in surfaces:
			var points: PackedVector3Array = surfaces[colour][0]
			for t in range(0, points.size() - 2, 3):
				var y := -INF
				for v in 3:
					var p := move * points[t + v]
					flat.append(Vector2(p.x, p.z))
					y = maxf(y, p.y)
					low = minf(low, p.y)
				if y > top:
					top = y
					roof = colour
		if flat.is_empty():
			var hull: PackedVector2Array = piece.get("hull", PackedVector2Array())
			if hull.size() < 3:
				continue
			flat = hull
			roof = _baked_colour(kind)
			top = 6.0
			low = 0.0
		var hull := Geometry2D.convex_hull(flat)
		# The turn of the hull's longest edge, and the box round it that way.
		var turn := 0.0
		var longest := 0.0
		for i in hull.size() - 1:
			var edge := hull[i + 1] - hull[i]
			if edge.length() > longest:
				longest = edge.length()
				turn = edge.angle()
		var lo := Vector2.INF
		var hi := -Vector2.INF
		for p in hull:
			var q := p.rotated(-turn)
			lo = lo.min(q)
			hi = hi.max(q)
		var middle := ((lo + hi) / 2.0).rotated(turn)
		if not area.has_point(middle):
			continue
		out.append([kind, snappedf(middle.x, 0.1), snappedf(middle.y, 0.1), snappedf(hi.x - lo.x, 0.1), snappedf(hi.y - lo.y, 0.1),
			snappedf(turn, 0.01), snappedf(top - low, 0.1), roof.r8, roof.g8, roof.b8])
	return out


static func _baked_colour(kind: String) -> Color:
	if "tree" in kind:
		return Color(0.32, 0.45, 0.4)
	if "tipi" in kind or "longhouse" in kind:
		return Color(0.62, 0.48, 0.32)
	if "bower" in kind:
		return Color(0.45, 0.4, 0.62)
	return Color(0.5, 0.45, 0.4)


static func _kind_of(mesh: Mesh, body_name: String) -> String:
	if body_name == "Rocks":
		return "rock"
	if body_name == "Cacti":
		return "cactus"
	var path := mesh.resource_path if mesh else ""
	for kind in ["pine", "oak", "dead_tree", "palm", "cactus", "elf_tree"]:
		if kind in path or (mesh and kind in mesh.resource_name):
			return kind
	return "tree"
