"""Writes the Dunmarch's layout spec (layout_spec.json) from its concept
drawing's places, for tools/zones/layout_from_json.gd:
	python docs/concepts/zones/the_dunmarch/make_spec.py
	<console exe> --headless --path C:/ai-rpg -s res://tools/zones/layout_from_json.gd -- docs/concepts/zones/the_dunmarch/layout_spec.json dunmarch
Places, flats, hills and roads are the drawing's (draw_layout.py), moved
only where the world map's coast lies elsewhere (Gullcove and the Drowned
Lighthouse sit on the shore). Spawns are classic Westfall's creatures by
place (creature_template entries)."""
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))

# [name, key, [x, z], radius, height]: levelled ground the builders place by.
FLATS = [
	["Saltmere Watch", "WATCH", [-1100, 1600], 55, 20.0],
	["Gullcove", "GULLCOVE", [-1825, 1500], 34, 3.2],
	["the Pellmoor farm", "PELLMOOR", [-800, 1100], 45, 5.0],
	["the Tolley stead", "TOLLEY", [-900, 1290], 40, 5.0],
	["the Marlow farm", "MARLOW", [-1300, 1330], 50, 5.0],
	["Sandcliff Quarry", "QUARRY", [-1620, 1200], 45, 7.0],
	["the Hedley stead", "HEDLEY", [-650, 1300], 40, 5.5],
	["the Alder farm", "ALDER", [-1430, 1680], 45, 5.0],
	["the Barren Acre", "BARREN", [-700, 1550], 55, 5.0],
	["the Drowned Lighthouse", "LIGHTHOUSE", [-2055, 1930], 30, 5.0],
	["the Mill at Brack", "MILL", [-1250, 2000], 75, 4.0],
	["the Knife Hills camp", "KNIFE", [-950, 2110], 40, 15.0],
	["Hollin's Rest", "HOLLIN", [-1500, 2050], 35, 5.0],
	["Rookhole Mine", "ROOKHOLE", [-1600, 950], 24, 6.0],
]

# [name, [x, z], radius] for places named on maps and by bots.
PLACES = [
	["Saltmere Watch", [-1100, 1600], 70],
	["Gullcove", [-1825, 1500], 55],
	["the Pellmoor farm", [-800, 1100], 60],
	["the Tolley stead", [-900, 1290], 55],
	["the Marlow farm", [-1300, 1330], 70],
	["Sandcliff Quarry", [-1620, 1200], 75],
	["the Hedley stead", [-650, 1300], 55],
	["the Alder farm", [-1430, 1680], 60],
	["the Barren Acre", [-700, 1550], 75],
	["the Dun Flats", [-750, 1930], 150],
	["the Drowned Lighthouse", [-2055, 1930], 50],
	["the Mill at Brack", [-1250, 2000], 95],
	["the Undermines", [-1275, 2045], 12],
	["the Knife Hills", [-960, 2120], 120],
	["Hollin's Rest", [-1500, 2050], 50],
	["Rookhole Mine", [-1600, 930], 50],
	["the Brack Water", [-1450, 1975], 40],
]

# [name, [x, z], radius, height]: rises the ground takes before its flats.
HILLS = [
	["Saltmere Hill", [-1100, 1600], 140, 15.0],
	["the Knife Hills", [-950, 2140], 130, 20.0],
	["the Knife Hills west", [-1070, 2170], 85, 14.0],
	["the Knife Hills east", [-820, 2110], 80, 13.0],
	["Sandcliff", [-1650, 1185], 130, 22.0],
	["Rookhole Hill", [-1620, 860], 80, 22.0],
	["the cape", [-2030, 1935], 75, 5.0],
]

ROADS = [
	["the Coast Road", [[-500, 1100], [-650, 1120], [-850, 1150], [-1000, 1300], [-1080, 1480], [-1100, 1600],
		[-1150, 1800], [-1200, 1980], [-1150, 2120], [-1100, 2200]]],
	["the Gloamwood road", [[-1100, 1600], [-900, 1660], [-700, 1700], [-500, 1700]]],
	["the lighthouse track", [[-1150, 1800], [-1450, 1850], [-1750, 1900], [-2055, 1930]]],
	["the quarry track", [[-1000, 1300], [-1300, 1250], [-1600, 1200]]],
	["the mine track", [[-1300, 1250], [-1450, 1080], [-1600, 950]]],
	["the Gullcove track", [[-1450, 1850], [-1650, 1650], [-1825, 1500]]],
]

# The world map's land in 10-yard cells (data/world/zone_land), for setting
# the coast's spawns on the beach rather than in the sea.
_LAND = os.path.join(HERE, "..", "..", "..", "..", "data", "world", "zone_land", "the_dunmarch")
with open(_LAND + ".json", encoding="utf-8") as _f:
	_HEAD = json.load(_f)
with open(_LAND + ".bin", "rb") as _f:
	_CELLS = _f.read()


def _cell(x, z):
	col = int((x - _HEAD["origin"][0]) // _HEAD["step"])
	row = int((z - _HEAD["origin"][1]) // _HEAD["step"])
	if not (0 <= col < _HEAD["cols"] and 0 <= row < _HEAD["rows"]):
		return 0
	return _CELLS[row * _HEAD["cols"] + col]


def own_land(x, z):
	value = _cell(x, z)
	return value & 0x80 == 0 and value & 0x7F == 1


def shore(x, z, inland=14):
	"""The point of the zone's own land nearest (x, z) that lies `inland`
	yards from the sea, so a coast spawn stands on the beach."""
	best, best_d = None, 1e9
	for dx in range(-120, 121, 4):
		for dz in range(-120, 121, 4):
			px, pz = x + dx, z + dz
			if not own_land(px, pz):
				continue
			near_sea = any(_cell(px + ox, pz + oz) & 0x80 for ox in (-inland, 0, inland) for oz in (-inland, 0, inland))
			far_sea = any(_cell(px + ox, pz + oz) & 0x80 for ox in (-6, 0, 6) for oz in (-6, 0, 6))
			if near_sea and not far_sea and dx * dx + dz * dz < best_d:
				best, best_d = [px, pz], dx * dx + dz * dz
	assert best, (x, z)
	return best


# [name, entry, [x, z], radius, count]: classic Westfall's creatures by place,
# levels rising from the north (10) to the south (20).
SPAWNS = [
	# The north fields, by the Harrowfield road: 10-12.
	["Pellmoor scarecrows", 480, [-800, 1110], 40, 7],
	["Pellmoor prowlers", 481, [-770, 1070], 30, 5],
	["the north coyotes", 834, [-680, 1190], 80, 7],
	["the Coast Road coyotes", 834, [-1120, 1150], 80, 6],
	["Tolley fields scarecrows", 36, [-960, 1230], 45, 6],
	["Bristlesnout", 119, [-1060, 1190], 60, 1],
	["the young gorebeaks", 199, [-1000, 1420], 100, 6],
	["the young boars", 454, [-1010, 1350], 90, 7],
	["Marlow smugglers", 95, [-1290, 1320], 40, 8],
	["Marlow trappers", 504, [-1320, 1345], 40, 8],
	["the packleaders", 833, [-1220, 1460], 80, 5],
	["the Hedley scouts", 500, [-660, 1290], 35, 5],
	["the Hedley shamans", 1065, [-640, 1310], 35, 4],
	["the Hedley mongrels", 123, [-620, 1360], 45, 4],
	# Rookhole Mine: the burrowlings, in the lair, and the gnolls at its foot.
	["Rookhole grubbers", 1236, [-1600, 936], 18, 10],
	["Foreman Grubtooth", 1424, [-1600, 928], 8, 1],
	["the Rookhole gnolls", 1426, [-1555, 995], 30, 5],
	# Sandcliff Quarry: 13-17.
	["the quarry laborers", 1727, [-1620, 1178], 18, 5],
	["the quarry looters", 590, [-1600, 1215], 35, 7],
	["the quarry firebrands", 589, [-1640, 1220], 35, 7],
	["the quarry diggers", 824, [-1620, 1240], 35, 5],
	# The middle fields: 13-17.
	["the gorebeaks", 1109, [-1350, 1500], 110, 7],
	["the boars", 157, [-1300, 1560], 100, 8],
	["the Grim Thresher", 573, [-1250, 1420], 60, 1],
	["Alder watchers", 114, [-1430, 1690], 50, 7],
	["Alder reapers", 115, [-1450, 1640], 40, 4],
	["Barren Acre watchers", 114, [-700, 1550], 55, 7],
	["Barren Acre scarecrows", 36, [-740, 1590], 45, 4],
	["the Barren herbalists", 501, [-600, 1640], 45, 5],
	["the Barren bruisers", 124, [-620, 1700], 45, 5],
	# The roads south of the Watch: the brigands the Watch hunts.
	["the road waylayers", 121, [-1170, 1850], 50, 5],
	["the road bruisers", 449, [-1200, 1930], 45, 5],
	["the Gloamwood roadreavers", 122, [-820, 1690], 55, 5],
	["the Brack roadreavers", 122, [-1160, 2100], 40, 4],
	["the brigand runner", 550, [-1180, 1880], 30, 1],
	# The south: 16-20.
	["the great boars", 547, [-820, 1800], 110, 7],
	["the greater gorebeaks", 154, [-900, 1820], 110, 6],
	["Old Rendtalon", 462, [-800, 1920], 80, 1],
	["the dust devils", 832, [-750, 1930], 120, 8],
	["the Brack spellthieves", 450, [-1250, 1990], 55, 5],
	["the Brack enforcers", 594, [-1230, 2015], 45, 4],
	["the Brack hexers", 619, [-1270, 1975], 45, 4],
	["Corva Delaine", 599, [-1246, 1988], 6, 1],
	["Hollin's ghouls", 846, [-1500, 2050], 35, 6],
	["Hollin's Shade", 572, [-1495, 2045], 10, 1],
	["the Knife Hills raiders", 452, [-1010, 2120], 45, 5],
	["the Knife Hills taskmasters", 98, [-950, 2110], 30, 5],
	["the Knife Hills mystics", 453, [-890, 2140], 40, 5],
	["the Knife Hills overseers", 125, [-960, 2165], 40, 4],
	["Sergeant Gritfang", 506, [-950, 2105], 8, 1],
	# The coast's mirefin and crawlers, from Gullcove south to the lighthouse.
	["the Gullcove tideseers", 456, shore(-1800, 1380), 30, 5],
	["the Gullcove netters", 513, shore(-1840, 1530), 30, 5],
	["the Gullcove shorerunners", 126, shore(-1810, 1420), 35, 5],
	["the coast brawlers", 171, shore(-1870, 1700), 35, 5],
	["the coast spearfishers", 458, shore(-1880, 1770), 35, 5],
	["the coast crawlers", 831, shore(-1850, 1620), 40, 5],
	["Harl Gristmoor", 520, shore(-1890, 1660), 10, 1],
	["the lighthouse seers", 517, shore(-1990, 1900), 30, 4],
	["the lighthouse tidehunters", 127, shore(-2030, 1980), 30, 5],
	["the lighthouse pincers", 1216, shore(-1960, 1860), 35, 5],
	["Old Gloom-Eye", 391, shore(-2060, 2000), 8, 1],
]
for _spawn in SPAWNS:
	assert own_land(*_spawn[2]), _spawn

# [entry, [x, z], radius, count]: Pellmoor's wardrobe in its burnt house (The
# Forgotten Heirloom) and the Sacks of Oats in the north fields (Poor Old
# Blanchy).
CHESTS = [
	[290, [-812, 1090], 1, 1],
	[2724, [-1000, 1250], 140, 8],
]

# [entry, node name, [x, z], facing]: Captain Morrick's hidden treasure, its
# footlocker on the beach south of Gullcove, the old jug on Sandcliff's rim,
# the locked chest by the Brack Water's mouth and the chest on the cape.
QUEST_OBJECTS = [
	[35, "MorricksFootlocker", shore(-1860, 1590, 8), 1.2],
	[34, "MorricksJug", [-1665, 1245], 0.4],
	[33, "MorricksLockedChest", shore(-1860, 1975, 8), 2.0],
	[38, "MorricksChest", shore(-2085, 1955, 8), 2.8],
]

SPEC = {
	"zone_name": "The Dunmarch",
	"climate": "farmland",
	"places": PLACES,
	"flats": FLATS,
	"hills": HILLS,
	"roads": ROADS,
	"woods": [],
	"spawns": SPAWNS,
	"chests": CHESTS,
	"quest_objects": QUEST_OBJECTS,
	"enclosures": [],
}

if __name__ == "__main__":
	with open(os.path.join(HERE, "layout_spec.json"), "w", encoding="utf-8", newline="\n") as out:
		json.dump(SPEC, out, indent="\t")
		out.write("\n")
	print("wrote layout_spec.json")
