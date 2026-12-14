class_name Props
extends RefCounted
## Simple low-poly building blocks for levels until there are real models:
## colored boxes, roofs, trees and rocks, with collision on the world layer.

static var _materials: Dictionary
## Colors drawn with a painted texture instead (use_texture): color ->
## [texture key, yards it spans].
static var _textured: Dictionary = {}
## The painted textures' average colors, which a block's color is tinted
## against.
const TEXTURE_AVERAGES := {
	"stone_wall": Color(0.6, 0.58, 0.54), "roof_tiles": Color(0.5, 0.21, 0.15),
	"planks": Color(0.43, 0.3, 0.19), "rock": Color(0.42, 0.4, 0.37),
	"thatch": Color(0.62, 0.48, 0.24), "plaster": Color(0.83, 0.79, 0.69),
	"slate_snow": Color(0.3, 0.32, 0.38), "snow_rock": Color(0.46, 0.46, 0.5),
	"hide": Color(0.62, 0.48, 0.32), "bark": Color(0.4, 0.27, 0.17), "red_rock": Color(0.58, 0.32, 0.22),
	"slate": Color(0.28, 0.3, 0.36),
}
const TEXTURED_SHADER := preload("res://shaders/textured_prop.gdshader")


## Blocks of this color are drawn with a painted texture (tools/textures)
## spanning `size` yards, tinted toward the color (shaders/textured_prop).
static func use_texture(color: Color, key: String, size: float) -> void:
	_textured[color] = [key, size]


## How strongly windows glow, as if lit from behind: the same for every window
## in the world, read live (set_window_glow, for a day and night cycle).
static var WINDOW_GLOW := 0.2
## The colour windows glow by day: daylight on glass.
static var window_glow_color := Color(0.62, 0.78, 0.95)
## How strongly windows glow at night, lit from inside.
static var NIGHT_WINDOW_GLOW := 1.5
const NIGHT_WINDOW := Color(1.0, 0.68, 0.3)
## How strongly they glow at night seen from inside: the night sky in them.
static var NIGHT_WINDOW_INSIDE := 0.3
const NIGHT_WINDOW_SKY := Color(0.2, 0.3, 0.6)
## How lit up windows are for the hour (DayCycle's lamps), 0 by day, and how far
## the camera is indoors, 0 to 1: main.gd keeps them.
static var lamps := 0.0
static var inside := 0.0
## The colours glass is drawn with: plain windows' and Aldgate's blue, each
## with how it looks and the tint its glow takes.
const GLASS := Color(0.09, 0.1, 0.13)
const BLUE_GLASS := Color(0.3, 0.42, 0.75)
const GLASS_LOOKS := {
	GLASS: [Color(0.3, 0.37, 0.45), Color(1.0, 1.0, 1.0)],
	BLUE_GLASS: [Color(0.2, 0.3, 0.62), Color(0.5, 0.7, 1.2)],
	# Street lamps' glass, with the colour it burns in once they're lit.
	LAMP_WARM: [Color(0.42, 0.34, 0.22), Color(1.0, 0.62, 0.24)],
	LAMP_PALE: [Color(0.4, 0.46, 0.34), Color(0.72, 0.95, 0.42)],
	LAMP_VIOLET: [Color(0.46, 0.42, 0.58), Color(0.72, 0.55, 1.0)],
}
const LAMP_WARM := Color(0.52, 0.45, 0.31)
const LAMP_PALE := Color(0.41, 0.47, 0.33)
const LAMP_VIOLET := Color(0.47, 0.41, 0.59)
## The colour the cathedral's blue glass glows in by night.
const NIGHT_BLUE_GLASS := Color(0.12, 0.3, 0.95)
## How strongly lit street lamps' glass glows.
static var LAMP_GLOW := 1.7
static var _glass := {}
static var _glow_shown := []


## The glass a colour stands for (a hair off for colours saved by Blender),
## or null if it's no window's.
static func glass(color: Color) -> StandardMaterial3D:
	for known: Color in GLASS_LOOKS:
		if absf(known.r - color.r) + absf(known.g - color.g) + absf(known.b - color.b) < 0.0005:
			if not _glass.has(known):
				var made := StandardMaterial3D.new()
				made.albedo_color = GLASS_LOOKS[known][0]
				made.roughness = 1.0
				made.emission_enabled = true
				_glass[known] = made
				_light_glass()
			return _glass[known]
	return null


## Sets how strongly and in what colour every window glows.
static func set_window_glow(strength: float, color := window_glow_color) -> void:
	WINDOW_GLOW = strength
	window_glow_color = color
	update_windows()


## Puts a changed glow on the windows (main.gd, a few times a second, for the
## Tuning tab).
static func update_windows() -> void:
	if _glow_shown != [WINDOW_GLOW, window_glow_color, NIGHT_WINDOW_GLOW, NIGHT_WINDOW_INSIDE, LAMP_GLOW, lamps, inside]:
		_light_glass()


static func _light_glass() -> void:
	_glow_shown = [WINDOW_GLOW, window_glow_color, NIGHT_WINDOW_GLOW, NIGHT_WINDOW_INSIDE, LAMP_GLOW, lamps, inside]
	var color := window_glow_color.lerp(NIGHT_WINDOW.lerp(NIGHT_WINDOW_SKY, inside), lamps)
	var strength := lerpf(WINDOW_GLOW, lerpf(NIGHT_WINDOW_GLOW, NIGHT_WINDOW_INSIDE, inside), lamps)
	for known: Color in _glass:
		var made: StandardMaterial3D = _glass[known]
		if known in [LAMP_WARM, LAMP_PALE, LAMP_VIOLET]:
			made.emission = GLASS_LOOKS[known][1]
			made.emission_energy_multiplier = LAMP_GLOW * lamps
			continue
		made.emission = color * (GLASS_LOOKS[known][1] as Color)
		made.emission_energy_multiplier = strength
		# Blue glass stays blue by night, where warm light would turn it white.
		if known == BLUE_GLASS:
			made.emission = made.emission.lerp(NIGHT_BLUE_GLASS, lamps * (1.0 - inside))


static func material(color: Color) -> Material:
	var pane := glass(color) if not _materials.has(color) else null
	if pane != null:
		_materials[color] = pane
	if not _materials.has(color):
		if _textured.has(color):
			var key: String = _textured[color][0]
			var average: Color = TEXTURE_AVERAGES.get(key, Color(0.5, 0.5, 0.5))
			var textured := ShaderMaterial.new()
			textured.shader = TEXTURED_SHADER
			textured.set_shader_parameter("albedo_tex", load("res://assets/textures/%s.png" % key))
			textured.set_shader_parameter("texture_size", _textured[color][1])
			textured.set_shader_parameter("tint", Vector3(color.r / average.r, color.g / average.g, color.b / average.b))
			_materials[color] = textured
		else:
			var made := StandardMaterial3D.new()
			made.albedo_color = color
			_materials[color] = made
	return _materials[color]


## A solid box with collision. `at` is the center of its base.
static func box(parent: Node3D, at: Vector3, size: Vector3, color: Color, yaw := 0.0, solid := true) -> Node3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _solid(parent, at, yaw, mesh, color, _box_shape(size) if solid else null, size.y / 2.0)


## A gable roof: a prism whose ridge runs along x.
static func roof(parent: Node3D, at: Vector3, size: Vector3, color: Color, yaw := 0.0) -> Node3D:
	var mesh := PrismMesh.new()
	mesh.size = Vector3(size.z, size.y, size.x)
	var node := _solid(parent, at, yaw, mesh, color, null, size.y / 2.0)
	node.get_child(0).rotation.y = PI / 2
	return node


static func cylinder(parent: Node3D, at: Vector3, radius: float, height: float, color: Color, solid := true, top_radius := -1.0) -> Node3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = radius if top_radius < 0.0 else top_radius
	mesh.height = height
	mesh.radial_segments = 8
	var shape: Shape3D = null
	if solid:
		var cylinder_shape := CylinderShape3D.new()
		cylinder_shape.radius = radius
		cylinder_shape.height = height
		shape = cylinder_shape
	return _solid(parent, at, 0.0, mesh, color, shape, height / 2.0)


static func _box_shape(size: Vector3) -> BoxShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	return shape


static func _solid(parent: Node3D, at: Vector3, yaw: float, mesh: Mesh, color: Color, shape: Shape3D, lift: float) -> Node3D:
	var node: Node3D = StaticBody3D.new() if shape else Node3D.new()
	node.position = at
	node.rotation.y = yaw
	# Movable in the zone editor (Zone.move_props).
	node.set_meta("prop", mesh.get_class().trim_suffix("Mesh").to_lower())
	var view := MeshInstance3D.new()
	view.mesh = mesh
	view.material_override = material(color)
	view.position.y = lift
	node.add_child(view)
	if shape:
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.position.y = lift
		node.add_child(collision)
	parent.add_child(node)
	return node


## Many copies of one mesh, drawn in a single call.
static func scatter(parent: Node3D, mesh: Mesh, color: Color, transforms: Array[Transform3D]) -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for i in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])
	if Nature.keep_transforms:
		multimesh.set_meta("transforms", Array(transforms))
	var view := MultiMeshInstance3D.new()
	view.multimesh = multimesh
	view.material_override = material(color)
	parent.add_child(view)


static func cone(radius: float, height: float, segments := 7) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	return mesh


static func blob(radius: float, segments := 7, rings := 4) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = segments
	mesh.rings = rings
	return mesh
