"""Draws the world map concept from the world plan (docs/world/zones.json):
both continents side by side in one sea, Kareth to the west and Aldmark to the
east, as a pixel-art picture (docs/world/map.png, MAP_YARDS yards a pixel)
and a page over it (docs/world/map.html) with every zone's name and levels,
the roads and passes between zones, capitals, starting valleys, dungeons and
raids, and the ships, airships and tram, each zone's plan on hover.

The land is the plan's rectangles bent by smooth noise (WARP: every zone's
borders and coasts wander, though each stays one piece and keeps the
neighbours the plan gives it), grown by a ragged coast (COAST_MARGIN yards,
give or take COAST_WOBBLE), then shaped by hand: COAST's capes and isles add
land, its bays and inlets take it away. Zones that share no edge with the rest
of their continent (Eldergrove Isle) stay islands across a channel. Every zone
border shared with another is a ridge of the edge mountains, opened by a pass
in the middle where the plan links the two; ground the plan leaves to no zone
inside the land is uncharted highland. Ships find their way round the coasts.

Pure Python (no numpy or PIL). Run after changing the plan:

    python tools/world/plan_world.py
    python tools/world/draw_map.py
"""
import heapq
import json
import math
import os
import struct
import zlib

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(ROOT, "docs", "world")

MAP_YARDS = 20          # yards a pixel
COAST_MARGIN = 230      # how far land runs past the zones at the coast
COAST_WOBBLE = 420      # give or take, by noise: headlands out, bays in
COAST_BITE = 220        # the most a bay cuts into a zone at the coast
WARP = 420              # how far zone borders and coasts bend from the plan's rectangles
WARP_SCALE = 1250       # yards across one bend
WARP_FINE = 150         # smaller bends over those
WARP_FINE_SCALE = 420
FEATURE_WOBBLE = 0.35   # how ragged the drawn capes, isles and bays are, of their size
HUB_KEEP = 260          # bays and inlets never cut this near a zone's middle
CHANNEL = 160           # the least sea between two landmasses
SEA_AROUND = 1100        # sea round the whole map
RIDGE_WIDTH = 150       # yards either side of a zone edge the ridge spans
PASS_WIDTH = 140        # how wide a pass opens the ridge
SEED = 7

# Where each continent's world is laid on the map (its world yards plus this):
# Kareth to the west, Aldmark to the east, as the classic world had them.
OFFSETS = {"kareth": (-7600, 300), "aldmark": (0, 0)}

# Zones already in the game (scenes/levels/...).
BUILT = {"ashford_vale", "harrowfield", "frosthollow", "highpeak", "gravesend", "duskmoor",
	"mossglen", "eldergrove", "emberhollow", "redsand", "sunfold", "tallgrass"}

# The look of each zone's land.
BIOMES = {
	"ashford_vale": "farm", "harrowfield": "farm", "aldgate": "farm", "dunmarch": "fields",
	"redcrag": "red_hills", "gloamwood": "dark_forest", "frosthollow": "snow", "highpeak": "snow",
	"anvilhold": "snow", "brannoch": "hills", "gravesend": "dead", "duskmoor": "dead",
	"ossuary": "dead", "ashpine": "grey_pine", "greymire": "swamp", "hallowbrook": "hills",
	"wolfcrag": "snow", "carrow": "downs", "wildreaches": "forest", "withering": "plague",
	"blightmarch": "blight", "cinderreach": "volcanic", "slagdeep": "volcanic",
	"ochre_waste": "badlands", "sorrowmire": "swamp", "hollowpass": "dead", "scar": "blasted",
	"thornwild": "jungle",
	"mossglen": "elf", "eldergrove": "elf", "silverbough": "elf", "moonshore": "moon",
	"emberhollow": "red", "redsand": "red", "ironmaw": "red", "sunfold": "plains",
	"tallgrass": "plains", "windspire": "plains", "steppe": "savanna", "cragspire": "peaks",
	"dimwood": "twilight", "hundred_spires": "canyon", "bonewind": "waste", "fogmarsh": "swamp",
	"wyldwood": "jungle", "glass_dunes": "desert", "crater": "crater", "hiveland": "hive",
	"shattered_coast": "autumn", "rotwood": "fel", "starfall": "moon", "rimefrost": "snow",
}

# Ground colour, ridge colour, beach colour and roughness of each land.
LANDS = {
	"farm": ((108, 156, 72), (128, 120, 104), (214, 198, 140), 0.5),
	"fields": ((176, 164, 88), (140, 120, 92), (222, 206, 150), 0.4),
	"hills": ((96, 148, 76), (128, 118, 98), (214, 198, 140), 0.8),
	"downs": ((150, 158, 92), (130, 124, 104), (214, 198, 140), 0.7),
	"forest": ((60, 118, 60), (110, 110, 96), (204, 190, 136), 0.7),
	"dark_forest": ((46, 70, 52), (84, 84, 84), (150, 140, 110), 0.6),
	"grey_pine": ((70, 92, 78), (110, 112, 112), (170, 164, 140), 0.7),
	"jungle": ((40, 120, 52), (90, 104, 76), (220, 204, 140), 0.8),
	"snow": ((226, 234, 240), (150, 156, 170), (190, 196, 206), 1.0),
	"peaks": ((150, 130, 104), (196, 196, 204), (200, 186, 150), 1.2),
	"dead": ((112, 108, 84), (96, 92, 92), (150, 142, 120), 0.5),
	"plague": ((150, 146, 76), (110, 100, 90), (170, 160, 120), 0.5),
	"blight": ((100, 82, 92), (84, 72, 80), (140, 124, 120), 0.6),
	"swamp": ((78, 104, 72), (96, 100, 84), (120, 120, 90), 0.3),
	"red_hills": ((170, 96, 64), (130, 90, 76), (214, 170, 128), 0.9),
	"red": ((186, 92, 56), (132, 74, 56), (226, 180, 126), 0.8),
	"badlands": ((196, 136, 72), (150, 100, 70), (226, 190, 130), 1.0),
	"volcanic": ((70, 56, 54), (150, 60, 36), (110, 90, 80), 1.1),
	"blasted": ((150, 66, 52), (100, 54, 50), (180, 120, 96), 0.8),
	"elf": ((70, 132, 120), (120, 130, 150), (196, 206, 196), 0.6),
	"moon": ((64, 96, 120), (110, 116, 140), (176, 186, 196), 0.6),
	"twilight": ((52, 104, 100), (100, 108, 120), (170, 180, 170), 0.6),
	"plains": ((168, 176, 84), (160, 128, 90), (220, 204, 140), 0.4),
	"savanna": ((200, 176, 96), (160, 128, 90), (226, 206, 150), 0.4),
	"canyon": ((196, 150, 104), (168, 116, 84), (226, 200, 150), 1.2),
	"waste": ((150, 140, 124), (120, 112, 104), (190, 180, 160), 0.6),
	"desert": ((228, 196, 124), (196, 156, 100), (240, 216, 156), 0.6),
	"crater": ((70, 140, 70), (120, 100, 80), (200, 190, 130), 1.0),
	"hive": ((214, 186, 120), (170, 140, 96), (236, 210, 150), 0.5),
	"autumn": ((190, 120, 56), (130, 110, 100), (220, 200, 150), 0.6),
	"fel": ((70, 90, 52), (96, 80, 100), (150, 150, 110), 0.6),
}
HIGHLAND = ((118, 110, 100), (150, 144, 136), (180, 170, 150), 1.4)

SEA_SHALLOW = (88, 150, 170)
SEA_MID = (52, 104, 140)
SEA_DEEP = (34, 66, 108)
FOAM = (208, 228, 228)

# Proposed names for the waters, map yards. Concept only: rename freely.
SEAS = [
	("The Sundered Sea", -2950, -400, 1.6),
	("The Mistward Ocean", -12000, -3200, 1.2),
	("The Eastern Deep", 4600, -1000, 1.2),
	("The Corsair Straits", -3000, 3700, 0.9),
	("Saltgate Bay", -1800, -1900, 0.75),
	("The Elderbough Sound", -9600, -3200, 0.7),
]

# The coasts as designed, over the noise: capes and isles add land, bays and
# inlets take it away. Points are in the continent's own world yards (as the
# plan's rects), "map" ones in map yards. A name puts a label on the map.
#   ("cape", where, name, [points], width at the root, width at the tip)
#   ("isle", where, name, (x, z), radius)
#   ("bay", where, name, (x, z), radius across, radius down)
#   ("inlet", where, name, [points], width)
COAST = [
	# Kareth.
	("isle", "kareth", "The Shards", (2330, -3330), 170),
	("isle", "kareth", None, (2560, -2980), 120),
	("isle", "kareth", None, (2260, -2720), 90),
	("isle", "kareth", None, (2700, -3420), 70),
	("inlet", "kareth", None, [(2150, -2560), (1750, -2700), (1550, -2650)], 120),
	("inlet", "kareth", None, [(2150, -3600), (1800, -3350)], 110),
	("isle", "kareth", "Tidebone Isles", (3080, -1720), 120),
	("isle", "kareth", None, (3190, -1470), 85),
	("bay", "kareth", "Fogmarsh Bay", (2760, -620), 420, 320),
	("isle", "kareth", "Gull Isle", (2840, -560), 120),
	("cape", "kareth", "Cape of Sands", [(2300, 2900), (2800, 3350), (3050, 3800)], 520, 200),
	("bay", "kareth", None, (1900, 3650), 360, 260),
	("isle", "kareth", "Featherfall Isle", (-3650, 1050), 220),
	("cape", "kareth", None, [(-2900, 1700), (-3350, 2000)], 420, 180),
	("bay", "kareth", "Bonewind Bight", (-3150, -800), 340, 420),
	("cape", "kareth", None, [(-1600, 3100), (-1900, 3600)], 460, 180),
	("isle", "kareth", None, (-600, 3700), 110),
	("inlet", "kareth", None, [(950, -5500), (1000, -5050)], 120),
	("inlet", "kareth", None, [(1450, -5450), (1380, -5000), (1250, -4900)], 100),
	("cape", "kareth", "Frostfang Point", [(1700, -4900), (2200, -5250), (2400, -5550)], 440, 160),
	("bay", "kareth", None, (-1350, -2050), 260, 300),
	("cape", "kareth", None, [(-1000, -4200), (-1350, -4700)], 380, 150),
	# Aldmark.
	("cape", "aldmark", "Gullhook Point", [(-700, 3600), (-850, 4200), (-700, 4650)], 560, 220),
	("isle", "aldmark", "Corsair Isles", (420, 4250), 170),
	("isle", "aldmark", None, (720, 4050), 100),
	("isle", "aldmark", None, (-2050, 3300), 140),
	("bay", "aldmark", None, (-1350, 4000), 320, 280),
	("cape", "aldmark", "Westwatch Point", [(-1550, 1900), (-2100, 2150)], 400, 160),
	("bay", "aldmark", "Aldgate Harbour", (-1460, 560), 240, 200),
	("bay", "aldmark", None, (-1900, 1250), 260, 300),
	("isle", "aldmark", "Highvale Isles", (3350, -3380), 160),
	("isle", "aldmark", None, (3180, -2900), 100),
	("isle", "aldmark", None, (3500, -3050), 70),
	("cape", "aldmark", None, [(1900, -5200), (2450, -5600)], 440, 160),
	("bay", "aldmark", "The Blighted Firth", (-150, -5760), 340, 300),
	("isle", "aldmark", None, (-3050, -4700), 130),
	("isle", "aldmark", None, (-3150, -3850), 100),
	("cape", "aldmark", None, [(2100, 2900), (2600, 3350)], 420, 160),
	("bay", "aldmark", None, (1980, 1700), 300, 360),
	("inlet", "aldmark", None, [(3000, -950), (2600, -1050), (2400, -900)], 120),
	("cape", "aldmark", None, [(-2200, -3000), (-2800, -3150)], 400, 150),
	# Out at sea.
	("isle", "map", "The Drowned Isles", (-2900, 1700), 150),
	("isle", "map", None, (-2650, 1950), 90),
	("isle", "map", None, (-3150, 2000), 70),
]


# ---------------------------------------------------------------- noise

def _hash(ix, iz, seed):
	n = (ix * 374761393 + iz * 668265263 + seed * 1442695041) & 0xFFFFFFFF
	n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
	return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def _value(x, z, seed):
	ix, iz = math.floor(x), math.floor(z)
	fx, fz = x - ix, z - iz
	fx = fx * fx * (3 - 2 * fx)
	fz = fz * fz * (3 - 2 * fz)
	a = _hash(ix, iz, seed)
	b = _hash(ix + 1, iz, seed)
	c = _hash(ix, iz + 1, seed)
	d = _hash(ix + 1, iz + 1, seed)
	return (a + (b - a) * fx) + ((c + (d - c) * fx) - (a + (b - a) * fx)) * fz


def fbm(x, z, scale, seed, octaves=3):
	total, amp, norm = 0.0, 1.0, 0.0
	for o in range(octaves):
		total += _value(x / scale, z / scale, seed + o * 31) * amp
		norm += amp
		amp *= 0.5
		scale *= 0.5
	return total / norm


# ---------------------------------------------------------------- the plan

def load_plan():
	with open(os.path.join(OUT_DIR, "zones.json"), encoding="utf-8") as f:
		return json.load(f)


def shared_edge(a, b):
	"""The segment two rectangles share, or None."""
	ax0, az0, ax1, az1 = a
	bx0, bz0, bx1, bz1 = b
	for x in (ax0, ax1):
		if x in (bx0, bx1):
			lo, hi = max(az0, bz0), min(az1, bz1)
			if hi > lo:
				return ((x, lo), (x, hi))
	for z in (az0, az1):
		if z in (bz0, bz1):
			lo, hi = max(ax0, bx0), min(ax1, bx1)
			if hi > lo:
				return ((lo, z), (hi, z))
	return None


def build_zones(plan):
	zones = {}
	for ck, cont in plan["continents"].items():
		ox, oz = OFFSETS[ck]
		for zk, z in cont["zones"].items():
			x0, z0, x1, z1 = z["rect"]
			zones[zk] = dict(z, key=zk, continent=ck, rect=(x0 + ox, z0 + oz, x1 + ox, z1 + oz))
	# Edges, and landmasses: zones joined by shared edges.
	edges = []
	keys = list(zones)
	parent = {k: k for k in keys}

	def find(k):
		while parent[k] != k:
			parent[k] = parent[parent[k]]
			k = parent[k]
		return k

	for i, a in enumerate(keys):
		for b in keys[i + 1:]:
			if zones[a]["continent"] != zones[b]["continent"]:
				continue
			seg = shared_edge(zones[a]["rect"], zones[b]["rect"])
			if seg:
				linked = b in zones[a]["links"]
				edges.append({"a": a, "b": b, "seg": seg, "linked": linked})
				parent[find(a)] = find(b)
	for k in keys:
		zones[k]["mass"] = find(k)
	return zones, edges


# ---------------------------------------------------------------- the land

def rect_distance(px, pz, r):
	dx = max(r[0] - px, 0.0, px - r[2])
	dz = max(r[1] - pz, 0.0, pz - r[3])
	return math.hypot(dx, dz)


def segment_distance(px, pz, seg):
	(ax, az), (bx, bz) = seg
	vx, vz = bx - ax, bz - az
	t = max(0.0, min(1.0, ((px - ax) * vx + (pz - az) * vz) / (vx * vx + vz * vz)))
	cx, cz = ax + vx * t, az + vz * t
	return math.hypot(px - cx, pz - cz), t


def coast_depth(px, pz, zone, cand):
	"""How far in from the coast a point inside a zone lies: its distance to
	the nearest edge of the zone not shared with a neighbour."""
	x0, z0, x1, z1 = zone["rect"]
	best = 1e9
	for d, probe in ((px - x0, (x0 - 1, pz)), (x1 - px, (x1 + 1, pz)), (pz - z0, (px, z0 - 1)), (z1 - pz, (px, z1 + 1))):
		if d >= best:
			continue
		if not any(z is not zone and rect_distance(probe[0], probe[1], z["rect"]) == 0.0 for z in cand):
			best = d
	return best


def bounds(zones):
	x0 = min(z["rect"][0] for z in zones.values()) - SEA_AROUND
	z0 = min(z["rect"][1] for z in zones.values()) - SEA_AROUND
	x1 = max(z["rect"][2] for z in zones.values()) + SEA_AROUND
	z1 = max(z["rect"][3] for z in zones.values()) + SEA_AROUND
	return x0, z0, x1, z1


def make_buckets(items, box_of, reach, x0, z0, size):
	buckets = {}
	for item in items:
		bx0, bz0, bx1, bz1 = box_of(item)
		for i in range(int((bx0 - reach - x0) // size), int((bx1 + reach - x0) // size) + 1):
			for j in range(int((bz0 - reach - z0) // size), int((bz1 + reach - z0) // size) + 1):
				buckets.setdefault((i, j), []).append(item)
	return buckets


def warp(px, pz):
	"""Where a map point falls on the plan: bent by smooth noise, so zone
	borders and coasts wander instead of running straight. The bend changes
	slowly enough that every zone stays one piece."""
	qx = px + WARP * (fbm(px, pz, WARP_SCALE, SEED + 21, 2) * 2 - 1) \
		+ WARP_FINE * (fbm(px, pz, WARP_FINE_SCALE, SEED + 23, 2) * 2 - 1)
	qz = pz + WARP * (fbm(px, pz, WARP_SCALE, SEED + 22, 2) * 2 - 1) \
		+ WARP_FINE * (fbm(px, pz, WARP_FINE_SCALE, SEED + 24, 2) * 2 - 1)
	return qx, qz


def unwarp(tx, tz):
	"""The map point that falls on a point of the plan."""
	px, pz = tx, tz
	for _ in range(40):
		qx, qz = warp(px, pz)
		px, pz = px + (tx - qx) * 0.7, pz + (tz - qz) * 0.7
	return px, pz


def coast_features():
	"""The designed coast in map yards: (kind, name, shape...) with a box."""
	out = []
	for f in COAST:
		kind, where, name = f[0], f[1], f[2]
		ox, oz = (0, 0) if where == "map" else OFFSETS[where]
		if kind in ("cape", "inlet"):
			pts = [(x + ox, z + oz) for x, z in f[3]]
			w0 = f[4]
			w1 = f[5] if kind == "cape" else f[4]
			reach = max(w0, w1) * (1 + FEATURE_WOBBLE)
			box = (min(p[0] for p in pts) - reach, min(p[1] for p in pts) - reach,
				max(p[0] for p in pts) + reach, max(p[1] for p in pts) + reach)
			total = sum(math.dist(pts[n], pts[n + 1]) for n in range(len(pts) - 1))
			label = pts[-1] if kind == "cape" else pts[len(pts) // 2]
			out.append({"kind": kind, "name": name, "where": where, "pts": pts, "w0": w0, "w1": w1,
				"length": total, "box": box, "label": label})
		else:
			cx, cz = f[3][0] + ox, f[3][1] + oz
			rx = f[4]
			rz = f[5] if kind == "bay" else f[4]
			reach = max(rx, rz) * (1 + FEATURE_WOBBLE)
			out.append({"kind": kind, "name": name, "where": where, "c": (cx, cz), "rx": rx, "rz": rz,
				"box": (cx - reach, cz - reach, cx + reach, cz + reach), "label": (cx, cz)})
	return out


def in_feature(px, pz, f):
	"""Whether a map point is inside a designed coast feature, ragged by noise."""
	size = max(f["rx"], f["rz"]) if "c" in f else max(f["w0"], f["w1"])
	wob = 1 + FEATURE_WOBBLE * (fbm(px, pz, size * 0.9, SEED + 41) * 1.4 + fbm(px, pz, 120, SEED + 43) * 0.6 - 1)
	if "c" in f:
		dx = (px - f["c"][0]) / f["rx"]
		dz = (pz - f["c"][1]) / f["rz"]
		return dx * dx + dz * dz < wob * wob
	pts = f["pts"]
	run = 0.0
	for n in range(len(pts) - 1):
		seg = (pts[n], pts[n + 1])
		d, t = segment_distance(px, pz, seg)
		length = math.dist(*seg)
		along = (run + t * length) / max(1.0, f["length"])
		width = f["w0"] + (f["w1"] - f["w0"]) * along
		if d < width * 0.5 * wob:
			return True
		run += length
	return False


def build_land(zones, edges):
	x0, z0, x1, z1 = bounds(zones)
	w = int((x1 - x0) // MAP_YARDS)
	h = int((z1 - z0) // MAP_YARDS)
	bsize = 400
	reach = COAST_MARGIN + COAST_WOBBLE + CHANNEL
	zbuckets = make_buckets(list(zones.values()), lambda z: z["rect"], reach, x0, z0, bsize)
	ebuckets = make_buckets(edges, lambda e: (min(e["seg"][0][0], e["seg"][1][0]), min(e["seg"][0][1], e["seg"][1][1]),
		max(e["seg"][0][0], e["seg"][1][0]), max(e["seg"][0][1], e["seg"][1][1])), RIDGE_WIDTH, x0, z0, bsize)
	features = coast_features()
	fbuckets = make_buckets(features, lambda f: f["box"], 0, x0, z0, bsize)
	middles = [unwarp(*center(z)) for z in zones.values()]
	owner = [None] * (w * h)     # zone key of land, "" for unowned, "isle:<land>" for isles of no zone
	inside = [False] * (w * h)   # on a zone of the plan
	ridge = [0.0] * (w * h)
	lake = [False] * (w * h)     # cut by a bay or inlet
	for j in range(h):
		pz = z0 + (j + 0.5) * MAP_YARDS
		for i in range(w):
			px = x0 + (i + 0.5) * MAP_YARDS
			k = j * w + i
			qx, qz = warp(px, pz)
			cell = (int((qx - x0) // bsize), int((qz - z0) // bsize))
			cand = zbuckets.get(cell)
			best, d1 = None, 1e9
			if cand:
				mass1, d2 = None, 1e9
				for z in cand:
					d = rect_distance(qx, qz, z["rect"])
					if d < d1:
						if mass1 is not None and z["mass"] != mass1:
							d2 = min(d2, d1)
						best, d1, mass1 = z, d, z["mass"]
					elif z["mass"] != mass1:
						d2 = min(d2, d)
				margin = COAST_MARGIN + COAST_WOBBLE * ((fbm(px, pz, 2600, SEED) * 0.5 + fbm(px, pz, 600, SEED + 2) * 0.5) * 2 - 1)
				if d1 == 0.0:
					inside[k] = True
					# A bay may bite in from the coast, never across a zone.
					depth = coast_depth(qx, qz, best, cand)
					if margin >= 0 or depth > min(COAST_BITE, -margin):
						owner[k] = best["key"]
				elif d1 < margin and d2 - d1 > CHANNEL:
					owner[k] = best["key"]
			# The designed coast: bays and inlets cut, then capes and isles add.
			fs = fbuckets.get((int((px - x0) // bsize), int((pz - z0) // bsize)), [])
			if owner[k] and any(f["kind"] in ("bay", "inlet") and in_feature(px, pz, f) for f in fs):
				if all(math.hypot(px - mx, pz - mz) > HUB_KEEP for mx, mz in middles):
					owner[k] = None
					inside[k] = False
					lake[k] = True
			if not owner[k]:
				for f in fs:
					if f["kind"] in ("cape", "isle") and in_feature(px, pz, f):
						if best is not None and f["where"] != "map" and best["continent"] == f["where"] and d1 < 1800:
							owner[k] = best["key"]
						else:
							owner[k] = "isle:waste"
						lake[k] = False
						break
			if owner[k] and inside[k]:
				for e in ebuckets.get(cell, []):
					d, t = segment_distance(qx, qz, e["seg"])
					if d >= RIDGE_WIDTH:
						continue
					r = (1 - d / RIDGE_WIDTH) ** 1.5
					if e["linked"]:
						length = math.dist(e["seg"][0], e["seg"][1])
						along = abs(t - 0.5) * length
						r *= min(1.0, max(0.0, (along - PASS_WIDTH * 0.5) / PASS_WIDTH))
					ridge[k] = max(ridge[k], r)
	tidy_zones(owner, w, h)
	# Water: sea is what's reachable from the map's edge; land the plan
	# gives no zone, and holes inside the land, are highland, unless a bay
	# or inlet cut them (a lake).
	sea = [False] * (w * h)
	stack = [k for k in range(w)] + [(h - 1) * w + k for k in range(w)] \
		+ [j * w for j in range(h)] + [j * w + w - 1 for j in range(h)]
	while stack:
		k = stack.pop()
		if sea[k] or owner[k]:
			continue
		sea[k] = True
		i, j = k % w, k // w
		if i > 0: stack.append(k - 1)
		if i < w - 1: stack.append(k + 1)
		if j > 0: stack.append(k - w)
		if j < h - 1: stack.append(k + w)
	for k in range(w * h):
		if not sea[k] and not owner[k]:
			if lake[k]:
				sea[k] = True
			else:
				owner[k] = ""
	return {"x0": x0, "z0": z0, "w": w, "h": h, "owner": owner, "inside": inside,
		"ridge": ridge, "sea": sea, "features": features}


def tidy_zones(owner, w, h):
	"""Gives a zone's stray scraps (pieces cut off from its main ground) to
	the zone round them, so every zone is one piece."""
	seen = [False] * (w * h)
	pieces = {}
	for k in range(w * h):
		z = owner[k]
		if seen[k] or not z or z.startswith("isle:"):
			continue
		piece, stack = [], [k]
		seen[k] = True
		while stack:
			c = stack.pop()
			piece.append(c)
			i, j = c % w, c // w
			for n, ok in ((c - 1, i > 0), (c + 1, i < w - 1), (c - w, j > 0), (c + w, j < h - 1)):
				if ok and not seen[n] and owner[n] == z:
					seen[n] = True
					stack.append(n)
		pieces.setdefault(z, []).append(piece)
	for z, ps in pieces.items():
		ps.sort(key=len, reverse=True)
		for piece in ps[1:]:
			# Islands of a zone off its coast stay its own.
			counts = {}
			coast = False
			for c in piece:
				i, j = c % w, c // w
				for n, ok in ((c - 1, i > 0), (c + 1, i < w - 1), (c - w, j > 0), (c + w, j < h - 1)):
					if not ok:
						continue
					o = owner[n]
					if o is None:
						coast = True
					elif o != z:
						counts[o] = counts.get(o, 0) + 1
			if not counts or coast and len(piece) > 12:
				continue
			other = max(counts, key=counts.get)
			for c in piece:
				owner[c] = other


def sea_depth(land):
	w, h, sea = land["w"], land["h"], land["sea"]
	far = [1 << 30] * (w * h)
	queue = []
	for k in range(w * h):
		if not sea[k]:
			far[k] = 0
			queue.append(k)
	head = 0
	while head < len(queue):
		k = queue[head]
		head += 1
		i, j = k % w, k // w
		for n, ok in ((k - 1, i > 0), (k + 1, i < w - 1), (k - w, j > 0), (k + w, j < h - 1)):
			if ok and far[n] > far[k] + 1:
				far[n] = far[k] + 1
				queue.append(n)
	return far


# ---------------------------------------------------------------- painting

def clamp(v):
	return max(0, min(255, int(v)))


def mix(a, b, t):
	return tuple(a[n] + (b[n] - a[n]) * t for n in range(3))


def land_of(owner):
	if owner == "":
		return HIGHLAND
	if owner.startswith("isle:"):
		return LANDS[owner[5:]]
	return LANDS[BIOMES[owner]]


def paint(land, zones):
	w, h = land["w"], land["h"]
	x0, z0 = land["x0"], land["z0"]
	owner, ridge, sea = land["owner"], land["ridge"], land["sea"]
	far = sea_depth(land)
	height = [0.0] * (w * h)
	for k in range(w * h):
		if sea[k]:
			continue
		i, j = k % w, k // w
		px, pz = x0 + i * MAP_YARDS, z0 + j * MAP_YARDS
		z = owner[k]
		rough = land_of(z)[3]
		hh = fbm(px, pz, 260, SEED + 5) * rough * 1.6 + ridge[k] * 4.0
		if z == "":
			hh += 3.0 + fbm(px, pz, 120, SEED + 9) * 2.5
		if far[k] == 0:
			# Lower toward the shore.
			coast = min([far[n] for n in (k - 1, k + 1, k - w, k + w) if 0 <= n < w * h] or [9])
			hh *= 0.6 if coast <= 1 else 1.0
		height[k] = hh
	pixels = bytearray(w * h * 3)
	for k in range(w * h):
		i, j = k % w, k // w
		px, pz = x0 + i * MAP_YARDS, z0 + j * MAP_YARDS
		grain = _hash(i, j, SEED + 77)
		if sea[k]:
			d = far[k]
			if d <= 1:
				c = FOAM if d == 1 and grain > 0.25 else SEA_SHALLOW
			elif d < 8:
				c = mix(SEA_SHALLOW, SEA_MID, (d - 1) / 7)
			else:
				c = mix(SEA_MID, SEA_DEEP, min(1.0, (d - 8) / 30))
			# Little pixel waves out at sea.
			if d > 6 and _hash(i // 3, j, SEED + 3) > 0.985 and i % 3 != 0:
				c = mix(c, FOAM, 0.35)
			c = mix(c, (0, 0, 0), (grain - 0.5) * 0.04)
		else:
			z = owner[k]
			base, rock, beach, _ = land_of(z)
			c = base
			# Patches of lighter and darker ground.
			c = mix(c, (255, 255, 255), (fbm(px, pz, 300, SEED + 11) - 0.5) * 0.3)
			c = mix(c, rock, min(1.0, ridge[k] * 1.1))
			if ridge[k] > 0.75 and BIOMES.get(z, "") not in ("swamp",):
				c = mix(c, (236, 240, 244), (ridge[k] - 0.75) * 2.4)
			near_sea = any(0 <= n < w * h and sea[n] for n in (k - 1, k + 1, k - w, k + w, k - w - 1, k - w + 1, k + w - 1, k + w + 1))
			if near_sea and not land["inside"][k]:
				c = beach
			# Hillshade, light from the north-west.
			up = height[k - w - 1] if i > 0 and j > 0 else height[k]
			dn = height[k + w + 1] if i < w - 1 and j < h - 1 else height[k]
			shade = 1.0 + max(-0.45, min(0.45, (up - dn) * 0.22))
			c = tuple(v * shade for v in c)
			c = mix(c, (0, 0, 0), (grain - 0.5) * 0.08)
		pixels[k * 3] = clamp(c[0])
		pixels[k * 3 + 1] = clamp(c[1])
		pixels[k * 3 + 2] = clamp(c[2])
	# Zone borders: a dark pixel line where two zones' rectangles meet.
	for k in range(w * h):
		z = owner[k]
		if not z or not land["inside"][k]:
			continue
		i, j = k % w, k // w
		if i < w - 1 and land["inside"][k + 1] and owner[k + 1] and owner[k + 1] != z \
				or j < h - 1 and land["inside"][k + w] and owner[k + w] and owner[k + w] != z:
			for n in range(3):
				pixels[k * 3 + n] = clamp(pixels[k * 3 + n] * 0.62)
	return pixels


def write_png(path, w, h, rgb):
	raw = bytearray()
	for j in range(h):
		raw.append(0)
		raw += rgb[j * w * 3:(j + 1) * w * 3]

	def chunk(kind, data):
		c = struct.pack(">I", len(data)) + kind + data
		return c + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)

	with open(path, "wb") as f:
		f.write(b"\x89PNG\r\n\x1a\n")
		f.write(chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)))
		f.write(chunk(b"IDAT", zlib.compress(bytes(raw), 9)))
		f.write(chunk(b"IEND", b""))


# ---------------------------------------------------------------- routes

def coast_cells(land, zone_key):
	w, h = land["w"], land["h"]
	owner, sea = land["owner"], land["sea"]
	cells = []
	for k in range(w * h):
		if owner[k] == zone_key:
			i, j = k % w, k // w
			for n, ok in ((k - 1, i > 0), (k + 1, i < w - 1), (k - w, j > 0), (k + w, j < h - 1)):
				if ok and sea[n]:
					cells.append(n)
	return cells


def sea_route(land, a, b):
	"""Cells of the shortest way by sea from zone a's coast to zone b's,
	kept off the shore where it can be."""
	w, h, sea = land["w"], land["h"], land["sea"]
	far = land["far"]
	starts = set(coast_cells(land, a))
	goals = set(coast_cells(land, b))
	if not starts or not goals:
		return None
	dist = {k: 0.0 for k in starts}
	came = {}
	heap = [(0.0, k) for k in starts]
	heapq.heapify(heap)
	end = None
	while heap:
		d, k = heapq.heappop(heap)
		if d > dist.get(k, 1e18):
			continue
		if k in goals:
			end = k
			break
		i, j = k % w, k // w
		for di, dj, step in ((1, 0, 1), (-1, 0, 1), (0, 1, 1), (0, -1, 1), (1, 1, 1.414), (1, -1, 1.414), (-1, 1, 1.414), (-1, -1, 1.414)):
			ni, nj = i + di, j + dj
			if not (0 <= ni < w and 0 <= nj < h):
				continue
			n = nj * w + ni
			if not sea[n]:
				continue
			cost = step * (1.0 + (3.0 if far[n] < 4 else 0.0))
			nd = d + cost
			if nd < dist.get(n, 1e18):
				dist[n] = nd
				came[n] = k
				heapq.heappush(heap, (nd, n))
	if end is None:
		return None
	path = [end]
	while path[-1] in came:
		path.append(came[path[-1]])
	path.reverse()
	pts = [(land["x0"] + (k % w + 0.5) * MAP_YARDS, land["z0"] + (k // w + 0.5) * MAP_YARDS) for k in path]
	return simplify(smooth(pts, 6), 40)


def smooth(pts, passes):
	for _ in range(passes):
		pts = [pts[0]] + [((pts[n - 1][0] + pts[n][0] * 2 + pts[n + 1][0]) / 4,
			(pts[n - 1][1] + pts[n][1] * 2 + pts[n + 1][1]) / 4) for n in range(1, len(pts) - 1)] + [pts[-1]]
	return pts


def simplify(pts, step):
	out = [pts[0]]
	for p in pts[1:-1]:
		if math.dist(p, out[-1]) >= step:
			out.append(p)
	out.append(pts[-1])
	return out


# ---------------------------------------------------------------- the page

def center(z):
	r = z["rect"]
	return ((r[0] + r[2]) / 2, (r[1] + r[3]) / 2)


def middle(z):
	"""A zone's middle on the map: its rect's middle, bent as the land is."""
	return unwarp(*center(z))


def spot_in(z, n, seed):
	"""A seeded spot in a zone, away from its label in the middle."""
	r = z["rect"]
	a = _hash(n, seed, 41) * math.tau
	cx, cz = center(z)
	rx, rz = (r[2] - r[0]) * 0.3, (r[3] - r[1]) * 0.3
	return unwarp(cx + math.cos(a) * rx, cz + math.sin(a) * rz)


def roads(zones, edges):
	out = []
	for e in edges:
		if not e["linked"]:
			continue
		a, b = zones[e["a"]], zones[e["b"]]
		(sx, sz), (tx, tz) = e["seg"]
		mid = unwarp((sx + tx) / 2, (sz + tz) / 2)
		ma, mb = middle(a), middle(b)
		# Bend each half through a point of its own zone, so roads wind.
		qa = unwarp((center(a)[0] + (sx + tx) / 2) / 2, (center(a)[1] + (sz + tz) / 2) / 2)
		qb = unwarp((center(b)[0] + (sx + tx) / 2) / 2, (center(b)[1] + (sz + tz) / 2) / 2)
		out.append([ma, qa, mid, qb, mb])
	return out


def outline_loops(land):
	"""Each zone's outline following its pixels: the edges of its cells that
	face another zone, the sea or highland, joined into loops of corners in
	map yards. Outer loops run clockwise on the map (x right, z down), holes
	the other way."""
	w, h, owner = land["w"], land["h"], land["owner"]
	x0, z0 = land["x0"], land["z0"]
	edges = {}
	for k in range(w * h):
		z = owner[k]
		if not z or z.startswith("isle:"):
			continue
		i, j = k % w, k // w
		e = edges.setdefault(z, {})
		# Clockwise round the cell, only the sides facing out.
		if j == 0 or owner[k - w] != z:
			e.setdefault((i, j), []).append((i + 1, j))
		if i == w - 1 or owner[k + 1] != z:
			e.setdefault((i + 1, j), []).append((i + 1, j + 1))
		if j == h - 1 or owner[k + w] != z:
			e.setdefault((i + 1, j + 1), []).append((i, j + 1))
		if i == 0 or owner[k - 1] != z:
			e.setdefault((i, j + 1), []).append((i, j))
	out = {}
	for z, e in edges.items():
		loops = []
		while e:
			start = next(iter(e))
			loop = [start]
			at = start
			while True:
				nxt = e[at].pop()
				if not e[at]:
					del e[at]
				if nxt == start:
					break
				loop.append(nxt)
				at = nxt
			# Only the corners.
			pts = []
			for n, p in enumerate(loop):
				a, b = loop[n - 1], loop[(n + 1) % len(loop)]
				if (p[0] - a[0]) * (b[1] - p[1]) != (p[1] - a[1]) * (b[0] - p[0]):
					pts.append((x0 + p[0] * MAP_YARDS, z0 + p[1] * MAP_YARDS))
			loops.append(pts)
		out[z] = loops
	return out


def is_hole(loop):
	area = 0.0
	for n, (x, z) in enumerate(loop):
		x2, z2 = loop[(n + 1) % len(loop)]
		area += x * z2 - x2 * z
	return area < 0


def outlines(land):
	"""Each zone's outline as an SVG path in yards."""
	return {z: "".join("M" + " ".join("%d %d" % p for p in loop) + "Z" for loop in loops)
		for z, loops in outline_loops(land).items()}


def page(plan, zones, edges, land, routes):
	data = {
		"bounds": [land["x0"], land["z0"], land["w"] * MAP_YARDS, land["h"] * MAP_YARDS],
		"continents": [],
		"zones": [],
		"dungeons": [],
		"roads": roads(zones, edges),
		"routes": routes,
		"seas": SEAS,
		"features": [{"name": f["name"], "kind": f["kind"], "x": f["label"][0], "z": f["label"][1]}
			for f in land["features"] if f["name"]],
	}
	shapes = outlines(land)
	for ck, cont in plan["continents"].items():
		keys = [k for k, z in zones.items() if z["continent"] == ck]
		xs = [zones[k]["rect"][0] for k in keys] + [zones[k]["rect"][2] for k in keys]
		zs = [zones[k]["rect"][1] for k in keys]
		data["continents"].append({"name": cont["name"], "about": cont["about"],
			"x": (min(xs) + max(xs)) / 2, "z": min(zs) - 380})
	for k, z in zones.items():
		data["zones"].append({"key": k, "name": z["name"], "classic": z["classic"],
			"levels": z["levels"], "faction": z["faction"], "kind": z["kind"], "rect": z["rect"],
			"middle": middle(z), "outline": shapes.get(k, ""),
			"hub": z["hub"], "places": z["places"], "theme": z["theme"],
			"links": [zones[l]["name"] for l in z["links"]], "built": k in BUILT,
			"start": bool(z["levels"]) and z["levels"][0] == 1, "continent": z["continent"]})
	for n, d in enumerate(plan["dungeons"]):
		z = zones[d["zone"]]
		x, zz = spot_in(z, n, 3)
		data["dungeons"].append({"name": d["name"], "levels": d["levels"], "zone": z["name"],
			"classic": d["classic"], "x": x, "z": zz})
	with open(os.path.join(os.path.dirname(__file__), "map_page.html"), encoding="utf-8") as f:
		html = f.read()
	html = html.replace("/*DATA*/null", json.dumps(data))
	with open(os.path.join(OUT_DIR, "map.html"), "w", encoding="utf-8") as f:
		f.write(html)


def main():
	plan = load_plan()
	zones, edges = build_zones(plan)
	land = build_land(zones, edges)
	land["far"] = sea_depth(land)
	pixels = paint(land, zones)
	write_png(os.path.join(OUT_DIR, "map.png"), land["w"], land["h"], pixels)
	routes = []
	for r in plan["routes"]:
		a, b = zones[r["from"]], zones[r["to"]]
		path = None
		if r["kind"] == "ship":
			path = sea_route(land, r["from"], r["to"])
			if path is None:
				print("no sea route:", r["from"], "to", r["to"])
		if path is None:
			path = [middle(a), middle(b)]
		routes.append({"kind": r["kind"], "about": r["about"], "from": a["name"], "to": b["name"], "path": path})
	page(plan, zones, edges, land, routes)
	unowned = sum(1 for o in land["owner"] if o == "")
	print("map %dx%d px, %d highland px, %d edges (%d passes)" % (land["w"], land["h"], unowned,
		len(edges), sum(1 for e in edges if e["linked"])))


if __name__ == "__main__":
	main()
