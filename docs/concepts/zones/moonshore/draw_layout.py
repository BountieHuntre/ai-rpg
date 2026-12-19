"""Draws Moonshore's layout concept (classic's Darkshore). Run:
	python docs/concepts/zones/moonshore/draw_layout.py
then render it:
	<console exe> --path C:/ai-rpg -s res://docs/concepts/zones/render_layout.gd -- moonshore"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
from concept_draw import Layout, WATER  # noqa: E402

L = Layout(HERE, "Moonshore", own="#8fa8a0", k=0.42)
L.square([-1200, -4100, -200, -3100])
L.neighbours([("Eldergrove Isle", -1360, -4500), ("Starfall Glade", -280, -4700), ("Rotwood", -150, -3700), ("Dimwood", -700, -2540), ("the Veiled Sea", -1360, -3000)])

# Ground: dark blue-green elven woods, moss and pale rock; ruins in the north.
L.patches([(-750, -4450, 200, 150), (-650, -3650, 180, 140)], "#7a9090")  # ruins and old woods
L.patches([(-850, -2850, 250, 120)], "#6f7f88")  # the dusky south

# The Cliffwater Mere and its river to the sea; the Owlfolk Isle in the mere.
L.circle(-850, -4250, 120, WATER, "none", 0)
L.circle(-850, -4250, 45, "#8fa8a0", "#2a4a40", 1)
L.shapes.append({"name": "the Cliffwater Mere", "kind": "water", "at": [-850, -4250], "radius": 120})
L.text(-850, -4120, "the Cliffwater Mere", 11, "#1a3a48", bold=True)
L.river("the Cliffwater", [(-970, -4220), (-1080, -4120), (-1180, -4060), (-1260, -4040)])

# The ferry: Eldergrove's Eastern Strand to Starhaven across the channel.
L.line([(-1390, -3820), (-1225, -3820)], "#2a2a5a", 2.0, 'stroke-dasharray="6 4"')
L.text(-1300, -3770, "the ferry", 10, "#1a1a4a", bold=True)
L.shapes.append({"name": "the ferry", "kind": "ferry", "line": [[-1390, -3820], [-1225, -3820]]})
L.text(-1330, -3870, "Eldergrove's pier", 9, "#1a1a4a", bold=True)

ROADS = [
	("the Shore Road", [(-700, -2600), (-720, -2760), (-800, -3000), (-900, -3300), (-950, -3600), (-1050, -3780), (-1150, -3820)]),
	("the north road", [(-1050, -3780), (-950, -3950), (-720, -4080), (-660, -4300), (-760, -4520)]),
	("the Rotwood road", [(-900, -3300), (-650, -3370), (-400, -3400), (-200, -3400)]),
]
for name, pts in ROADS:
	L.road(name, pts)
L.pass_("to Dimwood", -700, -2600, False, dz=-24)
L.pass_("to the Rotwood", -200, -3400, False)

L.town("Starhaven", -1150, -3820, 50, "the hub: bowers, inn, harbour")
WILD = [
	("the Ruins of Elathien", -780, -4540, 70, "Tidescale naga, 18-20"),
	("the Tower of Vaelthas", -430, -4330, 40, "Dusk cultists, 17-19"),
	("the Owlfolk Isle", -850, -4250, 0, "owlfolk, 13-16"),
	("the Sunken Spire", -580, -4080, 50, "ghosts and cultists, 12-14"),
	("the Ithral Ruins", -730, -3650, 60, "restless highborne ghosts, 14-17"),
	("Mossback Den", -420, -3560, 55, "Mossback bearfolk, 15-18"),
	("the Hazeshore", -1180, -3480, 45, "Greywater mirefin, crabs, 12-15"),
	("the Old Grove", -620, -3080, 55, "rotting barklings, 17-19"),
	("Pellwick's Dig", -1150, -3120, 40, "a dig on the shore, quests, 16-18"),
	("the Duskwater Vale", -1000, -2850, 60, "Dusk cultists, 18-20"),
	("the Fallen Glaive", -620, -2760, 55, "the crashed glaive, cultists, 19-20"),
]
for args in WILD:
	L.wild(*args)
L.roamers([(-1000, -4000, "tallbirds, crabs 10-12"), (-600, -3850, "shadecats, bears 13-15"),
	(-850, -3450, "thistle bears, shadecats 15-17"), (-450, -2950, "bears, tallbirds 18-20")])
L.save()
