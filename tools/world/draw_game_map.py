"""Draws the in-game world map's look (concept): each continent as a stylized
pixel-art map on parchment, from the same land as the world map concept
(draw_map.py: the plan's zones bent by noise, the coast shaped by hand).

Watercolour land tinted by each zone's biome, an inked coastline with ripple
lines out to sea, zone borders in dashed ink, and little pixel glyphs drawn on
the land as an old map would: mountains along the ridges and in high lands,
trees in forests (pines in the cold and dark, bare trees in the dead lands),
reeds in swamps, dunes in deserts, hills in rolling land, roads as dotted ink.
Names, the compass and the player are left to the game (drawn over the
picture in Cinzel), so the picture holds no text.

Writes assets/textures/world_map/<continent>.png and data/world_map/
<continent>.json, which the world map (ui/world_map.gd) reads: the picture's
bounds in map yards, each zone's outline (loops of corners, holes marked),
middle and size, the waters' names, and where world points fall on the map
(a grid every PLACE_STEP yards: the map bends the plan's zones, so a world
point's map point is the bend undone, draw_map.unwarp). The concept page
docs/concepts/ui/world_map/index.html shows them too. Rerun after changing
the plan or draw_map.py's land, then re-import.

    python tools/world/draw_game_map.py [continent ...]
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import draw_map as dm  # noqa: E402

YARDS = 10              # yards a pixel
PICTURES = os.path.join(dm.ROOT, "assets", "textures", "world_map")
DATA = os.path.join(dm.ROOT, "data", "world_map")
PLACE_STEP = 100        # yards between the world points whose map points are written

# The waters' names on each continent's map: name, map yards, turn in degrees.
SEAS = {
	"aldmark": [("The Sundered Sea", -3250, 200, -90), ("The Eastern Deep", 3650, -200, 90),
		("The Corsair Straits", -2200, 4500, 0), ("Saltgate Bay", -1800, -1900, 0)],
	"kareth": [("The Mistward Ocean", -11350, 0, -90), ("The Sundered Sea", -4000, 1200, 90),
		("The Elderbough Sound", -9050, -3100, -90)],
}

PAPER = (228, 211, 170)
PAPER_DARK = (196, 172, 128)
INK = (66, 48, 34)
BORDER_INK = (120, 58, 40)
ROAD_INK = (122, 92, 60)
SEA = (138, 178, 192)
SEA_DEEP = (100, 142, 170)
RIPPLE = (66, 100, 122)
WASH = 0.5              # how much of the biome's colour shows over the paper

# Pixel glyphs, drawn bottom-centre on the land. o ink, l light, d shade,
# s snow, g leaves, h leaves in shade, t trunk.
GLYPHS = {
	"mountain": [
		"......o......",
		".....olo.....",
		"....ollso....",
		"...olllddo...",
		"..ollllddoo..",
		".olllllddddo.",
		"ollllllddddo.",
	],
	"peak": [
		"....o....",
		"...olo...",
		"..ollso..",
		".olllddo.",
		"ollllddo.",
	],
	"tree": [
		".ooo.",
		"oggho",
		"oghho",
		".ooo.",
		"..t..",
	],
	"pine": [
		"..o..",
		".ogo.",
		".oho.",
		"oggho",
		"ooooo",
		"..t..",
	],
	"dead": [
		"o...o",
		".o.o.",
		"..o.o",
		"..o..",
		"..o..",
	],
	"reeds": [
		"o...o",
		"o.o.o",
		"o.o.o",
	],
	"dune": [
		"...ooo..",
		".oo...o.",
		"o.......",
	],
	"hill": [
		"..ooo..",
		".olldo.",
		"olllddo",
	],
	"cactus": [
		"..o..",
		"o.o.o",
		"ooooo",
		"..o..",
	],
}

# Which glyphs each land is drawn with, and how thickly (chance per spot).
SCATTER = {
	"forest": [("tree", 0.55)], "jungle": [("tree", 0.7)], "elf": [("tree", 0.5), ("pine", 0.1)],
	"twilight": [("tree", 0.45)], "dark_forest": [("pine", 0.5), ("dead", 0.1)], "grey_pine": [("pine", 0.55)],
	"fel": [("dead", 0.35)], "crater": [("tree", 0.4)], "autumn": [("tree", 0.45)], "moon": [("pine", 0.45)],
	"snow": [("peak", 0.22), ("pine", 0.18)], "peaks": [("peak", 0.45)], "volcanic": [("peak", 0.35)],
	"dead": [("dead", 0.25)], "plague": [("dead", 0.2)], "blight": [("dead", 0.3)], "waste": [("dead", 0.08), ("hill", 0.1)],
	"swamp": [("reeds", 0.45), ("tree", 0.1)], "desert": [("dune", 0.35)], "hive": [("dune", 0.3)],
	"savanna": [("tree", 0.08), ("hill", 0.08)], "hills": [("hill", 0.3), ("tree", 0.1)], "downs": [("hill", 0.25)],
	"red_hills": [("hill", 0.3)], "badlands": [("hill", 0.25), ("peak", 0.08)], "canyon": [("peak", 0.25), ("hill", 0.15)],
	"red": [("hill", 0.15), ("cactus", 0.1)], "blasted": [("peak", 0.15), ("dead", 0.1)],
	"farm": [("tree", 0.1), ("hill", 0.05)], "fields": [("hill", 0.05)], "plains": [("hill", 0.08)],
}
SPACING = 8             # pixels between glyph spots
RIDGE_MOUNTAINS = 0.45  # ridge strength from which mountains stand along it


def tint(c, t):
	return dm.mix(c, PAPER, 1 - t)


def glyph_colors(biome):
	ground = dm.LANDS[biome][0] if biome else dm.HIGHLAND[0]
	rock = dm.LANDS[biome][1] if biome else dm.HIGHLAND[1]
	cold = biome in ("snow", "peaks", "moon")
	return {
		"o": INK,
		"l": tint(dm.mix(rock, (255, 255, 255), 0.35), 0.8),
		"d": tint(dm.mix(rock, (0, 0, 0), 0.25), 0.85),
		"s": (246, 246, 240) if cold else tint(dm.mix(rock, (255, 255, 255), 0.5), 0.8),
		"g": tint(dm.mix(ground, (40, 90, 40), 0.35), 0.9),
		"h": tint(dm.mix(ground, (20, 50, 30), 0.55), 0.9),
		"t": (110, 80, 52),
	}


def draw(continent):
	plan = dm.load_plan()
	zones, edges = dm.build_zones(plan)
	zones = {k: z for k, z in zones.items() if z["continent"] == continent}
	edges = [e for e in edges if e["a"] in zones]
	dm.MAP_YARDS = YARDS
	# Only this continent's own coast and the isles off it.
	coast = dm.COAST
	dm.COAST = [f for f in coast if f[1] == continent]
	land = dm.build_land(zones, edges)
	dm.COAST = coast
	w, h = land["w"], land["h"]
	x0, z0 = land["x0"], land["z0"]
	owner, sea, ridge = land["owner"], land["sea"], land["ridge"]
	# A starting area and a capital are drawn as part of their 6-12 zone (the
	# plan's map groups): one border round them all, one name.
	groups = {k: z["map_group"] for k, z in zones.items() if z.get("map_group")}
	grouped = [groups.get(o, o) for o in owner]
	far = dm.sea_depth(land)
	# How far in from the sea each land pixel is.
	inland = [0 if sea[k] else 1 << 30 for k in range(w * h)]
	queue = [k for k in range(w * h) if sea[k]]
	head = 0
	while head < len(queue):
		k = queue[head]
		head += 1
		i = k % w
		for n, ok in ((k - 1, i > 0), (k + 1, i < w - 1), (k - w, k >= w), (k + w, k + w < w * h)):
			if ok and inland[n] > inland[k] + 1:
				inland[n] = inland[k] + 1
				queue.append(n)

	def biome_of(o):
		if o == "":
			return None
		if o.startswith("isle:"):
			return o[5:]
		return dm.BIOMES[o]

	pixels = bytearray(w * h * 3)
	for k in range(w * h):
		i, j = k % w, k // w
		px, pz = x0 + i * YARDS, z0 + j * YARDS
		grain = dm._hash(i, j, 91)
		paper = dm.mix(PAPER, PAPER_DARK, max(0.0, dm.fbm(px, pz, 900, 61) - 0.45) * 1.6 + (grain - 0.5) * 0.12)
		if sea[k]:
			d = far[k]
			c = dm.mix(paper, dm.mix(SEA, SEA_DEEP, min(1.0, d / 40)), 0.75)
			# Ripple lines following the coast, broken here and there.
			for ring in (3, 6, 10):
				if d == ring and dm.fbm(px, pz, 160, 70 + ring) > 0.36:
					c = dm.mix(c, RIPPLE, 0.55 - ring * 0.025)
			# Little wave strokes out at sea.
			if d > 14 and dm._hash(i // 4, j // 3, 5) > 0.992 and i % 4 != 0 and j % 3 == 0:
				c = dm.mix(c, RIPPLE, 0.45)
		else:
			o = owner[k]
			b = biome_of(o)
			base = dm.LANDS[b][0] if b else dm.HIGHLAND[0]
			# Watercolour: paler inside, deeper toward edges and in blotches.
			wash = WASH + (dm.fbm(px, pz, 380, 63) - 0.5) * 0.25
			edge = False
			for n, ok in ((k - 1, i > 0), (k + 1, i < w - 1), (k - w, j > 0), (k + w, j < h - 1)):
				if ok and not sea[n] and owner[n] != o:
					edge = True
			if edge or inland[k] <= 3:
				wash += 0.15
			c = dm.mix(paper, base, max(0.15, min(0.9, wash)))
			r = ridge[k]
			if r > 0:
				rock = dm.LANDS[b][1] if b else dm.HIGHLAND[1]
				c = dm.mix(c, tint(rock, 0.7), min(0.7, r * 0.8))
			if inland[k] == 1:
				c = INK
			elif inland[k] == 2:
				c = dm.mix(c, INK, 0.25)
		pixels[k * 3] = dm.clamp(c[0])
		pixels[k * 3 + 1] = dm.clamp(c[1])
		pixels[k * 3 + 2] = dm.clamp(c[2])

	def put(i, j, c, a=1.0):
		if 0 <= i < w and 0 <= j < h:
			k = (j * w + i) * 3
			old = (pixels[k], pixels[k + 1], pixels[k + 2])
			c = dm.mix(old, c, a)
			pixels[k] = dm.clamp(c[0])
			pixels[k + 1] = dm.clamp(c[1])
			pixels[k + 2] = dm.clamp(c[2])

	# Zone borders in dashed ink.
	for k in range(w * h):
		o = grouped[k]
		if sea[k] or not o or o.startswith("isle:"):
			continue
		i, j = k % w, k // w
		if (i < w - 1 and not sea[k + 1] and grouped[k + 1] and grouped[k + 1] != o and not grouped[k + 1].startswith("isle:")) \
				or (j < h - 1 and not sea[k + w] and grouped[k + w] and grouped[k + w] != o and not grouped[k + w].startswith("isle:")):
			if (i + j) % 5 < 3:
				put(i, j, BORDER_INK, 0.85)

	# Roads, dotted.
	taken = [False] * (w * h)
	for road in dm.roads(zones, edges):
		pts = [((x - x0) / YARDS, (z - z0) / YARDS) for x, z in road]
		pts = dm.smooth(pts, 3)
		step = 0
		for n in range(len(pts) - 1):
			(ax, az), (bx, bz) = pts[n], pts[n + 1]
			count = int(max(abs(bx - ax), abs(bz - az))) + 1
			for s in range(count):
				t = s / count
				i, j = int(ax + (bx - ax) * t), int(az + (bz - az) * t)
				step += 1
				if 0 <= i < w and 0 <= j < h:
					for di in (-1, 0, 1):
						for dj in (-1, 0, 1):
							if 0 <= i + di < w and 0 <= j + dj < h:
								taken[(j + dj) * w + i + di] = True
					if step % 3 == 0 and not sea[j * w + i]:
						put(i, j, ROAD_INK, 0.9)

	# Glyphs: mountains along ridges first, then each land's scatter.
	def fits(glyph, i, j):
		gh, gw = len(glyph), len(glyph[0])
		for y in range(gh):
			for x in range(gw):
				ii, jj = i - gw // 2 + x, j - gh + 1 + y
				if not (0 <= ii < w and 0 <= jj < h):
					return False
				k = jj * w + ii
				if sea[k] or taken[k] or inland[k] <= 2:
					return False
		return True

	def stamp(glyph, i, j, colors):
		gh, gw = len(glyph), len(glyph[0])
		for y in range(gh):
			for x in range(gw):
				ch = glyph[y][x]
				ii, jj = i - gw // 2 + x, j - gh + 1 + y
				taken[jj * w + ii] = True
				if ch != ".":
					put(ii, jj, colors[ch])
		# Keep a little room round it.
		for x in range(-1, gw + 1):
			for y in (-1, gh):
				ii, jj = i - gw // 2 + x, j - gh + 1 + y
				if 0 <= ii < w and 0 <= jj < h:
					taken[jj * w + ii] = True

	spots = []
	for gj in range(0, h, SPACING // 2):
		for gi in range(0, w, SPACING // 2):
			ji = gi + int(dm._hash(gi, gj, 17) * SPACING // 2)
			jj = gj + int(dm._hash(gi, gj, 19) * SPACING // 2)
			if ji < w and jj < h:
				spots.append((ji, jj))
	# Bottom rows last, so nearer glyphs overlap further ones as a picture would.
	for pass_kind in ("ridge", "scatter"):
		for i, j in sorted(spots, key=lambda s: s[1]):
			k = j * w + i
			if sea[k] or taken[k]:
				continue
			b = biome_of(owner[k])
			roll = dm._hash(i, j, 23 if pass_kind == "ridge" else 29)
			glyph = None
			if pass_kind == "ridge":
				if ridge[k] >= RIDGE_MOUNTAINS and roll < 0.85:
					glyph = "mountain" if ridge[k] > 0.6 and roll < 0.7 else "peak"
				elif owner[k] == "" and roll < 0.6:
					glyph = "peak"
			else:
				if (i // (SPACING // 2) + j // (SPACING // 2)) % 2:
					continue
				for name, chance in SCATTER.get(b, []):
					if roll < chance:
						glyph = name
						break
					roll -= chance
			if glyph == "mountain" and not fits(GLYPHS[glyph], i, j):
				glyph = "peak"
			if glyph and fits(GLYPHS[glyph], i, j):
				stamp(GLYPHS[glyph], i, j, glyph_colors(b))

	# Old paper: a darker, foxed edge.
	for k in range(w * h):
		i, j = k % w, k // w
		edge = min(i, j, w - 1 - i, h - 1 - j)
		if edge < 24:
			put(i, j, PAPER_DARK if edge > 3 else INK, (1 - edge / 24) ** 2 * 0.7 if edge > 3 else 0.6)

	os.makedirs(PICTURES, exist_ok=True)
	os.makedirs(DATA, exist_ok=True)
	dm.write_png(os.path.join(PICTURES, continent + ".png"), w, h, pixels)
	loops = dm.outline_loops(dict(land, owner=grouped))
	ox, oz = dm.OFFSETS[continent]
	data = {"continent": plan["continents"][continent]["name"], "key": continent,
		"bounds": [x0, z0, w * YARDS, h * YARDS], "yards": YARDS, "offset": [ox, oz], "zones": [], "waters": []}
	for k, z in zones.items():
		if k in groups:
			continue
		zl = loops.get(k, [])
		data["zones"].append({"key": k, "name": z["name"], "levels": z["levels"], "faction": z["faction"],
			"parts": [zones[m]["name"] for m, g in groups.items() if g == k],
			"kind": z["kind"], "planned": k not in dm.BUILT, "middle": [round(v) for v in dm.middle(z)],
			"size": min(z["rect"][2] - z["rect"][0], z["rect"][3] - z["rect"][1]),
			"loops": [[round(v) for p in loop for v in p] for loop in zl],
			"holes": [dm.is_hole(loop) for loop in zl]})
	for name, x, z, turn in SEAS[continent]:
		data["waters"].append({"name": name, "x": x, "z": z, "turn": turn, "sea": True})
	for f in land["features"]:
		if f["name"]:
			data["waters"].append({"name": f["name"], "x": round(f["label"][0]),
				"z": round(f["label"][1] + (260 if f["kind"] == "isle" else 0)), "turn": 0, "sea": False})
	# Where world points fall on the map: the plan's rects are world yards, the
	# map bends them, so each world point's map point is the bend undone.
	wx0 = int((x0 - ox) // PLACE_STEP) * PLACE_STEP
	wz0 = int((z0 - oz) // PLACE_STEP) * PLACE_STEP
	cols = int(w * YARDS // PLACE_STEP) + 2
	rows = int(h * YARDS // PLACE_STEP) + 2
	points = []
	for r in range(rows):
		for c in range(cols):
			mx, mz = dm.unwarp(wx0 + c * PLACE_STEP + ox, wz0 + r * PLACE_STEP + oz)
			points += [round(mx), round(mz)]
	data["place"] = {"x0": wx0, "z0": wz0, "step": PLACE_STEP, "cols": cols, "rows": rows, "points": points}
	with open(os.path.join(DATA, continent + ".json"), "w", encoding="utf-8") as f:
		json.dump(data, f, separators=(",", ":"))
	print(continent, "%dx%d px" % (w, h))


if __name__ == "__main__":
	for c in sys.argv[1:] or ["aldmark", "kareth"]:
		draw(c)
