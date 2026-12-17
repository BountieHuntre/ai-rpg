class_name IronmawCity
extends Node3D
## Ironmaw Hold's city (docs/concepts/zones/ironmaw.md), built by the zone
## (Ironmaw) into the canyon its ground cuts: the Iron Gate across the
## canyon's mouth; the Anvil Court with the Undying Flame, the Smoking Tusk
## and the shops round its walls; the Narrows' stalls; the Dark Rift with
## the Bone Den, the enchanters and the sealed Ember Chasm; the Warlord's
## Hall carved into the east wall between two giant warriors; the Forge
## Hollow's smithy, forge and halls; the Spirit Pools' stilt huts and the
## Falconers' perches; the Ancestors' Ledge's cairns and shrine; and the
## Skyport's tower on its ledge over the gulch.
## Everything is laid out in world yards at the floors' heights. Buildings
## are fitted against the hollows' walls by the ground itself (`_fit`), so
## they follow the canyon wherever its rims wander. Where named NPCs stand
## is kept in `spots` (the zone moves them there).

const LOG := Color(0.4, 0.27, 0.17)
const BLACK_WOOD := Color(0.24, 0.17, 0.12)
const HIDE := Color(0.62, 0.48, 0.32)
const DARK_HIDE := Color(0.42, 0.3, 0.2)
const BONE := Color(0.88, 0.84, 0.72)
const IRON := Color(0.22, 0.21, 0.21)
const RUST := Color(0.48, 0.27, 0.16)
const BANNER := Color(0.55, 0.1, 0.08)
const CARVED := Color(0.66, 0.4, 0.28)
const DARK_ROCK := Color(0.42, 0.25, 0.19)
const BAMBOO := Color(0.6, 0.55, 0.3)
const THATCH := Color(0.72, 0.62, 0.36)
const EMBERS := Color(1.0, 0.42, 0.1)
const FLAME := Color(1.0, 0.86, 0.5)
const WARM := Color(1.0, 0.7, 0.4)

const LOOK := { "wall": LOG, "roof": HIDE, "trim": DARK_HIDE, "stone": DARK_ROCK, "shutter": DARK_HIDE, "cloth": BANNER }
const DARK_LOOK := { "wall": BLACK_WOOD, "roof": DARK_HIDE, "trim": IRON, "stone": DARK_ROCK, "shutter": IRON,
	"cloth": Color(0.22, 0.28, 0.2) }
const HUT_LOOK := { "wall": LOG, "roof": HIDE, "trim": BONE, "cloth": DARK_HIDE }

## The Undying Flame: how high its column of fire climbs, how wide it is,
## and its light's reach and strength.
static var FLAME_HEIGHT := 12.0
static var FLAME_RADIUS := 1.6
static var FLAME_LIGHT_RANGE := 38.0
static var FLAME_LIGHT := 3.0
## How far from the camera the flame's particles run; past it only the fire
## at its foot and its light.
static var FLAME_RANGE := 160.0
## How often the city looks where the camera is, in seconds.
static var EFFECT_CHECK := 0.5
## Braziers along the ways, about this many yards apart.
static var BRAZIER_SPACING := 28.0
## The carved warriors' height.
static var WARRIOR_HEIGHT := 22.0

## The zone building the city.
var zone: Ironmaw
var kit: BuildingKit
## Named spots for NPCs: name -> [point in the world, facing].
var spots := {}
## Where the Forge Hollow's forge stands, and which way it faces.
var forge_at := Vector3.ZERO
var forge_facing := 0.0
## What's built, as circles [middle, radius], so nothing else is put there.
var _taken: Array = []
var _particles: Array[CPUParticles3D] = []
var _check := 0.0
var _floor := 0.0


func build(at_zone: Ironmaw, y: float) -> void:
	zone = at_zone
	_floor = y
	name = "City"
	Props.use_texture(LOG, "bark", 2.0)
	Props.use_texture(BLACK_WOOD, "planks", 2.0)
	Props.use_texture(HIDE, "hide", 2.5)
	Props.use_texture(DARK_HIDE, "hide", 2.5)
	Props.use_texture(DARK_ROCK, "red_rock", 3.0)
	Props.use_texture(CARVED, "red_rock", 4.0)
	Props.use_texture(THATCH, "thatch", 2.0)
	Props.use_texture(BAMBOO, "planks", 1.5)
	Props.use_texture(Buildings.FLOOR, "planks", 2.0)
	kit = BuildingKit.new(self, "Buildings")
	_iron_gate()
	_warlords_hall()
	_skyport()
	_anvil_court()
	_forge_hollow()
	_spirit_pools()
	_ancestors_ledge()
	_dark_rift()
	_narrows()
	_braziers()
	kit.finish()
	_undying_flame(Vector3(Ironmaw.HOLLOWS[0][0].x, y, Ironmaw.HOLLOWS[0][0].y))
	_check = 0.0


func _process(delta: float) -> void:
	_check -= delta
	if _check > 0.0:
		return
	_check = EFFECT_CHECK
	var camera := get_viewport().get_camera_3d()
	var allowed := Vfx.quality != "Off"
	for particles in _particles:
		var near := camera != null and camera.global_position.distance_to(particles.global_position) < FLAME_RANGE
		if particles.emitting != (allowed and near):
			particles.emitting = allowed and near


## Whether a point is within `margin` of anything the city has built.
func near_building(point: Vector2, margin: float) -> bool:
	for taken: Array in _taken:
		if point.distance_to(taken[0]) < (taken[1] as float) + margin:
			return true
	return false


# --- Fitting ---------------------------------------------------------------------


## Whether the ground at a point is the floor at `y` (within a hand).
func _level(point: Vector2, y: float) -> bool:
	return absf(zone.height_at(point.x, point.y) - y) < 0.35


## A building `size` (x across its front, y deep) whose front faces `facing`,
## moved in along `facing` from `from` until it stands wholly on the floor at
## `y` with a yard to spare and room before its door, clear of what's built.
## Its middle, or Vector2.INF if it never fits within `reach`.
func _fit(from: Vector2, facing: Vector2, size: Vector2, y: float, reach := 60.0) -> Vector2:
	var f := facing.normalized()
	var side := Vector2(-f.y, f.x)
	var radius := size.length() / 2.0
	var step := 0.0
	while step <= reach:
		var p := from + f * step
		step += 1.0
		if near_building(p, radius):
			continue
		var fits := _level(p, y) and _level(p + f * (size.y / 2.0 + 3.0), y)
		for corner: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
			if fits:
				fits = _level(p + side * corner.x * (size.x / 2.0 + 0.8) + f * corner.y * (size.y / 2.0 + 0.8), y)
		if fits:
			return p
	return Vector2.INF


## A point on a hollow's rim, `angle` round it (radians, from +x toward +z),
## `out` yards outside it.
static func _rim(hollow: Array, angle: float, out := 8.0) -> Vector2:
	return (hollow[0] as Vector2) + Vector2(cos(angle), sin(angle)) * (Ironmaw.hollow_radius(hollow, angle) + out)


## The way from a rim point to its hollow's middle.
static func _inward(hollow: Array, angle: float) -> Vector2:
	return -Vector2(cos(angle), sin(angle))


## A walk-in house against a hollow's wall, `angle` round it, its door to
## the middle. Returns its room, or {} when it doesn't fit.
func _house_at(hollow: Array, angle: float, size: Vector2, height: float, look: Dictionary, y := -INF) -> Dictionary:
	var floor_y := _floor if y == -INF else y
	var f := _inward(hollow, angle)
	var p := _fit(_rim(hollow, angle), f, size, floor_y, Ironmaw.hollow_reach(hollow) + 4.0)
	if p == Vector2.INF:
		push_warning("Ironmaw Hold: no room for a %s house at %.0f degrees" % [size, rad_to_deg(angle)])
		return {}
	_taken.append([p, size.length() / 2.0 + 0.5])
	return Buildings.house(kit, Vector3(p.x, floor_y, p.y), Vector3(size.x, height, size.y), atan2(f.x, f.y), look, Vector2(0, 1), 0.0, 1, true, true)


## A round hut against a hollow's wall, `angle` round it, its door to the
## middle. Returns its room ({ center, radius, door }), or {}.
func _hut_at(hollow: Array, angle: float, radius: float, height: float) -> Dictionary:
	var f := _inward(hollow, angle)
	var p := _fit(_rim(hollow, angle), f, Vector2.ONE * radius * 2.0, _floor, Ironmaw.hollow_reach(hollow) + 4.0)
	if p == Vector2.INF:
		push_warning("Ironmaw Hold: no room for a hut at %.0f degrees" % rad_to_deg(angle))
		return {}
	_taken.append([p, radius + 1.0])
	return Buildings.round_hut(kit, Vector3(p.x, _floor, p.y), radius, height, HUT_LOOK, f)


## A spot in a room `back` yards from its back wall and `across` yards to
## the side, facing the door: [point, facing] (as AldgateCity's).
func _in_room(room: Dictionary, back := 1.5, across := 0.0) -> Array:
	var frame: Transform3D = room.frame
	var door: Vector3 = room.door[0]
	var out: Vector3 = room.door[1]
	var deep: float = (room.z if absf(out.z) > 0.5 else room.x) * 2.0
	var side := Vector3(absf(out.z), 0, absf(out.x))
	var local := door - out * (deep + Buildings.WALL_THICK - back) + side * across
	local.y = 0.1
	return [frame * local, frame.basis * out]


## The spot at the back of a round hut, facing its door.
static func _in_hut(hut: Dictionary, back := 1.8) -> Array:
	var door: Vector2 = (hut.door as Vector2).normalized()
	var out := Vector3(door.x, 0, door.y)
	return [(hut.center as Vector3) - out * ((hut.radius as float) - back) + Vector3.UP * 0.05, out]


## A shop's counter across its back, the keeper behind it, shelves and
## crates (as AldgateCity's). Returns the keeper's spot.
func _shop(room: Dictionary, wares: Color) -> Array:
	var out: Vector3 = room.door[1]
	var keeper := _in_room(room, 0.9)
	var counter := _in_room(room, 2.0)
	kit.loose(room.owner)
	Buildings.counter(kit, counter[0], room.yaw + atan2(out.x, out.z), 3.2, Buildings.FLOOR, DARK_HIDE)
	for across: float in [-2.2, 2.2]:
		var shelf := _in_room(room, 0.3, across)
		Buildings.shelf(kit, shelf[0], room.yaw + atan2(out.x, out.z) + PI, Buildings.FLOOR)
	var crate := _in_room(room, 4.5, 2.4)
	Buildings.crate(kit, crate[0], 0.8, LOG, wares, 0.3)
	kit.end()
	return keeper


## A spot out on a floor: at `point`, facing toward `look_at`.
func _standing(point: Vector2, look_at: Vector2, y := -INF) -> Array:
	var floor_y := _floor if y == -INF else y
	var f := (look_at - point).normalized()
	return [Vector3(point.x, floor_y + 0.05, point.y), Vector3(f.x, 0, f.y)]


## Iron spikes along a line at height `y`, every `spacing` yards.
func _spikes(a: Vector3, b: Vector3, spacing := 1.6, length := 1.2) -> void:
	var count := maxi(int(a.distance_to(b) / spacing), 1)
	for i in count + 1:
		var at := a.lerp(b, float(i) / count)
		kit.cylinder(at, 0.14, length, IRON, 4, 0.0)


## A banner of the clan hanging flat against a face: dark red with a black
## iron jaw on it. `out` is the face's outward direction.
func _banner(top: Vector3, out: Vector3, width: float, length: float) -> void:
	var turn := Basis(Vector3.UP, atan2(out.x, out.z))
	kit.box(top + out * 0.12 + Vector3.DOWN * length / 2.0, Vector3(width, length, 0.08), BANNER, turn)
	kit.box(top + out * 0.12 + Vector3.UP * 0.1, Vector3(width + 0.6, 0.18, 0.18), LOG, turn)
	var jaw := top + out * 0.18 + Vector3.DOWN * length * 0.4
	kit.box(jaw, Vector3(width * 0.6, width * 0.22, 0.06), IRON, turn)
	for i in 4:
		var x := (i - 1.5) * width * 0.14
		kit.box(jaw + turn * Vector3(x, -width * 0.16, 0), Vector3(width * 0.08, width * 0.14, 0.06), IRON, turn)


# --- The Iron Gate ---------------------------------------------------------------

## Two iron-clad towers on the canyon's mouth with a wall of logs and spiked
## iron plates between them and the cliffs, the great doors standing open
## inward, a lintel with the clan's jaw over the gateway.
func _iron_gate() -> void:
	var x := 2436.0
	var mid := -2160.0
	var y := _floor
	kit.begin("iron_gate", "iron_gate")
	for side: float in [-1.0, 1.0]:
		var tower := Vector3(x, y, mid + side * 14.0)
		kit.block(tower + Vector3.DOWN * 1.0, Vector3(10, 4.0, 10), DARK_ROCK, 0.0, true)
		kit.block(tower + Vector3.UP * 3.0, Vector3(8.6, 12.0, 8.6), LOG, 0.0, true)
		for band: float in [4.0, 9.0, 14.2]:
			kit.block(tower + Vector3.UP * band, Vector3(9.0, 0.7, 9.0), IRON)
		kit.block(tower + Vector3.UP * 15.0, Vector3(10.0, 0.6, 10.0), BLACK_WOOD, 0.0, true)
		kit.cylinder(tower + Vector3.UP * 15.6, 5.8, 4.5, HIDE, 4, 0.0)
		kit.beam(tower + Vector3.UP * 19.6, tower + Vector3.UP * 22.0, 0.25, IRON)
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			kit.cylinder(tower + Vector3(corner.x * 4.6, 15.6, corner.y * 4.6), 0.18, 2.0, IRON, 4, 0.0)
		_banner(tower + Vector3(-4.35, 13.5, 0), Vector3.LEFT, 2.6, 7.0)
		# The wall from the tower into the cliff.
		var from := mid + side * 18.6
		var to := mid + side * 34.0
		var middle := Vector3(x, y, (from + to) / 2.0)
		kit.block(middle + Vector3.DOWN * 1.0, Vector3(3.0, 11.0, absf(to - from)), LOG, 0.0, true)
		for i in int(absf(to - from) / 0.9):
			var z := from + side * (0.45 + i * 0.9)
			kit.cylinder(Vector3(x, y + 9.8, z), 0.45, 1.6, LOG, 6, 0.0)
		for i in 4:
			var z := from + side * (2.0 + i * 3.6)
			kit.block(Vector3(x - 1.55, y + 2.0, z), Vector3(0.12, 4.5, 3.0), RUST)
		# The doors, standing open inward from their hinges on the towers.
		var hinge := Vector2(x, mid + side * 9.5)
		var open_dir := Vector2(sin(deg_to_rad(72.0)), -side * cos(deg_to_rad(72.0)))
		var leaf := hinge + open_dir * 4.6
		var turn := Basis(Vector3.UP, atan2(open_dir.x, open_dir.y))
		kit.box(Vector3(leaf.x, y + 4.6, leaf.y), Vector3(0.7, 9.2, 9.2), BLACK_WOOD, turn, true)
		for band: float in [1.5, 4.6, 7.7]:
			kit.box(Vector3(leaf.x, y + band, leaf.y), Vector3(0.85, 0.5, 9.3), IRON, turn)
	# The lintel and the jaw over the gateway.
	kit.block(Vector3(x, y + 12.0, mid), Vector3(3.4, 2.2, 20.0), BLACK_WOOD, 0.0, true)
	kit.block(Vector3(x - 1.8, y + 12.5, mid), Vector3(0.3, 2.8, 7.0), IRON)
	for i in 7:
		kit.box(Vector3(x - 1.95, y + 11.9, mid - 3.0 + i), Vector3(0.2, 0.9, 0.5), BONE, Basis(Vector3.RIGHT, PI))
	_spikes(Vector3(x, y + 14.2, mid - 9.0), Vector3(x, y + 14.2, mid + 9.0))
	kit.end()
	_taken.append([Vector2(x, mid), 30.0])
	spots["CaptainDroganAshjaw"] = _standing(Vector2(x + 9, mid - 6), Vector2(x - 20, mid))
	spots["GuardRukh"] = _standing(Vector2(x - 6, mid - 7.5), Vector2(x - 30, mid))
	spots["GuardZagra"] = _standing(Vector2(x - 6, mid + 7.5), Vector2(x - 30, mid))


# --- The Anvil Court -------------------------------------------------------------

## The court's buildings round its walls (clear of the ways' mouths), the
## inn, the shops and huts; the Undying Flame's ring of anvils in its middle.
func _anvil_court() -> void:
	var court: Array = Ironmaw.HOLLOWS[0]
	var middle: Vector2 = court[0]
	# The ring of anvils round the flame's pit.
	kit.begin("anvil_ring", "anvil_ring")
	var c := Vector3(middle.x, _floor, middle.y)
	kit.cylinder(c + Vector3.DOWN * 0.3, 4.4, 0.9, DARK_ROCK, 16, -1.0, true)
	kit.cylinder(c + Vector3.UP * 0.55, 3.4, 0.08, EMBERS, 16)
	for i in 8:
		var a := TAU * i / 8.0
		var at := c + Vector3(cos(a), 0, sin(a)) * 6.2
		kit.block(at, Vector3(0.9, 0.8, 0.9), DARK_ROCK, -a, true)
		kit.block(at + Vector3.UP * 0.8, Vector3(1.6, 0.45, 0.7), IRON, -a)
		kit.box(at + Vector3.UP * 1.12 + Vector3(cos(a), 0, sin(a)) * 0.9, Vector3(0.6, 0.18, 0.35), IRON, Basis(Vector3.UP, -a))
	kit.end()
	_taken.append([middle, 8.5])
	# The Smoking Tusk to the north-west, its keeper behind the bar.
	var inn := _house_at(court, deg_to_rad(-128.0), Vector2(20, 12), 5.0, LOOK)
	if not inn.is_empty():
		var inn_spots := Buildings.furnish(kit, inn, "inn", LOOK)
		spots["MotherGrukka"] = [inn_spots.keeper, (inn.frame as Transform3D).basis * (inn.door[1] as Vector3)]
	# The shops.
	var shops := [
		["DurzaAshpot", -84.0, Color(0.55, 0.4, 0.2)],
		["ThokkIronhide", -24.0, Color(0.5, 0.5, 0.55)],
		["SabraHidewright", 118.0, Color(0.55, 0.3, 0.2)],
		["MurlaSaltpack", 150.0, Color(0.6, 0.55, 0.35)],
	]
	for shop: Array in shops:
		var room := _house_at(court, deg_to_rad(shop[1]), Vector2(10, 9), 4.5, LOOK)
		if not room.is_empty():
			spots[shop[0]] = _shop(room, shop[2])
	# Round huts where there's room.
	for angle: float in [20.0, 66.0, -152.0]:
		_hut_at(court, deg_to_rad(angle), 4.0, 3.2)
	# War banners on poles round the flame, and racks of spears.
	kit.begin("court_banners", "court_banners")
	for angle: float in [22.0, 67.0, 137.0, -112.0, -157.0, -25.0]:
		var a := deg_to_rad(angle)
		var at := middle + Vector2(cos(a), sin(a)) * 15.0
		var base := Vector3(at.x, _floor, at.y)
		var out := Vector3(cos(a), 0, sin(a))
		kit.cylinder(base, 0.16, 7.5, BLACK_WOOD, 6, -1.0, true)
		kit.box(base + Vector3.UP * 7.2, Vector3(0.12, 0.12, 2.6), IRON, Basis(Vector3.UP, a))
		_banner(base + Vector3.UP * 7.0 + out.cross(Vector3.UP) * 0.0, out, 1.8, 4.2)
		kit.cylinder(base + Vector3.UP * 7.5, 0.1, 0.8, IRON, 4, 0.0)
	kit.end()
	_taken.append([middle, 16.5])
	spots["GuardBrakka"] = _standing(middle + Vector2(-12, 10), middle)
	spots["GuardOgrin"] = _standing(middle + Vector2(12, -10), middle)


## The Undying Flame: a column of fire out of the anvils' pit, a white-hot
## heart, embers spiralling up out of it and a warm light across the court.
func _undying_flame(at: Vector3) -> void:
	var root := Node3D.new()
	root.name = "UndyingFlame"
	root.position = at
	add_child(root)
	Fire.make(root, Vector3.UP * 0.6, 2.2, FLAME_LIGHT_RANGE, FLAME_LIGHT, WARM)
	var column := Vfx._particles("flame", Color(1.0, 0.6, 0.2), 1.6, 1.6, false)
	column.amount = 90
	column.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	column.emission_sphere_radius = FLAME_RADIUS
	column.direction = Vector3.UP
	column.spread = 5.0
	column.initial_velocity_min = FLAME_HEIGHT / 1.6 * 0.6
	column.initial_velocity_max = FLAME_HEIGHT / 1.6
	column.gravity = Vector3.ZERO
	column.damping_min = 1.0
	column.damping_max = 2.0
	column.color_ramp = Vfx._flame_ramp()
	column.position = Vector3.UP * 0.8
	root.add_child(column)
	_particles.append(column)
	var heart := Vfx._particles("flash", Color(1.0, 0.95, 0.75), 2.2, 0.5, false)
	heart.amount = 10
	heart.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	heart.emission_sphere_radius = 0.6
	heart.gravity = Vector3(0, 2.0, 0)
	heart.position = Vector3.UP * 1.4
	root.add_child(heart)
	_particles.append(heart)
	var embers := Vfx._particles("mote", EMBERS.lightened(0.2), 0.18, 4.5, false)
	embers.amount = 60
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	embers.emission_sphere_radius = FLAME_RADIUS * 1.4
	embers.direction = Vector3.UP
	embers.spread = 25.0
	embers.initial_velocity_min = 2.5
	embers.initial_velocity_max = 5.0
	embers.gravity = Vector3.ZERO
	embers.tangential_accel_min = 1.0
	embers.tangential_accel_max = 2.5
	embers.position = Vector3.UP * 2.0
	root.add_child(embers)
	_particles.append(embers)
	for each in _particles:
		each.emitting = false


# --- The Warlord's Hall ------------------------------------------------------------

## The hall carved into the east wall: a facade of red rock across its cut,
## a great doorway with the clan's jaw over it, two carved warriors either
## side leaning on their axes, and inside a pillared hall of rock with
## braziers, banners and the Warlord's seat of black iron on its dais.
func _warlords_hall() -> void:
	var cut: Rect2 = Ironmaw.HALL_FLOOR
	var y := _floor
	var front := cut.position.x + 5.0
	var mid := cut.get_center().y
	var length := 28.0
	var span := 22.0
	var height := 11.0
	var back := front + length
	var room_mid := Vector3(front + length / 2.0, y, mid)
	kit.begin("warlords_hall", "warlords_hall")
	# The room's walls, roof and floor, solid rock round it to the cut's edges.
	var frame := Transform3D(Basis(Vector3.UP, -PI / 2.0), room_mid)
	kit.frame = frame
	_room_walls(span, length, height, 1.6, CARVED, Vector3.FORWARD, 2.4, 7.0)
	kit.block(Vector3(0, -0.1, 0), Vector3(span, 0.2, length), DARK_ROCK, 0.0, true)
	kit.block(Vector3(0, height, 0), Vector3(span + 3.2, 2.0, length + 1.0), DARK_ROCK, 0.0, true)
	kit.frame = Transform3D.IDENTITY
	# Rock filling the cut round the room and over it, up the cliff.
	kit.block(Vector3(back + (cut.end.x - back) / 2.0 + 0.5, y - 1.0, mid), Vector3(cut.end.x - back + 3.0, height + 24.0, cut.size.y + 6.0), DARK_ROCK, 0.0, true)
	for side: float in [-1.0, 1.0]:
		var edge := mid + side * (span / 2.0 + 0.8)
		var far := cut.get_center().y + side * (cut.size.y / 2.0 + 3.0)
		kit.block(Vector3(room_mid.x, y - 1.0, (edge + far) / 2.0), Vector3(length + 2.0, height + 20.0, absf(far - edge)), DARK_ROCK, 0.0, true)
	kit.block(Vector3(room_mid.x + 2.0, y + height + 2.0, mid), Vector3(length + 4.0, 16.0, span + 4.0), DARK_ROCK, 0.0, true)
	# The facade: a carved front, its doorway framed by pillars and a lintel,
	# the jaw over it.
	var face := front - 0.6
	for side: float in [-1.0, 1.0]:
		var z := mid + side * 12.0
		kit.block(Vector3(face, y, z), Vector3(1.4, height + 12.0, 19.6), CARVED, 0.0, true)
		kit.block(Vector3(face - 1.0, y, mid + side * 3.4), Vector3(1.6, 9.0, 1.6), DARK_ROCK, 0.0, true)
	kit.block(Vector3(face, y + 7.0, mid), Vector3(1.4, height + 5.0, 4.6), CARVED, 0.0, true)
	kit.block(Vector3(face - 1.1, y + 8.6, mid), Vector3(1.2, 1.4, 9.0), DARK_ROCK)
	kit.block(Vector3(face - 0.9, y + 10.6, mid), Vector3(0.4, 2.4, 6.0), IRON)
	for i in 9:
		kit.box(Vector3(face - 1.15, y + 10.0, mid - 2.4 + i * 0.6), Vector3(0.2, 0.8, 0.35), BONE, Basis(Vector3.RIGHT, PI))
	for i in 7:
		kit.box(Vector3(face - 1.0, y + 12.0, mid - 1.8 + i * 0.6), Vector3(0.2, 0.6, 0.35), BONE)
	# Steps up to the door.
	kit.block(Vector3(face - 3.0, y, mid), Vector3(3.0, 0.3, 9.0), DARK_ROCK, 0.0, true)
	# Inside: two rows of pillars, the dais and seat, braziers and banners.
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var at := Vector3(front + 5.0 + i * 5.5, y, mid + side * 6.0)
			kit.cylinder(at, 0.9, height, CARVED, 8, -1.0, true)
			kit.cylinder(at + Vector3.UP * (height - 0.8), 1.25, 0.8, DARK_ROCK, 8)
		_banner(Vector3(front + 14.0, y + height - 1.0, mid + side * (span / 2.0 - 0.1)), Vector3(0, 0, -side), 2.4, 6.0)
	kit.block(Vector3(back - 4.0, y, mid), Vector3(6.0, 1.0, 10.0), DARK_ROCK, 0.0, true)
	kit.block(Vector3(back - 5.5, y + 1.0, mid), Vector3(3.0, 0.5, 8.0), DARK_ROCK, 0.0, true)
	kit.block(Vector3(back - 3.0, y + 1.0, mid), Vector3(1.6, 1.1, 2.4), IRON, 0.0, true)
	kit.block(Vector3(back - 2.4, y + 2.1, mid), Vector3(0.4, 3.2, 2.6), IRON)
	for side: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(back - 2.4, y + 5.3, mid + side * 1.4), 0.12, 1.4, IRON, 4, 0.0)
	Buildings.rug(kit, Vector3(front + length / 2.0 - 2.0, y + 0.03, mid), PI / 2.0, length - 10.0, 4.0, BANNER)
	for at: Vector3 in [Vector3(front + 3.0, y, mid - 4.0), Vector3(front + 3.0, y, mid + 4.0),
			Vector3(back - 7.0, y, mid - 4.5), Vector3(back - 7.0, y, mid + 4.5)]:
		kit.cylinder(at, 0.5, 1.2, IRON, 6, 0.7, true)
		kit.fire(at + Vector3.UP * 1.25, 0.5, WARM, 12.0, 1.4)
	kit.dust(Vector3(room_mid.x, y + height / 2.0, mid), Vector3(length - 3.2, height, span - 3.2), false, y + height)
	kit.room(room_mid, Vector3.LEFT, Vector2(span / 2.0, length / 2.0), 0.0)
	kit.end()
	# The carved warriors, standing in the rock either side of the facade.
	for side: float in [-1.0, 1.0]:
		_warrior(Vector3(face - 5.0, y, mid + side * 15.5), -PI / 2.0, WARRIOR_HEIGHT, side)
	_taken.append([Vector2(front + length / 2.0, mid), 26.0])
	spots["WarlordGrothIronmaw"] = [Vector3(back - 3.6, y + 1.55, mid), Vector3.LEFT]
	spots["SeerKazala"] = [Vector3(back - 7.5, y + 0.05, mid - 3.0), Vector3.LEFT]
	spots["HeraldUrgash"] = [Vector3(back - 7.5, y + 0.05, mid + 3.0), Vector3.LEFT]
	spots["GuardMaghra"] = [Vector3(front + 2.0, y + 0.05, mid - 3.2), Vector3.LEFT]
	spots["GuardTorvash"] = [Vector3(front + 2.0, y + 0.05, mid + 3.2), Vector3.LEFT]
	spots["EnvoyHollinMarsh"] = [Vector3(front + 12.0, y + 0.05, mid - 3.5), Vector3.BACK]
	spots["EnvoyTamaSkymane"] = [Vector3(front + 12.0, y + 0.05, mid + 3.5), Vector3.FORWARD]


## Walls round a big room, solid but for one doorway in the middle of the
## wall facing `door_out` (as AldgateCity's).
func _room_walls(length: float, span: float, height: float, thick: float, color: Color, door_out: Vector3, door_half: float, door_height: float) -> void:
	var walls := [
		[Vector3(0, 0, span / 2.0 - thick / 2.0), Vector3.RIGHT, length, Vector3.BACK],
		[Vector3(0, 0, -(span / 2.0 - thick / 2.0)), Vector3.RIGHT, length, Vector3.FORWARD],
		[Vector3(length / 2.0 - thick / 2.0, 0, 0), Vector3.BACK, span - thick * 2.0, Vector3.RIGHT],
		[Vector3(-(length / 2.0 - thick / 2.0), 0, 0), Vector3.BACK, span - thick * 2.0, Vector3.LEFT],
	]
	for each: Array in walls:
		var openings := []
		if door_out.dot(each[3]) > 0.9:
			openings.append([0.0, door_half, -1.0, door_height])
		Buildings._wall_around(kit, each[0], each[1], each[2], each[3], thick, height, color, openings)


## A warrior carved out of the cliff, `height` tall, facing `yaw`: a broad
## orc in plate, both hands on the haft of a great axe standing head-down
## before him, his tusked head bowed; `side` mirrors the axe's hand.
func _warrior(at: Vector3, yaw: float, height: float, side: float) -> void:
	kit.begin("carved_warrior")
	var s := height / 2.2
	kit.frame = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), at)
	var stone := CARVED
	kit.block(Vector3(0, -0.2, 0.05), Vector3(1.1, 0.24, 0.9), CARVED, 0.0, true)
	for leg: float in [-1.0, 1.0]:
		kit.block(Vector3(leg * 0.22, 0.05, 0), Vector3(0.3, 0.8, 0.34), stone, 0.0, true)
		kit.block(Vector3(leg * 0.22, 0.05, 0.06), Vector3(0.36, 0.14, 0.5), stone)
	kit.block(Vector3(0, 0.75, 0), Vector3(0.78, 0.35, 0.44), stone, 0.0, true)
	kit.block(Vector3(0, 1.08, -0.02), Vector3(0.92, 0.62, 0.52), stone, 0.0, true)
	kit.block(Vector3(0, 1.42, -0.06), Vector3(1.24, 0.2, 0.58), DARK_ROCK)
	for shoulder: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(shoulder * 0.58, 1.48, -0.02), 0.24, 0.22, DARK_ROCK, 8, 0.12)
		kit.beam(Vector3(shoulder * 0.55, 1.5, 0), Vector3(shoulder * 0.34, 1.12, 0.36), 0.2, stone)
		kit.beam(Vector3(shoulder * 0.34, 1.12, 0.36), Vector3(shoulder * 0.08, 1.1, 0.5), 0.17, stone)
	kit.block(Vector3(0, 1.5, 0.02), Vector3(0.22, 0.12, 0.22), stone)
	kit.block(Vector3(0, 1.58, 0.06), Vector3(0.4, 0.4, 0.42), stone)
	kit.block(Vector3(0, 1.62, 0.25), Vector3(0.32, 0.16, 0.08), stone)
	for tusk: float in [-1.0, 1.0]:
		kit.beam(Vector3(tusk * 0.11, 1.64, 0.28), Vector3(tusk * 0.13, 1.8, 0.34), 0.05, BONE)
	kit.block(Vector3(0, 1.95, 0.0), Vector3(0.44, 0.1, 0.46), DARK_ROCK)
	# The axe, head down before him, its haft up to his hands.
	var haft := Vector3(side * 0.05, 0.25, 0.62)
	kit.beam(haft, haft + Vector3(0, 1.0, -0.06), 0.07, DARK_ROCK)
	kit.box(haft + Vector3(0, 0.05, 0), Vector3(0.7, 0.5, 0.06), IRON)
	kit.box(haft + Vector3(0, 0.05, 0.0), Vector3(0.08, 0.62, 0.1), IRON)
	kit.frame = Transform3D.IDENTITY
	kit.end()


# --- The Forge Hollow ------------------------------------------------------------

func _forge_hollow() -> void:
	var hollow: Array = Ironmaw.HOLLOWS[1]
	var middle: Vector2 = hollow[0]
	# The smithy: a hide roof on posts, the forge and an anvil before it.
	var smithy_angle := deg_to_rad(-62.0)
	var f := _inward(hollow, smithy_angle)
	var p := _fit(_rim(hollow, smithy_angle), f, Vector2(9, 8), _floor, Ironmaw.hollow_reach(hollow) + 4.0)
	if p != Vector2.INF:
		_taken.append([p, 7.0])
		Buildings.shed(kit, Vector3(p.x, _floor, p.y), Vector3(9, 4.0, 8), atan2(f.x, f.y), LOG, DARK_HIDE)
		var front := p + f * 7.5
		forge_at = Vector3(front.x, _floor, front.y)
		forge_facing = atan2(-f.x, -f.y)
		_taken.append([front, 3.0])
		spots["BrakkaSteelbrow"] = _standing(p + f * 2.0, middle)
	# The Blade Yard: a great hut where the Spellswords train.
	var yard := _hut_at(hollow, deg_to_rad(28.0), 6.5, 3.8)
	if not yard.is_empty():
		spots["BlademistressYazra"] = _in_hut(yard)
	# The weapon master's longhouse, racks of weapons down its walls.
	var masters := _house_at(hollow, deg_to_rad(92.0), Vector2(14, 9), 4.5, LOOK)
	if not masters.is_empty():
		_weapon_racks(masters)
		spots["GorvakSteelhand"] = _in_room(masters, 1.6)
	# The crafters' longhouse: the Mining, Herbalism and Skinning trainers.
	var crafters := _house_at(hollow, deg_to_rad(148.0), Vector2(18, 10), 4.5, LOOK)
	if not crafters.is_empty():
		Buildings.furnish(kit, crafters, "hall", LOOK)
		spots["ThurgStonebreaker"] = _in_room(crafters, 1.4, -5.0)
		spots["OldNakka"] = _in_room(crafters, 1.4, 0.0)
		spots["GaroshFlayer"] = _in_room(crafters, 1.4, 5.0)
	# Anvils and quench barrels by the forge.
	if forge_at != Vector3.ZERO:
		var side := Vector3(-f.y, 0, f.x)
		kit.begin("anvil", "forge_anvil")
		kit.block(forge_at + side * 3.0 + Vector3(f.x, 0, f.y) * 2.0, Vector3(0.6, 0.6, 0.45), LOG, 0.0, true)
		kit.block(forge_at + side * 3.0 + Vector3(f.x, 0, f.y) * 2.0 + Vector3.UP * 0.6, Vector3(1.1, 0.3, 0.55), IRON)
		Buildings.barrel(kit, forge_at - side * 3.0, 0.45, 0.9, LOG)
		kit.end()


## The weapon master's hall: racks of weapons along the walls.
func _weapon_racks(room: Dictionary) -> void:
	kit.loose(room.owner)
	var frame: Transform3D = room.frame
	var hx: float = room.x
	var hz: float = room.z
	for side: float in [-1.0, 1.0]:
		kit.frame = Transform3D(frame.basis, frame * Vector3(0, 0.1, side * (hz - 0.4)))
		kit.block(Vector3.ZERO, Vector3(hx * 1.2, 0.2, 0.5), LOG)
		kit.block(Vector3(0, 1.6, 0), Vector3(hx * 1.2, 0.15, 0.5), LOG)
		for i in 7:
			var x := -hx * 0.55 + i * hx * 1.1 / 6.0
			kit.box(Vector3(x, 1.0, 0), Vector3(0.12, 1.8, 0.05), Color(0.62, 0.62, 0.64))
			kit.box(Vector3(x, 1.6, 0), Vector3(0.5, 0.3, 0.06), IRON)
		kit.frame = Transform3D.IDENTITY
	kit.end()


# --- The Spirit Pools ----------------------------------------------------------------

func _spirit_pools() -> void:
	var hollow: Array = Ironmaw.HOLLOWS[2]
	var middle: Vector2 = hollow[0]
	# Stilt huts round the pools' west and south.
	for angle: float in [150.0, -170.0, 118.0, 196.0]:
		var a := deg_to_rad(angle)
		var f := _inward(hollow, a)
		var p := _fit(_rim(hollow, a), f, Vector2(5, 5), _floor, Ironmaw.hollow_reach(hollow) + 4.0)
		if p != Vector2.INF and not _in_pool(p, 4.0):
			_taken.append([p, 3.6])
			_stilt_hut(Vector3(p.x, _floor, p.y), atan2(f.x, f.y))
	# The Perches: poles and crossbars over the pools' east side.
	var perch_angle := deg_to_rad(12.0)
	var pf := _inward(hollow, perch_angle)
	var pp := _fit(_rim(hollow, perch_angle), pf, Vector2(10, 5), _floor, Ironmaw.hollow_reach(hollow) + 4.0)
	if pp != Vector2.INF:
		_taken.append([pp, 6.0])
		var side := Vector2(-pf.y, pf.x)
		kit.begin("perches", "perches")
		for i in 5:
			var at := pp + side * (i - 2) * 2.2 - pf * 1.2
			var base := Vector3(at.x, _floor, at.y)
			kit.cylinder(base, 0.14, 3.2 + (i % 2) * 0.8, LOG, 6, -1.0, true)
			kit.box(base + Vector3.UP * (3.1 + (i % 2) * 0.8), Vector3(1.4, 0.12, 0.12), LOG, Basis(Vector3.UP, atan2(side.x, side.y) + PI / 2.0))
		kit.block(Vector3(pp.x, _floor, pp.y) - Vector3(pf.x, 0, pf.y) * 2.4, Vector3(10.0, 0.25, 1.4), BAMBOO, atan2(-pf.y, pf.x), true)
		kit.end()
		spots["KeshaSwiftwing"] = _standing(pp + pf * 1.5, middle)
	spots["ElderTajo"] = _standing(middle + Vector2(-6, 18), middle)


func _in_pool(point: Vector2, margin: float) -> bool:
	for pool: Array in Ironmaw.POOLS:
		if point.distance_to(pool[0]) < (pool[1] as float) + margin:
			return true
	return false


## A troll hut: a thatched cone on a platform on four bamboo stilts.
func _stilt_hut(at: Vector3, yaw: float) -> void:
	kit.begin("stilt_hut")
	var turn := Basis(Vector3.UP, yaw)
	for corner: Vector2 in [Vector2(-1.8, -1.8), Vector2(1.8, -1.8), Vector2(-1.8, 1.8), Vector2(1.8, 1.8)]:
		kit.cylinder(at + turn * Vector3(corner.x, 0, corner.y), 0.16, 1.7, BAMBOO, 6, -1.0, true)
	kit.box(at + Vector3.UP * 1.75, Vector3(4.4, 0.3, 4.4), BAMBOO, turn, true)
	kit.cylinder(at + Vector3.UP * 1.9, 1.9, 1.8, BAMBOO, 10, -1.0, true)
	kit.cylinder(at + Vector3.UP * 3.6, 2.8, 2.6, THATCH, 10, 0.0)
	kit.box(at + Vector3.UP * 2.6 + turn * Vector3(0, 0, 1.92), Vector3(1.0, 1.4, 0.08), DARK_HIDE, turn)
	kit.end()


# --- The Ancestors' Ledge --------------------------------------------------------

## Cairns of stone with lamps burning on them, and the Lanternbearers'
## shrine: two standing stones and a lintel, a lantern hung from it.
func _ancestors_ledge() -> void:
	var y := _floor + Ironmaw.LEDGE_RISE
	var middle: Vector2 = Ironmaw.LEDGE
	var rng := RandomNumberGenerator.new()
	rng.seed = 6202
	kit.begin("cairns", "cairns")
	for i in 9:
		var a := TAU * i / 9.0 + 0.3
		var at := middle + Vector2(cos(a), sin(a)) * rng.randf_range(8.0, 14.0)
		if not _level(at, y):
			continue
		var base := Vector3(at.x, y, at.y)
		var r := rng.randf_range(0.6, 0.9)
		var h := 0.0
		for stone in 3:
			kit.cylinder(base + Vector3.UP * h, r, 0.45, DARK_ROCK, 6, r * 0.85, stone == 0)
			h += 0.42
			r *= 0.78
		kit.block(base + Vector3.UP * h, Vector3(0.2, 0.25, 0.2), FLAME)
		kit.fire(base + Vector3.UP * (h + 0.2), 0.18, WARM, 6.0, 0.6)
	kit.end()
	# The shrine at the ledge's back, facing the steps.
	var toward := (Ironmaw.LEDGE_STEPS[0] as Vector2 - middle).normalized()
	var at := middle - toward * 6.0
	var side := Vector3(-toward.y, 0, toward.x)
	var base := Vector3(at.x, y, at.y)
	kit.begin("shrine", "lantern_shrine")
	for s: float in [-1.0, 1.0]:
		kit.block(base + side * s * 1.8, Vector3(0.9, 4.2, 0.9), DARK_ROCK, atan2(-toward.y, toward.x), true)
	kit.box(base + Vector3.UP * 4.5, Vector3(5.0, 0.7, 1.1), DARK_ROCK, Basis(Vector3.UP, atan2(toward.x, toward.y) + PI / 2.0))
	kit.beam(base + Vector3.UP * 4.15, base + Vector3.UP * 3.3, 0.05, IRON)
	kit.box(base + Vector3.UP * 2.95, Vector3(0.45, 0.6, 0.45), FLAME)
	kit.lamp(base + Vector3.UP * 2.95, WARM, 9.0, 1.0)
	kit.end()
	_taken.append([at, 3.5])
	spots["HearthmotherWanaka"] = _standing(at + toward * 2.0, at + toward * 10.0, y)


# --- The Dark Rift ---------------------------------------------------------------------

## The Bone Den, the enchanters' tents, and the iron grate over the sealed
## mouth of the Ember Chasm at the Rift's end, lit red from below.
func _dark_rift() -> void:
	var rift: Array = Ironmaw.WAYS[1]
	var points: Array = rift[0]
	var den_hollow: Array = Ironmaw.HOLLOWS[4]
	var den := _house_at(den_hollow, deg_to_rad(-80.0), Vector2(12, 8), 4.2, DARK_LOOK)
	if not den.is_empty():
		_crypt_inside(den)
		spots["MorgrinThePale"] = _in_room(den, 1.6)
	# The enchanters: a stall under a dark hide, across from the den.
	var stall_at := (den_hollow[0] as Vector2) + Vector2(4, 8)
	var f := ((den_hollow[0] as Vector2) - stall_at).normalized()
	Buildings.stall(kit, Vector3(stall_at.x, _floor, stall_at.y), atan2(-f.y, f.x) + PI, LOG, DARK_HIDE, Color(0.35, 0.22, 0.5), 5.0)
	_taken.append([stall_at, 3.5])
	spots["ZulVani"] = _standing(stall_at - f * 1.4, den_hollow[0])
	spots["Rezka"] = _standing(stall_at - f * 1.4 + Vector2(-f.y, f.x) * 2.0, den_hollow[0])
	# The Ember Chasm's mouth: a stone frame and an iron grate, embers and red
	# light behind it.
	var end: Vector2 = points[points.size() - 1]
	var back: Vector2 = points[points.size() - 2]
	var along := (end - back).normalized()
	var at := end - along * 4.0
	var base := Vector3(at.x, _floor, at.y)
	var turn := Basis(Vector3.UP, atan2(along.x, along.y))
	kit.begin("chasm_gate", "chasm_gate")
	for s: float in [-1.0, 1.0]:
		kit.box(base + turn * Vector3(s * 3.6, 3.5, 0), Vector3(1.4, 7.0, 1.6), DARK_ROCK, turn, true)
	kit.box(base + turn * Vector3(0, 7.4, 0), Vector3(8.6, 1.4, 1.8), DARK_ROCK, turn, true)
	for i in 7:
		kit.box(base + turn * Vector3(-2.7 + i * 0.9, 3.4, 0), Vector3(0.16, 6.8, 0.16), IRON, turn, true)
	for h: float in [1.6, 4.0, 6.2]:
		kit.box(base + turn * Vector3(0, h, 0), Vector3(6.0, 0.18, 0.2), IRON, turn)
	kit.box(base + turn * Vector3(0, 0.05, 2.5), Vector3(5.6, 0.1, 3.0), EMBERS, turn)
	kit.light(base + turn * Vector3(0, 1.2, 2.6), Color(1.0, 0.35, 0.12), 16.0, 2.0)
	kit.fire(base + turn * Vector3(0, 0.1, 2.8), 0.6, Color(1.0, 0.4, 0.15), 0.0, 0.0)
	kit.end()
	spots["GuardSkarn"] = _standing(at - along * 3.0 + Vector2(-along.y, along.x) * 3.0, at - along * 14.0)


## The Bone Den: stone slabs with skulls and green candles.
func _crypt_inside(room: Dictionary) -> void:
	kit.loose(room.owner)
	var frame: Transform3D = room.frame
	var hx: float = room.x
	for i in 3:
		var x := -hx * 0.6 + i * hx * 0.6
		kit.frame = Transform3D(frame.basis, frame * Vector3(x, 0.1, 0))
		kit.block(Vector3.ZERO, Vector3(1.0, 0.8, 2.2), DARK_ROCK, 0.0, true)
		kit.block(Vector3(0, 0.8, 0.6), Vector3(0.35, 0.3, 0.35), BONE)
		kit.block(Vector3(0, 0.8, -0.6), Vector3(0.1, 0.35, 0.1), Color(0.6, 0.9, 0.6))
		kit.light(Vector3(0, 1.4, -0.6), Color(0.55, 1.0, 0.6), 6.0, 0.6)
		kit.frame = Transform3D.IDENTITY
	kit.end()


# --- The Narrows and the braziers ------------------------------------------------------

## Stalls along the Narrows' sides, under hides.
func _narrows() -> void:
	var points: Array = Ironmaw.WAYS[0][0]
	var cloths := [BANNER, Color(0.5, 0.36, 0.18), Color(0.3, 0.35, 0.22), Color(0.45, 0.2, 0.3)]
	var placed := 0
	for i in range(1, points.size() - 1):
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var along := (b - a).normalized()
		var across := Vector2(-along.y, along.x)
		for s: float in [-1.0, 1.0]:
			var at := a.lerp(b, 0.5) + across * s * 6.5
			if near_building(at, 3.0) or not _level(at, _floor):
				continue
			_taken.append([at, 3.0])
			Buildings.stall(kit, Vector3(at.x, _floor, at.y), atan2(-across.y * s, across.x * s) + PI, LOG, DARK_HIDE, cloths[placed % cloths.size()], 4.0)
			placed += 1


## Braziers along every way and round the hollows, burning day and night.
func _braziers() -> void:
	var lines: Array = [Ironmaw.GULCH]
	for way: Array in Ironmaw.WAYS:
		lines.append(way[0])
	for line: Array in lines:
		var run := 0.0
		for i in line.size() - 1:
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			var length := a.distance_to(b)
			var along := (b - a).normalized()
			var across := Vector2(-along.y, along.x)
			while run < length:
				for s: float in [-1.0, 1.0]:
					var at := a + along * run + across * s * 7.0
					if _level(at, _floor) and not near_building(at, 2.0) and not _in_hollow(at, 6.0):
						var dropped := Vector3(at.x, _floor, at.y)
						Buildings.lamp(kit, dropped, "lamp_brazier")
						_taken.append([at, 1.0])
				run += BRAZIER_SPACING
			run -= length


## Whether a point is on a hollow's floor, more than `inset` in from its rim.
static func _in_hollow(point: Vector2, inset: float) -> bool:
	for hollow: Array in Ironmaw.HOLLOWS:
		if Ironmaw.hollow_distance(point, hollow) < -inset:
			return true
	return false


# --- The Skyport -------------------------------------------------------------------------

## A tower of timber and iron on its ledge over the gulch: four great posts
## braced across, a platform at the top under a hide roof, and a mooring arm
## reaching out over the gulch with an iron ring at its end, empty for now.
func _skyport() -> void:
	var y := _floor + Ironmaw.SKY_RISE
	var at := Ironmaw.SKYPORT
	var base := Vector3(at.x, y, at.y)
	var height := 26.0
	kit.begin("skyport", "skyport")
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var post := base + Vector3(corner.x * 3.6, 0, corner.y * 3.6)
		kit.block(post + Vector3.DOWN * 0.5, Vector3(1.6, 1.5, 1.6), DARK_ROCK, 0.0, true)
		kit.cylinder(post, 0.5, height, BLACK_WOOD, 8, 0.42, true)
	for level: float in [6.0, 13.0, 20.0]:
		for edge in 4:
			var a := TAU * edge / 4.0
			var mid := base + Vector3(cos(a), 0, sin(a)) * 3.6 + Vector3.UP * level
			kit.box(mid, Vector3(0.3, 0.4, 7.4), LOG, Basis(Vector3.UP, -a), true)
		kit.beam(base + Vector3(-3.6, level - 6.5, -3.6), base + Vector3(3.6, level, -3.6), 0.2, LOG)
		kit.beam(base + Vector3(-3.6, level - 6.5, 3.6), base + Vector3(3.6, level, 3.6), 0.2, LOG)
	kit.block(base + Vector3.UP * height, Vector3(10.0, 0.6, 10.0), BLACK_WOOD, 0.0, true)
	kit.cylinder(base + Vector3.UP * (height + 0.6), 6.6, 5.0, HIDE, 4, 0.0)
	kit.beam(base + Vector3.UP * (height + 5.4), base + Vector3.UP * (height + 8.0), 0.25, IRON)
	# The mooring arm, out over the gulch to the south-west.
	var out := Vector3(-0.6, 0, 0.8).normalized()
	var arm_from := base + Vector3.UP * (height - 1.0) + out * 4.0
	var arm_to := arm_from + out * 12.0 + Vector3.UP * 1.0
	kit.beam(arm_from, arm_to, 0.45, BLACK_WOOD)
	kit.beam(base + Vector3.UP * (height - 7.0) + out * 3.6, arm_from + out * 7.0, 0.25, LOG)
	kit.cylinder(arm_to + Vector3.DOWN * 1.4, 1.1, 0.3, IRON, 12)
	kit.beam(arm_to, arm_to + Vector3.DOWN * 1.2, 0.08, IRON)
	_banner(base + Vector3(-3.9, height - 1.5, 0), Vector3.LEFT, 2.2, 6.0)
	kit.fire(base + Vector3(2.6, height + 0.6, 2.6), 0.5, WARM, 14.0, 1.2)
	kit.end()
	_taken.append([at, 7.0])
	spots["SkymasterRokka"] = _standing(at + Vector2(-5.5, 5.5), at + Vector2(-30, 20), y)
