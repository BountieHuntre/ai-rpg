class_name Ironmaw
extends Zone
## The Orcs' capital (docs/concepts/zones/ironmaw.md), standing in for
## classic's Orgrimmar: a fortress dug into a red mountain, its city a
## branching canyon of hollows cut into the rock and joined by narrow ways,
## only its mouth walled and gated (the Iron Gate). The Redsand Coast's east
## pass leads down a gulch to the gate. Around it the Iron Crags, red
## mountains with no way in, run north and east to the sea cliffs. No
## creatures: a city. The city's buildings are IronmawCity
## (ironmaw_city.gd); the canyon itself is the ground, cut here.
## The zone's square is 500 yards (x 2300 to 2800), the plan's rect's west
## part; the map's land past it is the zone's too (ZoneLand), all crags.
## -Z is north.

const ZONE_NAME := "Ironmaw Hold"
const CENTER := Vector2(2550, -2150)
static var SIZE := 500.0
static var STEP := 2.5
static var SEED := 6201
## The canyon floor's height: every hollow and way but the gulch, the
## Ancestors' Ledge and the Skyport's ledge.
const CITY_Y := 6.0
## How high the massif stands over the canyon floor, and how much its top
## rolls (by noise).
static var MASSIF_RISE := 44.0
static var MASSIF_ROLL := 10.0
static var MASSIF_FREQUENCY := 0.008
## Crags along the massif's top: ridges of rock rising up to this high over
## it, about this often (yards apart), so its top isn't a plain.
static var CRAG_HEIGHT := 24.0
static var CRAG_SPACING := 90.0
## Above this height over the floor the massif shows bare rock.
static var MASSIF_ROCK := 30.0
## The canyon's walls: yards from the floor's edge to the cliff's top (the
## sheer part), and the gentler slope above it to the massif's top.
static var WALL_RUN := 5.5
static var SLOPE_RUN := 40.0
## The sheer part's share of the rise; the rest is the slope above it.
static var SHEER := 0.78
## How far the cliffs' foot wanders in and out (yards): a little often,
## more in broad lobes (the hollows' own lobes come from their shapes).
static var WALL_WANDER := 2.5
static var LOBE_WANDER := 6.0
## How far the hollows' rims bulge in and out of their ovals in three and
## five lobes, as a share of their size (the concept's drawing).
static var HOLLOW_LOBES := 0.12
## How much of the broad lobes' noise still moves the hollows' rims (their
## shapes are the concept's; the noise only roughens them).
static var HOLLOW_NOISE := 0.3
## The Ancestors' Ledge and the Skyport's ledge stand this high over the floor.
static var LEDGE_RISE := 3.5
static var SKY_RISE := 24.0
## The Spirit Pools: their beds below the floor and their water.
static var POOL_BED := 1.8
static var POOL_WATER := 0.45
## How far in from the border the gulch is gone, leaving the pass its climb.
static var PASS_KEEP := 20.0

## The hollows, lobed ovals as the concept draws them: [middle, half width
## (x), half depth (z), seed of their lobes] (`hollow_distance`).
const HOLLOWS := [
	[Vector2(2500, -2160), 72.0, 62.0, 1.0],   # the Anvil Court
	[Vector2(2660, -2060), 62.0, 50.0, 2.0],   # the Forge Hollow
	[Vector2(2495, -2030), 55.0, 45.0, 3.0],   # the Spirit Pools
	[Vector2(2712, -2168), 50.0, 46.0, 4.0],   # the Warlord's yard
	[Vector2(2682, -2338), 20.0, 15.0, 6.0],   # the Dark Rift's hollow, by the Bone Den
]
## The Anvil Court ends in a straight face this far inside the Iron Gate,
## and the Warlord's yard in the Hall's carved face.
const GATE_FACE := 2441.0
const LEDGE := Vector2(2565, -1985)
## The Ancestors' Ledge, a lobed oval as the hollows: it wins over the
## hollows' floors where they meet, standing over them on a short wall.
const LEDGE_SHAPE := [LEDGE, 32.0, 20.0, 5.0]
## The Dark Rift: a cleft widening from the Narrows to the Ember Chasm.
const RIFT := [Vector2(2640, -2300), Vector2(2668, -2330), Vector2(2735, -2375), Vector2(2752, -2395),
	Vector2(2742, -2402), Vector2(2720, -2385), Vector2(2650, -2345), Vector2(2628, -2312)]
const SKYPORT := Vector2(2402, -2272)
static var SKYPORT_RADIUS := 12.0
## The ways between them: [points, half width].
## Each runs from its hollow's middle, so it always reaches it.
const WAYS := [
	[[Vector2(2500, -2160), Vector2(2540, -2210), Vector2(2575, -2252), Vector2(2612, -2285), Vector2(2640, -2302)], 10.0],   # the Narrows
	[[Vector2(2635, -2300), Vector2(2672, -2330), Vector2(2742, -2390)], 7.0],                                                # the Dark Rift
	[[Vector2(2500, -2160), Vector2(2610, -2166), Vector2(2712, -2168)], 12.0],                                               # to the Warlord
	[[Vector2(2500, -2160), Vector2(2545, -2118), Vector2(2588, -2090), Vector2(2662, -2058)], 11.0],                         # to the forges
	[[Vector2(2500, -2160), Vector2(2496, -2090), Vector2(2492, -2030)], 11.0],                                               # to the pools
]
## The gulch from the pass's end to the Iron Gate, its floor easing from the
## pass's height down to the city's.
const GULCH := [Vector2(2370, -2150), Vector2(2405, -2158), Vector2(2445, -2160)]
static var GULCH_HALF := 17.0
## The rock steps from the pools up to the Ancestors' Ledge.
const LEDGE_STEPS := [Vector2(2520, -2015), Vector2(2557, -1995)]
static var STEPS_HALF := 4.0
## The Skyport's ramp, cut into the gulch's north wall, up to its ledge.
## It switches back up the wall as the concept draws it.
const SKY_RAMP := [Vector2(2360, -2172), Vector2(2372, -2200), Vector2(2350, -2222), Vector2(2380, -2240), Vector2(2397, -2262)]
static var RAMP_HALF := 3.5
## The Warlord's Hall's floor, cut back into the east wall.
const HALL_FLOOR := Rect2(2742, -2188, 46, 40)
## The Spirit Pools' three pools: [middle, radius].
const POOLS := [[Vector2(2480, -2040), 11.0], [Vector2(2506, -2020), 8.0], [Vector2(2512, -2048), 7.0]]

## Where the dead come back: the Ancestors' Ledge.
const GRAVEYARD := Vector3(2566, CITY_Y + 3.5, -1984)
const GRAVEYARD_FACING := PI

var PLACES: Array = []
var ROADS: Array = []
var ENCLOSURES: Array = []

## The Redsand Coast's red land's painted ground.
const GROUND_TEXTURES := {
	"grass_tex": "red_earth", "forest_tex": "dry_scrub", "dirt_tex": "red_dirt", "cobble_tex": "sand", "rock_tex": "red_rock",
}
const RED_ROCK := Color(0.58, 0.32, 0.22)
const DARK_ROCK := Color(0.42, 0.25, 0.19)

var _massif := FastNoiseLite.new()
var _wander := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _crags := FastNoiseLite.new()
## The city, built in _ready.
var city: IronmawCity


func _init() -> void:
	load_layout()
	_massif.seed = SEED
	_massif.frequency = MASSIF_FREQUENCY
	_massif.fractal_octaves = 3
	_wander.seed = SEED + 1
	_wander.frequency = 0.05
	_detail.seed = SEED + 2
	_detail.frequency = 0.06
	_crags.seed = SEED + 5
	_crags.frequency = 1.0 / CRAG_SPACING
	_crags.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_crags.fractal_octaves = 3
	continent = "kareth"
	zone_name = ZONE_NAME
	center = CENTER
	size = SIZE
	graveyard = GRAVEYARD
	graveyard_facing = GRAVEYARD_FACING
	hub = Vector2(2500, -2160)
	hub_name = "Ironmaw Hold"
	places = PLACES
	spawns = []
	chests = []
	enclosures = ENCLOSURES


func _ready() -> void:
	Props.use_texture(RED_ROCK, "red_rock", 3.0)
	Props.use_texture(DARK_ROCK, "red_rock", 3.0)
	build_ground(STEP, _ground_tint, _ground_layers, GROUND_TEXTURES)
	build_edges()
	_build_pools()
	city = IronmawCity.new()
	add_child(city)
	city.build(self, CITY_Y)
	_place_npcs()
	build_forge(self, city.forge_at, city.forge_facing, DARK_ROCK, IronmawCity.LOG)
	_build_rocks()
	spawn_creatures(SEED + 3, "Iron", [], SEA_LEVEL)
	spawn_objects(SEED + 6, SEA_LEVEL)


## The NPCs the city keeps spots for (IronmawCity.spots, by node name) go
## there, facing the way given; the rest stand where the scene has them.
func _place_npcs() -> void:
	for key: String in city.spots:
		var npc := get_node_or_null(key) as Npc
		if npc == null:
			push_warning("Ironmaw Hold: no NPC %s for its spot" % key)
			continue
		var spot: Array = city.spots[key]
		var at: Vector3 = spot[0]
		var facing: Vector3 = spot[1]
		npc.position = at
		npc.rotation.y = atan2(facing.x, facing.z)
		npc._home = npc.position
		npc._home_yaw = npc.rotation.y


## Water in the Spirit Pools: a small sheet of the water shader over each.
func _build_pools() -> void:
	var shaded := ShaderMaterial.new()
	shaded.shader = WATER_SHADER
	shaded.set_shader_parameter("ripple_noise", patch_noise())
	for pool: Array in POOLS:
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE * (pool[1] as float) * 2.4
		plane.material = shaded
		var view := MeshInstance3D.new()
		view.name = "Pool"
		view.mesh = plane
		view.position = Vector3(pool[0].x, CITY_Y - POOL_WATER, pool[0].y)
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(view)


# Shape of the land.

## The canyon, the gulch and the ledges stay clear of the edge mountains
## and the rolling hills.
func edge_keep_more() -> Array:
	var circles: Array = []
	for hollow: Array in HOLLOWS:
		circles.append([hollow[0], hollow_reach(hollow) + LOBE_WANDER + 16.0])
	circles.append([LEDGE, hollow_reach(LEDGE_SHAPE) + 12.0])
	circles.append([SKYPORT, SKYPORT_RADIUS + 10.0])
	circles.append([HALL_FLOOR.get_center(), 34.0])
	var lines: Array = [GULCH, LEDGE_STEPS, SKY_RAMP, RIFT]
	for way: Array in WAYS:
		lines.append(way[0])
	return [circles, lines]


## A capital has no wild dens dug into its rock.
func _place_wild_caves() -> void:
	pass


## Its map is the city plain, its buildings from above, with no markers.
func map_draws_buildings() -> bool:
	return true


## Nor herbs and ore to gather.
func gather_kinds() -> Dictionary:
	return {}


## [distance to a line, how far along it (0 to 1)].
static func _along(point: Vector2, line: Array) -> Array:
	return Aldgate._along(point, line)


## The ground of the massif with the canyon cut into it: each floor (the
## hollows, the ways, the ledges, the gulch and the ramp) with its walls
## rising to the massif's top, the lowest of them taken, so floors of
## different heights meet without a seam.
func _canyon(point: Vector2) -> float:
	var small := _wander.get_noise_2d(point.x, point.y) * WALL_WANDER
	var wander := small + _wander.get_noise_2d(point.x * 0.15, point.y * 0.15) * LOBE_WANDER
	var top := _massif_top(point)
	var best := INF
	var ledge := hollow_distance(point, LEDGE_SHAPE) + small
	for i in HOLLOWS.size():
		var d := hollow_distance(point, HOLLOWS[i]) + small + (wander - small) * HOLLOW_NOISE
		if i == 0:
			d = maxf(d, GATE_FACE - point.x)
		elif i == 3:
			d = maxf(d, point.x - HALL_FLOOR.position.x)
		# The Ledge stands over any hollow it reaches into.
		d = maxf(d, -ledge)
		best = minf(best, _walled(CITY_Y, top, d))
	best = minf(best, _walled(CITY_Y + LEDGE_RISE, top, ledge))
	best = minf(best, _walled(CITY_Y, top, _polygon_distance(point, RIFT) + small))
	best = minf(best, _walled(CITY_Y + SKY_RISE, top, point.distance_to(SKYPORT) - SKYPORT_RADIUS + small * 0.5))
	for way: Array in WAYS:
		best = minf(best, _walled(CITY_Y, top, distance_to_line(point, way[0]) - (way[1] as float) + wander))
	# The Warlord's Hall's floor, a square cut into the east wall.
	var hall := Vector2(maxf(maxf(HALL_FLOOR.position.x - point.x, point.x - HALL_FLOOR.end.x), 0.0),
		maxf(maxf(HALL_FLOOR.position.y - point.y, point.y - HALL_FLOOR.end.y), 0.0))
	var inside := maxf(HALL_FLOOR.position.x - point.x, point.x - HALL_FLOOR.end.x)
	inside = maxf(inside, maxf(HALL_FLOOR.position.y - point.y, point.y - HALL_FLOOR.end.y))
	best = minf(best, _walled(CITY_Y, top, hall.length() if inside > 0.0 else inside))
	# The steps up to the Ledge, and the Skyport's ramp.
	var steps := _along(point, LEDGE_STEPS)
	best = minf(best, _walled(lerpf(CITY_Y, CITY_Y + LEDGE_RISE, smoothstep(0.1, 0.75, steps[1])), top, steps[0] - STEPS_HALF))
	var gulch := _gulch_floor(point)
	var ramp := _along(point, SKY_RAMP)
	var start := _gulch_floor(SKY_RAMP[0])
	best = minf(best, _walled(lerpf(start[1], CITY_Y + SKY_RISE, ramp[1]), top, ramp[0] - RAMP_HALF))
	# The gulch, faded out toward the border, where the pass is cut as every
	# zone's is (carve_passes).
	var gulch_wall := _walled(gulch[1], top, gulch[0] - GULCH_HALF + small)
	var open := smoothstep(PASS_KEEP, PASS_KEEP + 40.0, point.x - (CENTER.x - SIZE / 2.0))
	best = minf(best, lerpf(top, gulch_wall, open))
	return best


## How far a point is outside a lobed oval [middle, half width, half depth,
## seed] (negative inside), in yards along the line from its middle: the
## concept's blob, r = 1 + l sin(3a + seed) + 0.6 l sin(5a + 2 seed).
static func hollow_distance(point: Vector2, hollow: Array) -> float:
	var middle: Vector2 = hollow[0]
	var half := Vector2(hollow[1], hollow[2])
	var local := (point - middle) / half
	var a := atan2(local.y, local.x)
	var r := _lobed(a, hollow[3])
	return (local.length() - r) * (Vector2(cos(a), sin(a)) * half).length()


## How far a hollow's rim lies from its middle toward `angle` (radians, from
## +x toward +z).
static func hollow_radius(hollow: Array, angle: float) -> float:
	var half := Vector2(hollow[1], hollow[2])
	var a := atan2(sin(angle) / half.y, cos(angle) / half.x)
	return _lobed(a, hollow[3]) * (Vector2(cos(a), sin(a)) * half).length()


## The furthest a hollow's rim reaches from its middle.
static func hollow_reach(hollow: Array) -> float:
	return maxf(hollow[1], hollow[2]) * (1.0 + HOLLOW_LOBES * 1.6)


static func _lobed(a: float, seed_value: float) -> float:
	return 1.0 + HOLLOW_LOBES * sin(a * 3.0 + seed_value) + HOLLOW_LOBES * 0.6 * sin(a * 5.0 + seed_value * 2.0)


## How far a point is outside a polygon (negative inside).
static func _polygon_distance(point: Vector2, polygon: Array) -> float:
	var nearest := INF
	for i in polygon.size():
		var a: Vector2 = polygon[i]
		var b: Vector2 = polygon[(i + 1) % polygon.size()]
		nearest = minf(nearest, point.distance_to(Geometry2D.get_closest_point_to_segment(point, a, b)))
	return -nearest if Geometry2D.is_point_in_polygon(point, PackedVector2Array(polygon)) else nearest


## The gulch at a point: [distance to its line, its floor's height there].
func _gulch_floor(point: Vector2) -> Array:
	var t := _along(point, GULCH)
	var pass_y := base_height(GULCH[0].x, GULCH[0].y)
	return [t[0], lerpf(pass_y, CITY_Y, smoothstep(0.0, 0.8, t[1]))]


## A floor at `floor_y` walled up to `top`: level inside (d below 0), a sheer
## cliff over WALL_RUN, then a slope to the massif's top.
func _walled(floor_y: float, top: float, d: float) -> float:
	if d <= 0.0:
		return floor_y
	var rise := SHEER * smoothstep(0.0, WALL_RUN, d) + (1.0 - SHEER) * smoothstep(WALL_RUN, WALL_RUN + SLOPE_RUN, d)
	return lerpf(floor_y, maxf(top, floor_y), rise)


## The massif's top at a point (without the edge mountains).
func _massif_top(point: Vector2) -> float:
	var crag := clampf(_crags.get_noise_2d(point.x, point.y) * 0.5 + 0.5, 0.0, 1.0)
	return CITY_Y + MASSIF_RISE + _massif.get_noise_2d(point.x, point.y) * MASSIF_ROLL + pow(crag, 2.5) * CRAG_HEIGHT


func height_at(x: float, z: float) -> float:
	var point := Vector2(x, z)
	var ring := edge_ring(point)
	var height := _canyon(point)
	# The edge mountains rise over the massif toward the borders.
	height = base_height(x, z) + (height - base_height(x, z)) * (1.0 - ring) + mountain_height(x, z, ring)
	# The Spirit Pools' beds.
	for pool: Array in POOLS:
		var d := point.distance_to(pool[0]) / (pool[1] as float)
		height = minf(height, lerpf(CITY_Y - POOL_BED, height, smoothstep(0.75, 1.0, d)))
	return carve_passes(x, z, height)


## The textured ground's layers (Zone.build_ground, GROUND_TEXTURES): r red
## dirt (the canyon floor, packed by feet), g sand (none), b red rock (the
## cliffs and the crags' tops), a dry scrub in patches up top.
func _ground_layers(x: float, z: float, y: float, normal: Vector3) -> Color:
	var floor_level := 1.0 - smoothstep(0.8, 2.5, y - CITY_Y)
	var ledges := 1.0 - smoothstep(0.6, 2.0, absf(y - CITY_Y - LEDGE_RISE))
	ledges = maxf(ledges, 1.0 - smoothstep(0.6, 2.0, absf(y - CITY_Y - SKY_RISE)))
	var dirt := maxf(floor_level, ledges * smoothstep(0.85, 0.95, normal.y)) * 0.9
	var rock := maxf(smoothstep(0.9, 0.72, normal.y), smoothstep(CITY_Y + MASSIF_ROCK - 6.0, CITY_Y + MASSIF_ROCK, y))
	var patch := Zone.land_noise().get_noise_2d(x * 2.3, z * 2.3)
	var scrub := smoothstep(-0.05, 0.3, patch) * (1.0 - dirt)
	return Color(dirt * (1.0 - rock), 0.0, rock, scrub)


## The textured ground's tint: a little noise, the canyon floor a touch
## darker where it's trodden.
func _ground_tint(x: float, z: float, y: float, _normal: Vector3) -> Color:
	var trodden := (1.0 - smoothstep(0.5, 2.0, y - CITY_Y)) * 0.08
	var shade := 1.0 + _detail.get_noise_2d(x, z) * 0.07 - trodden
	return Color(shade, shade, shade)


## Fallen boulders at the cliffs' feet, none on the ways.
func _build_rocks() -> void:
	var rocks := StaticBody3D.new()
	rocks.name = "Rocks"
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 4
	var placed := variant_lists(ROCK_VARIANTS)
	var edge := SIZE / 2.0 - 6.0
	for attempt in 6000:
		var point := CENTER + Vector2(rng.randf_range(-edge, edge), rng.randf_range(-edge, edge))
		var chance := rng.randf()
		var y := height_at(point.x, point.y)
		# By the cliffs' feet on the floor, and up on the massif now and then.
		var foot := absf(y - CITY_Y) < 1.5 and absf(height_at(point.x + 4.0, point.y) - y) + absf(height_at(point.x, point.y + 4.0) - y) > 6.0
		if not (foot and chance < 0.5) and not (y > CITY_Y + 30.0 and chance < 0.03):
			continue
		if city and city.near_building(point, 3.0):
			continue
		var s := rng.randf_range(0.6, 2.2)
		var size_scale := Vector3(s * rng.randf_range(0.8, 1.3), s * rng.randf_range(0.5, 1.0), s * rng.randf_range(0.8, 1.3))
		placed[rng.randi_range(0, ROCK_VARIANTS - 1)].append(
			Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(size_scale), Vector3(point.x, y + size_scale.y * 0.1, point.y)))
		if s > 1.2:
			var collision := CollisionShape3D.new()
			var shape := SphereShape3D.new()
			shape.radius = minf(size_scale.x, size_scale.z) * 0.8
			collision.shape = shape
			collision.position = Vector3(point.x, y, point.y)
			rocks.add_child(collision)
	add_child(rocks)
	draw_rocks(rocks, placed, SEED, false, "red_rock")


## A capital's gate: black iron and logs under hides.
func pass_gate_look() -> Dictionary:
	return { "stone": DARK_ROCK, "door": IronmawCity.LOG, "roof": IronmawCity.HIDE, "metal": IronmawCity.IRON }
