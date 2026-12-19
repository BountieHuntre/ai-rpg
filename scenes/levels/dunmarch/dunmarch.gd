class_name Dunmarch
extends Zone
## The Humans' third zone on Aldmark, standing in for classic's Westfall:
## abandoned coastal farmland for levels 10 to 20, south-west of Harrowfield
## over its pass and south of Aldgate, 1200 yards square with the coast and
## a strip north of the square its own through its land file (ZoneLand).
## Gold stubble and fallow fields, the People's Watch on Saltmere Hill in the
## middle, the farms round it, the Dun Flats in the south-east, the Knife
## Hills in the south, the Brack Water creek down to the sea past the Mill at
## Brack, where the brigands gather, and the Drowned Lighthouse on its cape
## (docs/concepts/zones/the_dunmarch.md). Built in code from its layout, in
## world coordinates. -Z is north.

const ZONE_NAME := "The Dunmarch"
const CENTER := Vector2(-1100, 1600)
static var SIZE := 1200.0
## The ground's grid: as the Sunburnt Steppe's, its land being open and
## gently rolling.
static var STEP := 4.0
static var WATER_LEVEL := 1.4
static var ROAD_WIDTH := 3.0
static var SEED := 6101

## The Brack Water: from the foot of the Knife Hills west past the Mill at
## Brack to the sea south of the cape.
const STREAM := [Vector2(-1080, 2085), Vector2(-1170, 2045), Vector2(-1300, 1990), Vector2(-1430, 1975),
	Vector2(-1560, 1990), Vector2(-1700, 2040), Vector2(-1820, 2090), Vector2(-1990, 2125)]
## The creek's bed under the water, and half its width.
static var STREAM_BED := 0.2
static var STREAM_WIDTH := 4.5
## The millpond by the Mill at Brack: [center, radius].
const POND := [Vector2(-1210, 2042), 24.0]
static var POND_DEPTH := 1.4
## How far in from its rim the pond's bank runs down to it (of its radius).
static var POND_BANK := 0.4

const TOWN := Vector2(-1100, 1600)
const TOWN_HEIGHT := 20.0
## Saltmere Watch's graveyard, inside its palisade by the south gate.
const GRAVEYARD := Vector3(-1088, TOWN_HEIGHT, 1632)
static var GRAVEYARD_FACING := 0.0

## The fields still or once worked round the farms: [center, radius,
## ploughed]. Ploughed ones are dark earth in rows; the rest stubble.
const FIELDS := [
	[Vector2(-830, 1170), 55.0, false], [Vector2(-760, 1060), 40.0, true],
	[Vector2(-860, 1330), 45.0, true], [Vector2(-960, 1250), 40.0, false],
	[Vector2(-1230, 1300), 60.0, false], [Vector2(-1360, 1390), 50.0, false],
	[Vector2(-600, 1360), 45.0, false], [Vector2(-1380, 1730), 55.0, false],
	[Vector2(-1490, 1620), 40.0, false], [Vector2(-650, 1500), 60.0, false],
	[Vector2(-760, 1610), 50.0, false], [Vector2(-1540, 2100), 40.0, false],
]
## The Dun Flats: dust and dry dirt round [center, radius].
const DUST := [Vector2(-760, 1930), 175.0]

var PLACES: Array = []
var FLATS: Array = []
var WATCH := 0
var GULLCOVE := 1
var PELLMOOR := 2
var TOLLEY := 3
var MARLOW := 4
var QUARRY := 5
var HEDLEY := 6
var ALDER := 7
var BARREN := 8
var LIGHTHOUSE := 9
var MILL := 10
var KNIFE := 11
var HOLLIN := 12
var ROOKHOLE := 13
var HILLS: Array = []
var ROADS: Array = []
var SPAWNS: Array = []
var QUEST_OBJECTS: Array = []
var CHESTS: Array = []
## Walled places bots go in and out of by the door (Zone.enclosures).
var ENCLOSURES: Array = []
## The Undermines' sealed cellar in the Mill at Brack.
const UNDERMINES := Vector2(-1290, 2050)
## Where each NPC of the scene stands, by node name: [place, facing]
## (made as the places are, DunmarchPlaces; _place_npcs).
var spots := {}
## Where the Drowned Lighthouse's lamp hangs (dark until it's lit).
var lighthouse_lamp := Vector3.ZERO

## The Dunmarch's painted ground (Zone.build_ground's layers): gold grass
## everywhere, greener grass by the creek and the farms and in patches (in
## the forest floor's layer), dirt on the roads, farmyards and fields, sand
## on the beaches and the Dun Flats (in the cobbles' layer), and tan
## sandstone on steep ground.
const GROUND_TEXTURES := {
	"grass_tex": "gold_grass", "forest_tex": "plains_grass", "dirt_tex": "dirt", "cobble_tex": "sand", "rock_tex": "tan_rock",
}
static var ROCK_ATTEMPTS := 4000
## Tries for the zone's trees, and the chance each makes one: a thin
## scatter of oaks, more along the creek and by the farms.
static var TREE_ATTEMPTS := 30000
static var OAK_CHANCE := 0.006
static var FARM_TREE_CHANCE := 0.05
static var CREEK_TREE_CHANCE := 0.06
## The oaks' and bushes' leaves, dried olive and gold by the Dunmarch's sun
## and wind (Nature.tinted: their brightness in this colour, by its alpha).
static var DRY_LEAVES := Color(2.2, 1.65, 0.4, 0.95)
## How much of the grass is still green blades (by the creek, the farms and
## in the green patches); the rest is dry stalks.
static var GREEN_GRASS := 0.35
## How strongly the green grass shows through the gold in its patches (0-1).
static var GREEN_STRENGTH := 0.3
## How much dirt shows on a farm's yard and on fallow fields (0-1).
static var YARD_DIRT := 0.45
static var FALLOW_DIRT := 0.3
## How much dry dirt shows between the drifts of dust on the Dun Flats (0-1).
static var DUST_DIRT := 0.5
## How far the green round each farm reaches in and out along its edge, in
## yards, so it lies in patches rather than a ring.
static var FARM_EDGE_BREAK := 22.0
## How far the green round each farm swings out and in as broad lobes, as a
## share of the farm's radius.
static var FARM_LOBES := 0.8
## The ramp down into Sandcliff Quarry along its track: how much it rises a
## yard out from the pit's floor, and half its width.
static var QUARRY_RAMP := 0.22
static var QUARRY_RAMP_WIDTH := 7.0

const SANDSTONE := Color(0.72, 0.62, 0.45)
const OAK_LOG := Color(0.4, 0.29, 0.18)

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
	continent = "aldmark"
	zone_name = ZONE_NAME
	center = CENTER
	size = SIZE
	graveyard = GRAVEYARD
	graveyard_facing = GRAVEYARD_FACING
	hub = TOWN
	hub_name = "Saltmere Watch"
	places = PLACES
	enclosures = ENCLOSURES
	spawns = SPAWNS
	quest_objects = QUEST_OBJECTS
	chests = CHESTS


func _ready() -> void:
	Props.use_texture(SANDSTONE, "tan_rock", 3.0)
	Props.use_texture(OAK_LOG, "bark", 2.0)
	build_ground(STEP, _ground_tint, _ground_layers, GROUND_TEXTURES)
	build_water(WATER_LEVEL, true)
	_build_creek_mouth()
	build_edges()
	DunmarchPlaces.new(self).build()
	_build_trees()
	_build_rocks()
	_build_clutter()
	spawn_creatures(SEED + 3, "Dunmarch", [], WATER_LEVEL)
	spawn_objects(SEED + 6, WATER_LEVEL)
	_place_npcs()


## Its two caves: Rookhole Mine running north into the hills under Aldgate's,
## and Sandcliff Quarry's in its pit's north wall. [mouth, facing, name, lair]
func cave_mouths() -> Array:
	return [[(FLATS[ROOKHOLE][0] as Vector2) + Vector2(0, -16), PI, "Rookhole Mine", true],
		[(FLATS[QUARRY][0] as Vector2) + Vector2(0, -36), PI, "Sandcliff Quarry", true]]


## Moves each NPC of the scene to its spot (spots), as the Steppe's do; a
## spot with no NPC yet is left.
func _place_npcs() -> void:
	for key: String in spots:
		var npc := get_node_or_null(key) as Node3D
		if npc == null:
			continue
		var spot: Array = spots[key]
		var facing: Vector3 = spot[1]
		npc.position = spot[0]
		npc.rotation.y = atan2(facing.x, facing.z)
		if npc is Npc:
			(npc as Npc)._home = npc.position
			(npc as Npc)._home_yaw = npc.rotation.y


## How far a point is from the nearest road or pass, looked for within `limit`.
func road_distance(point: Vector2, limit: float) -> float:
	return _road_distance(point, limit)


## Water over the creek where it runs past the square to the sea, which the
## square's water doesn't reach.
func _build_creek_mouth() -> void:
	var points := PackedVector3Array()
	for x in range(-2000, -1700, 10):
		for z in range(2030, 2140, 10):
			var low := Vector2(x, z)
			if distance_to_line(low + Vector2(5, 5), STREAM) < STREAM_WIDTH + 14.0 and on_land(low + Vector2(5, 5)):
				sea_quad(points, low, low + Vector2(10, 10))
	var view := sea_view(points)
	if view:
		view.name = "CreekMouth"
		add_child(view)


# Shape of the land.

## The flats, the creek, the pond and roads stay clear of the edge mountains.
func edge_keep_more() -> Array:
	var circles: Array = []
	for flat: Array in FLATS:
		circles.append([flat[0], flat[1] + 14.0])
	circles.append([POND[0], POND[1] + 10.0])
	for point: Vector2 in STREAM:
		circles.append([point, STREAM_WIDTH + 12.0])
	return [circles, ROADS]


func height_at(x: float, z: float) -> float:
	var point := Vector2(x, z)
	var height := base_height(x, z)
	for hill: Array in HILLS:
		if point.distance_squared_to(hill[0]) < hill[1] * hill[1] * 2.0:
			height += hill[2] * _bump(ragged_distance(point, hill[0], hill[1]) / hill[1])
	var ring := edge_ring(point)
	for flat: Array in FLATS:
		var reach: float = flat[1] + 30.0
		if point.distance_squared_to(flat[0]) < reach * reach:
			height = lerpf(flat[2], height, smoothstep(flat[1], flat[1] + 14.0, ragged_distance(point, flat[0], flat[1], true)))
	height = _quarry_ramp(point, height)
	# The creek and the millpond cut below the water after the flats, so the
	# Mill at Brack stands on their banks.
	var pond_radius: float = POND[1]
	if point.distance_squared_to(POND[0]) < pond_radius * pond_radius * 2.0:
		var wet := 1.0 - smoothstep(pond_radius * (1.0 - POND_BANK), pond_radius, ragged_distance(point, POND[0], pond_radius))
		height = lerpf(height, WATER_LEVEL - POND_DEPTH, wet * (1.0 - ring))
	var creek := _creek_distance(point)
	if creek < STREAM_WIDTH + 9.0:
		height = minf(height, lerpf(STREAM_BED, height, smoothstep(STREAM_WIDTH, STREAM_WIDTH + 8.0, creek)))
	# Mountains round the edges last, as every zone's, so the ground joins at
	# the borders whatever is near them.
	height += mountain_height(x, z, ring)
	return carve_passes(x, z, height)


## The way down into Sandcliff Quarry: the ground along its track kept no
## higher than a ramp rising from the pit's floor.
func _quarry_ramp(point: Vector2, height: float) -> float:
	var flat: Array = FLATS[QUARRY]
	var out := point.distance_to(flat[0]) - float(flat[1]) + 6.0
	if out < 0.0 or out > 90.0:
		return height
	var track: Array = ROADS[3]
	var across := distance_to_line(point, track)
	if across > QUARRY_RAMP_WIDTH + 10.0:
		return height
	var ramp: float = float(flat[2]) + out * QUARRY_RAMP
	var keep := smoothstep(QUARRY_RAMP_WIDTH, QUARRY_RAMP_WIDTH + 10.0, across)
	return minf(height, lerpf(ramp, maxf(height, ramp), keep))


func _creek_distance(point: Vector2) -> float:
	if point.x > -1060.0 or point.y < 1950.0 or point.y > 2150.0:
		return INF
	return distance_to_line(point, STREAM)


func _road_distance(point: Vector2, limit: float) -> float:
	var best := distance_to_pass(point)
	for segment: Array in _road_segments:
		var box: Rect2 = segment[2]
		if box.grow(limit).has_point(point):
			best = minf(best, distance_to_line(point, [segment[0], segment[1]]))
	return best


## How much of a field a point is in (0-1), and whether that field is
## ploughed.
func _field(point: Vector2) -> Array:
	for field: Array in FIELDS:
		var radius: float = field[1]
		if point.distance_squared_to(field[0]) < radius * radius * 1.6:
			var inside := 1.0 - smoothstep(radius - 6.0, radius, ragged_distance(point, field[0], radius))
			if inside > 0.0:
				return [inside, field[2]]
	return [0.0, false]


## The textured ground's layers (Zone.build_ground, GROUND_TEXTURES): r dirt
## (roads, farmyards, fields), g sand (beaches, the creek's banks and the
## Dun Flats, in the cobbles' layer), b tan sandstone (steep and high
## ground), a green grass (by the creek and farms and in patches, in the
## forest floor's layer).
func _ground_layers(x: float, z: float, y: float, normal: Vector3) -> Color:
	var point := Vector2(x, z)
	var dirt := 0.0
	for flat: Array in FLATS:
		var reach: float = flat[1] + 4.0
		if point.distance_squared_to(flat[0]) < reach * reach * 2.0:
			var yard := YARD_DIRT * (0.7 + 0.6 * smoothstep(-0.3, 0.3, _detail.get_noise_2d(x * 1.5, z * 1.5)))
			dirt = maxf(dirt, (1.0 - smoothstep(flat[1] - 10.0, flat[1] + 2.0, ragged_distance(point, flat[0], flat[1], true))) * yard)
	dirt = maxf(dirt, 1.0 - smoothstep(ROAD_WIDTH, ROAD_WIDTH + 2.0, _road_distance(point, ROAD_WIDTH + 2.0)))
	var field := _field(point)
	var inside: float = field[0]
	var rows := 0.5 + 0.5 * signf(sin(x * 0.6 + z * 0.25))
	if field[1]:
		dirt = maxf(dirt, inside * (0.75 + 0.25 * rows))
	else:
		dirt = maxf(dirt, inside * FALLOW_DIRT * rows)
	var green := smoothstep(0.1, 0.45, Zone.land_noise().get_noise_2d(x * 1.7, z * 1.7)) * GREEN_STRENGTH
	green = maxf(green, (1.0 - smoothstep(10.0, 35.0, _creek_distance(point))) * 0.9)
	green = maxf(green, _near_farm(point) * 0.6) * (1.0 - inside)
	var rock := maxf(smoothstep(0.84, 0.66, normal.y), smoothstep(26.0, 36.0, y))
	var sand := 0.0
	var own := zone_land()
	if own and (x < -1640.0 or not in_square(point)):
		sand = 1.0 - smoothstep(BEACH_WIDTH * 0.6, BEACH_WIDTH + 10.0, own.shore_distance(point))
	sand = maxf(sand, (1.0 - smoothstep(STREAM_WIDTH + 1.0, STREAM_WIDTH + 5.0, _creek_distance(point))) * 0.8)
	var dust: float = 1.0 - smoothstep(float(DUST[1]) * 0.6, float(DUST[1]), ragged_distance(point, DUST[0], DUST[1]))
	var drift := smoothstep(-0.2, 0.4, _detail.get_noise_2d(x * 0.5, z * 0.5))
	sand = maxf(sand, dust * (0.3 + 0.35 * drift))
	dirt = maxf(dirt, dust * DUST_DIRT * (1.0 - drift))
	return Color(dirt, sand, rock, green * (1.0 - dust))


## The textured ground's tint: a little noise, paler and drier than
## Harrowfield's.
func _ground_tint(x: float, z: float, _y: float, _normal: Vector3) -> Color:
	var shade := 1.02 + _detail.get_noise_2d(x, z) * 0.07
	return Color(shade, shade * 0.99, shade * 0.93)


func _clear(point: Vector2) -> bool:
	if _road_distance(point, ROAD_WIDTH + 3.0) < ROAD_WIDTH + 2.0 or _creek_distance(point) < STREAM_WIDTH + 3.0:
		return false
	if point.distance_to(POND[0]) < float(POND[1]) + 3.0:
		return false
	for flat: Array in FLATS:
		if ragged_distance(point, flat[0], flat[1], true) < flat[1] + 3.0:
			return false
	return true


## How near a farm a point is (0-1): orchards and windbreaks round them,
## in ragged patches rather than a ring (the farm's own lobes, broken up by
## noise along their edge).
func _near_farm(point: Vector2) -> float:
	var best := 0.0
	for key: int in [PELLMOOR, TOLLEY, MARLOW, HEDLEY, ALDER, BARREN, HOLLIN]:
		var flat: Array = FLATS[key]
		var radius: float = flat[1]
		if point.distance_squared_to(flat[0]) > (radius + 60.0) * (radius + 60.0):
			continue
		var d := ragged_distance(point, flat[0], radius, true) - radius
		d += _detail.get_noise_2d(point.x * 0.6, point.y * 0.6) * FARM_EDGE_BREAK
		d += Zone.land_noise().get_noise_2d(point.x * 3.0, point.y * 3.0) * radius * FARM_LOBES
		best = maxf(best, 1.0 - smoothstep(0.0, 30.0, d))
	return best


## A thin scatter of oaks over the land, thicker by the farms and along the
## creek, none in the fields or on the Dun Flats.
func _build_trees() -> void:
	var trees := StaticBody3D.new()
	trees.name = "Trees"
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 4
	var oaks := variant_lists(TREE_VARIANTS)
	var trunk := CylinderShape3D.new()
	trunk.radius = 0.45
	trunk.height = 4.0
	var area := bounds_rect()
	for attempt in TREE_ATTEMPTS:
		var point := area.position + Vector2(rng.randf() * area.size.x, rng.randf() * area.size.y)
		var roll := rng.randf()
		var size := rng.randf_range(0.8, 1.25)
		var spin := rng.randf() * TAU
		var variant := rng.randi_range(0, TREE_VARIANTS - 1)
		if roll > maxf(FARM_TREE_CHANCE, CREEK_TREE_CHANCE):
			continue
		var chance := OAK_CHANCE + FARM_TREE_CHANCE * _near_farm(point) \
			+ CREEK_TREE_CHANCE * (1.0 - smoothstep(8.0, 30.0, _creek_distance(point)))
		if roll > chance or not on_land(point) or (_field(point)[0] as float) > 0.0:
			continue
		if ragged_distance(point, DUST[0], DUST[1]) < float(DUST[1]) * 0.8:
			continue
		var y := height_at(point.x, point.y)
		if y < WATER_LEVEL + 0.6 or y > 30.0 or not _clear(point) or shows_rock(point, y, _ground_layers):
			continue
		if zone_land() and zone_land().shore_distance(point) < BEACH_WIDTH + 6.0:
			continue
		oaks[variant].append(Transform3D(Basis(Vector3.UP, spin).scaled(Vector3.ONE * size), Vector3(point.x, y, point.y)))
		var collision := CollisionShape3D.new()
		collision.shape = trunk
		collision.position = Vector3(point.x, y + 2.0, point.y)
		trees.add_child(collision)
	# Added once its shapes are in.
	add_child(trees)
	for i in TREE_VARIANTS:
		Nature.scatter(trees, Nature.tinted(Nature.oak_mesh(SEED + 20 + i), "leaves", DRY_LEAVES), oaks[i])


## Sandstone boulders, thickest on the hills and the coast's cliffs.
func _build_rocks() -> void:
	var rocks := StaticBody3D.new()
	rocks.name = "Rocks"
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 2
	var placed := variant_lists(ROCK_VARIANTS)
	var area := bounds_rect()
	for attempt in ROCK_ATTEMPTS:
		var point := area.position + Vector2(rng.randf() * area.size.x, rng.randf() * area.size.y)
		var roll := rng.randf()
		var size_roll := Vector3(rng.randf_range(0.6, 2.2), rng.randf_range(0.4, 1.4), rng.randf_range(0.6, 2.2))
		var spin := rng.randf() * TAU
		var variant := rng.randi_range(0, ROCK_VARIANTS - 1)
		if roll > 0.45 or not on_land(point):
			continue
		var y := height_at(point.x, point.y)
		if y < WATER_LEVEL + 0.4 or roll > 0.02 + 0.4 * smoothstep(12.0, 24.0, y) or not _clear(point):
			continue
		placed[variant].append(Transform3D(Basis(Vector3.UP, spin).scaled(size_roll), Vector3(point.x, y + size_roll.y * 0.15, point.y)))
		if size_roll.x > 1.2 and size_roll.z > 1.2:
			var collision := CollisionShape3D.new()
			var shape := SphereShape3D.new()
			shape.radius = minf(size_roll.x, size_roll.z) * 0.8
			collision.shape = shape
			collision.position = Vector3(point.x, y, point.y)
			rocks.add_child(collision)
	# Added once its shapes are in.
	add_child(rocks)
	draw_rocks(rocks, placed, SEED, false, "tan_rock")


## Grass and bushes, made near the camera (Zone.add_nature_clutter).
func _build_clutter() -> void:
	add_nature_clutter(_grass_at, _bush_at, SEED + 3, false, false, "leaves", DRY_LEAVES)


## What grows at a point: grass, tall dry stalks on the stubble, wheat
## gone wild in the fallow fields, yellow flowers now and then; none on
## paths, rock, sand or in the water. Called from a worker thread: it only
## reads.
func _grass_at(point: Vector2, rng: RandomNumberGenerator) -> Array:
	var y := ground_height(point.x, point.y)
	if y < WATER_LEVEL + 0.4 or y > 30.0 or not _clear_for_clutter(point):
		return []
	var layers := _ground_layers(point.x, point.y, y, _normal_at(point, y))
	if layers.b > 0.3 or layers.r > 0.45 or layers.g > 0.55:
		return []
	if rng.randf() > 0.75 - 0.35 * layers.g:
		return []
	var at := Vector3(point.x, y - 0.05, point.y)
	var spin := Basis(Vector3.UP, rng.randf() * TAU)
	var field: Array = _field(point)
	if (field[0] as float) > 0.5 and not field[1] and rng.randf() < 0.3:
		return ["wheat", Transform3D(spin.scaled(Vector3(1, rng.randf_range(0.6, 0.95), 1)), at)]
	if layers.g < 0.2 and rng.randf() < 0.02:
		return ["flowers_yellow", Transform3D(spin.scaled(Vector3.ONE * rng.randf_range(0.8, 1.1)), at)]
	if rng.randf() > GREEN_GRASS * layers.a * 2.0:
		return ["dry_grass", Transform3D(spin.scaled(Vector3(1, rng.randf_range(0.8, 1.3), 1) * rng.randf_range(0.8, 1.1)), at)]
	return ["plains_blades", Transform3D(spin.scaled(Vector3(1, rng.randf_range(0.8, 1.3), 1) * rng.randf_range(0.8, 1.15)), at)]


## A bush now and then, none in the fields or on the sand.
func _bush_at(point: Vector2, rng: RandomNumberGenerator) -> Array:
	if rng.randf() > 0.03:
		return []
	var y := ground_height(point.x, point.y)
	if y < WATER_LEVEL + 0.8 or y > 28.0 or not _clear_for_clutter(point) or _normal_at(point, y).y < 0.8:
		return []
	if (_field(point)[0] as float) > 0.0:
		return []
	var size := rng.randf_range(0.8, 1.4)
	var spin := Basis(Vector3.UP, rng.randf() * TAU)
	return [str(rng.randi_range(0, BUSH_VARIANTS - 1)),
		Transform3D(spin.scaled(Vector3(size, size * rng.randf_range(0.8, 1.1), size)), Vector3(point.x, y - 0.05, point.y))]


func _normal_at(point: Vector2, y: float) -> Vector3:
	return Vector3(y - ground_height(point.x + 0.8, point.y), 0.8, y - ground_height(point.x, point.y + 0.8)).normalized()


## Open ground: not on roads, the creek or the farmyards.
func _clear_for_clutter(point: Vector2) -> bool:
	if _road_distance(point, ROAD_WIDTH + 1.0) < ROAD_WIDTH + 0.8 or _creek_distance(point) < STREAM_WIDTH + 1.0:
		return false
	for flat: Array in FLATS:
		if ragged_distance(point, flat[0], flat[1], true) < flat[1]:
			return false
	return true


## The gates shut across the passes to the zones not built yet (Gloamwood,
## the Thornwild): sandstone and oak under slate (Zone.build_pass_gates).
func pass_gate_look() -> Dictionary:
	return { "stone": SANDSTONE, "door": OAK_LOG, "roof": Color(0.32, 0.33, 0.36), "metal": Color(0.3, 0.3, 0.3) }
