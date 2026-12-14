class_name Tallgrass
extends Zone
## The Hornkin's second zone, standing in for classic's Mulgore: rolling
## grassland 1200 yards across, for levels 6 to 12, north of Sunfold Camp over
## the pass. Longhorn Village, the Hornkin's town of tipis and longhouses,
## stands in the middle south; the Seers' wells are to the north, the Ochre
## Stones (an old burial ground the Briartusk dig in) to the east, the
## Goldtooth goblins' derrick in the north-east, the Skyrend harpies' cliffs
## in the west, the Dustmane gnolls at Ashmane Rock in the south-west, and the
## mesas of Windspire in the north-west, where the Hornkin's capital will
## stand. Wolves, cougars, tallbirds and swoops roam everywhere. Built in code,
## in world coordinates. -Z is north.

const ZONE_NAME := "The Tallgrass"
const CENTER := Vector2(-900, 400)
static var SIZE := 1200.0
static var STEP := 2.5
static var WATER_LEVEL := 1.4
static var ROAD_WIDTH := 2.6
static var SEED := 4701

const TOWN := Vector2(-760, 640)
const TOWN_HEIGHT := 6.0
static var TOWN_FLAT := 40.0
const GRAVEYARD := Vector3(-772, TOWN_HEIGHT, 668)
static var GRAVEYARD_FACING := 0.0

var PLACES: Array = []
var FLATS: Array = []
## The wells cleansed with totems: their spell focus objects.
var SPELL_FOCUSES: Array = []
var WELLS := 0
var STONES := 1
var DERRICK := 2
var ASHMANE := 3
var LIFTS := 4
var HILLS: Array = []
## Mesas: [center, radius, height], flat on top.
const MESAS := [
	[Vector2(-1300, -120), 80.0, 36.0],
	[Vector2(-1130, -150), 50.0, 30.0],
]
const PASS_END := Vector2(-560, 875)
var ROADS: Array = []
var SPAWNS: Array = []
## The Well Stones and Amberseed of the Rite of Vision, at the Seers' wells.
var CHESTS: Array = []

const ROCK := Color(0.55, 0.42, 0.34)
const OCHRE := Color(0.72, 0.42, 0.24)
const HIDE := Color(0.72, 0.6, 0.42)
const DARK_HIDE := Color(0.5, 0.38, 0.26)
const POLE := Color(0.36, 0.26, 0.18)
const IRON := Color(0.32, 0.3, 0.3)
const PAINT := [Color(0.62, 0.2, 0.15), Color(0.2, 0.35, 0.55), Color(0.85, 0.75, 0.4), Color(0.25, 0.45, 0.3)]

var _detail := FastNoiseLite.new()
var _road_segments: Array = []


func _init() -> void:
	load_layout()
	_detail.seed = SEED + 1
	_detail.frequency = 0.06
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
	hub_name = "Longhorn Village"
	places = PLACES
	enclosures = ENCLOSURES
	spawns = SPAWNS
	chests = CHESTS
	spell_focuses = SPELL_FOCUSES


## The plains' painted ground (Zone.build_ground's layers): green-gold
## grass, golden tall grass in patches, dirt for the camps and roads, ochre
## earth (in the cobbles' layer) at the Ochre Stones, tan rock.
const GROUND_TEXTURES := {
	"grass_tex": "plains_grass", "forest_tex": "gold_grass", "cobble_tex": "ochre_dirt", "rock_tex": "tan_rock",
}
## Walled places bots go in and out of by the door (Zone.enclosures):
## Longhorn Village's three longhouses.
var ENCLOSURES: Array = []
static var TREE_ATTEMPTS := 9000
static var ROCK_ATTEMPTS := 3000


func _ready() -> void:
	Props.use_texture(ROCK, "tan_rock", 3.0)
	Props.use_texture(OCHRE, "red_rock", 3.0)
	Props.use_texture(POLE, "bark", 2.0)
	Props.use_texture(HIDE, "hide", 2.5)
	Props.use_texture(DARK_HIDE, "hide", 2.5)
	build_ground(STEP, _ground_tint, _ground_layers, GROUND_TEXTURES)
	build_water(WATER_LEVEL, true)
	build_edges()
	_build_village()
	_build_wells()
	_build_cleansing_wells()
	_build_stones()
	_build_derrick()
	_build_ashmane()
	_build_lifts()
	_build_trees()
	_build_rocks()
	_build_clutter()
	# A forge by the Mining trainer, for Smelting.
	build_forge(self, ground_point(-767.4, 658.4), 1.4399, Color(0.55, 0.45, 0.35), Color(0.4, 0.3, 0.2))
	spawn_creatures(SEED + 3, "Tallgrass", [], WATER_LEVEL)
	spawn_objects(SEED + 6, WATER_LEVEL)


## The town, the flats and the roads stay clear of the edge
## mountains.
func edge_keep_more() -> Array:
	var circles: Array = [[TOWN, TOWN_FLAT + 16.0]]
	for flat: Array in FLATS:
		circles.append([flat[0], flat[1] + 14.0])
	return [circles, ROADS]


func height_at(x: float, z: float) -> float:
	var point := Vector2(x, z)
	var height := base_height(x, z)
	height += mountain_height(x, z, edge_ring(point))
	for hill: Array in HILLS:
		height += hill[2] * _bump(ragged_distance(point, hill[0], hill[1]) / hill[1])
	# Mesas: steep sides up to a flat top.
	for mesa: Array in MESAS:
		height = maxf(height, base_height(x, z) + mesa[2] * (1.0 - smoothstep(mesa[1] * 0.75, mesa[1], ragged_distance(point, mesa[0], mesa[1]))))
	height = lerpf(TOWN_HEIGHT, height, smoothstep(TOWN_FLAT, TOWN_FLAT + 18.0, ragged_distance(point, TOWN, TOWN_FLAT, true)))
	for flat: Array in FLATS:
		height = lerpf(flat[2], height, smoothstep(flat[1], flat[1] + 14.0, ragged_distance(point, flat[0], flat[1], true)))
	return carve_passes(x, z, height)


func _road_distance(point: Vector2, limit: float) -> float:
	var best := distance_to_pass(point)
	for segment: Array in _road_segments:
		var box: Rect2 = segment[2]
		if box.grow(limit).has_point(point):
			best = minf(best, distance_to_line(point, [segment[0], segment[1]]))
	return best


## The textured ground's layers (Zone.build_ground, GROUND_TEXTURES): r dirt
## (Longhorn Village, the camps, the roads), g ochre earth (the Ochre
## Stones), b rock (steep and high ground, the mesas), a golden grass.
func _ground_layers(x: float, z: float, y: float, normal: Vector3) -> Color:
	var point := Vector2(x, z)
	var dirt := (1.0 - smoothstep(TOWN_FLAT - 8.0, TOWN_FLAT - 2.0, ragged_distance(point, TOWN, TOWN_FLAT, true))) * 0.7
	for flat: Array in FLATS:
		dirt = maxf(dirt, (1.0 - smoothstep(flat[1] - 4.0, flat[1] + 2.0, ragged_distance(point, flat[0], flat[1], true))) * 0.6)
	dirt = maxf(dirt, 1.0 - smoothstep(ROAD_WIDTH, ROAD_WIDTH + 1.5, _road_distance(point, ROAD_WIDTH + 1.5)))
	var stones: Array = FLATS[STONES]
	var ochre := 1.0 - smoothstep(stones[1] - 2.0, stones[1] + 10.0, point.distance_to(stones[0]))
	var rock := maxf(smoothstep(0.84, 0.62, normal.y), smoothstep(24.0, 34.0, y))
	var patch := Zone.land_noise().get_noise_2d(x * 2.0, z * 2.0)
	var gold := smoothstep(0.0, 0.35, patch)
	return Color(dirt, ochre, rock, gold)


## The textured ground's tint: a little noise.
func _ground_tint(x: float, z: float, _y: float, _normal: Vector3) -> Color:
	var shade := 1.0 + _detail.get_noise_2d(x, z) * 0.06
	return Color(shade, shade, shade)


func _near(at: Vector2, offset: Vector2, y: float) -> Vector3:
	return Vector3(at.x + offset.x, y, at.y + offset.y)


# Longhorn Village: tipis and longhouses round a great totem, the inn
# longhouse, a well and the graveyard of cairns.

func _build_village() -> void:
	var village := Node3D.new()
	village.name = "LonghornVillage"
	add_child(village)
	var t := TOWN
	var y := TOWN_HEIGHT
	# The chief's longhouse, the inn (its keeper inside) and the trainers'
	# longhouse, their doorways to the village's middle.
	_longhouse(village, _near(t, Vector2(0, -22), y), 18.0)
	_longhouse(village, _near(t, Vector2(24, -4), y), 14.0, -PI / 2)
	_longhouse(village, _near(t, Vector2(-24, -4), y), 12.0, PI / 2)
	for i in 6:
		var angle := TAU * i / 6.0 + 0.9
		var at := t + Vector2(cos(angle), sin(angle)) * 30.0
		if angle > PI * 0.35 and angle < PI * 0.65:
			continue
		tipi(village, at, y, 3.2, HIDE if i % 2 == 0 else DARK_HIDE, POLE, t)
	totem(village, t + Vector2(0, 2), y, 10.0, PAINT)
	Props.cylinder(village, _near(t, Vector2(8, 12), y), 1.2, 1.0, ROCK)
	for side in [-1, 1]:
		Props.box(village, _near(t, Vector2(8 + side * 1.0, 12), y), Vector3(0.2, 2.4, 0.2), POLE, 0.0, false)
	Props.roof(village, _near(t, Vector2(8, 12), y + 2.4), Vector3(2.8, 0.9, 2.2), HIDE)
	for cairn in [Vector2(-16, 26), Vector2(-12, 30), Vector2(-8, 26), Vector2(-16, 32)]:
		Props.cylinder(village, _near(t, cairn, y), 0.7, 0.8, ROCK, false, 0.3)
	for fire in [Vector2(-6, 12), Vector2(12, -12)]:
		torch(village, _near(t, fire, y + 0.6), 7.0)


## Coldhoof and Stormhide Wells, stone rings under little roofs, and the
## Tallmane Water Pump; the poison has fouled them all.
func _build_cleansing_wells() -> void:
	var wells := Node3D.new()
	wells.name = "CleansingWells"
	add_child(wells)
	for spec: Array in SPELL_FOCUSES:
		var at: Vector2 = spec[1]
		var y := 6.0
		Props.cylinder(wells, Vector3(at.x, y, at.y), 1.4, 1.0, ROCK)
		Props.cylinder(wells, Vector3(at.x, y + 0.95, at.y), 1.1, 0.06, Color(0.32, 0.4, 0.2), false)
		if int(spec[0]) == 2909:
			Props.box(wells, Vector3(at.x + 1.6, y, at.y), Vector3(0.4, 2.0, 0.4), IRON)
			Props.box(wells, Vector3(at.x + 1.6, y + 2.0, at.y - 0.5), Vector3(0.15, 0.15, 1.2), IRON, 0.0, false)
			continue
		for side in [-1, 1]:
			Props.box(wells, Vector3(at.x + side * 1.1, y, at.y), Vector3(0.2, 2.4, 0.2), POLE, 0.0, false)
		Props.roof(wells, Vector3(at.x, y + 2.4, at.y), Vector3(3, 0.9, 2.4), HIDE)


func _build_wells() -> void:
	var wells := Node3D.new()
	wells.name = "SeersWells"
	add_child(wells)
	var flat: Array = FLATS[WELLS]
	for at in [Vector2(-4, 0), Vector2(5, 3)]:
		Props.cylinder(wells, _near(flat[0], at, flat[2]), 1.4, 0.9, ROCK)
	totem(wells, flat[0] + Vector2(0, -8), flat[2], 6.0, PAINT)
	tipi(wells, flat[0] + Vector2(-7, 7), flat[2], 2.6, HIDE, POLE)


# The Ochre Stones: a ring of red standing stones round an old burial ground.

func _build_stones() -> void:
	var stones := Node3D.new()
	stones.name = "OchreStones"
	add_child(stones)
	var flat: Array = FLATS[STONES]
	for i in 9:
		var angle := TAU * i / 9.0
		var at: Vector2 = flat[0] + Vector2(cos(angle), sin(angle)) * 14.0
		Props.box(stones, Vector3(at.x, flat[2], at.y), Vector3(1.6, 4.5 + (i % 3), 1.2), OCHRE, -angle)
	for grave in [Vector2(-4, 0), Vector2(3, -4), Vector2(2, 5)]:
		Props.box(stones, _near(flat[0], grave, flat[2]), Vector3(2.2, 0.4, 1.0), DARK_HIDE, 0.4, false)


# The Goldtooth goblins' oil derrick: a lattice tower over a tank and pipes.

func _build_derrick() -> void:
	var derrick := Node3D.new()
	derrick.name = "Derrick"
	add_child(derrick)
	var flat: Array = FLATS[DERRICK]
	var d: Vector2 = flat[0]
	var y: float = flat[2]
	for corner in [Vector2(-3, -3), Vector2(3, -3), Vector2(-3, 3), Vector2(3, 3)]:
		var leg := Props.box(derrick, _near(d, corner, y), Vector3(0.4, 16, 0.4), IRON)
		leg.rotation = Vector3(corner.y * 0.03, 0, -corner.x * 0.03)
	for level in [4.0, 8.0, 12.0]:
		Props.box(derrick, _near(d, Vector2.ZERO, y + level), Vector3(6.4 - level * 0.3, 0.3, 6.4 - level * 0.3), IRON, 0.0, false)
	Props.cylinder(derrick, _near(d, Vector2(10, 4), y), 3.0, 4, Color(0.45, 0.4, 0.3))
	Props.box(derrick, _near(d, Vector2(5, 2), y + 1), Vector3(8, 0.5, 0.5), IRON, 0.3, false)
	for shack in [Vector2(-12, 6), Vector2(-8, -12)]:
		Props.box(derrick, _near(d, shack, y), Vector3(5, 3, 4), Color(0.5, 0.45, 0.35))
		Props.roof(derrick, _near(d, shack, y + 3), Vector3(5.6, 1.4, 4.6), IRON)


func _build_ashmane() -> void:
	var camp := Node3D.new()
	camp.name = "AshmaneRock"
	add_child(camp)
	var flat: Array = FLATS[ASHMANE]
	for i in 4:
		var angle := TAU * i / 4.0 + 0.2
		var at: Vector2 = flat[0] + Vector2(cos(angle), sin(angle)) * 10.0
		Props.roof(camp, Vector3(at.x, flat[2], at.y), Vector3(4.4, 2.6, 3.8), Color(0.45, 0.35, 0.25), -angle)
	torch(camp, _near(flat[0], Vector2.ZERO, flat[2] + 0.5), 6.0)


# The Windspire lifts: a wooden platform and rope at the foot of the mesas,
# where the capital's lifts will run.

func _build_lifts() -> void:
	var lifts := Node3D.new()
	lifts.name = "Lifts"
	add_child(lifts)
	var flat: Array = FLATS[LIFTS]
	var at: Vector2 = flat[0] + Vector2(-6, -10)
	Props.box(lifts, Vector3(at.x, flat[2], at.y), Vector3(5, 0.5, 5), POLE)
	for corner in [Vector2(-2.3, -2.3), Vector2(2.3, -2.3), Vector2(-2.3, 2.3), Vector2(2.3, 2.3)]:
		Props.box(lifts, Vector3(at.x + corner.x, flat[2], at.y + corner.y), Vector3(0.3, 30, 0.3), POLE, 0.0, false)
	totem(lifts, flat[0] + Vector2(6, 4), flat[2], 7.0, PAINT)


func _clear(point: Vector2) -> bool:
	if ragged_distance(point, TOWN, TOWN_FLAT, true) < TOWN_FLAT + 4.0 or _road_distance(point, ROAD_WIDTH + 3.0) < ROAD_WIDTH + 2.0:
		return false
	for flat: Array in FLATS:
		if ragged_distance(point, flat[0], flat[1], true) < flat[1] + 3.0:
			return false
	return true


## Round oaks on the grass and pines on the hills (Nature's, one solid
## each), never on bare rock.
func _build_trees() -> void:
	var trees := StaticBody3D.new()
	trees.name = "Trees"
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var pines := variant_lists(TREE_VARIANTS)
	var oaks := variant_lists(TREE_VARIANTS)
	var trunk_shape := CylinderShape3D.new()
	trunk_shape.radius = 0.45
	trunk_shape.height = 4.0
	var edge := SIZE / 2.0 - 8.0
	for attempt in TREE_ATTEMPTS:
		var point := CENTER + Vector2(rng.randf_range(-edge, edge), rng.randf_range(-edge, edge))
		var y := height_at(point.x, point.y)
		if y < WATER_LEVEL + 0.6 or y > 28.0 or not _clear(point) or rng.randf() > 0.03 + 0.18 * smoothstep(8.0, 16.0, y) \
				or shows_rock(point, y, _ground_layers):
			continue
		var size := rng.randf_range(0.8, 1.3)
		var base := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), Vector3(point.x, y, point.y))
		(pines if y > 12.0 and rng.randf() < 0.6 else oaks)[rng.randi_range(0, TREE_VARIANTS - 1)].append(base)
		var collision := CollisionShape3D.new()
		collision.shape = trunk_shape
		collision.position = Vector3(point.x, y + 2.0, point.y)
		trees.add_child(collision)
	# Added once its shapes are in.
	add_child(trees)
	draw_trees(trees, pines, oaks, SEED)


func _build_rocks() -> void:
	var rocks := StaticBody3D.new()
	rocks.name = "Rocks"
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 2
	var placed := variant_lists(ROCK_VARIANTS)
	var edge := SIZE / 2.0 - 6.0
	for attempt in ROCK_ATTEMPTS:
		var point := CENTER + Vector2(rng.randf_range(-edge, edge), rng.randf_range(-edge, edge))
		var y := height_at(point.x, point.y)
		if y < WATER_LEVEL + 0.4 or rng.randf() > 0.04 + 0.4 * smoothstep(9.0, 20.0, y) or not _clear(point):
			continue
		var size := Vector3(rng.randf_range(0.6, 2.2), rng.randf_range(0.4, 1.4), rng.randf_range(0.6, 2.2))
		placed[rng.randi_range(0, ROCK_VARIANTS - 1)].append(
			Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(size), Vector3(point.x, y + size.y * 0.15, point.y)))
		if size.x > 1.2 and size.z > 1.2:
			var collision := CollisionShape3D.new()
			var shape := SphereShape3D.new()
			shape.radius = minf(size.x, size.z) * 0.8
			collision.shape = shape
			collision.position = Vector3(point.x, y, point.y)
			rocks.add_child(collision)
	# Added once its shapes are in.
	add_child(rocks)
	draw_rocks(rocks, placed, SEED, false, "tan_rock")


## Tall plains grass and yellow flowers, and bushes, made near the camera
## (Zone.add_nature_clutter).
func _build_clutter() -> void:
	add_nature_clutter(_grass_at, _bush_at, SEED + 3)


## What grows at a point: tall grass, thickest on the golden patches, yellow
## flowers here and there; none on paths or rock. Called from a worker
## thread: it only reads.
func _grass_at(point: Vector2, rng: RandomNumberGenerator) -> Array:
	var y := ground_height(point.x, point.y)
	if y < WATER_LEVEL + 0.6 or y > 24.0 or not _clear_for_clutter(point):
		return []
	var layers := _ground_layers(point.x, point.y, y, _normal_at(point, y))
	if layers.b > 0.3 or layers.r > 0.4 or layers.g > 0.4:
		return []
	if rng.randf() > lerpf(0.5, 0.85, layers.a):
		return []
	var at := Vector3(point.x, y - 0.05, point.y)
	var spin := Basis(Vector3.UP, rng.randf() * TAU)
	if rng.randf() < 0.04:
		return ["flowers_yellow", Transform3D(spin.scaled(Vector3.ONE * rng.randf_range(0.8, 1.1)), at)]
	return ["plains_blades", Transform3D(spin.scaled(Vector3(1, rng.randf_range(0.8, 1.4), 1) * rng.randf_range(0.8, 1.15)), at)]


## A bush now and then.
func _bush_at(point: Vector2, rng: RandomNumberGenerator) -> Array:
	if rng.randf() > 0.04:
		return []
	var y := ground_height(point.x, point.y)
	if y < WATER_LEVEL + 0.8 or y > 24.0 or not _clear_for_clutter(point) or _normal_at(point, y).y < 0.8:
		return []
	var size := rng.randf_range(0.8, 1.3)
	var spin := Basis(Vector3.UP, rng.randf() * TAU)
	return [str(rng.randi_range(0, BUSH_VARIANTS - 1)),
		Transform3D(spin.scaled(Vector3(size, size * rng.randf_range(0.8, 1.1), size)), Vector3(point.x, y - 0.05, point.y))]


func _normal_at(point: Vector2, y: float) -> Vector3:
	return Vector3(y - ground_height(point.x + 0.8, point.y), 0.8, y - ground_height(point.x, point.y + 0.8)).normalized()


## A Hornkin longhouse you walk into (one solid, Nature's, 14 yards long,
## stretched to `length` and `depth`), its doorway turned by `yaw` (0 faces
## south), with a warm lamp inside.
func _longhouse(parent: Node3D, at: Vector3, length: float, yaw := 0.0, depth := 7.0) -> void:
	place_baked(parent, "longhouse", Transform3D(Basis(Vector3.UP, yaw) * Basis().scaled(Vector3(length / 14.0, 1.0, depth / 7.0)), at))
	indoor_air(parent, Transform3D(Basis(Vector3.UP, yaw), at + Vector3(0, 3.0, 0)), Vector3(length - 0.35, 6.0, depth - 0.35))
	# Its lamp, flickering.
	Fire.make(parent, at + Vector3(0, 2.62, 0), 0.0, length * 0.9, 1.3, Color(1.0, 0.75, 0.45))


## Open ground: not on roads, in the village or on the camps.
func _clear_for_clutter(point: Vector2) -> bool:
	if ragged_distance(point, TOWN, TOWN_FLAT, true) < TOWN_FLAT - 2.0 or _road_distance(point, ROAD_WIDTH + 1.0) < ROAD_WIDTH + 0.8:
		return false
	for flat: Array in FLATS:
		if ragged_distance(point, flat[0], flat[1], true) < flat[1]:
			return false
	return true


## The gates shut across the passes south to Windspire Mesa, east to the
## Sunburnt Steppe and north to the Cragspire Peaks (Zone.build_pass_gates):
## stone and poles under hide.
func pass_gate_look() -> Dictionary:
	return { "stone": ROCK, "door": POLE, "roof": DARK_HIDE, "metal": IRON }
