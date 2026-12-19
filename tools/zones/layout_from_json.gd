extends SceneTree
## Writes a zone's layout resource (data/zones/<key>.tres, ZoneLayout) from a
## JSON spec, for building a new zone's layout from its concept rather than
## by hand in the Inspector. Points are [x, z].
##   <console exe> --headless --path C:/ai-rpg -s res://tools/zones/layout_from_json.gd -- <spec.json> <key>
## The spec: { zone_name, climate, places: [[name, [x, z], radius]...],
## flats: [[name, key, [x, z], radius, height]...], hills: [[name, [x, z],
## radius, height]...], roads: [[name, [[x, z]...]]...], woods, spawns:
## [[name, entry, [x, z], radius, count]...], chests: [[entry, [x, z],
## radius, count]...], quest_objects: [[entry, node name, [x, z], facing]...]
## (left as they are when not given), enclosures: [[name, [least], [most], [outside],
## [inside]]...] }. A layout already there keeps its buildings, placed and
## detached entries (moved in the Zone Editor).


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		printerr("usage: -- <spec.json> <key>")
		quit(1)
		return
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var path := "res://data/zones/%s.tres" % args[1]
	var layout: ZoneLayout = load(path) if ResourceLoader.exists(path) else ZoneLayout.new()
	layout.zone_name = spec.get("zone_name", "")
	layout.climate = spec.get("climate", "")
	var places: Array[ZonePlace] = []
	for each: Array in spec.get("places", []):
		places.append(_place(each[0], each[1], each[2]))
	layout.places = places
	var woods: Array[ZonePlace] = []
	for each: Array in spec.get("woods", []):
		woods.append(_place(each[0], each[1], each[2]))
	layout.woods = woods
	var flats: Array[ZoneArea] = []
	for each: Array in spec.get("flats", []):
		var area := ZoneArea.new()
		area.name = each[0]
		area.key = each[1]
		area.center = _v(each[2])
		area.radius = each[3]
		area.height = each[4]
		flats.append(area)
	layout.flats = flats
	var hills: Array[ZoneArea] = []
	for each: Array in spec.get("hills", []):
		var area := ZoneArea.new()
		area.name = each[0]
		area.center = _v(each[1])
		area.radius = each[2]
		area.height = each[3]
		hills.append(area)
	layout.hills = hills
	var roads: Array[ZoneRoad] = []
	for each: Array in spec.get("roads", []):
		var road := ZoneRoad.new()
		road.name = each[0]
		var points := PackedVector2Array()
		for point: Array in each[1]:
			points.append(_v(point))
		road.points = points
		roads.append(road)
	layout.roads = roads
	var spawns: Array[ZoneSpawn] = []
	for each: Array in spec.get("spawns", []):
		var spawn := ZoneSpawn.new()
		spawn.name = each[0]
		spawn.entry = int(each[1])
		spawn.center = _v(each[2])
		spawn.radius = each[3]
		spawn.count = int(each[4])
		spawns.append(spawn)
	layout.spawns = spawns
	var chests: Array[ZoneChest] = []
	for each: Array in spec.get("chests", []):
		var chest := ZoneChest.new()
		chest.entry = int(each[0])
		chest.center = _v(each[1])
		chest.radius = each[2]
		chest.count = int(each[3])
		chests.append(chest)
	layout.chests = chests
	if spec.has("quest_objects"):
		var objects: Array[ZoneQuestObject] = []
		for each: Array in spec.quest_objects:
			var object := ZoneQuestObject.new()
			object.entry = int(each[0])
			object.node_name = each[1]
			object.at = _v(each[2])
			object.facing = each[3]
			objects.append(object)
		layout.quest_objects = objects
	var enclosures: Array[ZoneEnclosure] = []
	for each: Array in spec.get("enclosures", []):
		var wall := ZoneEnclosure.new()
		wall.name = each[0]
		wall.least = _v(each[1])
		wall.most = _v(each[2])
		wall.outside = _v(each[3])
		wall.inside = _v(each[4])
		enclosures.append(wall)
	layout.enclosures = enclosures
	var error := ResourceSaver.save(layout, path)
	print("%s: %s" % [path, "saved" if error == OK else "error %d" % error])
	quit(0 if error == OK else 1)


func _place(name: String, at: Array, radius: float) -> ZonePlace:
	var place := ZonePlace.new()
	place.name = name
	place.center = _v(at)
	place.radius = radius
	return place


func _v(point: Array) -> Vector2:
	return Vector2(float(point[0]), float(point[1]))
