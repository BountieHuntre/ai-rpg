@tool
class_name ZonePlaced
extends Resource
## A building or prop added to a zone in the editor (addons/zone_editor),
## built by the zone's code helpers (Buildings, Props, Zone.place_baked) as
## the zone builds (Zone.build_placed): drawn round its own middle, then
## turned and set on the ground at `at`, its lowest corner on the ground.

## A note, shown over it in the editor.
@export var name := "":
	set(value):
		name = value
		resource_name = value
## What's built (KINDS).
@export_enum("house", "chapel", "shed", "barn", "stall", "well", "watchtower", "tower", "wall", "round_hut", "crate", "barrel",
	"tent", "box", "cylinder", "tipi_light", "tipi_dark", "log_hut", "longhouse", "totem", "bower_violet", "bower_teal",
	"long_bower", "great_tree", "moonwell_ring", "silver_gate",
	"lamp_iron", "lamp_stone", "lamp_brazier", "lamp_crooked", "lamp_moon", "lamp_totem") var kind := "house"
## Its colours and painted textures (STYLES).
@export_enum("Plaster and thatch", "Plaster and tiles", "Stone and tiles", "Stone and slates", "Dark plaster and slates",
	"Snowy slates", "Logs and hides") var style := "Plaster and thatch"
## Its middle (x, z yards).
@export var at := Vector2.ZERO
## Degrees turned (counterclockwise seen from above).
@export_range(-360.0, 360.0, 0.5) var turn := 0.0
## Length (x), height and depth (z) in yards, for the kinds that take a
## size; round ones take x as across.
@export var size := Vector3(10, 4, 7)
## How big a baked solid is drawn (tipis, bowers, the great tree...).
@export_range(0.1, 20.0, 0.05) var scale := 1.0
## A house or chapel you can walk into.
@export var hollow := false
## What a hollow house is furnished as.
@export_enum("none", "cottage", "hall", "inn") var furnish := "cottage"
## Storeys of a house (2: jettied).
@export_range(1, 2) var storeys := 1
## Yards up (or down) from where it would stand.
@export var lift := 0.0

## Kinds drawn by BuildingKit, by Props, and baked solids.
const KIT_KINDS := ["house", "chapel", "shed", "barn", "stall", "well", "watchtower", "tower", "wall", "round_hut", "crate", "barrel",
	"lamp_iron", "lamp_stone", "lamp_brazier", "lamp_crooked", "lamp_moon", "lamp_totem"]
const PROP_KINDS := ["tent", "box", "cylinder"]
## Kinds whose outline is round (size.x across).
const ROUND_KINDS := ["well", "round_hut", "barrel", "cylinder", "tipi_light", "tipi_dark", "totem", "great_tree", "moonwell_ring",
	"lamp_iron", "lamp_stone", "lamp_brazier", "lamp_crooked", "lamp_moon", "lamp_totem"]
## Each kind's size when first added.
const SIZES := {
	"house": Vector3(10, 4, 7), "chapel": Vector3(18, 6, 10), "shed": Vector3(4, 2.5, 3), "barn": Vector3(12, 5, 8),
	"stall": Vector3(4, 2.5, 2), "well": Vector3(2.5, 3, 2.5), "watchtower": Vector3(3, 8, 3), "tower": Vector3(5, 9, 5),
	"wall": Vector3(10, 4, 1), "round_hut": Vector3(8, 3, 8), "crate": Vector3(1, 1, 1), "barrel": Vector3(0.9, 1.2, 0.9),
	"tent": Vector3(4, 2.6, 3.4), "box": Vector3(1, 1, 1), "cylinder": Vector3(1, 1, 1),
	# Baked solids at scale 1 (their outline, and the ground they stand on).
	"tipi_light": Vector3(6, 6, 6), "tipi_dark": Vector3(6, 6, 6), "log_hut": Vector3(8, 5, 8), "longhouse": Vector3(10, 6, 20),
	"totem": Vector3(2, 8, 2), "bower_violet": Vector3(8, 6, 8), "bower_teal": Vector3(8, 6, 8), "long_bower": Vector3(10, 6, 18),
	"great_tree": Vector3(6, 20, 6), "moonwell_ring": Vector3(6, 1, 6), "silver_gate": Vector3(10, 8, 3),
	# Street lamps (Buildings.LAMPS).
	"lamp_iron": Vector3(0.8, 3.4, 0.8), "lamp_stone": Vector3(0.8, 3.4, 0.8), "lamp_brazier": Vector3(0.8, 3.4, 0.8), "lamp_crooked": Vector3(0.8, 3.4, 0.8), "lamp_moon": Vector3(0.8, 3.4, 0.8), "lamp_totem": Vector3(0.8, 3.4, 0.8),
}
## Each style's colours: wall, roof, trim, stone, cloth, and the painted
## texture each is drawn with (Props.use_texture), the same colours the zones
## use, so they match.
const STYLES := {
	"Plaster and thatch": { "wall": [Color(0.85, 0.8, 0.68), "plaster", 4.0], "roof": [Color(0.7, 0.58, 0.32), "thatch", 3.0],
		"trim": [Color(0.3, 0.2, 0.13), "planks", 2.0], "stone": [Color(0.45, 0.43, 0.41), "stone_wall", 4.0], "thatch": true, "timber": true },
	"Plaster and tiles": { "wall": [Color(0.85, 0.8, 0.68), "plaster", 4.0], "roof": [Color(0.5, 0.25, 0.18), "roof_tiles", 2.5],
		"trim": [Color(0.3, 0.2, 0.13), "planks", 2.0], "stone": [Color(0.45, 0.43, 0.41), "stone_wall", 4.0], "timber": true },
	"Stone and tiles": { "wall": [Color(0.66, 0.63, 0.58), "stone_wall", 4.0], "roof": [Color(0.5, 0.25, 0.18), "roof_tiles", 2.5],
		"trim": [Color(0.3, 0.2, 0.13), "planks", 2.0], "stone": [Color(0.45, 0.43, 0.41), "stone_wall", 4.0] },
	"Stone and slates": { "wall": [Color(0.55, 0.54, 0.52), "stone_wall", 4.0], "roof": [Color(0.26, 0.2, 0.28), "slate", 2.5],
		"trim": [Color(0.27, 0.21, 0.17), "planks", 2.0], "stone": [Color(0.36, 0.35, 0.35), "stone_wall", 4.0] },
	"Dark plaster and slates": { "wall": [Color(0.55, 0.53, 0.5), "plaster", 3.0], "roof": [Color(0.26, 0.2, 0.28), "slate", 2.5],
		"trim": [Color(0.27, 0.21, 0.17), "planks", 2.0], "stone": [Color(0.36, 0.35, 0.35), "stone_wall", 4.0], "timber": true },
	"Snowy slates": { "wall": [Color(0.62, 0.6, 0.56), "stone_wall", 4.0], "roof": [Color(0.3, 0.32, 0.38), "slate_snow", 2.5],
		"trim": [Color(0.4, 0.28, 0.18), "planks", 2.0], "stone": [Color(0.42, 0.41, 0.4), "stone_wall", 4.0] },
	"Logs and hides": { "wall": [Color(0.4, 0.27, 0.17), "bark", 2.0], "roof": [Color(0.62, 0.48, 0.32), "hide", 2.5],
		"trim": [Color(0.88, 0.84, 0.72), ""], "stone": [Color(0.42, 0.41, 0.4), "stone_wall", 4.0], "cloth": [Color(0.42, 0.3, 0.2), "hide", 2.5] },
}


## Its style as a Buildings look (colours, and whether thatched or
## timbered), its colours' textures set up.
func look() -> Dictionary:
	var made := {}
	var chosen: Dictionary = STYLES.get(style, STYLES["Plaster and thatch"])
	for key: String in chosen:
		var value = chosen[key]
		if value is Array:
			if value.size() > 2 and value[1] != "":
				Props.use_texture(value[0], value[1], value[2])
			made[key] = value[0]
		else:
			made[key] = value
	if not made.has("cloth"):
		made.cloth = Color(0.55, 0.22, 0.17)
	return made


## The corners of its outline round its middle, unturned (x, z).
func corners() -> Array[Vector2]:
	var half := Vector2(size.x, size.z) / 2.0 * (scale if not (kind in KIT_KINDS or kind in PROP_KINDS) else 1.0)
	return [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y)]


## Where it stands: turned about its middle and set down so its lowest
## corner is on the ground (`ground`: f(x, z)), raised by `lift`.
func place(ground: Callable) -> Transform3D:
	var basis := Basis(Vector3.UP, deg_to_rad(turn))
	var y := INF
	if ground.is_valid():
		y = float(ground.call(at.x, at.y))
		for corner in corners():
			var turned := basis * Vector3(corner.x, 0, corner.y)
			y = minf(y, float(ground.call(at.x + turned.x, at.y + turned.z)))
	return Transform3D(basis, Vector3(at.x, (0.0 if y == INF else y) + lift, at.y))


## Builds it round its middle under `holder` (in the zone, at the zone's
## origin): the zone moves it into place (Zone.building_move by its ids).
func build(holder: Node3D, zone: Node) -> void:
	var made := look()
	if kind in KIT_KINDS:
		var kit := BuildingKit.new(holder, "Buildings")
		var room := {}
		match kind:
			"house":
				room = Buildings.house(kit, Vector3.ZERO, size, 0.0, made, Vector2(0, 1), 0.0, storeys, true, hollow)
				if hollow and furnish != "none":
					Buildings.furnish(kit, room, furnish, made)
			"chapel":
				Buildings.chapel(kit, Vector3.ZERO, size, 0.0, made, Vector2(0, 1), Vector2.ZERO, 0.0, 0.0, hollow)
			"shed":
				Buildings.shed(kit, Vector3.ZERO, size, 0.0, made.trim, made.roof)
			"barn":
				Buildings.barn(kit, Vector3.ZERO, size, 0.0, made.trim, made.trim, made.roof)
			"stall":
				Buildings.stall(kit, Vector3.ZERO, 0.0, made.trim, made.trim, made.cloth, size.x)
			"well":
				Buildings.well(kit, Vector3.ZERO, made.stone, made.trim, made.roof, made.get("thatch", false))
			"watchtower":
				Buildings.watchtower(kit, Vector3.ZERO, size.y, size.x, made.trim, made.trim, made.roof)
			"tower":
				Buildings.tower(kit, Vector3.ZERO, size, made.wall, made.trim, made.roof)
			"wall":
				Buildings.wall(kit, Vector3.ZERO, size, made.wall, made.stone)
			"round_hut":
				Buildings.round_hut(kit, Vector3.ZERO, size.x / 2.0, size.y, made, Vector2(0, 1))
			"crate":
				Buildings.crate(kit, Vector3.ZERO, size.x, made.trim, made.trim)
			"barrel":
				Buildings.barrel(kit, Vector3.ZERO, size.x / 2.0, size.y, made.trim)
			_:
				Buildings.lamp(kit, Vector3.ZERO, kind)
		kit.finish()
	elif kind in PROP_KINDS:
		match kind:
			"tent":
				Props.roof(holder, Vector3.ZERO, size, made.cloth)
			"box":
				Props.box(holder, Vector3.ZERO, size, made.trim)
			"cylinder":
				Props.cylinder(holder, Vector3.ZERO, size.x / 2.0, size.y, made.stone)
	else:
		zone.place_baked(holder, kind, Transform3D(Basis().scaled(Vector3.ONE * scale), Vector3.ZERO))
