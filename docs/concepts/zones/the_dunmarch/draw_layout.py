"""Draws the Dunmarch's layout concept (classic's Westfall). Run:
	python docs/concepts/zones/the_dunmarch/draw_layout.py
then render it:
	<console exe> --path C:/ai-rpg -s res://docs/concepts/zones/render_layout.gd -- the_dunmarch"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
from concept_draw import Layout  # noqa: E402

L = Layout(HERE, "The Dunmarch", own="#d8cf8a", k=0.5)
L.square([-1700, 1000, -500, 2200])
L.neighbours([("Aldgate", -1000, 850), ("Harrowfield", -560, 900), ("Gloamwood", -560, 1640), ("The Thornwild", -1100, 2280), ("the Western Sea", -2120, 1400)])

# Ground: gold stubble and fallow fields, dry dust plains in the south-east,
# hills in the south (the Knife Hills) and sandy cliffs along the coast.
L.patches([(-1200, 1250, 260, 140), (-950, 1450, 180, 120), (-1400, 1750, 160, 120)], "#c9b86a")  # fields
L.patches([(-750, 1950, 200, 170)], "#d9c38a")  # the dust plains
L.patches([(-1050, 2120, 260, 70), (-1600, 1150, 110, 120)], "#b8a070")  # hills

# Water: a creek from the hills to the sea past the lighthouse, and the
# millpond at the Mill at Brack.
L.river("the Brack Water", [(-1080, 2085), (-1170, 2045), (-1300, 1990), (-1430, 1975), (-1560, 1990), (-1700, 2040), (-1820, 2090), (-1990, 2125)])
L.water("the millpond", -1210, 2042, 24, label=False)

ROADS = [
	("the Coast Road", [(-500, 1100), (-650, 1120), (-850, 1150), (-1000, 1300), (-1080, 1480), (-1100, 1600), (-1150, 1800), (-1200, 1980), (-1150, 2120), (-1100, 2200)]),
	("the Gloamwood road", [(-1100, 1600), (-900, 1660), (-700, 1700), (-500, 1700)]),
	("the lighthouse track", [(-1150, 1800), (-1450, 1850), (-1750, 1900), (-2055, 1930)]),
	("the quarry track", [(-1000, 1300), (-1300, 1250), (-1600, 1200)]),
	("the mine track", [(-1300, 1250), (-1450, 1080), (-1600, 950)]),
	("the Gullcove track", [(-1450, 1850), (-1650, 1650), (-1825, 1500)]),
]
for name, pts in ROADS:
	L.road(name, pts)
L.pass_("to Harrowfield", -500, 1100, True, " (open: its gate goes)")
L.pass_("to Gloamwood", -500, 1700, False)
L.pass_("to the Thornwild", -1100, 2200, False)

L.town("Saltmere Watch", -1100, 1600, 55, "the hub: the People's Watch on its hill")
L.town("Gullcove", -1825, 1500, 35, "a fishers' hamlet overrun by mirefin, 12-15")

WILD = [
	("the Pellmoor farm", -800, 1100, 45, "pumpkins, Dunmarch scarecrows 10-11"),
	("Rookhole Mine", -1600, 930, 40, "burrowlings, a lair 11-13"),
	("the Tolley stead", -900, 1290, 40, "a farm holding out, boars 10-12"),
	("the Marlow farm", -1300, 1330, 50, "brigands, scarecrows 12-14"),
	("Sandcliff Quarry", -1620, 1200, 55, "brigand miners, 13-15"),
	("the Hedley stead", -650, 1300, 40, "Ditchjaw gnolls, 12-14"),
	("the Alder farm", -1430, 1680, 45, "harvest reapers, 14-16"),
	("the Barren Acre", -700, 1550, 55, "the fallow farm, scarecrows 14-16"),
	("the Dun Flats", -750, 1950, 0, "dust devils, Ditchjaw, 16-18"),
	("the Drowned Lighthouse", -2055, 1930, 30, "mirefin, Old Gloom-Eye 15-18"),
	("the Mill at Brack", -1250, 2000, 75, "the brigands' town, 16-20"),
	("the Undermines", -1275, 2045, 0, "dungeon (17-26): its mouth under the mill, sealed for now"),
	("the Knife Hills", -950, 2120, 70, "brigand camp, Ditchjaw, 18-20"),
	("Hollin's Rest", -1500, 2050, 35, "a haunted farmstead, 18-20"),
]
for args in WILD:
	L.wild(*args)
L.roamers([(-1000, 1180, "boars, coyotes 10-12"), (-1300, 1450, "fleshrippers, boars 12-15"),
	(-850, 1800, "coyotes, dust devils 15-18"), (-1450, 2150, "boars, fleshrippers 17-20")])
L.save()
