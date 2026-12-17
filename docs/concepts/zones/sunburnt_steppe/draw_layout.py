"""Draws the Sunburnt Steppe's layout concept (layout.svg) in world yards,
north up, over its land as the world map gives it (land.bin/land.json, from
tools/world/export_zone_land.py). Also writes shapes.json, which the game's
`concept sunburnt_steppe` command holds the built zone to, and labels.json for
render_layout.gd. Run: python docs/concepts/zones/sunburnt_steppe/draw_layout.py
then render it with
<console exe> --path C:/ai-rpg -s res://docs/concepts/zones/sunburnt_steppe/render_layout.gd"""
import json
import math
import os

HERE = os.path.dirname(os.path.abspath(__file__))
LAND = json.load(open(os.path.join(HERE, "land.json"), encoding="utf-8"))
CELLS = open(os.path.join(HERE, "land.bin"), "rb").read()
X0, Z0 = LAND["origin"]
STEP = LAND["step"]
COLS, ROWS = LAND["cols"], LAND["rows"]
K = 0.32  # pixels a yard
W, H = round(COLS * STEP * K), round(ROWS * STEP * K)
out = []
labels = []
shapes = []


def p(x, z):
	return "%.1f,%.1f" % ((x - X0) * K, (z - Z0) * K)


def poly(pts, fill, stroke="none", sw=0, extra=""):
	out.append('<polygon points="%s" fill="%s" stroke="%s" stroke-width="%s" %s/>' % (" ".join(p(*q) for q in pts), fill, stroke, sw, extra))


def line(pts, stroke, sw, extra=""):
	out.append('<polyline points="%s" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round" %s/>' % (" ".join(p(*q) for q in pts), stroke, sw, extra))


def circle(x, z, r, fill, stroke="#3a2a10", sw=1.0, extra=""):
	out.append('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s" stroke="%s" stroke-width="%s" %s/>' % ((x - X0) * K, (z - Z0) * K, r * K, fill, stroke, sw, extra))


def text(x, z, s, size=11, fill="#2a1a08", bold=False, anchor="middle"):
	labels.append([(x - X0) * K, (z - Z0) * K, s, size, fill, bold, anchor])


# The land: the Steppe's own, its neighbours', highland and sea.
OWN, OTHER, HIGH, SEA = "#dcc07a", "#b9a17e", "#8a6a50", "#6f9bb0"
for r in range(ROWS):
	run_start, run_col = 0, None
	for c in range(COLS + 1):
		v = CELLS[r * COLS + c] if c < COLS else None
		col = None if v is None else (SEA if v & 0x80 else OWN if v & 0x7F == 1 else HIGH if v & 0x7F == 0 else OTHER)
		if col != run_col:
			if run_col is not None:
				out.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s"/>' % (run_start * STEP * K, r * STEP * K, (c - run_start) * STEP * K + 0.4, STEP * K + 0.4, run_col))
			run_start, run_col = c, col
for name, x, z in [("Dimwood", 300, -1830), ("Redsand Coast", 1450, -1800), ("Cragspire Peaks", -360, -1250),
		("The Tallgrass", -360, 700), ("Fogmarsh", 1450, -800), ("The Hundred Spires", 400, 1100), ("the sea", 1500, 600)]:
	text(x, z, name, 12, "#4a3a28", anchor="middle")
# The zone's planned rectangle, and the square its edge mountains are laid round.
poly([(-300, -1600), (1300, -1600), (1300, 1000), (-300, 1000)], "none", "#5a3a18", 1.2, 'stroke-dasharray="7 5"')
poly([(-300, -1100), (1300, -1100), (1300, 500), (-300, 500)], "none", "#5a3a18", 0.8, 'stroke-dasharray="2 4"')
text(-280, -1080, "the zone's square (edge mountains)", 9, "#5a3a18", anchor="start")

# Ground: dry gold grass everywhere; darker scrub and thornwood in patches,
# red rock where the land breaks into hills and the cliffs at the edges.
for (x, z, rx, rz) in [(-100, -1250, 150, 110), (650, -1350, 130, 90), (900, -1000, 120, 120), (-150, -600, 110, 150),
		(1150, -250, 110, 90), (350, 650, 200, 150), (-150, 850, 160, 110), (900, 750, 140, 110)]:
	out.append('<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="#c9a865" opacity="0.7"/>' % ((x - X0) * K, (z - Z0) * K, rx * K, rz * K))

# The water: the oases and the pools, and the sea's harbour.
WATER = "#7fb0c0"
for name, x, z, r in [("the Lost Pools", 150, -1000, 45), ("the Greenwater Oasis", 260, -330, 70), ("the Brackish Oasis", 620, 300, 80)]:
	circle(x, z, r, WATER, "#3a5a68", 1.0)
	shapes.append({"name": name, "kind": "water", "at": [x, z], "radius": r})

# The roads: the Gold Road north to south through the Waymeet, and its
# branches to every pass, Rustwater and Camp Hornwatch.
ROAD = "#8a6438"
ROADS = [
	("the Gold Road", [(200, -1530), (215, -1465), (240, -1350), (330, -1150), (450, -900), (500, -700), (520, -400), (480, -50), (430, 300), (460, 650), (500, 930)]),
	("the Redsand road", [(500, -700), (700, -850), (950, -1100), (1150, -1400), (1230, -1500)]),
	("the Fogmarsh road", [(950, -1100), (1100, -850), (1230, -700)]),
	("the Cragspire road", [(500, -700), (250, -780), (0, -860), (-230, -900)]),
	("the harbour road", [(520, -400), (800, -250), (1100, -50), (1300, 200), (1430, 300)]),
	("the Hornkin road", [(430, 300), (200, 380), (0, 450), (-230, 400)]),
]
for name, pts in ROADS:
	line(pts, ROAD, 3.0, 'stroke-dasharray="1 0"')
	shapes.append({"name": name, "kind": "road", "line": pts})
# The passes, where the roads leave the zone.
for name, x, z, opened in [("to Dimwood", 200, -1600, False), ("to the Redsand Coast", 1300, -1500, True), ("to Fogmarsh", 1300, -700, False),
		("to Cragspire Peaks", -300, -900, False), ("to the Tallgrass", -300, 400, True), ("to the Hundred Spires", 500, 1000, False)]:
	circle(x, z, 18, "#f4e4c0" if opened else "#9a8a70", "#3a2a10", 1.5)
	text(x, z + 18, name + ("" if opened else " (shut)"), 9, "#3a2a10", anchor="middle")
	shapes.append({"name": name, "kind": "pass", "at": [x, z], "open": opened})

# Towns: the Waymeet, Rustwater Harbour, Camp Hornwatch, Thorn Watch and the
# North Rampart.
TOWN = "#7a3a20"
for name, x, z, r, note in [
	("the Waymeet", 500, -700, 60, "the Horde's crossroads fort: inn, vendors, quests"),
	("Rustwater Harbour", 1430, 300, 55, "a goblin port: wharf, inn, vendors"),
	("Camp Hornwatch", 0, 450, 55, "Hornkin tipis and a totem"),
	("Thorn Watch", 1150, -1420, 35, "an orc watch post"),
	("the North Rampart", 215, -1465, 35, "an orc palisade gate"),
]:
	circle(x, z, r, "#e8d2a0", TOWN, 2.2)
	circle(x, z, r * 0.18, TOWN, TOWN, 1)
	text(x, z - r - 6, name, 13, TOWN, bold=True)
	text(x, z + r + 16, note, 9, "#3a2a10")
	shapes.append({"name": name, "kind": "place", "at": [x, z], "radius": r})

# The wild places: who lives where, by level from the north (10) to the
# south (25).
CAMP = "#3a2a10"
WILD = [
	("the Gloomcrag", -100, -1250, 70, "Ember Cult, 12-15"),
	("the Oilmire", 650, -1350, 60, "Goldtooth derrick, 13-15"),
	("the Lost Pools", 150, -1000, 0, "steppe tallbirds, crocs, 11-13"),
	("Thornhide Kraal", 820, -1070, 60, "Thornhide tuskfolk, 11-14"),
	("the Wailwing Cliffs", -150, -600, 70, "Wailwing harpies, 13-17"),
	("Dunestride Crag", 1180, -930, 55, "Dunestride centaurs, 12-16"),
	("the Greenwater Oasis", 260, -330, 0, "oasis beasts, 14-17"),
	("the Weeping Caves", 150, -440, 22, "dungeon (17-24): its mouth, sealed for now"),
	("Rockpick Mine", 1150, -250, 50, "Goldtooth miners, 15-17"),
	("the Raptor Grounds", 780, -60, 80, "Sunstripe raptors, 15-18"),
	("Brinecutter Beach", 1410, 640, 55, "Brinecutter corsairs, 14-17"),
	("the Brackish Oasis", 620, 300, 0, "oasis beasts, Dunestride, 18-21"),
	("the Field of Giants", 350, 650, 110, "thunder lizards, 20-24"),
	("Baelgrund Dig", 900, 750, 70, "dwarf diggers, 20-24"),
	("the Bramblethorn", -150, 850, 90, "Briartusk tuskfolk, 22-25"),
	("the Bramble Warrens", 120, 900, 22, "dungeon (29-38): its mouth, sealed for now"),
]
for name, x, z, r, note in WILD:
	if r > 0:
		circle(x, z, r, "none", CAMP, 1.2, 'stroke-dasharray="4 3"')
	if "dungeon" in note:
		circle(x, z, 9, "#3a1a10", "#1a0a04", 1.2)
		circle(x, z, 4, "#e05a20", "none", 0)
	text(x, z - max(r, 22) - 6, name, 11, CAMP, bold=True)
	text(x, z + max(r, 22) + 26, note, 8, "#3a2a10")
	if r > 0 or "dungeon" in note:
		shapes.append({"name": name, "kind": "place", "at": [x, z], "radius": max(r, 22)})
# Beasts roam the open grass between: plainsrunners (zebras), tallbirds,
# prowlers (lions), dusthorn kodos in the south, hyenas.
for x, z, s in [(300, -1250, "plainsrunners, tallbirds 10-12"), (800, -600, "prowlers, plainsrunners 12-15"),
		(-50, -150, "dusthorn calves, hyenas 15-18"), (850, 350, "dusthorns, prowlers 18-22"), (700, 900, "thunder lizards 22-25")]:
	text(x, z, s, 9, "#5a4a28", anchor="middle")

# A thornwood tree, the new tree, drawn at the corner: a flat crown of
# small leaves on a crooked, forking trunk.
TX, TZ = 1120, 880
line([(TX, TZ + 60), (TX, TZ + 10), (TX - 30, TZ - 20)], "#5a3a20", 3)
line([(TX, TZ + 10), (TX + 35, TZ - 15)], "#5a3a20", 3)
out.append('<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="#7a8a40" stroke="#3a4a18"/>' % ((TX - X0) * K, (TZ - 25 - Z0) * K, 70 * K, 14 * K))
text(TX, TZ + 80, "thornwood: flat-topped, the steppe's tree", 8, "#3a2a10")

# Title, compass.
text(X0 + COLS * STEP / 2, Z0 + 40, "The Sunburnt Steppe (concept layout, world yards)", 18, "#2a1a08", bold=True)
text(X0 + COLS * STEP - 120, Z0 + ROWS * STEP - 40, "N \u2191", 14, bold=True)
out.append('<rect x="0" y="0" width="%d" height="%d" fill="none" stroke="#2a1a08" stroke-width="3"/>' % (W, H))

svg = '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">%s</svg>' % (W, H, W, H, "".join(out))
with open(os.path.join(HERE, "layout.svg"), "w", encoding="utf-8") as f:
	f.write(svg)
with open(os.path.join(HERE, "labels.json"), "w", encoding="utf-8") as f:
	json.dump(labels, f)
with open(os.path.join(HERE, "shapes.json"), "w", encoding="utf-8") as f:
	json.dump({"zone": "The Sunburnt Steppe", "shapes": shapes}, f, indent="\t")
print("layout.svg")
