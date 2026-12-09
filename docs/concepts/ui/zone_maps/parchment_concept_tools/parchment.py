"""Concept: zone maps on aged parchment, green lowlands, inked mountain ranges,
a capital drawn as a sepia city, and a starting area as a gold icon.

	python parchment.py <out dir>
Writes <out>/parch_<zone>.png (RGB), parch_aldgate.png and parch_vale_icon.png (RGBA),
and parch_<zone>.json (canvas origin, yards a pixel, places).
"""
import json, math, os, random, struct, sys, zlib

sys.path.insert(0, "C:/ai-rpg/tools/world")
import draw_map as dm  # noqa: E402
import paint_zone_maps as pz  # noqa: E402
import export_zone_land as ez  # noqa: E402

PREFIX = "bare_" if os.environ.get("BARE") else "parch_"
_LANDS = {}


def world_owners(continent):
	"""The world map's land for a continent (zones, and its land grid), once."""
	if continent not in _LANDS:
		_LANDS[continent] = ez.continent_land(continent)
	return _LANDS[continent]

OUT = sys.argv[1]

PAPER = (200, 164, 98)
PAPER_DARK = (146, 106, 56)
PAPER_LIGHT = (222, 192, 132)
BURNT = (58, 34, 18)
GREEN_A = (112, 142, 46)
GREEN_LOW = (58, 92, 30)
GREEN_MID = (104, 138, 44)
GREEN_HIGH = (168, 176, 78)
RIDGE_FACE = (128, 104, 46)
RIDGE_INK = (82, 58, 26)
RIDGE_LIGHT = (196, 190, 110)
GREEN_B = (152, 166, 66)
WOODS = (74, 104, 38)
WATER = (150, 166, 156)
WATER_DEEP = (124, 142, 138)
WATER_EDGE = (84, 74, 52)
ROAD = (214, 190, 130)
ROAD_EDGE = (112, 82, 44)
M_LIGHT = (226, 194, 128)
M_SHADE = (168, 126, 70)
M_INK = (104, 70, 36)
GOLD = (236, 196, 92)
GOLD_DARK = (150, 106, 40)


def png(path, w, h, px, alpha):
	ch = 4 if alpha else 3
	raw = b"".join(b"\x00" + bytes(dm.clamp(v) for p in px[j * w:(j + 1) * w] for v in p[:ch]) for j in range(h))
	def chunk(k, d):
		return struct.pack(">I", len(d)) + k + d + struct.pack(">I", zlib.crc32(k + d) & 0xffffffff)
	with open(path, "wb") as f:
		f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6 if alpha else 2, 0, 0, 0))
			+ chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


class Canvas:
	def __init__(self, w, h, fill=None):
		self.w, self.h = w, h
		self.p = [fill] * (w * h)

	def put(self, x, y, col, a=1.0):
		x, y = int(x), int(y)
		if 0 <= x < self.w and 0 <= y < self.h:
			k = y * self.w + x
			old = self.p[k]
			self.p[k] = col if (old is None or a >= 1.0) else dm.mix(old, col, a)

	def poly(self, pts, col):
		ys = [p[1] for p in pts]
		for y in range(int(math.floor(min(ys))), int(math.ceil(max(ys))) + 1):
			yc = y + 0.5
			xs = []
			for i in range(len(pts)):
				(x0, y0), (x1, y1) = pts[i], pts[(i + 1) % len(pts)]
				if (y0 <= yc < y1) or (y1 <= yc < y0):
					xs.append(x0 + (yc - y0) * (x1 - x0) / (y1 - y0))
			xs.sort()
			for a, b in zip(xs[::2], xs[1::2]):
				for x in range(int(round(a)), int(round(b))):
					self.put(x, y, col)

	def line(self, p, q, col, a=1.0):
		n = int(max(abs(q[0] - p[0]), abs(q[1] - p[1]))) + 1
		for s in range(n + 1):
			t = s / n
			self.put(round(p[0] + (q[0] - p[0]) * t), round(p[1] + (q[1] - p[1]) * t), col, a)

	def outlined(self, pts, col, ink=M_INK):
		self.poly(pts, col)
		for i in range(len(pts)):
			self.line(pts[i], pts[(i + 1) % len(pts)], ink, 0.85)


class Layer(Canvas):
	"""A transparent layer: each pixel (r, g, b, a) or None, painted over itself."""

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


def over(base, layer):
	"""Lays a layer over an opaque picture."""
	return [b if p is None else dm.mix(b, p[:3], p[3]) for b, p in zip(base, layer.p)]


def mountain(c, bx, by, half, height, rnd, paper_at, tint=None, tint_amount=0.0):
	"""A peak, solid all over: its colours shade into the parchment's own colour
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
				face = dm.mix(face, tint if x >= mid else dm.mix(tint, (250, 236, 210), 0.45), tint_amount)
			c.put(x, y, dm.mix(paper_at(x, y), face, a))

	def faded_line(p, q, alpha):
		n = int(max(abs(q[0] - p[0]), abs(q[1] - p[1]))) + 1
		for s_ in range(n + 1):
			t = s_ / n
			x, y = p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t
			a = alpha * fade(y)
			if a > 0.03:
				# The ink over this peak's own colour there, solid.
				under = c.p[int(round(y)) * c.w + int(round(x))] if 0 <= round(x) < c.w and 0 <= round(y) < c.h else None
				base = under[:3] if under else paper_at(round(x), round(y))
				c.put(round(x), round(y), dm.mix(base, M_INK, a))

	faded_line((ax, ay), (bx - half, by), 0.9)
	faded_line((ax, ay), (bx + half, by), 0.9)
	faded_line((ax, ay), (sx, by), 0.45)
	for s_ in range(int(2 + half / 5)):
		t = rnd.uniform(0.15, 0.6)
		p = (ax + (bx + half - ax) * t, ay + (by - ay) * t)
		faded_line(p, (p[0] - half * 0.25, p[1] + height * 0.35), 0.5)


def paint(key, x0, z0, x1, z1, yards, extras):
	head, src = pz.read(key)
	sw, sh, sy = head["cols"], head["rows"], head["yards"]
	ox, oz = head["origin"]
	w, h = int((x1 - x0) / yards), int((z1 - z0) / yards)
	n = w * h
	borrowed = []
	for bkey, rect in extras.get("borrow", []):
		bh, bs = pz.read(bkey)
		borrowed.append((rect, bh, bs))
	cells = []
	for j in range(h):
		for i in range(w):
			x, z = x0 + (i + 0.5) * yards, z0 + (j + 0.5) * yards
			si, sj = int((x - ox) / sy), int((z - oz) / sy)
			got = src[sj * sw + si] if 0 <= si < sw and 0 <= sj < sh else None
			if got is None or got[1] != 1:
				for rect, bh, bs in borrowed:
					bi, bj = int((x - bh["origin"][0]) / bh["yards"]), int((z - bh["origin"][1]) / bh["yards"])
					if 0 <= bi < bh["cols"] and 0 <= bj < bh["rows"] and bs[bj * bh["cols"] + bi][1] == 1:
						got = bs[bj * bh["cols"] + bi]
			cells.append(got)
	inside = None
	# Rock in small patches inside the lowland is lowland: only broad rock is mountains.
	rock = [bool(c and c[5] == 255 and c[2] != 1) for c in cells]
	for k in range(w * h):
		if rock[k]:
			i, j = k % w, k // w
			tot = cnt = 0
			for dj in range(-6, 7, 2):
				for di in range(-6, 7, 2):
					ii, jj = i + di, j + dj
					if 0 <= ii < w and 0 <= jj < h:
						tot += 1
						cc = cells[jj * w + ii]
						cnt += 1 if (cc is None or rock[jj * w + ii] or cc[1] != 1) else 0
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
		if c[1] == 1 or (c[1] != 0 and c[0] != 0.0):
			return "l"
		if inside:
			x, z = x0 + (k % w + 0.5) * yards, z0 + (k // w + 0.5) * yards
			if inside[0] <= x <= inside[2] and inside[1] <= z <= inside[3]:
				return "l"
		return "m"

	kinds = [kind(k) for k in range(n)]
	if "city" in extras:
		cc, cx0, cy0 = extras["city"]
		for y in range(cc.h):
			for x in range(cc.w):
				if cc.p[y * cc.w + x] is not None:
					for dy in range(-12, 4, 2):
						for dx in range(-4, 5, 2):
							ii, jj = cx0 + x + dx, cy0 + y + dy
							if 0 <= ii < w and 0 <= jj < h and kinds[jj * w + ii] == "m":
								kinds[jj * w + ii] = "c"
	# Thin strands of lowland (a row of cells along the square's edge) are mountains.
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
	# The zones round this one, in the world map's own shapes: every pixel's owner
	# (sampled every NEIGH_STEP yards), and a neighbour's pixels further than
	# NEIGH_RIDGE yards from any border are its lowland ("n"), in its land's colour.
	owner = [None] * n
	nowner = {}
	NEIGH_STEP = 10
	NEIGH_RIDGE = extras.get("neighbour_ridge", 80)
	if extras.get("neighbours"):
		zones_, land_ = world_owners(extras["continent"])
		ofs = dm.OFFSETS[extras["continent"]]
		sq = {k_: (z_["rect"][0] - ofs[0], z_["rect"][1] - ofs[1], z_["rect"][2] - ofs[0], z_["rect"][3] - ofs[1]) for k_, z_ in zones_.items()}
		cache = {}
		own_squares = {extras["plan_key"]} | set(extras.get("not_neighbours", ()))
		for k in range(n):
			x, z = x0 + (k % w + 0.5) * yards, z0 + (k // w + 0.5) * yards
			cx, cz = int(x // NEIGH_STEP), int(z // NEIGH_STEP)
			if (cx, cz) not in cache:
				wx, wz = (cx + 0.5) * NEIGH_STEP, (cz + 0.5) * NEIGH_STEP
				# This zone's square (and the borrowed ones') are theirs; the rest as the world map bends them.
				got = next((k_ for k_, r_ in sq.items() if k_ in own_squares and r_[0] <= wx < r_[2] and r_[1] <= wz < r_[3]), False)
				cache[(cx, cz)] = got if got is not False else ez.owner_at(land_, wx, wz, ofs)
			owner[k] = cache[(cx, cz)]
		border = [k for k in range(n) if any(
			0 <= m < n and owner[m] != owner[k] for m in ((k - 1) if k % w else k, (k + 1) if k % w < w - 1 else k, k - w, k + w))]
		to_border = pz.bfs(n, w, h, border, [True] * n)
		skip = {extras["plan_key"]} | set(extras.get("not_neighbours", ()))
		for k in range(n):
			o = owner[k]
			x, z = x0 + (k % w + 0.5) * yards, z0 + (k // w + 0.5) * yards
			# Its edge mountains wind in and out, as a zone's own do.
			ridge = NEIGH_RIDGE * (0.5 + 1.0 * min(1.0, max(0.0, (dm.fbm(x, z, 260, 41) - 0.3) / 0.4))
				+ 1.3 * (min(1.0, max(0.0, (dm.fbm(x, z, 80, 43) - 0.3) / 0.4)) - 0.5))
			# A capital is a city, not a zone of land: only a city's ground round its middle.
			city = extras.get("capitals", {}).get(o)
			if city:
				wob = 1.0 + 0.35 * (dm.fbm(x, z, 60, 47) - 0.5) * 2
				if math.hypot(x - city[0], z - city[1]) > city[2] * wob:
					continue
			if o and o not in skip and kinds[k] in ("m", "c") and to_border[k] * yards > ridge:
				kinds[k] = "n"
				nowner.setdefault(o, []).append(k)
	land = [k_ in ("l", "n") for k_ in kinds]
	edge = pz.bfs(n, w, h, [k for k in range(n) if not land[k]], land)
	edge_m = pz.bfs(n, w, h, [k for k in range(n) if kinds[k] in ("m", "c")], [kinds[k] != "m" and kinds[k] != "c" for k in range(n)])
	outd = pz.bfs(n, w, h, [k for k in range(n) if land[k]], [not v for v in land])
	FADE_IN = extras.get("fade_in", 22)    # pixels inside the land over which the green comes in
	FADE_OUT = extras.get("fade_out", 16)  # pixels past the land over which green tints the mountains
	BUFFER = extras.get("buffer", 10)      # pixels of bare parchment kept between the green and any peak's foot
	wet = [k_ == "w" for k_ in kinds]
	shore = pz.bfs(n, w, h, [k for k in range(n) if not wet[k]], wet)

	H = [cells[k][0] if (cells[k] and kinds[k] == "l") else None for k in range(n)]
	# A neighbour has no heights here: rolling hills from noise, as rough as its land.
	def rough(o):
		return dm.LANDS[dm.BIOMES.get(o, "farm")][3]
	for k in range(n):
		if kinds[k] == "n":
			x, z = x0 + (k % w) * yards, z0 + (k // w) * yards
			hills = min(1.0, max(0.0, (dm.fbm(x, z, 140, 23) - 0.32) / 0.36))
			H[k] = (hills * 42 + dm.fbm(x, z, 45, 29) * 8) * rough(owner[k])
	# Fill gaps (non-land) with the nearest land's height so slopes at edges are sane.
	for k in range(n):
		if H[k] is None:
			H[k] = 0.0
	def blur(a, r):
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
	HS = blur(H, 2)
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
	LOW, HIGH = extras.get("heights", (3.0, 22.0))
	STEEP = extras.get("steep", 0.38)
	EDGE_CLEAR = extras.get("edge_clear", 10)  # no ridges this many pixels from the zone's edge

	# One fade across the lowland's edge, from a blurred land mask (smooth, no
	# pixel steps), toward a blurred green, so both sides meet in the same colour.
	SOFT = extras.get("soft", 16)  # the blur's radius in pixels: the fade runs about twice this each side
	def elevation_green(k):
		x, z = x0 + (k % w) * yards, z0 + (k // w) * yards
		t = min(1.0, max(0.0, (HS[k] - LOW) / (HIGH - LOW))) ** 0.55
		t = min(1.0, max(0.0, t + (dm.fbm(x, z, 70, 11) - 0.5) * 0.18))
		return dm.mix(GREEN_LOW, GREEN_MID, min(1.0, t * 2)) if t < 0.5 else dm.mix(GREEN_MID, GREEN_HIGH, (t - 0.5) * 2)
	def neighbour_colour(k):
		base = dm.LANDS[dm.BIOMES.get(owner[k], "farm")][0]
		t = min(1.0, max(0.0, H[k] / (50 * rough(owner[k]) + 1e-6)))
		col = dm.mix(dm.mix(base, (0, 0, 0), 0.22), dm.mix(base, (255, 240, 200), 0.2), t)
		return dm.mix(col, PAPER, 0.15)
	greens = [elevation_green(k) if kinds[k] == "l" else neighbour_colour(k) if kinds[k] == "n" else None for k in range(n)]
	lowland = blur([1.0 if kinds[k] in ("l", "w", "n") else 0.0 for k in range(n)], SOFT)
	weight = blur([1.0 if greens[k] else 0.0 for k in range(n)], SOFT)
	soft_green = [blur([greens[k][ch] if greens[k] else 0.0 for k in range(n)], SOFT) for ch in range(3)]
	def green_near(k):
		if weight[k] < 1e-4:
			return None
		return tuple(soft_green[ch][k] / weight[k] for ch in range(3))
	def ramp(v, a, b):
		t = max(0.0, min(1.0, (v - a) / (b - a)))
		return t * t * (3 - 2 * t)

	pix = [None] * n
	papers = [PAPER] * n
	for k in range(n):
		i, j = k % w, k // w
		x, z = x0 + i * yards, z0 + j * yards
		grain = dm._hash(i, j, 7)
		stain = dm.fbm(x, z, 420, 3)
		paper = dm.mix(PAPER, PAPER_DARK, max(0.0, stain - 0.42) * 1.5 + (grain - 0.5) * 0.10)
		paper = dm.mix(paper, PAPER_LIGHT, max(0.0, 0.45 - dm.fbm(x, z, 180, 5)) * 0.8)
		papers[k] = paper
		col = paper
		kd = kinds[k]
		c = cells[k]
		amount = ramp(lowland[k], 0.0, 1.0)
		if kd == "l":
			# Its own green inside, the blurred green toward the edge.
			g = dm.mix(green_near(k), greens[k], ramp(lowland[k], 0.5, 0.95))
			if slope[k] > STEEP * 0.7 and edge_m[k] > EDGE_CLEAR:
				g = dm.mix(g, RIDGE_FACE, min(0.75, (slope[k] - STEEP * 0.7) / STEEP * 1.6))
			col = dm.mix(paper, g, 0.88 * amount)
			if c and c[3] > 110 and c[5] != 255:
				if not thin[k]:
					col = dm.mix(col, (176, 138, 84), 0.5)
			if c and c[4] > 60:
				col = dm.mix(col, (206, 196, 168), 0.55)
		elif kd == "n":
			g = dm.mix(green_near(k), greens[k], ramp(lowland[k], 0.5, 0.95))
			# Lit from the north-west: slopes facing it lighter, the far sides darker.
			lit = (down[k][0] * -0.7 + down[k][1] * -0.7) * min(1.0, slope[k] / (STEEP * 0.8))
			g = dm.mix(g, (255, 244, 214), 0.35 * lit) if lit > 0 else dm.mix(g, dm.LANDS[dm.BIOMES.get(owner[k], "farm")][1], -0.6 * lit)
			col = dm.mix(paper, g, 0.88 * amount)
		elif kd == "w":
			d = shore[k]
			col = dm.mix(WATER, WATER_DEEP, min(1.0, d / 12))
			col = dm.mix(col, paper, 0.18 + (grain - 0.5) * 0.08)
			if d == 1:
				col = WATER_EDGE
			elif d == 2:
				col = dm.mix(col, (206, 210, 190), 0.6)
		elif kd == "m":
			col = dm.mix(paper, M_LIGHT, 0.25)
			g = green_near(k)
			if g and amount > 0:
				col = dm.mix(col, g, 0.88 * amount)
		pix[k] = col

	# Each pass paints its own transparent layer; they're stacked in this order.
	ridges = Layer(w, h)
	buildings = Layer(w, h)
	mountains = Layer(w, h)
	roads = Layer(w, h)
	icons = Layer(w, h)
	edge = Layer(w, h)
	# Steep slopes: an inked crest along the top of each, lit on its upper side,
	# with short strokes down the face, as old maps draw an escarpment.
	steep = [kinds[k] in ("l", "n") and slope[k] > STEEP and edge_m[k] > EDGE_CLEAR and not (cells[k] and cells[k][3] > 110) for k in range(n)]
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
	# Buildings: gilded footprints, inked.
	roof = [bool(extras.get("roof") and cells[k] and cells[k][10] == 1 and kinds[k] != "c") for k in range(n)]
	for k in range(n):
		if roof[k]:
			i, j = k % w, k // w
			rim = any(not roof[(j + dj) * w + i + di] for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)) if 0 <= i + di < w and 0 <= j + dj < h)
			buildings.put(i, j, M_INK if rim else extras.get("roof", GOLD))
			if not roof[min(n - 1, k + w + 1)]:
				buildings.put(i + 1, j + 1, (60, 40, 20), 0.35)
	# Mountain ranges over everything that isn't lowland, water or a cleared spot,
	# drawn back to front so nearer ridges hide farther ones.
	rnd = random.Random(5)
	peaks = []
	sx, syy = extras.get("spacing", (28, 13))
	for gj in range(-4, h + 10, syy):
		for gi in range(-6, w + 6, sx):
			bx = gi + (sx // 2 if (gj // syy) % 2 else 0) + rnd.uniform(-3, 3)
			by = gj + rnd.uniform(-2, 2)
			half = rnd.uniform(13, 24)
			ok = True
			for t in (-0.8, 0.0, 0.8):
				ii, jj = int(bx + half * t), int(by)
				if 0 <= ii < w and 0 <= jj < h:
					if kinds[jj * w + ii] != "m" or outd[jj * w + ii] < BUFFER:
						ok = False
			for t in (-0.4, 0.4):
				ii, jj = int(bx + half * t), int(by - 4)
				if 0 <= ii < w and 0 <= jj < h and kinds[jj * w + ii] in ("c",):
					ok = False
			if ok:
				ii, jj = min(w - 1, max(0, int(bx))), min(h - 1, max(0, int(by)))
				o = owner[jj * w + ii]
				peaks.append((by, bx, half, half * rnd.uniform(0.7, 1.05), o))
				if rnd.random() < 0.3:
					peaks.append((by + 0.5, bx + half * 0.7, half * 0.6, half * 0.6 * rnd.uniform(0.8, 1.1), o))
	PEAK_TINT = extras.get("peak_tint", 0.4)   # how far a neighbour's peaks take its land's ridge colour
	for by, bx, half, height, o in sorted(peaks, key=lambda p_: p_[:4]):
		tint = None
		if o and o != extras.get("plan_key") and o not in extras.get("not_neighbours", ()):
			tint = dm.LANDS[dm.BIOMES.get(o, "farm")][1]
		mountain(mountains, bx, by, half, height, rnd,
			lambda x, y: pix[min(h - 1, max(0, int(y))) * w + min(w - 1, max(0, int(x)))], tint, PEAK_TINT)
	# The peaks stay over the green: the paper under them is already faded toward it.
	# Roads, from the game's own distance to its roads (the layout's and the passes'):
	# a pale track inside a brown rim, over the lowland, the mountains and the bridges.
	rg = extras.get("roads")
	if rg:
		with open(rg, "rb") as f_:
			raw = f_.read()
		gx0, gz0, gw_, gh_ = extras.get("roads_rect", (x0, z0, w, h))
		dist = bytearray(b"\xff" * n)
		for k in range(n):
			gi = int((x0 + (k % w + 0.5) * yards - gx0) / yards)
			gj = int((z0 + (k // w + 0.5) * yards - gz0) / yards)
			if 0 <= gi < gw_ and 0 <= gj < gh_:
				dist[k] = raw[gj * gw_ + gi]
		# Each link's road carries on past the pass into the neighbour, bending toward
		# its middle, so the map shows where it leads.
		for path in extras.get("neighbour_roads", []):
			for a_, b_ in zip(path, path[1:]):
				ax_, az_ = (a_[0] - x0) / yards, (a_[1] - z0) / yards
				bx_, bz_ = (b_[0] - x0) / yards, (b_[1] - z0) / yards
				reach = 6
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
		core = extras.get("road_width", 2.6) / yards + 0.15   # the track's half-width, in pixels
		rim = 0.9                                             # the brown rim's width, in pixels
		def smooth(e0, e1, x):
			t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
			return t * t * (3 - 2 * t)
		for k in range(n):
			d = dist[k] / 10.0 / yards
			ours = cells[k] and cells[k][1] == 1
			if d > core + rim + 0.8 or kinds[k] == "c" or not (ours or owner[k]):
				continue
			i, j = k % w, k // w
			# The rim: a soft band round the track, then the track over it, both edged by distance.
			a_rim = 1.0 - smooth(core + rim - 0.4, core + rim + 0.8, d)
			if a_rim > 0.01:
				roads.put(i, j, ROAD_EDGE, 0.8 * a_rim)
			a_core = 1.0 - smooth(core - 0.5, core + 0.5, d)
			if a_core > 0.01:
				col_ = (150, 112, 64) if kinds[k] == "w" else dm.mix(ROAD, (238, 220, 166), 0.15 * (1 - d / core) if d < core else 0.0)
				roads.put(i, j, col_, 0.95 * a_core)
	gold_cols = {"o": M_INK, "r": GOLD, "w": (250, 230, 160), "d": M_INK, "l": GOLD, "k": M_INK}
	for name, glyph in ({} if PREFIX == "bare_" else extras.get("icons", {})).items():
		for p_ in head["places"]:
			if p_[0] == name:
				art = pz.ICONS.get(glyph) or pz.MARKS.get(glyph)
				gi, gj = (p_[1] - x0) / yards, (p_[2] - z0) / yards
				gh, gw = len(art), len(art[0])
				for y in range(gh * 2):
					for x in range(gw * 2):
						ch = art[y // 2][x // 2]
						if ch != ".":
							icons.put(gi - gw + x, gj - gh + y, gold_cols.get(ch, GOLD))
	# The starting area's tiny lowland icon and the passes are drawn by the game.
	# Old, burnt paper edge.
	for k in range(n):
		i, j = k % w, k // w
		e = min(i, j, w - 1 - i, h - 1 - j) + (dm.fbm(i * 3.0, j * 3.0, 40, 17) - 0.5) * 18
		if e < 4:
			edge.put(i, j, BURNT, 0.95)
		elif e < 22:
			edge.put(i, j, dm.mix(PAPER_DARK, BURNT, 0.5), ((22 - e) / 18) ** 1.6 * 0.85)
	# Each layer on its own (the ground opaque, the rest transparent), and all of them stacked.
	layers = [("ridges", ridges), ("buildings", buildings), ("mountains", mountains), ("roads", roads), ("icons", icons), ("edge", edge)]
	png(os.path.join(OUT, PREFIX + "%s_ground.png" % key), w, h, pix, False)
	picture = pix
	for name, layer in layers:
		png(os.path.join(OUT, PREFIX + "%s_%s.png" % (key, name)), w, h,
			[(0, 0, 0, 0) if p is None else (p[0], p[1], p[2], p[3] * 255) for p in layer.p], True)
		picture = over(picture, layer)
	png(os.path.join(OUT, PREFIX + "%s.png" % key), w, h, picture, False)
	with open(os.path.join(OUT, PREFIX + "%s.json" % key), "w") as f:
		names = {}
		if extras.get("neighbours"):
			zones_ = world_owners(extras["continent"])[0]
			for o, ks in nowner.items():
				if len(ks) > 400:
					names[zones_[o]["name"]] = [x0 + (sum(k % w for k in ks) / len(ks) + 0.5) * yards,
						z0 + (sum(k // w for k in ks) / len(ks) + 0.5) * yards]
		json.dump({"origin": [x0, z0], "yards": yards, "w": w, "h": h, "places": head["places"],
			"marks": head["marks"], "neighbours": names}, f)
	print(key, w, h)


# ---- The capital: a sepia city in an oblique view. ----
CITY_WALL = (240, 220, 170)
CITY_SHADE = (190, 150, 92)
CITY_ROOF = (226, 192, 124)
CITY_ROOF_DARK = (164, 120, 66)
CITY_WATER = (172, 176, 156)


def city(path, size=(340, 300)):
	w, h = size
	c = Canvas(w, h)
	rnd = random.Random(12)
	ox, oy = w * 0.42, h * 0.80

	def P(x, y, z=0.0):
		return (ox + x + 0.42 * y, oy - 0.42 * y - z)

	def box(x, y, bw, bd, bh, rh, roof=True):
		q = lambda a, b, cz: P(a, b, cz)
		if roof:
			c.outlined([q(x, y + bd / 2, bh + rh), q(x + bw, y + bd / 2, bh + rh), q(x + bw, y + bd, bh), q(x, y + bd, bh)], CITY_ROOF_DARK)
		else:
			c.outlined([q(x, y, bh), q(x + bw, y, bh), q(x + bw, y + bd, bh), q(x, y + bd, bh)], CITY_ROOF)
		c.outlined([q(x, y, 0), q(x + bw, y, 0), q(x + bw, y, bh), q(x, y, bh)], CITY_WALL)
		c.outlined([q(x + bw, y, 0), q(x + bw, y + bd, 0), q(x + bw, y + bd, bh), q(x + bw, y, bh)], CITY_SHADE)
		if roof:
			c.outlined([q(x, y, bh), q(x + bw, y, bh), q(x + bw, y + bd / 2, bh + rh), q(x, y + bd / 2, bh + rh)], CITY_ROOF)
			c.outlined([q(x + bw, y, bh), q(x + bw, y + bd, bh), q(x + bw, y + bd / 2, bh + rh)], CITY_ROOF_DARK)
		# Windows.
		for wx in range(int(x) + 3, int(x + bw) - 2, 4):
			for wz in range(4, int(bh) - 3, 6):
				c.put(*P(wx, y, wz), M_INK, 0.8)

	def tower(x, y, r, th, ch):
		base = P(x, y, 0)
		top = P(x, y, th)
		c.outlined([(base[0] - r, base[1]), (base[0] + r, base[1]), (top[0] + r, top[1]), (top[0] - r, top[1])], CITY_WALL)
		c.poly([(base[0] + r * 0.2, base[1]), (base[0] + r, base[1]), (top[0] + r, top[1]), (top[0] + r * 0.2, top[1])], CITY_SHADE)
		c.line((base[0] + r, base[1]), (top[0] + r, top[1]), M_INK)
		apex = (top[0], top[1] - ch)
		c.outlined([(top[0] - r - 1.5, top[1]), (top[0], top[1] + 1), apex], CITY_ROOF)
		c.outlined([(top[0], top[1] + 1), (top[0] + r + 1.5, top[1]), apex], CITY_ROOF_DARK)
		for wz in range(5, int(th) - 4, 7):
			c.put(top[0] - 1, base[1] - wz, M_INK)

	def wall(a, b, wh):
		pts = [P(a[0], a[1], 0), P(b[0], b[1], 0), P(b[0], b[1], wh), P(a[0], a[1], wh)]
		facing = (b[0] - a[0])
		c.outlined(pts, CITY_WALL if facing >= 0 else CITY_SHADE)
		n_ = int(math.hypot(pts[2][0] - pts[3][0], pts[2][1] - pts[3][1]) / 3)
		for s in range(n_):
			t = (s + 0.5) / n_
			if s % 2 == 0:
				p = (pts[3][0] + (pts[2][0] - pts[3][0]) * t, pts[3][1] + (pts[2][1] - pts[3][1]) * t)
				c.put(p[0], p[1] - 1, M_INK)
				c.put(p[0], p[1] - 2, CITY_WALL)

	# The ring of walls: a plan of ten corners.
	ring = []
	for s in range(10):
		a = s / 10 * math.tau + 0.2
		rr = 1.0 + 0.12 * math.sin(s * 2.3)
		ring.append((math.cos(a) * 120 * rr, math.sin(a) * 120 * rr))
	# Ground inside: lighter paper, and a canal.
	gp = [P(x * 1.04, y * 1.04, 0) for x, y in ring]
	c.poly(gp, (234, 210, 156))
	for s in range(-60, 61):
		for o in range(-3, 4):
			c.put(*P(s, s * 0.2 + o, 0), CITY_WATER)
	back = [(ring[s], ring[(s + 1) % 10]) for s in range(10) if (ring[s][1] + ring[(s + 1) % 10][1]) / 2 > 0]
	front = [(ring[s], ring[(s + 1) % 10]) for s in range(10) if (ring[s][1] + ring[(s + 1) % 10][1]) / 2 <= 0]
	for a, b in sorted(back, key=lambda e: -(e[0][1] + e[1][1])):
		wall(a, b, 14)
	for a, _ in sorted([(r, 0) for r in ring if r[1] > 0], key=lambda e: -e[0][1]):
		tower(a[0], a[1], 6, 24, 12)
	# Houses, the keep at the back and the cathedral in the middle, far to near.
	things = []
	for gx in range(-110, 111, 15):
		for gy in range(-110, 111, 13):
			x, y = gx + rnd.uniform(-3, 3), gy + rnd.uniform(-3, 3)
			if (x / 110) ** 2 + (y / 108) ** 2 > 0.72:
				continue
			if abs(y - x * 0.2) < 8:
				continue
			if 10 < y < 70 and -40 < x < 30:
				continue
			if -18 < y < 10 and -14 < x < 30:
				continue
			things.append(("house", x, y))
	things.append(("keep", -30, 30))
	things.append(("cathedral", -12, -12))
	for t, x, y in sorted(things, key=lambda e: (-e[2], e[1])):
		if t == "house":
			box(x, y, rnd.uniform(9, 13), rnd.uniform(7, 10), rnd.uniform(7, 11), rnd.uniform(4, 6))
		elif t == "keep":
			box(x, y, 50, 30, 30, 0, roof=False)
			for tx, ty in ((x, y), (x + 50, y), (x, y + 30), (x + 50, y + 30)):
				tower(tx, ty, 6, 44, 16)
			tower(x + 25, y + 15, 8, 58, 22)
		elif t == "cathedral":
			box(x, y, 36, 16, 22, 10)
			tower(x + 4, y + 2, 5, 46, 24)
	for a, b in sorted(front, key=lambda e: -(e[0][1] + e[1][1])):
		wall(a, b, 14)
	for a in sorted([r for r in ring if r[1] <= 0], key=lambda e: -e[1]):
		tower(a[0], a[1], 7, 26, 13)
	# The east gate: two towers.
	gx, gy = ring[0]
	tower(gx, gy - 9, 7, 30, 14)
	tower(gx, gy + 9, 7, 30, 14)
	# Ink outline round the whole drawing.
	add = []
	for y in range(h):
		for x in range(w):
			if c.p[y * w + x] is None and any(0 <= x + dx < w and 0 <= y + dy < h and c.p[(y + dy) * w + x + dx] is not None for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
				add.append((x, y))
	for x, y in add:
		c.p[y * w + x] = M_INK
	png(path, w, h, [(0, 0, 0, 0) if p is None else (*p, 255) for p in c.p], True)
	return c


def vale_icon(path):
	art = [
		"......o......",
		".....ogo.....",
		".....ogo.....",
		"....oggdo....",
		"....oggdo....",
		"...ooggdoooo.",
		"..oggggggddo.",
		".oggggggggddo",
		"oooooooooooooo"[:13],
		".olllllllddo.",
		".olkllkllddo.",
		".olllkkllddo.",
		".olllkkllddo.",
		".ooooooooooo.",
	]
	cols = {"o": M_INK, "g": GOLD, "d": GOLD_DARK, "l": (246, 222, 150), "k": (90, 60, 30)}
	s = 2
	w, h = len(art[0]) * s, len(art) * s
	px = []
	for y in range(h):
		for x in range(w):
			ch = art[y // s][x // s]
			px.append((0, 0, 0, 0) if ch == "." else (*cols[ch], 255))
	png(path, w, h, px, True)


CITY = city(os.path.join(OUT, "parch_aldgate.png"))
vale_icon(os.path.join(OUT, "parch_vale_icon.png"))
paint("ashford_vale", -330, -250, 330, 220, 1.5, {"roads": os.path.join(OUT, "roadgrid_ashford_vale.bin"), "roof": (176, 82, 52), "spacing": (26, 12), "icons": {"the mine": "den", "the brigand camp": "hut", "Brigand's Lookout": "tower"}})
def link_road(pass_at, into, toward, canvas, wobble_seed, stop_at=None):
	"""A road from a pass into a neighbour: straight in through its ridge, then
	bending toward its middle, to the canvas's edge."""
	pts = [pass_at]
	x, z = pass_at
	dx, dz = into
	for step in range(60):
		ln = 20.0
		if step >= 5:
			tx, tz = toward[0] - x, toward[1] - z
			tl = math.hypot(tx, tz) or 1.0
			dx, dz = dm.mix((dx, dz, 0), (tx / tl, tz / tl, 0), 0.12)[:2]
			bend = (dm.fbm(x, z, 120, wobble_seed) - 0.5) * 0.5
			dx, dz = dx - dz * bend, dz + dx * bend
			dl = math.hypot(dx, dz) or 1.0
			dx, dz = dx / dl, dz / dl
		x, z = x + dx * ln, z + dz * ln
		pts.append((x, z))
		if stop_at and math.hypot(x - stop_at[0], z - stop_at[1]) < 25:
			break
		if not (canvas[0] - 40 <= x <= canvas[2] + 40 and canvas[1] - 40 <= z <= canvas[3] + 40):
			break
	return pts


HF = (-850, -110, 850, 1560)
paint("harrowfield", *HF, 2.0,
	{"roads": os.path.join(OUT, "roadgrid_harrowfield.bin"), "roads_rect": (-1100, -110, 870, 720),
	"borrow": [("ashford_vale", (-200, -200, 200, 200))],
	"neighbours": True, "continent": "aldmark", "plan_key": "harrowfield", "not_neighbours": ["ashford_vale"],
	"neighbour_roads": [
		link_road((500, 750), (1, 0), (1000, 750), HF, 31),          # Redcrag Hills
		link_road((0, 1200), (0, 1), (100, 1700), HF, 32),           # Gloamwood
		link_road((-500, 1100), (-1, 0), (-1100, 1600), HF, 33),     # the Dunmarch
		link_road((-500, 600), (-1, 0), (-730, 600), HF, 34, (-730, 600)),   # Aldgate, a city
	],
	"capitals": {"aldgate": (-730, 600, 110)},
	"_": [
	],
	"icons": {
		"Wexford": "chapel", "the Coombe farm": "barn", "Thornwick Tower": "tower", "the mirefin village": "hut",
		"the Pellow vineyard": "barn", "the Old Delve": "den", "Copperhollow": "den", "the brigand farmstead": "barn",
		"the Ashwood lumber camp": "hut", "Grunmaw's camp": "hut", "the west garrison": "tower", "the south watch": "tower",
		"the Reedford landing": "house"}})
