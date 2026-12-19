"""Exports each built zone's land as the world map has it.

The game's world map (draw_game_map.py) gives every map pixel to a zone, the
sea or the highland by draw_map's rules: `build_land`, run per continent at
YARDS a pixel with that continent's coast. A map pixel m stands for the world
point warp(m), so a world point's owner is the owner of the pixel holding
unwarp(point + the continent's offset). This samples that for every built
zone over its land and a margin of sea, in world yards, so the zones can take
exactly the map's land (Zone.owns). The map itself is not changed.

	python tools/world/export_zone_land.py [zone name ...]

Writes data/world/zone_land/<zone key>.json (the header) and .bin (one byte
a cell, row by row, north to south): its low bits 0 for highland or land of
no zone, 1 + i for the header's `zones`[i] (the zone itself first), and 0x80
set for sea, which belongs to the zone whose land is nearest. A zone's
square is always its own land. Zones exported together (the default, every
built zone) agree on every cell they share.
"""

import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import draw_map as dm  # noqa: E402
import draw_game_map as gm  # noqa: E402

OUT = os.path.join(dm.ROOT, "data", "world", "zone_land")
# The zones built in the game (their names as the plan and ZONE_NAME have them).
BUILT = [
	"Ashford Vale", "Harrowfield", "Aldgate", "Frosthollow", "Highpeak", "Gravesend", "Duskmoor Glades",
	"Mossglen", "Eldergrove Isle", "Emberhollow", "Redsand Coast", "Sunfold Camp", "The Tallgrass", "Ironmaw Hold",
	"The Sunburnt Steppe", "The Dunmarch",
]
STEP = 10           # yards between samples: the game map's pixel
COARSE = 40         # yards between samples when finding how far the land reaches
SEARCH = 1200       # yards past the square searched for the zone's land
SEA_MARGIN = 80     # yards of sea kept round the land


def key_for(name):
	"""As ZoneEdits.key_for: the name in snake case."""
	return name.lower().replace("'", "").replace(" ", "_")


def continent_land(continent):
	"""The game map's land for a continent, built as draw_game_map.draw does."""
	plan = dm.load_plan()
	zones, edges = dm.build_zones(plan)
	zones = {k: z for k, z in zones.items() if z["continent"] == continent}
	edges = [e for e in edges if e["a"] in zones]
	dm.MAP_YARDS = gm.YARDS
	coast = dm.COAST
	dm.COAST = [f for f in coast if f[1] == continent]
	land = dm.build_land(zones, edges)
	dm.COAST = coast
	return zones, land


def owner_at(land, wx, wz, offset):
	"""The owner of a world point: a zone key, "" for highland, None for sea."""
	mx, mz = dm.unwarp(wx + offset[0], wz + offset[1])
	i = int((mx - land["x0"]) // dm.MAP_YARDS)
	j = int((mz - land["z0"]) // dm.MAP_YARDS)
	if not (0 <= i < land["w"] and 0 <= j < land["h"]):
		return None
	k = j * land["w"] + i
	if land["sea"][k]:
		return None
	o = land["owner"][k]
	return "" if not o or o.startswith("isle:") else o


def export_continent(names, zones, land, offset):
	"""Samples the land round each named zone on one grid of world cells, so
	zones side by side read the same owner for the same cell, then gives
	each sea cell to the zone whose land is nearest (the zone that builds
	that sea), and writes each zone's piece."""
	ox, oz = offset
	squares = {k: (z["rect"][0] - ox, z["rect"][1] - oz, z["rect"][2] - ox, z["rect"][3] - oz) for k, z in zones.items()}
	owners = {}   # (column, row) of the world grid of STEP -> zone key, "" highland, None sea

	def owner(c, r):
		if (c, r) not in owners:
			x, z = (c + 0.5) * STEP, (r + 0.5) * STEP
			# A zone's square is always its own, as the game builds it.
			found = next((k for k, q in squares.items() if q[0] <= x < q[2] and q[1] <= z < q[3]), False)
			owners[(c, r)] = found if found is not False else owner_at(land, x, z, offset)
		return owners[(c, r)]

	extents = {}
	for name in names:
		key = next(k for k, z in zones.items() if z["name"] == name)
		sq = squares[key]
		lo_x, lo_z, hi_x, hi_z = sq
		x = sq[0] - SEARCH
		while x < sq[2] + SEARCH:
			z = sq[1] - SEARCH
			while z < sq[3] + SEARCH:
				if owner_at(land, x, z, offset) == key:
					lo_x, lo_z = min(lo_x, x), min(lo_z, z)
					hi_x, hi_z = max(hi_x, x), max(hi_z, z)
				z += COARSE
			x += COARSE
		c0 = int((lo_x - COARSE - SEA_MARGIN) // STEP)
		r0 = int((lo_z - COARSE - SEA_MARGIN) // STEP)
		c1 = int((hi_x + COARSE + SEA_MARGIN) // STEP) + 1
		r1 = int((hi_z + COARSE + SEA_MARGIN) // STEP) + 1
		extents[key] = (c0, r0, c1, r1)
		for r in range(r0, r1):
			for c in range(c0, c1):
				owner(c, r)
	# Each sea cell to the nearest zone's land, spreading only within each
	# zone's own extent, so every sea cell goes to a zone whose grid holds it
	# (and is built by it).
	inside = {}
	for name in names:
		key = next(k for k, z in zones.items() if z["name"] == name)
		inside[key] = extents[key]

	def within(key, cell):
		e = inside.get(key)
		return e is not None and e[0] <= cell[0] < e[2] and e[1] <= cell[1] < e[3]

	nearest = {}
	queue = [cell for cell, o in owners.items() if o]
	for cell in queue:
		nearest[cell] = owners[cell]
	head = 0
	while head < len(queue):
		c, r = queue[head]
		head += 1
		for n in ((c + 1, r), (c - 1, r), (c, r + 1), (c, r - 1)):
			if n in owners and n not in nearest and owners[n] is None and within(nearest[(c, r)], n):
				nearest[n] = nearest[(c, r)]
				queue.append(n)
	for name in names:
		key = next(k for k, z in zones.items() if z["name"] == name)
		c0, r0, c1, r1 = extents[key]
		cols, rows = c1 - c0, r1 - r0
		listed = [key]
		cells = bytearray(cols * rows)
		own = inside_square = 0
		sq = squares[key]
		for r in range(rows):
			for c in range(cols):
				o = owners[(c0 + c, r0 + r)]
				sea = o is None
				who = nearest.get((c0 + c, r0 + r), "") if sea else o
				if who:
					if who not in listed:
						listed.append(who)
					v = 1 + listed.index(who)
				else:
					v = 0
				cells[r * cols + c] = v | (0x80 if sea else 0)
				if who == key and not sea:
					own += 1
					x, z = (c0 + c + 0.5) * STEP, (r0 + r + 0.5) * STEP
					if sq[0] <= x < sq[2] and sq[1] <= z < sq[3]:
						inside_square += 1
		header = {
			"name": name, "plan_key": key, "continent": zones[key]["continent"], "square": list(sq),
			"origin": [c0 * STEP, r0 * STEP], "step": STEP, "cols": cols, "rows": rows,
			"zones": [zones[k]["name"] for k in listed],
			"land_yards": own * STEP * STEP, "land_outside_square": round(1 - inside_square / max(own, 1), 3),
		}
		os.makedirs(OUT, exist_ok=True)
		base = os.path.join(OUT, key_for(name))
		with open(base + ".json", "w", encoding="utf-8") as f:
			json.dump(header, f, indent="\t")
			f.write("\n")
		with open(base + ".bin", "wb") as f:
			f.write(bytes(cells))
		print("%-16s %dx%d cells from (%d, %d), land %d sq yd, %.0f%% outside its square" % (
			name, cols, rows, c0 * STEP, r0 * STEP, own * STEP * STEP, header["land_outside_square"] * 100))


def main():
	wanted = sys.argv[1:] or BUILT
	for continent, offset in dm.OFFSETS.items():
		zones, land = continent_land(continent)
		names = [n for n in wanted if any(z["name"] == n for z in zones.values())]
		if names:
			export_continent(names, zones, land, offset)


if __name__ == "__main__":
	main()
