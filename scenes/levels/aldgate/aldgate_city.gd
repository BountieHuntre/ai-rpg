class_name AldgateCity
extends Node3D
## Aldgate's city (docs/concepts/zones/aldgate.md), built by the zone
## (Aldgate) from what its prototype laid out (tools/concepts/aldgate/): the
## walls and their round towers, the Gate of Kings and the Harbour Gate, the
## Kings' Walk and its statues, the Cathedral of the Dawn and the
## Dawnbringer, the King's Keep on its rise, the Harbour on the bay, the Old
## Town and the Lower Town's houses along their crooked streets, the
## Magisters' Quarter's gardens and the Starward Spire; the halls, shops and
## workshops of its trainers and vendors; and the two lights, the Spire's
## and the Dawnbringer's sun.
## Everything is laid out in the city's own yards, x and z as the world's
## and y up from its streets: the kit draws it CITY_Y higher (BuildingKit's
## `lift`) and the lights, trees and flowers are under `_fx`, set as high.
## Where named NPCs stand is kept in `spots` (the zone moves them there), and
## the rooms bots walk into in `rooms` (the zone's enclosures).

const STONE := Color(1.0, 0.98, 0.92)
const STONE_DARK := Color(0.84, 0.82, 0.77)
const TRIM := Color(0.96, 0.92, 0.8)
const SLATE := Color(0.24, 0.34, 0.62)
const GOLD := Color(0.92, 0.72, 0.26)
const MARBLE := Color(0.95, 0.94, 0.9)
const GLASS := Props.BLUE_GLASS
const ROSE := Color(0.55, 0.3, 0.6)
const DARK := Color(0.12, 0.11, 0.12)
const BANNER := Color(0.16, 0.26, 0.6)
const WOOD := Color(0.43, 0.3, 0.19)
const PLASTER := Color(0.85, 0.8, 0.7)
const TILES := Color(0.5, 0.21, 0.15)
const WATER := Color(0.22, 0.42, 0.5)
const GRASS := Color(0.52, 0.5, 0.5)
const PAVING := Color(0.6, 0.57, 0.52)
const STREET := Color(0.46, 0.45, 0.44)
const ARCANE := Color(0.42, 0.3, 0.66)
const CRYSTAL := Color(0.75, 0.55, 1.0)
const HEDGE := Color(0.2, 0.38, 0.18)
const GRAVEL := Color(0.78, 0.74, 0.64)
const MOUNTAIN := Color(0.46, 0.44, 0.4)
const IRON := Color(0.18, 0.17, 0.17)

## The walls' corners: a tight ring about 310 by 370 yards by the bay, the
## harbour outside its west side.
const WALL := [Vector2(-1100, 335), Vector2(-1000, 325), Vector2(-800, 330), Vector2(-790, 350),
	Vector2(-790, 700), Vector2(-950, 710), Vector2(-1100, 695)]
## The gates: where, which way they face, and whether lions guard them.
const GATES := [[Vector2(-790, 560), 0.0, true], [Vector2(-1100, 420), PI, false]]
const BAY := [Vector2(-1300, 215), Vector2(-1215, 205), Vector2(-1180, 260), Vector2(-1150, 330),
	Vector2(-1160, 420), Vector2(-1190, 470), Vector2(-1240, 505), Vector2(-1300, 500)]
const RIVER := [Vector2(-560, 940), Vector2(-640, 850), Vector2(-720, 700), Vector2(-790, 645),
	Vector2(-1100, 640), Vector2(-1140, 600), Vector2(-1170, 530), Vector2(-1195, 475)]
const ROAD := [Vector2(-480, 600), Vector2(-640, 590), Vector2(-790, 560)]
## The city's streets, [points, width]: the Kings' Walk and the main
## streets first, then each district's lanes and alleys, winding, cutting
## the districts into small blocks.
const STREETS := [
	# Main streets.
	[[Vector2(-790, 560), Vector2(-947, 560)], 46.0],
	[[Vector2(-944, 538), Vector2(-962, 520), Vector2(-1000, 507), Vector2(-1040, 472), Vector2(-1070, 432), Vector2(-1100, 420)], 10.0],
	[[Vector2(-1095, 627), Vector2(-1020, 630), Vector2(-940, 628), Vector2(-912, 629)], 6.0],
	[[Vector2(-1095, 655), Vector2(-1010, 653), Vector2(-930, 656), Vector2(-912, 655)], 6.0],
	[[Vector2(-928, 583), Vector2(-934, 608), Vector2(-930, 641), Vector2(-938, 668), Vector2(-931, 702)], 8.0],
	[[Vector2(-862, 583), Vector2(-855, 610)], 7.0],
	[[Vector2(-1070, 432), Vector2(-1084, 500), Vector2(-1074, 560), Vector2(-1046, 600), Vector2(-1040, 641), Vector2(-1031, 672), Vector2(-1050, 700)], 7.0],
	# The Old Town's lanes.
	[[Vector2(-1000, 507), Vector2(-989, 462), Vector2(-1006, 410), Vector2(-994, 345)], 6.0],
	[[Vector2(-1070, 432), Vector2(-1058, 384), Vector2(-1080, 342)], 5.0],
	[[Vector2(-1040, 472), Vector2(-990, 462), Vector2(-958, 452), Vector2(-922, 468), Vector2(-910, 505)], 5.0],
	[[Vector2(-1006, 410), Vector2(-962, 400), Vector2(-938, 392), Vector2(-912, 380)], 6.0],
	[[Vector2(-1058, 384), Vector2(-1030, 392), Vector2(-1006, 386)], 4.0],
	[[Vector2(-950, 397), Vector2(-955, 368), Vector2(-934, 344)], 4.0],
	[[Vector2(-1084, 470), Vector2(-1062, 452)], 3.5],
	[[Vector2(-962, 452), Vector2(-968, 425), Vector2(-962, 400)], 3.5],
	[[Vector2(-1040, 472), Vector2(-1035, 505), Vector2(-1052, 524)], 3.5],
	[[Vector2(-1006, 386), Vector2(-1030, 355)], 3.5],
	# The south: between the Walk and the canal, and beyond it.
	[[Vector2(-1000, 592), Vector2(-1006, 612), Vector2(-998, 627)], 4.0],
	[[Vector2(-898, 586), Vector2(-893, 606), Vector2(-899, 628)], 3.5],
	[[Vector2(-822, 586), Vector2(-828, 607), Vector2(-821, 629)], 3.5],
	[[Vector2(-1046, 600), Vector2(-1000, 607), Vector2(-934, 608)], 3.5],
	[[Vector2(-934, 610), Vector2(-890, 612), Vector2(-855, 609), Vector2(-796, 606)], 4.0],
	[[Vector2(-1095, 683), Vector2(-1031, 681), Vector2(-990, 686), Vector2(-938, 680), Vector2(-912, 683)], 5.0],
	[[Vector2(-975, 655), Vector2(-969, 668), Vector2(-976, 685)], 3.5],
	[[Vector2(-1070, 655), Vector2(-1076, 670), Vector2(-1069, 683)], 3.5],
]
## The Magisters' Quarter: gardens either side of the canal, the Spire
## south of it.
const MAGES := Rect2(-913, 613, 118, 92)
const SPIRE := Vector2(-842, 674)
## Squares where the lanes meet: [middle, radius]; a well in each.
const SQUARES := [[Vector2(-1000, 507), 12.0], [Vector2(-1006, 410), 10.0], [Vector2(-930, 641), 0.0],
	[Vector2(-934, 609), 9.0], [Vector2(-1031, 672), 9.0], [Vector2(-938, 668), 0.0], [Vector2(-962, 452), 8.0]]
## Where nothing else is built: the keep's terrace and stair, the
## cathedral, its square and the Dawnbringer.
const KEEP_CLEAR := [MAGES, Rect2(-908, 333, 112, 191), Rect2(-868, 512, 36, 42), Rect2(-1054, 529, 112, 64), Rect2(-950, 536, 52, 48)]


var kit: BuildingKit

## Where the garden view's camera stood in the prototype: planting keeps off.
const GARDEN_VIEW := Vector2(-840, 676)
## How far from the camera the lights' particles (sparks, motes, mist) are
## made; past it only the glows and the soft rising light show.
static var PARTICLE_RANGE := 220.0
## How far from the camera the lights turn, bob and pulse at all.
static var EFFECT_RANGE := 900.0
## How often the lights look where the camera is, in seconds.
static var EFFECT_CHECK := 0.5

## The zone building the city.
var zone: Zone
## The streets' height in the world.
var base_y := 0.0
## The lights, trees and flowers: a node at the streets' height.
var _fx: Node3D
## Named spots for NPCs: name -> [point in the world, facing].
var spots := {}
## Rooms bots walk into: [x min, z min, x max, z max, outside the door,
## inside the door] (Zone.enclosures).
var rooms: Array = []
## Every particle emitter of the lights, switched by distance and option.
var _particles: Array[CPUParticles3D] = []
## Where Crafters' Lane's forge stands (the city's yards), and which way it faces.
var forge_at := Vector3.ZERO
var forge_facing := 0.0
var _check := 0.0


## Builds it all, its streets at `y` in the world.
func build(at_zone: Zone, y: float) -> void:
	zone = at_zone
	base_y = y
	name = "City"
	_fx = Node3D.new()
	_fx.name = "Lights"
	_fx.position = Vector3(0, y, 0)
	add_child(_fx)
	Props.use_texture(STONE, "stone_wall", 3.0)
	Props.use_texture(STONE_DARK, "stone_wall", 3.0)
	Props.use_texture(SLATE, "slate", 2.0)
	Props.use_texture(PLASTER, "plaster", 3.0)
	Props.use_texture(TILES, "roof_tiles", 2.0)
	Props.use_texture(WOOD, "planks", 3.0)
	Props.use_texture(GRASS, "grass", 4.0)
	Props.use_texture(GRAVEL, "dirt", 3.0)
	Props.use_texture(HEDGE, "leaves", 2.0)
	Props.use_texture(ARCANE, "slate", 2.0)
	Props.use_texture(Buildings.FLOOR, "planks", 2.0)
	kit = BuildingKit.new(self, "Buildings")
	kit.lift = Vector3(0, y, 0)
	_bridges()
	_walls()
	for gate: Array in GATES:
		gatehouse(Vector3(gate[0].x, 0, gate[0].y), gate[1], gate[2])
	_kings_walk()
	_cathedral()
	_keep()
	_harbour()
	_inside = Geometry2D.offset_polygon(PackedVector2Array(WALL), -9.0)[0]
	_named_buildings()
	_town()
	_magisters_quarter()
	kit.finish()
	_check = EFFECT_CHECK


func _process(delta: float) -> void:
	_check -= delta
	var camera := get_viewport().get_camera_3d()
	if _check <= 0.0:
		_check = EFFECT_CHECK
		var allowed := Vfx.quality != "Off"
		for particles in _particles:
			var near := camera != null and camera.global_position.distance_to(particles.global_position) < PARTICLE_RANGE
			if particles.emitting != (allowed and near):
				particles.emitting = allowed and near
	if camera == null or camera.global_position.distance_to(_fx.global_position + Vector3(-900, 0, 560)) > EFFECT_RANGE:
		return
	_time += delta
	for spin: Array in _spins:
		(spin[0] as Node3D).rotate(spin[1], spin[2] * delta)
	for bob: Array in _bobs:
		var node: Node3D = bob[0]
		node.position = bob[1] + Vector3(0, sin(_time * bob[2]) * bob[3], 0)
	for pulse: Array in _pulses:
		var material: Material = pulse[0]
		var amount: float = pulse[1] * (1.0 + sin(_time * pulse[2]) * pulse[3])
		if material is ShaderMaterial:
			(material as ShaderMaterial).set_shader_parameter("energy", amount)
		else:
			var standard := material as StandardMaterial3D
			var c: Color = pulse[4]
			standard.albedo_color = Color(c.r * amount, c.g * amount, c.b * amount, c.a)


## A point of the city in the world.
func world(at: Vector3) -> Vector3:
	return at + Vector3(0, base_y, 0)





# --- Helpers -----------------------------------------------------------------


func _flat(points: Array, y: float, color: Color) -> void:
	# A thin slab, its top at `y`, so it's a closed solid like the rest.
	var keep := kit.frame
	kit.frame = Transform3D.IDENTITY
	kit.prism(PackedVector2Array(points), y - 0.1, y, color)
	kit.frame = keep


## A strip along a line, `width` wide, its top at `y`, `depth` deep.
func _strip(points: Array, width: float, y: float, depth: float, color: Color, solid := false) -> void:
	for i in points.size() - 1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var d := b - a
		kit.frame = Transform3D(Basis(Vector3.UP, atan2(-d.y, d.x)), Vector3((a.x + b.x) / 2.0, y - depth, (a.y + b.y) / 2.0))
		kit.block(Vector3.ZERO, Vector3(d.length() + width * 0.5, depth, width), color, 0.0, solid)
	kit.frame = Transform3D.IDENTITY


func _place(at: Vector3, yaw := 0.0, scale := 1.0) -> void:
	kit.frame = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale), at)


## A round tower: a drum with gold bands, a ring of merlons, a steep blue
## cone and a gold finial.
func round_tower(at: Vector3, radius: float, height: float, roof_height := -1.0, banner := true) -> void:
	kit.begin("round_tower")
	_place(at)
	kit.cylinder(Vector3(0, -1, 0), radius * 1.12, 2.5, STONE_DARK, 16)
	kit.cylinder(Vector3.ZERO, radius, height, STONE, 16, -1.0, true)
	kit.cylinder(Vector3(0, height * 0.55, 0), radius * 1.04, 0.5, TRIM, 16)
	kit.cylinder(Vector3(0, height - 1.0, 0), radius * 1.15, 1.0, TRIM, 16)
	for i in 12:
		var a := TAU * i / 12.0
		kit.block(Vector3(cos(a), 0, sin(a)) * radius * 1.08 + Vector3(0, height, 0), Vector3(1.2, 1.3, 0.8), STONE, -a + PI / 2.0)
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		kit.box(Vector3(cos(a), 0, sin(a)) * radius * 1.0 + Vector3(0, height * 0.75, 0), Vector3(0.7, 2.2, 0.7), DARK, Basis(Vector3.UP, -a))
	var rise := roof_height if roof_height > 0.0 else radius * 2.0
	kit.cylinder(Vector3(0, height, 0), radius * 1.18, rise, SLATE, 16, 0.0)
	kit.beam(Vector3(0, height + rise - 0.3, 0), Vector3(0, height + rise + 3.0, 0), 0.3, GOLD)
	kit.cylinder(Vector3(0, height + rise + 1.2, 0), 0.5, 0.5, GOLD, 8)
	if banner:
		var a := 0.0
		for side: float in [-1.0, 1.0]:
			a = side * 0.9
			var out := Vector3(cos(a), 0, sin(a))
			kit.box(out * (radius + 0.15) + Vector3(0, height * 0.62, 0), Vector3(0.12, height * 0.32, radius * 0.6), BANNER, Basis(Vector3.UP, -a))
			kit.box(out * (radius + 0.2) + Vector3(0, height * 0.62, 0), Vector3(0.1, 1.0, radius * 0.25), GOLD, Basis(Vector3.UP, -a))
	kit.frame = Transform3D.IDENTITY
	kit.end()


## A curtain wall from `a` to `b`, with a walk and merlons both sides.
func curtain(a: Vector2, b: Vector2, height: float, thick: float) -> void:
	kit.begin("wall")
	var d := b - a
	var length := d.length()
	kit.frame = Transform3D(Basis(Vector3.UP, atan2(-d.y, d.x)), Vector3((a.x + b.x) / 2.0, 0, (a.y + b.y) / 2.0))
	kit.block(Vector3(0, -1, 0), Vector3(length, 2.0, thick + 1.5), STONE_DARK)
	kit.block(Vector3.ZERO, Vector3(length, height, thick), STONE, 0.0, true)
	kit.block(Vector3(0, height - 0.6, 0), Vector3(length, 0.6, thick + 0.5), TRIM)
	var count := int(length / 2.4)
	for i in count:
		var x := -length / 2.0 + (i + 0.5) * length / count
		for side: float in [-1.0, 1.0]:
			kit.block(Vector3(x, height, side * (thick / 2.0 - 0.3)), Vector3(1.2, 1.3, 0.6), STONE)
	kit.frame = Transform3D.IDENTITY
	kit.end()


## A steep gable roof over a block of `length` (x) by `span` (z) at `height`.
func gable(length: float, span: float, height: float, rise: float, color := SLATE, gable_color := STONE) -> void:
	Buildings.roof(kit, height, length, span, rise, color, gable_color, false, TRIM)


## A thin cone of a pinnacle with a gold tip.
func pinnacle(at: Vector3, radius: float, height: float) -> void:
	kit.cylinder(at, radius, height, STONE, 6, 0.0)
	kit.beam(at + Vector3(0, height - 0.2, 0), at + Vector3(0, height + 1.2, 0), 0.18, GOLD)


# --- Statues -------------------------------------------------------------------
# Drawn for a figure 2 yards tall facing +z, then scaled by the frame.


func plinth(at: Vector3, yaw: float, width: float, height: float) -> void:
	_place(at, yaw)
	kit.block(Vector3.ZERO, Vector3(width + 1.0, 0.8, width + 1.0), STONE_DARK, 0.0, true)
	kit.block(Vector3(0, 0.8, 0), Vector3(width, height - 1.4, width), STONE, 0.0, true)
	kit.block(Vector3(0, height - 0.6, 0), Vector3(width + 0.6, 0.6, width + 0.6), TRIM)
	kit.box(Vector3(0, height * 0.5, width / 2.0 + 0.02), Vector3(width * 0.5, height * 0.3, 0.05), GOLD)


## A champion of the kingdom: 0 a king with his sword point-down, 1 a knight
## with shield and sword, 2 a robed magister with a staff, 3 a queen with a
## sceptre and orb.
func statue(at: Vector3, yaw: float, height: float, kind: int) -> void:
	kit.begin("statue")
	plinth(at, yaw, height * 0.3, height * 0.26)
	_place(at + Vector3(0, height * 0.26, 0), yaw, height * 0.74 / 2.1)
	var robe := kind == 2 or kind == 3
	if robe:
		kit.cylinder(Vector3.ZERO, 0.5, 1.2, MARBLE, 10, 0.3)
	else:
		for side: float in [-1.0, 1.0]:
			kit.block(Vector3(side * 0.14, 0, 0), Vector3(0.2, 1.1, 0.24), MARBLE)
			kit.block(Vector3(side * 0.14, 0, 0.04), Vector3(0.24, 0.15, 0.36), MARBLE)
		kit.cylinder(Vector3(0, 0.75, 0), 0.34, 0.45, MARBLE, 10, 0.3)
	kit.block(Vector3(0, 1.15, 0), Vector3(0.62, 0.58, 0.34), MARBLE)
	kit.box(Vector3(0, 1.0, -0.23), Vector3(0.8, 1.6 if not robe else 1.2, 0.08), MARBLE, Basis(Vector3.RIGHT, 0.08))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(side * 0.37, 1.67, 0), Vector3(0.3, 0.2, 0.38), MARBLE)
	kit.block(Vector3(0, 1.73, 0), Vector3(0.16, 0.1, 0.16), MARBLE)
	kit.block(Vector3(0, 1.8, 0.01), Vector3(0.27, 0.3, 0.28), MARBLE)
	if kind == 1:
		kit.cylinder(Vector3(0, 1.78, 0.01), 0.19, 0.34, MARBLE, 10, 0.16)
		kit.block(Vector3(0, 2.1, 0), Vector3(0.04, 0.2, 0.3), GOLD)
	elif kind == 2:
		kit.cylinder(Vector3(0, 1.77, 0), 0.2, 0.42, MARBLE, 10, 0.02)
		kit.block(Vector3(0, 1.72, 0.12), Vector3(0.2, 0.2, 0.08), MARBLE)
	else:
		kit.cylinder(Vector3(0, 2.07, 0.01), 0.16, 0.08, GOLD, 10)
		for i in 5:
			var a := TAU * i / 5.0
			kit.block(Vector3(cos(a) * 0.14, 2.14, 0.01 + sin(a) * 0.14), Vector3(0.05, 0.09, 0.05), GOLD)
		if kind == 0:
			kit.block(Vector3(0, 1.7, 0.15), Vector3(0.22, 0.14, 0.06), MARBLE)
	match kind:
		0:
			for side: float in [-1.0, 1.0]:
				kit.beam(Vector3(side * 0.37, 1.62, 0.02), Vector3(side * 0.24, 1.3, 0.22), 0.15, MARBLE)
				kit.beam(Vector3(side * 0.24, 1.3, 0.22), Vector3(side * 0.06, 1.33, 0.36), 0.13, MARBLE)
			kit.box(Vector3(0, 0.72, 0.38), Vector3(0.12, 1.15, 0.04), GOLD)
			kit.box(Vector3(0, 1.3, 0.38), Vector3(0.44, 0.06, 0.08), GOLD)
			kit.box(Vector3(0, 1.42, 0.38), Vector3(0.06, 0.2, 0.06), GOLD)
		1:
			kit.beam(Vector3(-0.37, 1.62, 0.02), Vector3(-0.36, 1.2, 0.2), 0.15, MARBLE)
			kit.box(Vector3(-0.3, 1.1, 0.32), Vector3(0.55, 0.75, 0.06), MARBLE, Basis(Vector3.UP, 0.25))
			kit.box(Vector3(-0.3, 1.12, 0.36), Vector3(0.12, 0.45, 0.03), GOLD, Basis(Vector3.UP, 0.25))
			kit.box(Vector3(-0.3, 1.2, 0.36), Vector3(0.35, 0.1, 0.03), GOLD, Basis(Vector3.UP, 0.25))
			kit.beam(Vector3(0.37, 1.62, 0.02), Vector3(0.42, 1.3, 0.12), 0.15, MARBLE)
			kit.beam(Vector3(0.42, 1.3, 0.12), Vector3(0.42, 1.55, 0.35), 0.13, MARBLE)
			kit.beam(Vector3(0.42, 1.55, 0.4), Vector3(0.42, 2.55, 0.5), 0.09, GOLD)
			kit.box(Vector3(0.42, 1.55, 0.4), Vector3(0.36, 0.06, 0.08), GOLD)
		2:
			kit.beam(Vector3(-0.37, 1.62, 0.02), Vector3(-0.3, 1.2, 0.2), 0.15, MARBLE)
			kit.box(Vector3(-0.22, 1.18, 0.3), Vector3(0.3, 0.38, 0.1), GOLD)
			kit.beam(Vector3(0.37, 1.62, 0.02), Vector3(0.48, 1.35, 0.22), 0.15, MARBLE)
			kit.beam(Vector3(0.52, 0.0, 0.3), Vector3(0.52, 2.6, 0.3), 0.08, MARBLE)
			kit.cylinder(Vector3(0.52, 2.55, 0.3), 0.14, 0.28, GOLD, 6, 0.0)
		3:
			kit.beam(Vector3(-0.37, 1.62, 0.02), Vector3(-0.3, 1.32, 0.24), 0.14, MARBLE)
			kit.cylinder(Vector3(-0.28, 1.34, 0.32), 0.1, 0.18, GOLD, 8)
			kit.beam(Vector3(0.37, 1.62, 0.02), Vector3(0.45, 1.42, 0.25), 0.14, MARBLE)
			kit.beam(Vector3(0.45, 1.3, 0.28), Vector3(0.45, 2.1, 0.34), 0.06, GOLD)
			kit.cylinder(Vector3(0.45, 2.08, 0.34), 0.09, 0.1, GOLD, 8)
	kit.frame = Transform3D.IDENTITY
	kit.end()


## The Dawnbringer: a robed woman holding a sun over her head, in a fountain.
func dawnbringer(at: Vector3, yaw: float, height: float) -> void:
	kit.begin("dawnbringer")
	_place(at, yaw)
	kit.cylinder(Vector3.ZERO, 11.0, 1.4, STONE_DARK, 24, -1.0, true)
	kit.cylinder(Vector3(0, 1.4, 0), 11.3, 0.4, TRIM, 24)
	kit.cylinder(Vector3(0, 0.0, 0), 10.2, 1.25, WATER, 24)
	kit.cylinder(Vector3(0, 0, 0), 4.5, 6.0, STONE, 8, 3.6, true)
	kit.cylinder(Vector3(0, 6.0, 0), 5.0, 0.6, TRIM, 8)
	for i in 8:
		var a := TAU * i / 8.0
		kit.box(Vector3(cos(a) * 3.0, 3.0, sin(a) * 3.0), Vector3(0.4, 2.0, 0.4), GOLD)
	_place(at + Vector3(0, 6.6, 0), yaw, height / 3.0)
	kit.cylinder(Vector3.ZERO, 0.55, 1.35, MARBLE, 12, 0.28)
	kit.box(Vector3(0, 0.5, -0.25), Vector3(0.9, 1.1, 0.1), MARBLE, Basis(Vector3.RIGHT, 0.12))
	kit.block(Vector3(0, 1.3, 0), Vector3(0.52, 0.5, 0.3), MARBLE)
	kit.block(Vector3(0, 1.8, 0), Vector3(0.26, 0.3, 0.27), MARBLE)
	kit.cylinder(Vector3(0, 1.82, -0.02), 0.2, 0.36, MARBLE, 8, 0.12)
	kit.box(Vector3(0, 1.45, -0.18), Vector3(0.3, 0.9, 0.08), MARBLE)
	for side: float in [-1.0, 1.0]:
		kit.beam(Vector3(side * 0.3, 1.72, 0), Vector3(side * 0.42, 2.18, 0.04), 0.13, MARBLE)
		kit.beam(Vector3(side * 0.42, 2.18, 0.04), Vector3(side * 0.24, 2.55, 0.05), 0.11, MARBLE)
	var sun_at := kit.frame * Vector3(0, 2.85, 0.06)
	var facing := (kit.frame.basis * Vector3(0, 0, 1)).normalized()
	kit.frame = Transform3D.IDENTITY
	kit.end()
	holy_sun(sun_at + Vector3(0, 2.6, 0), facing, at)


# --- Effects: the Spire's arcane light and the Dawnbringer's sun ---------------

const ARCANE_GLOW := Color(0.72, 0.5, 1.0)
const HOLY_GLOW := Color(1.0, 0.82, 0.45)
var _time := 0.0
## [node, axis, radians a second] turned every frame.
var _spins: Array = []
## [node, rest position, rate, height] bobbing up and down.
var _bobs: Array = []
## [material, energy, rate, depth, colour] pulsing.
var _pulses: Array = []
var _beam_shader: Shader


## A soft column of light standing on `base`, `height` tall, widening from
## `bottom` to `top` radius: brightest on its axis, its edges soft, fading
## in at its foot and out toward its top, with faint bands drifting up it.
func light_beam(base: Vector3, bottom: float, top: float, height: float, color: Color, energy: float) -> MeshInstance3D:
	if _beam_shader == null:
		_beam_shader = Shader.new()
		_beam_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 color : source_color;
uniform float energy = 1.0;
uniform float height = 100.0;
uniform float seed = 0.0;
varying float along;
varying float around;
void vertex() {
	along = VERTEX.y / height + 0.5;
	around = atan(VERTEX.z, VERTEX.x);
}
void fragment() {
	float edge = pow(abs(dot(NORMAL, VIEW)), 2.0);
	float fade = smoothstep(0.0, 0.04, along) * pow(1.0 - along, 1.6);
	// Uneven bands rising at two speeds, and streaks drifting round it,
	// brighter and dimmer by turns, so it never looks even.
	float bands = 0.75 + 0.15 * sin(along * 70.0 - TIME * 2.3 + seed) + 0.12 * sin(along * 31.0 - TIME * 1.1 + seed * 2.0);
	float a = sin(around * 5.0 + along * 11.0 - TIME * 0.6 + seed) * 0.5 + 0.5;
	float b = sin(around * 3.0 - along * 6.0 + TIME * 0.4 + seed * 3.1) * 0.5 + 0.5;
	float c = sin(around * 8.0 + along * 4.0 + TIME * 0.9 + seed * 1.7) * 0.5 + 0.5;
	float streaks = 0.35 + 1.1 * a * b + 0.35 * c * c;
	float flicker = 0.9 + 0.1 * sin(TIME * 1.7 + seed) * sin(TIME * 2.9 + seed * 0.5);
	ALBEDO = color.rgb * energy * edge * fade * bands * streaks * flicker;
}
"""
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = height
	mesh.radial_segments = 24
	mesh.rings = 1
	mesh.cap_top = false
	mesh.cap_bottom = false
	var material := ShaderMaterial.new()
	material.shader = _beam_shader
	material.render_priority = Vfx.NO_OUTLINE
	material.set_shader_parameter("color", color)
	material.set_shader_parameter("energy", energy)
	material.set_shader_parameter("height", height)
	material.set_shader_parameter("seed", randf() * 10.0)
	var beam := MeshInstance3D.new()
	beam.mesh = mesh
	beam.material_override = material
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position = base + Vector3(0, height / 2.0, 0)
	_fx.add_child(beam)
	return beam


## A glowing sprite material in the game's pixel look (Vfx's sprites), added
## over what's behind, its colour past white so it blooms.
func glow_material(sprite: String, color: Color, energy: float, billboard := true) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = Vfx._sprite(sprite)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.render_priority = Vfx.NO_OUTLINE
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.disable_fog = true
	if billboard:
		material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		material.vertex_color_use_as_albedo = true
	material.albedo_color = Color(color.r * energy, color.g * energy, color.b * energy, 1.0)
	return material


## A soft glow facing the camera at `at`, pulsing.
func halo(at: Vector3, size: float, color: Color, energy: float, rate := 1.6, over := false) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 0.55))
	gradient.set_color(1, Color(1, 1, 1, 0.0))
	gradient.add_point(0.3, Color(1, 1, 1, 0.2))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 64
	texture.height = 64
	material.albedo_texture = texture
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.render_priority = Vfx.NO_OUTLINE
	material.disable_fog = true
	material.no_depth_test = over
	var glow := MeshInstance3D.new()
	glow.mesh = quad
	glow.material_override = material
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.position = at
	_fx.add_child(glow)
	_pulses.append([material, energy, rate, 0.18, color])


## Motes of `sprite` rising from a ring round `at` (`radius` across, from
## `inner`), `speed` yards a second for `lifetime` seconds, turning round the
## middle at `turn` radians a second (they're in a turning node's space).
func motes(at: Vector3, radius: float, inner: float, sprite: String, size: float, color: Color, energy: float, amount: int, speed: float, lifetime: float, turn: float) -> CPUParticles3D:
	var pivot := Node3D.new()
	pivot.position = at
	_fx.add_child(pivot)
	_spins.append([pivot, Vector3.UP, turn])
	var particles := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = glow_material(sprite, color, energy)
	particles.mesh = quad
	particles.amount = amount
	particles.lifetime = lifetime
	particles.preprocess = lifetime
	particles.local_coords = true
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	particles.emission_ring_axis = Vector3.UP
	particles.emission_ring_radius = radius
	particles.emission_ring_inner_radius = inner
	particles.emission_ring_height = 1.0
	particles.direction = Vector3.UP
	particles.spread = 8.0
	particles.gravity = Vector3.ZERO
	particles.initial_velocity_min = speed * 0.7
	particles.initial_velocity_max = speed * 1.3
	particles.scale_amount_min = 0.6
	particles.scale_amount_max = 1.3
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0))
	ramp.set_color(1, Color(1, 1, 1, 0))
	ramp.add_point(0.15, Color(1, 1, 1, 1))
	ramp.add_point(0.75, Color(1, 1, 1, 0.8))
	particles.color_ramp = ramp
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.amount = Vfx.count(amount)
	pivot.add_child(particles)
	_particles.append(particles)
	return particles


## A flat ring of light on the ground round `at`, `radius` yards, with rune
## marks between two circles, painted in code, slowly turning.
func rune_circle(at: Vector3, radius: float, color: Color, energy: float, turn: float) -> void:
	const SIZE := 192
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var middle := SIZE / 2.0
	for y in SIZE:
		for x in SIZE:
			var d := Vector2(x + 0.5 - middle, y + 0.5 - middle)
			var r := d.length() / middle
			var a := fposmod(atan2(d.y, d.x), TAU)
			var on := absf(r - 0.97) < 0.012 or absf(r - 0.8) < 0.01 or absf(r - 0.6) < 0.008
			# Runes: short strokes and ticks between the outer circles.
			var cell := int(a / TAU * 36.0)
			var within := fmod(a / TAU * 36.0, 1.0)
			var rng := RandomNumberGenerator.new()
			rng.seed = cell * 7 + 3
			var pattern := rng.randi()
			if r > 0.83 and r < 0.94 and within > 0.2 and within < 0.8:
				var row := int((r - 0.83) / 0.11 * 4.0)
				var col := int((within - 0.2) / 0.6 * 3.0)
				on = on or (pattern >> (row * 3 + col)) & 1 == 1
			# A six-pointed star inside.
			for k in 6:
				var b := TAU * k / 6.0
				var p := Vector2(cos(b), sin(b)) * 0.6
				var q := Vector2(cos(b + TAU / 3.0), sin(b + TAU / 3.0)) * 0.6
				var near := Geometry2D.get_closest_point_to_segment(d / middle, p, q)
				on = on or near.distance_to(d / middle) < 0.008
			if on:
				image.set_pixel(x, y, Color(1, 1, 1, 1))
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.render_priority = Vfx.NO_OUTLINE
	material.disable_fog = true
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * radius * 2.0
	var ring := MeshInstance3D.new()
	ring.mesh = plane
	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position = at
	_fx.add_child(ring)
	_spins.append([ring, Vector3.UP, turn])
	_pulses.append([material, energy, 0.9, 0.25, color])


## Glowing shards circling `middle` at `radius`, `count` of them, turning at
## `turn` radians a second, each bobbing on the circle.
func orbit_shards(middle: Vector3, radius: float, count: int, size: float, color: Color, energy: float, turn: float) -> void:
	var pivot := Node3D.new()
	pivot.position = middle
	_fx.add_child(pivot)
	_spins.append([pivot, Vector3.UP, turn])
	var mesh := PrismMesh.new()
	mesh.size = Vector3(size * 0.6, size, size * 0.6)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(color.r * energy * 0.75, color.g * energy * 0.75, color.b * energy * 0.75)
	material.render_priority = Vfx.NO_OUTLINE
	material.disable_fog = true
	for i in count:
		var a := TAU * i / count
		var holder := Node3D.new()
		holder.position = Vector3(cos(a), 0, sin(a)) * radius
		pivot.add_child(holder)
		var top := MeshInstance3D.new()
		top.mesh = mesh
		top.material_override = material
		top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		top.position = Vector3(0, size / 2.0, 0)
		holder.add_child(top)
		var bottom := MeshInstance3D.new()
		bottom.mesh = mesh
		bottom.material_override = material
		bottom.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bottom.rotation = Vector3(PI, 0, 0)
		bottom.position = Vector3(0, -size / 2.0, 0)
		holder.add_child(bottom)
		_bobs.append([holder, holder.position, 1.1 + i * 0.13, 0.6])
		_spins.append([holder, Vector3.UP, 1.5])
		var spark := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * size * 1.8
		spark.mesh = quad
		var glow := glow_material("star", color, energy * 0.35, false)
		glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		spark.material_override = glow
		spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(spark)


## The Starward Spire's light: the crystal glowing a little itself, a soft
## glow round it, sparks thrown out from it every way, shards circling the
## tower at three heights, motes spiralling up round it, and a turning
## circle of runes on the ground round its foot.
func arcane_effects(at: Vector3, crystal: float) -> void:
	var top := at + Vector3(0, crystal, 0)
	# The crystal's own glow: a shell just over the carved one, a touch past white.
	var shine := StandardMaterial3D.new()
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.albedo_color = Color(0.95, 0.72, 1.3)
	shine.render_priority = Vfx.NO_OUTLINE
	shine.disable_fog = true
	for down: bool in [false, true]:
		var cone := CylinderMesh.new()
		cone.bottom_radius = 1.68
		cone.top_radius = 0.0
		cone.height = 3.3 if not down else 2.7
		cone.radial_segments = 6
		cone.rings = 1
		var part := MeshInstance3D.new()
		part.mesh = cone
		part.material_override = shine
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.position = top + Vector3(0, -cone.height / 2.0 if down else cone.height / 2.0, 0)
		if down:
			part.rotation = Vector3(PI, 0, 0)
		_fx.add_child(part)
	_pulses.append([shine, 1.0, 1.4, 0.12, Color(0.95, 0.72, 1.3)])
	halo(top, 14.0, ARCANE_GLOW, 1.0, 1.4)
	halo(top, 6.0, Color(0.9, 0.8, 1.0), 0.8, 2.1)
	# Sparks thrown out from the crystal in a sphere.
	var sparks := motes(top, 0.0, 0.0, "star", 0.9, ARCANE_GLOW, 2.2, 70, 3.5, 2.6, 0.0)
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 1.4
	sparks.spread = 180.0
	sparks.damping_min = 0.6
	sparks.damping_max = 1.0
	var motes_out := motes(top, 0.0, 0.0, "mote", 0.45, Color(0.88, 0.78, 1.0), 2.0, 90, 2.0, 3.6, 0.0)
	motes_out.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	motes_out.emission_sphere_radius = 1.2
	motes_out.spread = 180.0
	for ring: Array in [[30.0, 19.0, 9, 1.4, 0.22], [52.0, 14.0, 6, 1.2, -0.3], [70.0, 9.5, 5, 1.0, 0.4]]:
		orbit_shards(at + Vector3(0, ring[0], 0), ring[1], ring[2], ring[3], ARCANE_GLOW, 2.0, ring[4])
	motes(at + Vector3(0, 2.0, 0), 15.0, 12.0, "mote", 0.6, ARCANE_GLOW, 1.8, 140, 4.0, 16.0, 0.35)
	motes(at + Vector3(0, 2.0, 0), 20.0, 16.0, "star", 0.5, Color(0.85, 0.75, 1.0), 1.6, 40, 1.2, 6.0, -0.2)
	rune_circle(at + Vector3(0, 0.12, 0), 20.5, ARCANE_GLOW, 1.4, 0.05)
	var light := OmniLight3D.new()
	light.position = top
	light.light_color = ARCANE_GLOW
	light.omni_range = 40.0
	light.light_energy = 2.0
	_fx.add_child(light)


## The Dawnbringer's sun, a holy artifact floating over her hands at `at`,
## its face to `facing`: a white-gold orb in a glowing ring like a halo,
## turning slowly and bobbing, in a soft glow; a soft glow rising from the
## fountain round the statue's foot, wide there and narrowing toward the
## sun; and motes of light rising from the fountain to it.
func holy_sun(at: Vector3, facing: Vector3, fountain: Vector3) -> void:
	var sun := Node3D.new()
	sun.position = at
	sun.basis = Basis.looking_at(facing, Vector3.UP)
	_fx.add_child(sun)
	_bobs.append([sun, at, 0.8, 0.35])
	var heart := StandardMaterial3D.new()
	heart.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	heart.albedo_color = Color(1.9, 1.75, 1.2)
	heart.render_priority = Vfx.NO_OUTLINE
	heart.disable_fog = true
	var core := SphereMesh.new()
	core.radius = 1.7
	core.height = 3.4
	core.radial_segments = 12
	core.rings = 6
	var part := MeshInstance3D.new()
	part.mesh = core
	part.material_override = heart
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sun.add_child(part)
	# The halo: a glowing ring round the orb, tipped a little and turning.
	var ring_turn := Node3D.new()
	sun.add_child(ring_turn)
	# Turning round the sun on a slightly tipped axis, as a ring round a globe.
	_spins.append([ring_turn, Vector3(0.25, 1.0, 0.0).normalized(), 0.8])
	var torus := TorusMesh.new()
	torus.inner_radius = 3.6
	torus.outer_radius = 4.1
	torus.rings = 32
	torus.ring_segments = 6
	part = MeshInstance3D.new()
	part.mesh = torus
	part.material_override = heart
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.rotation = Vector3(PI / 2.0, 0, 0)
	ring_turn.add_child(part)
	# Little dots of light floating up from the sun in a soft plume.
	var dots := motes(at, 0.0, 0.0, "mote", 0.75, Color(1.0, 0.92, 0.65), 2.6, 70, 2.0, 6.0, 0.0)
	dots.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	dots.emission_sphere_radius = 3.6
	dots.spread = 12.0
	dots.initial_velocity_min = 1.4
	dots.initial_velocity_max = 2.6
	halo(at, 34.0, HOLY_GLOW, 0.55, 0.9)
	halo(at, 20.0, HOLY_GLOW, 0.75, 1.1)
	halo(at, 11.0, Color(1.0, 0.95, 0.8), 0.75, 1.7)
	# The rising glow: wide over the fountain at her foot, narrowing up to the
	# sun, uneven; a glowing healing mist curling up round her from the
	# fountain and wreathing the sun; motes rising in it.
	var foot := fountain + Vector3(0, 1.4, 0)
	var rise := at.y - foot.y + 6.0
	light_beam(foot, 9.0, 2.0, rise, HOLY_GLOW, 0.3)
	light_beam(foot, 5.0, 1.2, rise - 2.0, HOLY_GLOW, 0.25)
	healing_mist(foot, 8.5, 3.0, 0.8, 1.6, 11.0, 45, 5.0, 12.0, 0.16)
	healing_mist(foot + Vector3(0, 6.0, 0), 4.5, 14.0, 1.0, 1.8, 9.0, 40, 4.0, 9.0, 0.13)
	healing_mist(at + Vector3(0, -3.0, 0), 5.0, 6.0, 0.6, 1.2, 8.0, 40, 5.0, 13.0, 0.2)
	motes(foot, 8.0, 3.0, "mote", 0.45, HOLY_GLOW, 1.8, 70, 2.2, 11.0, 0.25)
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = HOLY_GLOW
	light.omni_range = 34.0
	light.light_energy = 2.5
	_fx.add_child(light)


func healing_mist(at: Vector3, radius: float, height: float, speed_least: float, speed_most: float, lifetime: float, amount: int, size_from: float, size_to: float, alpha: float) -> void:
	if _puff == null:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.09
		var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var d := Vector2(x - 31.5, y - 31.5).length() / 32.0
				var fall := clampf(1.0 - d, 0.0, 1.0)
				var n := noise.get_noise_2d(x, y) * 0.5 + 0.5
				image.set_pixel(x, y, Color(1, 1, 1, clampf(pow(fall, 1.6) * (0.45 + n * 0.8), 0.0, 1.0)))
		_puff = ImageTexture.create_from_image(image)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = _puff
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.render_priority = Vfx.NO_OUTLINE
	material.disable_fog = true
	material.albedo_color = HOLY_GLOW
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size_to
	quad.material = material
	var mist := CPUParticles3D.new()
	mist.mesh = quad
	mist.amount = amount
	mist.lifetime = lifetime
	mist.preprocess = lifetime
	mist.position = at
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	mist.emission_ring_axis = Vector3.UP
	mist.emission_ring_radius = radius
	mist.emission_ring_inner_radius = radius * 0.3
	mist.emission_ring_height = height
	mist.direction = Vector3.UP
	mist.spread = 25.0
	mist.gravity = Vector3.ZERO
	mist.initial_velocity_min = speed_least
	mist.initial_velocity_max = speed_most
	mist.angular_velocity_min = -25.0
	mist.angular_velocity_max = 25.0
	mist.angle_min = 0.0
	mist.angle_max = 360.0
	mist.tangential_accel_min = 0.2
	mist.tangential_accel_max = 0.6
	var grow := Curve.new()
	grow.add_point(Vector2(0, size_from / size_to))
	grow.add_point(Vector2(1, 1))
	mist.scale_amount_min = 0.8
	mist.scale_amount_max = 1.2
	mist.scale_amount_curve = grow
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0))
	ramp.set_color(1, Color(1, 1, 1, 0))
	ramp.add_point(0.25, Color(1, 1, 1, alpha))
	ramp.add_point(0.65, Color(1, 1, 1, alpha * 0.7))
	mist.color_ramp = ramp
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mist.amount = Vfx.count(amount)
	_fx.add_child(mist)
	_particles.append(mist)


var _puff: ImageTexture


func lion(at: Vector3, yaw: float, height: float, color := MARBLE) -> void:
	kit.begin("lion")
	_place(at, yaw, height / 2.0)
	kit.block(Vector3(0, 0, -0.55), Vector3(0.9, 0.6, 0.9), color)
	kit.box(Vector3(0, 0.75, -0.15), Vector3(0.7, 0.6, 1.1), color, Basis(Vector3.RIGHT, -0.7))
	for side: float in [-1.0, 1.0]:
		kit.block(Vector3(side * 0.22, 0, 0.3), Vector3(0.2, 1.0, 0.22), color)
		kit.block(Vector3(side * 0.22, 0, 0.36), Vector3(0.24, 0.1, 0.32), color)
		kit.block(Vector3(side * 0.4, 0, -0.45), Vector3(0.15, 0.4, 0.7), color)
	kit.box(Vector3(0, 1.35, 0.2), Vector3(0.95, 0.95, 0.5), color, Basis(Vector3.BACK, PI / 4.0))
	kit.box(Vector3(0, 1.35, 0.18), Vector3(1.05, 0.7, 0.48), color)
	kit.box(Vector3(0, 1.35, 0.4), Vector3(0.45, 0.48, 0.4), color)
	kit.box(Vector3(0, 1.25, 0.62), Vector3(0.26, 0.2, 0.18), color)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(side * 0.13, 1.44, 0.6), Vector3(0.06, 0.05, 0.02), DARK)
	kit.beam(Vector3(0, 0.1, -1.0), Vector3(0.4, 0.05, -0.2), 0.08, color)
	kit.frame = Transform3D.IDENTITY
	kit.end()


# --- The city -----------------------------------------------------------------


func _walls() -> void:
	for i in WALL.size():
		var a: Vector2 = WALL[i]
		var b: Vector2 = WALL[(i + 1) % WALL.size()]
		var d := (b - a).normalized()
		var length := a.distance_to(b)
		# The wall's runs between its corners' towers, broken by the gates.
		var cuts: Array = [[0.0, 7.0]]
		for gate: Array in GATES:
			var g: Vector2 = gate[0]
			var t := (g - a).dot(d)
			if t > 0.0 and t < length and absf((g - a).cross(d)) < 2.0:
				cuts.append([t - 30.0, t + 30.0])
		cuts.append([length - 7.0, length])
		cuts.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
		for k in cuts.size() - 1:
			if cuts[k + 1][0] - cuts[k][1] > 2.0:
				curtain(a + d * cuts[k][1], a + d * cuts[k + 1][0], 16.0, 5.0)
		var towers := maxi(int(length / 70.0), 1)
		for t in towers:
			var along := length * t / towers
			var at := a + d * along
			var clear := true
			for gate: Array in GATES:
				if at.distance_to(gate[0]) < 45.0:
					clear = false
			if clear:
				round_tower(Vector3(at.x, 0, at.y), 7.0, 24.0)


## A great gatehouse facing +x turned by `yaw`: an arch between two
## round towers, the kingdom's arms over it, banners down its face.
func gatehouse(at: Vector3, yaw: float, lions: bool) -> void:
	kit.begin("gatehouse")
	_place(at, yaw)
	for side: float in [-1.0, 1.0]:
		kit.block(Vector3(0, 0, side * 11.0), Vector3(18, 26, 8), STONE, 0.0, true)
		for x: float in [-9.2, 9.2]:
			kit.box(Vector3(x, 13, side * 11.0), Vector3(0.6, 24, 7.2), TRIM)
	kit.block(Vector3(0, 15, 0), Vector3(18, 11, 14), STONE, 0.0, true)
	for face: float in [-1.0, 1.0]:
		for i in 7:
			var a := PI * (i + 0.5) / 7.0
			kit.box(Vector3(face * 9.25, 10.0 + sin(a) * 5.2, cos(a) * 5.2), Vector3(0.6, 1.6, 1.4), TRIM, Basis(Vector3.RIGHT, -a + PI / 2.0))
		kit.box(Vector3(face * 9.05, 12.5, 0), Vector3(0.3, 5.0, 8.5), DARK)
	for z in range(-3, 4):
		kit.box(Vector3(8.6, 13.5, z * 1.2), Vector3(0.25, 3.0, 0.25), IRON)
	kit.block(Vector3(0, 26, 0), Vector3(19, 1.2, 31), TRIM)
	for z in range(-7, 8):
		for face: float in [-1.0, 1.0]:
			kit.block(Vector3(face * 9.0, 27.2, z * 2.0), Vector3(0.8, 1.6, 1.1), STONE)
	kit.box(Vector3(9.4, 20.0, 0), Vector3(0.4, 5.0, 4.4), BANNER)
	kit.box(Vector3(9.65, 20.2, 0), Vector3(0.2, 3.0, 2.2), GOLD)
	kit.box(Vector3(9.65, 22.8, 0), Vector3(0.2, 0.5, 4.8), GOLD)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(9.4, 16, side * 11.0), Vector3(0.3, 14, 4.5), BANNER)
		kit.box(Vector3(9.6, 21, side * 11.0), Vector3(0.2, 1.6, 2.2), GOLD)
	kit.frame = Transform3D.IDENTITY
	kit.end()
	var out := Vector3(cos(yaw), 0, -sin(yaw))
	var across := Vector3(sin(yaw), 0, cos(yaw))
	for side: float in [-1.0, 1.0]:
		round_tower(at + across * side * 22.0, 10.0, 34.0, 20.0)
		if lions:
			lion(at + out * 24.0 + across * side * 12.0 + Vector3(0, 1.0, 0), yaw + PI / 2.0, 5.0)


func _kings_walk() -> void:
	var kind := 0
	for x: float in [-812.0, -828.0, -872.0, -888.0]:
		statue(Vector3(x, 0, 541), 0.0, 17.0, kind % 4)
		statue(Vector3(x, 0, 579), PI, 17.0, (kind + 1) % 4)
		kind += 2
	# Lamps down the walk.
	for x in range(-800, -905, -14):
		for z: float in [549.0, 571.0]:
			_place(Vector3(x, 0, z))
			# The same lamps as the streets', a head taller.
			_place(Vector3(x, 0, z), 0.0, 1.3)
			Buildings.draw_lamp(kit, Vector3.ZERO, "lamp_iron")
	kit.frame = Transform3D.IDENTITY
	dawnbringer(Vector3(-924, 0, 560), PI / 2.0, 24.0)


func _cathedral() -> void:
	kit.begin("cathedral")
	var base := Transform3D(Basis(), Vector3(-1000, 0, 560))
	kit.frame = base
	var owner := kit.building()
	# The nave you walk into (x along the axis, the front east at +40), its
	# aisles, transept and apse round it, a step up onto its plinth.
	kit.block(Vector3(0, -0.6, 0), Vector3(84, 0.75, 36), STONE_DARK)
	_room_walls(80.0, 18.0, 28.0, NAVE_WALL, STONE, Vector3.RIGHT, 2.4, 11.0)
	kit.block(Vector3(0, -0.05, 0), Vector3(80.0 - NAVE_WALL * 2.0, 0.15, 18.0 - NAVE_WALL * 2.0), STONE_DARK, 0.0, true)
	kit.block(Vector3(0, 27.4, 0), Vector3(80, 0.6, 18.6), TRIM)
	Buildings.roof(kit, 28.0, 80.0, 18.0, 13.0, SLATE, STONE, false, TRIM, true)
	for side: float in [-1.0, 1.0]:
		kit.block(Vector3(2, 0, side * 12.5), Vector3(72, 15, 7), STONE, 0.0, true)
		kit.box(Vector3(2, 16.2, side * 12.6), Vector3(72, 0.4, 8.6), SLATE, Basis(Vector3.RIGHT, side * 0.32))
		for i in 8:
			var x := -32.0 + i * 9.2
			# Clerestory windows, glass seen from both sides, and the aisles'.
			for face: float in [9.05, 9.0 - NAVE_WALL - 0.06]:
				kit.box(Vector3(x, 22, side * face), Vector3(2.4, 7.0, 0.2), GLASS)
				kit.box(Vector3(x, 25.6, side * face), Vector3(1.6, 1.6, 0.2), GLASS, Basis(Vector3.BACK, PI / 4.0))
			kit.box(Vector3(x, 18.4, side * 9.1), Vector3(3.0, 0.3, 0.4), GOLD)
			kit.box(Vector3(x, 8, side * 16.05), Vector3(2.2, 7.0, 0.2), GLASS)
			kit.box(Vector3(x, 11.6, side * 16.05), Vector3(1.5, 1.5, 0.2), GLASS, Basis(Vector3.BACK, PI / 4.0))
			# Flying buttresses: a pier out past the aisle, an arch to the nave.
			if i < 7:
				var px := x + 4.6
				kit.block(Vector3(px, 0, side * 21.0), Vector3(2.4, 19, 2.4), STONE, 0.0, true)
				pinnacle(Vector3(px, 19, side * 21.0), 1.3, 5.0)
				kit.beam(Vector3(px, 18.5, side * 20.0), Vector3(px, 24.5, side * 9.2), 1.2, STONE)
				kit.beam(Vector3(px, 14.5, side * 20.0), Vector3(px, 16.5, side * 16.0), 1.0, STONE)
	# The transept's arms, its own gables, a gold rose at each end.
	for side: float in [-1.0, 1.0]:
		kit.block(Vector3(-14, 0, side * 18.0), Vector3(16, 28, 18), STONE, 0.0, true)
	var outer := kit.frame
	kit.frame = outer * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(-14, 0, 0))
	gable(54, 16, 28, 12)
	kit.frame = outer
	for side: float in [-1.0, 1.0]:
		kit.frame = outer * Transform3D(Basis(Vector3.RIGHT, side * PI / 2.0), Vector3(-14, 21, side * 27.1))
		kit.cylinder(Vector3.ZERO, 4.2, 0.3, GOLD, 16)
		kit.cylinder(Vector3(0, 0.1, 0), 3.6, 0.3, ROSE, 16)
		kit.frame = outer
		pinnacle(Vector3(-22, 28, side * 27.0), 1.0, 6.0)
		pinnacle(Vector3(-6, 28, side * 27.0), 1.0, 6.0)
	# The crossing's flèche.
	kit.cylinder(Vector3(-14, 36, 0), 4.0, 6.0, STONE, 8)
	kit.cylinder(Vector3(-14, 42, 0), 4.4, 20.0, SLATE, 8, 0.0)
	kit.beam(Vector3(-14, 61.5, 0), Vector3(-14, 66, 0), 0.4, GOLD)
	# The apse, behind the nave's east wall.
	kit.cylinder(Vector3(-48.5, 0, 0), 9.0, 28, STONE, 12, -1.0, true)
	kit.cylinder(Vector3(-48.5, 28, 0), 9.6, 12, SLATE, 12, 0.0)
	# The west front: two towers with spires, the great door and the rose.
	for side: float in [-1.0, 1.0]:
		var t := Vector3(46.5, 0, side * 13.0)
		kit.block(t + Vector3(0, -0.5, 0), Vector3(15, 2, 15), STONE_DARK)
		kit.block(t, Vector3(13, 46, 13), STONE, 0.0, true)
		for y: float in [15.0, 30.0, 45.0]:
			kit.block(t + Vector3(0, y, 0), Vector3(13.8, 0.8, 13.8), TRIM)
		for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
			kit.block(t + Vector3(corner.x * 6.8, 0, corner.y * 6.8), Vector3(1.6, 46, 1.6), STONE)
			pinnacle(t + Vector3(corner.x * 6.8, 46, corner.y * 6.8), 1.1, 7.0)
		for face: Vector3 in [Vector3(1, 0, 0), Vector3(0, 0, side)]:
			for y: float in [22.0, 37.0]:
				kit.box(t + face * 6.6 + Vector3(0, y, 0), Vector3(2.2, 9.0, 2.2) * (Vector3.ONE - face.abs()) + face.abs() * 0.3, GLASS)
		kit.frame = outer * Transform3D(Basis(Vector3.UP, PI / 8.0), t + Vector3(0, 46, 0))
		kit.cylinder(Vector3.ZERO, 6.2, 30, SLATE, 8, 0.0)
		kit.frame = outer
		kit.beam(t + Vector3(0, 75.5, 0), t + Vector3(0, 81, 0), 0.45, GOLD)
		kit.beam(t + Vector3(0, 79, -1.6), t + Vector3(0, 79, 1.6), 0.35, GOLD)
	# The front between the towers, the great door's way through it.
	for side: float in [-1.0, 1.0]:
		kit.block(Vector3(43.5, 0, side * 4.45), Vector3(7, 34, 4.1), STONE, 0.0, true)
	kit.block(Vector3(43.5, 11, 0), Vector3(7, 23, 4.8), STONE, 0.0, true)
	kit.frame = outer * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(44, 34, 0))
	kit.wedge(Vector3.ZERO, 13, 7, 7, STONE)
	kit.frame = outer
	pinnacle(Vector3(44, 41, 0), 0.8, 4.0)
	# The great door's frame in two orders, a pointed head over its lintel,
	# and its two leaves standing open against the way in.
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(47.1, 5.6, side * 2.75), Vector3(0.3, 11.2, 0.7), TRIM)
		kit.box(Vector3(47.2, 6.0, side * 3.7), Vector3(0.3, 12.0, 0.6), TRIM)
		kit.box(Vector3(45.0, 5.0, side * 2.2), Vector3(3.8, 10.0, 0.25), Color(0.35, 0.22, 0.12))
		kit.box(Vector3(45.0, 5.0, side * 2.05), Vector3(0.12, 9.6, 0.05), GOLD)
	kit.box(Vector3(47.1, 11.4, 0), Vector3(0.3, 0.8, 6.8), TRIM)
	kit.box(Vector3(47.1, 12.6, 0), Vector3(0.2, 4.2, 4.2), TRIM, Basis(Vector3.RIGHT, PI / 4.0))
	kit.box(Vector3(47.2, 12.6, 0), Vector3(0.2, 3.2, 3.2), ROSE, Basis(Vector3.RIGHT, PI / 4.0))
	kit.frame = outer * Transform3D(Basis(Vector3.BACK, -PI / 2.0), Vector3(47.1, 23, 0))
	kit.cylinder(Vector3.ZERO, 5.4, 0.4, GOLD, 24)
	kit.cylinder(Vector3(0, 0.1, 0), 4.8, 0.4, ROSE, 24)
	kit.cylinder(Vector3(0, 0.2, 0), 1.2, 0.4, GOLD, 12)
	for i in 12:
		var a := TAU * i / 12.0
		kit.box(Vector3(cos(a) * 2.9, 0.4, sin(a) * 2.9), Vector3(3.6, 0.2, 0.25), GOLD, Basis(Vector3.UP, -a))
	# Inside: the nave's torches and hanging lamps, the rose seen from within,
	# banners down the walls, and the dust the light shows in.
	kit.frame = outer
	kit.frame = outer * Transform3D(Basis(Vector3.BACK, -PI / 2.0), Vector3(40.0 - NAVE_WALL - 0.06, 23, 0))
	kit.cylinder(Vector3.ZERO, 4.6, 0.1, ROSE, 24)
	kit.frame = outer
	var inside_x := 40.0 - NAVE_WALL
	Buildings._room_lights(kit, 80.0, 18.0, 28.0, 1.6, NAVE_WALL, [Vector3(40, 0, 0)])
	for x in range(-30, 31, 15):
		kit.beam(Vector3(x, 27.4, 0), Vector3(x, 15.5, 0), 0.06, IRON)
		kit.cylinder(Vector3(x, 14.6, 0), 1.2, 0.5, GOLD, 8)
		kit.light(Vector3(x, 14.0, 0), Color(1.0, 0.85, 0.6), 18.0, 1.4)
	for i in 6:
		var x := -30.0 + i * 12.0
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(x + 4.6, 13.0, side * (9.0 - NAVE_WALL - 0.08)), Vector3(2.2, 6.0, 0.1), BANNER)
			kit.box(Vector3(x + 4.6, 14.6, side * (9.0 - NAVE_WALL - 0.12)), Vector3(1.0, 1.0, 0.05), GOLD)
	kit.dust(Vector3(0, 14, 0), Vector3(inside_x * 2.0, 28, 18.0 - NAVE_WALL * 2.0))
	kit.frame = Transform3D.IDENTITY
	kit.end()
	var room := { "frame": base, "door": [Vector3(40, 0, 0), Vector3.RIGHT], "x": inside_x, "z": 9.0 - NAVE_WALL,
		"yaw": 0.0, "owner": owner }
	Buildings._furnish_chapel(kit, room, { "stone": STONE_DARK })
	_add_room(room, 6.0)
	spots["ArchbishopOswinHale"] = [Vector3(-1033.5, 0.1, 560), Vector3.RIGHT]
	spots["SisterMaudeLinden"] = [Vector3(-1031.0, 0.1, 553.5), Vector3.RIGHT]
	# The Lanternbearers' trainer keeps the cathedral's lamps.
	spots["AldwinLume"] = [Vector3(-1031.0, 0.1, 566.5), Vector3.RIGHT]
	# The square's banners.
	for z: float in [540.0, 580.0]:
		for x: float in [-944.0, -906.0]:
			_place(Vector3(x, 0, z))
			kit.beam(Vector3.ZERO, Vector3(0, 12, 0), 0.35, IRON)
			kit.box(Vector3(0, 9, 0.8), Vector3(0.1, 5, 1.6), BANNER)
			kit.box(Vector3(0, 12.2, 0), Vector3(0.5, 0.5, 0.5), GOLD)
	kit.frame = Transform3D.IDENTITY

func _keep() -> void:
	kit.begin("keep_rise")
	# The rise: a terrace of stone 8 yards up, its stair down to the walk.
	kit.block(Vector3(-852, 0, 428), Vector3(96, 7.7, 174), STONE_DARK, 0.0, true)
	kit.block(Vector3(-852, 7.7, 428), Vector3(98, 0.3, 176), TRIM, 0.0, true)
	for i in 16:
		kit.block(Vector3(-850, 0, 515 + 30 - i * 2.0), Vector3(22, 0.5 * (i + 1), 2.0), STONE, 0.0, true)
	for side: float in [-1.0, 1.0]:
		kit.block(Vector3(-850 + side * 12.5, 0, 530), Vector3(3, 8.6, 30), STONE, 0.0, true)
	# Banners down the terrace's face either side of the stair.
	for x: float in [-890.0, -876.0, -824.0, -810.0]:
		kit.box(Vector3(x, 4.5, 515.2), Vector3(4, 7, 0.2), BANNER)
		kit.box(Vector3(x, 6.6, 515.35), Vector3(2, 1.4, 0.1), GOLD)
	kit.end()
	for side: float in [-1.0, 1.0]:
		plinth(Vector3(-850 + side * 14.5, 0, 549), 0.0, 4.0, 3.0)
		lion(Vector3(-850 + side * 14.5, 3.0, 549), 0.0, 6.0)
		kit.frame = Transform3D.IDENTITY
	# The inner wall round the terrace, with towers at its corners.
	var ring := [Vector2(-900, 341), Vector2(-804, 341), Vector2(-804, 515), Vector2(-838, 515)]
	for i in ring.size() - 1:
		curtain(ring[i], ring[i + 1], 18.0, 3.0)
	curtain(Vector2(-862, 515), Vector2(-900, 515), 18.0, 3.0)
	curtain(Vector2(-900, 515), Vector2(-900, 341), 18.0, 3.0)
	for corner: Vector2 in [Vector2(-900, 341), Vector2(-804, 341), Vector2(-804, 515), Vector2(-900, 515), Vector2(-862, 515), Vector2(-838, 515)]:
		round_tower(Vector3(corner.x, 8, corner.y), 5.0 if absf(corner.x + 850) < 20 else 6.0, 18.0)
	# The terrace is a walled place: in and out by the stair.
	rooms.append([-898.0, 343.0, -806.0, 513.0, Vector2(-850, 553), Vector2(-850, 508)])
	kit.begin("keep")
	var floor_y := 8.0
	# The great hall you walk into, its door to the stair: the King's throne
	# on a dais at its far end.
	var hall := Transform3D(Basis(), Vector3(-852, floor_y, 458))
	kit.frame = hall
	var owner := kit.building()
	_room_walls(34.0, 24.0, 18.0, HALL_WALL, STONE, Vector3.BACK, 2.0, 6.5)
	kit.block(Vector3(0, -0.05, 0), Vector3(34.0 - HALL_WALL * 2.0, 0.15, 24.0 - HALL_WALL * 2.0), STONE_DARK, 0.0, true)
	var outer := kit.frame
	kit.frame = outer * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO)
	Buildings.roof(kit, 18.0, 24.0, 34.0, 12.0, SLATE, STONE, false, TRIM, true)
	kit.frame = outer
	for x: float in [-11.0, -5.5, 5.5, 11.0]:
		kit.box(Vector3(x, 10, 12.05), Vector3(2.2, 9, 0.2), GLASS)
		kit.box(Vector3(x, 14.6, 12.05), Vector3(1.5, 1.5, 0.2), GLASS, Basis(Vector3.BACK, PI / 4.0))
	# The door's frame, and its leaves open against the walls inside.
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(side * 2.4, 3.4, 12.1), Vector3(0.8, 6.8, 0.4), TRIM)
		kit.box(Vector3(side * 1.9, 3.2, 12.0 - HALL_WALL - 1.0), Vector3(0.2, 6.2, 1.9), Color(0.35, 0.22, 0.12))
	kit.box(Vector3(0, 6.9, 12.1), Vector3(5.6, 0.8, 0.4), TRIM)
	for x: float in [-15.0, 15.0]:
		kit.box(Vector3(x, 11, 12.2), Vector3(3.5, 12, 0.2), BANNER)
		kit.box(Vector3(x, 15, 12.3), Vector3(2.0, 1.5, 0.1), GOLD)
	# Inside: the dais and throne, columns down both sides, banners, a rug
	# from the door to the dais, and the hall's lights.
	var back := -(12.0 - HALL_WALL)
	kit.block(Vector3(0, 0, back + 2.6), Vector3(12, 0.5, 5.2), STONE_DARK, 0.0, true)
	kit.block(Vector3(0, 0, back + 5.6), Vector3(8, 0.25, 0.9), STONE_DARK, 0.0, true)
	kit.block(Vector3(0, 0.5, back + 1.0), Vector3(2.6, 0.7, 1.6), GOLD, 0.0, true)
	kit.block(Vector3(0, 1.2, back + 0.45), Vector3(2.6, 3.4, 0.5), GOLD)
	kit.block(Vector3(0, 1.4, back + 0.75), Vector3(1.8, 2.6, 0.1), BANNER)
	for side: float in [-1.0, 1.0]:
		kit.block(Vector3(side * 1.2, 1.2, back + 1.1), Vector3(0.25, 0.8, 1.3), GOLD)
		kit.cylinder(Vector3(side * 1.25, 4.6, back + 0.45), 0.25, 0.6, GOLD, 6, 0.0)
	kit.box(Vector3(0, 9.0, back + 0.08), Vector3(5.0, 10.0, 0.1), BANNER)
	kit.box(Vector3(0, 10.0, back + 0.14), Vector3(2.4, 2.4, 0.05), GOLD)
	for x: float in [-12.0, -6.0, 0.0, 6.0, 12.0]:
		for side: float in [-1.0, 1.0]:
			kit.cylinder(Vector3(x, 0, side * 7.5), 0.7, 18.0, STONE, 10, -1.0, true)
			kit.cylinder(Vector3(x, 0, side * 7.5), 0.95, 0.5, STONE_DARK, 10)
	kit.loose(owner)
	# The rug's helper takes world places and leaves the frame at the origin.
	Buildings.rug(kit, hall * Vector3(0, 0.1, 2.5), 0.0, 3.0, 17.0, BANNER)
	kit.end()
	kit.frame = hall
	Buildings._room_lights(kit, 34.0, 24.0, 18.0, 1.2, HALL_WALL, [Vector3(0, 0, 12)])
	for x: float in [-9.0, 0.0, 9.0]:
		kit.beam(Vector3(x, 17.6, 0), Vector3(x, 10.5, 0), 0.06, IRON)
		kit.cylinder(Vector3(x, 9.6, 0), 1.1, 0.5, GOLD, 8)
		kit.light(Vector3(x, 9.0, 0), Color(1.0, 0.85, 0.6), 16.0, 1.4)
	kit.dust(Vector3(0, 9, 0), Vector3(34.0 - HALL_WALL * 2.0, 18, 24.0 - HALL_WALL * 2.0))
	kit.frame = Transform3D.IDENTITY
	_add_room({ "frame": hall, "door": [Vector3(0, 0, 12), Vector3.BACK], "x": 17.0 - HALL_WALL, "z": 12.0 - HALL_WALL }, 4.0)
	var dais := floor_y + 0.6
	spots["KingEdmundAldane"] = [Vector3(-852, dais, 458 + back + 2.4), Vector3.BACK]
	spots["StewardCorwynBask"] = [Vector3(-857.5, dais, 458 + back + 3.6), Vector3.BACK]
	spots["HeraldLisbetCrane"] = [Vector3(-846.5, dais, 458 + back + 3.6), Vector3.BACK]
	spots["RoyalGuardAmsel"] = [Vector3(-856, floor_y + 0.1, 467), Vector3.FORWARD]
	spots["RoyalGuardTrent"] = [Vector3(-848, floor_y + 0.1, 467), Vector3.FORWARD]
	# The keep, and the highest tower of the city rising from it.
	_place(Vector3(-852, floor_y, 400))
	kit.block(Vector3.ZERO, Vector3(48, 34, 40), STONE, 0.0, true)
	kit.block(Vector3(0, 33.4, 0), Vector3(49, 0.8, 41), TRIM)
	for x in range(-21, 22, 6):
		for z: float in [-20.0, 20.0]:
			kit.block(Vector3(x, 34.2, z), Vector3(1.4, 1.4, 0.8), STONE)
			kit.box(Vector3(x, 22, z * 1.003), Vector3(1.6, 5.0, 0.2), GLASS)
	kit.frame = Transform3D.IDENTITY
	kit.end()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
		round_tower(Vector3(-852 + corner.x * 24, floor_y, 400 + corner.y * 20), 5.0, 42.0, 14.0)
	kit.begin("great_tower")
	_place(Vector3(-852, floor_y + 34, 395))
	kit.block(Vector3.ZERO, Vector3(18, 32, 18), STONE, 0.0, true)
	for y: float in [12.0, 31.4]:
		kit.block(Vector3(0, y, 0), Vector3(19, 0.8, 19), TRIM)
	for face: Vector3 in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		kit.box(face * 9.05 + Vector3(0, 21, 0), (Vector3.ONE - face.abs()) * Vector3(2.4, 9, 2.4) + face.abs() * 0.3, GLASS)
		kit.box(face * 9.1 + Vector3(0, 6, 0), (Vector3.ONE - face.abs()) * Vector3(4.5, 9, 4.5) + face.abs() * 0.2, BANNER)
	kit.frame = Transform3D(Basis(Vector3.UP, PI / 4.0), Vector3(-852, floor_y + 66, 395))
	kit.cylinder(Vector3.ZERO, 13.2, 24, SLATE, 4, 0.0)
	kit.frame = Transform3D.IDENTITY
	kit.beam(Vector3(-852, floor_y + 89.5, 395), Vector3(-852, floor_y + 96, 395), 0.5, GOLD)
	kit.beam(Vector3(-852, floor_y + 94, 395), Vector3(-848, floor_y + 92, 395), 0.15, GOLD)
	kit.box(Vector3(-849.6, floor_y + 92.6, 395), Vector3(3.4, 2.0, 0.1), BANNER)
	kit.end()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
		round_tower(Vector3(-852 + corner.x * 9, floor_y + 34, 395 + corner.y * 9), 2.6, 38.0, 9.0, false)

## The Harbour, outside the west wall: quays and piers on the bay,
## warehouses and cranes along them, the Harbour Gate into the city behind,
## the breakwater with its lighthouse and the Harbour Lion.
func _harbour() -> void:
	kit.begin("harbour")
	# The breakwater, out along the bay's north side, flush with the quay.
	_strip([Vector2(-1150, 330), Vector2(-1205, 280), Vector2(-1232, 244)], 10.0, 0.0, 4.6, STONE_DARK, true)
	_strip([Vector2(-1150, 330), Vector2(-1205, 280), Vector2(-1232, 244)], 11.0, 0.15, 0.3, TRIM)
	# A harbour wall from the city's corner out to the breakwater.
	kit.end()
	curtain(Vector2(-1100, 333), Vector2(-1146, 331), 10.0, 4.0)
	round_tower(Vector3(-1150, 0, 331), 6.0, 18.0)
	kit.begin("lighthouse")
	_place(Vector3(-1236, 0, 238))
	kit.cylinder(Vector3.ZERO, 6.0, 4.0, STONE_DARK, 12, -1.0, true)
	kit.cylinder(Vector3(0, 4, 0), 4.0, 30.0, STONE, 12, 3.0, true)
	for y: float in [12.0, 22.0]:
		kit.cylinder(Vector3(0, y, 0), 3.9, 1.2, BANNER, 12)
	kit.cylinder(Vector3(0, 34, 0), 4.2, 0.8, TRIM, 12)
	kit.cylinder(Vector3(0, 34.8, 0), 2.6, 4.0, Props.LAMP_WARM, 8)
	kit.cylinder(Vector3(0, 38.8, 0), 3.4, 4.5, SLATE, 8, 0.0)
	kit.beam(Vector3(0, 43, 0), Vector3(0, 46, 0), 0.3, GOLD)
	kit.light(Vector3(0, 36.5, 0), Color(1.0, 0.85, 0.5), 30.0, 2.0)
	kit.frame = Transform3D.IDENTITY
	kit.end()
	plinth(Vector3(-1196, 0.1, 288), -2.3, 6.0, 4.0)
	lion(Vector3(-1196, 4.1, 288), -2.3, 16.0)
	kit.frame = Transform3D.IDENTITY
	# The quay along the bay, piers out into it.
	kit.begin("quays")
	var quay := [Vector2(-1152, 336), Vector2(-1160, 420), Vector2(-1190, 470), Vector2(-1205, 490)]
	_strip(quay, 8.0, 0.0, 4.6, STONE_DARK, true)
	_strip(quay, 8.6, 0.12, 0.2, TRIM)
	for start: Vector2 in [Vector2(-1155, 355), Vector2(-1158, 395), Vector2(-1168, 440), Vector2(-1192, 474)]:
		var end := start + Vector2(-34, -6)
		_strip([start, end], 4.0, -0.2, 0.5, WOOD, true)
		for k in 5:
			var p := start + (end - start) * k / 4.0
			kit.cylinder(Vector3(p.x, -4.4, p.y + 2.2), 0.35, 4.6, WOOD, 6)
			kit.cylinder(Vector3(p.x, -4.4, p.y - 2.2), 0.35, 4.6, WOOD, 6)
	kit.end()
	_ship(Vector3(-1190, SHIP_FLOAT, 374), 0.18)
	_ship(Vector3(-1215, SHIP_FLOAT, 458), 0.18, 0.75)
	# Warehouses between the quay and the wall, the gate's street clear.
	var looks := [{ "wall": STONE, "roof": SLATE, "trim": TRIM, "stone": STONE_DARK },
		{ "wall": PLASTER, "roof": TILES, "trim": Color(0.3, 0.2, 0.13), "stone": STONE_DARK, "timber": true }]
	var i := 0
	for z: float in [350.0, 371.0, 392.0, 448.0, 469.0, 490.0, 511.0, 532.0]:
		var x := -1126.0 - maxf(0.0, z - 440.0) * 0.25
		Buildings.house(kit, Vector3(x, 0, z), Vector3(19, 9 + (i % 2) * 2, 15), PI / 2.0, looks[i % 2], Vector2(0, 1), 0.0, 2, false)
		i += 1
	for z: float in [362.0, 410.0, 452.0]:
		var p := Vector2(-1150 - (z - 340) * 0.12, z)
		_place(Vector3(p.x + 2, 0.0, p.y), 0.0)
		kit.beam(Vector3.ZERO, Vector3(0, 12, 0), 0.6, WOOD)
		kit.beam(Vector3(0, 11.5, 0), Vector3(-9, 13, 0), 0.5, WOOD)
		kit.beam(Vector3(-9, 13, 0), Vector3(-9, 7, 0), 0.06, IRON)
		kit.block(Vector3(-9, 5.5, 0), Vector3(1.6, 1.5, 1.6), WOOD)
	kit.frame = Transform3D.IDENTITY
	for at: Vector3 in [Vector3(-1140, 0.0, 345), Vector3(-1145, 0.0, 433), Vector3(-1166, 0.0, 462)]:
		_place(at)
		for k in 3:
			kit.block(Vector3(k * 1.3, 0, 0), Vector3(1.1, 1.1, 1.1), WOOD)
		kit.cylinder(Vector3(0.6, 0, 1.6), 0.55, 1.2, Color(0.4, 0.28, 0.17), 8)
	kit.frame = Transform3D.IDENTITY


## How far below the streets the moored ships sit (the sea is 1.6 below).
static var SHIP_FLOAT := -1.9


## A three-masted ship, scenery, its bow along +x.
func _ship(at: Vector3, yaw: float, scale := 1.0) -> void:
	kit.begin("ship")
	_place(at, yaw, scale)
	var hull := Color(0.36, 0.24, 0.15)
	kit.block(Vector3(0, -1.5, 0), Vector3(30, 5, 8), hull)
	kit.block(Vector3(0, 3.5, 0), Vector3(30, 0.4, 8.4), Color(0.5, 0.36, 0.22))
	var outer := kit.frame
	kit.frame = outer * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(15, -1.5, 0))
	kit.wedge(Vector3.ZERO, 8, 5, 0.1, hull)
	kit.frame = outer
	kit.box(Vector3(17.5, 1.0, 0), Vector3(6.5, 5, 0.1), hull, Basis(Vector3.UP, 0.0))
	kit.beam(Vector3(15, 3, 0), Vector3(23, 7, 0), 0.4, hull)
	kit.block(Vector3(-11, 3.5, 0), Vector3(8, 4, 8.4), hull)
	kit.block(Vector3(-11, 7.5, 0), Vector3(8.4, 0.3, 8.8), GOLD)
	kit.box(Vector3(-15.1, 5.5, 0), Vector3(0.2, 2.4, 6), GLASS)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0, 1.5, side * 4.05), Vector3(30, 0.4, 0.15), GOLD)
	for mast: Vector2 in [Vector2(8, 22), Vector2(-1, 26), Vector2(-9, 20)]:
		kit.beam(Vector3(mast.x, 3.5, 0), Vector3(mast.x, 3.5 + mast.y, 0), 0.5, hull)
		for k in 2:
			var y := 3.5 + mast.y * (0.42 + k * 0.33)
			var w := 12.0 - k * 4.0
			kit.beam(Vector3(mast.x, y + 3.0, -w / 2.0), Vector3(mast.x, y + 3.0, w / 2.0), 0.25, hull)
			kit.box(Vector3(mast.x + 0.4, y, 0), Vector3(0.15, 6.0, w), MARBLE, Basis(Vector3.BACK, 0.06))
		kit.box(Vector3(mast.x, 3.5 + mast.y + 1.0, 0.0), Vector3(0.1, 1.2, 2.5), BANNER)
	kit.frame = Transform3D.IDENTITY
	kit.end()


# --- The town: buildings along the streets -----------------------------------

var _footprints: Array[PackedVector2Array] = []
var _inside: PackedVector2Array


## A building's footprint: `middle`, turned by `yaw` (as the kit's frames
## turn), `size` its width (local x) and depth (local z).
func _footprint(middle: Vector2, yaw: float, size: Vector2, grow := 0.0) -> PackedVector2Array:
	var x := Vector2(cos(yaw), -sin(yaw))
	var z := Vector2(sin(yaw), cos(yaw))
	var hx := size.x / 2.0 + grow
	var hz := size.y / 2.0 + grow
	return PackedVector2Array([middle - x * hx - z * hz, middle + x * hx - z * hz, middle + x * hx + z * hz, middle - x * hx + z * hz])


func _distance_to_polygon(a: Vector2, b: Vector2, poly: PackedVector2Array) -> float:
	if Geometry2D.is_point_in_polygon(a, poly) or Geometry2D.is_point_in_polygon(b, poly):
		return 0.0
	var best := INF
	for i in poly.size():
		var c := poly[i]
		var d := poly[(i + 1) % poly.size()]
		if Geometry2D.segment_intersects_segment(a, b, c, d) != null:
			return 0.0
		best = minf(best, Geometry2D.get_closest_point_to_segment(c, a, b).distance_to(c))
		best = minf(best, Geometry2D.get_closest_point_to_segment(a, c, d).distance_to(a))
		best = minf(best, Geometry2D.get_closest_point_to_segment(b, c, d).distance_to(b))
	return best


## Whether a footprint is free: inside the walls with room to walk along
## them, off every street, square, the canal and the keep-clear places, and
## not on another building.
func _fits(poly: PackedVector2Array) -> bool:
	for p in poly:
		if not Geometry2D.is_point_in_polygon(p, _inside):
			return false
		for rect: Rect2 in KEEP_CLEAR:
			if rect.has_point(p):
				return false
	for rect: Rect2 in KEEP_CLEAR:
		if Geometry2D.is_point_in_polygon(rect.get_center(), poly):
			return false
	for gate: Array in GATES:
		for p in poly:
			if p.distance_to(gate[0]) < 34.0:
				return false
	for street: Array in STREETS:
		var points: Array = street[0]
		for i in points.size() - 1:
			if _distance_to_polygon(points[i], points[i + 1], poly) < street[1] / 2.0 + 0.4:
				return false
	for i in RIVER.size() - 1:
		if _distance_to_polygon(RIVER[i], RIVER[i + 1], poly) < 7.5:
			return false
	for square: Array in SQUARES:
		for p in poly:
			if p.distance_to(square[0]) < square[1] + 3.5:
				return false
	for other in _footprints:
		if not Geometry2D.intersect_polygons(poly, other).is_empty():
			return false
	return true


func _town() -> void:
	_inside = Geometry2D.offset_polygon(PackedVector2Array(WALL), -9.0)[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var looks := [
		{ "wall": PLASTER, "roof": SLATE, "trim": Color(0.3, 0.2, 0.13), "stone": STONE_DARK, "timber": true, "shutter": BANNER },
		{ "wall": STONE, "roof": SLATE, "trim": TRIM, "stone": STONE_DARK, "shutter": BANNER },
		{ "wall": PLASTER, "roof": TILES, "trim": Color(0.3, 0.2, 0.13), "stone": STONE_DARK, "timber": true },
		{ "wall": Color(0.82, 0.76, 0.62), "roof": SLATE, "trim": Color(0.28, 0.19, 0.12), "stone": STONE_DARK, "timber": true },
		{ "wall": STONE, "roof": TILES, "trim": TRIM, "stone": STONE_DARK },
	]
	# Along every street, both sides: frontages of uneven width, set back
	# unevenly and turned a little off the street, with alleys and gaps.
	for street: Array in STREETS:
		var points: Array = street[0]
		var half: float = street[1] / 2.0
		for side: float in [-1.0, 1.0]:
			for i in points.size() - 1:
				var a: Vector2 = points[i]
				var b: Vector2 = points[i + 1]
				var along := (b - a).normalized()
				var out := Vector2(-along.y, along.x) * side
				var length := a.distance_to(b)
				var t := rng.randf_range(0.0, 4.0)
				while t < length:
					var width := rng.randf_range(7.0, 14.0)
					if rng.randf() < 0.12:
						t += rng.randf_range(3.0, 6.0)
						continue
					var depth := rng.randf_range(8.0, 13.0)
					var back := rng.randf_range(0.6, 2.5)
					var yaw := atan2(-out.x, -out.y) + rng.randf_range(-0.12, 0.12)
					var middle := a + along * (t + width / 2.0) + out * (half + back + depth / 2.0)
					var height := rng.randf_range(6.5, 11.0)
					var placed := false
					for shrink in 5:
						var size := Vector2(width * (1.0 - shrink * 0.12), depth * (1.0 - shrink * 0.1))
						var at := a + along * (t + size.x / 2.0) + out * (half + back + size.y / 2.0)
						if _try_building(at, yaw, size, height, looks[rng.randi() % looks.size()], rng.randf() < 0.6):
							placed = true
							width = size.x
							break
					t += width + rng.randf_range(0.2, 1.6) if placed else 2.0
	# Then the blocks' insides: back houses, sheds and workshops at odd
	# angles wherever they still fit.
	for k in 9000:
		var p := Vector2(rng.randf_range(-1095, -795), rng.randf_range(335, 705))
		var big := k < 4000
		var size := Vector2(rng.randf_range(7.0, 12.0), rng.randf_range(7.0, 11.0)) if big else Vector2(rng.randf_range(4.5, 8.0), rng.randf_range(4.5, 7.5))
		_try_building(p, rng.randf_range(-PI, PI), size, rng.randf_range(5.0, 8.5), looks[rng.randi() % looks.size()], rng.randf() < 0.4)
	# A well in each little square.
	for square: Array in SQUARES:
		if square[1] > 0.0:
			Buildings.well(kit, Vector3(square[0].x, 0.07, square[0].y), STONE_DARK, WOOD, SLATE)


func _try_building(middle: Vector2, yaw: float, size: Vector2, height: float, look: Dictionary, chimney: bool) -> bool:
	var poly := _footprint(middle, yaw, size, 0.4)
	if not _fits(poly):
		return false
	_footprints.append(poly)
	Buildings.house(kit, Vector3(middle.x, 0, middle.y), Vector3(size.x, height, size.y), yaw, look, Vector2(0, 1), 0.0, 2 if height > 7.5 else 1, chimney)
	return true


# --- The Magisters' Quarter ---------------------------------------------------


## The quarter's fountain and statues: [where, how far hedges and trees keep off].
const GARDEN_PIECES := [[Vector2(-884, 621), 9.5], [Vector2(-834, 619), 4.5], [Vector2(-900, 672), 4.5]]


func _clear_of_pieces(p: Vector2, extra := 0.0) -> bool:
	for piece: Array in GARDEN_PIECES:
		if p.distance_to(piece[0]) < piece[1] + extra:
			return false
	return true


func _magisters_quarter() -> void:
	kit.begin("gardens")
	var r := MAGES
	# Lawns on both banks, gravel walks, the canal's own bridge.
	_flat([r.position + Vector2(0, 0), Vector2(r.end.x, r.position.y), Vector2(r.end.x, 634), Vector2(r.position.x, 634)], 0.05, GRASS)
	_flat([Vector2(r.position.x, 649), Vector2(r.end.x, 649), r.end, Vector2(r.position.x, r.end.y)], 0.05, GRASS)
	var walks := [
		[Vector2(-855, 609), Vector2(-858, 641), Vector2(-850, 656), Vector2(-842, 659)],
		[Vector2(-912, 629), Vector2(-880, 631), Vector2(-858, 632), Vector2(-797, 630)],
		[Vector2(-912, 655), Vector2(-870, 654), Vector2(-858, 650), Vector2(-797, 654)],
		[Vector2(-905, 612), Vector2(-891, 617)],
		[Vector2(-820, 609), Vector2(-812, 630)],
		[Vector2(-905, 690), Vector2(-870, 686), Vector2(-858, 676)],
	]
	for walk: Array in walks:
		_strip(walk, 3.2, 0.08, 0.05, GRAVEL)
	kit.cylinder(Vector3(SPIRE.x, 0.06, SPIRE.y), 22.0, 0.04, GRAVEL, 24)
	# A pool with a fountain, beds of flowers, hedges along the walks.
	kit.cylinder(Vector3(-884, 0.06, 621), 8.5, 0.04, GRAVEL, 20)
	_strip([Vector2(-884, 621), Vector2(-884, 631)], 3.2, 0.08, 0.05, GRAVEL)
	kit.cylinder(Vector3(-884, 0, 621), 6.0, 0.7, STONE_DARK, 16)
	kit.cylinder(Vector3(-884, 0, 621), 5.4, 0.62, WATER, 16)
	kit.cylinder(Vector3(-884, 0, 621), 0.8, 3.0, STONE, 8, 0.4)
	kit.cylinder(Vector3(-884, 3.0, 621), 1.6, 0.3, STONE, 10)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var flowers := [Color(0.85, 0.25, 0.3), Color(0.95, 0.8, 0.3), Color(0.6, 0.4, 0.9), Color(0.95, 0.95, 0.9)]
	for w in walks.size():
		var walk: Array = walks[w]
		for i in walk.size() - 1:
			var a: Vector2 = walk[i]
			var b: Vector2 = walk[i + 1]
			var along := (b - a).normalized()
			var side := Vector2(-along.y, along.x)
			var length := a.distance_to(b)
			var t := 2.0
			var count := 0
			while t < length - 2.0:
				count += 1
				# An opening in the row every fifth hedge, onto the lawn.
				if count % 5 == 0:
					t += 4.2
					continue
				for sgn: float in [-1.0, 1.0]:
					var p := a + along * t + side * sgn * 2.6
					if _near_line(p, RIVER, 7.0) or p.distance_to(SPIRE) < 23.0 or not r.grow(-1.0).has_point(p) or not _clear_of_pieces(p):
						continue
					# Never across another walk, where walks meet or cross.
					var across := false
					for other in walks.size():
						if other != w and _near_line(p, walks[other], 4.2):
							across = true
					if across or p.distance_to(Vector2(-884, 621)) < 11.5:
						continue
					kit.frame = Transform3D(Basis(Vector3.UP, atan2(-along.y, along.x)), Vector3(p.x, 0, p.y))
					if rng.randf() < 0.3:
						kit.block(Vector3.ZERO, Vector3(3.2, 0.5, 1.4), Color(0.35, 0.25, 0.15))
						for k in 4:
							kit.block(Vector3(-1.2 + k * 0.8, 0.5, rng.randf_range(-0.4, 0.4)), Vector3(0.5, 0.35, 0.5), flowers[rng.randi() % flowers.size()])
					else:
						kit.block(Vector3.ZERO, Vector3(3.6, 1.1, 1.1), HEDGE)
				t += 4.2
	kit.frame = Transform3D.IDENTITY
	# A low wall with railings round the quarter's town sides, gates on the walks.
	for run: Array in [[Vector2(-913, 613), Vector2(-910, 613)], [Vector2(-900, 613), Vector2(-866, 613)], [Vector2(-850, 612), Vector2(-826, 612)], [Vector2(-814, 611), Vector2(-797, 611)],
			[Vector2(-913, 613), Vector2(-913, 625)], [Vector2(-913, 659), Vector2(-913, 686)], [Vector2(-913, 694), Vector2(-913, 704)]]:
		var a: Vector2 = run[0]
		var b: Vector2 = run[1]
		var d := b - a
		kit.frame = Transform3D(Basis(Vector3.UP, atan2(-d.y, d.x)), Vector3((a.x + b.x) / 2.0, 0, (a.y + b.y) / 2.0))
		kit.block(Vector3.ZERO, Vector3(d.length(), 0.9, 0.7), STONE, 0.0, true)
		kit.block(Vector3(0, 0.9, 0), Vector3(d.length(), 0.12, 0.8), TRIM)
		for k in int(d.length() / 0.8):
			kit.beam(Vector3(-d.length() / 2.0 + 0.4 + k * 0.8, 1.0, 0), Vector3(-d.length() / 2.0 + 0.4 + k * 0.8, 2.4, 0), 0.07, IRON)
		kit.beam(Vector3(-d.length() / 2.0, 2.35, 0), Vector3(d.length() / 2.0, 2.35, 0), 0.09, IRON)
	kit.frame = Transform3D.IDENTITY
	kit.end()
	# Benches, a magister's statue, trees and bushes on the lawns.
	statue(Vector3(-834, 0, 619), PI * 0.75, 7.0, 2)
	statue(Vector3(-900, 0, 672), PI * 0.5, 7.0, 3)
	var spots := 0
	for k in 400:
		var p := Vector2(rng.randf_range(r.position.x + 3, r.end.x - 3), rng.randf_range(r.position.y + 3, r.end.y - 3))
		if _near_line(p, RIVER, 9.0) or p.distance_to(SPIRE) < 24.0 or not _clear_of_pieces(p, 4.5) or p.distance_to(GARDEN_VIEW) < 8.0:
			continue
		var clear := true
		for walk: Array in walks:
			if _near_line(p, walk, 5.0):
				clear = false
		for t: Array in _taken:
			if p.distance_to(t[0]) < t[1] + 4.0:
				clear = false
		if not clear:
			continue
		_taken.append([p, 3.5])
		var tree := MeshInstance3D.new()
		tree.mesh = Nature.tree("oak", k) if spots % 3 != 2 else Nature.bush_mesh(k)
		tree.position = Vector3(p.x, 0, p.y)
		tree.rotation.y = rng.randf() * TAU
		tree.scale = Vector3.ONE * (rng.randf_range(0.8, 1.15) if spots % 3 != 2 else rng.randf_range(1.2, 1.8))
		_fx.add_child(tree)
		spots += 1
		if spots >= 26:
			break
	_planting(walks, rng)
	spire(Vector3(SPIRE.x, 0, SPIRE.y), -PI / 2.0 + 0.35)
	arcane_effects(Vector3(SPIRE.x, 0, SPIRE.y), 85.5)


## Where the gardens' planting already stands: [middle, radius].
var _taken: Array = []


## Whether a spot on the lawns is free for planting `radius` across: off the
## walks, the canal, the fountain's and the Spire's gravel, the statues and
## whatever is planted already.
func _lawn_free(p: Vector2, radius: float, walks: Array) -> bool:
	if not MAGES.grow(-1.5 - radius).has_point(p) or _near_line(p, RIVER, 7.5 + radius):
		return false
	# Room round the garden view's camera.
	if p.distance_to(GARDEN_VIEW) < 5.0 + radius:
		return false
	if p.distance_to(Vector2(-884, 621)) < 8.8 + radius or p.distance_to(SPIRE) < 22.3 + radius or not _clear_of_pieces(p, radius):
		return false
	if _near_line(p, [Vector2(-884, 621), Vector2(-884, 631)], 1.8 + radius):
		return false
	for walk: Array in walks:
		if _near_line(p, walk, 1.9 + radius):
			return false
	for t: Array in _taken:
		if p.distance_to(t[0]) < t[1] + radius:
			return false
	return true


## The gardens' smaller planting: flower beds round the fountain and the
## Spire, clipped topiaries flanking the Spire's steps and the fountain's
## path, drifts of flowers and clumps of shrubs over the lawns, and shrubs
## along the railings.
func _planting(walks: Array, rng: RandomNumberGenerator) -> void:
	var kinds := ["Mageblossom", "Crownblood", "Violet Lotus", "Meadow Blossom", "Emberbloom", "Frostnip", "Wild Ironbloom", "Pale Sageleaf"]
	var flowers: Array[Transform3D] = []
	var by_kind := {}
	for kind: String in kinds:
		by_kind[kind] = [] as Array[Transform3D]
	var soil := Color(0.3, 0.2, 0.13)
	kit.begin("planting")
	# Beds in rings round the fountain and the Spire, cut by the paths.
	for ring: Array in [[Vector2(-884, 621), 9.0, 11.0, 26], [SPIRE, 22.6, 25.0, 60]]:
		var middle: Vector2 = ring[0]
		var inner: float = ring[1]
		var outer: float = ring[2]
		var steps: int = ring[3]
		for i in steps:
			var a := TAU * (i + 0.5) / steps
			var p := middle + Vector2(cos(a), sin(a)) * (inner + outer) / 2.0
			var blocked := false
			for walk: Array in walks:
				if _near_line(p, walk, 3.2):
					blocked = true
			if _near_line(p, [Vector2(-884, 621), Vector2(-884, 631)], 3.0) or _near_line(p, RIVER, 7.0) or not MAGES.grow(-1.0).has_point(p):
				blocked = true
			# The Spire's steps.
			if middle == SPIRE and absf(wrapf(a - atan2(-cos(-PI / 2.0 + 0.35), sin(-PI / 2.0 + 0.35)) , -PI, PI)) < 0.3:
				blocked = true
			if blocked:
				continue
			var length := TAU * (inner + outer) / 2.0 / steps + 0.05
			kit.box(Vector3(p.x, 0.15, p.y), Vector3(length, 0.3, outer - inner), soil, Basis(Vector3.UP, -a + PI / 2.0))
			var kind: String = kinds[(i / 3 + (0 if middle == SPIRE else 4)) % kinds.size()]
			for k in 3:
				var q := p + Vector2(cos(a), sin(a)) * rng.randf_range(-0.6, 0.6) + Vector2(-sin(a), cos(a)) * rng.randf_range(-length / 2.5, length / 2.5)
				by_kind[kind].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(1.6, 2.1)), Vector3(q.x, 0.3, q.y)))
	# Topiaries: clipped cones and balls on pots, in pairs either side of the
	# Spire's steps and the fountain's path, and down the walk to the Spire.
	var door_dir := Vector2(sin(-PI / 2.0 + 0.35), -cos(-PI / 2.0 + 0.35))
	# Cones by the Spire's steps; balls where the walk from the town comes in
	# and either side of the walk along the south bank.
	var pairs := [[SPIRE + door_dir * 23.8, door_dir], [Vector2(-855.5, 617), Vector2(0, 1)], [Vector2(-830, 659.5), Vector2(1, 0)], [Vector2(-893, 659.5), Vector2(1, 0)]]
	for pair: Array in pairs:
		var at: Vector2 = pair[0]
		var along: Vector2 = pair[1]
		var side := Vector2(-along.y, along.x)
		for sgn: float in [-1.0, 1.0]:
			var p := at + side * sgn * 3.1
			if not MAGES.has_point(p) or _near_line(p, RIVER, 8.0):
				continue
			_taken.append([p, 1.4])
			kit.cylinder(Vector3(p.x, 0, p.y), 0.75, 0.8, STONE, 8, 0.9)
			if pair == pairs[0]:
				kit.cylinder(Vector3(p.x, 0.8, p.y), 0.25, 0.5, WOOD, 6)
				kit.cylinder(Vector3(p.x, 1.2, p.y), 1.15, 3.4, HEDGE, 10, 0.0)
			else:
				kit.cylinder(Vector3(p.x, 0.8, p.y), 0.2, 1.0, WOOD, 6)
				kit.cylinder(Vector3(p.x, 1.6, p.y), 0.9, 0.5, HEDGE, 10, 1.2)
				kit.cylinder(Vector3(p.x, 2.1, p.y), 1.2, 0.8, HEDGE, 10, 0.9)
				kit.cylinder(Vector3(p.x, 2.9, p.y), 0.9, 0.5, HEDGE, 10, 0.2)
	kit.end()
	# Drifts of flowers over the lawns, one kind to a drift.
	for k in 70:
		var p := Vector2(rng.randf_range(MAGES.position.x, MAGES.end.x), rng.randf_range(MAGES.position.y, MAGES.end.y))
		if not _lawn_free(p, 2.2, walks):
			continue
		_taken.append([p, 1.6])
		var kind: String = kinds[rng.randi() % kinds.size()]
		for n in rng.randi_range(6, 12):
			var q := p + Vector2(rng.randf_range(-2.0, 2.0), rng.randf_range(-1.6, 1.6))
			by_kind[kind].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(1.4, 2.0)), Vector3(q.x, 0.05, q.y)))
	# Clumps of shrubs on the lawns, and a row along the railings' insides.
	var shrubs: Array[Vector2] = []
	for k in 160:
		var p := Vector2(rng.randf_range(MAGES.position.x, MAGES.end.x), rng.randf_range(MAGES.position.y, MAGES.end.y))
		if _lawn_free(p, 1.4, walks):
			_taken.append([p, 1.2])
			shrubs.append(p)
			for n in rng.randi_range(0, 2):
				var q := p + Vector2(rng.randf_range(-2.2, 2.2), rng.randf_range(-2.2, 2.2))
				if _lawn_free(q, 1.0, walks):
					_taken.append([q, 1.0])
					shrubs.append(q)
	for x in range(-909, -796, 4):
		var p := Vector2(x + rng.randf_range(-0.8, 0.8), 616.0)
		if _lawn_free(p, 1.0, walks):
			_taken.append([p, 1.0])
			shrubs.append(p)
	for z in range(663, 704, 4):
		var p := Vector2(-909.5, z + rng.randf_range(-0.8, 0.8))
		if _lawn_free(p, 1.0, walks):
			_taken.append([p, 1.0])
			shrubs.append(p)
	var variants := [Nature.bush_mesh(11), Nature.bush_mesh(23), Nature.bush_mesh(37)]
	var lists := [[] as Array[Transform3D], [] as Array[Transform3D], [] as Array[Transform3D]]
	for i in shrubs.size():
		var p := shrubs[i]
		lists[i % 3].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.9, 1.4)), Vector3(p.x, 0, p.y)))
	for i in 3:
		if not lists[i].is_empty():
			Nature.scatter(_fx, variants[i], lists[i])
	var count := 0
	for kind: String in kinds:
		if not by_kind[kind].is_empty():
			Nature.scatter(_fx, Nature.node_mesh(kind, "herb"), by_kind[kind])
			count += by_kind[kind].size()


## The Starward Spire: a great round tower of the magisters you walk into,
## its door turned by `yaw` (local -z out): five floors round a stair that
## winds up a central column through each floor's well, windows all round,
## a balcony, and above it a violet spire with a crystal in gold rings.
func spire(at: Vector3, yaw: float) -> void:
	kit.begin("spire")
	_place(at, yaw)
	const R := 11.0
	const THICK := 1.4
	const FLOOR := 9.0
	const FLOORS := 5
	const SIDES := 20
	# The plinth and steps up to the door.
	kit.cylinder(Vector3(0, 0, 0), R + 5.0, 1.0, STONE_DARK, 20, -1.0, true)
	_ring(1.0, R - 0.2, R + 3.0, 0.5, TRIM, SIDES)
	for k in 3:
		kit.block(Vector3(0, 0, -(R + 5.6 + k * 0.9)), Vector3(7 - k * 0.6, 1.0 - k * 0.33, 1.0), STONE_DARK, 0.0, true)
	# The walls, a segment at a time: the door's gap on the ground floor,
	# a tall window in every other segment above it.
	for f in FLOORS:
		var y0 := 1.5 + f * FLOOR
		for i in SIDES:
			var a := TAU * (i + 0.5) / SIDES
			var mid := Vector3(sin(a), 0, -cos(a)) * (R - THICK / 2.0)
			var width := TAU * R / SIDES + 0.15
			var turn := Basis(Vector3.UP, -a)
			if f == 0 and (i == 0 or i == SIDES - 1):
				# The doorway: an arch over a gap two segments wide.
				kit.box(mid + Vector3(0, 7.2, 0), Vector3(width, 3.6, THICK), STONE, turn, true)
				continue
			if f > 0 and i % 2 == 1:
				kit.box(mid + Vector3(0, y0 + 1.0, 0), Vector3(width, 2.0, THICK), STONE, turn, true)
				kit.box(mid + Vector3(0, y0 + 7.0, 0), Vector3(width, 4.0, THICK), STONE, turn, true)
				kit.pane(mid + Vector3(0, y0 + 3.5, 0), Vector3(width, 3.0, 0.08), turn, GLASS)
				kit.box(mid + Vector3(0, y0 + 2.05, 0) + Vector3(sin(a), 0, -cos(a)) * 0.6, Vector3(width, 0.15, 0.6), GOLD, turn)
				continue
			kit.box(mid + Vector3(0, y0 + FLOOR / 2.0, 0), Vector3(width, FLOOR, THICK), STONE, turn, true)
		for i in SIDES:
			var a := TAU * (i + 0.5) / SIDES
			kit.box(Vector3(sin(a), 0, -cos(a)) * (R + 0.1) + Vector3(0, y0 + FLOOR - 0.1, 0), Vector3(TAU * (R + 0.4) / SIDES + 0.1, 0.6, 0.6), TRIM, Basis(Vector3.UP, -a))
	# The door's frame and its doors standing open.
	kit.box(Vector3(0, 3.0, -R - 0.1), Vector3(0.6, 6.0, 0.5), GOLD, Basis(), false)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(side * 2.4, 3.0, -R + 0.2), Vector3(0.5, 6.0, 0.8), TRIM)
		kit.box(Vector3(side * 2.9, 2.6, -R - 1.3), Vector3(0.2, 5.2, 2.0), Color(0.35, 0.22, 0.12), Basis(Vector3.UP, side * 0.25))
	kit.box(Vector3(0, 6.2, -R - 0.15), Vector3(5.6, 0.6, 0.8), TRIM)
	# Floors round a central well, and the stair winding up the column.
	kit.cylinder(Vector3(0, 1.0, 0), R - THICK + 0.05, 0.5, Color(0.45, 0.31, 0.2), SIDES, -1.0, true)
	kit.cylinder(Vector3(0, 1.0, 0), 1.6, FLOOR * FLOORS + 1.0, STONE, 10, -1.0, true)
	for f in range(1, FLOORS):
		var y := 1.5 + f * FLOOR
		for i in SIDES:
			var a := TAU * (i + 0.5) / SIDES
			var mid := Vector3(sin(a), 0, -cos(a)) * ((R - THICK + 4.6) / 2.0)
			kit.box(mid + Vector3(0, y - 0.25, 0), Vector3(TAU * (R - THICK) / SIDES + 0.2, 0.5, R - THICK - 4.6), Color(0.45, 0.31, 0.2), Basis(Vector3.UP, -a), true)
		# A rail round the well, a rug, a lamp.
		for i in 12:
			var a := TAU * i / 12.0
			kit.beam(Vector3(sin(a), 0, -cos(a)) * 4.7 + Vector3(0, y, 0), Vector3(sin(a), 0, -cos(a)) * 4.7 + Vector3(0, y + 1.1, 0), 0.1, GOLD)
		kit.light(Vector3(0, y + 6.0, 6.5), Color(0.8, 0.65, 1.0), 12.0, 0.9)
		kit.light(Vector3(0, y + 6.0, -6.5), Color(1.0, 0.85, 0.6), 14.0, 1.0)
		for i in 3:
			var a := TAU * i / 3.0 + 0.6
			_bookcase(Vector3(sin(a), 0, -cos(a)) * (R - THICK - 0.6) + Vector3(0, y, 0), a)
	kit.light(Vector3(0, 6.0, 5.0), Color(1.0, 0.85, 0.6), 14.0, 1.2)
	for i in 5:
		var a := TAU * i / 5.0 + 1.0
		_bookcase(Vector3(sin(a), 0, -cos(a)) * (R - THICK - 0.6) + Vector3(0, 1.5, 0), a)
	# Its air, all the floors up: dim, with the sun slanting in.
	kit.dust(Vector3(0, 1.5 + FLOOR * FLOORS / 2.0, 0), Vector3((R - THICK) * 2.0, FLOOR * FLOORS, (R - THICK) * 2.0), true)
	var steps := int(FLOOR / 0.5) * (FLOORS - 1)
	for k in steps:
		var a := k * TAU / 18.0
		var y := 1.5 + (k + 1) * 0.5
		kit.box(Vector3(sin(a), 0, -cos(a)) * 3.1 + Vector3(0, y - 0.25, 0), Vector3(1.3, 0.5, 3.0), STONE_DARK, Basis(Vector3.UP, -a), true)
	# Buttresses round the foot.
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		if absf(wrapf(a, -PI, PI)) < 0.5:
			continue
		var out := Vector3(sin(a), 0, -cos(a))
		kit.box(out * (R + 1.2) + Vector3(0, 7.0, 0), Vector3(1.6, 14, 2.4), STONE, Basis(Vector3.UP, -a), true)
		pinnacle(out * (R + 1.2) + Vector3(0, 14, 0), 1.0, 4.0)
	# The balcony at the third floor.
	var top_walls := 1.5 + FLOOR * FLOORS
	var balcony := 1.5 + FLOOR * 3
	_ring(balcony - 0.6, R - 0.2, R + 2.6, 0.6, TRIM, SIDES)
	for i in 40:
		var a := TAU * i / 40.0
		kit.box(Vector3(sin(a), 0, -cos(a)) * (R + 2.4) + Vector3(0, balcony + 0.5, 0), Vector3(0.25, 1.0, 0.25), STONE)
	_ring(balcony + 1.0, R + 2.2, R + 2.6, 0.25, TRIM, SIDES)
	# The crown: corbels, merlons, then the narrower spire.
	kit.cylinder(Vector3(0, top_walls, 0), R + 1.2, 1.2, TRIM, SIDES)
	for i in 16:
		var a := TAU * i / 16.0
		kit.box(Vector3(sin(a), 0, -cos(a)) * (R + 0.6) + Vector3(0, top_walls + 1.9, 0), Vector3(1.4, 1.4, 0.8), STONE, Basis(Vector3.UP, -a))
	kit.cylinder(Vector3(0, top_walls, 0), R - 0.5, 0.4, STONE_DARK, SIDES)
	kit.cylinder(Vector3(0, top_walls, 0), 7.0, 12.0, STONE, 16, -1.0, true)
	for i in 8:
		var a := TAU * i / 8.0
		kit.box(Vector3(sin(a), 0, -cos(a)) * 7.0 + Vector3(0, top_walls + 7.0, 0), Vector3(1.2, 4.0, 0.3), CRYSTAL, Basis(Vector3.UP, -a))
	kit.cylinder(Vector3(0, top_walls + 12.0, 0), 8.0, 1.0, TRIM, 16)
	kit.cylinder(Vector3(0, top_walls + 13.0, 0), 8.2, 18.0, ARCANE, 16, 0.0)
	kit.beam(Vector3(0, top_walls + 30.5, 0), Vector3(0, top_walls + 34.0, 0), 0.35, GOLD)
	# The crystal, floating over the point, inside two tilted gold rings.
	var crystal := top_walls + 39.0
	kit.cylinder(Vector3(0, crystal, 0), 1.6, 3.2, CRYSTAL, 6, 0.0)
	var outer := kit.frame
	kit.frame = outer * Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, crystal, 0))
	kit.cylinder(Vector3.ZERO, 1.6, 2.6, CRYSTAL, 6, 0.0)
	kit.frame = outer
	for tilt: Vector2 in [Vector2(0.5, 0.0), Vector2(-0.4, 1.2)]:
		var ring := Basis(Vector3.UP, tilt.y) * Basis(Vector3.RIGHT, tilt.x)
		for i in 24:
			var a := TAU * i / 24.0
			var p := ring * (Vector3(cos(a), 0, sin(a)) * 4.2)
			kit.box(p + Vector3(0, crystal, 0), Vector3(1.15, 0.2, 0.2), GOLD, ring * Basis(Vector3.UP, -a + PI / 2.0))
	kit.light(Vector3(0, crystal, 0), CRYSTAL, 30.0, 3.0)
	# Two slim turrets bound to its sides.
	for side: float in [-1.0, 1.0]:
		var t := Vector3(side * (R + 1.8), 0, 3.0)
		kit.cylinder(t, 2.6, top_walls - 6.0, STONE, 10, -1.0, true)
		kit.cylinder(t + Vector3(0, top_walls - 6.0, 0), 3.0, 0.8, TRIM, 10)
		kit.cylinder(t + Vector3(0, top_walls - 5.2, 0), 3.0, 9.0, ARCANE, 10, 0.0)
		kit.beam(t + Vector3(0, top_walls + 3.6, 0), t + Vector3(0, top_walls + 5.5, 0), 0.2, GOLD)
	# Banners of the magisters: violet with gold.
	for side: float in [-1.0, 1.0]:
		var a := side * 0.42
		var out := Vector3(sin(a), 0, -cos(a))
		kit.box(out * (R + 0.15) + Vector3(0, 16.0, 0), Vector3(3.2, 9.0, 0.2), ARCANE, Basis(Vector3.UP, -a))
		kit.box(out * (R + 0.25) + Vector3(0, 18.0, 0), Vector3(1.6, 1.6, 0.1), GOLD, Basis(Vector3.UP, -a + PI / 4.0) if false else Basis(Vector3.UP, -a))
	kit.frame = Transform3D.IDENTITY
	kit.end()


## A flat ring round the spire from `inner` to `outer`, `height` thick.
func _ring(y: float, inner: float, outer: float, height: float, color: Color, sides: int) -> void:
	for i in sides:
		var a := TAU * (i + 0.5) / sides
		var mid := (inner + outer) / 2.0
		kit.box(Vector3(sin(a), 0, -cos(a)) * mid + Vector3(0, y + height / 2.0, 0), Vector3(TAU * outer / sides + 0.05, height, outer - inner), color, Basis(Vector3.UP, -a))


## Shelves of books against the spire's wall, facing in.
func _bookcase(at: Vector3, a: float) -> void:
	var turn := Basis(Vector3.UP, -a)
	kit.box(at + Vector3(0, 1.6, 0), Vector3(3.0, 3.2, 0.7), Color(0.38, 0.25, 0.15), turn, true)
	var inward := Vector3(-sin(a), 0, cos(a))
	var books := [Color(0.55, 0.2, 0.2), Color(0.2, 0.3, 0.55), Color(0.3, 0.45, 0.25), Color(0.6, 0.5, 0.25)]
	for shelf in 3:
		kit.box(at + inward * 0.2 + Vector3(0, 0.55 + shelf * 0.95, 0), Vector3(2.7, 0.6, 0.4), books[shelf % books.size()], turn)


func _near_river(p: Vector2, distance: float) -> bool:
	return _near_line(p, RIVER, distance)


func _near_line(p: Vector2, line: Array, distance: float) -> bool:
	for i in line.size() - 1:
		if Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1]).distance_to(p) < distance:
			return true
	return false


# --- Halls, shops and the people in them -------------------------------------

## The thickness of the cathedral's nave walls and the keep hall's.
static var NAVE_WALL := 1.5
static var HALL_WALL := 1.2
## How far the halls of trainers and shops may be from where they're wanted.
static var HALL_REACH := 70.0

const HALL_LOOK := { "wall": STONE, "roof": SLATE, "trim": TRIM, "stone": STONE_DARK, "shutter": BANNER, "cloth": BANNER }
const TIMBER_LOOK := { "wall": PLASTER, "roof": SLATE, "trim": Color(0.3, 0.2, 0.13), "stone": STONE_DARK, "timber": true, "shutter": BANNER, "cloth": BANNER }
const CRYPT_LOOK := { "wall": STONE_DARK, "roof": Color(0.2, 0.22, 0.3), "trim": Color(0.3, 0.3, 0.32), "stone": Color(0.4, 0.4, 0.42), "shutter": DARK, "cloth": Color(0.25, 0.2, 0.35) }


## Walls round a big room (the nave, the great hall), `thick` thick, solid
## but for one doorway in the middle of the wall facing `door_out`.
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


## A room bots walk in and out of by its door (Zone.enclosures).
func _add_room(room: Dictionary, margin: float) -> void:
	var frame: Transform3D = room.frame
	var hx: float = room.x
	var hz: float = room.z
	var least := Vector2(INF, INF)
	var most := Vector2(-INF, -INF)
	for corner: Vector3 in [Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz), Vector3(hx, 0, hz), Vector3(-hx, 0, hz)]:
		var p := frame * corner
		least = Vector2(minf(least.x, p.x), minf(least.y, p.z))
		most = Vector2(maxf(most.x, p.x), maxf(most.y, p.z))
	var door: Vector3 = frame * (room.door[0] as Vector3)
	var out: Vector3 = frame.basis * (room.door[1] as Vector3)
	rooms.append([least.x, least.y, most.x, most.y, Vector2(door.x + out.x * margin, door.z + out.z * margin),
		Vector2(door.x - out.x * 2.5, door.z - out.z * 2.5)])


## A walk-in hall on the street frontage nearest `near` where it fits.
## Returns its room (Buildings.house), or {} when there's no room for it.
func _hall(near: Vector2, size: Vector2, height: float, look: Dictionary, storeys := 1) -> Dictionary:
	var best: Array = []
	var best_distance := HALL_REACH
	for street: Array in STREETS:
		var points: Array = street[0]
		var half: float = street[1] / 2.0
		for side: float in [-1.0, 1.0]:
			for i in points.size() - 1:
				var a: Vector2 = points[i]
				var b: Vector2 = points[i + 1]
				var along := (b - a).normalized()
				var out := Vector2(-along.y, along.x) * side
				var length := a.distance_to(b)
				var t := 0.0
				while t <= length:
					var middle := a + along * t + out * (half + 1.2 + size.y / 2.0)
					var d := middle.distance_to(near)
					if d < best_distance:
						var yaw := atan2(-out.x, -out.y)
						var poly := _footprint(middle, yaw, size, 0.4)
						if _fits(poly):
							best = [middle, yaw, poly]
							best_distance = d
					t += 1.5
	if best.is_empty():
		push_warning("Aldgate: no room for a hall near %s" % near)
		return {}
	return _hall_at(best[0], best[1], size, height, look, storeys)


## A walk-in hall at `middle`, facing `yaw` (its door on the +z front).
func _hall_at(middle: Vector2, yaw: float, size: Vector2, height: float, look: Dictionary, storeys := 1) -> Dictionary:
	_footprints.append(_footprint(middle, yaw, size, 0.4))
	var room := Buildings.house(kit, Vector3(middle.x, 0, middle.y), Vector3(size.x, height, size.y), yaw, look, Vector2(0, 1), 0.0, storeys, true, true)
	_add_room(room, 3.0)
	return room


## A spot in a room `back` yards from its back wall and `across` yards to
## the side, facing the door: [point, facing].
func _in_room(room: Dictionary, back := 1.5, across := 0.0) -> Array:
	var frame: Transform3D = room.frame
	var door: Vector3 = room.door[0]
	var out: Vector3 = room.door[1]
	var deep: float = (room.z if absf(out.z) > 0.5 else room.x) * 2.0
	var side := Vector3(absf(out.z), 0, absf(out.x))
	var local := door - out * (deep + Buildings.WALL_THICK - back) + side * across
	local.y = 0.1
	return [frame * local, frame.basis * out]


## A shop's counter across its back, the keeper's spot behind it, shelves
## and crates.
func _shop(room: Dictionary, wares: Color) -> Array:
	var frame: Transform3D = room.frame
	var out: Vector3 = room.door[1]
	var keeper := _in_room(room, 0.9)
	var counter := _in_room(room, 2.0)
	kit.loose(room.owner)
	Buildings.counter(kit, counter[0], room.yaw + atan2(out.x, out.z), 3.2, Buildings.FLOOR, TRIM)
	for across: float in [-2.2, 2.2]:
		var shelf := _in_room(room, 0.3, across)
		Buildings.shelf(kit, shelf[0], room.yaw + atan2(out.x, out.z) + PI, Buildings.FLOOR)
	var crate := _in_room(room, 4.5, 2.4)
	Buildings.crate(kit, crate[0], 0.8, WOOD, wares, 0.3)
	kit.end()
	return keeper


## The halls, shops and inn the city's people work in, and where each of
## them stands (spots), before the houses fill the rest.
func _named_buildings() -> void:
	# The Gilded Gull, on the street to the Harbour Gate.
	var inn := _hall_at(Vector2(-1043, 494), atan2(-0.66, -0.75) + PI, Vector2(20, 12), 7.5, TIMBER_LOOK, 2)
	var inn_spots := Buildings.furnish(kit, inn, "inn", TIMBER_LOOK)
	spots["MartaGull"] = [inn_spots.keeper, (inn.frame as Transform3D).basis * (inn.door[1] as Vector3)]
	# The class trainers' halls in the Old Town: the Hall of Edges, the Mews
	# and the Lamplit Crypt.
	var edges := _hall(Vector2(-985, 420), Vector2(16, 11), 7.0, HALL_LOOK)
	if not edges.is_empty():
		Buildings.furnish(kit, edges, "hall", HALL_LOOK)
		spots["SerAlysHardwin"] = _in_room(edges, 1.6)
	var mews := _hall(Vector2(-1050, 400), Vector2(13, 10), 6.5, TIMBER_LOOK)
	if not mews.is_empty():
		_perches(mews)
		spots["WystanHawke"] = _in_room(mews, 1.6)
	var crypt := _hall(Vector2(-962, 440), Vector2(13, 10), 6.0, CRYPT_LOOK)
	if not crypt.is_empty():
		_crypt_inside(crypt)
		spots["MorrowQuell"] = _in_room(crypt, 1.6)
	# The Trade Row, down the Kings' Walk's south side.
	var shops := [
		["HugoLarch", Vector2(-808, 592), Color(0.55, 0.4, 0.2), "MabelCorrick"],
		["OsricMallory", Vector2(-832, 592), Color(0.5, 0.5, 0.55), ""],
		["TobiasWren", Vector2(-850, 592), Color(0.6, 0.6, 0.62), ""],
		["RowenaThatch", Vector2(-870, 592), Color(0.5, 0.25, 0.45), ""],
	]
	for shop: Array in shops:
		var room := _hall(shop[1], Vector2(10, 9), 6.0, HALL_LOOK if shops.find(shop) % 2 == 0 else TIMBER_LOOK, 2)
		if room.is_empty():
			continue
		spots[shop[0]] = _shop(room, shop[2])
		if shop[3] != "":
			spots[shop[3]] = _in_room(room, 1.2, 2.6)
	var masters := _hall(Vector2(-888, 594), Vector2(12, 10), 6.5, HALL_LOOK)
	if not masters.is_empty():
		_weapon_racks(masters)
		spots["AldricVane"] = _in_room(masters, 1.6)
	# Crafters' Lane, at the Lower Town's west end: the profession trainers'
	# hall, the forge outside its door.
	var crafters := _hall(Vector2(-1055, 662), Vector2(18, 11), 6.5, TIMBER_LOOK, 2)
	if not crafters.is_empty():
		Buildings.furnish(kit, crafters, "hall", TIMBER_LOOK)
		spots["MirabelSedge"] = _in_room(crafters, 1.4, -5.0)
		spots["BramIronside"] = _in_room(crafters, 1.4, 0.0)
		spots["HalBrack"] = _in_room(crafters, 1.4, 5.0)
		var frame: Transform3D = crafters.frame
		var out: Vector3 = frame.basis * (crafters.door[1] as Vector3)
		var across := Vector3(-out.z, 0, out.x)
		forge_at = frame * (crafters.door[0] as Vector3) + out * 5.0 + across * 7.0
		forge_facing = atan2(-out.x, -out.z)
	# The Starward Spire's ground floor: the Enchanting trainer and supplies.
	var turn := Basis(Vector3.UP, -PI / 2.0 + 0.35)
	var spire_at := Vector3(SPIRE.x, 0, SPIRE.y)
	spots["MagisterElowenFairfax"] = [spire_at + turn * Vector3(-3.0, 1.5, 6.5), turn * Vector3.FORWARD]
	spots["CorinVell"] = [spire_at + turn * Vector3(3.0, 1.5, 6.5), turn * Vector3.FORWARD]
	# Out in the city: the gate's captain and guards, the keep's stair,
	# the squares, the Harbour Gate and the quay.
	spots["CaptainRolandAshe"] = [Vector3(-806, 0.1, 544), Vector3.RIGHT]
	spots["GuardEmmetFrost"] = [Vector3(-802, 0.1, 549), Vector3.RIGHT]
	spots["GuardJossLark"] = [Vector3(-802, 0.1, 571), Vector3.RIGHT]
	spots["GuardWillaReed"] = [Vector3(-856, 0.1, 555), Vector3.BACK]
	spots["GuardPerrinMoss"] = [Vector3(-844, 0.1, 555), Vector3.BACK]
	spots["GuardHettyCole"] = [Vector3(-990, 0.1, 500), Vector3.LEFT]
	spots["GuardAlbanReeve"] = [Vector3(-925, 0.1, 614), Vector3.FORWARD]
	spots["GuardMilesBrook"] = [Vector3(-1088, 0.1, 410), Vector3.LEFT]
	spots["HarbourmasterWennaPike"] = [Vector3(-1140, 0.1, 398), Vector3.LEFT]
	spots["DockhandTomSaltry"] = [Vector3(-1146, 0.1, 368), Vector3.LEFT]


## The Mews: perches along the walls and a loft's straw.
func _perches(room: Dictionary) -> void:
	kit.loose(room.owner)
	var frame: Transform3D = room.frame
	var hx: float = room.x
	var hz: float = room.z
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var x := -hx + 1.5 + i * (hx * 2.0 - 3.0) / 3.0
			var at := frame * Vector3(x, 0, side * (hz - 0.5))
			kit.frame = Transform3D(frame.basis, at)
			kit.beam(Vector3(0, 0, 0), Vector3(0, 1.8, 0), 0.12, WOOD)
			kit.box(Vector3(0, 1.85, 0), Vector3(1.2, 0.12, 0.12), WOOD)
			kit.frame = Transform3D.IDENTITY
	Buildings.rug(kit, frame * Vector3(0, 0.1, 0), room.yaw, hx * 1.4, hz * 1.2, Color(0.75, 0.65, 0.35))
	kit.end()


## The Lamplit Crypt: stone tombs in rows and lamps.
func _crypt_inside(room: Dictionary) -> void:
	kit.loose(room.owner)
	var frame: Transform3D = room.frame
	var hx: float = room.x
	for i in 3:
		var x := -hx * 0.6 + i * hx * 0.6
		kit.frame = Transform3D(frame.basis, frame * Vector3(x, 0.1, 0))
		kit.block(Vector3.ZERO, Vector3(1.0, 0.8, 2.2), Color(0.4, 0.4, 0.42), 0.0, true)
		kit.block(Vector3(0, 0.8, 0), Vector3(1.1, 0.12, 2.3), Color(0.5, 0.5, 0.52))
		kit.light(Vector3(0, 1.4, 0), Color(0.75, 0.7, 1.0), 6.0, 0.6)
		kit.frame = Transform3D.IDENTITY
	kit.end()


## The weapon master's hall: racks of weapons along the walls.
func _weapon_racks(room: Dictionary) -> void:
	kit.loose(room.owner)
	var frame: Transform3D = room.frame
	var hx: float = room.x
	var hz: float = room.z
	for side: float in [-1.0, 1.0]:
		kit.frame = Transform3D(frame.basis, frame * Vector3(0, 0.1, side * (hz - 0.4)))
		kit.block(Vector3.ZERO, Vector3(hx * 1.2, 0.2, 0.5), WOOD)
		kit.block(Vector3(0, 1.6, 0), Vector3(hx * 1.2, 0.15, 0.5), WOOD)
		for i in 7:
			var x := -hx * 0.55 + i * hx * 1.1 / 6.0
			kit.box(Vector3(x, 1.0, 0), Vector3(0.12, 1.8, 0.05), Color(0.7, 0.7, 0.72))
			kit.box(Vector3(x, 1.5, 0), Vector3(0.5, 0.08, 0.1), GOLD)
		kit.frame = Transform3D.IDENTITY
	kit.end()


## The bridges: three over the canal, the moat's before the Gate of Kings.
## Their decks stand a hand over the streets, so they're walked onto.
func _bridges() -> void:
	kit.begin("bridges", "bridges")
	for x: float in [-930.0, -1040.0, -860.0]:
		var z := 641.0
		_place(Vector3(x, 0, z))
		kit.block(Vector3(0, -0.8, 0), Vector3(10, 0.92, 16), STONE_DARK, 0.0, true)
		for side: float in [-1.0, 1.0]:
			kit.block(Vector3(side * 4.6, 0.12, 0), Vector3(0.7, 1.1, 16), TRIM, 0.0, true)
	_place(Vector3(-776, 0, 560))
	kit.block(Vector3(0, -0.8, 0), Vector3(18, 0.92, 16), STONE_DARK, 0.0, true)
	for side: float in [-1.0, 1.0]:
		kit.block(Vector3(0, 0.12, side * 7.6), Vector3(18, 1.1, 0.8), TRIM, 0.0, true)
		for x: float in [-8.0, 8.0]:
			kit.block(Vector3(x, 0.12, side * 7.6), Vector3(1.2, 3.0, 1.2), STONE, 0.0, true)
			kit.box(Vector3(x, 3.7, side * 7.6), Vector3(0.6, 0.6, 0.6), GOLD)
	kit.frame = Transform3D.IDENTITY
	# The canal's stone banks through the city and out to the bay, and the
	# moat's.
	var canal: Array = RIVER.slice(3)
	for side: float in [-1.0, 1.0]:
		_strip(_offset_line(canal, side * 6.4), 1.4, 0.15, 3.35, STONE_DARK, true)
		_strip(_offset_line([Vector2(-776, 345), Vector2(-776, 551)], side * 6.6), 1.2, 0.15, 3.35, STONE_DARK, true)
		_strip(_offset_line([Vector2(-776, 569), Vector2(-776, 705)], side * 6.6), 1.2, 0.15, 3.35, STONE_DARK, true)
	kit.end()


## A line moved `by` yards to its left (right when negative).
static func _offset_line(line: Array, by: float) -> Array:
	var out: Array = []
	for i in line.size():
		var a: Vector2 = line[maxi(i - 1, 0)]
		var b: Vector2 = line[mini(i + 1, line.size() - 1)]
		var along := (b - a).normalized()
		out.append((line[i] as Vector2) + Vector2(-along.y, along.x) * by)
	return out
