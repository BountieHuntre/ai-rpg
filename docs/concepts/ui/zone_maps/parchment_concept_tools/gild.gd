extends SceneTree
## Turns the place renders into smooth gold markers (flat tones, ink edges), draws
## the caves' marker, and puts them all on Harrowfield's parchment base.

var dir := OS.get_environment("OUT")
const ART := preload("art.gd")

## Node, marker width (map pixels at 1.5x), place name on the map (or "" for the vale).
var MARKERS := [
	["Priory", 60, ""], ["Wexford", 50, "Wexford"], ["CoombeFarm", 32, "the Coombe farm"],
	["ThornwickTower", 22, "Thornwick Tower"], ["MirefinVillage", 50, "the mirefin village"],
	["PellowVineyard", 36, "the Pellow vineyard"], ["BrigandFarmstead", 30, "the brigand farmstead"],
	["AshwoodLumberCamp", 56, "the Ashwood lumber camp"], ["GrunmawCamp", 52, "Grunmaw's camp"],
	["WestGarrison", 20, "the west garrison"], ["WatchPosts", 20, "the south watch"],
	["ReedfordLanding", 28, "the Reedford landing"], ["cave", 30, "the Old Delve"], ["cave", 30, "Copperhollow"],
]

const INK := Color(0.33, 0.2, 0.055)
const TONES := [Color(0.45, 0.28, 0.08), Color(0.7, 0.49, 0.16), Color(0.88, 0.69, 0.29), Color(0.99, 0.9, 0.6)]
const BANDS := [0.2, 0.48, 0.78]
const UP := 4


func _initialize() -> void:
	await process_frame
	var font: Font = load("res://assets/fonts/cinzel/Cinzel-VariableFont_wght.ttf")
	var made := {}
	for m in MARKERS:
		if made.has(m[0]):
			continue
		var img: Image
		if m[0] == "cave":
			img = await _cave(int(m[1]))
		else:
			img = gild(Image.load_from_file(dir + "/mk/raw_%s.png" % m[0]), int(m[1]), PACK.get(m[0], 1.0))
		img.save_png(dir + "/mk/gold_%s.png" % m[0])
		made[m[0]] = img
	# Close-up sheet, 3x.
	var sheet := Image.create(1500, 620, false, Image.FORMAT_RGBA8)
	sheet.fill(Color8(206, 172, 110))
	var x := 20
	var y := 20
	var row_h := 0
	for key in made:
		var big: Image = made[key].duplicate()
		big.resize(big.get_width() * 3, big.get_height() * 3, Image.INTERPOLATE_BILINEAR)
		if x + big.get_width() > sheet.get_width() - 20:
			x = 20
			y += row_h + 20
			row_h = 0
		sheet.blend_rect(big, Rect2i(Vector2i.ZERO, big.get_size()), Vector2i(x, y))
		x += big.get_width() + 24
		row_h = maxi(row_h, big.get_height())
	sheet.save_png(dir + "/mk/gold_closeup.png")
	# On the map.
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/bare_harrowfield.json"))
	var map := Image.load_from_file(dir + "/bare_harrowfield.png")
	map.resize(int(map.get_width() * 1.5), int(map.get_height() * 1.5), Image.INTERPOLATE_BILINEAR)
	map.convert(Image.FORMAT_RGBA8)
	var labels: Array = []
	for m in MARKERS:
		var img: Image = made[m[0]]
		var world := Vector2(0, -6)
		var title := "Ashford Vale"
		for p in info.places:
			if p[0] == m[2]:
				world = Vector2(p[1], p[2])
				title = str(p[0]).trim_prefix("the ")
		var at := (world - Vector2(info.origin[0], info.origin[1])) / float(info.yards) * 1.5
		map.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(at) - Vector2i(img.get_width() / 2, img.get_height() * 3 / 4))
		labels.append([title, at + Vector2(0, img.get_height() / 4.0 + 9)])
	# The neighbouring zones' names, in ink over their land.
	var near: Dictionary = info.get("neighbours", {})
	for name in near:
		var at := (Vector2(near[name][0], near[name][1]) - Vector2(info.origin[0], info.origin[1])) / float(info.yards) * 1.5
		labels.append([name, at, true])
	var vp := SubViewport.new()
	vp.size = map.get_size()
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var l := Labels.new()
	l.map = ImageTexture.create_from_image(map)
	l.font = font
	l.labels = labels
	l.size = Vector2(vp.size)
	vp.add_child(l)
	for i in 4:
		await process_frame
	vp.get_texture().get_image().save_png(dir + "/mk/map_gold.png")
	quit()


class Labels extends Control:
	var map: Texture2D
	var font: Font
	var labels: Array

	func _draw() -> void:
		draw_texture(map, Vector2.ZERO)
		for l in labels:
			var text: String = l[0].to_upper()
			if l.size() > 2:
				var big := 20
				var wn := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
				var at: Vector2 = l[1] + Vector2(-wn / 2.0, 6)
				at.x = clampf(at.x, 30.0, size.x - wn - 30.0)
				draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, 5, Color(0.93, 0.85, 0.66, 0.85))
				draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, Color(0.30, 0.17, 0.07))
				continue
			var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			var spot: Vector2 = l[1] + Vector2(-w / 2.0, 4)
			draw_string_outline(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0.22, 0.12, 0.04))
			draw_string(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.86, 0.45))


## How far each scattered place's pieces are drawn from its middle (1 as they stand).
const PACK := {"GrunmawCamp": 0.55, "AshwoodLumberCamp": 0.55, "MirefinVillage": 0.6}

func gild(raw: Image, width: int, pack := 1.0) -> Image:
	raw.convert(Image.FORMAT_RGBA8)
	var img := raw.get_region(raw.get_used_rect())
	var w := width * UP
	var h := int(round(float(w) * img.get_height() / img.get_width()))
	while img.get_width() >= w * 2:
		img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_BILINEAR)
	img.resize(w, h, Image.INTERPOLATE_BILINEAR)
	_drop_specks(img)
	if pack < 1.0:
		img = _pack(img, pack)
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
					var xx := clampi(x + dx, 0, w - 1)
					var yy := clampi(y + dy, 0, h - 1)
					var p := img.get_pixel(xx, yy)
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
		for edge in BANDS:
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
			for n in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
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
func _drop_specks(img: Image) -> void:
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
		var stack := [start]
		label[start] = id
		var members := PackedInt32Array()
		while not stack.is_empty():
			var k: int = stack.pop_back()
			members.append(k)
			var x := k % w
			var y := k / w
			for n in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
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
			for k in cells[i]:
				img.set_pixel(k % w, k / w, Color(0, 0, 0, 0))
	# Faint pixels left unlabelled round the dropped bits go too.
	for k in w * h:
		var p := img.get_pixel(k % w, k / w)
		if p.a > 0 and label[k] < 0:
			var keep := false
			for n in [1, -1, w, -w]:
				var m: int = k + n
				if m >= 0 and m < w * h and label[m] >= 0 and sizes[label[m]] >= least:
					keep = true
			if not keep:
				img.set_pixel(k % w, k / w, Color(0, 0, 0, 0))


## The mine in its rocks, drawn (the caves' renders are only rock), gilded.
func _cave(width: int) -> Image:
	var pen = ART.Pen.new()
	pen.s = ART.STYLES["B"]
	var vp := SubViewport.new()
	var size := Vector2(width + 20, width * 0.75 + 20)
	vp.size = Vector2i(size * 4)
	vp.transparent_bg = true
	vp.msaa_2d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var art = ART.Art.new()
	art.zoom = 1.0
	art.size = Vector2(vp.size)
	art.paint = func(ci: CanvasItem):
		pen.ci = ci
		pen.o = Vector2(size.x / 2, size.y - 8) - Vector2(40, 40)
		pen.cave(0, 0, width * 0.9, width * 0.5, true)
	vp.add_child(art)
	for i in 4:
		await process_frame
	var img := vp.get_texture().get_image()
	vp.queue_free()
	img.convert(Image.FORMAT_RGBA8)
	img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_BILINEAR)
	img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_BILINEAR)
	return img.get_region(img.get_used_rect().grow(2).intersection(Rect2i(Vector2i.ZERO, img.get_size())))


## Draws each separate piece nearer the middle (pack of the way out), the
## farthest first so nearer ones overlap them, and crops to what's left.
func _pack(img: Image, pack: float) -> Image:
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
		var stack := [start]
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
	info.sort_custom(func(a, b): return a[2] < b[2])
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for piece in info:
		var shift := Vector2i(((middle - piece[1]) * (1.0 - pack)).round())
		for k in piece[0]:
			var x: int = k % w + shift.x
			var y: int = k / w + shift.y
			if x >= 0 and y >= 0 and x < w and y < h:
				var p := img.get_pixel(k % w, k / w)
				var under := out.get_pixel(x, y)
				out.set_pixel(x, y, under.blend(p))
	var used := out.get_used_rect()
	return out.get_region(used) if used.size.x > 0 else out
