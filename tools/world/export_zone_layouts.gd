extends Node
## Draws each built zone's land as the world map has it (data/world/zone_land,
## tools/world/export_zone_land.py) under what the zone holds now: the lie of
## its land in its square (heights, edge mountains, water), its places,
## spawns, chests, roads, graveyard and passes. One SVG a zone in
## docs/concepts/zones/land/, for planning what fills its new land.
##   <console exe> --headless --path C:/ai-rpg res://tools/world/export_zone_layouts.tscn [-- --zone=gravesend]

const LAND_DIR := "res://data/world/zone_land/"
const OUT_DIR := "res://docs/concepts/zones/land/"
## Pixels across the picture's land.
static var PICTURE := 760.0

const SEA := "#8ab2c0"
const NEW_LAND := "#cfe3b4"
const OTHER := "#cdc8b8"
const HIGHLAND := "#a39a88"


func _ready() -> void:
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--zone="):
			only = arg.trim_prefix("--zone=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	for continent: String in World.CONTINENTS:
		for zone_name: String in World.CONTINENTS[continent]:
			var key := ZoneEdits.key_for(zone_name)
			if only != "" and key != only:
				continue
			var zone: Zone = load(World.CONTINENTS[continent][zone_name]).instantiate()
			_draw(zone, key)
			zone.free()
	get_tree().quit()


func _draw(zone: Zone, key: String) -> void:
	var header: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAND_DIR + key + ".json"))
	var cells := FileAccess.get_file_as_bytes(LAND_DIR + key + ".bin")
	# ZoneLand's bytes to the drawing's codes: 0 sea, 1 highland, 2 its own
	# land, 3 another zone's.
	for i in cells.size():
		var v := cells[i]
		cells[i] = 0 if v & ZoneLand.SEA_BIT else 1 if v == 0 else 2 if v == ZoneLand.OWN else 3
	var step := float(header.step)
	var cols := int(header.cols)
	var rows := int(header.rows)
	var origin := Vector2(header.origin[0], header.origin[1])
	var square := Rect2(zone.center - Vector2.ONE * zone.size / 2.0, Vector2.ONE * zone.size)
	var scale := PICTURE / maxf(cols, rows) / step
	var at := func(p: Vector2) -> Vector2: return (p - origin) * scale + Vector2(20, 60)
	var water := -INF
	var script := zone.get_script() as GDScript
	var level: Variant = script.get("WATER_LEVEL")
	if level == null:
		level = script.get_script_constant_map().get("WATER_LEVEL")
	if level != null:
		water = float(level)
	var out := PackedStringArray()
	var width := maxf(cols * step * scale + 40.0, 720.0)
	var height := rows * step * scale + 150.0
	out.append('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d" width="%d" height="%d" font-family="sans-serif">' % [width, height, width, height])
	out.append('<rect width="100%" height="100%" fill="#ffffff"/>')
	out.append('<text x="20" y="28" font-size="18" fill="#2c2c2a">%s: the map\'s land (%d%% outside today\'s square)</text>' % [zone.zone_name, roundi(float(header.land_outside_square) * 100.0)])
	out.append('<text x="20" y="48" font-size="12" fill="#5f5e5a">Pale green: new land the map gives it. Grey: other zones. North up. Cells of %d yards.</text>' % roundi(step))
	var px := step * scale
	for r in rows:
		var c := 0
		while c < cols:
			var code := cells[r * cols + c]
			var spot := origin + Vector2(c + 0.5, r + 0.5) * step
			if code == 2 and square.has_point(spot):
				# Today's ground: shaded by height, its mountains and water.
				var height_here := zone.height_at(spot.x, spot.y)
				var colour := _relief(height_here, zone.edge_ring(spot), water)
				var p: Vector2 = at.call(origin + Vector2(c, r) * step)
				out.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s"/>' % [p.x, p.y, px + 0.3, px + 0.3, colour])
				c += 1
				continue
			var run := c
			while run < cols and cells[r * cols + run] == code and not (code == 2 and square.has_point(origin + Vector2(run + 0.5, r + 0.5) * step)):
				run += 1
			var fill: String = [SEA, HIGHLAND, NEW_LAND][mini(code, 2)] if code <= 2 else OTHER
			var p: Vector2 = at.call(origin + Vector2(c, r) * step)
			out.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s"/>' % [p.x, p.y, (run - c) * px + 0.3, px + 0.3, fill])
			c = run
	# Today's square.
	var a: Vector2 = at.call(square.position)
	out.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="none" stroke="#2c2c2a" stroke-width="1.5" stroke-dasharray="6 4"/>' % [a.x, a.y, square.size.x * scale, square.size.y * scale])
	# Roads and passes.
	var roads: Variant = zone.get("ROADS")
	if roads is Array:
		for line: Array in roads:
			out.append(_line(line, at, "#7a5c3c", 1.5))
	for each: Dictionary in zone.passes():
		out.append(_line(each.line, at, "#7a5c3c", 2.5))
	# Spawns, chests, places, the graveyard and hub.
	for spawn: Array in zone.spawns:
		var s: Vector2 = at.call(spawn[1])
		out.append('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="#e24b4a" fill-opacity="0.18" stroke="#a32d2d" stroke-width="0.6"/>' % [s.x, s.y, maxf(float(spawn[2]) * scale, 2.0)])
	for chest: Array in zone.chests:
		var s: Vector2 = at.call(chest[1])
		out.append('<rect x="%.1f" y="%.1f" width="5" height="5" fill="#ba7517"/>' % [s.x - 2.5, s.y - 2.5])
	for place: Array in zone.places:
		var s: Vector2 = at.call(place[1])
		out.append('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="none" stroke="#3c3489" stroke-width="0.8"/>' % [s.x, s.y, float(place[2]) * scale])
		out.append('<text x="%.1f" y="%.1f" font-size="10" fill="#26215c" text-anchor="middle">%s</text>' % [s.x, s.y + 3.0, str(place[0]).xml_escape()])
	var g: Vector2 = at.call(Vector2(zone.graveyard.x, zone.graveyard.z))
	out.append('<text x="%.1f" y="%.1f" font-size="14" fill="#2c2c2a" text-anchor="middle">+</text>' % [g.x, g.y + 5.0])
	var h: Vector2 = at.call(zone.hub)
	out.append('<circle cx="%.1f" cy="%.1f" r="4" fill="#2c2c2a"/>' % [h.x, h.y])
	# Key and scale.
	var y := rows * step * scale + 90.0
	var keys := [[SEA, "Sea"], [NEW_LAND, "New land"], ["#9fbf7f", "Today's land"], ["#8c8070", "Edge mountains"], [OTHER, "Other zones"], [HIGHLAND, "Highland"]]
	for i in keys.size():
		out.append('<rect x="%d" y="%.1f" width="12" height="12" fill="%s"/><text x="%d" y="%.1f" font-size="11" fill="#2c2c2a">%s</text>' % [20 + i * 115, y, keys[i][0], 36 + i * 115, y + 10.0, keys[i][1]])
	y += 26.0
	out.append('<circle cx="26" cy="%.1f" r="5" fill="#e24b4a" fill-opacity="0.3" stroke="#a32d2d" stroke-width="0.6"/><text x="36" y="%.1f" font-size="11" fill="#2c2c2a">Creature spawns</text>' % [y + 5.0, y + 9.0])
	out.append('<rect x="135" y="%.1f" width="6" height="6" fill="#ba7517"/><text x="148" y="%.1f" font-size="11" fill="#2c2c2a">Chests</text>' % [y + 2.0, y + 9.0])
	out.append('<circle cx="215" cy="%.1f" r="4" fill="#2c2c2a"/><text x="225" y="%.1f" font-size="11" fill="#2c2c2a">Town</text><text x="278" y="%.1f" font-size="14" fill="#2c2c2a">+</text><text x="290" y="%.1f" font-size="11" fill="#2c2c2a">Graveyard</text>' % [y + 5.0, y + 9.0, y + 10.0, y + 9.0])
	out.append('<line x1="380" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#2c2c2a" stroke-width="2"/><text x="%.1f" y="%.1f" font-size="11" fill="#2c2c2a">200 yards</text>' % [y + 5.0, 380.0 + 200.0 * scale, y + 5.0, 386.0 + 200.0 * scale, y + 9.0])
	out.append('</svg>')
	var file := FileAccess.open(OUT_DIR + key + ".svg", FileAccess.WRITE)
	file.store_string("\n".join(out))
	print("%s: %s.svg" % [zone.zone_name, key])


## Today's ground's colour: green by height, greyed up the edge mountains,
## blue under its lakes and streams.
static func _relief(height: float, ring: float, water: float) -> String:
	if height < water:
		return "#6f9fb5"
	var land := Color("#9fbf7f").lerp(Color("#6f8f55"), clampf(height / 30.0, 0.0, 1.0))
	return "#" + land.lerp(Color("#8c8070"), clampf(ring * 1.4, 0.0, 1.0)).to_html(false)


static func _line(points: Array, at: Callable, colour: String, width: float) -> String:
	var parts := PackedStringArray()
	for point: Vector2 in points:
		var p: Vector2 = at.call(point)
		parts.append("%.1f,%.1f" % [p.x, p.y])
	return '<polyline points="%s" fill="none" stroke="%s" stroke-width="%.1f" stroke-linejoin="round"/>' % [" ".join(parts), colour, width]
