"""The zone maps' parchment style (paint_zone_maps.py's default): aged
parchment, the land in its own colours shaded by height (Harrowfield's greens,
the snow lands' whites, the red lands' reds), inked ridges down steep slopes,
ranges of drawn peaks over the mountains, the game's own roads, and a burnt
edge. Round the zone, the zones it borders show where they lie, in the world
map's own shapes (export_zone_land's owners): built ones from their own
export, the rest in their land's colour over rolling hills, with the roads
going on into them; a capital (a city, not a zone of land) only as a city's
clearing where its road ends. A 6-12 zone's map holds its starting area
(the world plan's map groups) painted as its own land.

The picture is written in layers, stacked by the game in this order:
  <zone>.png             the ground (opaque): paper, land, water
  <zone>_ridges.png      inked ridges down steep slopes
  <zone>_mountains.png   the ranges of peaks
  <zone>_roads.png       the roads
  <zone>_edge.png        the burnt edge
and data/world_map/zones/<zone>.json says where the picture lies in world
yards, its layers, the places' markers (gold drawings made by the export's
windowed run, ZoneMarkers), and where the neighbours' names go.

Concept: docs/concepts/ui/zone_maps/ (parchment_*, markers/, layers/).
"""
import json
import math
import os
import random
import struct
import sys
import zlib

sys.path.insert(0, os.path.dirname(__file__))
import draw_map as dm  # noqa: E402
import export_zone_land as ez  # noqa: E402

PAPER = (200, 164, 98)
PAPER_DARK = (146, 106, 56)
PAPER_LIGHT = (222, 192, 132)
BURNT = (58, 34, 18)
# Harrowfield's greens (farm lands), low to high; other lands' come from their colour.
FARM_GREENS = ((58, 92, 30), (104, 138, 44), (168, 176, 78))
RIDGE_FACE = (128, 104, 46)
RIDGE_INK = (82, 58, 26)
RIDGE_LIGHT = (196, 190, 110)
WATER = (150, 166, 156)
WATER_DEEP = (124, 142, 138)
WATER_EDGE = (84, 74, 52)
ROAD = (214, 190, 130)
ROAD_EDGE = (112, 82, 44)
M_LIGHT = (226, 194, 128)
M_SHADE = (168, 126, 70)
M_INK = (104, 70, 36)

# The picture's pixels along its longer side, near enough (yards a pixel are
# rounded up to a quarter, at least MIN_YARDS).
PIXELS = 1050
MIN_YARDS = 1.5
# Yards of the neighbouring zones shown round the zone's own land: this share
# of its land's longer side, between MARGIN_LEAST and MARGIN_MOST.
MARGIN = 0.28
MARGIN_LEAST = 160
MARGIN_MOST = 320
# Pixels inside the land over which its colour comes in, and the blur that
# softens the edge between land and parchment (the fade runs about twice it).
SOFT = 16
# Pixels of bare parchment kept between the land and any peak's foot.
BUFFER = 10
# A neighbour's own edge mountains: this many yards deep, winding in and out.
NEIGHBOUR_RIDGE = 80
# How far a city map's roofs are faded toward the parchment.
ROOF_PAPER = 0.3
# Yards round a built capital's walls and roofs its 6-12 zone's map takes in.
CAPITAL_ROOM = 70
# The city's shape on that map (its glow when pointed at): gaps between its
# roofs and walls up to twice this many yards wide are filled in.
CITY_GAPS = 16
# A capital's clearing: this far past its pass, this wide.
CITY_IN = 230
CITY_RADIUS = 110
# Steep slopes get inked ridges; none this many pixels from the mountains.
STEEP = 0.38
EDGE_CLEAR = 10
# How much steeper a neighbour's slope must be than the zone's own to be inked.
NEIGHBOUR_STEEP = 1.7
# The peaks' grid in pixels (across, down) and how far a neighbour's take its land's colour.
PEAK_SPACING = (28, 13)
PEAK_TINT = 0.4
# Yards over which the world map's sea coast (in 10-yard steps) is rounded off.
SEA_ROUNDING = 14
# A marker named for the zone (its hub's, or a place of that name) shows on the
# zone's own map unless another marker is within this many yards.
HUB_NEAREST = 35
# A road's half-width in yards.
ROAD_WIDTH = 2.6

LAND = os.path.join(dm.ROOT, "data", "world", "zone_land")
_WORLD = {}


def png(path, w, h, px, alpha):
	ch = 4 if alpha else 3
	raw = b"".join(b"\x00" + bytes(dm.clamp(v) for p in px[j * w:(j + 1) * w] for v in p[:ch]) for j in range(h))

	def chunk(k, d):
		return struct.pack(">I", len(d)) + k + d + struct.pack(">I", zlib.crc32(k + d) & 0xffffffff)
	with open(path, "wb") as f:
		f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6 if alpha else 2, 0, 0, 0))
			+ chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


class Layer:
	"""A transparent layer: each pixel (r, g, b, a) or None, painted over itself."""

	def __init__(self, w, h):
		self.w, self.h = w, h
		self.p = [None] * (w * h)

	def put(self, x, y, col, a=1.0):
		x, y = int(x), int(y)
		if not (0 <= x < self.w and 0 <= y < self.h) or a <= 0:
			return
		k = y * self.w + x
		old = self.p[k]
		a = min(1.0, a)
		if old is None or a >= 1.0:
			self.p[k] = (col[0], col[1], col[2], a)
			return
		oa = old[3]
		na = a + oa * (1 - a)
		self.p[k] = tuple((col[i] * a + old[i] * oa * (1 - a)) / na for i in range(3)) + (na,)

	def rgba(self):
		return [(0, 0, 0, 0) if p is None else (p[0], p[1], p[2], p[3] * 255) for p in self.p]


def mountain(c, bx, by, half, height, rnd, ground_at, tint=None):
	"""A peak, solid all over: its colours shade into the ground's own colour
	there toward its foot, so it looks faded but nothing shows through it."""
	ax = bx + rnd.uniform(-0.25, 0.25) * half
	ay = by - height
	sx = bx + half * rnd.uniform(0.0, 0.35)

	def fade(y):
		t = (y - ay) / height
		return max(0.0, min(1.0, 1.0 - (t - 0.3) / 0.7)) ** 1.3

	for y in range(int(ay), int(by) + 1):
		t = (y + 0.5 - ay) / height
		if t < 0 or t > 1:
			continue
		a = fade(y)
		left = ax + (bx - half - ax) * t
		mid = ax + (sx - ax) * t
		right = ax + (bx + half - ax) * t
		for x in range(int(round(left)), int(round(right)) + 1):
			face = M_LIGHT if x < mid else M_SHADE
			if tint:
				face = dm.mix(face, tint if x >= mid else dm.mix(tint, (250, 236, 210), 0.45), PEAK_TINT)
			c.put(x, y, dm.mix(ground_at(x, y), face, a))

	def faded_line(p, q, alpha):
		n = int(max(abs(q[0] - p[0]), abs(q[1] - p[1]))) + 1
		for s_ in range(n + 1):
			t = s_ / n
			x, y = p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t
			a = alpha * fade(y)
			if a > 0.03:
				xi, yi = int(round(x)), int(round(y))
				under = c.p[yi * c.w + xi] if 0 <= xi < c.w and 0 <= yi < c.h else None
				base = under[:3] if under else ground_at(xi, yi)
				c.put(xi, yi, dm.mix(base, M_INK, a))

	faded_line((ax, ay), (bx - half, by), 0.9)
	faded_line((ax, ay), (bx + half, by), 0.9)
	faded_line((ax, ay), (sx, by), 0.45)
	for s_ in range(int(2 + half / 5)):
		t = rnd.uniform(0.15, 0.6)
		p = (ax + (bx + half - ax) * t, ay + (by - ay) * t)
		faded_line(p, (p[0] - half * 0.25, p[1] + height * 0.35), 0.5)


def blur(a, w, h, r):
	"""Two passes of a box blur r pixels wide each way."""
	n = w * h
	out = a[:]
	for _ in range(2):
		tmp = [0.0] * n
		for j in range(h):
			row = j * w
			acc = sum(a[row + min(w - 1, max(0, i))] for i in range(-r, r + 1))
			for i in range(w):
				tmp[row + i] = acc / (2 * r + 1)
				acc += a[row + min(w - 1, i + r + 1)] - a[row + max(0, i - r)]
		for i in range(w):
			acc = sum(tmp[min(h - 1, max(0, j)) * w + i] for j in range(-r, r + 1))
			for j in range(h):
				out[j * w + i] = acc / (2 * r + 1)
				acc += tmp[min(h - 1, j + r + 1) * w + i] - tmp[max(0, j - r) * w + i]
		a = out[:]
	return out


def ramp(v, a, b):
	t = max(0.0, min(1.0, (v - a) / (b - a)))
	return t * t * (3 - 2 * t)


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


def world_of(continent):
	"""The world map's land for a continent (its zones and land grid), once a run."""
	if continent not in _WORLD:
		_WORLD[continent] = ez.continent_land(continent)
	return _WORLD[continent]


def export_keys():
	"""Each built zone's plan key to its export key."""
	out = {}
	for f in os.listdir(LAND):
		if f.endswith(".json"):
			with open(os.path.join(LAND, f), encoding="utf-8") as g:
				out[json.load(g)["plan_key"]] = f[:-5]
	return out


def plan():
	with open(os.path.join(dm.ROOT, "docs", "world", "zones.json"), encoding="utf-8") as f:
		data = json.load(f)
	out = {}
	for cid, cont in data["continents"].items():
		for zid, zone in cont["zones"].items():
			out[zid] = dict(zone, continent=cid)
	return out


def palette(biome):
	"""A land's colours low, middle and high."""
	if biome in ("farm", "hills", "forest"):
		return FARM_GREENS
	base = dm.LANDS.get(biome, dm.LANDS["farm"])[0]
	return (dm.mix(base, (0, 0, 0), 0.32), base, dm.mix(base, (255, 244, 214), 0.32))


def link_road(pass_at, into, toward, canvas, wobble_seed, stop_at=None):
	"""A road from a pass into a neighbour: straight in through its ridge, then
	bending toward its middle, to the canvas's edge (or a capital's middle)."""
	pts = [pass_at]
	x, z = pass_at
	dx, dz = into
	for step in range(80):
		if step >= 5:
			tx, tz = toward[0] - x, toward[1] - z
			tl = math.hypot(tx, tz) or 1.0
			dx, dz = dx + (tx / tl - dx) * 0.12, dz + (tz / tl - dz) * 0.12
			bend = (dm.fbm(x, z, 120, wobble_seed) - 0.5) * 0.5
			dx, dz = dx - dz * bend, dz + dx * bend
			dl = math.hypot(dx, dz) or 1.0
			dx, dz = dx / dl, dz / dl
		x, z = x + dx * 20.0, z + dz * 20.0
		pts.append((x, z))
		if stop_at and math.hypot(x - stop_at[0], z - stop_at[1]) < 25:
			break
		if not (canvas[0] - 40 <= x <= canvas[2] + 40 and canvas[1] - 40 <= z <= canvas[3] + 40):
			break
	return pts


# How the ground's cobbles layer is painted, by the texture the zone draws in
# it (its export's "cobble_tex"): paving and sand pale, the steppe's scrub
# patches not at all (they're only darker grass).
COBBLES_PAINT = {"cobbles": (206, 196, 168), "sand": (206, 196, 168), "mud": (206, 196, 168),
	"ochre_dirt": (206, 196, 168), "dry_scrub": None}


def paint(key, read, pictures, data_dir):
	"""Paints zone `key` (an export key) in layers; read(key) gives an export."""
	head, src = read(key)
	keys = export_keys()
	plan_keys = {v: k for k, v in keys.items()}
	zones = plan()
	me = plan_keys[key]
	continent = zones[me]["continent"]
	names = {z["name"]: zid for zid, z in zones.items()}
	ofs = dm.OFFSETS[continent]

	# The group this zone heads, if any: its starting area painted as its own land.
	start = next((zid for zid, z in zones.items() if z.get("map_group") == me and z.get("map_part") == "start"), None)
	# And its capital, once built: its land and city drawn on this map too, as
	# on its own, the city opening the capital's map.
	capital = next((zid for zid, z in zones.items() if z.get("map_group") == me and z.get("map_part") == "capital"), None)
	if capital not in keys:
		capital = None
	mine = {zid for zid in (me, start, capital) if zid}
	# Whose buildings are drawn from above: a city's, on its own map and this one.
	cities = {me} if head.get("draw_buildings") else set()
	# The canvas: the zone's land with its neighbours round it, and its starting area.
	ox, oz = head["origin"]
	# The zone's own land (not the export's whole square of sea and highland).
	own = [k for k, c in enumerate(src) if c[1] == 1]
	lx0 = ox + min(k % head["cols"] for k in own) * head["yards"]
	lx1 = ox + (max(k % head["cols"] for k in own) + 1) * head["yards"]
	lz0 = oz + min(k // head["cols"] for k in own) * head["yards"]
	lz1 = oz + (max(k // head["cols"] for k in own) + 1) * head["yards"]
	margin = min(MARGIN_MOST, max(MARGIN_LEAST, max(lx1 - lx0, lz1 - lz0) * MARGIN))
	x0, z0, x1, z1 = lx0 - margin, lz0 - margin, lx1 + margin, lz1 + margin
	# Every built zone whose export overlaps the canvas lends its own land.
	lenders = []
	heads = {me: head}
	for zid, ekey in keys.items():
		if ekey == key or zones.get(zid, {}).get("continent") != continent:
			continue
		try:
			bh, bs = read(ekey)
		except OSError:
			continue
		bx0, bz0 = bh["origin"]
		bx1, bz1 = bx0 + bh["cols"] * bh["yards"], bz0 + bh["rows"] * bh["yards"]
		if zid == start:
			x0, z0, x1, z1 = min(x0, bx0 - 40), min(z0, bz0 - 40), max(x1, bx1 + 40), max(z1, bz1 + 40)
		if zid == capital:
			# Room for the whole city.
			if bh.get("draw_buildings"):
				cities.add(capital)
			built_on = [k for k, c in enumerate(bs) if c[10] in (1, 2) and (c[1] == 1 or c[2] == 1)]
			if built_on:
				cx = [bx0 + (k % bh["cols"]) * bh["yards"] for k in built_on]
				cz = [bz0 + (k // bh["cols"]) * bh["yards"] for k in built_on]
				x0, z0 = min(x0, min(cx) - CAPITAL_ROOM), min(z0, min(cz) - CAPITAL_ROOM)
				x1, z1 = max(x1, max(cx) + CAPITAL_ROOM), max(z1, max(cz) + CAPITAL_ROOM)
		heads[zid] = bh
		lenders.append((zid, bh, bs, (bx0, bz0, bx1, bz1)))
	yards = max(MIN_YARDS, math.ceil(max(x1 - x0, z1 - z0) / PIXELS * 4) / 4)
	w, h = int((x1 - x0) / yards), int((z1 - z0) / yards)
	n = w * h
	print("  %s: %dx%d at %.2f yards, lent land by %s" % (head["name"], w, h, yards, ", ".join(l_[0] for l_ in lenders) or "none"))

	def ours(c):
		"""Whether an export's cell is its zone's own: its land, or its sea's water."""
		return c is not None and (c[1] == 1 or (c[1] == 3 and c[2] == 1))

	# Each pixel's export cell and whose land it is (a plan key), from this
	# zone's export or a lender's.
	cells = [None] * n
	whose = [None] * n
	for k in range(n):
		x, z = x0 + (k % w + 0.5) * yards, z0 + (k // w + 0.5) * yards
		si, sj = int((x - ox) / head["yards"]), int((z - oz) / head["yards"])
		# An export's outermost cells are left out: they hold the edge of its sampling.
		got = src[sj * head["cols"] + si] if 0 < si < head["cols"] - 1 and 0 < sj < head["rows"] - 1 else None
		if ours(got):
			cells[k], whose[k] = got, me
			continue
		for zid, bh, bs, box in lenders:
			if box[0] <= x < box[2] and box[1] <= z < box[3]:
				bi, bj = int((x - box[0]) / bh["yards"]), int((z - box[1]) / bh["yards"])
				if not (0 < bi < bh["cols"] - 1 and 0 < bj < bh["rows"] - 1):
					continue
				c = bs[bj * bh["cols"] + bi]
				if ours(c):
					cells[k], whose[k] = c, zid
					break
	# Rock in small patches inside the lowland is lowland: only broad rock is mountains.
	rock = [bool(c and c[5] == 255 and c[2] != 1) for c in cells]
	for k in range(n):
		if rock[k]:
			i, j = k % w, k // w
			tot = cnt = 0
			for dj in range(-6, 7, 2):
				for di in range(-6, 7, 2):
					ii, jj = i + di, j + dj
					if 0 <= ii < w and 0 <= jj < h:
						tot += 1
						cc = cells[jj * w + ii]
						cnt += 1 if (cc is None or rock[jj * w + ii]) else 0
			if cnt < tot * 0.55:
				cells[k] = cells[k][:5] + (0,) + cells[k][6:]

	def kind(k):
		c = cells[k]
		if c is None:
			return "m"
		if c[2] == 1:
			return "w"
		if c[5] == 255:
			return "m"
		return "l"
	kinds = [kind(k) for k in range(n)]
	# Other built zones' land (not this group's starting area or capital) is a neighbour's,
	# drawn as the unbuilt ones are but on its real hills.
	for k in range(n):
		if kinds[k] == "l" and whose[k] not in mine:
			kinds[k] = "n"
	# Thin strands of lowland (a row of cells along a square's edge) are mountains.
	for _ in range(2):
		fix = []
		for k in range(n):
			if kinds[k] != "l":
				continue
			i, j = k % w, k // w
			cnt = tot = 0
			for dj in range(-3, 4):
				for di in range(-3, 4):
					ii, jj = i + di, j + dj
					if 0 <= ii < w and 0 <= jj < h:
						tot += 1
						cnt += kinds[jj * w + ii] in ("l", "w")
			if cnt < tot * 0.45:
				fix.append(k)
		for k in fix:
			kinds[k] = "m"

	# The world map's owner of every pixel (sampled every 10 yards): this zone's
	# square and the lenders' are theirs, the rest as the world map bends them.
	world_zones, world_land = world_of(continent)
	squares = {zid: (z["rect"][0] - ofs[0], z["rect"][1] - ofs[1], z["rect"][2] - ofs[0], z["rect"][3] - ofs[1]) for zid, z in world_zones.items()}
	built = set(keys)
	owner = [None] * n
	world_sea = [False] * n
	cache = {}
	for k in range(n):
		x, z = x0 + (k % w + 0.5) * yards, z0 + (k // w + 0.5) * yards
		cx, cz = int(x // 10), int(z // 10)
		if (cx, cz) not in cache:
			wx, wz = (cx + 0.5) * 10, (cz + 0.5) * 10
			at = ez.owner_at(world_land, wx, wz, ofs)
			got = next((zid for zid, r_ in squares.items() if zid in built and r_[0] <= wx < r_[2] and r_[1] <= wz < r_[3]), False)
			cache[(cx, cz)] = (got if got is not False else at, at is None)
		owner[k] = whose[k] or cache[(cx, cz)][0]
		world_sea[k] = cache[(cx, cz)][1]
	# The sea past what the exports cover, as the world map has it, its coast
	# rounded off (the world map's land is in 10-yard steps): the world's sea
	# and the exports' own blurred together, so the two meet without a step.
	seaish = [1.0 if (cells[k] is None and world_sea[k]) or (cells[k] is not None and cells[k][1] != 1 and cells[k][2] == 1) else 0.0 for k in range(n)]
	seaish = blur(seaish, w, h, max(2, int(round(SEA_ROUNDING / yards / 2))))
	# Lakes and rivers (water on a zone's own land) keep their shapes.
	for k in range(n):
		lake = cells[k] is not None and cells[k][1] == 1 and cells[k][2] == 1
		if lake:
			continue
		if seaish[k] > 0.5:
			kinds[k] = "w"
		elif kinds[k] == "w":
			kinds[k] = "m" if cells[k] is None else ("l" if whose[k] in mine else "n")

	# Passes out of the zone: the roads go on into unbuilt neighbours, and a
	# capital's clearing lies past its pass.
	canvas = (x0, z0, x1, z1)
	capitals = {}
	extra_roads = []
	for mark in head.get("marks", []):
		if mark[0] != "pass":
			continue
		beyond = names.get(mark[4])
		if beyond is None or beyond in built:
			continue
		at = (mark[1], mark[2])
		out_way = (math.cos(mark[3]), math.sin(mark[3]))
		if zones[beyond]["kind"] == "city":
			centre = (at[0] + out_way[0] * CITY_IN, at[1] + out_way[1] * CITY_IN)
			capitals[beyond] = centre
			extra_roads.append(link_road(at, out_way, centre, canvas, 31 + len(extra_roads), centre))
		else:
			r_ = squares[beyond]
			extra_roads.append(link_road(at, out_way, ((r_[0] + r_[2]) / 2, (r_[1] + r_[3]) / 2), canvas, 31 + len(extra_roads)))

	# An unbuilt neighbour's pixels past its own edge mountains are its land ("n").
	border = [k for k in range(n) if any(
		0 <= m < n and owner[m] != owner[k] for m in ((k - 1) if k % w else k, (k + 1) if k % w < w - 1 else k, k - w, k + w))]
	to_border = bfs(n, w, h, border, [True] * n)
	nowner = {}
	for k in range(n):
		o = owner[k]
		if not o or o in built or kinds[k] != "m" or whose[k]:
			continue
		x, z = x0 + (k % w + 0.5) * yards, z0 + (k // w + 0.5) * yards
		if zones.get(o, {}).get("kind") == "city":
			centre = capitals.get(o)
			if centre is None or math.hypot(x - centre[0], z - centre[1]) > CITY_RADIUS * (1.0 + 0.35 * (dm.fbm(x, z, 60, 47) - 0.5) * 2):
				continue
		ridge = NEIGHBOUR_RIDGE * (0.5 + 1.0 * min(1.0, max(0.0, (dm.fbm(x, z, 260, 41) - 0.3) / 0.4))
			+ 1.3 * (min(1.0, max(0.0, (dm.fbm(x, z, 80, 43) - 0.3) / 0.4)) - 0.5))
		if to_border[k] * yards > ridge:
			kinds[k] = "n"
			nowner.setdefault(o, []).append(k)

	land = [k_ in ("l", "n") for k_ in kinds]
	edge_m = bfs(n, w, h, [k for k in range(n) if kinds[k] == "m"], [kinds[k] != "m" for k in range(n)])
	outd = bfs(n, w, h, [k for k in range(n) if land[k]], [not v for v in land])
	wet = [k_ == "w" for k_ in kinds]
	shore = bfs(n, w, h, [k for k in range(n) if not wet[k]], wet)

	def biome(o):
		return dm.BIOMES.get(o, "farm")

	def rough(o):
		return dm.LANDS[biome(o)][3]

	# Heights: the exports' for built land, rolling noise hills for the rest.
	H = [cells[k][0] if (cells[k] and kinds[k] == "l") else None for k in range(n)]
	for k in range(n):
		if kinds[k] == "n" and cells[k]:
			H[k] = cells[k][0] * 0.6
		elif kinds[k] == "n":
			x, z = x0 + (k % w) * yards, z0 + (k // w) * yards
			hills = min(1.0, max(0.0, (dm.fbm(x, z, 140, 23) - 0.32) / 0.36))
			H[k] = (hills * 42 + dm.fbm(x, z, 45, 29) * 8) * rough(owner[k])
	seen = sorted(H[k] for k in range(n) if kinds[k] == "l" and H[k] is not None)
	LOW = seen[int(len(seen) * 0.05)] if seen else 0.0
	HIGH = max(LOW + 5.0, seen[int(len(seen) * 0.95)] if seen else 20.0)
	for k in range(n):
		if H[k] is None:
			H[k] = 0.0
	HS = blur(H, w, h, 2)
	slope = [0.0] * n
	down = [(0.0, 0.0)] * n
	for k in range(n):
		if kinds[k] not in ("l", "n"):
			continue
		i, j = k % w, k // w
		if 0 < i < w - 1 and 0 < j < h - 1 and all(kinds[m] == kinds[k] for m in (k - 1, k + 1, k - w, k + w)):
			dx = (HS[k + 1] - HS[k - 1]) / (2 * yards)
			dz = (HS[k + w] - HS[k - w]) / (2 * yards)
			slope[k] = math.hypot(dx, dz)
			if slope[k] > 1e-6:
				down[k] = (-dx / slope[k], -dz / slope[k])
	isroad = [bool(cells[k] and cells[k][3] > 110 and kinds[k] == "l") for k in range(n)]
	thin = [False] * n
	for k in range(n):
		if isroad[k]:
			i, j = k % w, k // w
			cnt = tot = 0
			for dj in range(-4, 5, 2):
				for di in range(-4, 5, 2):
					ii, jj = i + di, j + dj
					if 0 <= ii < w and 0 <= jj < h:
						tot += 1
						cnt += isroad[jj * w + ii]
			thin[k] = cnt < tot * 0.6

	def land_colour(k):
		x, z = x0 + (k % w) * yards, z0 + (k // w) * yards
		o = owner[k]
		if kinds[k] == "n":
			base = dm.LANDS[biome(o)][0]
			t = min(1.0, max(0.0, H[k] / (50 * rough(o) + 1e-6)))
			col = dm.mix(dm.mix(base, (0, 0, 0), 0.22), dm.mix(base, (255, 240, 200), 0.2), t)
			return dm.mix(col, PAPER, 0.15)
		low, mid, high = palette(biome(o))
		t = min(1.0, max(0.0, (HS[k] - LOW) / (HIGH - LOW))) ** 0.55
		t = min(1.0, max(0.0, t + (dm.fbm(x, z, 70, 11) - 0.5) * 0.18))
		return dm.mix(low, mid, min(1.0, t * 2)) if t < 0.5 else dm.mix(mid, high, (t - 0.5) * 2)
	greens = [land_colour(k) if kinds[k] in ("l", "n") else None for k in range(n)]
	lowland = blur([1.0 if kinds[k] in ("l", "w", "n") else 0.0 for k in range(n)], w, h, SOFT)
	weight = blur([1.0 if greens[k] else 0.0 for k in range(n)], w, h, SOFT)
	soft = [blur([greens[k][ch] if greens[k] else 0.0 for k in range(n)], w, h, SOFT) for ch in range(3)]

	def colour_near(k):
		if weight[k] < 1e-4:
			return None
		return tuple(soft[ch][k] / weight[k] for ch in range(3))

	# The ground: paper, the land in its colours, water.
	pix = [None] * n
	for k in range(n):
		i, j = k % w, k // w
		x, z = x0 + i * yards, z0 + j * yards
		grain = dm._hash(i, j, 7)
		stain = dm.fbm(x, z, 420, 3)
		paper = dm.mix(PAPER, PAPER_DARK, max(0.0, stain - 0.42) * 1.5 + (grain - 0.5) * 0.10)
		paper = dm.mix(paper, PAPER_LIGHT, max(0.0, 0.45 - dm.fbm(x, z, 180, 5)) * 0.8)
		col = paper
		kd = kinds[k]
		c = cells[k]
		amount = ramp(lowland[k], 0.0, 1.0)
		if kd == "l":
			g = dm.mix(colour_near(k), greens[k], ramp(lowland[k], 0.5, 0.95))
			if slope[k] > STEEP * 0.7 and edge_m[k] > EDGE_CLEAR:
				g = dm.mix(g, RIDGE_FACE, min(0.75, (slope[k] - STEEP * 0.7) / STEEP * 1.6))
			col = dm.mix(paper, g, 0.88 * amount)
			if c and c[3] > 110 and c[5] != 255 and not thin[k]:
				col = dm.mix(col, (176, 138, 84), 0.5)
			cobbles = COBBLES_PAINT.get(heads.get(whose[k], {}).get("cobble_tex", "cobbles"), COBBLES_PAINT["cobbles"])
			if c and c[4] > 60 and cobbles:
				col = dm.mix(col, cobbles, 0.55)
		elif kd == "n":
			g = dm.mix(colour_near(k), greens[k], ramp(lowland[k], 0.5, 0.95))
			# Lit from the north-west: slopes facing it lighter, the far sides darker.
			lit = (down[k][0] * -0.7 + down[k][1] * -0.7) * min(1.0, slope[k] / (STEEP * 0.8))
			g = dm.mix(g, (255, 244, 214), 0.35 * lit) if lit > 0 else dm.mix(g, dm.LANDS[biome(owner[k])][1], -0.6 * lit)
			col = dm.mix(paper, g, 0.88 * amount)
		elif kd == "w":
			d = shore[k]
			col = dm.mix(WATER, WATER_DEEP, min(1.0, d / 12))
			col = dm.mix(col, paper, 0.18 + (grain - 0.5) * 0.08)
			if d == 1:
				col = WATER_EDGE
			elif d == 2:
				col = dm.mix(col, (206, 210, 190), 0.6)
		else:
			col = dm.mix(paper, M_LIGHT, 0.25)
			g = colour_near(k)
			if g and amount > 0:
				col = dm.mix(col, g, 0.88 * amount)
		pix[k] = col

	# A city's map draws its buildings and objects from above, as the export
	# saw their roofs: muted toward the parchment, inked round, with a shadow.
	if cities:
		def roof_at(k):
			c = cells[k]
			return c is not None and whose[k] in cities and c[10] in (1, 2)
		for k in range(n):
			if not roof_at(k):
				continue
			i, j = k % w, k // w
			c = cells[k]
			edge = any(not (0 <= i + di < w and 0 <= j + dj < h) or not roof_at((j + dj) * w + i + di)
				for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)))
			pix[k] = dm.mix(RIDGE_INK, pix[k], 0.25) if edge else dm.mix(tuple(c[7:10]), PAPER, ROOF_PAPER)
			for d in (1, 2):
				m = (j + d) * w + i + d
				if 0 <= i + d < w and 0 <= j + d < h and not roof_at(m):
					pix[m] = dm.mix(pix[m], RIDGE_INK, 0.18)

	# The capital's city cut out of the picture, as it shows on its group's map:
	# its marker there ([x, z] its middle, yards wide, "drawn" in place already).
	city_marker = None
	if capital and capital in cities:
		everywhere = [True] * n
		roofs = bfs(n, w, h, [k for k in range(n) if whose[k] == capital and roof_at(k)], everywhere)
		gap = CITY_GAPS / yards
		open_ = [roofs[k] > gap for k in range(n)]
		outside = bfs(n, w, h, [k for k in range(n) if open_[k] and (k % w in (0, w - 1) or k // w in (0, h - 1))], open_)
		far_out = bfs(n, w, h, [k for k in range(n) if outside[k] < n], everywhere)
		city = [far_out[k] > gap for k in range(n)]
		ks = [k for k in range(n) if city[k]]
		ci0, ci1 = min(k % w for k in ks), max(k % w for k in ks) + 1
		cj0, cj1 = min(k // w for k in ks), max(k // w for k in ks) + 1
		cut = [tuple(int(v) for v in pix[j * w + i][:3]) + (255 if city[j * w + i] else 0,) for j in range(cj0, cj1) for i in range(ci0, ci1)]
		folder = os.path.join(pictures, "markers", key)
		os.makedirs(folder, exist_ok=True)
		png(os.path.join(folder, "capital.png"), ci1 - ci0, cj1 - cj0, cut, True)
		city_marker = [zones[capital]["name"], x0 + (ci0 + ci1) / 2 * yards, z0 + (cj0 + cj1) / 2 * yards,
			(ci1 - ci0) * yards, key + "/capital.png", zones[capital]["name"], "Capital", "drawn"]

	ridges = Layer(w, h)
	mountains = Layer(w, h)
	roads = Layer(w, h)
	edge = Layer(w, h)
	# Steep slopes: an inked crest along the top of each, lit on its upper side,
	# with short strokes down the face, as old maps draw an escarpment.
	# A neighbour's slopes take more to be inked, so its land stays quiet.
	steep = [kinds[k] in ("l", "n") and slope[k] > STEEP * (1.0 if kinds[k] == "l" else NEIGHBOUR_STEEP) and edge_m[k] > EDGE_CLEAR and not (cells[k] and cells[k][3] > 110) for k in range(n)]
	crest = []
	for k in range(n):
		if not steep[k]:
			continue
		i, j = k % w, k // w
		ux, uz = down[k]
		up = (int(round(i - ux * 1.5)), int(round(j - uz * 1.5)))
		if 0 <= up[0] < w and 0 <= up[1] < h and not steep[up[1] * w + up[0]] and kinds[up[1] * w + up[0]] in ("l", "n"):
			crest.append(k)
	for k in crest:
		i, j = k % w, k // w
		ux, uz = down[k]
		ridges.put(i, j, RIDGE_INK, 0.9)
		li, lj = int(round(i - ux)), int(round(j - uz))
		if 0 <= li < w and 0 <= lj < h and kinds[lj * w + li] in ("l", "n"):
			ridges.put(li, lj, RIDGE_LIGHT, 0.55)
	rr = random.Random(9)
	for k in crest:
		i, j = k % w, k // w
		if (i + j) % 2 or dm._hash(i, j, 41) > 0.7:
			continue
		ux, uz = down[k]
		ln = 3 + min(7.0, slope[k] * 8) * rr.uniform(0.6, 1.0)
		for st_ in range(int(ln) + 1):
			pi, pj = int(round(i + ux * st_)), int(round(j + uz * st_))
			if not (0 <= pi < w and 0 <= pj < h) or kinds[pj * w + pi] not in ("l", "n"):
				break
			ridges.put(pi, pj, RIDGE_INK, 0.6)

	# Ranges of peaks over the mountains, kept BUFFER pixels off the land,
	# drawn back to front so nearer ones hide farther ones; a neighbour's in
	# its land's colours where they differ from this zone's.
	rnd = random.Random(5)
	peaks = []
	sx, syy = PEAK_SPACING
	for gj in range(-4, h + 10, syy):
		for gi in range(-6, w + 6, sx):
			bx = gi + (sx // 2 if (gj // syy) % 2 else 0) + rnd.uniform(-3, 3)
			by = gj + rnd.uniform(-2, 2)
			half = rnd.uniform(13, 24)
			ok = True
			for t in (-0.8, 0.0, 0.8):
				ii, jj = int(bx + half * t), int(by)
				if 0 <= ii < w and 0 <= jj < h and (kinds[jj * w + ii] != "m" or outd[jj * w + ii] < BUFFER):
					ok = False
			if ok:
				ii, jj = min(w - 1, max(0, int(bx))), min(h - 1, max(0, int(by)))
				o = owner[jj * w + ii]
				peaks.append((by, bx, half, half * rnd.uniform(0.7, 1.05), o))
				if rnd.random() < 0.3:
					peaks.append((by + 0.5, bx + half * 0.7, half * 0.6, half * 0.6 * rnd.uniform(0.8, 1.1), o))
	mine = biome(me)
	for by, bx, half, height, o in sorted(peaks, key=lambda p_: p_[:4]):
		tint = dm.LANDS[biome(o)][1] if o and biome(o) != mine else None
		mountain(mountains, bx, by, half, height, rnd,
			lambda x, y: pix[min(h - 1, max(0, int(y))) * w + min(w - 1, max(0, int(x)))], tint)

	# Roads: the exports' distance to the game's roads and passes, and the roads
	# going on into the neighbours; a pale track inside a brown rim.
	dist = [c[11] if c else 255 for c in cells]
	# This zone's own export knows its roads past its land too (the passes').
	for k in range(n):
		x, z = x0 + (k % w + 0.5) * yards, z0 + (k // w + 0.5) * yards
		si, sj = int((x - ox) / head["yards"]), int((z - oz) / head["yards"])
		if 0 <= si < head["cols"] and 0 <= sj < head["rows"]:
			dist[k] = min(dist[k], src[sj * head["cols"] + si][11])
	reach = int(8 / yards) + 3
	for path in extra_roads:
		for a_, b_ in zip(path, path[1:]):
			ax_, az_ = (a_[0] - x0) / yards, (a_[1] - z0) / yards
			bx_, bz_ = (b_[0] - x0) / yards, (b_[1] - z0) / yards
			for jj in range(int(min(az_, bz_)) - reach, int(max(az_, bz_)) + reach + 1):
				for ii in range(int(min(ax_, bx_)) - reach, int(max(ax_, bx_)) + reach + 1):
					if not (0 <= ii < w and 0 <= jj < h):
						continue
					dx_, dz_ = bx_ - ax_, bz_ - az_
					ll = dx_ * dx_ + dz_ * dz_
					t_ = max(0.0, min(1.0, ((ii + 0.5 - ax_) * dx_ + (jj + 0.5 - az_) * dz_) / ll)) if ll else 0.0
					d_ = math.hypot(ii + 0.5 - ax_ - dx_ * t_, jj + 0.5 - az_ - dz_ * t_) * yards
					kk = jj * w + ii
					dist[kk] = min(dist[kk], int(min(255, d_ * 10)))
	core = ROAD_WIDTH / yards + 0.15
	rim = 0.9

	def smooth(e0, e1, x):
		t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
		return t * t * (3 - 2 * t)
	for k in range(n):
		d = dist[k] / 10.0 / yards
		if d > core + rim + 0.8 or not (whose[k] or owner[k]):
			continue
		i, j = k % w, k // w
		a_rim = 1.0 - smooth(core + rim - 0.4, core + rim + 0.8, d)
		if a_rim > 0.01:
			roads.put(i, j, ROAD_EDGE, 0.8 * a_rim)
		a_core = 1.0 - smooth(core - 0.5, core + 0.5, d)
		if a_core > 0.01:
			col_ = (150, 112, 64) if kinds[k] == "w" else dm.mix(ROAD, (238, 220, 166), 0.15 * (1 - d / core) if d < core else 0.0)
			roads.put(i, j, col_, 0.95 * a_core)

	# The burnt edge.
	for k in range(n):
		i, j = k % w, k // w
		e = min(i, j, w - 1 - i, h - 1 - j) + (dm.fbm(i * 3.0, j * 3.0, 40, 17) - 0.5) * 18
		if e < 4:
			edge.put(i, j, BURNT, 0.95)
		elif e < 22:
			edge.put(i, j, dm.mix(PAPER_DARK, BURNT, 0.5), ((22 - e) / 18) ** 1.6 * 0.85)

	os.makedirs(pictures, exist_ok=True)
	png(os.path.join(pictures, key + ".png"), w, h, pix, False)
	layers = [("ridges", ridges), ("mountains", mountains), ("roads", roads), ("edge", edge)]
	for name, layer in layers:
		png(os.path.join(pictures, "%s_%s.png" % (key, name)), w, h, layer.rgba(), True)

	# The places' markers (this zone's, and its starting area's, which opens
	# that zone's map), and the neighbours' names over their land.
	markers = [list(m) + [""] for m in head.get("markers", []) if m[0] != head["name"]]
	for m in head.get("markers", []):
		if m[0] == head["name"] and not head.get("draw_buildings") and not any(math.hypot(o[1] - m[1], o[2] - m[2]) < HUB_NEAREST for o in markers):
			markers.append(list(m) + [""])
	if start and start in keys:
		sh, _ = read(keys[start])
		for m in sh.get("markers", []):
			if m[0] == sh["name"]:
				markers.append(list(m) + [sh["name"], zones[start]["levels"]])
	if city_marker:
		markers.append(city_marker)
	elif capital:
		try:
			ch, _ = read(keys[capital])
		except OSError:
			ch = {}
		for m in ch.get("markers", []):
			if m[0] == ch["name"]:
				markers.append(list(m) + [ch["name"], "Capital"])
	shown = {}
	for k in range(n):
		o = owner[k]
		if o and o != me and o != start and (kinds[k] == "n" or (whose[k] == o and kinds[k] == "l")):
			shown.setdefault(o, []).append(k)
	neighbours = []
	for o, ks in shown.items():
		if len(ks) < 400 or o == capital:
			continue
		neighbours.append([zones[o]["name"], round(x0 + (sum(k % w for k in ks) / len(ks) + 0.5) * yards, 1),
			round(z0 + (sum(k // w for k in ks) / len(ks) + 0.5) * yards, 1)])
	os.makedirs(data_dir, exist_ok=True)
	with open(os.path.join(data_dir, key + ".json"), "w", encoding="utf-8") as f:
		json.dump({"name": head["name"], "key": key, "style": "parchment", "origin": [x0, z0], "yards": yards,
			"cols": w, "rows": h, "layers": [name for name, _ in layers], "marks": head.get("marks", []),
			"markers": markers, "neighbours": neighbours,
			"group": me if start else zones[me].get("map_group", ""), "parent": zones[zones[me]["map_group"]]["name"] if zones[me].get("map_part") in ("start", "capital") else "", "start": zones[start]["name"] if start else ""}, f, indent="\t")
		f.write("\n")
	print("%s, parchment: %dx%d at %.2f yards a pixel" % (head["name"], w, h, yards))
