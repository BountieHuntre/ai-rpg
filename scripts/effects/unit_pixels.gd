class_name UnitPixels
extends Node
## Draws every character, creature and pet in pixels of its own, all the same
## size in yards, so one far off is made of as many as one close by and they
## only look smaller. The character shader draws a few screen pixels of each of
## a unit's own pixels (its `pixel_grid`, set here every frame);
## UnitPixelsEffect, on the game camera, spreads them over their block
## after the sky, and lays a thin outline round the unit.

## Pixels a character has to a yard of its height (a Human stands about 2
## yards): fewer is chunkier. 0 draws them as the rest of the world is.
static var PIXELS_PER_YARD := 48.0
## How dark the lines are round characters and where one part of them is in
## front of another, in their own pixels, 0 to 1 (the world's are 0.4).
static var LINE_STRENGTH := 0.4
## How far behind, in yards, the next pixel has to be for a line.
static var LINE_STEP := 0.1
## How wide the soft outline outside characters is, as a part of one of their
## pixels, 1 at most (never thinner than a screen pixel). 0 for none.
static var OUTLINE_WIDTH := 0.3
## How strongly the soft outline covers what's behind it, 0 to 1. 0 for none.
static var OUTLINE_STRENGTH := 0.0
## How much the outline fades toward its outer edge, 0 to 1.
static var OUTLINE_SOFTNESS := 0.6
## How light the outline is: 0 black, 1 white.
static var OUTLINE_SHADE := 0.02
## A unit whose own pixels would be smaller than this many screen pixels is
## drawn as the rest of the world is. 0 for none: however far off, they're
## drawn this way, in screen pixels once theirs would be smaller.
static var LEAST_BLOCK := 0.0
## Seconds between looks at which units are near enough.
static var LOOK_EVERY := 0.1
## How far from its feet a unit at its normal size may reach, in yards, held
## weapons and all.
static var REACH := 3.0

## Units drawn this way at once at most: their numbers, and each one's eyes'
## (MOST more), go in 7 bits, between the roughness 3 the outlines look for
## and the world's 0.9.
const MOST := 52
const FIRST_NUMBER := 8

var _camera: Camera3D
var _effect := UnitPixelsEffect.new()
## When to look next (ticks, so it goes on while the game is paused), and the
## pixel size the last look was for.
var _look_at := 0
var _looked_for := -1.0
## The models drawn in their own pixels: model -> its number.
var _numbers: Dictionary = {}
var _free: Array[int] = []


func setup(camera: Camera3D) -> void:
	_camera = camera
	for i in range(MOST - 1, -1, -1):
		_free.append(FIRST_NUMBER + i)
	if camera.compositor == null:
		camera.compositor = Compositor.new()
	# First, so the names (NameDepthEffect) see units' own pixels too.
	var effects: Array[CompositorEffect] = [_effect]
	effects.append_array(camera.compositor.compositor_effects)
	camera.compositor.compositor_effects = effects
	RenderingServer.frame_pre_draw.connect(_place)


func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_place):
		RenderingServer.frame_pre_draw.disconnect(_place)


## Which models are drawn and near enough to have pixels of their own.
func _look(per_yard: float) -> void:
	var eye := _camera.global_position
	# A block is LEAST_BLOCK screen pixels this far off.
	var reach := 0.0
	if PIXELS_PER_YARD > 0.0:
		reach = per_yard / (PIXELS_PER_YARD * LEAST_BLOCK) if LEAST_BLOCK > 0.0 else INF
	var near := []
	for model: Node3D in get_tree().get_nodes_in_group("character_models"):
		if model.is_visible_in_tree() and model.get_viewport() == _camera.get_viewport():
			var away := model.global_position.distance_squared_to(eye)
			if away < reach * reach:
				near.append([away, model])
	if near.size() > MOST:
		near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		near.resize(MOST)
	var kept := {}
	for entry: Array in near:
		kept[entry[1]] = true
	for model: Variant in _numbers.keys():
		if not is_instance_valid(model) or not kept.has(model):
			_free.append(_numbers[model])
			_numbers.erase(model)
			if is_instance_valid(model):
				model.set_pixel_grid(Vector4.ZERO)
	for model: Node3D in kept:
		if not _numbers.has(model):
			_numbers[model] = _free.pop_back()


## Each unit's grid for this frame, held to where it's drawn.
func _place() -> void:
	if not is_instance_valid(_camera) or not _camera.is_inside_tree():
		return
	var size := Vector2((_camera.get_viewport() as SubViewport).size)
	# Screen pixels a yard covers, a yard away.
	var per_yard := size.y / (2.0 * tan(deg_to_rad(_camera.fov) / 2.0))
	var now := Time.get_ticks_msec()
	if now >= _look_at or _looked_for != PIXELS_PER_YARD:
		_look_at = now + int(LOOK_EVERY * 1000.0)
		_looked_for = PIXELS_PER_YARD
		_look(per_yard)
	var data := PackedFloat32Array()
	var grids := PackedFloat32Array()
	grids.resize(UnitPixelsEffect.NUMBERS * 4)
	if PIXELS_PER_YARD > 0.0:
		var view := _camera.get_global_transform_interpolated().affine_inverse()
		for model: Variant in _numbers:
			if not is_instance_valid(model) or not model.is_inside_tree():
				continue
			var place: Transform3D = model.get_global_transform_interpolated()
			var at := view * place.origin
			var depth := maxf(-at.z, 0.5)
			var scale := per_yard / depth
			# Whole screen pixels, so units are drawn just the size they're laid
			# out: between two sizes they were drawn bigger, and covering what
			# showed round them smeared the grass.
			var block := maxf(roundf(scale / PIXELS_PER_YARD), 1.0)
			var grid := Vector4(size.x / 2.0 + at.x * scale, size.y / 2.0 - at.y * scale, block, _numbers[model])
			model.set_pixel_grid(grid)
			grid.x = floorf(grid.x + 0.5)
			grid.y = floorf(grid.y + 0.5)
			for i in 4:
				grids[_numbers[model] * 4 + i] = grid[i]
				grids[(_numbers[model] + MOST) * 4 + i] = grid[i]
			var reach := REACH * maxf(place.basis.get_scale().y, 1.0)
			# Wholly behind the camera: nothing of it to draw.
			if -at.z < -reach:
				continue
			# Parts nearer the camera than its feet show bigger.
			var across := reach * per_yard / maxf(depth - reach, 0.5)
			var low := Vector2(grid.x - across, grid.y - across).clamp(Vector2.ZERO, size)
			var high := Vector2(grid.x + across, grid.y + across).clamp(Vector2.ZERO, size)
			if low.x >= high.x or low.y >= high.y:
				continue
			data.append_array([grid.x, grid.y, grid.z, grid.w, low.x, low.y, high.x, high.y])
	_effect.units = data
	_effect.grids = grids
	_effect.enabled = not data.is_empty()
	_effect.lines = PackedFloat32Array([_camera.near, _camera.far, LINE_STRENGTH, LINE_STEP])
	_effect.outline = PackedFloat32Array([OUTLINE_WIDTH, OUTLINE_STRENGTH, OUTLINE_SOFTNESS, OUTLINE_SHADE])
