"""Shared drawing for zone layout concepts, in world yards, north up, over the
zone's land as the world map gives it (land.bin/land.json in the zone's
concept folder, from tools/world/export_zone_land.py).

A zone's draw_layout.py makes a Layout, adds its water, roads, passes, towns
and wild places, and calls save(): that writes layout.svg, labels.json (for
render_layout.gd, as Godot's SVG renderer draws no text) and shapes.json,
which the game's `concept <zone>` command holds the built zone to. Render the
picture with
	<console exe> --path C:/ai-rpg -s res://docs/concepts/zones/render_layout.gd -- <concept folder name>
"""
import json
import os

OWN, OTHER, HIGH, SEA = "#cfd6a0", "#b9b08e", "#8a7a60", "#6f9bb0"
WATER = "#7fb0c0"
ROAD = "#8a6438"
TOWN = "#7a3a20"
CAMP = "#3a2a10"


class Layout:
	def __init__(self, folder, title, own=OWN, k=0.4):
		self.dir = folder
		self.title = title
		land = json.load(open(os.path.join(folder, "land.json"), encoding="utf-8"))
		self.land = land
		self.cells = open(os.path.join(folder, "land.bin"), "rb").read()
		self.x0, self.z0 = land["origin"]
		self.step = land["step"]
		self.cols, self.rows = land["cols"], land["rows"]
		self.k = k
		self.w = round(self.cols * self.step * k)
		self.h = round(self.rows * self.step * k)
		self.out = []
		self.labels = []
		self.shapes = []
		self._draw_land(own)

	# Drawing in world yards.
	def p(self, x, z):
		return "%.1f,%.1f" % ((x - self.x0) * self.k, (z - self.z0) * self.k)

	def poly(self, pts, fill, stroke="none", sw=0, extra=""):
		self.out.append('<polygon points="%s" fill="%s" stroke="%s" stroke-width="%s" %s/>' % (" ".join(self.p(*q) for q in pts), fill, stroke, sw, extra))

	def line(self, pts, stroke, sw, extra=""):
		self.out.append('<polyline points="%s" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round" %s/>' % (" ".join(self.p(*q) for q in pts), stroke, sw, extra))

	def circle(self, x, z, r, fill, stroke=CAMP, sw=1.0, extra=""):
		self.out.append('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s" stroke="%s" stroke-width="%s" %s/>' % ((x - self.x0) * self.k, (z - self.z0) * self.k, r * self.k, fill, stroke, sw, extra))

	def ellipse(self, x, z, rx, rz, fill, opacity=0.7):
		self.out.append('<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="%s" opacity="%s"/>' % ((x - self.x0) * self.k, (z - self.z0) * self.k, rx * self.k, rz * self.k, fill, opacity))

	def text(self, x, z, s, size=11, fill="#2a1a08", bold=False, anchor="middle"):
		self.labels.append([(x - self.x0) * self.k, (z - self.z0) * self.k, s, size, fill, bold, anchor])

	def _draw_land(self, own):
		for r in range(self.rows):
			run_start, run_col = 0, None
			for c in range(self.cols + 1):
				v = self.cells[r * self.cols + c] if c < self.cols else None
				col = None if v is None else (SEA if v & 0x80 else own if v & 0x7F == 1 else HIGH if v & 0x7F == 0 else OTHER)
				if col != run_col:
					if run_col is not None:
						self.out.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s"/>' % (
							run_start * self.step * self.k, r * self.step * self.k, (c - run_start) * self.step * self.k + 0.4, self.step * self.k + 0.4, run_col))
					run_start, run_col = c, col

	# What a layout holds, each also a shape for the concept check.
	def square(self, rect, note="the zone's square (edge mountains)"):
		x0, z0, x1, z1 = rect
		self.poly([(x0, z0), (x1, z0), (x1, z1), (x0, z1)], "none", "#5a3a18", 1.2, 'stroke-dasharray="7 5"')
		self.text(x0 + 20, z0 + 24, note, 9, "#5a3a18", anchor="start")

	def neighbours(self, names):
		for name, x, z in names:
			self.text(x, z, name, 12, "#4a3a28")

	def patches(self, items, fill):
		"""Ground patches: (x, z, rx, rz)."""
		for x, z, rx, rz in items:
			self.ellipse(x, z, rx, rz, fill)

	def water(self, name, x, z, r, label=True):
		self.circle(x, z, r, WATER, "#3a5a68", 1.0)
		if label:
			self.text(x, z + 4, name, 10, "#1a3a48", bold=True)
		self.shapes.append({"name": name, "kind": "water", "at": [x, z], "radius": r})

	def river(self, name, pts, width=4.0):
		self.line(pts, WATER, width)
		self.shapes.append({"name": name, "kind": "river", "line": pts})

	def road(self, name, pts):
		self.line(pts, ROAD, 3.0)
		self.shapes.append({"name": name, "kind": "road", "line": pts})

	def pass_(self, name, x, z, opened, how="", dz=34):
		self.circle(x, z, 18, "#f4e4c0" if opened else "#9a8a70", CAMP, 1.5)
		self.text(x, z + dz, name + (how or ("" if opened else " (shut)")), 9, CAMP)
		self.shapes.append({"name": name, "kind": "pass", "at": [x, z], "open": opened})

	def town(self, name, x, z, r, note):
		self.circle(x, z, r, "#e8d2a0", TOWN, 2.2)
		self.circle(x, z, r * 0.18, TOWN, TOWN, 1)
		self.text(x, z - r - 6, name, 13, TOWN, bold=True)
		self.text(x, z + r + 16, note, 9, CAMP)
		self.shapes.append({"name": name, "kind": "place", "at": [x, z], "radius": r})

	def wild(self, name, x, z, r, note):
		if r > 0:
			self.circle(x, z, r, "none", CAMP, 1.2, 'stroke-dasharray="4 3"')
		if "dungeon" in note:
			self.circle(x, z, 9, "#3a1a10", "#1a0a04", 1.2)
			self.circle(x, z, 4, "#e05a20", "none", 0)
		self.text(x, z - max(r, 22) - 6, name, 11, CAMP, bold=True)
		self.text(x, z + max(r, 22) + 22, note, 8, CAMP)
		if r > 0 or "dungeon" in note:
			self.shapes.append({"name": name, "kind": "place", "at": [x, z], "radius": max(r, 22)})

	def roamers(self, items):
		for x, z, s in items:
			self.text(x, z, s, 9, "#5a4a28")

	def save(self):
		self.text(self.x0 + self.cols * self.step / 2, self.z0 + 40, self.title + " (concept layout, world yards)", 18, bold=True)
		self.text(self.x0 + self.cols * self.step - 90, self.z0 + self.rows * self.step - 40, "N \u2191", 14, bold=True)
		self.out.append('<rect x="0" y="0" width="%d" height="%d" fill="none" stroke="#2a1a08" stroke-width="3"/>' % (self.w, self.h))
		svg = '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">%s</svg>' % (self.w, self.h, self.w, self.h, "".join(self.out))
		with open(os.path.join(self.dir, "layout.svg"), "w", encoding="utf-8", newline="\n") as f:
			f.write(svg)
		with open(os.path.join(self.dir, "labels.json"), "w", encoding="utf-8", newline="\n") as f:
			json.dump(self.labels, f)
		with open(os.path.join(self.dir, "shapes.json"), "w", encoding="utf-8", newline="\n") as f:
			json.dump({"zone": self.title, "shapes": self.shapes}, f, indent="\t")
		print(os.path.join(self.dir, "layout.svg"))
