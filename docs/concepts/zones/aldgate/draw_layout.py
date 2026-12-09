"""Draws Aldgate's layout concept (layout.svg) in world yards: x -1300 to
-500, z 200 to 1000, north up. Run: python docs/concepts/zones/aldgate/draw_layout.py"""
import json
import os

X0, Z0, S = -1300, 200, 800
out = []
labels = []   # for render_layout.gd, as Godot's SVG renderer draws no text


def p(x, z):
	return "%.0f,%.0f" % (x - X0, z - Z0)


def poly(pts, fill, stroke="none", sw=0, extra=""):
	out.append('<polygon points="%s" fill="%s" stroke="%s" stroke-width="%s" %s/>' % (" ".join(p(*q) for q in pts), fill, stroke, sw, extra))


def line(pts, stroke, sw, extra=""):
	out.append('<polyline points="%s" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round" %s/>' % (" ".join(p(*q) for q in pts), stroke, sw, extra))


def text(x, z, s, size=14, fill="#3a2614", weight="normal", anchor="middle"):
	labels.append([x - X0, z - Z0, s, size, fill, weight == "bold", anchor])
	out.append('<text x="%.0f" y="%.0f" font-family="Georgia, serif" font-size="%d" fill="%s" font-weight="%s" text-anchor="%s">%s</text>' % (x - X0, z - Z0, size, fill, weight, anchor, s))


def rect(x, z, w, h, fill, stroke="#3a2614", sw=1.5, turn=0):
	cx, cz = x - X0 + w / 2, z - Z0 + h / 2
	out.append('<rect x="%.0f" y="%.0f" width="%.0f" height="%.0f" fill="%s" stroke="%s" stroke-width="%s" transform="rotate(%s %.0f %.0f)"/>' % (x - X0, z - Z0, w, h, fill, stroke, sw, turn, cx, cz))


# Land, hills closing in round the city, the bay.
rect(X0, Z0, S, S, "#b89a6a", "none", 0)
poly([(-1190, 270), (-1100, 300), (-740, 300), (-720, 540), (-600, 560), (-480, 575), (-480, 625), (-600, 640), (-720, 640), (-740, 760), (-1120, 760), (-1200, 600)], "#9fb46a")
for z in range(215, 1000, 34):
	for x in range(-1290, -500, 40):
		px, pz = x + 9, z
		if not (-1200 < px < -720 and 260 < pz < 770) and not (px < -1150 and pz < 505) and not (-740 < px and 535 < pz < 650):
			out.append('<path d="M%d %d l9 -14 l9 14" fill="none" stroke="#7a5a32" stroke-width="1.4"/>' % (x - X0, z - Z0 + 8))
poly([(-1300, 215), (-1215, 205), (-1180, 260), (-1150, 330), (-1160, 420), (-1190, 470), (-1240, 505), (-1300, 500)], "#8fa7a8", "#3a4a4a", 2)
text(-1260, 300, "the bay", 13, "#2d4040")
line([(-560, 940), (-640, 850), (-720, 700), (-790, 645), (-1100, 640), (-1140, 600), (-1170, 530), (-1195, 475)], "#6f8f9a", 8)
# Districts, then the walls over them.
WALL = [(-1100, 335), (-1000, 325), (-800, 330), (-790, 350), (-790, 700), (-950, 710), (-1100, 695)]
poly(WALL, "#d8ccb0")
poly([(-900, 341), (-804, 341), (-804, 515), (-900, 515)], "#c9b98a", "#3a2614", 1)
rect(-876, 380, 48, 40, "#a89a84")
rect(-861, 386, 18, 18, "#8a7a64")
rect(-869, 446, 34, 24, "#a89a84")
text(-852, 488, "the King's Keep", 13, weight="bold")
rect(-862, 515, 24, 30, "#bdb19a")
here_plan = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "plan.json"), encoding="utf-8"))
# The Magisters' Quarter's lawns, under the streets and buildings.
rect(-913, 613, 118, 92, "#8fb070", sw=0)
for street in here_plan["streets"]:
	line([tuple(q) for q in street[0]], "#e8dcc0", max(street[1], 3))
for sq in here_plan["squares"]:
	if sq[2] > 0:
		out.append('<circle cx="%.0f" cy="%.0f" r="%.0f" fill="#e8dcc0"/>' % (sq[0] - X0, sq[1] - Z0, sq[2] + 3))
		out.append('<circle cx="%.0f" cy="%.0f" r="2" fill="#6f8f9a"/>' % (sq[0] - X0, sq[1] - Z0))
for b in here_plan["buildings"]:
	poly([tuple(q) for q in b], "#b07a4a", "#3a2614", 0.6)
line([(-790, 645), (-1100, 640)], "#6f8f9a", 8)
for walk in ([(-855, 609), (-858, 641), (-850, 656), (-842, 659)], [(-912, 629), (-880, 631), (-858, 632), (-797, 630)],
		[(-912, 655), (-870, 654), (-858, 650), (-797, 654)], [(-905, 612), (-890, 624), (-880, 631)], [(-905, 690), (-870, 686), (-858, 676)]):
	line(walk, "#d8ccaa", 3)
out.append('<circle cx="%.0f" cy="%.0f" r="22" fill="#d8ccaa"/>' % (-842 - X0, 674 - Z0))
out.append('<circle cx="%.0f" cy="%.0f" r="11" fill="#7a68a8" stroke="#3a2614" stroke-width="1.5"/>' % (-842 - X0, 674 - Z0))
out.append('<circle cx="%.0f" cy="%.0f" r="6" fill="#6f8f9a" stroke="#3a2614" stroke-width="1"/>' % (-884 - X0, 621 - Z0))
for i, (x, z) in enumerate(((-900, 640), (-880, 664), (-905, 676), (-820, 620), (-810, 645), (-885, 697), (-815, 694), (-870, 615), (-830, 640))):
	out.append('<circle cx="%.0f" cy="%.0f" r="4" fill="#4a7a3a"/>' % (x - X0, z - Z0))
text(-855, 618, "the Magisters' Quarter", 11, weight="bold")
text(-842, 698, "the Starward Spire", 10, weight="bold")
text(-1000, 437, "the Old Town", 14, weight="bold")
text(-1000, 452, "the Gilded Gull, the trainers' halls", 10)
text(-1060, 698, "Crafters' Lane", 11, weight="bold")
text(-975, 667, "the Lower Town", 11, weight="bold")
# The Kings' Walk, its shops, the square and the cathedral.
for x in (-812, -828, -872, -888):
	for z in (541, 579):
		out.append('<circle cx="%.0f" cy="%.0f" r="3.5" fill="#e8d890" stroke="#6a5020" stroke-width="1.2"/>' % (x - X0, z - Z0))
text(-850, 566, "the Kings' Walk", 11, weight="bold")
rect(-1049, 551, 80, 18, "#b8b0a0")
rect(-1022, 534, 16, 52, "#b8b0a0")
rect(-960, 547, 13, 13, "#8a7a64")
rect(-960, 560, 13, 13, "#8a7a64")
text(-1010, 530, "Cathedral of the Dawn", 11, weight="bold")
out.append('<circle cx="%.0f" cy="%.0f" r="9" fill="#8fa7a8" stroke="#3a2614" stroke-width="1.2"/>' % (-924 - X0, 560 - Z0))
out.append('<circle cx="%.0f" cy="%.0f" r="3.5" fill="#e8d890" stroke="#6a5020" stroke-width="1.2"/>' % (-924 - X0, 560 - Z0))
text(-924, 584, "the Dawnbringer", 9)
poly(WALL, "none", "#5a4a3a", 5)
for i in range(len(WALL)):
	ax, az = WALL[i]
	bx, bz = WALL[(i + 1) % len(WALL)]
	n = max(int(((bx - ax) ** 2 + (bz - az) ** 2) ** 0.5 / 70), 1)
	for t in range(n):
		x, z = ax + (bx - ax) * t / n, az + (bz - az) * t / n
		if ((x + 790) ** 2 + (z - 560) ** 2) ** 0.5 > 45 and ((x + 1100) ** 2 + (z - 420) ** 2) ** 0.5 > 45:
			out.append('<circle cx="%.0f" cy="%.0f" r="6" fill="#8a7a64" stroke="#3a2614" stroke-width="1.2"/>' % (x - X0, z - Z0))
# The Harbour outside the west wall, the breakwater, lighthouse and lion.
poly([(-1100, 333), (-1150, 333), (-1158, 420), (-1188, 470), (-1130, 545), (-1100, 545)], "#d8ccb0", "#3a2614", 1)
for z in (350, 371, 392, 448, 469, 490, 511, 532):
	rect(-1134 - max(0, z - 440) * 0.25, z - 9, 15, 19, "#a89a84", sw=0.8)
for (sx, sz) in [(-1155, 355), (-1158, 395), (-1168, 440), (-1192, 474)]:
	line([(sx, sz), (sx - 34, sz - 6)], "#8a6a40", 4)
poly([(-1205, 366), (-1175, 371), (-1176, 379), (-1206, 374)], "#6a4a2a", "#3a2614", 1)
text(-1215, 420, "the Harbour", 13, weight="bold", fill="#1d3030")
line([(-1150, 330), (-1205, 280), (-1232, 244)], "#8a7a64", 7)
out.append('<circle cx="%.0f" cy="%.0f" r="5" fill="#e8d890" stroke="#6a5020" stroke-width="1.2"/>' % (-1196 - X0, 288 - Z0))
out.append('<circle cx="%.0f" cy="%.0f" r="5" fill="#ffffff" stroke="#3a2614" stroke-width="1.2"/>' % (-1236 - X0, 238 - Z0))
text(-1225, 228, "lighthouse, Harbour Lion", 10)
# Roads and gates.
line([(-500, 600), (-640, 590), (-790, 560)], "#7a5a32", 5)
for (x, z, name, dx) in [(-790, 560, "Gate of Kings", 0), (-1100, 420, "Harbour Gate", 0)]:
	rect(x - 9, z - 14, 18, 28, "#8a7a64", "#3a2614", 1.5)
	for dz in (-18, 18):
		out.append('<circle cx="%.0f" cy="%.0f" r="8" fill="#8a7a64" stroke="#3a2614" stroke-width="1.2"/>' % (x - X0, z + dz - Z0))
text(-760, 532, "Gate of Kings", 11, weight="bold")
text(-1112, 392, "Harbour Gate", 11, weight="bold")
text(-560, 575, "to Harrowfield", 11)
# Frame and compass.
rect(X0, Z0, S, S, "none", "#3a2614", 3)
text(-1240, 975, "N ↑", 14, weight="bold")
text(-900, 245, "Aldgate (concept layout, world yards)", 18, weight="bold")

svg = '<svg xmlns="http://www.w3.org/2000/svg" width="800" height="800" viewBox="0 0 800 800">%s</svg>' % "".join(out)
here = os.path.dirname(os.path.abspath(__file__))
with open(os.path.join(here, "layout.svg"), "w", encoding="utf-8") as f:
	f.write(svg)
with open(os.path.join(here, "labels.json"), "w", encoding="utf-8") as f:
	json.dump(labels, f)
print("layout.svg")
