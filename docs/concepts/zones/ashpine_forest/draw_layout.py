"""Draws Ashpine Forest's layout concept (classic's Silverpine Forest). Run:
	python docs/concepts/zones/ashpine_forest/draw_layout.py
then render it:
	<console exe> --path C:/ai-rpg -s res://docs/concepts/zones/render_layout.gd -- ashpine_forest"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
from concept_draw import Layout, WATER  # noqa: E402

L = Layout(HERE, "Ashpine Forest", own="#9aa88a", k=0.45)
L.square([-2300, -3600, -1100, -2400])
L.neighbours([("Duskmoor Glades", -1980, -3640), ("Hallowbrook Foothills", -980, -3000), ("Wolfcrag Peaks", -1000, -3680), ("the Grey Sea", -2900, -2900)])

# Ground: grey-green pine forest nearly everywhere, darker and denser in the
# south round the keep; rocky hills in the north-west; grass round the farms.
L.patches([(-2000, -2500, 300, 160), (-1550, -2300, 180, 110)], "#7d8a70")  # the dark south woods
L.patches([(-2250, -3420, 170, 130)], "#8f8a7a")  # the north-west hills
L.patches([(-1780, -3420, 120, 90), (-1950, -2820, 110, 80)], "#b0b48a")  # the farms' fields

# Shrouded Lake, with the Lone Isle in it.
for x, z, r in [(-1380, -3280, 150), (-1300, -3130, 110)]:
	L.circle(x, z, r, WATER, "none", 0)
L.circle(-1360, -3300, 45, "#9aa88a", "#3a4a28", 1)
L.text(-1300, -3110, "Shrouded Lake", 13, "#1a3a48", bold=True)
L.shapes.append({"name": "Shrouded Lake", "kind": "water", "at": [-1300, -3130], "radius": 100})

ROADS = [
	("the North Road", [(-1700, -3600), (-1720, -3400), (-1800, -3200), (-1850, -3000), (-1800, -2800), (-1700, -2560), (-1850, -2430), (-2150, -2380), (-2260, -2360)]),
	("the Hallowbrook road", [(-1830, -3080), (-1620, -3020), (-1420, -2990), (-1250, -3020), (-1100, -3100)]),
	("the Grave Watch path", [(-1800, -3190), (-1950, -3150)]),
]
for name, pts in ROADS:
	L.road(name, pts)
L.pass_("to the Duskmoor Glades", -1700, -3600, True, " (open: its gate goes)", dz=-24)
L.pass_("to Hallowbrook", -1100, -3100, False)

L.town("the Grave Watch", -1950, -3150, 50, "the hub: barrow-halls among the graves")
WILD = [
	("the Ruined Mill", -1760, -3420, 60, "Grimhide gnolls, 10-12"),
	("the Webbed Dark", -2250, -3430, 40, "a spider lair, 11-13"),
	("the Saltreach Hollow", -2530, -3180, 55, "Tidefin mirefin, 11-14"),
	("Orrin's Farthing", -1960, -2830, 50, "a lost farm, wolves, 13-15"),
	("the Deepvein Mine", -1200, -2900, 40, "Grimhide in a lair, 13-16"),
	("Thistlemere", -1380, -2730, 70, "the Spireward mages' town, 14-18"),
	("the Lone Isle", -1360, -3300, 0, "the wolfmen's tower, 16-18"),
	("Emberwick", -1700, -2500, 60, "a village of wolfmen by night, 15-19"),
	("the Wolf Lord's Keep", -2290, -2360, 55, "dungeon (22-30): its gate on the crag, sealed for now"),
	("the Peril Pines", -1550, -2250, 55, "wolfmen camps, 17-20"),
	("the Shore of Bones", -2150, -2150, 60, "wolfmen and shellbacks on the south shore, 18-20"),
	("the West Strand", -2560, -2800, 40, "coast, crabs, 12-15"),
]
for args in WILD:
	L.wild(*args)
L.roamers([(-1550, -3450, "wolves, bats 10-12"), (-2000, -2650, "wolves, bears, spiders 13-16"),
	(-1300, -2450, "bears, wolfmen scouts 16-19"), (-2450, -2550, "wolves, wolfmen 18-20")])
L.save()
