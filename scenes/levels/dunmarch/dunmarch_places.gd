class_name DunmarchPlaces
extends RefCounted
## The Dunmarch's buildings and places, built round its layout's flats
## (docs/concepts/zones/the_dunmarch.md): Saltmere Watch's palisaded hill,
## Gullcove's fishers' hamlet, the farms (some still held, most abandoned,
## roofless or burnt), Sandcliff Quarry's workings, the Drowned Lighthouse on
## its cape, the Mill at Brack's ruined town with its great broken mill and
## the Undermines' sealed cellar, the brigands' camp in the Knife Hills and
## Hollin's Rest. Where NPCs stand is `zone.spots` (Dunmarch._place_npcs).

const STONE := Color(0.66, 0.63, 0.58)
const DARK_STONE := Color(0.45, 0.43, 0.41)
const PLASTER := Color(0.85, 0.8, 0.68)
## The ruins' walls, stained by smoke and weather.
const RUIN_PLASTER := Color(0.52, 0.46, 0.37)
const RUIN_STONE := Color(0.5, 0.48, 0.44)
const THATCH := Color(0.7, 0.58, 0.32)
const ROOF := Color(0.5, 0.25, 0.18)
const WOOD := Color(0.45, 0.31, 0.2)
const DARK_WOOD := Color(0.3, 0.2, 0.13)
## Timber blackened by fire, on the burnt farms.
const SCORCHED := Color(0.16, 0.13, 0.11)
const CANVAS := Color(0.62, 0.55, 0.42)
## The brigands' red, as Harrowfield's brigands wear.
const BRIGAND_RED := Color(0.55, 0.14, 0.12)
const HIDE := Color(0.42, 0.33, 0.24)
const REEDS := Color(0.5, 0.47, 0.3)
const IRON := Color(0.22, 0.22, 0.24)
const PUMPKIN := Color(0.85, 0.48, 0.12)
const DARK := Color(0.05, 0.05, 0.06)
const WATCH_BLUE := Color(0.22, 0.32, 0.55)

const COTTAGE_LOOK := { "wall": PLASTER, "roof": THATCH, "trim": DARK_WOOD, "stone": DARK_STONE, "thatch": true, "timber": true,
	"shutter": DARK_WOOD }
const INN_LOOK := { "wall": PLASTER, "roof": ROOF, "trim": DARK_WOOD, "stone": DARK_STONE, "timber": true,
	"shutter": DARK_WOOD, "cloth": WATCH_BLUE }
const STONE_LOOK := { "wall": STONE, "roof": ROOF, "trim": DARK_WOOD, "stone": DARK_STONE, "shutter": DARK_WOOD,
	"cloth": BRIGAND_RED }

## Saltmere Watch's palisade: its distance from the hill's middle, and how
## many lengths make its ring (a road crossing a length leaves it open).
static var WATCH_WALL := 45.0
## How far a ring of stakes or wall swings in and out of its round, in yards.
static var RING_WOBBLE := 4.0
static var WATCH_WALL_LENGTHS := 30
## How tall the Watch's stone watchtower stands.
static var WATCH_TOWER_HEIGHT := 16.0
## Where the Mill at Brack's broken mill stands from the town's middle, on
## dry ground east of the brotherhood's hall.
static var MILL_AT := Vector2(30, -22)
## How tall the Mill at Brack's broken mill tower stands.
static var MILL_TOWER_HEIGHT := 15.0
## How far Gullcove's jetty starts up the beach from the water's edge, and
## how far it runs out over the sea.
static var JETTY_ON_LAND := 6.0
static var JETTY_OVER_SEA := 26.0
## Where the Pellmoors' cart stands from their farm's middle, by the road.
static var PELLMOOR_CART := Vector2(8, 42)
## How tall the Drowned Lighthouse stands.
static var LIGHTHOUSE_HEIGHT := 26.0
## How high a ruined house's broken walls stand at most, of its full height.
static var RUIN_HEIGHT := 0.85
## How far a fence's corners and the middles of its sides wander off true,
## in yards.
static var FENCE_SWAY := 1.6
## The share of a ruin's wall lengths fallen away entirely.
static var RUIN_GAPS := 0.06

var zone: Dunmarch
var rng := RandomNumberGenerator.new()
## Bends the rings of stakes and walls so none is a true circle.
var _wobble := FastNoiseLite.new()


func _init(owner: Dunmarch) -> void:
	zone = owner
	rng.seed = Dunmarch.SEED + 21
	_wobble.seed = Dunmarch.SEED + 22
	_wobble.frequency = 1.0


func build() -> void:
	for color: Color in [STONE, DARK_STONE, RUIN_STONE]:
		Props.use_texture(color, "stone_wall", 4.0)
	Props.use_texture(PLASTER, "plaster", 4.0)
	Props.use_texture(RUIN_PLASTER, "plaster", 4.0)
	Props.use_texture(THATCH, "thatch", 3.0)
	Props.use_texture(ROOF, "roof_tiles", 2.5)
	for color: Color in [WOOD, DARK_WOOD, Buildings.FLOOR]:
		Props.use_texture(color, "planks", 2.0)
	_watch()
	_gullcove()
	_farms()
	_quarry()
	_lighthouse()
	_mill()
	_knife_hills()
	_rookhole()


func _flat(key: int) -> Array:
	return zone.FLATS[key]


func _at(center: Vector2, offset: Vector2, y: float) -> Vector3:
	return Vector3(center.x + offset.x, y, center.y + offset.y)


func _node(name: String) -> Node3D:
	var node := Node3D.new()
	node.name = name
	zone.add_child(node)
	return node


## A point `radius` yards out from `center` at `angle`, swung in and out
## by RING_WOBBLE (the same angle always the same).
func _ring_point(center: Vector2, angle: float, radius: float, salt: float) -> Vector2:
	var n := _wobble.get_noise_2d(cos(angle) * 1.6 + salt, sin(angle) * 1.6)
	n += 0.35 * _wobble.get_noise_2d(cos(angle) * 5.0 - salt, sin(angle) * 5.0)
	return center + Vector2(cos(angle), sin(angle)) * (radius + RING_WOBBLE * n * 1.4)


func _spot(npc: String, center: Vector2, offset: Vector2, y: float, facing: Vector2) -> void:
	zone.spots[npc] = [_at(center, offset, y), Vector3(facing.x, 0, facing.y)]


## A house whose roof has fallen in or burnt: its walls standing to broken
## heights round an open doorway and empty windows, a few charred rafters
## leaning across, its chimney still up. Drawn as one piece of the kit.
func ruin(kit: BuildingKit, base: Vector3, size: Vector3, yaw: float, wall: Color, trim: Color, name: String) -> void:
	kit.begin("ruin", name)
	kit.footprint(base, size, yaw)
	kit.frame = Transform3D(Basis(Vector3.UP, yaw), base)
	var hx := size.x / 2.0
	var hz := size.z / 2.0
	var thick := 0.5
	if wall == PLASTER:
		wall = RUIN_PLASTER
	elif wall == STONE or wall == DARK_STONE:
		wall = RUIN_STONE
	# Each wall in lengths of about two yards, standing to its own height;
	# the front's middle open for the doorway, some lengths fallen.
	for side in 4:
		var along_x := side % 2 == 0
		var length := size.x if along_x else size.z
		var count := maxi(2, roundi(length / 2.0))
		for i in count:
			var t := (i + 0.5) / count - 0.5
			if side == 0 and absf(t * length) < 1.0:
				continue
			if rng.randf() < RUIN_GAPS:
				continue
			var height := size.y * RUIN_HEIGHT * rng.randf_range(0.45, 1.0)
			var centre := Vector3(t * length, 0, hz) if side == 0 else (Vector3(t * length, 0, -hz) if side == 2
				else Vector3(hx if side == 1 else -hx, 0, t * length))
			var piece := Vector3(length / count + 0.02, height, thick) if along_x else Vector3(thick, height, length / count + 0.02)
			kit.block(centre, piece, wall, 0.0, true)
			if rng.randf() < 0.5:
				kit.block(centre + Vector3.UP * height, Vector3(piece.x, 0.2, piece.z) * 1.04, trim)
	# The chimney at the back, whole.
	kit.block(Vector3(hx - 1.0, 0, -hz + 0.4), Vector3(1.4, size.y + 2.0, 1.2), DARK_STONE, 0.0, true)
	# Charred rafters fallen in across it.
	for k in 3:
		var x := rng.randf_range(-hx + 1.0, hx - 1.0)
		kit.beam(Vector3(x, 0.2, -hz + 0.6), Vector3(x + rng.randf_range(-1, 1), size.y * 0.6, hz - 0.8), 0.22, trim)
	kit.frame = Transform3D.IDENTITY
	kit.end()


## A split-rail fence along `points`, posts every few yards.
func fence(kit: BuildingKit, points: Array, y: float, name: String, broken := 0.0) -> void:
	# Never quite straight or square: each corner moved a little, and each
	# side bowed at its middle.
	var bent: Array = []
	for i in points.size():
		var corner: Vector2 = points[i] + Vector2(rng.randf_range(-FENCE_SWAY, FENCE_SWAY), rng.randf_range(-FENCE_SWAY, FENCE_SWAY))
		if i > 0:
			var last: Vector2 = bent[-1]
			var side := (corner - last).normalized().orthogonal()
			bent.append((last + corner) / 2.0 + side * rng.randf_range(-FENCE_SWAY, FENCE_SWAY))
		bent.append(corner)
	points = bent
	kit.begin("fence", name)
	for i in points.size() - 1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var count := maxi(1, roundi(a.distance_to(b) / 3.0))
		for k in count:
			var p := a.lerp(b, float(k) / count)
			var q := a.lerp(b, float(k + 1) / count)
			kit.block(Vector3(p.x, y, p.y), Vector3(0.22, 1.3, 0.22), WOOD, rng.randf_range(-0.3, 0.3), true)
			if rng.randf() < broken:
				continue
			for h: float in [0.55, 1.05]:
				kit.beam(Vector3(p.x, y + h, p.y), Vector3(q.x, y + h, q.y), 0.1, WOOD)
		var end: Vector2 = points[-1]
		kit.block(Vector3(end.x, y, end.y), Vector3(0.22, 1.3, 0.22), WOOD, 0.0, true)
	kit.end()


## A scarecrow on its pole in a field: crossed staves with a sack head and a
## ragged coat (the fields' own; the harvest scarecrows walk).
func scarecrow_post(kit: BuildingKit, at: Vector3, name: String) -> void:
	kit.begin("scarecrow_post", name)
	kit.block(at, Vector3(0.18, 2.4, 0.18), DARK_WOOD, 0.0, true)
	kit.beam(at + Vector3(-0.9, 1.7, 0), at + Vector3(0.9, 1.7, 0), 0.12, DARK_WOOD)
	kit.block(at + Vector3(0, 1.1, 0), Vector3(0.7, 0.75, 0.35), CANVAS)
	kit.block(at + Vector3(0, 2.0, 0), Vector3(0.45, 0.45, 0.4), THATCH)
	kit.end()


func pumpkins(parent: Node3D, center: Vector2, rows: int, cols: int, y: float, spacing := Vector2(3.5, 3.0)) -> void:
	var transforms: Array[Transform3D] = []
	for row in rows:
		for col in cols:
			var at := center + Vector2((col - cols / 2.0) * spacing.x, (row - rows / 2.0) * spacing.y)
			at += Vector2(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.8, 0.8))
			transforms.append(Transform3D(Basis().scaled(Vector3(1, 0.75, 1) * rng.randf_range(0.7, 1.1)),
				Vector3(at.x, zone.height_at(at.x, at.y) + 0.25, at.y)))
	Props.scatter(parent, Props.blob(0.45, 7, 4), PUMPKIN, transforms)


## A tent of canvas (or hide) facing `toward`.
func tent(parent: Node3D, at: Vector3, toward: Vector2, color: Color, size := Vector3(4.0, 2.8, 3.6)) -> void:
	Props.roof(parent, at, size, color, -toward.angle())


# Saltmere Watch: the People's Watch on its hilltop, palisaded round, a
# stone watchtower over it, the inn, the captain's house, the smithy and
# a provisioner's stall, cottages, the barracks' tents and the graveyard.

func _watch() -> void:
	var town := _node("SaltmereWatch")
	var flat := _flat(zone.WATCH)
	var t: Vector2 = flat[0]
	var y: float = flat[2]
	for i in WATCH_WALL_LENGTHS:
		var a0 := TAU * i / WATCH_WALL_LENGTHS
		var a1 := TAU * (i + 1) / WATCH_WALL_LENGTHS
		var p0 := _ring_point(t, a0, WATCH_WALL, 0.0)
		var p1 := _ring_point(t, a1, WATCH_WALL, 0.0)
		if zone.road_distance((p0 + p1) / 2.0, 12.0) < Dunmarch.ROAD_WIDTH + 5.0:
			# A gate: a post each side with a torch.
			for p: Vector2 in [p0, p1]:
				Props.box(town, Vector3(p.x, y, p.y), Vector3(0.6, 5.5, 0.6), DARK_WOOD, 0.0, true)
				zone.torch(town, Vector3(p.x, y + 5.7, p.y), 7.0)
			continue
		var middle := (p0 + p1) / 2.0
		zone.palisade(town, p0, p1, minf(y, zone.height_at(middle.x, middle.y)), WOOD)
	var kit := BuildingKit.new(town, "Buildings")
	Buildings.tower(kit, _at(t, Vector2(2, -20), y), Vector3(7, WATCH_TOWER_HEIGHT, 7), STONE, DARK_STONE, ROOF)
	var inn := Buildings.house(kit, _at(t, Vector2(-22, -6), y), Vector3(14, 5.5, 9), 0.0, INN_LOOK, Vector2(1, 0), 0.0, 2, true, true)
	var inn_spots := Buildings.furnish(kit, inn, "inn", INN_LOOK)
	var captain := Buildings.house(kit, _at(t, Vector2(18, -22), y), Vector3(11, 5, 8), 0.0, STONE_LOOK, Vector2(0, 1), 0.0, 1, true, true)
	Buildings.furnish(kit, captain, "hall", STONE_LOOK)
	for cottage: Array in [[Vector2(-24, 20), Vector2(1, 0)], [Vector2(26, 16), Vector2(-1, 0)]]:
		var room := Buildings.house(kit, _at(t, cottage[0], y), Vector3(9, 4.2, 7), 0.0, COTTAGE_LOOK, cottage[1], 0.0, 1, true, true)
		Buildings.furnish(kit, room, "cottage", COTTAGE_LOOK)
	Buildings.shed(kit, _at(t, Vector2(24, -2), y), Vector3(8, 3.6, 6), PI / 2.0, WOOD, ROOF)
	kit.begin("forge", "forge")
	kit.block(_at(t, Vector2(22, 3), y), Vector3(2.4, 1.8, 2.2), DARK_STONE, 0.0, true)
	kit.block(_at(t, Vector2(22, 3), y + 1.8), Vector3(1.8, 0.12, 1.6), Color(0.55, 0.2, 0.08))
	kit.end()
	zone.add_forge(_at(t, Vector2(22, 3), y))
	kit.begin("anvil", "anvil")
	kit.block(_at(t, Vector2(18, 4), y), Vector3(0.6, 0.6, 0.45), DARK_WOOD, 0.0, true)
	kit.block(_at(t, Vector2(18, 4), y + 0.6), Vector3(1.1, 0.3, 0.55), IRON)
	kit.end()
	Buildings.stall(kit, _at(t, Vector2(8, 12), y), 0.0, WOOD, DARK_WOOD, WATCH_BLUE, 5.0)
	Buildings.well(kit, _at(t, Vector2(-4, 4), y), STONE, WOOD, ROOF)
	for crate: Vector2 in [Vector2(12, 14), Vector2(13.2, 14.4), Vector2(4, 13.5)]:
		Buildings.crate(kit, _at(t, crate, y), 1.0, WOOD, DARK_WOOD, rng.randf() * 0.5)
	for barrel: Vector2 in [Vector2(-14, -12), Vector2(-14, -10.8), Vector2(20.5, 6.5)]:
		Buildings.barrel(kit, _at(t, barrel, y), 0.45, 1.1, WOOD)
	kit.finish()
	# The Watch's tents, its banners and the graveyard by the south gate.
	for i in 3:
		tent(town, _at(t, Vector2(-30 + i * 6.0, -24), y), Vector2(0, 1), CANVAS if i != 1 else WATCH_BLUE)
	for banner: Vector2 in [Vector2(-4, -16), Vector2(8, -16)]:
		Props.box(town, _at(t, banner, y), Vector3(0.2, 6, 0.2), DARK_WOOD, 0.0, false)
		Props.box(town, _at(t, banner + Vector2(0.7, 0), y + 3.6), Vector3(1.2, 2.2, 0.08), WATCH_BLUE, 0.0, false)
	var grave_at := Vector2(Dunmarch.GRAVEYARD.x, Dunmarch.GRAVEYARD.z)
	for row in 2:
		for col in 5:
			var at := grave_at + Vector2(-8 + col * 3.5 + rng.randf_range(-0.6, 0.6), 3 + row * 3.4 + rng.randf_range(-0.5, 0.5))
			var stone := Props.box(town, Vector3(at.x, y, at.y), Vector3(0.8, 1.0 + rng.randf() * 0.4, 0.22), DARK_STONE,
				rng.randf_range(-0.15, 0.15), false)
			stone.rotation.x = rng.randf_range(-0.2, 0.1)
	for lamp: Vector2 in [Vector2(-8, 0), Vector2(8, 0), Vector2(0, 22), Vector2(-10, -14)]:
		Props.box(town, _at(t, lamp, y), Vector3(0.25, 3, 0.25), DARK_WOOD, 0.0, false)
		zone.torch(town, _at(t, lamp, y + 3.2), 6.0)
	zone.spots["WatchInnkeeper"] = [inn_spots.get("keeper", _at(t, Vector2(-26, -6), y + 0.1)), Vector3(1, 0, 0)]
	_spot("WatchCaptain", t, Vector2(18, -24), y + 0.1, Vector2(0, 1))
	_spot("WatchSmith", t, Vector2(19.5, 2.5), y, Vector2(-1, 0))
	_spot("WatchProvisioner", t, Vector2(8, 10.5), y, Vector2(0, 1))
	_spot("ScoutFenn", t, Vector2(-4, 30), y, Vector2(0, 1))
	_spot("ScoutReed", t, Vector2(2, -14.5), y, Vector2(0, 1))
	_spot("AgentRennick", t, Vector2(-18, -9), y + 0.1, Vector2(-1, 0))
	_spot("BrigandTurncoat", t, Vector2(10, -16), y, Vector2(0, 1))


# Gullcove: the fishers' hamlet on the shore, its last fisher's cottage
# whole, the rest broken in by the mirefin, whose reed huts stand among them;
# a jetty out into the sea, drying racks and boats pulled up on the sand.

func _gullcove() -> void:
	var cove := _node("Gullcove")
	var flat := _flat(zone.GULLCOVE)
	var c: Vector2 = flat[0]
	var y: float = flat[2]
	var kit := BuildingKit.new(cove, "Buildings")
	var home := Buildings.house(kit, _at(c, Vector2(12, -10), y), Vector3(9, 4.2, 7), 0.0, COTTAGE_LOOK, Vector2(-1, 0), 0.0, 1, true, true)
	Buildings.furnish(kit, home, "cottage", COTTAGE_LOOK)
	ruin(kit, _at(c, Vector2(10, 12), y), Vector3(8, 4, 6.5), 0.3, PLASTER, DARK_WOOD, "gullcove_ruin_1")
	ruin(kit, _at(c, Vector2(-4, -18), y), Vector3(7, 3.8, 6), -0.2, PLASTER, DARK_WOOD, "gullcove_ruin_2")
	# The jetty from the beach out over the sea, on posts.
	var sea := _nearest_sea(c, 160.0)
	var out := (sea - c).normalized()
	var start := sea - out * JETTY_ON_LAND
	var end := sea + out * JETTY_OVER_SEA
	var across := Vector2(-out.y, out.x)
	var deck := Dunmarch.WATER_LEVEL + 1.0
	kit.begin("jetty", "jetty")
	kit.block(Vector3((start.x + end.x) / 2.0, deck, (start.y + end.y) / 2.0), Vector3(start.distance_to(end), 0.25, 3.2), WOOD,
		-out.angle(), true)
	for k in 9:
		var p := start.lerp(end, k / 8.0)
		for side: float in [-1.4, 1.4]:
			var q := p + across * side
			kit.cylinder(Vector3(q.x, Dunmarch.WATER_LEVEL - 3.0, q.y), 0.2, deck - Dunmarch.WATER_LEVEL + 3.2, DARK_WOOD, 6)
	kit.end()
	# Drying racks with nets.
	for rack: Vector2 in [Vector2(-2, 8), Vector2(2, 12)]:
		kit.begin("rack", "rack_%d_%d" % [rack.x, rack.y])
		for s: float in [-1.5, 1.5]:
			kit.block(_at(c, rack + Vector2(s, 0), y), Vector3(0.18, 2.0, 0.18), DARK_WOOD, 0.0, true)
		kit.beam(_at(c, rack + Vector2(-1.5, 0), y + 1.9), _at(c, rack + Vector2(1.5, 0), y + 1.9), 0.1, DARK_WOOD)
		kit.block(_at(c, rack, y + 0.6), Vector3(2.8, 1.2, 0.05), CANVAS)
		kit.end()
	kit.finish()
	# Boats pulled up on the sand, keel up, and the mirefin's reed huts.
	for boat: Array in [[-5.0, 0.4], [6.0, -0.3]]:
		var at: Vector2 = start - out * 4.0 + across * float(boat[0])
		var hull := Props.roof(cove, Vector3(at.x, zone.height_at(at.x, at.y), at.y), Vector3(4.2, 0.9, 1.6), DARK_WOOD, boat[1])
		hull.rotation.z = PI
		hull.position.y += 0.9
	for hut: Vector2 in [Vector2(-18, 20), Vector2(-24, 12), Vector2(-4, 26)]:
		var at := c + hut
		Props.cylinder(cove, Vector3(at.x, zone.height_at(at.x, at.y), at.y), 2.2, 2.6, REEDS, true, 0.2)
	_spot("GullcoveFisher", c, Vector2(7, -10), y, Vector2(-1, 0))
	_spot("SilasCrane", c, Vector2(-6, 8), y, Vector2(1, 0))


## The nearest point of the sea to `from`, looked for out to `reach` yards
## (a point straight out from it if none is found).
func _nearest_sea(from: Vector2, reach: float) -> Vector2:
	var land := zone.zone_land()
	var best := from + Vector2(-reach, 0)
	var best_distance := INF
	for step in 72:
		var direction := Vector2.from_angle(TAU * step / 72.0)
		var r := 6.0
		while r < minf(reach, best_distance):
			var p := from + direction * r
			if land and land.is_sea(p):
				best = p
				best_distance = r
				break
			r += 3.0
	return best


# The farms: Pellmoor's pumpkins left to the scarecrows, the Tolleys still
# holding out behind their fence, the Marlow farm taken by brigands, the
# Hedley stead by the Ditchjaw, the Alder farm's reapers, the Barren Acre's
# empty fields and Hollin's Rest, burnt and haunted.

func _farms() -> void:
	var farms := _node("Farms")
	var kit := BuildingKit.new(farms, "Buildings")
	# The Pellmoor farm: the house burnt out, the barn standing, pumpkins.
	var flat := _flat(zone.PELLMOOR)
	var c: Vector2 = flat[0]
	var y: float = flat[2]
	ruin(kit, _at(c, Vector2(-10, -12), y), Vector3(10, 4.5, 8), 0.0, PLASTER, SCORCHED, "pellmoor_house")
	Buildings.barn(kit, _at(c, Vector2(14, -10), y), Vector3(9, 4.5, 7), 0.0, WOOD, DARK_WOOD, THATCH)
	# The Pellmoors, driven off, sit by their cart on the road.
	var cart := c + PELLMOOR_CART
	var cart_y := zone.height_at(cart.x, cart.y)
	kit.begin("cart", "pellmoor_cart")
	kit.block(Vector3(cart.x, cart_y + 0.6, cart.y), Vector3(2.8, 0.7, 1.6), WOOD, 0.3, true)
	kit.beam(Vector3(cart.x + 1.3, cart_y + 0.7, cart.y - 0.4), Vector3(cart.x + 3.2, cart_y + 0.3, cart.y - 1.0), 0.12, DARK_WOOD)
	kit.end()
	Buildings.crate(kit, Vector3(cart.x - 0.5, cart_y + 0.95, cart.y), 0.6, WOOD, DARK_WOOD, 0.3)
	for side: float in [-1.0, 1.0]:
		var wheel := Props.cylinder(farms, Vector3(cart.x - side * 0.25, cart_y + 0.55, cart.y + side * 0.85), 0.55, 0.15, DARK_WOOD, true)
		wheel.rotation.x = PI / 2.0
		wheel.rotation.y = 0.3
	_spot("PellmoorFarmer", cart, Vector2(-1.5, 2.2), cart_y, Vector2(0.3, -1))
	_spot("PellmoorWife", cart, Vector2(1.6, 2.0), cart_y, Vector2(-0.3, -1))
	pumpkins(farms, c + Vector2(0, 16), 5, 9, y)
	for post: Vector2 in [Vector2(-10, 14), Vector2(10, 20)]:
		scarecrow_post(kit, _at(c, post, y), "pellmoor_post_%d" % post.x)
	fence(kit, [c + Vector2(-20, 6), c + Vector2(20, 6), c + Vector2(20, 28), c + Vector2(-20, 28)], y, "pellmoor_fence", 0.3)
	# The Tolley stead: whole, fenced, a well and a vegetable patch.
	flat = _flat(zone.TOLLEY)
	c = flat[0]
	y = flat[2]
	var tolley := Buildings.house(kit, _at(c, Vector2(-6, -8), y), Vector3(11, 4.6, 8), 0.0, COTTAGE_LOOK, Vector2(0, 1), 0.0, 1, true, true)
	Buildings.furnish(kit, tolley, "cottage", COTTAGE_LOOK)
	Buildings.barn(kit, _at(c, Vector2(14, -6), y), Vector3(8, 4.2, 7), PI / 2.0, WOOD, DARK_WOOD, THATCH)
	Buildings.well(kit, _at(c, Vector2(2, 6), y), STONE, WOOD, THATCH, true)
	fence(kit, [c + Vector2(-24, -20), c + Vector2(24, -20), c + Vector2(24, 20), c + Vector2(4, 20)], y, "tolley_fence_1")
	fence(kit, [c + Vector2(-4, 20), c + Vector2(-24, 20), c + Vector2(-24, -20)], y, "tolley_fence_2")
	_spot("FarmerTolley", c, Vector2(-6, -2.5), y, Vector2(0, 1))
	_spot("GoodwifeTolley", c, Vector2(-8, -9), y + 0.1, Vector2(1, 0))
	# The Marlow farm: whole but taken, the brigands' tents in its yard.
	flat = _flat(zone.MARLOW)
	c = flat[0]
	y = flat[2]
	Buildings.house(kit, _at(c, Vector2(-8, -14), y), Vector3(11, 4.6, 8), 0.0, COTTAGE_LOOK, Vector2(0, 1), 0.0, 1, true, false)
	Buildings.barn(kit, _at(c, Vector2(16, -12), y), Vector3(10, 5, 8), 0.0, WOOD, DARK_WOOD, THATCH)
	fence(kit, [c + Vector2(-30, 8), c + Vector2(30, 8)], y, "marlow_fence", 0.4)
	for i in 3:
		tent(farms, _at(c, Vector2(-14 + i * 10.0, 2), y), Vector2(0, -1), BRIGAND_RED if i % 2 == 0 else CANVAS)
	zone.campfire(farms, _at(c, Vector2(0, -4), y))
	# The Hedley stead: burnt, the Ditchjaw's hide tents round its yard.
	flat = _flat(zone.HEDLEY)
	c = flat[0]
	y = flat[2]
	ruin(kit, _at(c, Vector2(0, -10), y), Vector3(10, 4.4, 7), 0.2, PLASTER, SCORCHED, "hedley_house")
	ruin(kit, _at(c, Vector2(16, 6), y), Vector3(8, 4, 6), -0.4, WOOD, SCORCHED, "hedley_barn")
	for i in 4:
		var angle := TAU * i / 4.0 + 0.6 + rng.randf_range(-0.35, 0.35)
		var at := c + Vector2(cos(angle), sin(angle)) * rng.randf_range(13.0, 19.0)
		tent(farms, Vector3(at.x, y, at.y), -Vector2(cos(angle), sin(angle)), HIDE, Vector3(4.4, 2.6, 3.8))
	zone.campfire(farms, _at(c, Vector2(-4, 4), y))
	# The Alder farm: whole, its barn and a windmill, the reapers' fields.
	flat = _flat(zone.ALDER)
	c = flat[0]
	y = flat[2]
	Buildings.house(kit, _at(c, Vector2(-12, -6), y), Vector3(10, 4.5, 8), PI / 2.0, COTTAGE_LOOK, Vector2(0, 1), 0.0, 1, true, false)
	Buildings.barn(kit, _at(c, Vector2(10, -14), y), Vector3(11, 5.5, 8), 0.0, WOOD, DARK_WOOD, THATCH)
	_windmill(kit, _at(c, Vector2(14, 12), y), 9.0, "alder_windmill", false)
	for post: Vector2 in [Vector2(-24, 18), Vector2(24, -24)]:
		scarecrow_post(kit, _at(c, post, y), "alder_post_%d" % post.x)
	# The Barren Acre: two ruins and the scarecrows' empty fields.
	flat = _flat(zone.BARREN)
	c = flat[0]
	y = flat[2]
	ruin(kit, _at(c, Vector2(-8, -10), y), Vector3(10, 4.5, 8), 0.1, PLASTER, SCORCHED, "barren_house")
	ruin(kit, _at(c, Vector2(14, -4), y), Vector3(9, 4.5, 7), -0.2, WOOD, SCORCHED, "barren_barn")
	for post: Vector2 in [Vector2(-30, 20), Vector2(0, 30), Vector2(28, 18), Vector2(20, -30)]:
		scarecrow_post(kit, _at(c, post, y), "barren_post_%d_%d" % [post.x, post.y])
	fence(kit, [c + Vector2(-40, 10), c + Vector2(-10, 40), c + Vector2(30, 34)], y, "barren_fence", 0.5)
	# Hollin's Rest: a burnt stone farmhouse, its family's graves.
	flat = _flat(zone.HOLLIN)
	c = flat[0]
	y = flat[2]
	ruin(kit, _at(c, Vector2(0, -8), y), Vector3(12, 5.5, 9), 0.0, DARK_STONE, SCORCHED, "hollin_house")
	ruin(kit, _at(c, Vector2(16, 6), y), Vector3(8, 4, 6), 0.5, WOOD, SCORCHED, "hollin_barn")
	kit.finish()
	for k in 5:
		var at := c + Vector2(-14 + k * 2.6, 12 + (k % 2))
		var stone := Props.box(farms, Vector3(at.x, y, at.y), Vector3(0.7, 0.9 + rng.randf() * 0.4, 0.22), DARK_STONE,
			rng.randf_range(-0.3, 0.3), false)
		stone.rotation.x = rng.randf_range(-0.3, 0.1)


## A windmill: a round stone tower under a cap, its four sails (`broken`:
## two left, one hanging snapped).
func _windmill(kit: BuildingKit, base: Vector3, height: float, name: String, broken: bool) -> void:
	kit.begin("windmill", name)
	kit.cylinder(base, 3.2, height, STONE, 10, 2.4, true)
	kit.cylinder(base + Vector3.UP * height, 2.8, 2.6, THATCH if not broken else SCORCHED, 10, 0.0)
	var hub := base + Vector3(0, height - 0.6, 3.0)
	kit.block(hub - Vector3(0, 0.4, 0.6), Vector3(0.8, 0.8, 1.2), DARK_WOOD)
	for blade in 4:
		if broken and blade % 2 == 1:
			continue
		var angle := blade * PI / 2.0 + 0.4
		var tip := hub + Vector3(cos(angle), sin(angle), 0) * height * 0.75
		if broken and blade == 2:
			tip = hub + Vector3(cos(angle) * 2.5, -height * 0.55, 0.6)
		kit.beam(hub, tip, 0.25, DARK_WOOD)
		var side := Vector3(-sin(angle), cos(angle), 0) * 0.7
		kit.beam(hub.lerp(tip, 0.25) + side, tip + side, 0.9 if not broken else 0.5, CANVAS if not broken else WOOD)
	kit.end()


# Sandcliff Quarry: the brigand miners' pit, a crane over it, carts and
# crates, their tents on the rim; its cave is cut in its north wall
# (Dunmarch.cave_mouths).

func _quarry() -> void:
	var quarry := _node("SandcliffQuarry")
	var flat := _flat(zone.QUARRY)
	var c: Vector2 = flat[0]
	var y: float = flat[2]
	var kit := BuildingKit.new(quarry, "Buildings")
	kit.begin("crane", "quarry_crane")
	var foot := _at(c, Vector2(16, 10), y)
	kit.block(foot, Vector3(2.2, 0.6, 2.2), DARK_WOOD, 0.0, true)
	kit.beam(foot, foot + Vector3(0, 8, 0), 0.4, WOOD)
	kit.beam(foot + Vector3(0, 7.6, 0), foot + Vector3(-9, 8.4, -6), 0.3, WOOD)
	kit.beam(foot + Vector3(0, 2, 0), foot + Vector3(0, 7.6, 0) + Vector3(-3, 0.2, -2), 0.18, DARK_WOOD)
	kit.beam(foot + Vector3(-9, 8.4, -6), foot + Vector3(-9, 2.5, -6), 0.05, Color(0.5, 0.45, 0.35))
	kit.block(foot + Vector3(-9, 1.6, -6), Vector3(1.2, 0.9, 1.2), Dunmarch.SANDSTONE)
	kit.end()
	for cart: Array in [[Vector2(-10, 8), 0.4], [Vector2(6, -12), -0.9]]:
		kit.begin("cart", "quarry_cart_%d" % (cart[0] as Vector2).x)
		var at := _at(c, cart[0], y)
		kit.block(at + Vector3(0, 0.5, 0), Vector3(2.6, 1.0, 1.5), WOOD, cart[1], true)
		for s: float in [-1.0, 1.0]:
			var side := Vector3(cos(cart[1]) * 0.9, 0, -sin(cart[1]) * 0.9)
			var axle := Vector3(sin(cart[1]) * 0.8, 0, cos(cart[1]) * 0.8) * s
			for w: float in [-1.0, 1.0]:
				kit.cylinder(at + side * w + axle + Vector3(0, 0, 0), 0.45, 0.2, DARK_WOOD, 8)
		kit.end()
	for crate: Vector2 in [Vector2(-14, -4), Vector2(-13, -5.3), Vector2(10, 16)]:
		Buildings.crate(kit, _at(c, crate, y), 1.1, WOOD, DARK_WOOD, rng.randf())
	kit.finish()
	for k in 3:
		var angle := 0.9 + k * 0.5
		var at := c + Vector2(cos(angle), sin(angle)) * (float(flat[1]) + 12.0)
		tent(quarry, Vector3(at.x, zone.height_at(at.x, at.y), at.y), c - at, BRIGAND_RED if k == 1 else CANVAS)
	var fire_at := c + Vector2(cos(1.4), sin(1.4)) * (float(flat[1]) + 4.0)
	zone.campfire(quarry, Vector3(fire_at.x, zone.height_at(fire_at.x, fire_at.y), fire_at.y))


# The Drowned Lighthouse: a tall stone tower on the cape, its lamp dark
# (Keeper of the Flame lights it), the keeper's empty cottage at its foot.

func _lighthouse() -> void:
	var cape := _node("DrownedLighthouse")
	var flat := _flat(zone.LIGHTHOUSE)
	var c: Vector2 = flat[0]
	var y := zone.height_at(c.x, c.y)
	var kit := BuildingKit.new(cape, "Buildings")
	kit.begin("lighthouse", "lighthouse")
	var base := Vector3(c.x - 4.0, y, c.y)
	kit.cylinder(base - Vector3.UP * 1.0, 5.2, 4.0, DARK_STONE, 12, -1.0, true)
	kit.cylinder(base + Vector3.UP * 3.0, 3.6, LIGHTHOUSE_HEIGHT - 3.0, STONE, 12, 2.6, true)
	for band: float in [9.0, 17.0]:
		kit.cylinder(base + Vector3.UP * band, 3.6 - band * 0.04, 1.0, DARK_STONE, 12)
	kit.cylinder(base + Vector3.UP * LIGHTHOUSE_HEIGHT, 3.2, 0.6, DARK_WOOD, 12)
	kit.cylinder(base + Vector3.UP * (LIGHTHOUSE_HEIGHT + 0.6), 2.0, 3.0, Color(0.25, 0.28, 0.3), 8)
	kit.cylinder(base + Vector3.UP * (LIGHTHOUSE_HEIGHT + 3.6), 2.8, 3.0, DARK_STONE, 8, 0.0)
	kit.block(base + Vector3(0, 0, 3.5), Vector3(1.6, 2.6, 0.4), DARK, 0.0, false)
	kit.end()
	var home := Buildings.house(kit, Vector3(c.x + 9.0, y, c.y + 6.0), Vector3(8, 4, 6), 0.4, STONE_LOOK, Vector2(0, 1), 0.0, 1, true, true)
	Buildings.furnish(kit, home, "cottage", STONE_LOOK)
	kit.finish()
	zone.lighthouse_lamp = base + Vector3.UP * (LIGHTHOUSE_HEIGHT + 2.0)
	_spot("CaptainGarrow", c, Vector2(1, 5), y, Vector2(0, 1))


# The Mill at Brack: the brigands' town, its houses roofless round the
# millpond, the great stone mill broken over the creek, the brotherhood's
# hall whole and guarded, its camp's tents and fires, and the old cellar
# where the Undermines begin, its iron grate shut.

func _mill() -> void:
	var town := _node("MillAtBrack")
	var flat := _flat(zone.MILL)
	var c: Vector2 = flat[0]
	var y: float = flat[2]
	var kit := BuildingKit.new(town, "Buildings")
	var houses := [[Vector2(-30, -30), 0.1], [Vector2(-8, -42), -0.1], [Vector2(18, -36), 0.2], [Vector2(40, -14), -0.3],
		[Vector2(44, 6), 0.25], [Vector2(-52, 0), 0.4], [Vector2(-44, 26), -0.2], [Vector2(-20, 40), 0.1]]
	for i in houses.size():
		var house: Array = houses[i]
		ruin(kit, _at(c, house[0], y), Vector3(9 + i % 3, 4.6, 7), house[1], STONE if i % 2 == 0 else PLASTER,
			SCORCHED, "brack_house_%d" % i)
	# The brotherhood's hall: whole, stone, its red banners.
	var hall := Buildings.house(kit, _at(c, Vector2(4, -14), y), Vector3(16, 6, 10), 0.0, STONE_LOOK, Vector2(0, 1), 0.0, 2, true, true)
	Buildings.furnish(kit, hall, "hall", STONE_LOOK)
	# Where the turncoat leads (The Brigand Brotherhood's escort).
	_spot("BrackHideout", c, Vector2(4, -4), y, Vector2(0, -1))
	# The great mill by the pond: a broad stone tower, its sails torn.
	var mill_at := c + MILL_AT
	_windmill(kit, Vector3(mill_at.x, zone.height_at(mill_at.x, mill_at.y), mill_at.y), MILL_TOWER_HEIGHT, "brack_mill", true)
	# The cellar of the Undermines: steps down into a stone mouth, its grate
	# shut and chained.
	var cellar: Vector2 = zone.UNDERMINES
	var cy := zone.height_at(cellar.x, cellar.y)
	ruin(kit, Vector3(cellar.x, cy, cellar.y - 1.0), Vector3(13, 5, 11), 0.0, STONE, SCORCHED, "undermines_house")
	kit.begin("cellar", "undermines_cellar")
	kit.block(Vector3(cellar.x, cy, cellar.y), Vector3(6, 1.0, 5), DARK_STONE, 0.0, true)
	kit.block(Vector3(cellar.x - 2.6, cy, cellar.y + 1.0), Vector3(0.8, 3.6, 3), DARK_STONE, 0.0, true)
	kit.block(Vector3(cellar.x + 2.6, cy, cellar.y + 1.0), Vector3(0.8, 3.6, 3), DARK_STONE, 0.0, true)
	kit.block(Vector3(cellar.x, cy + 3.0, cellar.y + 1.0), Vector3(6, 0.8, 3), STONE, 0.0, true)
	kit.block(Vector3(cellar.x, cy, cellar.y + 0.3), Vector3(4.4, 3.0, 0.2), DARK, 0.0, false)
	for k in range(-3, 4):
		kit.block(Vector3(cellar.x + k * 0.6, cy, cellar.y + 2.4), Vector3(0.12, 3.0, 0.12), IRON, 0.0, true)
	kit.block(Vector3(cellar.x, cy + 1.6, cellar.y + 2.45), Vector3(4.0, 0.16, 0.16), IRON)
	kit.end()
	kit.finish()
	var camp := c + Vector2(-24, -8)
	for i in 4:
		var angle := TAU * i / 4.0 + 0.3 + rng.randf_range(-0.3, 0.3)
		var at := camp + Vector2(cos(angle), sin(angle)) * rng.randf_range(9.0, 13.0)
		tent(town, Vector3(at.x, y, at.y), camp - at, BRIGAND_RED if i % 2 == 0 else CANVAS)
	zone.campfire(town, Vector3(camp.x, y, camp.y))
	for banner: Vector2 in [Vector2(-2, -8.6), Vector2(10, -8.6)]:
		Props.box(town, _at(c, banner, y + 4), Vector3(1.4, 3, 0.1), BRIGAND_RED, 0.0, false)
	zone.torch(town, Vector3(cellar.x - 2.6, cy + 3.0, cellar.y + 2.8), 6.0)
	zone.torch(town, Vector3(cellar.x + 2.6, cy + 3.0, cellar.y + 2.8), 6.0)


# The brigands' camp in the Knife Hills: tents in a ring of stakes round a
# fire, a lookout tower over it.

func _knife_hills() -> void:
	var camp := _node("KnifeHillsCamp")
	var flat := _flat(zone.KNIFE)
	var c: Vector2 = flat[0]
	var y: float = flat[2]
	for i in 5:
		var angle := TAU * i / 5.0 + rng.randf_range(-0.3, 0.3)
		var at := c + Vector2(cos(angle), sin(angle)) * rng.randf_range(11.0, 17.0)
		tent(camp, Vector3(at.x, y, at.y), c - at, BRIGAND_RED if i % 2 == 0 else CANVAS)
	zone.campfire(camp, _at(c, Vector2.ZERO, y))
	var kit := BuildingKit.new(camp, "Buildings")
	Buildings.watchtower(kit, _at(c, Vector2(20, -16), y), 6.0, 3.6, WOOD, DARK_WOOD, CANVAS)
	for k in 9:
		var angle := TAU * k / 9.0 + 0.2
		if absf(angle_difference(angle, PI / 2.0)) < 0.5:
			continue
		var p0 := _ring_point(c, angle, 26.0, 3.0)
		var p1 := _ring_point(c, angle + 0.45, 26.0, 3.0)
		var middle := (p0 + p1) / 2.0
		zone.palisade(camp, p0, p1, minf(y, zone.height_at(middle.x, middle.y)), WOOD, 2.6)
	kit.finish()


# Rookhole Mine: timbers framing its mouth's way in, a cart on rails and a
# spoil heap (the cave is Dunmarch.cave_mouths').

func _rookhole() -> void:
	var mine := _node("RookholeMine")
	var flat := _flat(zone.ROOKHOLE)
	var c: Vector2 = flat[0]
	var y: float = flat[2]
	var kit := BuildingKit.new(mine, "Buildings")
	kit.begin("rails", "rookhole_rails")
	for s: float in [-0.6, 0.6]:
		kit.beam(_at(c, Vector2(s, 14), y + 0.1), _at(c, Vector2(s, -12), y + 0.1), 0.12, IRON)
	for k in 10:
		kit.block(_at(c, Vector2(0, 13 - k * 2.6), y), Vector3(1.8, 0.12, 0.3), DARK_WOOD)
	kit.end()
	for crate: Vector2 in [Vector2(5, 8), Vector2(5.8, 9.2)]:
		Buildings.crate(kit, _at(c, crate, y), 1.0, WOOD, DARK_WOOD, rng.randf())
	kit.finish()
	var heap := MeshInstance3D.new()
	heap.mesh = Props.blob(4.0, 8, 5)
	heap.material_override = Props.material(Dunmarch.SANDSTONE)
	heap.scale = Vector3(1, 0.45, 1)
	heap.position = _at(c, Vector2(-9, 6), y + 0.3)
	mine.add_child(heap)
	zone.torch(mine, _at(c, Vector2(-3, -10), y + 2.4))
	zone.torch(mine, _at(c, Vector2(3, -10), y + 2.4))
