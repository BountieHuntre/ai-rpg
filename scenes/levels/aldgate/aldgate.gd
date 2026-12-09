class_name Aldgate
extends Zone
## The Humans' capital (docs/concepts/zones/aldgate.md), standing in for
## classic's Stormwind: a walled city of white stone and blue slate on a bay
## in the west of an 800-yard square of steep hills, west of Harrowfield
## over its pass. The Kings' Road runs down a valley from the pass to the
## Gate of Kings; the Aldwater comes down from the south-east hills and runs
## through the city as a canal into the bay, where the Harbour lies outside
## the west wall. No creatures: a city. The city itself is AldgateCity
## (aldgate_city.gd), laid out in its own yards with its streets at CITY_Y.
## -Z is north.

const ZONE_NAME := "Aldgate"
const CENTER := Vector2(-900, 600)
static var SIZE := 800.0
static var STEP := 2.5
static var SEED := 5101
## The streets' height: the city, the harbour's quay and the Kings' Road's
## end at the gate stand this high, the sea (SEA_LEVEL) below them.
const CITY_Y := 3.0
## How far round the walls the ground is kept level with the streets.
static var CITY_MARGIN := 22.0
## Over how many yards the level ground round the city eases into the hills.
static var CITY_FADE := 45.0
## The bed of the canal, the moat and the Aldwater.
static var RIVER_BED := 0.3
## Half the Aldwater's width outside the city, and its canal's inside.
static var RIVER_HALF := 6.0
## The valley floor beside the Aldwater, and over how far it eases into the hills.
static var VALLEY_Y := 3.4
static var VALLEY_HALF := 30.0
static var VALLEY_FADE := 60.0
## The Kings' Road's valley: half its floor's width and its sides' fade.
static var ROAD_FLOOR := 16.0
static var ROAD_FADE := 55.0
## The road's valley, from the pass's end down to the Gate of Kings.
const ROAD_VALLEY := [Vector2(-570, 600), Vector2(-640, 590), Vector2(-790, 560)]
## How far in from the border the valley is gone, leaving the pass its
## climb over the ridge.
static var PASS_KEEP := 20.0
## Half the road's paved width.
static var ROAD_WIDTH := 4.0
## The bay's bed, and over how many yards its banks rise.
static var BAY_BED := -2.4
static var BAY_BANK := 8.0
## Yards past the square's west edge the bay's open side reaches, out into
## the sea.
static var BAY_OPEN := 40.0
## The steep hills round the city: how high, and how broad.
static var HILL_RISE := 46.0
static var HILL_FREQUENCY := 0.0065

## The Harbour, outside the west wall, paved and level with the streets.
const HARBOUR := [Vector2(-1100, 330), Vector2(-1150, 330), Vector2(-1160, 420), Vector2(-1190, 470),
	Vector2(-1205, 490), Vector2(-1150, 548), Vector2(-1100, 548)]
## The walls and the harbour, as one walled place (Zone.enclosures).
const CITY_BOX := Rect2(-1210, 325, 420, 385)
## Where the dead come back: Cathedral Square, before the Dawnbringer.
const GRAVEYARD := Vector3(-912, CITY_Y, 548)
const GRAVEYARD_FACING := PI / 2.0

var PLACES: Array = []
var ROADS: Array = []
var ENCLOSURES: Array = []

const ROCK := Color(0.46, 0.44, 0.4)
const STONE := Color(1.0, 0.98, 0.92)
const SLATE := Color(0.24, 0.34, 0.62)
const WOOD := Color(0.43, 0.3, 0.19)

var _hills := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _meadow := FastNoiseLite.new()
## The walls grown by CITY_MARGIN, and the city's outline for paving.
var _city: PackedVector2Array
var _walls_outline: PackedVector2Array
var _bay: PackedVector2Array
var _harbour: PackedVector2Array
## The city, built in _ready.
var city: AldgateCity


func _init() -> void:
	load_layout()
	_hills.seed = SEED
	_hills.frequency = HILL_FREQUENCY
	_hills.fractal_octaves = 3
	_detail.seed = SEED + 1
	_detail.frequency = 0.06
	_meadow.seed = SEED + 2
	_meadow.frequency = 0.02
	_walls_outline = PackedVector2Array(AldgateCity.WALL)
	_city = Geometry2D.offset_polygon(_walls_outline, CITY_MARGIN)[0]
	# The bay's open side runs out into the sea past the square's edge, so no
	# bank rises between them.
	_bay = PackedVector2Array(AldgateCity.BAY)
	_bay[0] = Vector2(-1300.0 - BAY_OPEN, _bay[0].y)
	_bay[_bay.size() - 1] = Vector2(-1300.0 - BAY_OPEN, _bay[_bay.size() - 1].y)
	_harbour = PackedVector2Array(HARBOUR)
	continent = "aldmark"
	zone_name = ZONE_NAME
	center = CENTER
	size = SIZE
	graveyard = GRAVEYARD
	graveyard_facing = GRAVEYARD_FACING
	hub = Vector2(-930, 530)
	hub_name = "Aldgate"
	places = PLACES
	spawns = []
	chests = []
	enclosures = ENCLOSURES


func _ready() -> void:
	Props.use_texture(ROCK, "rock", 3.0)
	build_ground(STEP, _ground_tint, _ground_layers)
	build_water(SEA_LEVEL, true)
	build_edges()
	city = AldgateCity.new()
	add_child(city)
	city.build(self, CITY_Y)
	# The city's walls, the harbour with them, are a walled place bots go in
	# and out of by the Gate of Kings; the halls inside it are their own.
	enclosures.append([CITY_BOX.position.x, CITY_BOX.position.y, CITY_BOX.end.x, CITY_BOX.end.y, Vector2(-758, 560), Vector2(-812, 560)])
	for room: Array in city.rooms:
		enclosures.append(room)
	_place_npcs()
	# The forge in Crafters' Lane, by the Mining trainer.
	var forge: Vector3 = city.forge_at
	build_forge(self, Vector3(forge.x, CITY_Y, forge.z), city.forge_facing, Color(0.55, 0.54, 0.52), WOOD)
	_build_trees()
	_build_rocks()
	add_nature_clutter(_grass_at, _bush_at, SEED + 3)
	spawn_creatures(SEED + 3, "Ald", [], SEA_LEVEL)
	spawn_objects(SEED + 6, SEA_LEVEL)


## The NPCs the city keeps spots for (AldgateCity.spots, by node name) go
## there, facing the way given; the rest stand where the scene has them.
func _place_npcs() -> void:
	for key: String in city.spots:
		var npc := get_node_or_null(key) as Npc
		if npc == null:
			push_warning("Aldgate: no NPC %s for its spot" % key)
			continue
		var spot: Array = city.spots[key]
		var at: Vector3 = spot[0]
		var facing: Vector3 = spot[1]
		npc.position = at + Vector3(0, CITY_Y, 0)
		npc.rotation.y = atan2(facing.x, facing.z)
		npc._home = npc.position
		npc._home_yaw = npc.rotation.y


# Shape of the land.

## The city, the harbour, the bay, the road and the river stay clear of the
## edge mountains and the rolling hills.
func edge_keep_more() -> Array:
	var circles: Array = [[Vector2(-945, 517), 190.0], [Vector2(-1160, 430), 90.0], [Vector2(-1225, 300), 80.0]]
	for corner: Vector2 in AldgateCity.WALL:
		circles.append([corner, 40.0])
	return [circles, [ROAD_VALLEY.slice(1), AldgateCity.RIVER]]


## A capital has no wild dens dug into its hills.
func _place_wild_caves() -> void:
	pass


## Its map is the city plain, its buildings and objects from above, with no
## markers; places are named under the mouse.
func map_draws_buildings() -> bool:
	return true


## Nor herbs and ore to gather.
func gather_kinds() -> Dictionary:
	return {}


## Distance from a polygon's outline, negative inside it.
static func _signed_distance(point: Vector2, poly: PackedVector2Array) -> float:
	var best := INF
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		best = minf(best, point.distance_to(Geometry2D.get_closest_point_to_segment(point, a, b)))
	return -best if Geometry2D.is_point_in_polygon(point, poly) else best


func height_at(x: float, z: float) -> float:
	var point := Vector2(x, z)
	var ring := edge_ring(point)
	var height := base_height(x, z) + mountain_height(x, z, ring)
	# Steep hills everywhere but the edge mountains, which take over.
	height += HILL_RISE * clampf(0.55 + _hills.get_noise_2d(x, z) * 0.9, 0.0, 1.0) * (1.0 - ring)
	# The Kings' Road's valley, from the pass's floor down to the gate.
	# It begins at the pass's end: from there to the border the pass is cut
	# as every zone's is (carve_passes), so the valley fades out toward it.
	var t := _along(point, ROAD_VALLEY)
	var pass_y := base_height(ROAD_VALLEY[0].x, ROAD_VALLEY[0].y)
	var floor_y := lerpf(pass_y, CITY_Y, smoothstep(0.1, 1.0, t[1]))
	var open := smoothstep(ROAD_FLOOR, ROAD_FLOOR + ROAD_FADE, t[0])
	open = lerpf(1.0, open, smoothstep(PASS_KEEP, PASS_KEEP + ROAD_FADE, -500.0 - x))
	height = lerpf(floor_y, height, open)
	# The Aldwater's valley, and the city and harbour levelled.
	var river := distance_to_line(point, AldgateCity.RIVER)
	height = lerpf(VALLEY_Y, height, smoothstep(VALLEY_HALF, VALLEY_HALF + VALLEY_FADE, river))
	var level := minf(_signed_distance(point, _city), _signed_distance(point, _harbour))
	height = lerpf(CITY_Y, height, smoothstep(0.0, CITY_FADE, level))
	# The river's bed, the canal's through the city and the moat.
	height = minf(height, lerpf(RIVER_BED, height, smoothstep(RIVER_HALF - 1.0, RIVER_HALF + 0.5, river)))
	var moat := distance_to_line(point, [Vector2(-776, 345), Vector2(-776, 705)])
	height = minf(height, lerpf(RIVER_BED, height, smoothstep(5.0, 6.5, moat)))
	# The bay: its bed below the sea, its banks steep (the quay stands on them).
	var bay := _signed_distance(point, _bay)
	height = minf(height, lerpf(BAY_BED, height, smoothstep(-BAY_BANK, 0.5, bay)))
	return carve_passes(x, z, height)


## [distance to a line, how far along it (0 to 1)].
static func _along(point: Vector2, line: Array) -> Array:
	var best := INF
	var best_at := 0.0
	var total := 0.0
	var lengths: Array[float] = []
	for i in line.size() - 1:
		lengths.append((line[i] as Vector2).distance_to(line[i + 1]))
		total += lengths[i]
	var run := 0.0
	for i in line.size() - 1:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		var k := clampf((point - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
		var d := point.distance_to(a + (b - a) * k)
		if d < best:
			best = d
			best_at = (run + lengths[i] * k) / total
		run += lengths[i]
	return [best, best_at]


## The bay keeps its water right up to its shore: no beach rises across its
## mouth where the square's land meets the map's sea.
func _shore(point: Vector2, height: float) -> float:
	var shore := super(point, height)
	if _signed_distance(point, _bay) < 30.0:
		return minf(shore, height)
	return shore


## The textured ground's layers (Zone.build_ground): r dirt (by the river
## and in patches), g cobbles (the city, the harbour and the Kings' Road),
## b rock (steep and high ground), a forest floor under the hills' woods.
func _ground_layers(x: float, z: float, y: float, normal: Vector3) -> Color:
	var point := Vector2(x, z)
	var paved := 1.0 - smoothstep(-2.0, 1.0, minf(_signed_distance(point, _walls_outline), _signed_distance(point, _harbour)))
	paved = maxf(paved, 1.0 - smoothstep(ROAD_WIDTH, ROAD_WIDTH + 1.5, distance_to_line(point, AldgateCity.ROAD)))
	paved = maxf(paved, 1.0 - smoothstep(9.0, 10.5, distance_to_line(point, [Vector2(-790, 560), Vector2(-768, 560)])))
	if AldgateCity.MAGES.grow(-2.0).has_point(point):
		paved = 0.0
	var dirt := (1.0 - smoothstep(RIVER_HALF + 1.0, RIVER_HALF + 6.0, distance_to_line(point, AldgateCity.RIVER))) * 0.8
	dirt = maxf(dirt, smoothstep(0.35, 0.6, _detail.get_noise_2d(x * 0.2, z * 0.2)) * 0.6)
	var rock := maxf(smoothstep(0.8, 0.62, normal.y), smoothstep(34.0, 48.0, y))
	var woods := smoothstep(0.1, 0.4, _meadow.get_noise_2d(x, z)) * smoothstep(8.0, 14.0, y)
	return Color(dirt * (1.0 - paved), paved, rock * (1.0 - paved), woods)


func _ground_tint(x: float, z: float, _y: float, _normal: Vector3) -> Color:
	var shade := 1.0 + _detail.get_noise_2d(x, z) * 0.07
	return Color(shade, shade, shade)


## Nothing grows in the city, the harbour, on the road or by the water.
func _clear(point: Vector2) -> bool:
	if _signed_distance(point, _city) < 10.0 or _signed_distance(point, _harbour) < 10.0 or _signed_distance(point, _bay) < 6.0:
		return false
	if distance_to_line(point, AldgateCity.ROAD) < ROAD_WIDTH + 4.0 or distance_to_line(point, AldgateCity.RIVER) < RIVER_HALF + 3.0:
		return false
	return distance_to_pass(point) > 12.0


## Oaks on the lower slopes and pines higher up, thick in the woods.
func _build_trees() -> void:
	var trees := StaticBody3D.new()
	trees.name = "Trees"
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var pines := variant_lists(TREE_VARIANTS)
	var oaks := variant_lists(TREE_VARIANTS)
	var trunk_shape := CylinderShape3D.new()
	trunk_shape.radius = 0.4
	trunk_shape.height = 4.0
	var edge := SIZE / 2.0 - 10.0
	for attempt in 18000:
		var point := CENTER + Vector2(rng.randf_range(-edge, edge), rng.randf_range(-edge, edge))
		if not _clear(point):
			continue
		var y := height_at(point.x, point.y)
		if y < SEA_LEVEL + 1.0 or y > 60.0:
			continue
		var woods := smoothstep(0.1, 0.4, _meadow.get_noise_2d(point.x, point.y))
		if rng.randf() > 0.04 + 0.3 * woods or shows_rock(point, y, _ground_layers):
			continue
		var size_scale := rng.randf_range(0.85, 1.35)
		var base := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size_scale), Vector3(point.x, y, point.y))
		var pine := rng.randf() < smoothstep(10.0, 35.0, y)
		(pines if pine else oaks)[rng.randi_range(0, TREE_VARIANTS - 1)].append(base)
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
	for attempt in 5000:
		var point := CENTER + Vector2(rng.randf_range(-edge, edge), rng.randf_range(-edge, edge))
		if not _clear(point):
			continue
		var y := height_at(point.x, point.y)
		if y < SEA_LEVEL + 0.4 or rng.randf() > 0.05 + 0.4 * smoothstep(15.0, 35.0, y):
			continue
		var size_scale := Vector3(rng.randf_range(0.6, 2.4), rng.randf_range(0.4, 1.5), rng.randf_range(0.6, 2.4))
		placed[rng.randi_range(0, ROCK_VARIANTS - 1)].append(
			Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(size_scale), Vector3(point.x, y + size_scale.y * 0.15, point.y)))
		if size_scale.x > 1.2 and size_scale.z > 1.2:
			var collision := CollisionShape3D.new()
			var shape := SphereShape3D.new()
			shape.radius = minf(size_scale.x, size_scale.z) * 0.8
			collision.shape = shape
			collision.position = Vector3(point.x, y, point.y)
			rocks.add_child(collision)
	add_child(rocks)
	draw_rocks(rocks, placed, SEED)


## Grass and flowers on the hills (a worker thread: it only reads).
func _grass_at(point: Vector2, rng: RandomNumberGenerator) -> Array:
	if not _clear(point):
		return []
	var y := ground_height(point.x, point.y)
	if y < SEA_LEVEL + 1.0 or y > 50.0:
		return []
	var layers := _ground_layers(point.x, point.y, y, _normal_at(point, y))
	if layers.b > 0.3 or layers.g > 0.3 or rng.randf() > 0.75:
		return []
	var at := Vector3(point.x, y - 0.05, point.y)
	var spin := Basis(Vector3.UP, rng.randf() * TAU)
	if layers.a > 0.4 and rng.randf() < 0.4:
		return ["ferns", Transform3D(spin.scaled(Vector3.ONE * rng.randf_range(0.8, 1.3)), at)]
	if _meadow.get_noise_2d(point.x * 3.0, point.y * 3.0) > 0.3 and rng.randf() < 0.3:
		var kind: String = ["flowers_yellow", "flowers_white", "flowers_blue"][rng.randi_range(0, 2)]
		return [kind, Transform3D(spin.scaled(Vector3.ONE * rng.randf_range(0.8, 1.1)), at)]
	if rng.randf() < 0.3:
		return ["tall", Transform3D(spin.scaled(Vector3(1, rng.randf_range(1.1, 1.5), 1) * rng.randf_range(0.9, 1.2)), at)]
	return ["grass", Transform3D(spin.scaled(Vector3(1, rng.randf_range(0.7, 1.1), 1) * rng.randf_range(0.8, 1.15)), at)]


func _bush_at(point: Vector2, rng: RandomNumberGenerator) -> Array:
	if rng.randf() > 0.06 or not _clear(point):
		return []
	var y := ground_height(point.x, point.y)
	if y < SEA_LEVEL + 1.5 or y > 45.0 or _normal_at(point, y).y < 0.8:
		return []
	var s := rng.randf_range(0.7, 1.3)
	return [str(rng.randi_range(0, BUSH_VARIANTS - 1)),
		Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.7, 0.9), s)), Vector3(point.x, y - 0.05, point.y))]


func _normal_at(point: Vector2, y: float) -> Vector3:
	return Vector3(y - ground_height(point.x + 0.8, point.y), 0.8, y - ground_height(point.x, point.y + 0.8)).normalized()


## A capital's gate: white stone and blue slate.
func pass_gate_look() -> Dictionary:
	return { "stone": STONE, "door": WOOD, "roof": SLATE, "metal": Color(0.92, 0.72, 0.26) }
