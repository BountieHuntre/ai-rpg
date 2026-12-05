"""Bakes the world map's World view: one sheet of ocean with every continent's
painted map on it where it lies (Kareth west, Aldmark east), so the game's
World view is a single picture rather than one framed map per continent.

Reads the continents' pictures and data (assets/textures/world_map/<continent>.png,
data/world_map/<continent>.json, made by draw_game_map.py, which this leaves
alone), paints the open sea round them with the same paper and sea colours
draw_game_map.py uses (its paper noise is in map yards, so it carries on across
the joins), lays each continent's picture in less its foxed paper edge, blended
into the sea over BLEND pixels, and gives the whole sheet that edge instead.
Writes assets/textures/world_map/world.png and data/world_map/world.json
({ bounds, yards }). Rerun after draw_game_map.py, then re-import.

	python tools/world/draw_world_view.py
"""

import json
import os
import struct
import sys
import zlib

sys.path.insert(0, os.path.dirname(__file__))
import draw_map as dm  # noqa: E402
import draw_game_map as gm  # noqa: E402

CONTINENTS = ["kareth", "aldmark"]
MARGIN = 1200   # yards of open sea round the continents
EDGE = 24       # the continent pictures' foxed paper edge, in pixels, left out
BLEND = 20      # pixels inside that over which a picture fades in from the sea


def read_png(path):
	"""An 8-bit RGB or RGBA PNG as (w, h, rgb bytearray)."""
	with open(path, "rb") as f:
		data = f.read()
	pos = 8
	idat = b""
	w = h = 0
	channels = 3
	while pos < len(data):
		size = struct.unpack(">I", data[pos:pos + 4])[0]
		kind = data[pos + 4:pos + 8]
		body = data[pos + 8:pos + 8 + size]
		if kind == b"IHDR":
			w, h, depth, color = struct.unpack(">IIBB", body[:10])
			assert depth == 8 and color in (2, 6), "8-bit RGB(A) only"
			channels = 3 if color == 2 else 4
		elif kind == b"IDAT":
			idat += body
		pos += 12 + size
	raw = zlib.decompress(idat)
	stride = w * channels
	out = bytearray(w * h * 3)
	prev = bytearray(stride)
	at = 0
	for j in range(h):
		kind = raw[at]
		line = bytearray(raw[at + 1:at + 1 + stride])
		at += 1 + stride
		for i in range(stride):
			a = line[i - channels] if i >= channels else 0
			b = prev[i]
			c = prev[i - channels] if i >= channels else 0
			if kind == 1:
				line[i] = (line[i] + a) & 255
			elif kind == 2:
				line[i] = (line[i] + b) & 255
			elif kind == 3:
				line[i] = (line[i] + (a + b) // 2) & 255
			elif kind == 4:
				p = a + b - c
				pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
				line[i] = (line[i] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
		for i in range(w):
			out[(j * w + i) * 3:(j * w + i) * 3 + 3] = line[i * channels:i * channels + 3]
		prev = line
	return w, h, out


def main():
	yards = gm.YARDS
	charts = []
	for key in CONTINENTS:
		with open(os.path.join(gm.DATA, key + ".json"), encoding="utf-8") as f:
			data = json.load(f)
		w, h, rgb = read_png(os.path.join(gm.PICTURES, key + ".png"))
		charts.append((data["bounds"], w, h, rgb))
	x0 = min(b[0] for b, *_ in charts) - MARGIN
	z0 = min(b[1] for b, *_ in charts) - MARGIN
	x1 = max(b[0] + b[2] for b, *_ in charts) + MARGIN
	z1 = max(b[1] + b[3] for b, *_ in charts) + MARGIN
	w, h = int((x1 - x0) // yards), int((z1 - z0) // yards)
	pixels = bytearray(w * h * 3)
	# The open sea, as draw_game_map.py paints it far from land.
	for j in range(h):
		for i in range(w):
			px, pz = x0 + i * yards, z0 + j * yards
			grain = dm._hash(i, j, 91)
			paper = dm.mix(gm.PAPER, gm.PAPER_DARK, max(0.0, dm.fbm(px, pz, 900, 61) - 0.45) * 1.6 + (grain - 0.5) * 0.12)
			c = dm.mix(paper, gm.SEA_DEEP, 0.75)
			if dm._hash(i // 4, j // 3, 5) > 0.992 and i % 4 != 0 and j % 3 == 0:
				c = dm.mix(c, gm.RIPPLE, 0.45)
			k = (j * w + i) * 3
			pixels[k:k + 3] = bytes(dm.clamp(v) for v in c)
	# Each continent laid in, its own edge left out and its rim faded into the sea.
	for bounds, cw, ch, rgb in charts:
		oi = int(round((bounds[0] - x0) / yards))
		oj = int(round((bounds[1] - z0) / yards))
		for j in range(EDGE, ch - EDGE):
			for i in range(EDGE, cw - EDGE):
				edge = min(i, j, cw - 1 - i, ch - 1 - j) - EDGE
				t = min(1.0, (edge + 1) / BLEND)
				k = (j * cw + i) * 3
				m = ((oj + j) * w + oi + i) * 3
				for n in range(3):
					pixels[m + n] = dm.clamp(pixels[m + n] + (rgb[k + n] - pixels[m + n]) * t)
	# The sheet's own foxed paper edge.
	for j in range(h):
		for i in range(w):
			edge = min(i, j, w - 1 - i, h - 1 - j)
			if edge < 24:
				k = (j * w + i) * 3
				old = tuple(pixels[k:k + 3])
				c = dm.mix(old, gm.PAPER_DARK if edge > 3 else gm.INK, (1 - edge / 24) ** 2 * 0.7 if edge > 3 else 0.6)
				pixels[k:k + 3] = bytes(dm.clamp(v) for v in c)
	dm.write_png(os.path.join(gm.PICTURES, "world.png"), w, h, pixels)
	with open(os.path.join(gm.DATA, "world.json"), "w", encoding="utf-8") as f:
		json.dump({"bounds": [x0, z0, w * yards, h * yards], "yards": yards}, f)
	print("world %dx%d px" % (w, h))


if __name__ == "__main__":
	main()
