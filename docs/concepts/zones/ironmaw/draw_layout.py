"""Draws Ironmaw Hold's layout concept (layout.svg) in world yards: x 2250 to
3050, z -2600 to -1800, north up. Run: python docs/concepts/zones/ironmaw/draw_layout.py
then render it with render_layout.gd (labels.json carries the text)."""
import json
import math
import os

X0, Z0, S = 2250, -2600, 800
out = []
labels = []


def p(x, z):
	return "%.0f,%.0f" % (x - X0, z - Z0)


def poly(pts, fill, stroke="none", sw=0, extra=""):
	out.append('<polygon points="%s" fill="%s" stroke="%s" stroke-width="%s" %s/>' % (" ".join(p(*q) for q in pts), fill, stroke, sw, extra))


def line(pts, stroke, sw, extra=""):
	out.append('<polyline points="%s" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round" %s/>' % (" ".join(p(*q) for q in pts), stroke, sw, extra))


def circle(x, z, r, fill, stroke="#3a1a10", sw=1.2):
	out.append('<circle cx="%.0f" cy="%.0f" r="%.0f" fill="%s" stroke="%s" stroke-width="%s"/>' % (x - X0, z - Z0, r, fill, stroke, sw))


def text(x, z, s, size=12, fill="#2a140c", bold=False, anchor="middle"):
	labels.append([x - X0, z - Z0, s, size, fill, bold, anchor])


def blob(cx, cz, rx, rz, wobble=0.12, seed=0, n=28):
	pts = []
	for i in range(n):
		a = i / n * math.tau
		r = 1 + wobble * math.sin(a * 3 + seed) + wobble * 0.6 * math.sin(a * 5 + seed * 2)
		pts.append((cx + math.cos(a) * rx * r, cz + math.sin(a) * rz * r))
	return pts


# The massif: red rock everywhere but the canyon floor, ridged.
poly([(X0, Z0), (X0 + S, Z0), (X0 + S, Z0 + S), (X0, Z0 + S)], "#a0583a")
for z in range(Z0 + 14, Z0 + S, 30):
	for x in range(X0 + 6, X0 + S, 34):
		out.append('<path d="M%d %d l9 -13 l9 13" fill="none" stroke="#6e3420" stroke-width="1.3"/>' % (x - X0, z - Z0 + 8))
# Redsand's land west of the border, and Emberhollow's south of the square.
poly([(X0, Z0), (2300, Z0), (2300, -1800), (X0, -1800)], "#c98a5a")
text(2272, -2380, "Redsand", 11, anchor="middle")
poly([(2300, -1900), (2700, -1900), (2700, -1800), (2300, -1800)], "#c98a5a")
text(2500, -1830, "Emberhollow (no way through)", 11)
# The shapes the built ground is checked against (shapes.json, the game's
# `concept` command): floors by their outlines, and ways by their lines.
shapes = []
# The canyon floor: every hollow, joined by the Narrows.
FLOOR = "#e2b07a"
for name, shape in [
	("the Anvil Court", blob(2500, -2160, 72, 62, seed=1, n=96)),
	("the Forge Hollow", blob(2660, -2060, 62, 50, seed=2, n=96)),
	("the Spirit Pools", blob(2495, -2030, 55, 45, seed=3, n=96)),
	("the Warlord's yard", blob(2712, -2168, 50, 46, seed=4, n=96)),
]:
	poly(shape, FLOOR, "#5a2a14", 1.5)
	shapes.append({"name": name, "kind": "floor", "rise": 0, "outline": shape})
for name, pts, width in [
	("the gulch", [(2300, -2150), (2360, -2160), (2430, -2160)], 34),
	("the Narrows", [(2540, -2200), (2575, -2250), (2618, -2290), (2660, -2318)], 22),
	("the way east to the Warlord", [(2560, -2160), (2610, -2165), (2665, -2168)], 26),
	("the way to the forges", [(2545, -2120), (2590, -2090), (2620, -2075)], 22),
	("the way to the pools", [(2500, -2105), (2497, -2075)], 22),
]:
	line(pts, FLOOR, width)
	# The gulch climbs to the pass, so only its sides are checked.
	shapes.append({"name": name, "kind": "slope" if name == "the gulch" else "way", "rise": 0, "line": pts, "half": width / 2})
# The Dark Rift: a narrow cleft running north-east, in shadow.
RIFT = [(2640, -2300), (2668, -2330), (2735, -2375), (2752, -2395), (2742, -2402), (2720, -2385), (2650, -2345), (2628, -2312)]
poly(RIFT, "#5a2c20", "#2a0e08", 1.5)
shapes.append({"name": "the Dark Rift", "kind": "floor", "rise": 0, "outline": RIFT})
circle(2745, -2396, 7, "#e05a20", "#2a0e08")
text(2745, -2412, "the Ember Chasm (sealed; the dungeon, later)", 10, "#f4d8b0")
text(2690, -2316, "the Dark Rift", 13, "#f4d8b0", bold=True)
# The Ancestors' Ledge: a raised shelf east of the pools, up steps.
LEDGE = blob(2565, -1985, 32, 20, seed=5, n=96)
poly(LEDGE, "#d39a64", "#5a2a14", 1.5)
shapes.append({"name": "the Ancestors' Ledge", "kind": "floor", "rise": 3.5, "outline": LEDGE})
line([(2540, -2005), (2552, -1995)], "#7a4a2a", 5)
for (x, z) in [(2555, -1980), (2572, -1978), (2588, -1990)]:
	circle(x, z, 3, "#f0d070", "#5a3a10")
text(2575, -1958, "the Ancestors' Ledge", 11, bold=True)
text(2575, -1946, "(graveyard; Lanternbearers)", 9)
# The gate across the canyon mouth, and the walls of spiked iron and logs.
line([(2432, -2200), (2432, -2120)], "#2a2a2a", 7)
for dz in (-38, 38):
	circle(2432, -2160 + dz, 8, "#3a3a3a")
text(2420, -2210, "the Iron Gate", 11, bold=True)
# The Skyport: a tower on the north rim above the gate, its ramp from the gulch.
line([(2360, -2172), (2372, -2200), (2350, -2222), (2380, -2240), (2395, -2262)], "#7a4a2a", 5)
circle(2402, -2272, 12, "#5a5a5a")
shapes.append({"name": "the Skyport's ledge", "kind": "platform", "outline": blob(2402, -2272, 12, 12, wobble=0, n=48)})
circle(2402, -2272, 5, "#b04020")
text(2402, -2296, "the Skyport", 12, bold=True)
text(2402, -2308, "(airships later)", 9)
# The Undying Flame in the court, the inn, the market stalls.
circle(2500, -2160, 9, "#ff8030", "#6a2a10", 2)
circle(2500, -2160, 4, "#fff0a0", "none")
text(2500, -2178, "the Undying Flame", 10, bold=True)
for (x, z, w, h) in [(2462, -2210, 26, 16), (2536, -2124, 18, 14), (2470, -2122, 16, 12), (2526, -2205, 14, 12)]:
	poly([(x, z), (x + w, z), (x + w, z + h), (x, z + h)], "#7a3a20", "#2a140c", 1)
text(2475, -2222, "the Smoking Tusk (inn)", 10)
text(2500, -2090, "the Anvil Court", 14, bold=True)
text(2500, -2077, "(market, guards, bank later)", 9)
# Round huts and longhouses through the hollows.
for (x, z, r) in [(2455, -2150, 8), (2440, -2185, 6), (2560, -2165, 7), (2625, -2040, 9), (2690, -2040, 7), (2680, -2085, 6),
		(2470, -2030, 6), (2520, -2015, 6), (2468, -2055, 5), (2600, -2268, 6), (2575, -2238, 5)]:
	circle(x, z, r, "#8a4a28")
text(2660, -2015, "the Forge Hollow", 13, bold=True)
text(2660, -2003, "(smithy, forge, professions, Spellswords, weapon master)", 9)
rect = lambda x, z, w, h, f: poly([(x, z), (x + w, z), (x + w, z + h), (x, z + h)], f, "#2a140c", 1)
rect(2645, -2075, 24, 12, "#4a4a4a")
# The Spirit Pools: three pools, troll huts on stilts round them.
for (x, z, r) in [(2480, -2040, 11), (2505, -2022, 9), (2515, -2048, 7)]:
	circle(x, z, r, "#6aa0a8", "#2a4a50")
for (x, z) in [(2455, -2010), (2535, -2002), (2460, -2068)]:
	for d in (-3, 3):
		circle(x + d, z + d, 2, "#5a3018", "none")
text(2495, -1995, "the Spirit Pools", 13, bold=True)
text(2495, -1983, "(Trolls; Falconers' perches)", 9)
# The Warlord's Hall, carved into the east wall, with two great carved warriors.
HALL = [(2752, -2200), (2790, -2210), (2790, -2125), (2752, -2135)]
poly(HALL, "#6a3020", "#2a0e08", 2)
# Cut into the wall: what's round it isn't asked to be walled.
shapes.append({"name": "the Warlord's Hall", "kind": "building", "outline": HALL})
for dz in (-36, 36):
	poly([(2748, -2168 + dz - 6), (2758, -2168 + dz - 6), (2758, -2168 + dz + 6), (2748, -2168 + dz + 6)], "#b06a40", "#2a0e08", 1.2)
text(2712, -2225, "the Warlord's Hall", 13, bold=True)
text(2712, -2213, "(carved into the cliff)", 9)
# The Gravecallers' den and Enchanting in the Rift.
text(2650, -2350, "the Bone Den, Enchanting", 9, "#f4d8b0")
# Ways and frame.
text(2330, -2140, "from the Redsand pass", 10)
text(2900, -2450, "the Iron Crags (mountains to the sea)", 12, "#f4d8b0")
text(2930, -1880, "N ↑", 14, bold=True)
text(2650, -2570, "Ironmaw Hold (concept layout, world yards)", 18, "#f4d8b0", bold=True)
poly([(2300, -2400), (2900, -2400), (2900, -1900), (2300, -1900)], "none", "#f4d8b0", 1.5, 'stroke-dasharray="6 5"')
text(2860, -2388, "the plan's square", 9, "#f4d8b0")
poly([(X0, Z0), (X0 + S, Z0), (X0 + S, Z0 + S), (X0, Z0 + S)], "none", "#2a140c", 3)

svg = '<svg xmlns="http://www.w3.org/2000/svg" width="800" height="800" viewBox="0 0 800 800">%s</svg>' % "".join(out)
here = os.path.dirname(os.path.abspath(__file__))
with open(os.path.join(here, "layout.svg"), "w", encoding="utf-8") as f:
	f.write(svg)
with open(os.path.join(here, "labels.json"), "w", encoding="utf-8") as f:
	json.dump(labels, f)
with open(os.path.join(here, "shapes.json"), "w", encoding="utf-8") as f:
	json.dump({"zone": "Ironmaw Hold", "shapes": [{k: ([[round(a, 2), round(b, 2)] for a, b in v] if k in ("outline", "line") else v) for k, v in each.items()} for each in shapes]}, f, indent="\t")
print("layout.svg")
