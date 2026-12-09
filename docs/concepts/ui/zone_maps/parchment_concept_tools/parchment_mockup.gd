extends SceneTree
## Concept: Harrowfield and Ashford Vale on parchment, with Aldgate drawn as a city and
## the vale as a gold icon; labels, ribbon and corners drawn by the game.

var dir := OS.get_environment("OUT")
const SCALE := 1.5

class MapView extends Control:
	var font: Font
	var base: Texture2D
	var info: Dictionary
	var city: Texture2D
	var city_glow: Texture2D
	var city_at := Vector2.ZERO
	var icon: Texture2D
	var icon_glow: Texture2D
	var icon_world := Vector2.ZERO
	var title := ""
	var hover := ""
	var labels: Array = []
	var neighbours: Array = []   # [text, Vector2 in map pixels, rotation]
	var s := 1.5

	func _px(world: Vector2) -> Vector2:
		var o: Array = info.origin
		return (world - Vector2(o[0], o[1])) / float(info.yards) * s

	func _text(at: Vector2, text: String, px: int, color: Color, edge: Color, outline: int, spacing := 0) -> void:
		var shown := text
		if spacing > 0:
			shown = " ".join(text.split(""))
		var w := font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var spot := at + Vector2(-w / 2.0, px / 3.0)
		if outline > 0:
			draw_string_outline(font, spot, shown, HORIZONTAL_ALIGNMENT_LEFT, -1, px, outline, edge)
		draw_string(font, spot, shown, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

	func _glowing(tex: Texture2D, glow: Texture2D, rect: Rect2, lit: bool) -> void:
		if lit:
			for r in [4.0, 3.0, 2.0]:
				for a in 16:
					var d: Vector2 = Vector2.from_angle(a * TAU / 16) * r
					draw_texture_rect(glow, Rect2(rect.position + d, rect.size), false, Color(1.0, 0.85, 0.3, 0.22))
		draw_texture_rect(tex, rect, false, Color(1.12, 1.08, 1.0) if lit else Color.WHITE)

	func _ribbon(mid: Vector2, text: String, px: int) -> void:
		var shown := " ".join(text.to_upper().split(""))
		var w := font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 40
		var h := px * 1.9
		var r := Rect2(mid - Vector2(w / 2, h / 2), Vector2(w, h))
		var tail := Color(0.62, 0.44, 0.22)
		var dark := Color(0.3, 0.18, 0.08)
		for side in [-1, 1]:
			var x0: float = r.position.x if side < 0 else r.end.x
			var pts := PackedVector2Array([Vector2(x0, r.position.y + 6), Vector2(x0 + side * 34, r.position.y + 6), Vector2(x0 + side * 22, r.get_center().y + 8), Vector2(x0 + side * 34, r.end.y + 8), Vector2(x0, r.end.y + 8)])
			draw_colored_polygon(pts, tail)
			draw_polyline(pts + PackedVector2Array([pts[0]]), dark, 2.0)
		draw_rect(r, Color(0.86, 0.72, 0.46))
		draw_rect(r.grow(-3), Color(0.92, 0.8, 0.56))
		draw_rect(r, dark, false, 2.0)
		draw_rect(r.grow(-4), Color(0.55, 0.38, 0.18), false, 1.0)
		var tw := font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string(font, Vector2(mid.x - tw / 2, mid.y + px * 0.36), shown, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0.36, 0.2, 0.08))

	func _corner(at: Vector2, flip: Vector2) -> void:
		var gold := Color(0.86, 0.66, 0.26)
		var deep := Color(0.42, 0.26, 0.08)
		var light := Color(1.0, 0.88, 0.5)
		var arm := 70.0
		for pass_ in 2:
			var c: Color = deep if pass_ == 0 else gold
			var wdt: float = 9.0 if pass_ == 0 else 5.0
			draw_polyline(PackedVector2Array([at + Vector2(arm, 6) * flip, at + Vector2(6, 6) * flip, at + Vector2(6, arm) * flip]), c, wdt)
			draw_polyline(PackedVector2Array([at + Vector2(arm * 0.62, 18) * flip, at + Vector2(18, 18) * flip, at + Vector2(18, arm * 0.62) * flip]), c, wdt * 0.6)
		# A scroll at each arm's end and a gem in the corner.
		for e in [Vector2(arm, 6), Vector2(6, arm)]:
			draw_circle(at + e * flip, 6, deep)
			draw_circle(at + e * flip, 4, gold)
		draw_circle(at + Vector2(14, 14) * flip, 10, deep)
		draw_circle(at + Vector2(14, 14) * flip, 7.5, Color(0.55, 0.12, 0.1))
		draw_circle(at + Vector2(12, 12) * flip, 2.5, light)

	func _draw() -> void:
		draw_texture_rect(base, Rect2(Vector2.ZERO, base.get_size() * s), false)
		if city:
			var rect := Rect2(city_at * s, city.get_size() * s)
			_glowing(city, city_glow, rect, hover == "city")
			_ribbon(Vector2(rect.get_center().x, rect.position.y + rect.size.y * 0.24), "Aldgate", 16)
		if icon:
			var mid := _px(icon_world)
			var sz := icon.get_size() * s
			_glowing(icon, icon_glow, Rect2(mid - Vector2(sz.x / 2, sz.y * 0.8), sz), hover == "vale")
			_text(mid + Vector2(0, sz.y * 0.4 + 10), "ASHFORD VALE", 13, Color(1.0, 0.86, 0.45), Color(0.22, 0.12, 0.04), 4)
		for l in labels:
			_text(_px(l[1]), l[0].to_upper(), 13, Color(1.0, 0.86, 0.45), Color(0.22, 0.12, 0.04), 4)
		for nb in neighbours:
			draw_set_transform(nb[1] * s, nb[2])
			_text(Vector2.ZERO, nb[0].to_upper(), 26, Color(0.33, 0.2, 0.09, 0.9), Color(0.85, 0.7, 0.45, 0.35), 3, 1)
			draw_set_transform(Vector2.ZERO)
		_ribbon(Vector2(size.x - 210, 46), title, 20)
		_corner(Vector2(0, 0), Vector2(1, 1))
		_corner(Vector2(size.x, 0), Vector2(-1, 1))
		_corner(Vector2(0, size.y), Vector2(1, -1))
		_corner(Vector2(size.x, size.y), Vector2(-1, -1))
		if hover != "":
			var name: String = "Aldgate" if hover == "city" else "Ashford Vale (1-6)"
			draw_rect(Rect2(0, 0, size.x, 28), Color(0, 0, 0, 0.55))
			_text(Vector2(size.x / 2, 13), name, 16, Color("ffd100"), Color(0, 0, 0), 3)
			draw_set_transform(Vector2.ZERO)

func _tex(path: String) -> Texture2D:
	return ImageTexture.create_from_image(Image.load_from_file(path))

func _glow_of(path: String) -> Texture2D:
	var img := Image.load_from_file(path)
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				img.set_pixel(x, y, Color.WHITE)
	return ImageTexture.create_from_image(img)

func _info(key: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(dir + "/parch_%s.json" % key))

func _render(view: MapView, file: String) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(view.size)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.transparent_bg = false
	root.add_child(vp)
	vp.add_child(view)
	for i in 6:
		await process_frame
	vp.get_texture().get_image().save_png(dir + "/" + file)
	vp.queue_free()

func _initialize() -> void:
	var font: Font = load("res://assets/fonts/cinzel/Cinzel-VariableFont_wght.ttf")
	var hf := _info("harrowfield")
	var hf_places := ["Wexford", "the Coombe farm", "Thornwick Tower", "the mirefin village", "the Pellow vineyard", "the Old Delve",
		"Copperhollow", "the brigand farmstead", "the Ashwood lumber camp", "Grunmaw's camp", "the west garrison",
		"the south watch", "the Reedford landing"]
	for hover in ["", "city", "vale"]:
		var v := MapView.new()
		v.font = font
		v.s = SCALE
		v.base = _tex(dir + "/parch_harrowfield.png")
		v.info = hf
		v.size = v.base.get_size() * SCALE
		v.city = _tex(dir + "/parch_aldgate.png")
		v.city_glow = _glow_of(dir + "/parch_aldgate.png")
		v.city_at = Vector2(0, 170)
		v.icon = _tex(dir + "/parch_vale_icon.png")
		v.icon_glow = _glow_of(dir + "/parch_vale_icon.png")
		v.icon_world = Vector2(0, -6)
		v.title = "Harrowfield"
		v.hover = hover
		for p in hf.places:
			if p[0] in hf_places:
				var spot: Vector2 = Vector2(p[1], p[2] + 21)
				v.labels.append([p[0].trim_prefix("the "), spot])
		v.neighbours = [["The Dunmarch", Vector2(200, 640), 0.0], ["Gloamwood", Vector2(610, 690), 0.0], ["Redcrag Hills", Vector2(840, 420), -PI / 2]]
		await _render(v, "parch_harrowfield_view%s.png" % ("" if hover == "" else "_" + hover))
	var av := _info("ashford_vale")
	var vv := MapView.new()
	vv.font = font
	vv.s = 2.0
	vv.base = _tex(dir + "/parch_ashford_vale.png")
	vv.info = av
	vv.size = vv.base.get_size() * 2.0
	vv.title = "Ashford Vale"
	for p in av.places:
		if p[0] in ["the priory", "the mine", "the brigand camp", "the bridge", "the Westbrook Terraces", "Brigand's Lookout", "the north woods"]:
			vv.labels.append([p[0].trim_prefix("the "), Vector2(p[1], p[2] + 14)])
	vv.neighbours = [["Harrowfield", Vector2(220, 296), 0.0]]
	await _render(vv, "parch_ashford_vale_view.png")
	quit()
