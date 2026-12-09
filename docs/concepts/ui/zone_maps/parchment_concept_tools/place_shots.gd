extends SceneTree
## Renders each marked place of Harrowfield (and the vale's priory) on its own from
## an angle, ground hidden, and turns each render into a smooth gold map marker.

var dir := OS.get_environment("OUT")

## [zone, node, world centre, radius, extra nodes shown, marker width in map pixels at 1.5x]
var PLACES := [
	["Ashford Vale", "Priory", Vector2(0, 0), 32.0, [], 78],
	["Harrowfield", "Wexford", Vector2(0, 440), 40.0, [], 64],
	["Harrowfield", "CoombeFarm", Vector2(-190, 470), 26.0, [], 50],
	["Harrowfield", "ThornwickTower", Vector2(380, 450), 14.0, [], 34],
	["Harrowfield", "MirefinVillage", Vector2(332, 592), 12.0, [], 40],
	["Harrowfield", "PellowVineyard", Vector2(140, 640), 22.0, [], 44],
	["Harrowfield", "OldDelve", Vector2(-315, 335), 18.0, ["Caves"], 44],
	["Harrowfield", "Copperhollow", Vector2(172, 300), 18.0, ["Caves"], 44],
	["Harrowfield", "BrigandFarmstead", Vector2(-300, 690), 20.0, [], 46],
	["Harrowfield", "AshwoodLumberCamp", Vector2(380, 700), 22.0, [], 46],
	["Harrowfield", "GrunmawCamp", Vector2(-175, 935), 18.0, [], 42],
	["Harrowfield", "WestGarrison", Vector2(-420, 520), 14.0, [], 38],
	["Harrowfield", "WatchPosts", Vector2(22, 735), 10.0, [], 34],
	["Harrowfield", "ReedfordLanding", Vector2(-260, 778), 16.0, [], 42],
]

const SIZE := 768
const PITCH := -38.0
const YAW := 18.0

func _initialize() -> void:
	await process_frame
	load("res://scenes/levels/nature.gd").keep_transforms = true
	root.get_node("GameState").player_state = { "continent": "aldmark", "zone": "Harrowfield" }
	var world = load("res://scenes/levels/world.tscn").instantiate()
	root.add_child(world)
	for i in 10:
		await process_frame
	var env: Environment
	for we in world.find_children("*", "WorldEnvironment", true, false):
		env = we.environment.duplicate()
	env.fog_enabled = false
	env.volumetric_fog_enabled = false
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.glow_enabled = false
	env.ssao_enabled = false
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.9, 0.88, 0.85)
	env.ambient_light_energy = 0.6
	var all_geo: Array = []
	for zone in world.zones:
		for g in zone.find_children("*", "GeometryInstance3D", true, false):
			all_geo.append(g)
	for g in world.find_children("*", "GeometryInstance3D", true, false):
		if not g in all_geo:
			all_geo.append(g)
	var sheet := Image.create(1400, 400, false, Image.FORMAT_RGBA8)
	sheet.fill(Color8(206, 172, 110))
	var sx := 10
	var only := OS.get_environment("ONLY")
	for spec in PLACES:
		if only != "" and spec[1] != only:
			continue
		var zone = world.zone_named(spec[0])
		var shown: Array = []
		for name in [spec[1]] + spec[4]:
			var node: Node = zone.get_node_or_null(NodePath(name))
			if node == null:
				print("missing ", spec[0], "/", name)
				continue
			if node is GeometryInstance3D:
				shown.append(node)
			shown.append_array(node.find_children("*", "GeometryInstance3D", true, false))
		for g in all_geo:
			g.visible = g in shown
		var center: Vector2 = spec[2]
		var radius: float = spec[3]
		var ground: float = world.height_at(center.x, center.y)
		var raw := await _shot(Vector3(center.x, ground, center.y), radius, env)
		raw = _circle_crop(raw, radius)
		raw.save_png(dir + "/mk/raw_%s.png" % spec[1])
		var marker := _gild(raw, int(spec[5]))
		marker.save_png(dir + "/mk/marker_%s.png" % spec[1])
		var big := marker.duplicate()
		big.resize(marker.get_width() * 3, marker.get_height() * 3, Image.INTERPOLATE_BILINEAR)
		if sx + big.get_width() > sheet.get_width():
			sx = 10
		sheet.blend_rect(big, Rect2i(Vector2i.ZERO, big.get_size()), Vector2i(sx, 380 - big.get_height()) if spec[0] != "x" else Vector2i.ZERO)
		sx += big.get_width() + 8
		print("done ", spec[1])
	sheet.save_png(dir + "/mk/markers_sheet.png")
	quit()


func _shot(target: Vector3, radius: float, env: Environment) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE)
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.world_3d = root.world_3d
	root.add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = radius * 2.6
	cam.far = 1000
	cam.environment = env
	vp.add_child(cam)
	cam.rotation_degrees = Vector3(PITCH, YAW, 0)
	cam.global_position = target + Vector3(0, radius * 0.3, 0) + cam.global_transform.basis.z * 300.0
	cam.make_current()
	for i in 12:
		await process_frame
	var img := vp.get_texture().get_image()
	vp.queue_free()
	img.convert(Image.FORMAT_RGBA8)
	return img


## Keeps only what's within the place's circle on the ground (an ellipse on screen), fading out at its rim.
func _circle_crop(img: Image, radius: float) -> Image:
	var c := Vector2(SIZE / 2.0, SIZE / 2.0 + SIZE * 0.06)
	var rx := SIZE * 0.5 * 0.92
	for y in SIZE:
		for x in SIZE:
			var px := img.get_pixel(x, y)
			if px.a <= 0.0:
				continue
			var d := Vector2((x - c.x) / rx, (y - c.y) / (rx * 1.15)).length()
			if d > 1.0:
				px.a *= clampf((1.08 - d) / 0.08, 0, 1)
				img.set_pixel(x, y, px)
	return img


## Shrinks the render to the marker's width and tones it gold, with an ink edge.
func _gild(raw: Image, width: int) -> Image:
	var used := raw.get_used_rect()
	if used.size.x < 4:
		return Image.create(4, 4, false, Image.FORMAT_RGBA8)
	var img := raw.get_region(used)
	var height := int(round(float(width) * img.get_height() / img.get_width()))
	while img.get_width() > width * 2:
		img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_BILINEAR)
	img.resize(width, height, Image.INTERPOLATE_BILINEAR)
	# Light range of what's drawn, for the tone.
	var lows: Array[float] = []
	for y in height:
		for x in width:
			var p := img.get_pixel(x, y)
			if p.a > 0.5:
				lows.append(p.get_luminance())
	lows.sort()
	var lo: float = lows[int(lows.size() * 0.04)] if lows.size() > 0 else 0.0
	var hi: float = lows[int(lows.size() * 0.97)] if lows.size() > 0 else 1.0
	var ink := Color8(84, 50, 14)
	var mid := Color8(212, 160, 62)
	var light := Color8(252, 226, 140)
	var pad := 2
	var out := Image.create(width + pad * 2, height + pad * 2, false, Image.FORMAT_RGBA8)
	# Ink round the edge first.
	for y in out.get_height():
		for x in out.get_width():
			var a := 0.0
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var sx := x - pad + dx
					var sy := y - pad + dy
					if sx >= 0 and sy >= 0 and sx < width and sy < height:
						a = maxf(a, img.get_pixel(sx, sy).a)
			if a > 0:
				out.set_pixel(x, y, Color(ink, a))
	for y in height:
		for x in width:
			var p := img.get_pixel(x, y)
			if p.a <= 0:
				continue
			var t := clampf((p.get_luminance() - lo) / maxf(hi - lo, 0.05), 0, 1)
			var col := ink.lerp(mid, smoothstep(0.0, 0.55, t)) if t < 0.55 else mid.lerp(light, smoothstep(0.55, 1.0, t))
			# Edges inside: where the light jumps, darker.
			var jump := 0.0
			if x > 0 and y > 0:
				jump = absf(p.get_luminance() - img.get_pixel(x - 1, y).get_luminance()) + absf(p.get_luminance() - img.get_pixel(x, y - 1).get_luminance())
			col = col.lerp(ink, clampf(jump * 2.5, 0, 0.7))
			var under := out.get_pixel(x + pad, y + pad)
			out.set_pixel(x + pad, y + pad, under.lerp(Color(col, 1.0), p.a))
	return out
