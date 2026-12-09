extends SceneTree
## Concepts: map markers and Aldgate in four styles, drawn smooth (4x and shrunk),
## then placed on Harrowfield's parchment base.

const SS := 4
var dir := OS.get_environment("OUT")

const STYLES := {
	"A": {"name": "Ink and wash", "ink": Color8(70, 44, 22), "line": 0.9, "hatch": true,
		"wall": Color8(238, 218, 172), "shade": Color8(200, 166, 116), "roof": Color8(206, 166, 108), "roof_shade": Color8(162, 120, 70),
		"alt_roof": Color8(188, 150, 98), "alt_shade": Color8(146, 106, 62), "window": Color8(92, 62, 34), "ground": Color8(230, 208, 160),
		"water": Color8(164, 172, 156), "wood": Color8(150, 108, 62), "leaf": Color8(150, 150, 90), "leaf_shade": Color8(112, 112, 62),
		"rock": Color8(196, 170, 124), "rock_shade": Color8(150, 120, 80), "dark": Color8(60, 40, 22)},
	"B": {"name": "Gilded", "ink": Color8(84, 50, 14), "line": 0.9, "hatch": true,
		"wall": Color8(250, 222, 132), "shade": Color8(206, 156, 60), "roof": Color8(232, 182, 74), "roof_shade": Color8(166, 112, 34),
		"alt_roof": Color8(232, 182, 74), "alt_shade": Color8(166, 112, 34), "window": Color8(110, 70, 20), "ground": Color8(244, 214, 136),
		"water": Color8(214, 184, 110), "wood": Color8(180, 128, 46), "leaf": Color8(220, 176, 80), "leaf_shade": Color8(170, 122, 40),
		"rock": Color8(226, 180, 90), "rock_shade": Color8(170, 120, 44), "dark": Color8(84, 50, 14), "halo": true},
	"C": {"name": "Coloured", "ink": Color8(54, 36, 22), "line": 0.8, "hatch": false,
		"wall": Color8(240, 230, 204), "shade": Color8(190, 172, 140), "roof": Color8(184, 86, 54), "roof_shade": Color8(136, 58, 36),
		"alt_roof": Color8(86, 104, 140), "alt_shade": Color8(60, 74, 104), "window": Color8(60, 50, 44), "ground": Color8(198, 190, 132),
		"water": Color8(110, 150, 160), "wood": Color8(132, 92, 54), "leaf": Color8(104, 136, 58), "leaf_shade": Color8(70, 98, 40),
		"rock": Color8(170, 160, 140), "rock_shade": Color8(122, 112, 96), "dark": Color8(40, 30, 24)},
}

class Pen:
	var ci: CanvasItem
	var o := Vector2.ZERO
	var kx := 0.38
	var ky := 0.42
	var zs := 1.0
	var s: Dictionary

	func p(x: float, y: float, z := 0.0) -> Vector2:
		return o + Vector2(x + y * kx, -y * ky - z * zs)

	func face(pts: PackedVector2Array, fill: Color, hatch := false) -> void:
		ci.draw_colored_polygon(pts, fill)
		if hatch and s.hatch and pts.size() == 4:
			var n := int(pts[0].distance_to(pts[1]) / 1.7)
			for i in range(1, n):
				var t := float(i) / n
				ci.draw_line(pts[0].lerp(pts[1], t), pts[3].lerp(pts[2], t), Color(s.ink, 0.35), 0.45, true)
		outline(pts)

	func outline(pts: PackedVector2Array) -> void:
		var loop := pts.duplicate()
		loop.append(pts[0])
		ci.draw_polyline(loop, s.ink, s.line, true)

	func quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> PackedVector2Array:
		return PackedVector2Array([a, b, c, d])

	func house(x: float, y: float, w: float, d: float, h: float, rh: float, alt := false, windows := true) -> void:
		var roof: Color = s.alt_roof if alt else s.roof
		var roof_shade: Color = s.alt_shade if alt else s.roof_shade
		face(quad(p(x + w, y, 0), p(x + w, y + d, 0), p(x + w, y + d, h), p(x + w, y, h)), s.shade, true)
		face(PackedVector2Array([p(x + w, y, h), p(x + w, y + d, h), p(x + w, y + d / 2, h + rh)]), s.shade)
		face(quad(p(x, y, 0), p(x + w, y, 0), p(x + w, y, h), p(x, y, h)), s.wall)
		var ov := 0.6
		face(quad(p(x - ov, y - ov, h - 0.4), p(x + w + ov, y - ov, h - 0.4), p(x + w + ov, y + d / 2, h + rh), p(x - ov, y + d / 2, h + rh)), roof)
		ci.draw_polyline(PackedVector2Array([p(x + w + ov, y + d / 2, h + rh), p(x + w + ov, y + d + ov, h - 0.4)]), roof_shade, 1.2, true)
		if s.hatch:
			var n := int(w / 1.6)
			for i in range(1, n):
				var t := float(i) / n
				ci.draw_line(p(x - ov + (w + 2 * ov) * t, y - ov, h - 0.4), p(x - ov + (w + 2 * ov) * t, y + d / 2, h + rh), Color(s.ink, 0.22), 0.4, true)
		if windows:
			var step := 3.2
			var count := int((w - 1.5) / step)
			for i in count:
				var wx := x + 1.4 + i * step + (w - 1.5 - count * step) / 2.0
				if h > 4.5:
					ci.draw_colored_polygon(quad(p(wx, y, h * 0.5), p(wx + 1.1, y, h * 0.5), p(wx + 1.1, y, h * 0.5 + 1.6), p(wx, y, h * 0.5 + 1.6)), s.window)

	func door(x: float, y: float, w: float, h: float) -> void:
		var pts := PackedVector2Array([p(x, y, 0), p(x + w, y, 0), p(x + w, y, h * 0.7)])
		for i in 7:
			var a := PI * i / 6.0
			pts.append(p(x + w / 2 + cos(a) * w / 2, y, h * 0.7 + sin(a) * w / 2))
		pts.append(p(x, y, h * 0.7))
		ci.draw_colored_polygon(pts, s.dark)

	func _arc(c: Vector2, rx: float, ry: float, a0: float, a1: float, n := 12) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in n + 1:
			var a := lerpf(a0, a1, float(i) / n)
			pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
		return pts

	## A round tower: a cone roof (ch > 0), else battlements.
	func tower(x: float, y: float, r: float, h: float, ch: float, alt := true) -> void:
		var c0 := p(x, y, 0)
		var c1 := p(x, y, h)
		var ry := r * ky
		var body := _arc(c0, r, ry, 0, PI) + _arc(c1, r, ry, PI, TAU)
		ci.draw_colored_polygon(body, s.wall)
		var shade := _arc(c0, r, ry, 0, 1.1, 6) + _arc(c1, r, ry, 1.1, 0, 6)
		ci.draw_colored_polygon(shade, s.shade)
		if s.hatch:
			for i in 6:
				var a := 0.15 + i * 0.17
				ci.draw_line(c0 + Vector2(cos(a) * r, sin(a) * ry), c1 + Vector2(cos(a) * r, sin(a) * ry), Color(s.ink, 0.3), 0.4, true)
		outline(body)
		# Window slits.
		for wz in range(int(h * 0.35), int(h) - 2, 7):
			ci.draw_line(p(x - r * 0.25, y, wz) + Vector2(0, ry), p(x - r * 0.25, y, wz + 2) + Vector2(0, ry), s.window, 0.9, true)
		var roof: Color = s.alt_roof if alt else s.roof
		var roof_shade: Color = s.alt_shade if alt else s.roof_shade
		if ch > 0:
			var rr := r * 1.18
			var apex := c1 - Vector2(0, ch * zs)
			var cone := PackedVector2Array([apex]) + _arc(c1, rr, rr * ky, PI, 0)
			ci.draw_colored_polygon(cone, roof)
			ci.draw_colored_polygon(PackedVector2Array([apex]) + _arc(c1, rr, rr * ky, 1.25, 0, 6), roof_shade)
			outline(cone)
		else:
			ci.draw_colored_polygon(_arc(c1, r, ry, 0, TAU, 16), s.roof_shade)
			outline(_arc(c1, r, ry, 0, TAU, 16))
			for i in 5:
				var a := PI * (0.1 + i * 0.2)
				var b := c1 + Vector2(cos(a) * r, sin(a) * ry)
				face(quad(b - Vector2(r * 0.14, 0), b + Vector2(r * 0.14, 0), b + Vector2(r * 0.14, -1.8), b - Vector2(r * 0.14, -1.8) + Vector2(0, -1.8) * 0 + Vector2(0, -1.8)), s.wall)

	## A square tower or keep block with battlements.
	func block(x: float, y: float, w: float, d: float, h: float) -> void:
		face(quad(p(x + w, y, 0), p(x + w, y + d, 0), p(x + w, y + d, h), p(x + w, y, h)), s.shade, true)
		face(quad(p(x, y, 0), p(x + w, y, 0), p(x + w, y, h), p(x, y, h)), s.wall)
		face(quad(p(x, y, h), p(x + w, y, h), p(x + w, y + d, h), p(x, y + d, h)), s.roof_shade)
		var n := maxi(2, int(w / 2.4))
		for i in n:
			var mx := x + (i + 0.25) * w / n
			face(quad(p(mx, y, h), p(mx + w / n * 0.5, y, h), p(mx + w / n * 0.5, y, h + 1.6), p(mx, y, h + 1.6)), s.wall)
		for wz in range(4, int(h) - 2, 6):
			for i in range(1, int(w / 4)):
				var wx := x + i * 4.0
				ci.draw_colored_polygon(quad(p(wx, y, wz), p(wx + 0.9, y, wz), p(wx + 0.9, y, wz + 1.8), p(wx, y, wz + 1.8)), s.window)

	## A stretch of wall from a to b (ground points), t thick, with merlons.
	func wall(a: Vector2, b: Vector2, h: float, t := 2.5) -> void:
		var front := b.x - a.x >= 0
		var fill: Color = s.wall if front else s.shade
		var n := (b - a).orthogonal().normalized() * t
		face(quad(p(a.x, a.y, h), p(b.x, b.y, h), p(b.x + n.x, b.y + n.y, h), p(a.x + n.x, a.y + n.y, h)), s.roof_shade)
		face(quad(p(a.x, a.y, 0), p(b.x, b.y, 0), p(b.x, b.y, h), p(a.x, a.y, h)), fill, not front)
		var count := int(a.distance_to(b) / 3.0)
		for i in count:
			var q := a.lerp(b, (i + 0.3) / count)
			var q2 := a.lerp(b, (i + 0.7) / count)
			face(quad(p(q.x, q.y, h), p(q2.x, q2.y, h), p(q2.x, q2.y, h + 1.6), p(q.x, q.y, h + 1.6)), fill)

	func hut(x: float, y: float, r: float, h: float, ch: float) -> void:
		var c0 := p(x, y, 0)
		var c1 := p(x, y, h)
		var ry := r * ky
		var body := _arc(c0, r, ry, 0, PI) + _arc(c1, r, ry, PI, TAU)
		face(body, s.wood)
		door(x - r * 0.3, y - r * 0.9, r * 0.6, h * 0.9)
		var rr := r * 1.3
		var apex := c1 - Vector2(0, ch)
		var cone := PackedVector2Array([apex]) + _arc(c1 + Vector2(0, 1), rr, rr * ky, PI, 0)
		ci.draw_colored_polygon(cone, s.roof)
		ci.draw_colored_polygon(PackedVector2Array([apex]) + _arc(c1 + Vector2(0, 1), rr, rr * ky, 1.3, 0, 6), s.roof_shade)
		for i in 9:
			var a := PI * (i + 0.5) / 9
			ci.draw_line(apex, c1 + Vector2(1 + cos(a) * rr, 1 + sin(a) * rr * ky), Color(s.ink, 0.35), 0.45, true)
		outline(cone)

	func tent(x: float, y: float, r: float, h: float) -> void:
		var base := p(x, y, 0)
		var apex := p(x, y, h)
		var cone := PackedVector2Array([apex]) + _arc(base, r, r * ky, PI, 0)
		ci.draw_colored_polygon(cone, s.wall)
		ci.draw_colored_polygon(PackedVector2Array([apex]) + _arc(base, r, r * ky, 1.2, 0, 6), s.shade)
		outline(cone)
		ci.draw_colored_polygon(PackedVector2Array([apex + Vector2(0, h * 0.45), base + Vector2(-r * 0.3, r * ky), base + Vector2(r * 0.3, r * ky)]), s.dark)
		for dx in [-1.0, 0.0, 1.2]:
			ci.draw_line(apex, apex + Vector2(dx, -2.4), s.ink, 0.7, true)

	func tree(x: float, y: float, r: float) -> void:
		var base := p(x, y, 0)
		ci.draw_line(base, base - Vector2(0, r * 0.9), s.wood, 1.2, true)
		var c := base - Vector2(0, r * 1.5)
		var blob := PackedVector2Array()
		for i in 14:
			var a := TAU * i / 14
			var rr := r * (1.0 + 0.12 * sin(i * 2.7))
			blob.append(c + Vector2(cos(a) * rr, sin(a) * rr * 0.9))
		ci.draw_colored_polygon(blob, s.leaf)
		var shade := PackedVector2Array()
		for i in 8:
			var a := -0.6 + 1.9 * i / 7.0
			shade.append(c + Vector2(cos(a) * r, sin(a) * r * 0.9))
		shade.append(c + Vector2(r * 0.2, r * 0.3))
		ci.draw_colored_polygon(shade, s.leaf_shade)
		outline(blob)

	## A rocky hill with a cave mouth (beams when a mine).
	func cave(x: float, y: float, w: float, h: float, mine: bool) -> void:
		var base := p(x, y, 0)
		var hill := PackedVector2Array()
		for i in 17:
			var a := PI * i / 16.0
			var rr := 1.0 + 0.1 * sin(i * 3.1) + 0.06 * cos(i * 5.3)
			hill.append(base + Vector2(cos(a) * w / 2 * rr, -sin(a) * h * rr))
		hill.reverse()
		ci.draw_colored_polygon(hill, s.rock)
		var shade := PackedVector2Array([base + Vector2(w * 0.05, 0)])
		for i in 7:
			var a := PI * i / 16.0
			shade.append(base + Vector2(cos(a) * w / 2, -sin(a) * h))
		shade.reverse()
		ci.draw_colored_polygon(shade, s.rock_shade)
		# Cracks.
		ci.draw_polyline(PackedVector2Array([base + Vector2(-w * 0.32, -h * 0.5), base + Vector2(-w * 0.22, -h * 0.62), base + Vector2(-w * 0.26, -h * 0.8)]), Color(s.ink, 0.6), 0.5, true)
		ci.draw_polyline(PackedVector2Array([base + Vector2(w * 0.3, -h * 0.3), base + Vector2(w * 0.36, -h * 0.5)]), Color(s.ink, 0.6), 0.5, true)
		outline(hill)
		var m := PackedVector2Array()
		for i in 11:
			var a := PI * i / 10.0
			m.append(base + Vector2(cos(a) * w * 0.17, -sin(a) * h * 0.55))
		ci.draw_colored_polygon(m, s.dark)
		if mine:
			ci.draw_line(base + Vector2(-w * 0.19, 0), base + Vector2(-w * 0.19, -h * 0.55), s.wood, 1.4, true)
			ci.draw_line(base + Vector2(w * 0.19, 0), base + Vector2(w * 0.19, -h * 0.55), s.wood, 1.4, true)
			ci.draw_line(base + Vector2(-w * 0.24, -h * 0.55), base + Vector2(w * 0.24, -h * 0.55), s.wood, 1.6, true)
			ci.draw_line(base + Vector2(w * 0.25, 0.5), base + Vector2(w * 0.55, 1.6), s.wood, 0.8, true)
			ci.draw_line(base + Vector2(w * 0.25, 1.6), base + Vector2(w * 0.55, 2.7), s.wood, 0.8, true)

	func ground(pts: PackedVector2Array, fill: Color) -> void:
		ci.draw_colored_polygon(pts, fill)
		var loop := pts.duplicate()
		loop.append(pts[0])
		ci.draw_polyline(loop, Color(s.ink, 0.5), 0.6, true)

	func oval(c: Vector2, rx: float, ry: float, wob := 0.0, seed := 1) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in 28:
			var a := TAU * i / 28
			var rr := 1.0 + wob * sin(i * 1.7 + seed) * cos(i * 0.9 + seed * 2)
			pts.append(c + Vector2(cos(a) * rx * rr, sin(a) * ry * rr))
		return pts


# ---- Markers -------------------------------------------------------------

const MARKERS := {
	"chapel": Vector2(52, 46), "barn": Vector2(44, 34), "tower": Vector2(26, 44), "hut": Vector2(42, 30),
	"den": Vector2(38, 26), "house": Vector2(40, 32), "priory": Vector2(74, 62),
}

func draw_marker(pen: Pen, kind: String, size: Vector2) -> void:
	var foot := Vector2(size.x * 0.45, size.y - 4)
	pen.o = foot
	match kind:
		"chapel":
			pen.ground(pen.oval(foot + Vector2(3, -2), 25, 8, 0.08), pen.s.ground)
			pen.house(-1, 10, 11, 7, 7, 5)
			pen.tree(-14, 6, 4.0)
			pen.house(-12, -2, 15, 8, 10, 7, true)
			pen.tower(-15, -5, 3.4, 22, 10)
			pen.door(-7, -2, 2.6, 4.5)
			pen.house(6, -6, 10, 7, 6, 5)
			pen.tree(18, -4, 3.5)
		"barn":
			pen.ground(pen.oval(foot + Vector2(4, -3), 22, 8, 0.08), pen.s.ground)
			for i in 4:
				pen.ci.draw_line(pen.p(-20 + i * 2.5, -4), pen.p(-14 + i * 2.5, 8), Color(pen.s.wood, 0.7), 0.6, true)
			pen.house(-6, 0, 16, 10, 8, 8)
			pen.door(0, 0, 4, 6)
			pen.tower(14, 2, 2.8, 11, 4, false)
			pen.house(-18, -6, 8, 6, 5, 4)
		"tower":
			pen.ground(pen.oval(foot, 12, 5, 0.1), pen.s.ground)
			pen.wall(Vector2(-9, 2), Vector2(-3, -1), 5, 2)
			pen.tower(0, 0, 5.0, 24, 11)
			pen.door(-1.4, -4.8, 2.8, 4.5)
		"hut":
			pen.ground(pen.oval(foot + Vector2(2, -2), 20, 7, 0.1), pen.s.ground)
			pen.hut(6, 8, 5.5, 5, 9)
			pen.tent(-10, 2, 5.5, 13)
			pen.hut(2, -4, 6.0, 5.5, 10)
			var fire := pen.p(13, -6)
			pen.ci.draw_circle(fire, 1.8, Color8(232, 150, 60))
			pen.ci.draw_circle(fire - Vector2(0, 1), 1.0, Color8(250, 220, 120))
		"den":
			pen.cave(0, 0, 32, 18, true)
		"house":
			var water := pen.oval(foot + Vector2(10, 2), 14, 4, 0.05)
			pen.ci.draw_colored_polygon(water, pen.s.water)
			pen.ground(pen.oval(foot + Vector2(-5, -3), 16, 6, 0.1), pen.s.ground)
			for i in 5:
				pen.ci.draw_line(pen.p(4 + i * 2, -10), pen.p(4 + i * 2, -2), pen.s.wood, 1.4, true)
			pen.house(-12, -2, 13, 8, 7, 6)
			pen.door(-7, -2, 2.4, 4)
			pen.tree(-16, 6, 3.5)
		"priory":
			pen.ground(pen.oval(foot + Vector2(4, -4), 36, 12, 0.07), pen.s.ground)
			pen.house(6, 18, 20, 8, 8, 6)
			pen.tree(-24, 12, 4.5)
			pen.tree(30, 14, 4.0)
			pen.wall(Vector2(-22, 16), Vector2(-22, -6), 4, 1.6)
			pen.house(-12, 4, 26, 10, 12, 9, true)
			pen.tower(-16, 0, 4.4, 28, 13)
			pen.door(-2, 4, 3.4, 6)
			pen.wall(Vector2(-22, -6), Vector2(4, -10), 4, 1.6)
			pen.wall(Vector2(4, -10), Vector2(30, -6), 4, 1.6)
			pen.wall(Vector2(30, -6), Vector2(30, 16), 4, 1.6)
			pen.tree(24, -12, 3.5)


# ---- Aldgate -------------------------------------------------------------

func draw_city(pen: Pen, variant: String, size: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	pen.ky = 0.55
	pen.kx = 0.3
	pen.o = Vector2(size.x * 0.5, size.y * 0.62)
	if variant == "plan":
		pen.kx = 0.1
		pen.ky = 0.8
		pen.zs = 0.45
		pen.o = Vector2(size.x * 0.5, size.y * 0.55)
	if variant == "frame":
		var c := Vector2(size.x / 2 + 6, size.y * 0.57)
		var rim := pen.oval(c, size.x * 0.5, size.y * 0.4)
		pen.ci.draw_colored_polygon(rim, Color8(236, 216, 168))
		pen.o = Vector2(size.x * 0.5, size.y * 0.62)
		pen.zs = 0.9
	var ring: Array[Vector2] = []
	for i in 8:
		var a := TAU * i / 8 + PI / 8
		var rr := 1.0 + 0.06 * sin(i * 2.3)
		ring.append(Vector2(cos(a) * 120 * rr, sin(a) * 100 * rr))
	# Ground inside the walls, a little wider, then the river through it.
	var inside := PackedVector2Array()
	for v in ring:
		inside.append(pen.p(v.x * 1.06, v.y * 1.06))
	pen.ground(inside, pen.s.ground)
	var river := PackedVector2Array()
	var river_back := PackedVector2Array()
	for i in 17:
		var t := -122.0 + i * 15.25
		var ry := t * 0.25 + sin(t / 40.0) * 10
		river.append(pen.p(t, ry - 5))
		river_back.append(pen.p(t, ry + 5))
	river_back.reverse()
	pen.ci.draw_colored_polygon(river + river_back, pen.s.water)
	pen.ci.draw_polyline(river, Color(pen.s.ink, 0.6), 0.6, true)
	river_back.reverse()
	pen.ci.draw_polyline(river_back, Color(pen.s.ink, 0.6), 0.6, true)
	# The avenue from the south gate to the keep.
	pen.ci.draw_line(pen.p(0, -90), pen.p(-8, 34), Color(pen.s.wall, 0.9), 5.0, true)
	pen.ci.draw_line(pen.p(-110, -30), pen.p(110, -30), Color(pen.s.wall, 0.9), 4.0, true)
	var things: Array = []
	for gx in range(-104, 105, 17):
		for gy in range(-90, 91, 15):
			var x := gx + rng.randf_range(-2.5, 2.5)
			var y := gy + rng.randf_range(-2.5, 2.5)
			if (x / 104.0) ** 2 + (y / 84.0) ** 2 > 0.78:
				continue
			var ry := x * 0.25 + sin(x / 40.0) * 10
			if absf(y - ry) < 10:
				continue
			if absf(x) < 9 and y < 20:
				continue
			if absf(y + 30) < 6:
				continue
			if y > 24 and y < 80 and x > -46 and x < 30:
				continue
			if y > -42 and y < -20 and x > -58 and x < -6:
				continue
			if y > -64 and y < -34 and x > 0 and x < 34:
				continue
			if rng.randf() < 0.12:
				things.append(["tree", x + 4, y + 3])
				continue
			things.append(["house", x, y, rng.randf_range(10, 13), rng.randf_range(7, 9), rng.randf_range(6, 8), rng.randf_range(4, 5.5), rng.randf() < 0.25])
	things.append(["keep", -30, 34])
	things.append(["cathedral", -54, -36])
	things.append(["square", 14, -50])
	for i in 4:
		var x := -60.0 + i * 40.0
		var ry := x * 0.25 + sin(x / 40.0) * 10
		things.append(["bridge", x, ry])
	var back: Array = []
	var front: Array = []
	for i in 8:
		var a := ring[i]
		var b := ring[(i + 1) % 8]
		((back if (a.y + b.y) > 0 else front) as Array).append([a, b])
	back.sort_custom(func(e, f): return e[0].y + e[1].y > f[0].y + f[1].y)
	front.sort_custom(func(e, f): return e[0].y + e[1].y > f[0].y + f[1].y)
	for e in back:
		pen.wall(e[0], e[1], 11, 2)
	for v in ring:
		if v.y > 0:
			pen.tower(v.x, v.y, 7, 20, 10 if variant != "plan" else 0)
	things.sort_custom(func(e, f): return e[2] > f[2])
	for t in things:
		match t[0]:
			"house":
				pen.house(t[1], t[2], t[3], t[4], t[5], t[6], t[7], variant != "plan")
			"keep":
				pen.ground(pen.oval(pen.p(t[1] + 22, t[2] + 14), 34, 34 * pen.ky, 0.05), Color(pen.s.ground.darkened(0.08)))
				pen.wall(Vector2(t[1], t[2] + 26), Vector2(t[1] + 44, t[2] + 26), 9, 2)
				pen.tower(t[1], t[2] + 26, 5, 16, 8)
				pen.tower(t[1] + 44, t[2] + 26, 5, 16, 8)
				pen.house(t[1] + 8, t[2] + 8, 28, 12, 16, 8, true)
				pen.tower(t[1] + 30, t[2] + 6, 6.5, 38, 15)
				pen.wall(Vector2(t[1], t[2]), Vector2(t[1], t[2] + 26), 9, 2)
				pen.wall(Vector2(t[1] + 44, t[2]), Vector2(t[1] + 44, t[2] + 26), 9, 2)
				pen.wall(Vector2(t[1], t[2]), Vector2(t[1] + 44, t[2]), 9, 2)
				pen.tower(t[1], t[2], 5, 16, 8)
				pen.tower(t[1] + 44, t[2], 5, 16, 8)
				pen.door(t[1] + 19, t[2], 6, 7)
			"cathedral":
				pen.house(t[1] + 8, t[2], 34, 13, 15, 9, true)
				pen.tower(t[1] + 4, t[2] - 1, 5, 32, 15)
				pen.door(t[1] + 14, t[2], 4, 7)
			"square":
				var sq := PackedVector2Array([pen.p(t[1] - 12, t[2] - 8), pen.p(t[1] + 14, t[2] - 8), pen.p(t[1] + 14, t[2] + 12), pen.p(t[1] - 12, t[2] + 12)])
				pen.ci.draw_colored_polygon(sq, Color(pen.s.wall, 0.8))
				pen.outline(sq)
				pen.tower(t[1] + 1, t[2] + 2, 2.2, 6, 0)
				pen.ci.draw_circle(pen.p(t[1] + 1, t[2] + 2, 9), 1.6, pen.s.water)
			"tree":
				pen.tree(t[1], t[2], 4.0)
			"bridge":
				pen.face(pen.quad(pen.p(t[1] - 3, t[2] - 8, 0.5), pen.p(t[1] + 3, t[2] - 8, 0.5), pen.p(t[1] + 3, t[2] + 8, 0.5), pen.p(t[1] - 3, t[2] + 8, 0.5)), pen.s.wall)
	for e in front:
		pen.wall(e[0], e[1], 11, 2)
	for v in ring:
		if v.y <= 0:
			pen.tower(v.x, v.y, 7.5, 21, 10 if variant != "plan" else 0)
	# The south gate: two towers and an arch.
	var gy := (ring[5].y + ring[6].y) / 2.0 - 2.0
	pen.block(-8, gy, 16, 8, 15)
	pen.door(-3, gy, 6, 9)
	pen.tower(-11, gy, 6, 23, 11 if variant != "plan" else 0)
	pen.tower(11, gy, 6, 23, 11 if variant != "plan" else 0)
	pen.ci.draw_line(pen.p(0, gy), pen.p(4, gy - 40), Color(pen.s.wall, 0.9), 5.0, true)
	if variant == "frame":
		var c := Vector2(size.x / 2 + 6, size.y * 0.57)
		var rim := pen.oval(c, size.x * 0.5, size.y * 0.4)
		rim.append(rim[0])
		pen.ci.draw_polyline(rim, Color8(84, 50, 14), 7.0, true)
		pen.ci.draw_polyline(rim, Color8(214, 168, 70), 4.0, true)
		pen.ci.draw_polyline(rim, Color8(250, 222, 140), 1.2, true)
		for i in 4:
			var a := TAU * i / 4 + PI / 4
			var at := c + Vector2(cos(a) * size.x * 0.5, sin(a) * size.y * 0.4)
			pen.ci.draw_circle(at, 6, Color8(84, 50, 14))
			pen.ci.draw_circle(at, 4.5, Color8(214, 168, 70))
			pen.ci.draw_circle(at, 2.2, Color8(150, 30, 24))


# ---- Rendering -----------------------------------------------------------

class Art extends Control:
	var paint: Callable
	var zoom := 1.0

	func _draw() -> void:
		draw_set_transform(Vector2.ONE * 40.0 * zoom * 4, 0, Vector2.ONE * zoom * 4)
		paint.call(self)


const MARGIN := 40.0

func render(size: Vector2, zoom: float, paint: Callable, halo: bool) -> Image:
	var vp := SubViewport.new()
	size += Vector2.ONE * MARGIN * 2
	vp.size = Vector2i(size * zoom * SS)
	vp.transparent_bg = true
	vp.msaa_2d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var art := Art.new()
	art.paint = paint
	art.zoom = zoom
	art.size = Vector2(vp.size)
	vp.add_child(art)
	for i in 4:
		await process_frame
	var img := vp.get_texture().get_image()
	vp.queue_free()
	img.convert(Image.FORMAT_RGBA8)
	while img.get_width() > int(size.x * zoom) * 1.5:
		img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_BILINEAR)
	var used := img.get_used_rect().grow(3).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	img = img.get_region(used)
	if halo:
		img = _halo(img)
	return img


## A soft dark edge round a gilded drawing, so it reads on the green.
func _halo(img: Image) -> Image:
	var out := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	for y in h:
		for x in w:
			var best := 0.0
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					var xx := x + dx
					var yy := y + dy
					if xx >= 0 and yy >= 0 and xx < w and yy < h:
						best = maxf(best, img.get_pixel(xx, yy).a * (1.0 - Vector2(dx, dy).length() / 3.2))
			out.set_pixel(x, y, Color(0.2, 0.12, 0.04, best * 0.55))
	out.blend_rect(img, Rect2i(0, 0, w, h), Vector2i.ZERO)
	return out


func marker(style: String, kind: String, zoom: float) -> Image:
	var pen := Pen.new()
	pen.s = STYLES[style if style != "D" else "C"]
	var size: Vector2 = MARKERS[kind]
	return await render(size, zoom, func(ci: CanvasItem):
		pen.ci = ci
		draw_marker(pen, kind, size), style == "B")


func city(style: String, zoom: float) -> Image:
	var pen := Pen.new()
	var variant: String = {"A": "oblique", "B": "plan", "C": "oblique", "D": "frame"}[style]
	pen.s = STYLES[{"A": "A", "B": "A", "C": "C", "D": "C"}[style]]
	var size := Vector2(340, 300)
	return await render(size, zoom, func(ci: CanvasItem):
		pen.ci = ci
		draw_city(pen, variant, size), false)


func _initialize() -> void:
	await process_frame
	var font: Font = load("res://assets/fonts/cinzel/Cinzel-VariableFont_wght.ttf")
	# Close-ups: every marker in each style, and the four Aldgates.
	var kinds := ["priory", "chapel", "barn", "tower", "hut", "den", "house"]
	var sheet := Image.create(1500, 1000, false, Image.FORMAT_RGBA8)
	sheet.fill(Color8(206, 172, 110))
	var row := 0
	for style in ["A", "B", "C", "D"]:
		var x := 150
		for kind in kinds:
			var img := await marker(style, kind, 1.5)
			if style == "D":
				img = _badge(img)
			img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_BILINEAR)
			sheet.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(x, 30 + row * 240 + 200 - img.get_height()))
			x += img.get_width() + 12
		row += 1
	sheet.save_png(dir + "/mk/markers_closeup.png")
	if true:
		pass
	var cities := Image.create(1100, 900, false, Image.FORMAT_RGBA8)
	cities.fill(Color8(206, 172, 110))
	var n := 0
	for style in []:
		var img := await city(style, 1.5)
		img.save_png(dir + "/mk/aldgate_%s.png" % style)
		var cell := Vector2i(n % 2 * 550, n / 2 * 450)
		cities.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), cell + (Vector2i(550, 450) - img.get_size()) / 2)
		n += 1
	cities.save_png(dir + "/mk/aldgate_all.png")
	# Each style on Harrowfield's map.
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/bare_harrowfield.json"))
	var kinds_at := {"Wexford": "chapel", "the Coombe farm": "barn", "Thornwick Tower": "tower", "the mirefin village": "hut",
		"the Pellow vineyard": "barn", "the Old Delve": "den", "Copperhollow": "den", "the brigand farmstead": "barn",
		"the Ashwood lumber camp": "hut", "Grunmaw's camp": "hut", "the west garrison": "tower", "the south watch": "tower",
		"the Reedford landing": "house"}
	var base := Image.load_from_file(dir + "/bare_harrowfield.png")
	base.resize(int(base.get_width() * 1.5), int(base.get_height() * 1.5), Image.INTERPOLATE_BILINEAR)
	for style in ["A", "B", "C", "D"]:
		var city_top := Vector2.ZERO
		var map := base.duplicate()
		map.convert(Image.FORMAT_RGBA8)

		var labels: Array = []
		for p in info.places:
			if kinds_at.has(p[0]):
				var img := await marker(style, kinds_at[p[0]], 1.5)
				if style == "D":
					img = _badge(img)
				var at := _px(info, Vector2(p[1], p[2]))
				map.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(at) - Vector2i(img.get_width() / 2, img.get_height() - 4))
				labels.append([str(p[0]).trim_prefix("the "), at + Vector2(0, 14)])
		var vale := await marker(style, "priory", 1.5)
		if style == "D":
			vale = _badge(vale)
		var vat := _px(info, Vector2(0, -6))
		map.blend_rect(vale, Rect2i(Vector2i.ZERO, vale.get_size()), Vector2i(vat) - Vector2i(vale.get_width() / 2, vale.get_height() - 6))
		labels.append(["Ashford Vale", vat + Vector2(0, 18)])
		await _label(map, font, labels, style, city_top)
	quit()


## Style D: the coloured drawing on a little round parchment badge with a gilt rim.
func _badge(img: Image) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	var r := maxf(w, h) * 0.5 + 3
	var size := Vector2i(int(r * 2 + 4), int(r * 2 + 4))
	var pad := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var c := Vector2(size) / 2.0
	for y in size.y:
		for x in size.x:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			var a := clampf(r - d + 0.5, 0, 1)
			if a <= 0:
				continue
			var col := Color8(236, 214, 162)
			if d > r - 2.2:
				col = Color8(196, 150, 62)
			if d > r - 0.9:
				col = Color8(84, 50, 14)
			col.a = a
			pad.set_pixel(x, y, col)
	pad.blend_rect(img, Rect2i(0, 0, w, h), Vector2i((size.x - w) / 2, (size.y - h) / 2 + 1))
	return pad


func _px(info: Dictionary, world: Vector2) -> Vector2:
	return (world - Vector2(info.origin[0], info.origin[1])) / float(info.yards) * 1.5


class Labels extends Control:
	var map: Texture2D
	var font: Font
	var labels: Array
	var title := ""
	var city_top := Vector2.ZERO

	func _draw() -> void:
		draw_texture(map, Vector2.ZERO)
		for l in labels:
			var text: String = l[0].to_upper()
			var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			var spot: Vector2 = l[1] + Vector2(-w / 2.0, 4)
			draw_string_outline(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0.22, 0.12, 0.04))
			draw_string(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.86, 0.45))
		draw_rect(Rect2(0, 0, 330, 34), Color(0.1, 0.07, 0.04, 0.8))
		draw_string(font, Vector2(12, 24), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1.0, 0.86, 0.45))


func _label(map: Image, font: Font, labels: Array, style: String, city_top: Vector2) -> void:
	var vp := SubViewport.new()
	vp.size = map.get_size()
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var l := Labels.new()
	l.map = ImageTexture.create_from_image(map)
	l.font = font
	l.labels = labels
	l.city_top = city_top
	l.title = {"A": "A  Ink and wash", "B": "B  Gilded", "C": "C  Coloured", "D": "D  Coloured on badges"}[style]
	l.size = Vector2(vp.size)
	vp.add_child(l)
	for i in 4:
		await process_frame
	vp.get_texture().get_image().save_png(dir + "/mk/map_%s.png" % style)
	vp.queue_free()
