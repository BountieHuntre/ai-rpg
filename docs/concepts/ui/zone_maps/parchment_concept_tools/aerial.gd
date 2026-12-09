extends SceneTree
## Renders Harrowfield and Ashford Vale from straight above, and writes each zone's road polylines.

var out := OS.get_environment("OUT")

func _initialize() -> void:
	await process_frame
	load("res://scenes/levels/nature.gd").keep_transforms = true
	root.get_node("GameState").player_state = { "continent": "aldmark", "zone": "Harrowfield" }
	var world = load("res://scenes/levels/world.tscn").instantiate()
	root.add_child(world)
	for i in 10:
		await process_frame
	var roads := {}
	for zone in world.zones:
		var list := []
		if "ROADS" in zone:
			for r in zone.ROADS:
				var pts := []
				for p in r:
					pts.append([p.x, p.y])
				list.append(pts)
		roads[zone.zone_name] = list
	var f := FileAccess.open(out + "/roads.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(roads))
	f.close()
	_road_grid(world, Rect2(-1100, -110, 1740, 1440), 2.0, "roadgrid_harrowfield.bin")
	_road_grid(world, Rect2(-330, -250, 660, 470), 1.5, "roadgrid_ashford_vale.bin")
	await _shot(world, Rect2(-1100, -110, 1740, 1440), 1.0, "aerial_harrowfield.png")
	await _shot(world, Rect2(-330, -250, 660, 470), 0.5, "aerial_ashford_vale.png")
	quit()

func _shot(world, area: Rect2, yards_px: float, file: String) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(area.size / yards_px)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.world_3d = root.world_3d
	root.add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = area.size.y
	cam.far = 2000
	cam.position = Vector3(area.get_center().x, 600, area.get_center().y)
	cam.rotation_degrees = Vector3(-90, 0, 0)
	for we in world.find_children("*", "WorldEnvironment", true, false):
		var env: Environment = we.environment.duplicate()
		env.fog_enabled = false
		env.volumetric_fog_enabled = false
		cam.environment = env
	vp.add_child(cam)
	cam.make_current()
	for i in 20:
		await process_frame
	vp.get_texture().get_image().save_png(out + "/" + file)
	vp.queue_free()

## Distance in yards to the nearest road (the layout's roads and the passes' roads), a byte a pixel in tenths.
func _road_grid(world, area: Rect2, yards: float, file: String) -> void:
	var w := int(area.size.x / yards)
	var h := int(area.size.y / yards)
	var d := PackedFloat32Array()
	d.resize(w * h)
	d.fill(25.5)
	for zone in world.zones:
		if not ("ROADS" in zone):
			continue
		for line in zone.ROADS:
			for i in line.size() - 1:
				var a: Vector2 = line[i]
				var b: Vector2 = line[i + 1]
				var box := Rect2(a, Vector2.ZERO).expand(b).grow(26.0)
				var c0 := maxi(0, int((box.position.x - area.position.x) / yards))
				var c1 := mini(w - 1, int((box.end.x - area.position.x) / yards))
				var r0 := maxi(0, int((box.position.y - area.position.y) / yards))
				var r1 := mini(h - 1, int((box.end.y - area.position.y) / yards))
				for r in range(r0, r1 + 1):
					for c in range(c0, c1 + 1):
						var p := area.position + Vector2(c + 0.5, r + 0.5) * yards
						var q := Geometry2D.get_closest_point_to_segment(p, a, b)
						var k := r * w + c
						d[k] = minf(d[k], p.distance_to(q))
	for r in h:
		for c in w:
			var p := area.position + Vector2(c + 0.5, r + 0.5) * yards
			var zone = world.zone_at(Vector3(p.x, 0, p.y))
			if zone and zone.has_method("distance_to_pass"):
				var k := r * w + c
				d[k] = minf(d[k], zone.distance_to_pass(p))
	var bytes := PackedByteArray()
	bytes.resize(w * h)
	for k in w * h:
		bytes[k] = mini(255, int(d[k] * 10.0))
	var f := FileAccess.open(out + "/" + file, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()
	print("roads ", file, " ", w, "x", h)
