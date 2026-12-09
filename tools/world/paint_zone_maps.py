"""Paints each built zone's map for the world map's zone view, in the world
map's own style (draw_game_map.py: watercolour on parchment, inked coast and
ripples, dashed ink borders, dotted roads, pixel glyphs), from the zone as
the game builds it (tools/world/export_zone_maps.gd). Names are left to the
game (Cinzel, over the picture).

Styles (concepts; docs/concepts/ui/zone_maps/):
  atlas    the world map close up: biome washes, mountain, hill and tree glyphs,
           dotted roads, buildings as little pixel icons;
  relief   the atlas over shaded hills with faint contour lines;
  survey   finer: buildings as their real footprints from above, every tree,
           the ground's rock, dirt and forest floor;
  sepia    an old survey in ink: brown ink and parchment, coloured only by
           water and woods, slopes hatched on their shaded side;
  painted  a painted relief: strong light and shade, woods as deep green
           washes, few glyphs.

  parchment the game's (the default): see paint_parchment.py, which writes
           the picture in layers with its markers and neighbours.

Writes assets/textures/zone_maps/<zone key>.png and data/world_map/zones/
<zone key>.json (the picture's corner in world yards and yards a pixel; the
picture is in world yards, unbent, so units sit on it exactly):

    <console exe> --path C:/ai-rpg res://tools/world/export_zone_maps.tscn
    python tools/world/paint_zone_maps.py [--style=parchment|chart|all] [--out=<folder>] [zone key ...]
"""
import json
import math
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(__file__))
import draw_map as dm  # noqa: E402
import draw_game_map as gm  # noqa: E402

SOURCE = os.path.join(dm.ROOT, "build", "zone_maps")
LAND = os.path.join(dm.ROOT, "data", "world", "zone_land")
PICTURES = os.path.join(dm.ROOT, "assets", "textures", "zone_maps")
DATA = os.path.join(dm.ROOT, "data", "world_map", "zones")

STYLES = {
	"atlas":   dict(yards=3.0, shade=0.0, contour=0.0, layers=False, trees="scatter", buildings="icon", roads="dots", hatch=False, sepia=False),
	"relief":  dict(yards=3.0, shade=0.5, contour=9.0, layers=False, trees="scatter", buildings="icon", roads="dots", hatch=False, sepia=False),
	"survey":  dict(yards=2.0, shade=0.35, contour=6.0, layers=True, trees="each", buildings="roof", roads="ground", hatch=False, sepia=False),
	"sepia":   dict(yards=2.5, shade=0.0, contour=5.0, layers=False, trees="dots", buildings="ink", roads="lines", hatch=True, sepia=True),
	"painted": dict(yards=2.5, shade=0.9, contour=0.0, layers=True, trees="wash", buildings="roof", roads="ground", hatch=False, sepia=False),
	# The one the game uses: the sepia survey in colour, with markers.
	"chart":   dict(yards=2.5, shade=0.0, contour=5.0, layers=True, trees="dots", buildings="roof", roads="lines", hatch=True, sepia=True, colour=True, marks=True),
}
# The game's own: the parchment style (paint_parchment.py), in layers, with
# the neighbours round each zone and the places' gold markers.
STYLES["parchment"] = dict(yards=2.0)
DEFAULT_STYLE = "parchment"

SEPIA_INK = (92, 62, 38)
SEPIA_WASH = (176, 140, 96)
WOOD_WASH = (70, 112, 62)
ROAD_FILL = (196, 160, 104)
CHART_WASH = 0.46       # how much of the land's colour shows on the chart

# Markers for landmarks (the export's "marks"), drawn over everything: o ink,
# l light rock, d dark rock, k a cave's dark, f flame, y flame's heart,
# b water, w stone, r red ink.
MARKS = {
	"lair": [
		"...ooooo...",
		"..olllddo..",
		".olloooddo.",
		"ollokkkoddo",
		"olokkkkkodo",
		"oookkkkkooo",
	],
	"den": [
		"..ooo..",
		".olddo.",
		"olokodo",
		"ookkkoo",
	],
	"camp": [
		"..f..",
		".fyf.",
		".fyf.",
		"o.o.o",
		".ooo.",
	],
	"graveyard": [
		"...o...",
		"..ooo..",
		"...o...",
		"w..o..w",
		"ww.o.ww",
		"ooooooo",
	],
	"forge": [
		"ooooooo",
		".ooooo.",
		"..ooo..",
		".ooooo.",
	],
	"well": [
		".ooo.",
		"obbbo",
		"obbbo",
		".ooo.",
	],
}
BADGE = {"lair": (214, 196, 160), "den": (214, 196, 160), "camp": (240, 214, 150),
	"graveyard": (196, 206, 214), "forge": (232, 168, 112), "well": (196, 226, 236)}
MARK_COLOURS = {"o": (58, 40, 28), "l": (178, 168, 150), "d": (120, 110, 98), "k": (24, 18, 16),
	"f": (226, 110, 40), "y": (255, 214, 90), "b": (90, 150, 200), "w": (200, 196, 186), "r": (160, 46, 34)}

# Little buildings, as the world map's glyphs: o ink, r roof, w wall, d door.
ICONS = {
	"house": [
		"..ooo..",
		".orrro.",
		"orrrrro",
		".owwwo.",
		".owdwo.",
		".ooooo.",
	],
	"chapel": [
		"...o...",
		"..ooo..",
		"..oro..",
		".orrro.",
		"orrrrro",
		".owwwo.",
		".owdwo.",
		".ooooo.",
	],
	"tower": [
		"o.o.o",
		"ooooo",
		"owwwo",
		"owdwo",
		"owwwo",
		"ooooo",
	],
	"hut": [
		"..o..",
		".oro.",
		"orrro",
		"ordro",
		"ooooo",
	],
	"barn": [
		"..ooooo..",
		".orrrrro.",
		"orrrrrrro",
		".owwdwwo.",
		".ooooooo.",
	],
	"hall": [
		"...ooooo...",
		"..orrrrro..",
		".orrrrrrro.",
		"orrrrrrrrro",
		".owwwdwwwo.",
		".ooooooooo.",
	],
}
WALL_KINDS = ("wall", "palisade", "battlements", "fence", "hedge", "gate", "arch")


def plan_key(key):
	with open(os.path.join(LAND, key + ".json"), encoding="utf-8") as f:
		return json.load(f)["plan_key"]


_READ = {}


def read(key):
	"""A zone's export (build/zone_maps): its header and cells, read once a run."""
	if key not in _READ:
		_READ[key] = _read(key)
	return _READ[key]


def _read(key):
	with open(os.path.join(SOURCE, key + ".json"), encoding="utf-8") as f:
		head = json.load(f)
	with open(os.path.join(SOURCE, key + ".bin"), "rb") as f:
		raw = f.read()
	cells = []
	size = head.get("cell_bytes", 14)
	for k in range(head["cols"] * head["rows"]):
		i = k * size
		# Height, then land, water, dirt, cobbles, rock, forest, roof r, g, b,
		# under a building, and the distance to a road in tenths (255 if unknown).
		cells.append((struct.unpack_from("<f", raw, i)[0],) + tuple(raw[i + 4:i + 14]) + ((raw[i + 14],) if size > 14 else (255,)))
	return head, cells


def icon_for(kind, across):
	if kind == "chapel":
		return "chapel"
	if kind in ("tower", "watchtower"):
		return "tower"
	if "hut" in kind or "tipi" in kind or "bower" in kind:
		return "hut"
	if kind in ("barn", "longhouse", "long_bower"):
		return "barn"
	if across > 16:
		return "hall"
	return "house"


def bfs(n, w, h, seeds, passable):
	dist = [1 << 20] * n
	for k in seeds:
		dist[k] = 0
	queue = list(seeds)
	q = 0
	while q < len(queue):
		k = queue[q]
		q += 1
		i = k % w
		for m, ok in ((k - 1, i > 0), (k + 1, i < w - 1), (k - w, k >= w), (k + w, k + w < n)):
			if ok and passable[m] and dist[m] > dist[k] + 1:
				dist[m] = dist[k] + 1
				queue.append(m)
	return dist


def paint(key, style_name, out_dir=None):
	if style_name == "parchment":
		import paint_parchment
		paint_parchment.paint(key, read, out_dir or PICTURES, DATA if out_dir is None else out_dir)
		return
	st = STYLES[style_name]
	head, src = read(key)
	sw, sh = head["cols"], head["rows"]
	syards = head["yards"]
	yards = max(syards, st["yards"])
	ox, oz = head["origin"]
	w, h = int(sw * syards / yards), int(sh * syards / yards)
	biome = dm.BIOMES[plan_key(key)]
	ground, rock, beach, _ = dm.LANDS[biome]
	cold = biome == "snow"
	ink = SEPIA_INK if st["sepia"] else gm.INK

	def sample(i, j):
		x = int((i + 0.5) * yards / syards)
		y = int((j + 0.5) * yards / syards)
		return src[min(sh - 1, y) * sw + min(sw - 1, x)]

	n = w * h
	cells = [sample(i, j) for j in range(h) for i in range(w)]
	hgt = [c[0] for c in cells]
	code = [c[1] for c in cells]
	wet = [c[2] == 1 for c in cells]

	def at(i, j):
		return max(0, min(w - 1, i)) + max(0, min(h - 1, j)) * w

	far = bfs(n, w, h, [k for k in range(n) if not wet[k]], wet)
	inland = bfs(n, w, h, [k for k in range(n) if wet[k]], [not v for v in wet])

	slope = [0.0] * n
	grad = [(0.0, 0.0)] * n
	for k in range(n):
		i, j = k % w, k // w
		dx = (hgt[at(i + 1, j)] - hgt[at(i - 1, j)]) / (2 * yards)
		dz = (hgt[at(i, j + 1)] - hgt[at(i, j - 1)]) / (2 * yards)
		grad[k] = (dx, dz)
		slope[k] = math.hypot(dx, dz)
	rocky = [cells[k][5] == 255 and code[k] == 1 and not wet[k] for k in range(n)]
	road = [cells[k][3] > 110 and code[k] == 1 and not wet[k] and not rocky[k] for k in range(n)]
	forest = [cells[k][6] / 255 for k in range(n)]

	pix = [None] * n
	for k in range(n):
		i, j = k % w, k // w
		px, pzz = ox + i * yards, oz + j * yards
		grain = dm._hash(i, j, 91)
		paper = dm.mix(gm.PAPER, gm.PAPER_DARK, max(0.0, dm.fbm(px, pzz, 260, 61) - 0.45) * 1.6 + (grain - 0.5) * 0.12)
		dx, dz = grad[k]
		if wet[k]:
			d = far[k]
			sea = gm.SEA if not st["sepia"] else dm.mix(gm.SEA, paper, 0.3)
			col = dm.mix(paper, dm.mix(sea, gm.SEA_DEEP, min(1.0, d / 30)), 0.75)
			for ring in (2, 4, 7):
				if d == ring and dm.fbm(px, pzz, 60, 70 + ring) > 0.36:
					col = dm.mix(col, gm.RIPPLE, 0.5 - ring * 0.03)
			if d > 10 and dm._hash(i // 4, j // 3, 5) > 0.992 and i % 4 != 0 and j % 3 == 0:
				col = dm.mix(col, gm.RIPPLE, 0.4)
		elif code[k] != 1:
			base = dm.HIGHLAND[0] if code[k] == 0 else ground
			col = dm.mix(paper, base, 0.16)
			if (i + j) % 4 == 0:
				col = dm.mix(col, ink, 0.16)
		else:
			wash = gm.WASH + (dm.fbm(px, pzz, 160, 63) - 0.5) * 0.25
			land = ground
			if st.get("colour"):
				land = dm.mix(ground, SEPIA_WASH, 0.18)
				wash = CHART_WASH + (dm.fbm(px, pzz, 160, 63) - 0.5) * 0.2
				if forest[k] > 0.3:
					wood = dm.mix(ground, WOOD_WASH if not cold else (150, 165, 175), 0.6)
					land = dm.mix(land, wood, min(1.0, forest[k] * 1.3))
					wash += 0.12 * forest[k]
				if cells[k][4] > 60:
					land = dm.mix(land, beach, min(1.0, cells[k][4] / 255 * 1.2))
					wash += 0.1
				if road[k]:
					land = ROAD_FILL
					wash = 0.6
			elif st["sepia"]:
				land = SEPIA_WASH
				wash = 0.18 + (dm.fbm(px, pzz, 160, 63) - 0.5) * 0.15
				if forest[k] > 0.45:
					land = dm.mix(SEPIA_WASH, WOOD_WASH, 0.7)
					wash += 0.15
			elif st["layers"] or st["trees"] == "wash":
				if forest[k] > 0:
					wood = dm.mix(ground, WOOD_WASH if not cold else (160, 170, 180), 0.55)
					land = dm.mix(land, wood, min(1.0, forest[k] * (1.2 if st["trees"] == "wash" else 0.8)))
				if st["layers"] and cells[k][4] > 60:
					land = dm.mix(land, beach, min(1.0, cells[k][4] / 255 * 1.2))
				if road[k] and st["roads"] == "ground":
					land = dm.mix(land, gm.ROAD_INK, 0.6)
			if rocky[k]:
				if st.get("colour"):
					land = dm.mix(rock, (255, 255, 255), 0.1)
					wash = 0.5
				else:
					land = dm.mix(rock, (255, 255, 255), 0.12) if not st["sepia"] else dm.mix(SEPIA_WASH, (120, 100, 80), 0.4)
			# As the world map: deeper toward the land's edges.
			if inland[k] <= 3:
				wash += 0.15
			col = dm.mix(paper, land, max(0.12, min(0.92, wash)))
			if st["shade"]:
				light = (-dx - dz) * 0.7071
				col = dm.mix(col, (255, 248, 226) if light > 0 else (50, 36, 34), min(0.5, abs(light) * st["shade"]))
			if st["hatch"] and slope[k] > 0.18 and (dx + dz) > 0 and (i + j) % 3 == 0:
				col = dm.mix(col, ink, min(0.6, slope[k] * 0.6))
			if st["contour"]:
				band = math.floor(hgt[k] / st["contour"])
				for m in (at(i + 1, j), at(i, j + 1)):
					if math.floor(hgt[m] / st["contour"]) != band and not wet[m]:
						col = dm.mix(col, ink, 0.2 if st["sepia"] else 0.15)
						break
			if inland[k] == 1:
				col = ink
			elif inland[k] == 2:
				col = dm.mix(col, ink, 0.25)
		pix[k] = col

	def put(i, j, col, a=1.0):
		if 0 <= i < w and 0 <= j < h:
			k = j * w + i
			pix[k] = dm.mix(pix[k], col, a)

	taken = [False] * n
	# The zone's edge, dashed in border ink.
	for k in range(n):
		i, j = k % w, k // w
		if code[k] != 1 or wet[k]:
			continue
		if any(code[at(i + di, j + dj)] in (0, 2) and not wet[at(i + di, j + dj)] for di, dj in ((1, 0), (0, 1), (-1, 0), (0, -1))):
			if (i + j) % 5 < 3:
				put(i, j, gm.BORDER_INK, 0.85)
	# Roads.
	for k in range(n):
		if not road[k]:
			continue
		i, j = k % w, k // w
		if st["roads"] == "dots":
			if (i + j) % 3 == 0:
				put(i, j, gm.ROAD_INK, 0.9)
		elif st["roads"] == "lines":
			if any(not road[at(i + di, j + dj)] for di, dj in ((1, 0), (0, 1), (-1, 0), (0, -1))):
				put(i, j, ink, 0.7)
	for k in range(n):
		if road[k]:
			i, j = k % w, k // w
			for di, dj in ((0, 0), (1, 0), (0, 1), (-1, 0), (0, -1)):
				taken[at(i + di, j + dj)] = True

	def fits(glyph, i, j, room=0):
		gh, gw = len(glyph), len(glyph[0])
		for y in range(-room, gh + room):
			for x in range(-room, gw + room):
				ii, jj = i - gw // 2 + x, j - gh + 1 + y
				if not (0 <= ii < w and 0 <= jj < h):
					return False
				m = jj * w + ii
				if wet[m] or taken[m] or inland[m] <= 1:
					return False
		return True

	def stamp(glyph, i, j, cols, room=0):
		gh, gw = len(glyph), len(glyph[0])
		for y in range(gh):
			for x in range(gw):
				ch = glyph[y][x]
				ii, jj = i - gw // 2 + x, j - gh + 1 + y
				if ch != "." and ch in cols:
					put(ii, jj, cols[ch])
		for y in range(-room, gh + room):
			for x in range(-room, gw + room):
				ii, jj = i - gw // 2 + x, j - gh + 1 + y
				if 0 <= ii < w and 0 <= jj < h:
					taken[jj * w + ii] = True

	gcols = gm.glyph_colors(biome)
	if st["sepia"]:
		gcols = {"o": ink, "l": dm.mix(gm.PAPER, SEPIA_WASH, 0.3), "d": dm.mix(gm.PAPER, SEPIA_WASH, 0.7),
			"s": gm.PAPER, "g": dm.mix(gm.PAPER, WOOD_WASH, 0.6), "h": dm.mix(gm.PAPER, WOOD_WASH, 0.9), "t": ink}

	# Buildings.
	buildings = head.get("buildings", [])
	if st["buildings"] in ("roof", "ink"):
		roof = [cells[k][7:10] if cells[k][10] == 1 else None for k in range(n)]
		for k in range(n):
			if roof[k] is None:
				continue
			i, j = k % w, k // w
			edge = any(roof[at(i + di, j + dj)] is None for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)))
			if st["buildings"] == "ink":
				put(i, j, ink if edge else dm.mix(gm.PAPER, ink, 0.55))
			else:
				put(i, j, ink if edge else dm.mix(cells[k][7:10], (0, 0, 0), 0.1))
				for di, dj in ((1, 1), (2, 2)):
					m = at(i + di, j + dj)
					if roof[m] is None:
						put(i + di, j + dj, (40, 30, 30), 0.2)
			for di in (-1, 0, 1):
				for dj in (-1, 0, 1):
					taken[at(i + di, j + dj)] = True
	elif st["buildings"] == "icon":
		for b in buildings:
			if b[0] not in WALL_KINDS:
				continue
			i, j = (b[1] - ox) / yards, (b[2] - oz) / yards
			ux, uz = math.cos(b[5]), math.sin(b[5])
			half = b[3] / yards / 2
			steps = int(half * 2) + 1
			for s in range(steps + 1):
				t = s / steps
				x, y = int(round(i - ux * half + 2 * ux * half * t)), int(round(j - uz * half + 2 * uz * half * t))
				put(x, y, ink)
				if s % 2 == 0:
					put(int(round(x - uz)), int(round(y + ux)), ink, 0.7)
				taken[at(x, y)] = True
		rest = sorted([b for b in buildings if b[0] not in WALL_KINDS], key=lambda b: -(b[3] * b[4]))
		# Icons sit over roads and squares; they only keep clear of each other.
		iconic = [False] * n
		chosen = []
		for b in rest:
			across = abs(b[3] * math.cos(b[5])) + abs(b[4] * math.sin(b[5]))
			icon = ICONS[icon_for(b[0], across)]
			gh, gw = len(icon), len(icon[0])
			i, j = int((b[1] - ox) / yards), int((b[2] - oz) / yards) + gh // 2
			cells_of = [at(i - gw // 2 + x, j - gh + 1 + y) for y in range(gh) for x in range(gw)]
			if all(not iconic[m] for m in cells_of):
				chosen.append((j, icon, i, b))
				for m in cells_of:
					taken[m] = True
					iconic[m] = True
		for j, icon, i, b in sorted(chosen, key=lambda c: c[0]):
			roofc = tuple(b[7:10]) if not st["sepia"] else dm.mix(gm.PAPER, ink, 0.5)
			cols = {"o": ink, "r": roofc, "w": (234, 222, 196), "d": ink}
			gh, gw = len(icon), len(icon[0])
			for y in range(gh):
				for x in range(gw):
					ch = icon[y][x]
					if ch != ".":
						put(i - gw // 2 + x, j - gh + 1 + y, cols[ch])

	# Mountains on the steep rock.
	space = 7
	for gj in range(0, h, space):
		for gi in range(0, w, space):
			i = gi + int(dm._hash(gi, gj, 17) * space)
			j = gj + int(dm._hash(gi, gj, 19) * space)
			if i >= w or j >= h:
				continue
			k = j * w + i
			if not rocky[k] or slope[k] < 0.8:
				continue
			if st["trees"] == "wash" and dm._hash(i, j, 23) < 0.6:
				continue
			glyph = gm.GLYPHS["mountain"] if dm._hash(i, j, 23) < 0.5 else gm.GLYPHS["peak"]
			if not fits(glyph, i, j):
				glyph = gm.GLYPHS["peak"]
			if fits(glyph, i, j):
				stamp(glyph, i, j, gcols)
	# Hills: the world map's hill glyph on rounded rises (the atlas styles).
	if st["trees"] == "scatter":
		for gj in range(0, h, 9):
			for gi in range(0, w, 9):
				i = gi + int(dm._hash(gi, gj, 27) * 9)
				j = gj + int(dm._hash(gi, gj, 29) * 9)
				k = at(i, j)
				if code[k] != 1 or wet[k] or rocky[k] or forest[k] > 0.4:
					continue
				if 0.25 < slope[k] < 0.8 and dm._hash(i, j, 31) < 0.5 and fits(gm.GLYPHS["hill"], i, j, 1):
					stamp(gm.GLYPHS["hill"], i, j, gcols, 1)
	# Trees.
	tree_glyph = {"oak": "tree", "tree": "tree", "elf_tree": "tree", "pine": "pine", "dead_tree": "dead",
		"palm": "tree", "cactus": "cactus"}
	trees = sorted([t for t in head["trees"] if t[2] != "rock"], key=lambda t: t[1])
	if st["trees"] in ("scatter", "each", "dots"):
		room = 1 if st["trees"] == "scatter" else 0
		for x, z, kind, size in trees:
			i, j = int((x - ox) / yards), int((z - oz) / yards)
			if not (0 <= i < w and 0 <= j < h) or code[at(i, j)] != 1:
				continue
			if st["trees"] == "dots":
				if not taken[at(i, j)] and not wet[at(i, j)]:
					put(i, j, dm.mix(ink, WOOD_WASH, 0.4))
					put(i + 1, j, dm.mix(ink, WOOD_WASH, 0.4), 0.6)
					taken[at(i, j)] = True
				continue
			glyph = gm.GLYPHS[tree_glyph.get(kind, "tree")]
			if fits(glyph, i, j, room):
				stamp(glyph, i, j, gcols, room)

	# Landmarks, last of all: each a glyph on a round badge of its colour,
	# nudged off buildings, and passes as red arrows out across the border.
	if st.get("marks"):
		for mark in head.get("marks", []):
			kind, x, z, facing, name = mark[:5]
			i, j = int((x - ox) / yards), int((z - oz) / yards)
			if kind == "pass":
				ux, uz = math.cos(facing), math.sin(facing)
				# A shut pass: an ink bar across the arrow at the border, its gate.
				if len(mark) > 5 and mark[5] == "shut":
					for o in range(-7, 8):
						for t in (-1, 0, 1):
							put(int(round(i + ux * t - uz * o)), int(round(j + uz * t + ux * o)), MARK_COLOURS["o"])
				for s_ in range(-10, 12):
					for o in (-1, 0, 1):
						put(int(round(i + ux * s_ - uz * o)), int(round(j + uz * s_ + ux * o)), MARK_COLOURS["r"], 1.0 if o == 0 else 0.7)
				tip = (i + ux * 13, j + uz * 13)
				for side in (-1, 1):
					bx, bz = math.cos(facing + math.pi + side * 0.55), math.sin(facing + math.pi + side * 0.55)
					for s_ in range(0, 8):
						for o in (0, 1):
							put(int(round(tip[0] + bx * s_ - bz * o)), int(round(tip[1] + bz * s_ + bx * o)), MARK_COLOURS["r"])
				continue
			glyph = MARKS.get(kind)
			if not glyph:
				continue
			gh, gw = len(glyph), len(glyph[0])
			# Off any building's roof, upward first.
			for step in range(0, 14):
				if not any(cells[at(i + di, j + dj)][10] == 1 for di in range(-3, 4) for dj in range(-3, 4)):
					break
				j -= 1
			r = max(gw, gh) // 2 + 3
			for dj in range(-r - 1, r + 2):
				for di in range(-r - 1, r + 2):
					d = math.hypot(di, dj)
					if d <= r - 0.5:
						put(i + di, j + dj, BADGE.get(kind, gm.PAPER))
					elif d <= r + 0.6:
						put(i + di, j + dj, MARK_COLOURS["o"])
			for y in range(gh):
				for x_ in range(gw):
					ch = glyph[y][x_]
					if ch != ".":
						put(i - gw // 2 + x_, j - gh // 2 + y, MARK_COLOURS[ch])

	# Old paper: a darker, foxed edge.
	for k in range(n):
		i, j = k % w, k // w
		e = min(i, j, w - 1 - i, h - 1 - j)
		if e < 16:
			put(i, j, gm.PAPER_DARK if e > 2 else ink, (1 - e / 16) ** 2 * 0.7 if e > 2 else 0.6)

	rgb = bytearray()
	for col in pix:
		rgb += bytes(dm.clamp(v) for v in col)
	pictures = out_dir or PICTURES
	os.makedirs(pictures, exist_ok=True)
	name = key + ("" if out_dir is None else "_" + style_name) + ".png"
	dm.write_png(os.path.join(pictures, name), w, h, rgb)
	if out_dir is None:
		os.makedirs(DATA, exist_ok=True)
		with open(os.path.join(DATA, key + ".json"), "w", encoding="utf-8") as f:
			json.dump({"name": head["name"], "key": key, "origin": head["origin"], "yards": yards,
				"cols": w, "rows": h, "marks": head.get("marks", [])}, f, indent="\t")
			f.write("\n")
	print("%s, %s: %dx%d at %.1f yards a pixel" % (head["name"], style_name, w, h, yards))


def main():
	style = DEFAULT_STYLE
	out = None
	keys = []
	for arg in sys.argv[1:]:
		if arg.startswith("--style="):
			style = arg[8:]
		elif arg.startswith("--out="):
			out = arg[6:]
		else:
			keys.append(arg)
	keys = keys or sorted(f[:-5] for f in os.listdir(SOURCE) if f.endswith(".json"))
	for key in keys:
		for s in (list(STYLES) if style == "all" else [style]):
			paint(key, s, out)


if __name__ == "__main__":
	main()
