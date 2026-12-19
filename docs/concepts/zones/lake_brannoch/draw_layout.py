"""Draws Lake Brannoch's layout concept (classic's Loch Modan). Run:
	python docs/concepts/zones/lake_brannoch/draw_layout.py
then render it:
	<console exe> --path C:/ai-rpg -s res://docs/concepts/zones/render_layout.gd -- lake_brannoch"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
from concept_draw import Layout, WATER  # noqa: E402

L = Layout(HERE, "Lake Brannoch", own="#b9cf8a", k=0.62)
L.square([500, -1400, 1400, -500], "the zone's square (edge mountains); the last 100 yards east by its land")
L.neighbours([("Highpeak", 440, -1100), ("The Greymire Fens", 1250, -1450), ("The Ochre Waste", 1470, -700), ("Cinderreach (no way through)", 1000, -455)])

# Ground: green hills and meadows round the lake, pines on the ridges, rock
# in the south's troggs' valley and up the dam's gorge.
L.patches([(640, -650, 120, 110), (1250, -1200, 130, 120), (650, -1250, 120, 110)], "#9fb878")  # pine ridges
L.patches([(850, -580, 160, 70)], "#b8a888")  # the troggs' valley

# The lake: one long water held by the dam at its north end, made of
# overlapping rounds as the zones' lakes are.
for x, z, r in [(1050, -1180, 110), (1080, -1050, 130), (1060, -900, 120), (1000, -780, 90)]:
	L.circle(x, z, r, WATER, "none", 0)
L.text(1060, -980, "Lake Brannoch", 13, "#1a3a48", bold=True)
L.shapes.append({"name": "Lake Brannoch", "kind": "water", "at": [1060, -980], "radius": 110})
L.circle(1110, -980, 26, "#b9cf8a", "#3a5a20", 1)  # the isle
L.text(1110, -950, "the Fisher's Isle", 8, "#1a3a48")
L.river("the spillway", [(1000, -1300), (1000, -1400)], 3)

ROADS = [
	("the King's Road", [(500, -950), (600, -950), (700, -920), (800, -900), (880, -760), (950, -640), (1100, -620), (1300, -760), (1500, -950)]),
	("the dam road", [(700, -920), (820, -1050), (900, -1200), (960, -1290), (1000, -1400)]),
	("the mine track", [(820, -1050), (720, -1180), (700, -1250)]),
]
for name, pts in ROADS:
	L.road(name, pts)
L.pass_("to Highpeak", 500, -950, True, " (open: the Southgate opens)")
L.pass_("to the Greymire Fens", 1000, -1400, False, dz=-24)
L.pass_("to the Ochre Waste", 1500, -950, False)

L.town("Brannoch Hold", 720, -900, 50, "the hub: hall, inn, smithy")
L.wild("the Great Dam", 1000, -1310, 45, "the dwarves' dam; Ashgrim saboteurs 15-17")
WILD = [
	("the Kings' Gate", 540, -950, 0, "two great dwarf statues by the pass"),
	("the Silvervein Mine", 700, -1250, 45, "burrowlings in a lair, 12-15"),
	("the Gorlash Mound", 1300, -1200, 70, "ogres, 16-20"),
	("the Rangers' Lodge", 1280, -880, 35, "the elves' hunting lodge, quests"),
	("Ironvein Dig", 1300, -620, 55, "Ashgrim diggers, a dig, 16-19"),
	("the Shalebreak Valley", 850, -580, 70, "Shalebreak troggs, 11-15"),
	("Bearback Ridge", 620, -650, 55, "bears, 13-16"),
	("the Lakeshore farm", 860, -720, 28, "a farm, boars, 10-12"),
]
for args in WILD:
	L.wild(*args)
L.roamers([(620, -1100, "boars, spiders 10-12"), (1250, -1020, "boars, bears 14-17"), (1000, -680, "crocodiles by the shore 12-15"),
	(1380, -1350, "ogre wanderers 17-20")])
L.save()
