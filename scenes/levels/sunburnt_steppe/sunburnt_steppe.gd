class_name SunburntSteppe
extends Zone
## The Horde's third zone on Kareth, standing in for classic's Barrens: a vast
## dry savanna for levels 10 to 25, 1600 yards across and 2600 from north to
## south, joining the Redsand Coast (over the pass by Thorn Watch) to the
## Tallgrass (over the pass by Camp Hornwatch). Its square is the middle 1600
## yards; the land north and south of it is its own through its land file
## (ZoneLand), with the sea along its south-east, where Rustwater Harbour
## stands. The Gold Road runs north to south through the Waymeet, the Horde's
## crossroads fort; the oases, the camps of the tuskfolk, centaurs, harpies,
## goblins, corsairs and dwarves, and two dungeon mouths, sealed for now, lie
## off it (docs/concepts/zones/sunburnt_steppe.md). Built in code from its
## layout, in world coordinates. -Z is north.

const ZONE_NAME := "The Sunburnt Steppe"
const CENTER := Vector2(500, -300)
static var SIZE := 1600.0
## The ground's grid: wider than the other zones', as its land is open and
## gently rolling and four times a Harrowfield.
static var STEP := 4.0
static var WATER_LEVEL := 1.4
static var ROAD_WIDTH := 3.0
static var SEED := 5101

## The oases: [center, radius], cut below the water.
const LAKES := [
	[Vector2(150, -1000), 42.0],
	[Vector2(260, -330), 66.0],
	[Vector2(620, 300), 76.0],
]
## How deep an oasis's bed lies under the water, and how far in its bank
## runs down to it (of its radius).
static var LAKE_DEPTH := 1.6
static var LAKE_BANK := 0.45
## How far round an oasis the grass grows green.
static var OASIS_GREEN := 40.0

const TOWN := Vector2(500, -700)
const TOWN_HEIGHT := 8.0
## The Waymeet's graveyard, by its south gate.
const GRAVEYARD := Vector3(492, TOWN_HEIGHT, -668)
static var GRAVEYARD_FACING := PI

var PLACES: Array = []
var FLATS: Array = []
var WAYMEET := 0
var RAMPART := 1
var THORN_WATCH := 2
var RUSTWATER := 3
var HORNWATCH := 4
var GLOOMCRAG := 5
var OILMIRE := 6
var KRAAL := 7
var DUNESTRIDE := 8
var WEEPING := 9
var ROCKPICK := 10
var BRINECUTTER := 11
var BAELGRUND := 12
var BRAMBLETHORN := 13
var WARRENS := 14
var HILLS: Array = []
var ROADS: Array = []
var SPAWNS: Array = []
var CHESTS: Array = []
## Walled places bots go in and out of by the door (Zone.enclosures).
var ENCLOSURES: Array = []

const RED_ROCK := Color(0.6, 0.36, 0.24)
const TAN_ROCK := Color(0.66, 0.54, 0.4)
const LOG := Color(0.4, 0.27, 0.17)
const HIDE := Color(0.7, 0.56, 0.38)
const DARK_HIDE := Color(0.46, 0.33, 0.22)
const BONE := Color(0.88, 0.84, 0.72)
const IRON := Color(0.32, 0.3, 0.3)
const PLANK := Color(0.55, 0.44, 0.3)
const RUST := Color(0.55, 0.3, 0.18)
const BANNER := Color(0.62, 0.12, 0.1)
const PAINT := [Color(0.62, 0.2, 0.15), Color(0.2, 0.35, 0.55), Color(0.85, 0.75, 0.4), Color(0.25, 0.45, 0.3)]

## The steppe's painted ground (Zone.build_ground's layers): gold grass
## everywhere, dusty dirt on the roads and camps, darker scrub in patches (in
## the cobbles' layer), red rock on steep and high ground, and green grass
## round the oases (in the forest floor's layer).
const GROUND_TEXTURES := {
	"grass_tex": "gold_grass", "forest_tex": "plains_grass", "dirt_tex": "dirt", "cobble_tex": "dry_scrub", "rock_tex": "red_rock",
}
static var ROCK_ATTEMPTS := 7000
## How strongly the scrub patches show through the gold grass (0-1).
static var SCRUB_STRENGTH := 0.45
## Tries for the steppe's trees, and the chance each makes one: thornwoods
## standing alone over the grass, more near the oases, palms on their shores.
static var TREE_ATTEMPTS := 30000
static var THORNWOOD_CHANCE := 0.012
static var OASIS_TREE_CHANCE := 0.25

var _detail := FastNoiseLite.new()
var _road_segments: Array = []


func _init() -> void:
	load_layout()
	_detail.seed = SEED + 1
	_detail.frequency = 0.05
	for line: Array in ROADS:
		for i in line.size() - 1:
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			_road_segments.append([a, b, Rect2(a, Vector2.ZERO).expand(b)])
	continent = "kareth"
	zone_name = ZONE_NAME
	center = CENTER
	size = SIZE
	graveyard = GRAVEYARD
	graveyard_facing = GRAVEYARD_FACING
	hub = TOWN
	hub_name = "the Waymeet"
	places = PLACES
	enclosures = ENCLOSURES
	spawns = SPAWNS
	chests = CHESTS


func _ready() -> void:
	Props.use_texture(LOG, "bark", 2.0)
	Props.use_texture(HIDE, "hide", 2.5)
	Props.use_texture(DARK_HIDE, "hide", 2.5)
	Props.use_texture(RED_ROCK, "red_rock", 3.0)
	Props.use_texture(TAN_ROCK, "tan_rock", 3.0)
	Props.use_texture(PLANK, "planks", 1.5)
	Props.use_texture(Buildings.FLOOR, "planks", 2.0)
	build_ground(STEP, _ground_tint, _ground_layers, GROUND_TEXTURES)
	build_water(WATER_LEVEL, true)
	build_edges()
	_build_waymeet()
	_build_rampart()
	_build_thorn_watch()
	_build_rustwater()
	_build_hornwatch()
	_build_camps()
	_build_sealed_mouths()
	_place_npcs()
	_build_trees()
	_build_rocks()
	_build_clutter()
	spawn_creatures(SEED + 3, "Steppe", [], WATER_LEVEL)
	spawn_objects(SEED + 6, WATER_LEVEL)


## Rockpick Mine, the Goldtooth miners' lair dug into the hill east of its
## flat.
func cave_mouths() -> Array:
	var flat: Vector2 = FLATS[ROCKPICK][0]
	var mouth := flat + Vector2(9.0, -3.0)
	return [[mouth, atan2(66.0, -27.0), "Rockpick Mine", true]]


func _near(at: Vector2, offset: Vector2, y: float) -> Vector3:
	return Vector3(at.x + offset.x, y, at.y + offset.y)


# The Waymeet: the Horde's fort where the Gold Road crosses the roads to the
# Redsand Coast and Cragspire. A palisade ring open at its four roads; the
# inn (its keeper behind the bar) and the warden's hall, both walk-in; round
# huts, a smithy with its forge, watchtowers at the north gate, a war drum,
# the cook's fire and the graveyard of cairns by the south gate.

## Where the palisade opens: the directions (x, z) of the roads leaving the
## fort, and how wide each gap is (radians).
const WAYMEET_GATES := [Vector2(-0.24, -0.97), Vector2(0.07, 1.0), Vector2(0.8, -0.6), Vector2(-0.95, -0.3)]
static var WAYMEET_GATE_GAP := 0.2
static var WAYMEET_WALL := 36.0
## The NPCs' places, filled as the buildings are made: node name -> [at, facing].
var spots := {}


func _build_waymeet() -> void:
	var town := Node3D.new()
	town.name = "Waymeet"
	add_child(town)
	var t := TOWN
	var y := TOWN_HEIGHT
	var sides := 28
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var middle := Vector2(cos((a0 + a1) / 2.0), sin((a0 + a1) / 2.0))
		var open := false
		for gate: Vector2 in WAYMEET_GATES:
			if absf(middle.angle_to(gate.normalized())) < WAYMEET_GATE_GAP:
				open = true
		if not open:
			palisade(town, t + Vector2(cos(a0), sin(a0)) * WAYMEET_WALL, t + Vector2(cos(a1), sin(a1)) * WAYMEET_WALL, y, LOG)
	var kit := BuildingKit.new(town, "Buildings")
	var look := { "wall": LOG, "roof": HIDE, "trim": DARK_HIDE, "stone": RED_ROCK, "shutter": DARK_HIDE, "cloth": BANNER }
	var inn := Buildings.house(kit, _near(t, Vector2(-18, -14), y), Vector3(12, 4.5, 8), 0.0, look, Vector2(0, 1), 0.0, 1, true, true)
	var inn_spots := Buildings.furnish(kit, inn, "inn", look)
	var hall := Buildings.house(kit, _near(t, Vector2(8, -24), y), Vector3(12, 4.5, 8), 0.0, look, Vector2(0, 1), 0.0, 1, true, true)
	Buildings.furnish(kit, hall, "hall", look)
	var hut_look := { "wall": LOG, "roof": HIDE, "trim": BONE, "cloth": DARK_HIDE }
	for hut: Vector2 in [Vector2(-26, 8), Vector2(16, 24), Vector2(28, 10)]:
		Buildings.round_hut(kit, _near(t, hut, y), 4.0, 3.2, hut_look, -hut.normalized())
	Buildings.shed(kit, _near(t, Vector2(24, -4), y), Vector3(8, 3.6, 7), PI / 2, LOG, HIDE)
	kit.begin("forge", "forge")
	kit.block(_near(t, Vector2(26, -6), y), Vector3(2.4, 1.8, 2.2), RED_ROCK, 0.0, true)
	add_forge(_near(t, Vector2(26, -6), y))
	kit.block(_near(t, Vector2(26, -6), y + 1.8), Vector3(1.8, 0.12, 1.6), Color(0.55, 0.2, 0.08))
	kit.end()
	kit.begin("anvil", "anvil")
	kit.block(_near(t, Vector2(21.5, -2), y), Vector3(0.6, 0.6, 0.45), LOG, 0.0, true)
	kit.block(_near(t, Vector2(21.5, -2), y + 0.6), Vector3(1.1, 0.3, 0.55), IRON)
	kit.end()
	var north: Vector2 = (WAYMEET_GATES[0] as Vector2).normalized()
	var across := Vector2(-north.y, north.x)
	for side: float in [-1.0, 1.0]:
		var at := t + north * (WAYMEET_WALL - 3.0) + across * side * 9.0
		Buildings.watchtower(kit, Vector3(at.x, y, at.y), 7.0, 4.0, LOG, DARK_HIDE, HIDE)
	kit.begin("drum", "war_drum")
	kit.cylinder(_near(t, Vector2(10, 6), y), 1.3, 1.6, DARK_HIDE, 12, -1.0, true)
	kit.cylinder(_near(t, Vector2(10, 6), y + 1.6), 1.35, 0.15, HIDE, 12)
	kit.end()
	kit.finish()
	for grave: Vector2 in [Vector2(-14, 24), Vector2(-18, 21), Vector2(-12, 28), Vector2(-17, 27), Vector2(-21, 25)]:
		Props.cylinder(town, _near(t, grave, y), 0.6, 0.6, RED_ROCK, false)
		Props.box(town, _near(t, grave + Vector2(0, -0.6), y), Vector3(0.2, 1.4, 0.2), BONE, 0.0, false)
	Props.cylinder(town, _near(t, Vector2(-8, 6), y), 1.0, 0.3, RED_ROCK, false)
	torch(town, _near(t, Vector2(-8, 6), y + 0.6), 6.0)
	for torch_at: Vector2 in [Vector2(-5, 30), Vector2(5, 30), Vector2(-30, -2), Vector2(30, -18)]:
		torch(town, _near(t, torch_at, y + 2.4))
	spots.OlgraDustmantle = [inn_spots.get("keeper", _near(t, Vector2(-18, -17), y + 0.1)), Vector3(0, 0, 1)]
	_spot("WardenGorm", t, Vector2(8, -26), y + 0.1, Vector2(0, 1))
	_spot("GorrakAshgrief", t, Vector2(3, -21), y + 0.1, Vector2(0, 1))
	_spot("HuntressVesha", t, Vector2(-6, 10), y, Vector2(1, 0))
	_spot("Gruzok", t, Vector2(14, 4), y, Vector2(-1, 0))
	_spot("TovaEarthsong", t, Vector2(-12, 4), y, Vector2(1, 0.4))
	_spot("DarzaQuickblade", t, Vector2(-26, -2), y, Vector2(1, 0))
	_spot("Brug", t, Vector2(-8, -6), y, Vector2(1, 0.5))
	_spot("Ruthok", t, Vector2(18, -10), y, Vector2(-1, 0.3))
	_spot("KeshHawkfeather", t, Vector2(22, 1), y, Vector2(-1, 0))


func _spot(npc: String, at: Vector2, offset: Vector2, y: float, facing: Vector2) -> void:
	spots[npc] = [_near(at, offset, y), Vector3(facing.x, 0, facing.y)]


# The North Rampart: a palisade across the Gold Road where it leaves for the
# Dimwood, its gate between two towers.

func _build_rampart() -> void:
	var rampart := Node3D.new()
	rampart.name = "NorthRampart"
	add_child(rampart)
	var flat: Array = FLATS[RAMPART]
	var at: Vector2 = flat[0]
	var y: float = flat[2]
	palisade(rampart, at + Vector2(-24, -4), at + Vector2(-5, -2), y, LOG, 5.0)
	palisade(rampart, at + Vector2(5, -2), at + Vector2(24, 0), y, LOG, 5.0)
	var kit := BuildingKit.new(rampart, "Buildings")
	for side: float in [-1.0, 1.0]:
		Buildings.watchtower(kit, _near(at, Vector2(side * 7.5, -2), y), 8.0, 4.0, LOG, DARK_HIDE, HIDE)
	Buildings.round_hut(kit, _near(at, Vector2(-12, 10), y), 3.6, 3.0, { "wall": LOG, "roof": DARK_HIDE, "trim": BONE, "cloth": HIDE }, Vector2(1, -0.3))
	kit.finish()
	Props.box(rampart, _near(at, Vector2(0, -2), y + 5.0), Vector3(11, 0.8, 1.0), LOG)
	Props.box(rampart, _near(at, Vector2(0, -2.2), y + 3.8), Vector3(3.0, 1.6, 0.1), BANNER, 0.0, false)
	torch(rampart, _near(at, Vector2(-4, 1), y + 2.4))
	torch(rampart, _near(at, Vector2(4, 1), y + 2.4))


# Thorn Watch: the Horde's tower over the Redsand road, with its huts and
# the captain's fire.

func _build_thorn_watch() -> void:
	var watch := Node3D.new()
	watch.name = "ThornWatch"
	add_child(watch)
	var flat: Array = FLATS[THORN_WATCH]
	var at: Vector2 = flat[0]
	var y: float = flat[2]
	var kit := BuildingKit.new(watch, "Buildings")
	Buildings.watchtower(kit, _near(at, Vector2(-6, -8), y), 11.0, 5.0, LOG, DARK_HIDE, HIDE)
	var hut_look := { "wall": LOG, "roof": HIDE, "trim": BONE, "cloth": DARK_HIDE }
	for hut: Vector2 in [Vector2(10, -6), Vector2(-10, 9)]:
		Buildings.round_hut(kit, _near(at, hut, y), 3.6, 3.0, hut_look, -hut.normalized())
	kit.finish()
	palisade(watch, at + Vector2(-18, -16), at + Vector2(-2, -18), y, LOG)
	Props.cylinder(watch, _near(at, Vector2(3, 4), y), 1.0, 0.3, RED_ROCK, false)
	torch(watch, _near(at, Vector2(3, 4), y + 0.6), 6.0)
	_spot("CaptainGrimgate", at, Vector2(0, 0), y, Vector2(1, 1))


# Rustwater Harbour: the goblins' port on the south-east coast. Plank houses
# under rusted roofs, the baron's house (walk-in), market stalls, a wharf out
# into the sea with a crane and barrels and crates.

const RUST_ROOF := Color(0.5, 0.28, 0.17)

func _build_rustwater() -> void:
	var port := Node3D.new()
	port.name = "RustwaterHarbour"
	add_child(port)
	var flat: Array = FLATS[RUSTWATER]
	var at: Vector2 = flat[0]
	var y: float = flat[2]
	var kit := BuildingKit.new(port, "Buildings")
	var look := { "wall": PLANK, "roof": RUST_ROOF, "trim": RUST, "stone": TAN_ROCK, "shutter": RUST, "cloth": Color(0.3, 0.45, 0.3) }
	var hall := Buildings.house(kit, _near(at, Vector2(-8, -20), y), Vector3(12, 5.0, 8), 0.0, look, Vector2(0, 1), 0.0, 2, true, true)
	Buildings.furnish(kit, hall, "hall", look)
	Buildings.house(kit, _near(at, Vector2(-24, -2), y), Vector3(7, 4, 6), PI / 2, look)
	Buildings.house(kit, _near(at, Vector2(-14, 18), y), Vector3(8, 4, 6), PI, look)
	Buildings.house(kit, _near(at, Vector2(8, 20), y), Vector3(7, 4, 6), PI, look)
	for stall: Array in [[Vector2(10, -10), PI], [Vector2(16, -2), PI], [Vector2(-4, 6), 0.0], [Vector2(-10, -4), 0.0]]:
		Buildings.stall(kit, _near(at, stall[0], y), stall[1], PLANK, RUST, Color(0.3, 0.45, 0.3), 3.0)
	for crate: Vector2 in [Vector2(26, 4), Vector2(27.5, 5.5), Vector2(26, 7), Vector2(30, -6)]:
		Buildings.crate(kit, _near(at, crate, y), 1.1, PLANK, RUST, 0.3)
	for barrel: Vector2 in [Vector2(29, 8), Vector2(30, 9.3), Vector2(23, -8)]:
		Buildings.barrel(kit, _near(at, barrel, y), 0.45, 1.0, PLANK)
	kit.finish()
	# The wharf: planks on posts out over the water to the east, a crane at
	# its end.
	var deck := y - 0.3
	Props.box(port, _near(at, Vector2(72, 0), deck), Vector3(76, 0.4, 7), PLANK)
	for x in range(36, 112, 6):
		for side: float in [-3.0, 3.0]:
			Props.box(port, _near(at, Vector2(x, side), deck - 6.0), Vector3(0.5, 6.0, 0.5), LOG, 0.0, false)
	Props.box(port, _near(at, Vector2(106, 2), deck + 0.4), Vector3(0.8, 9.0, 0.8), IRON)
	Props.box(port, _near(at, Vector2(103, 2), deck + 9.0), Vector3(7.0, 0.6, 0.6), IRON, 0.0, false)
	Props.box(port, _near(at, Vector2(100, 2), deck + 6.5), Vector3(0.1, 2.5, 0.1), Color(0.2, 0.18, 0.15), 0.0, false)
	for torch_at: Vector2 in [Vector2(36, -3.5), Vector2(80, 3.5), Vector2(-2, -12), Vector2(-16, 8)]:
		torch(port, _near(at, torch_at, y + 2.2 if torch_at.x < 30 else deck + 2.4))
	_spot("BaronRizzlecog", at, Vector2(-8, -22), y + 0.1, Vector2(0, 1))
	_spot("MebbleFizzwhistle", at, Vector2(-12, -18), y + 0.1, Vector2(1, 0))
	_spot("WharfmasterNobblewick", at, Vector2(44, 0), deck + 0.2, Vector2(-1, 0))
	_spot("Nixxle", at, Vector2(8.5, -10), y, Vector2(1, 0))
	_spot("Grizzik", at, Vector2(14.5, -2), y, Vector2(1, 0))
	_spot("ZorkleIroncog", at, Vector2(-2.5, 6), y, Vector2(-1, 0))
	_spot("Pinspindle", at, Vector2(-8.5, -4), y, Vector2(-1, 0))


# Camp Hornwatch: the Hornkin's camp where the road comes in from the
# Tallgrass: tipis round a great totem, a longhouse inn with its keeper, the
# butcher's rack and the elders' fire.

func _build_hornwatch() -> void:
	var camp := Node3D.new()
	camp.name = "CampHornwatch"
	add_child(camp)
	var flat: Array = FLATS[HORNWATCH]
	var at: Vector2 = flat[0]
	var y: float = flat[2]
	place_baked(camp, "longhouse", Transform3D(Basis().scaled(Vector3(16.0 / 14.0, 1.0, 1.0)), _near(at, Vector2(0, -22), y)))
	indoor_air(camp, Transform3D(Basis(), _near(at, Vector2(0, -22), y + 3.0)), Vector3(15.6, 6.0, 6.6))
	Fire.make(camp, _near(at, Vector2(0, -22), y + 2.62), 0.0, 14.0, 1.3, Color(1.0, 0.75, 0.45))
	for i in 7:
		var angle := TAU * i / 7.0 + 0.5
		var spot := at + Vector2(cos(angle), sin(angle)) * 26.0
		if absf(Vector2(cos(angle), sin(angle)).angle_to(Vector2(-1, 0))) < 0.45 or absf(Vector2(cos(angle), sin(angle)).angle_to(Vector2(1, -0.3))) < 0.45:
			continue
		tipi(camp, spot, y, 3.2, HIDE if i % 2 == 0 else DARK_HIDE, LOG, at)
	totem(camp, at + Vector2(0, 4), y, 10.0, PAINT)
	for side in [-1, 1]:
		Props.box(camp, _near(at, Vector2(14 + side * 1.4, 8), y), Vector3(0.25, 2.6, 0.25), LOG, 0.0, false)
	Props.box(camp, _near(at, Vector2(14, 8), y + 2.4), Vector3(3.2, 0.2, 0.2), LOG, 0.0, false)
	Props.box(camp, _near(at, Vector2(14, 8), y + 1.4), Vector3(0.8, 1.0, 0.3), Color(0.5, 0.2, 0.15), 0.0, false)
	Props.cylinder(camp, _near(at, Vector2(-8, 8), y), 1.0, 0.3, TAN_ROCK, false)
	torch(camp, _near(at, Vector2(-8, 8), y + 0.6), 7.0)
	_spot("HovaSunmane", at, Vector2(0, -24.5), y + 0.1, Vector2(0, 1))
	_spot("TaroLongstride", at, Vector2(13, 10), y, Vector2(0, 1))
	_spot("KirroStonehoof", at, Vector2(-11, 6), y, Vector2(1, 0.3))
	_spot("GanuStonehorn", at, Vector2(-6, 11), y, Vector2(-0.3, -1))
	_spot("TattokSteelhand", at, Vector2(8, -6), y, Vector2(-0.5, 1))
	_spot("Grimtooth", at, Vector2(18, -6), y, Vector2(-1, 0.4))


# The camps: the Ember Cult's tents in the Gloomcrag, the Goldtooth derrick
# at the Oilmire, the Thornhide's mounds and spikes at their kraal and the
# Bramblethorn, the Dunestride centaurs' hide tents, the corsairs' camp on
# Brinecutter Beach and the dwarves' dig at Baelgrund.

func _build_camps() -> void:
	var camps := Node3D.new()
	camps.name = "Camps"
	add_child(camps)
	var gloom: Array = FLATS[GLOOMCRAG]
	for i in 4:
		var angle := TAU * i / 4.0 + 0.4
		var at: Vector2 = gloom[0] + Vector2(cos(angle), sin(angle)) * 11.0
		Props.roof(camps, Vector3(at.x, gloom[2], at.y), Vector3(4.2, 2.8, 3.6), Color(0.35, 0.1, 0.1), -angle)
	Props.cylinder(camps, _near(gloom[0], Vector2.ZERO, gloom[2]), 1.4, 0.4, RED_ROCK, false)
	torch(camps, _near(gloom[0], Vector2.ZERO, gloom[2] + 0.8), 8.0)
	_derrick(camps, FLATS[OILMIRE])
	for key: int in [KRAAL, BRAMBLETHORN]:
		_mounds(camps, FLATS[key])
	var centaurs: Array = FLATS[DUNESTRIDE]
	for i in 5:
		var angle := TAU * i / 5.0 + 0.3
		var at: Vector2 = centaurs[0] + Vector2(cos(angle), sin(angle)) * 12.0
		Props.roof(camps, Vector3(at.x, centaurs[2], at.y), Vector3(5, 3.2, 4.2), Color(0.55, 0.42, 0.26), -angle)
	torch(camps, _near(centaurs[0], Vector2.ZERO, centaurs[2] + 0.5), 6.0)
	var brackish: Vector2 = Vector2(640, 360)
	for i in 4:
		var angle := TAU * i / 4.0 + 1.1
		var at := brackish + Vector2(cos(angle), sin(angle)) * 14.0
		var ground := height_at(at.x, at.y)
		Props.roof(camps, Vector3(at.x, ground, at.y), Vector3(5, 3.2, 4.2), Color(0.5, 0.38, 0.24), -angle)
	var beach: Array = FLATS[BRINECUTTER]
	var kit := BuildingKit.new(camps, "Buildings")
	for i in 3:
		var angle := TAU * i / 3.0 + 0.8
		var at: Vector2 = beach[0] + Vector2(cos(angle), sin(angle)) * 10.0
		Props.roof(camps, Vector3(at.x, beach[2], at.y), Vector3(4.4, 2.6, 3.6), Color(0.75, 0.7, 0.6), -angle)
	for crate: Vector2 in [Vector2(-3, 4), Vector2(-1.8, 5.2), Vector2(4, -3), Vector2(5, -1.5)]:
		Buildings.crate(kit, _near(beach[0], crate, beach[2]), 1.0, PLANK, RUST, 0.4)
	var dig: Array = FLATS[BAELGRUND]
	for i in 3:
		var at: Vector2 = dig[0] + Vector2(-14 + i * 14, -6 + (i % 2) * 10)
		_scaffold(camps, Vector3(at.x, dig[2], at.y), 0.5 * i)
	for crate: Vector2 in [Vector2(6, 10), Vector2(7.2, 11.2), Vector2(-8, 12), Vector2(10, -12)]:
		Buildings.crate(kit, _near(dig[0], crate, dig[2]), 1.0, PLANK, IRON, 0.2)
	Buildings.shed(kit, _near(dig[0], Vector2(-4, 14), dig[2]), Vector3(7, 3.4, 5), 0.0, PLANK, Color(0.35, 0.38, 0.45))
	kit.finish()
	torch(camps, _near(beach[0], Vector2.ZERO, beach[2] + 0.5), 6.0)
	torch(camps, _near(dig[0], Vector2(0, 4), dig[2] + 2.2))


## A Goldtooth derrick: a tall tower of beams over the pumping pit, oil
## barrels round it.
func _derrick(parent: Node3D, flat: Array) -> void:
	var at: Vector2 = flat[0]
	var y: float = flat[2]
	for corner: Vector2 in [Vector2(-2.5, -2.5), Vector2(2.5, -2.5), Vector2(-2.5, 2.5), Vector2(2.5, 2.5)]:
		var lean := Basis(Vector3(corner.y, 0, -corner.x).normalized(), 0.12)
		var post := MeshInstance3D.new()
		post.mesh = BoxMesh.new()
		(post.mesh as BoxMesh).size = Vector3(0.4, 16.0, 0.4)
		post.material_override = Props.material(IRON)
		post.transform = Transform3D(lean, _near(at, corner * 0.6, y + 8.0))
		parent.add_child(post)
	for level in [4.0, 8.0, 12.0]:
		Props.box(parent, _near(at, Vector2.ZERO, y + level), Vector3(5.0 - level * 0.2, 0.25, 5.0 - level * 0.2), IRON, 0.0, false)
	Props.box(parent, _near(at, Vector2.ZERO, y + 15.6), Vector3(2.0, 0.8, 2.0), RUST, 0.0, false)
	Props.cylinder(parent, _near(at, Vector2(0, 0), y), 1.4, 0.6, Color(0.1, 0.1, 0.1), false)
	for barrel: Vector2 in [Vector2(6, 2), Vector2(6.8, 3.2), Vector2(-6, -4), Vector2(5, -6)]:
		Props.cylinder(parent, _near(at, barrel, y), 0.45, 1.0, RUST)


## The Thornhide's mounds of earth and brambles, bone spikes leaning out of
## them, round the flat.
func _mounds(parent: Node3D, flat: Array) -> void:
	var spikes: Array[Transform3D] = []
	for i in 6:
		var angle := TAU * i / 6.0
		var at: Vector2 = flat[0] + Vector2(cos(angle), sin(angle)) * (float(flat[1]) * 0.55)
		var mound := MeshInstance3D.new()
		mound.mesh = Props.blob(3.2, 7, 4)
		mound.material_override = Props.material(Color(0.5, 0.36, 0.22))
		mound.scale = Vector3(1, 0.7, 1)
		mound.position = Vector3(at.x, float(flat[2]) + 0.6, at.y)
		parent.add_child(mound)
		for k in 3:
			var lean := Basis(Vector3(sin(angle + k), 0, -cos(angle + k)), 0.5)
			spikes.append(Transform3D(lean, Vector3(at.x + cos(angle + k) * 2.4, float(flat[2]) + 1.4, at.y + sin(angle + k) * 2.4)))
	Props.scatter(parent, Props.cone(0.25, 1.8, 4), BONE, spikes)
	torch(parent, _near(flat[0], Vector2.ZERO, float(flat[2]) + 0.5), 7.0)


## A dig's scaffold: four posts, two decks and a ladder.
func _scaffold(parent: Node3D, base: Vector3, yaw: float) -> void:
	var turn := Basis(Vector3.UP, yaw)
	for corner: Vector3 in [Vector3(-2, 0, -1.5), Vector3(2, 0, -1.5), Vector3(-2, 0, 1.5), Vector3(2, 0, 1.5)]:
		Props.box(parent, base + turn * corner, Vector3(0.3, 6.0, 0.3), PLANK, yaw, false)
	for level: float in [2.8, 5.6]:
		Props.box(parent, base + Vector3(0, level, 0), Vector3(4.4, 0.2, 3.4), PLANK, yaw)
	Props.box(parent, base + turn * Vector3(2.4, 0, 0), Vector3(0.15, 5.8, 0.8), LOG, yaw, false)


# The sealed dungeon mouths: the Weeping Caves, a cleft in the hill shut with
# fallen crags and an iron grate, green mist seeping out; the Bramble
# Warrens, a hole under an arch of thorns, barred with stakes.

func _build_sealed_mouths() -> void:
	var mouths := Node3D.new()
	mouths.name = "SealedMouths"
	add_child(mouths)
	var noise := FastNoiseLite.new()
	noise.seed = SEED + 9
	noise.frequency = 0.4
	var weeping: Array = FLATS[WEEPING]
	var into := (Vector2(115, -490) - (weeping[0] as Vector2)).normalized()
	var mouth: Vector2 = (weeping[0] as Vector2) + into * 9.0
	var side := Vector2(-into.y, into.x)
	var y: float = weeping[2]
	var yaw := atan2(into.x, into.y)
	for k: float in [-1.0, 1.0]:
		var at := mouth + side * k * 3.4
		var crag := MeshInstance3D.new()
		crag.mesh = Caves.crag(Vector3(at.x, y + 2.6, at.y), Vector3(2.0, 3.6, 2.4), yaw + k * 0.3, noise)
		crag.material_override = Props.material(RED_ROCK)
		mouths.add_child(crag)
	var lintel := MeshInstance3D.new()
	lintel.mesh = Caves.crag(Vector3(mouth.x, y + 6.0, mouth.y), Vector3(5.2, 1.4, 2.2), yaw, noise)
	lintel.material_override = Props.material(RED_ROCK)
	mouths.add_child(lintel)
	Props.box(mouths, Vector3(mouth.x + into.x, y + 2.4, mouth.y + into.y), Vector3(4.2, 4.8, 0.5), Color(0.06, 0.05, 0.05), -side.angle())
	for k in range(-3, 4):
		var bar := mouth + side * k * 0.6
		Props.box(mouths, Vector3(bar.x, y, bar.y), Vector3(0.14, 4.6, 0.14), IRON, 0.0, false)
	Props.box(mouths, Vector3(mouth.x, y + 4.2, mouth.y), Vector3(4.4, 0.2, 0.2), IRON, -side.angle(), false)
	var warrens: Array = FLATS[WARRENS]
	var hole: Vector2 = (warrens[0] as Vector2) + Vector2(-6, 0)
	var wy: float = warrens[2]
	var mound := MeshInstance3D.new()
	mound.mesh = Props.blob(6.0, 8, 5)
	mound.material_override = Props.material(Color(0.42, 0.3, 0.2))
	mound.scale = Vector3(1, 0.6, 1)
	mound.position = Vector3(hole.x - 3.0, wy + 0.4, hole.y)
	mouths.add_child(mound)
	Props.box(mouths, Vector3(hole.x + 2.4, wy + 1.4, hole.y), Vector3(0.4, 2.8, 3.4), Color(0.06, 0.05, 0.05), 0.0, false)
	var thorns: Array[Transform3D] = []
	for i in 13:
		var a := PI * i / 12.0
		var at := Vector3(hole.x + 2.8, wy + sin(a) * 4.2, hole.y + cos(a) * 3.0)
		thorns.append(Transform3D(Basis(Vector3.RIGHT, a - PI / 2.0), at))
	Props.scatter(mouths, Props.cone(0.35, 2.4, 4), Color(0.3, 0.22, 0.14), thorns)
	for k in range(-2, 3):
		Props.box(mouths, Vector3(hole.x + 3.0, wy, hole.y + k * 0.7), Vector3(0.2, 2.6, 0.2), LOG, 0.0, false)


## Moves each NPC of the scene to its spot (spots, made as the towns are
## built).
func _place_npcs() -> void:
	for key: String in spots:
		var npc := get_node_or_null(key) as Npc
		if npc == null:
			push_warning("The Sunburnt Steppe: no NPC %s for its spot" % key)
			continue
		var spot: Array = spots[key]
		var facing: Vector3 = spot[1]
		npc.position = spot[0]
		npc.rotation.y = atan2(facing.x, facing.z)
		npc._home = npc.position
		npc._home_yaw = npc.rotation.y


# Shape of the land.

## The flats, oases and roads stay clear of the edge mountains.
func edge_keep_more() -> Array:
	var circles: Array = []
	for flat: Array in FLATS:
		circles.append([flat[0], flat[1] + 14.0])
	for lake: Array in LAKES:
		circles.append([lake[0], lake[1] + 10.0])
	return [circles, ROADS]


func height_at(x: float, z: float) -> float:
	var point := Vector2(x, z)
	var height := base_height(x, z)
	for hill: Array in HILLS:
		if point.distance_squared_to(hill[0]) < hill[1] * hill[1] * 2.0:
			height += hill[2] * _bump(ragged_distance(point, hill[0], hill[1]) / hill[1])
	var ring := edge_ring(point)
	for lake: Array in LAKES:
		var radius: float = lake[1]
		if point.distance_squared_to(lake[0]) < radius * radius * 2.0:
			var wet := 1.0 - smoothstep(radius * (1.0 - LAKE_BANK), radius, ragged_distance(point, lake[0], radius))
			height = lerpf(height, WATER_LEVEL - LAKE_DEPTH, wet * (1.0 - ring))
	for flat: Array in FLATS:
		var reach: float = flat[1] + 30.0
		if point.distance_squared_to(flat[0]) < reach * reach:
			height = lerpf(flat[2], height, smoothstep(flat[1], flat[1] + 14.0, ragged_distance(point, flat[0], flat[1], true)))
	# Mountains round the edges last, as every zone's, so the ground joins at
	# the borders whatever is near them.
	height += mountain_height(x, z, ring)
	return carve_passes(x, z, height)


func _road_distance(point: Vector2, limit: float) -> float:
	var best := distance_to_pass(point)
	for segment: Array in _road_segments:
		var box: Rect2 = segment[2]
		if box.grow(limit).has_point(point):
			best = minf(best, distance_to_line(point, [segment[0], segment[1]]))
	return best


## How far a point is from the nearest oasis's shore (negative in it).
func _oasis_distance(point: Vector2) -> float:
	var best := INF
	for lake: Array in LAKES:
		best = minf(best, point.distance_to(lake[0]) - float(lake[1]))
	return best


## The textured ground's layers (Zone.build_ground, GROUND_TEXTURES): r
## ochre dirt (camps, towns, roads), g dark scrub in patches, b red rock
## (steep and high ground), a green grass by the oases.
func _ground_layers(x: float, z: float, y: float, normal: Vector3) -> Color:
	var point := Vector2(x, z)
	var dirt := 0.0
	for flat: Array in FLATS:
		var reach: float = flat[1] + 4.0
		if point.distance_squared_to(flat[0]) < reach * reach * 2.0:
			dirt = maxf(dirt, (1.0 - smoothstep(flat[1] - 4.0, flat[1] + 2.0, ragged_distance(point, flat[0], flat[1], true))) * 0.75)
	dirt = maxf(dirt, 1.0 - smoothstep(ROAD_WIDTH, ROAD_WIDTH + 2.0, _road_distance(point, ROAD_WIDTH + 2.0)))
	var patch := Zone.land_noise().get_noise_2d(x * 2.1, z * 2.1)
	var scrub := smoothstep(0.1, 0.4, patch) * SCRUB_STRENGTH
	var rock := maxf(smoothstep(0.86, 0.68, normal.y), smoothstep(22.0, 32.0, y))
	var green := 1.0 - smoothstep(OASIS_GREEN * 0.3, OASIS_GREEN, _oasis_distance(point))
	return Color(dirt, scrub, rock, green)


## The textured ground's tint: a little noise.
func _ground_tint(x: float, z: float, _y: float, _normal: Vector3) -> Color:
	var shade := 1.0 + _detail.get_noise_2d(x, z) * 0.07
	return Color(shade, shade, shade)


func _clear(point: Vector2) -> bool:
	if _road_distance(point, ROAD_WIDTH + 3.0) < ROAD_WIDTH + 2.0 or _oasis_distance(point) < 2.0:
		return false
	for flat: Array in FLATS:
		if ragged_distance(point, flat[0], flat[1], true) < flat[1] + 3.0:
			return false
	return true


## Thornwoods standing alone over the grass, thicker toward the oases, and
## palms on the oases' shores.
func _build_trees() -> void:
	var trees := StaticBody3D.new()
	trees.name = "Trees"
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 4
	var thorns := variant_lists(TREE_VARIANTS)
	var palms := variant_lists(TREE_VARIANTS)
	var trunk := CylinderShape3D.new()
	trunk.radius = 0.35
	trunk.height = 3.0
	var edge := SIZE / 2.0 - 10.0
	for attempt in TREE_ATTEMPTS:
		var point := CENTER + Vector2(rng.randf_range(-edge, edge), rng.randf_range(-edge, edge))
		var roll := rng.randf()
		var size := rng.randf_range(0.8, 1.25)
		var spin := rng.randf() * TAU
		var variant := rng.randi_range(0, TREE_VARIANTS - 1)
		var shore := _oasis_distance(point)
		var near_water := shore < 30.0
		if roll > (OASIS_TREE_CHANCE if near_water else THORNWOOD_CHANCE):
			continue
		var y := height_at(point.x, point.y)
		if y < WATER_LEVEL + 0.4 or y > 24.0 or not _clear(point) or shows_rock(point, y, _ground_layers):
			continue
		var base := Transform3D(Basis(Vector3.UP, spin).scaled(Vector3.ONE * size), Vector3(point.x, y, point.y))
		if shore < 12.0:
			palms[variant].append(base)
		else:
			thorns[variant].append(base)
		var collision := CollisionShape3D.new()
		collision.shape = trunk
		collision.position = Vector3(point.x, y + 1.5, point.y)
		trees.add_child(collision)
	# Added once its shapes are in.
	add_child(trees)
	for i in TREE_VARIANTS:
		Nature.scatter(trees, Nature.tree("thornwood", i), thorns[i])
		Nature.scatter(trees, Nature.palm_mesh(SEED + 60 + i), palms[i])


## Boulders of red and tan rock, thickest on the hills.
func _build_rocks() -> void:
	var rocks := StaticBody3D.new()
	rocks.name = "Rocks"
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 2
	var placed := variant_lists(ROCK_VARIANTS)
	var edge := SIZE / 2.0 - 6.0
	for attempt in ROCK_ATTEMPTS:
		var point := CENTER + Vector2(rng.randf_range(-edge, edge), rng.randf_range(-edge, edge))
		var roll := rng.randf()
		var size_roll := Vector3(rng.randf_range(0.6, 2.4), rng.randf_range(0.4, 1.5), rng.randf_range(0.6, 2.4))
		var spin := rng.randf() * TAU
		var y := height_at(point.x, point.y)
		if y < WATER_LEVEL + 0.4 or roll > 0.03 + 0.4 * smoothstep(10.0, 22.0, y) or not _clear(point):
			continue
		placed[rng.randi_range(0, ROCK_VARIANTS - 1)].append(
			Transform3D(Basis(Vector3.UP, spin).scaled(size_roll), Vector3(point.x, y + size_roll.y * 0.15, point.y)))
		if size_roll.x > 1.2 and size_roll.z > 1.2:
			var collision := CollisionShape3D.new()
			var shape := SphereShape3D.new()
			shape.radius = minf(size_roll.x, size_roll.z) * 0.8
			collision.shape = shape
			collision.position = Vector3(point.x, y, point.y)
			rocks.add_child(collision)
	# Added once its shapes are in.
	add_child(rocks)
	draw_rocks(rocks, placed, SEED, false, "red_rock")


## Dry grass and dead bushes, made near the camera (Zone.add_nature_clutter).
func _build_clutter() -> void:
	add_nature_clutter(_grass_at, _bush_at, SEED + 3, false, true)


## What grows at a point: tall dry grass, greener by the oases, yellow
## flowers now and then; none on paths, rock or in the water. Called from a
## worker thread: it only reads.
func _grass_at(point: Vector2, rng: RandomNumberGenerator) -> Array:
	var y := ground_height(point.x, point.y)
	if y < WATER_LEVEL + 0.5 or y > 26.0 or not _clear_for_clutter(point):
		return []
	var layers := _ground_layers(point.x, point.y, y, _normal_at(point, y))
	if layers.b > 0.3 or layers.r > 0.4:
		return []
	if rng.randf() > 0.55 + 0.3 * layers.a:
		return []
	var at := Vector3(point.x, y - 0.05, point.y)
	var spin := Basis(Vector3.UP, rng.randf() * TAU)
	if layers.a > 0.5 and rng.randf() < 0.05:
		return ["flowers_yellow", Transform3D(spin.scaled(Vector3.ONE * rng.randf_range(0.8, 1.1)), at)]
	var kind := "plains_blades" if layers.a > 0.4 or rng.randf() < 0.5 else "dry_grass"
	return [kind, Transform3D(spin.scaled(Vector3(1, rng.randf_range(0.8, 1.5), 1) * rng.randf_range(0.8, 1.2)), at)]


## A dead bush now and then.
func _bush_at(point: Vector2, rng: RandomNumberGenerator) -> Array:
	if rng.randf() > 0.03:
		return []
	var y := ground_height(point.x, point.y)
	if y < WATER_LEVEL + 0.8 or y > 26.0 or not _clear_for_clutter(point) or _normal_at(point, y).y < 0.8:
		return []
	var size := rng.randf_range(0.8, 1.4)
	var spin := Basis(Vector3.UP, rng.randf() * TAU)
	return [str(rng.randi_range(0, BUSH_VARIANTS - 1)),
		Transform3D(spin.scaled(Vector3(size, size * rng.randf_range(0.8, 1.1), size)), Vector3(point.x, y - 0.05, point.y))]


func _normal_at(point: Vector2, y: float) -> Vector3:
	return Vector3(y - ground_height(point.x + 0.8, point.y), 0.8, y - ground_height(point.x, point.y + 0.8)).normalized()


## Open ground: not on roads or the camps.
func _clear_for_clutter(point: Vector2) -> bool:
	if _road_distance(point, ROAD_WIDTH + 1.0) < ROAD_WIDTH + 0.8:
		return false
	for flat: Array in FLATS:
		if ragged_distance(point, flat[0], flat[1], true) < flat[1]:
			return false
	return true


## The gates shut across the passes to the zones not built yet (Dimwood,
## Cragspire Peaks, Fogmarsh, the Hundred Spires): red stone and logs under
## hide (Zone.build_pass_gates).
func pass_gate_look() -> Dictionary:
	return { "stone": RED_ROCK, "door": LOG, "roof": DARK_HIDE, "metal": IRON }
