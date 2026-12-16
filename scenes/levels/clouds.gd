class_name Clouds
extends Node3D
## The sky's clouds and the shadows they throw, all from one number: how cloudy
## it is, 0 clear to 1 a storm (`cloudiness`). On its own it wanders between
## fair and partly cloudy; `hold` sets it (weather, the `clouds` command), and
## the sky, its haze, the sun and the clouds' colours all follow.
##
## The clouds are volumetric (shaders/clouds.gdshader): marched in a small view
## of their own and laid on the sky as big crisp pixels. Their shadows are cast
## by a sheet overhead only the sun's shadow map sees, so they dim sunlight and
## nothing else; past the shadow map's reach they're laid over the picture.
## The Clouds option (Performance): Off, Low, High.

## How cloudy it gets on its own: the least and the most (0 clear, 1 a storm).
static var FAIREST := 0.18
static var CLOUDIEST := 0.48
## Seconds the sky takes to wander from fair to cloudy and back.
static var WANDER_TIME := 900.0
## How much the cloudiness may change a second when it's set (weather).
static var CHANGE_RATE := 0.05
## How fast the wind carries the lowest clouds, in yards a second, east and south.
static var WIND_EAST := 2.8
static var WIND_SOUTH := 0.9
## The highest clouds' speed as a share of the lowest's: less gives the sky more
## depth. Those between go at speeds between.
static var HIGH_SPEED := 0.3
## The clouds' shadows' speed as a share of the lowest clouds': less makes the
## clouds feel higher up.
static var SHADE_SPEED := 0.2
## The clouds' layer: how high its floor is, and how deep it is, in yards.
static var LAYER_HEIGHT := 330.0
static var LAYER_DEPTH := 560.0
## The clouds' shape. Their size: 1 as made, less gives more, smaller clouds.
static var CLOUD_SIZE := 4.0
## How much the smaller pattern splits banks into clumps, 0 to 1.
static var BREAK_UP := 0.609
## How much small puffs eat into each cloud's edges: more leaves tatters and holes.
static var RAGGED_EDGES := 1.88
## How far a cloud's rim fades out: less is a sharper edge.
static var EDGE_SOFTNESS := 0.181
## Flat tones a cloud is shaded in: fewer looks more painted.
static var TONES := 20.0
## How many of the game's pixels (Settings.view_pixel) a pixel of cloud is across,
## at High and at Low: 1 draws them as finely as the world, more is coarser and
## cheaper.
static var PIXELS_HIGH := 1
static var PIXELS_LOW := 2
## Steps through the clouds' layer for each pixel at High and at Low.
static var STEPS_HIGH := 48
static var STEPS_LOW := 28
## Size in yards of the patches of sun and shade the clouds' shadows make.
static var PATCH_SIZE := 300.0
## How much the clouds' shadows are broken up: more leaves more sun.
static var PATCH_BREAK := 0.65
## How far toward the sun the sheet that casts the shadows hangs, in yards.
static var CASTER_DISTANCE := 300.0
## How dark far cloud shadows are, as a share of the sunlit ground's brightness.
static var FAR_SHADE := 0.66

## How much everything brightens while the camera is in a cloud's shade, as eyes
## adjust, so being under one isn't gloomy (0 not at all).
static var SHADE_EASE := 0.3
## Seconds it takes to come up, and to go back in the sun.
static var SHADE_EASE_TIME := 2.5

## The sky's parts sit on a render layer of their own, for cameras that
## shouldn't see them (the minimap's) to leave out.
const RENDER_LAYER := 1 << 18
## Between the outline pass (0), which would draw over them, and effects
## (Vfx.NO_OUTLINE), which fly in front of them.
const PRIORITY := 1
## The heights the clouds stand at, each moving at its own speed: DECKS in
## clouds.gdshader.
const DECKS := 3
## Godot's own share of the shadow distance where shadows start to fade.
const SHADOW_FADE := 0.8
## How far the cloudiness moves before the sky's colours are worked out again:
## each time, the engine makes the sky's light anew.
const LOOK_STEP := 0.02
const LOOK_EVERY := 0.25
## The same for the hour: how far one of its colours moves first.
const SKY_STEP := 0.008
## The sky under the skyline, by day.
const GROUND := Color(0.3, 0.35, 0.3)
## The light that comes up in shade.
const EASED_LIGHT := Color(1.15, 1.15, 1.12)
## The picture of where the clouds hide the sun near the camera: its pixels, and
## the yards it covers (past the longest shadow distance every way).
const MASK_PIXELS := 512
const MASK_ACROSS := 560.0
const PUFFS := "res://assets/textures/clouds/puffs.res"
const MAP := "res://assets/textures/clouds/map.res"

## Colours fair, overcast and in a storm.
const SKY_TOP := [Color(0.4, 0.58, 0.82), Color(0.5, 0.56, 0.64), Color(0.24, 0.27, 0.33)]
const HORIZON := [Color(0.72, 0.78, 0.84), Color(0.62, 0.66, 0.71), Color(0.36, 0.39, 0.45)]
const HAZE := [Color(0.7, 0.76, 0.84), Color(0.6, 0.64, 0.69), Color(0.34, 0.37, 0.43)]
const LIT := [Color(1.0, 1.0, 0.97), Color(0.74, 0.77, 0.81), Color(0.45, 0.48, 0.54)]
const MIDDLE := [Color(0.86, 0.9, 0.95), Color(0.62, 0.66, 0.71), Color(0.34, 0.37, 0.43)]
const SHADED := [Color(0.64, 0.72, 0.84), Color(0.5, 0.54, 0.6), Color(0.22, 0.25, 0.31)]
## The sun's strength, as a share of a fair day's.
const SUNLIGHT := [1.0, 0.5, 0.3]

## The hour, whose colours the sky and clouds take (DayCycle).
var day: DayCycle
## "Off", "Low" or "High".
var quality := "High":
	set(value):
		quality = value
		_apply_quality()
## How cloudy it is now.
var cloudiness := 0.3
## Whether the camera is in a room or cave, where no far shade is laid.
var indoors := false
## How far the eyes have adjusted to shade now (SHADE_EASE); main.gd lights the
## world by it.
var ease := 0.0
var _in_shade := false
## The cloudiness set, or under 0 for the sky's own wandering.
var _held := -1.0
## The weather's cloudiness (Weather), and how far it has come: 0 none, 1 all.
var weather := 0.0
var weather_share := 0.0
var _time := 0.0
## How far the wind has carried the shadows, and each deck of clouds, low to high.
var _drift := Vector2.ZERO
var _drifts := PackedVector2Array()
var _look_left := 0.0
var _shown := -1.0
var _shown_sky := []

var _camera: Camera3D
var _sun: DirectionalLight3D
var _environment: Environment
var _full_sun := 1.0
var _view: SubViewport
var _eye: Camera3D
var _sky: ShaderMaterial
var _picture: MeshInstance3D
var _caster: MeshInstance3D
var _shade: MeshInstance3D
var _mask_view: SubViewport
var _mask: ShaderMaterial


func setup(camera: Camera3D, world: World, cycle: DayCycle) -> void:
	day = cycle
	_camera = camera
	_sun = world.get_node("Sun")
	_environment = (world.get_node("WorldEnvironment") as WorldEnvironment).environment
	_full_sun = _sun.light_energy
	# A different sky each time the world is entered.
	_time = randf() * WANDER_TIME
	_drift = Vector2(randf(), randf()) * 60000.0
	for k in DECKS:
		_drifts.append(Vector2(randf(), randf()) * 60000.0)
	cloudiness = _wandering()
	var was: Variant = GameState.player_state.get("clouds", {})
	restore(was if was is Dictionary else {})
	_build()
	_apply_quality()


## The sky as it is, to be saved with the character: where its cloudiness is in
## its wander, how cloudy it is, and how far the wind has carried each deck, so
## the same clouds stand in the same places when the world is entered again.
func saved() -> Dictionary:
	var decks := []
	for at in _drifts:
		decks.append([at.x, at.y])
	return { "time": _time, "cloudiness": cloudiness, "drift": [_drift.x, _drift.y], "decks": decks }


## The saved sky, keeping the fresh one made by `setup` for anything missing.
func restore(from: Dictionary) -> void:
	if from.is_empty():
		return
	_time = float(from.get("time", _time))
	cloudiness = clampf(float(from.get("cloudiness", cloudiness)), 0.0, 1.0)
	var drift: Variant = from.get("drift")
	if drift is Array and drift.size() == 2:
		_drift = Vector2(float(drift[0]), float(drift[1]))
	var decks: Variant = from.get("decks")
	if decks is Array:
		for k in mini(decks.size(), _drifts.size()):
			if decks[k] is Array and decks[k].size() == 2:
				_drifts[k] = Vector2(float(decks[k][0]), float(decks[k][1]))
	_look_left = 0.0


## Sets how cloudy it is, 0 to 1, reached bit by bit (at once if `now`); under 0
## lets the sky wander on its own again.
func hold(level: float, now := false) -> void:
	_held = -1.0 if level < 0.0 else minf(level, 1.0)
	if now:
		cloudiness = _goal()
		_look_left = 0.0


func is_held() -> bool:
	return _held >= 0.0


func _goal() -> float:
	return _held if _held >= 0.0 else lerpf(_wandering(), weather, weather_share)


## The sky is as cloudy as it's going to be at once.
func settle() -> void:
	cloudiness = _goal()
	_look_left = 0.0


## The sky's own cloudiness now: two slow swings that don't line up.
func _wandering() -> float:
	var turn := _time / maxf(WANDER_TIME, 1.0) * TAU
	var swing := sin(turn) * 0.65 + sin(turn * 2.7 + 1.3) * 0.35
	return lerpf(FAIREST, CLOUDIEST, swing * 0.5 + 0.5)


func _build() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_view = SubViewport.new()
	_view.transparent_bg = true
	_view.own_world_3d = true
	_view.gui_disable_input = true
	_view.handle_input_locally = false
	_view.positional_shadow_atlas_size = 0
	add_child(_view)
	_eye = Camera3D.new()
	_eye.far = 400.0
	_view.add_child(_eye)
	_eye.current = true
	_sky = _material("clouds")
	var ball := SphereMesh.new()
	ball.radius = 50.0
	ball.height = 100.0
	var dome := _mesh(ball, _sky)
	_view.add_child(dome)
	var sheet := QuadMesh.new()
	sheet.size = Vector2(2, 2)
	var paste := _material("cloud_picture")
	paste.set_shader_parameter("picture", _view.get_texture())
	_picture = _mesh(sheet, paste)
	add_child(_picture)
	_shade = _mesh(sheet, _material("cloud_shade"))
	add_child(_shade)
	_mask_view = SubViewport.new()
	_mask_view.size = Vector2i(MASK_PIXELS, MASK_PIXELS)
	_mask_view.disable_3d = true
	_mask_view.gui_disable_input = true
	add_child(_mask_view)
	var page := ColorRect.new()
	page.size = _mask_view.size
	_mask = _material("cloud_mask")
	_mask.set_shader_parameter("across", MASK_ACROSS)
	page.material = _mask
	_mask_view.add_child(page)
	var plane := PlaneMesh.new()
	plane.size = Vector2(800, 800)
	_caster = _mesh(plane, _material("cloud_caster"))
	var caster := _caster.material_override as ShaderMaterial
	caster.set_shader_parameter("mask", _mask_view.get_texture())
	caster.set_shader_parameter("across", MASK_ACROSS)
	_caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_child(_caster)
	RenderingServer.frame_pre_draw.connect(_follow_camera)


## The block of puff noise, from its picture of layers (bake_clouds.gd).
static var _puffs: ImageTexture3D
static func puffs_texture() -> ImageTexture3D:
	if _puffs == null:
		var picture: Image = load(PUFFS)
		var size := picture.get_width()
		var layers: Array[Image] = []
		for z in picture.get_height() / size:
			layers.append(picture.get_region(Rect2i(0, z * size, size, size)))
		_puffs = ImageTexture3D.new()
		_puffs.create(picture.get_format(), size, size, layers.size(), false, layers)
	return _puffs


func _material(shader: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/%s.gdshader" % shader)
	material.render_priority = PRIORITY
	if shader != "cloud_picture":
		material.set_shader_parameter("puffs", puffs_texture())
		material.set_shader_parameter("map", load(MAP))
		material.set_shader_parameter("sun", _sun.global_basis.z.normalized())
	return material


func _mesh(mesh: Mesh, material: Material) -> MeshInstance3D:
	var view := MeshInstance3D.new()
	view.mesh = mesh
	view.material_override = material
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.layers = RENDER_LAYER
	# Placed by their shaders: never culled.
	view.custom_aabb = AABB(-Vector3.ONE * 20000.0, Vector3.ONE * 40000.0)
	return view


func _apply_quality() -> void:
	if _view == null:
		return
	var on := quality != "Off"
	_picture.visible = on
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	_mask_view.render_target_update_mode = _view.render_target_update_mode
	_caster.visible = on
	_shade.visible = on
	day.clouds_picture = _view.get_texture() if on else null
	_look_left = 0.0


func _process(delta: float) -> void:
	if _view == null:
		return
	_time += delta
	var wind := Vector2(WIND_EAST, WIND_SOUTH) * delta
	_drift += wind * SHADE_SPEED
	for k in DECKS:
		_drifts[k] += wind * lerpf(1.0, HIGH_SPEED, k / float(DECKS - 1))
	cloudiness = move_toward(cloudiness, _goal(), CHANGE_RATE * delta)
	_look_left -= delta
	if _look_left <= 0.0:
		_look_left = LOOK_EVERY
		_update_look()
		_in_shade = quality != "Off" and not indoors and is_shaded(_camera.global_position)
	ease = move_toward(ease, SHADE_EASE if _in_shade else 0.0, maxf(SHADE_EASE, 0.1) * delta / maxf(SHADE_EASE_TIME, 0.05))
	if quality == "Off":
		return
	_shade.visible = not indoors or _sun.shadow_enabled
	for material in _cloud_materials():
		if material == _sky:
			material.set_shader_parameter("drifts", _drifts)
		else:
			material.set_shader_parameter("drift", _drift)
		material.set_shader_parameter("cloudiness", cloudiness)
		material.set_shader_parameter("sun", day.smooth_toward)


## Whether a cloud hides the sun from a place: `shaded` in clouds_common.gdshaderinc,
## worked out here from the same noise.
func is_shaded(from: Vector3) -> bool:
	var sun := day.smooth_toward if day else _sun.global_basis.z.normalized()
	var flat := Vector2(from.x, from.z) - _drift
	var p := flat + Vector2(sun.x, sun.z) / maxf(sun.y, 0.1) * (LAYER_HEIGHT + LAYER_DEPTH * 0.3 - from.y)
	var scale := maxf(CLOUD_SIZE, 0.05)
	var share := clampf(BREAK_UP, 0.0, 1.0)
	var gathered := _sample(_map_picture(), p / (6500.0 * scale), 0) * (1.0 - share) + _sample(load(PUFFS), p / (2500.0 * scale), _layer(0.37)) * share
	var edge := 0.74 - 0.5 * minf(cloudiness, 0.65) - 0.9 * maxf(cloudiness - 0.65, 0.0)
	var cover := clampf((gathered - edge) / maxf(EDGE_SOFTNESS, 0.01), 0.0, 1.0)
	var size := maxf(PATCH_SIZE, 50.0)
	var broken := _sample(load(PUFFS), p / size, _layer(0.5)) * 0.75 + _sample(load(PUFFS), Vector2(p.y, p.x) / (size * 0.3), _layer(0.2)) * 0.25
	return cover - (1.0 - broken) * PATCH_BREAK - smoothstep(0.6, 0.85, cloudiness) > 0.0


static var _map_image: Image
static func _map_picture() -> Image:
	if _map_image == null:
		_map_image = (load(MAP) as Texture2D).get_image()
	return _map_image


## The layer of the puffs' block nearest a depth of 0 to 1.
static func _layer(depth: float) -> int:
	var picture: Image = load(PUFFS)
	return int(depth * picture.get_height() / picture.get_width())


## A repeating square picture's brightness at `at` (1 is once across), smoothed
## between its pixels; `layer` is which of the squares under each other.
static func _sample(picture: Image, at: Vector2, layer: int) -> float:
	var size := picture.get_width()
	var x := fposmod(at.x, 1.0) * size - 0.5
	var y := fposmod(at.y, 1.0) * size - 0.5
	var left := floori(x)
	var top := floori(y)
	var rows := []
	for row in 2:
		var line := layer * size + posmod(top + row, size)
		rows.append(lerpf(picture.get_pixel(posmod(left, size), line).r, picture.get_pixel(posmod(left + 1, size), line).r, x - left))
	return lerpf(rows[0], rows[1], y - top)


func _cloud_materials() -> Array[ShaderMaterial]:
	return [_sky, _shade.material_override, _caster.material_override, _mask]


## Keeps the clouds' view the game view's shape and pixels, and looking where it looks,
## just before each frame is drawn.
func _follow_camera() -> void:
	if _view == null or quality == "Off" or not is_inside_tree():
		return
	var game := _camera.get_viewport() as SubViewport
	if game == null:
		return
	var shrink := maxi(PIXELS_HIGH if quality == "High" else PIXELS_LOW, 1)
	var wanted := Vector2i(ceili(game.size.x / float(shrink)), ceili(game.size.y / float(shrink)))
	if _view.size != wanted:
		_view.size = wanted
	var at := _camera.get_global_transform_interpolated()
	# Told to the renderer at once: left to itself the engine does so a frame
	# later, and the clouds slid across the sky as the camera turned.
	_eye.global_transform = at
	RenderingServer.camera_set_transform(_eye.get_camera_rid(), at)
	_eye.fov = _camera.fov
	_eye.keep_aspect = _camera.keep_aspect
	# The sheet hangs toward the light as it is (turned in steps, as its
	# shadow map is), but the clouds' shadows follow the sun's smooth path:
	# the caster takes the step back out (cloud_caster.gdshader).
	var light := _sun.global_basis.z.normalized()
	var sun := day.smooth_toward if day else light
	# Square to the light: the shadow map presses what's beyond its reach flat,
	# which would bend a level sheet into the ground.
	_caster.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, light)), at.origin + light * CASTER_DISTANCE)
	RenderingServer.instance_set_transform(_caster.get_instance(), _caster.global_transform)
	# Moved a whole pixel at a time, so the shade's edges don't shimmer.
	var pixel := MASK_ACROSS / MASK_PIXELS
	var middle := Vector2(at.origin.x, at.origin.z) + Vector2(sun.x, sun.z) / maxf(sun.y, 0.1) \
			* (LAYER_HEIGHT + LAYER_DEPTH * 0.3 - at.origin.y)
	middle = (middle / pixel).round() * pixel
	_mask.set_shader_parameter("middle", middle)
	var caster := _caster.material_override as ShaderMaterial
	caster.set_shader_parameter("middle", middle)
	caster.set_shader_parameter("light", light)
	caster.set_shader_parameter("ground", at.origin.y)


## The colours and the numbers that change slowly or on the Tuning tab.
func _update_look() -> void:
	var overcast := smoothstep(0.4, 0.85, cloudiness)
	var storm := smoothstep(0.85, 1.0, cloudiness)
	if quality == "Off":
		# A clear sky, but for the weather's grey.
		overcast *= weather_share
		storm *= weather_share
	day.veil(overcast)
	var shown := overcast + storm
	var sky_now := [_blend("top", SKY_TOP, overcast, storm), _blend("horizon", HORIZON, overcast, storm)]
	if absf(shown - _shown) >= LOOK_STEP or (shown != _shown and (shown == 0.0 or shown == 2.0)) or _moved(sky_now):
		_shown = shown
		_shown_sky = sky_now
		var sky := _environment.sky.sky_material as ProceduralSkyMaterial
		sky.sky_top_color = sky_now[0]
		sky.sky_horizon_color = sky_now[1]
		sky.ground_horizon_color = sky.sky_horizon_color
		sky.ground_bottom_color = GROUND * (day.look.tone as Color)
	_environment.fog_light_color = _blend("haze", HAZE, overcast, storm)
	if not day.is_for_map():
		_sun.light_energy = _full_sun * day.light * lerpf(lerpf(SUNLIGHT[0], SUNLIGHT[1], overcast), SUNLIGHT[2], storm)
	_sky.set_shader_parameter("light_color", _blend("lit", LIT, overcast, storm))
	_sky.set_shader_parameter("mid_color", _blend("middle", MIDDLE, overcast, storm))
	_sky.set_shader_parameter("dark_color", _blend("shaded", SHADED, overcast, storm))
	_sky.set_shader_parameter("horizon_color", _blend("horizon", HORIZON, overcast, storm))
	_sky.set_shader_parameter("steps", STEPS_HIGH if quality == "High" else STEPS_LOW)
	_sky.set_shader_parameter("tones", maxf(roundf(TONES), 2.0))
	for material in _cloud_materials():
		material.set_shader_parameter("base", LAYER_HEIGHT)
		material.set_shader_parameter("thick", maxf(LAYER_DEPTH, 50.0))
		material.set_shader_parameter("patch_size", maxf(PATCH_SIZE, 50.0))
		material.set_shader_parameter("patch_break", PATCH_BREAK)
		material.set_shader_parameter("cloud_size", maxf(CLOUD_SIZE, 0.05))
		material.set_shader_parameter("break_up", clampf(BREAK_UP, 0.0, 1.0))
		material.set_shader_parameter("edge_softness", maxf(EDGE_SOFTNESS, 0.01))
		material.set_shader_parameter("ragged", maxf(RAGGED_EDGES, 0.0))
	var reach := _sun.directional_shadow_max_distance if _sun.shadow_enabled else 0.0
	var shade := _shade.material_override as ShaderMaterial
	shade.set_shader_parameter("fade_from", reach * SHADOW_FADE)
	shade.set_shader_parameter("fade_to", maxf(reach, 0.01))
	shade.set_shader_parameter("fog_density", _environment.fog_density)
	# Less of the light is the moon's, and none is left between the sun and it.
	var dark := lerpf(1.0, FAR_SHADE, clampf(day.light / 0.6, 0.0, 1.0))
	shade.set_shader_parameter("shade_color", Color(dark, minf(dark * 1.04, 1.0), minf(dark * 1.1, 1.0)))


## A part's colour now: the hour's in fair weather, else the overcast's or
## storm's, as dark as the hour.
func _blend(part: String, colors: Array, overcast: float, storm: float) -> Color:
	var tone: Color = day.look.tone
	return (day.look[part] as Color).lerp(colors[1] * tone, overcast).lerp(colors[2] * tone, storm)


## Whether the sky's colours have moved enough to make its light anew.
func _moved(now: Array) -> bool:
	if _shown_sky.is_empty():
		return true
	for k in now.size():
		var a: Color = now[k]
		var b: Color = _shown_sky[k]
		if maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b))) >= SKY_STEP:
			return true
	return false
