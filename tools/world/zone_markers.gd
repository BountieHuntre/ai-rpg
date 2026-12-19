class_name ZoneMarkers
extends RefCounted
## The zone maps' place markers: each place of a zone rendered on its own from
## an angle (its buildings and props, with the ground, nature, water and units
## hidden) and turned into a small gold drawing with an ink edge, so a marker
## looks vaguely like the place it stands for (the priory shows the priory).
## Caves get a drawn mound with its mouth. Run by export_zone_maps.gd when it
## has a window (rendering needs one); markers go to
## assets/textures/zone_maps/markers/<zone>/ and are listed in the export.

## The render's size in pixels, the camera's pitch and turn (degrees).
static var SHOT_PIXELS := 768
static var SHOT_PITCH := -38.0
static var SHOT_YAW := 18.0
## The camera's view across, as a share of the place's radius.
static var SHOT_SPAN := 2.6
## A marker's picture's width in pixels (the game draws it at its size in yards).
static var MARKER_PIXELS := 96
## A marker's width on the map in yards: what was drawn across, times this,
## kept between the least and the most.
static var MARKER_SCALE := 1.0
static var MARKER_LEAST := 26.0
static var MARKER_MOST := 90.0
## Places whose render covers less of the frame than this share have nothing
## to show and get no marker.
static var LEAST_COVER := 0.004
## What's drawn must lie this near the middle of the render (a share of its
## width), else it's something beside the place (a wall of the next one).
static var OFF_MIDDLE := 0.22
## Two markers nearer than this many yards: only the fuller one is kept.
static var NEAREST := 35.0
## Places scattered in pieces over less than this share of their box are
## packed toward their middle by PACK, so a spread camp still reads as one.
static var SCATTERED := 0.22
static var PACK := 0.6
## Tones of the gilding, dark to light, the light levels between them, and the ink.
const TONES := [Color(0.45, 0.28, 0.08), Color(0.7, 0.49, 0.16), Color(0.88, 0.69, 0.29), Color(0.99, 0.9, 0.6)]
const BANDS := [0.2, 0.48, 0.78]
const INK := Color(0.33, 0.2, 0.055)
## Worked at this many times the marker's size, then halved twice.
const UP := 4

## Top-level nodes of a zone never drawn in a place's render.
const HIDDEN_TOPS := ["Ground", "Water", "Sea", "CreekMouth", "Creatures", "GatherNodes", "Caves", "PassGates", "Objects", "Clutter"]
const HIDDEN_PREFIXES := ["Trees", "Rocks", "Cacti", "Clutter"]


## Whether a geometry node of a zone is drawn in place renders: buildings,
## walls, props and fields; not the ground, nature, water, units or effects.
static func shown_in_render(zone: Node, node: GeometryInstance3D) -> bool:
	if node is GPUParticles3D or node is CPUParticles3D:
		return false
	var top: Node = node
	while top.get_parent() != zone and top.get_parent() != null:
		if top is PlayerUnit or top is Npc or top is Enemy:
			return false
		top = top.get_parent()
	if top is PlayerUnit or top is Npc or top is Enemy:
		return false
	if String(top.name) in HIDDEN_TOPS:
		return false
	for prefix: String in HIDDEN_PREFIXES:
		if String(top.name).begins_with(prefix):
			return false
	return true


## Renders a spot from the marker's angle: the world as it's shown, on a clear
## background, the ground under it at its foot. Returns the picture.
static func shoot(host: Node, target: Vector3, radius: float, env: Environment) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i(SHOT_PIXELS, SHOT_PIXELS)
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.world_3d = host.get_viewport().world_3d
	host.add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = radius * SHOT_SPAN
	cam.far = 1000
	cam.environment = env
	vp.add_child(cam)
	cam.rotation_degrees = Vector3(SHOT_PITCH, SHOT_YAW, 0)
	cam.global_position = target + Vector3(0, radius * 0.3, 0) + cam.global_transform.basis.z * 300.0
	cam.make_current()
	for i in 12:
		await host.get_tree().process_frame
	var img := vp.get_texture().get_image()
	vp.queue_free()
	img.convert(Image.FORMAT_RGBA8)
	_circle_crop(img)
	return img


## The environment for renders: no fog, glow or occlusion, an even light.
static func render_environment(world: Node) -> Environment:
	var env: Environment = null
	for each: WorldEnvironment in world.find_children("*", "WorldEnvironment", true, false):
		env = each.environment.duplicate()
	if env == null:
		env = Environment.new()
	env.fog_enabled = false
	env.volumetric_fog_enabled = false
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.glow_enabled = false
	env.ssao_enabled = false
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.9, 0.88, 0.85)
	env.ambient_light_energy = 0.6
	return env


## Keeps only what's within the place's circle on the ground (an ellipse on
## screen), fading out at its rim.
static func _circle_crop(img: Image) -> void:
	var size := img.get_width()
	var c := Vector2(size / 2.0, size / 2.0 + size * 0.06)
	var rx := size * 0.5 * 0.92
	for y in size:
		for x in size:
			var px := img.get_pixel(x, y)
			if px.a <= 0.0:
				continue
			var d := Vector2((x - c.x) / rx, (y - c.y) / (rx * 1.15)).length()
			if d > 1.0:
				px.a *= clampf((1.08 - d) / 0.08, 0, 1)
				img.set_pixel(x, y, px)


## How much of the render is drawn (0 to 1).
static func cover(img: Image) -> float:
	var used := img.get_used_rect()
	if used.size.x <= 0:
		return 0.0
	var seen := 0
	for y in range(used.position.y, used.end.y, 2):
		for x in range(used.position.x, used.end.x, 2):
			if img.get_pixel(x, y).a > 0.5:
				seen += 1
	return seen * 4.0 / float(img.get_width() * img.get_height())


## Whether what a render shows lies round its middle, where the place is.
static func centred(img: Image) -> bool:
	var sum := Vector2.ZERO
	var weight := 0.0
	for y in range(0, img.get_height(), 4):
		for x in range(0, img.get_width(), 4):
			var a := img.get_pixel(x, y).a
			sum += Vector2(x, y) * a
			weight += a
	if weight <= 0.0:
		return false
	var middle := Vector2(img.get_width() / 2.0, img.get_height() * 0.56)
	return (sum / weight).distance_to(middle) <= img.get_width() * OFF_MIDDLE


## The width in yards of what a render shows, for the marker's size on the map.
static func drawn_yards(img: Image, radius: float) -> float:
	var used := img.get_used_rect()
	var across := float(used.size.x) / img.get_width() * radius * SHOT_SPAN
	return clampf(across * MARKER_SCALE, MARKER_LEAST, MARKER_MOST)


## Turns a render into a gold marker MARKER_PIXELS wide: bits too small to
## read dropped, a scattered place packed, the light banded into four golds
## with ink where it steps, and an ink edge round it all.
static func gild(raw: Image) -> Image:
	var used := raw.get_used_rect()
	if used.size.x < 4:
		return null
	var img := raw.get_region(used)
	var w := MARKER_PIXELS * UP
	var h := maxi(int(round(float(w) * img.get_height() / img.get_width())), 4)
	while img.get_width() >= w * 2:
		img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_BILINEAR)
	img.resize(w, h, Image.INTERPOLATE_BILINEAR)
	_drop_specks(img)
	var pieces := _pieces(img)
	if pieces.size() > 2 and _fill_of(img) < SCATTERED:
		img = _pack(img, pieces, PACK)
		w = img.get_width()
		h = img.get_height()
	# Light, softened (alpha weighted), stretched over what's drawn.
	var lum := PackedFloat32Array()
	lum.resize(w * h)
	var seen: Array[float] = []
	for y in h:
		for x in w:
			var sum := 0.0
			var weight := 0.0
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					var p := img.get_pixel(clampi(x + dx, 0, w - 1), clampi(y + dy, 0, h - 1))
					sum += p.get_luminance() * p.a
					weight += p.a
			lum[y * w + x] = sum / weight if weight > 0 else 0.0
			if img.get_pixel(x, y).a > 0.5:
				seen.append(lum[y * w + x])
	seen.sort()
	var lo: float = seen[int(seen.size() * 0.03)] if seen.size() > 10 else 0.0
	var hi: float = seen[int(seen.size() * 0.98)] if seen.size() > 10 else 1.0
	var band := PackedInt32Array()
	band.resize(w * h)
	var tone := PackedFloat32Array()
	tone.resize(w * h)
	for k in w * h:
		var t := clampf((lum[k] - lo) / maxf(hi - lo, 0.05), 0, 1)
		tone[k] = t
		var b := 0
		for edge: float in BANDS:
			if t >= edge:
				b += 1
		band[k] = b
	var pad := UP * 2
	var out := Image.create(w + pad * 2, h + pad * 2, false, Image.FORMAT_RGBA8)
	# Ink first: what's drawn grown by about a pixel of the final size.
	var grow := int(UP * 1.1)
	for y in out.get_height():
		for x in out.get_width():
			var a := 0.0
			for dy in range(-grow, grow + 1, 2):
				for dx in range(-grow, grow + 1, 2):
					if dx * dx + dy * dy > grow * grow:
						continue
					var sx := x - pad + dx
					var sy := y - pad + dy
					if sx >= 0 and sy >= 0 and sx < w and sy < h:
						a = maxf(a, img.get_pixel(sx, sy).a)
			if a > 0:
				out.set_pixel(x, y, Color(INK, smoothstep(0.1, 0.6, a)))
	for y in h:
		for x in w:
			var p := img.get_pixel(x, y)
			if p.a <= 0:
				continue
			var k := y * w + x
			var col: Color = TONES[band[k]]
			# Lines inside where the tone steps by two bands, or the light jumps.
			var line := false
			for n: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var xx: int = x + n.x
				var yy: int = y + n.y
				if xx < w and yy < h and img.get_pixel(xx, yy).a > 0.5:
					var m := yy * w + xx
					if absi(band[m] - band[k]) >= 2 or absf(tone[m] - tone[k]) > 0.3:
						line = true
			if line:
				col = col.lerp(INK, 0.75)
			var under := out.get_pixel(x + pad, y + pad)
			out.set_pixel(x + pad, y + pad, under.lerp(Color(col, 1.0), smoothstep(0.2, 0.7, p.a)))
	out.resize(out.get_width() / 2, out.get_height() / 2, Image.INTERPOLATE_BILINEAR)
	out.resize(out.get_width() / 2, out.get_height() / 2, Image.INTERPOLATE_BILINEAR)
	return out


## Drops bits too small to read at the marker's size (crates, posts, scraps).
static func _drop_specks(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var label := PackedInt32Array()
	label.resize(w * h)
	label.fill(-1)
	var sizes: Array[int] = []
	var cells: Array = []
	for start in w * h:
		if label[start] >= 0 or img.get_pixel(start % w, start / w).a < 0.35:
			continue
		var id := sizes.size()
		var stack: Array[int] = [start]
		label[start] = id
		var members := PackedInt32Array()
		while not stack.is_empty():
			var k: int = stack.pop_back()
			members.append(k)
			var x := k % w
			var y := k / w
			for n: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var xx: int = x + n.x
				var yy: int = y + n.y
				if xx >= 0 and yy >= 0 and xx < w and yy < h:
					var m := yy * w + xx
					if label[m] < 0 and img.get_pixel(xx, yy).a >= 0.35:
						label[m] = id
						stack.append(m)
		sizes.append(members.size())
		cells.append(members)
	if sizes.is_empty():
		return
	var biggest: int = sizes.max()
	var least := maxi(UP * UP * 10, int(biggest * 0.03))
	for i in sizes.size():
		if sizes[i] < least:
			for k: int in cells[i]:
				img.set_pixel(k % w, k / w, Color(0, 0, 0, 0))
	# Faint pixels left unlabelled round the dropped bits go too.
	for k in w * h:
		var p := img.get_pixel(k % w, k / w)
		if p.a > 0 and label[k] < 0:
			var keep := false
			for n: int in [1, -1, w, -w]:
				var m: int = k + n
				if m >= 0 and m < w * h and label[m] >= 0 and sizes[label[m]] >= least:
					keep = true
			if not keep:
				img.set_pixel(k % w, k / w, Color(0, 0, 0, 0))


## The separate pieces of a picture (pixels within two of each other).
static func _pieces(img: Image) -> Array:
	var w := img.get_width()
	var h := img.get_height()
	var label := PackedInt32Array()
	label.resize(w * h)
	label.fill(-1)
	var pieces: Array = []
	for start in w * h:
		if label[start] >= 0 or img.get_pixel(start % w, start / w).a <= 0.02:
			continue
		var id := pieces.size()
		var stack: Array[int] = [start]
		label[start] = id
		var members := PackedInt32Array()
		while not stack.is_empty():
			var k: int = stack.pop_back()
			members.append(k)
			var x := k % w
			var y := k / w
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					var xx: int = x + dx
					var yy: int = y + dy
					if xx >= 0 and yy >= 0 and xx < w and yy < h:
						var m := yy * w + xx
						if label[m] < 0 and img.get_pixel(xx, yy).a > 0.02:
							label[m] = id
							stack.append(m)
		pieces.append(members)
	return pieces


## How much of the box round what's drawn is drawn.
static func _fill_of(img: Image) -> float:
	var used := img.get_used_rect()
	if used.size.x <= 0:
		return 1.0
	var seen := 0
	for y in range(used.position.y, used.end.y, 2):
		for x in range(used.position.x, used.end.x, 2):
			if img.get_pixel(x, y).a > 0.3:
				seen += 1
	return seen * 4.0 / float(used.size.x * used.size.y)


## Draws each separate piece nearer the middle (pack of the way out), the
## farthest back first so nearer ones overlap them, and crops to what's left.
static func _pack(img: Image, pieces: Array, pack: float) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	var middle := Vector2.ZERO
	var total := 0.0
	var info: Array = []
	for members: PackedInt32Array in pieces:
		var c := Vector2.ZERO
		var bottom := 0
		for k in members:
			c += Vector2(k % w, k / w)
			bottom = maxi(bottom, k / w)
		c /= members.size()
		info.append([members, c, bottom])
		middle += c * members.size()
		total += members.size()
	middle /= total
	info.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2])
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for piece: Array in info:
		var shift := Vector2i(((middle - (piece[1] as Vector2)) * (1.0 - pack)).round())
		for k: int in piece[0]:
			var x: int = k % w + shift.x
			var y: int = k / w + shift.y
			if x >= 0 and y >= 0 and x < w and y < h:
				out.set_pixel(x, y, out.get_pixel(x, y).blend(img.get_pixel(k % w, k / w)))
	var used := out.get_used_rect()
	return out.get_region(used) if used.size.x > 0 else out


## A cave's marker: a gold mound with its dark mouth (and a mine's timbers),
## drawn smooth at four times and halved twice.
static func cave(host: Node, mine: bool) -> Image:
	var w := float(MARKER_PIXELS)
	var vp := SubViewport.new()
	vp.size = Vector2i(Vector2(w + 16, w * 0.62 + 16) * UP)
	vp.transparent_bg = true
	vp.msaa_2d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	host.add_child(vp)
	var art := CaveArt.new()
	art.size = Vector2(vp.size)
	art.mine = mine
	vp.add_child(art)
	for i in 4:
		await host.get_tree().process_frame
	var img := vp.get_texture().get_image()
	vp.queue_free()
	img.convert(Image.FORMAT_RGBA8)
	img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_BILINEAR)
	img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_BILINEAR)
	return img.get_region(img.get_used_rect().grow(2).intersection(Rect2i(Vector2i.ZERO, img.get_size())))


class CaveArt extends Control:
	var mine := false

	func _draw() -> void:
		var rock := Color8(226, 180, 90)
		var rock_shade := Color8(170, 120, 44)
		var dark := Color8(84, 50, 14)
		var wood := Color8(180, 128, 46)
		var ink := Color8(84, 50, 14)
		var w := size.x - 16.0 * 4
		var h := w * 0.5
		var base := Vector2(size.x / 2.0, size.y - 8.0 * 4)
		var hill := PackedVector2Array()
		for i in 17:
			var a := PI * i / 16.0
			var rr := 1.0 + 0.1 * sin(i * 3.1) + 0.06 * cos(i * 5.3)
			hill.append(base + Vector2(cos(a) * w / 2 * rr, -sin(a) * h * rr))
		hill.reverse()
		draw_colored_polygon(hill, rock)
		var shade := PackedVector2Array([base + Vector2(w * 0.05, 0)])
		for i in 7:
			var a := PI * i / 16.0
			shade.append(base + Vector2(cos(a) * w / 2, -sin(a) * h))
		shade.reverse()
		draw_colored_polygon(shade, rock_shade)
		var line := 0.9 * 4
		draw_polyline(PackedVector2Array([base + Vector2(-w * 0.32, -h * 0.5), base + Vector2(-w * 0.22, -h * 0.62), base + Vector2(-w * 0.26, -h * 0.8)]), Color(ink, 0.6), line * 0.6, true)
		draw_polyline(PackedVector2Array([base + Vector2(w * 0.3, -h * 0.3), base + Vector2(w * 0.36, -h * 0.5)]), Color(ink, 0.6), line * 0.6, true)
		draw_polyline(hill + PackedVector2Array([hill[0]]), ink, line, true)
		var mouth := PackedVector2Array()
		for i in 11:
			var a := PI * i / 10.0
			mouth.append(base + Vector2(cos(a) * w * 0.17, -sin(a) * h * 0.55))
		draw_colored_polygon(mouth, dark)
		if mine:
			draw_line(base + Vector2(-w * 0.19, 0), base + Vector2(-w * 0.19, -h * 0.55), wood, line * 1.5, true)
			draw_line(base + Vector2(w * 0.19, 0), base + Vector2(w * 0.19, -h * 0.55), wood, line * 1.5, true)
			draw_line(base + Vector2(-w * 0.24, -h * 0.55), base + Vector2(w * 0.24, -h * 0.55), wood, line * 1.8, true)
