class_name Weather
extends Node3D
## Each land's weather: rain, thunderstorms, snow, blizzards, sandstorms and
## mist, coming and going by itself (docs/concepts/sky/weather.md). A zone's
## layout names its climate and data/weather.json how often each climate has
## each kind; zones of one climate share their weather. It sets how cloudy the
## sky is (Clouds), lays fog over the view (weather_fog.gdshader), drops rain,
## snow or sand round the camera where nothing is overhead
## (weather_fall.gdshader), and plays its sounds. For looks only: nothing in
## the game reads it.
## The Weather option (Performance): Off, Low, High.

## The least and the most minutes a spell of weather lasts.
static var SPELL_SHORTEST := 4.0
static var SPELL_LONGEST := 10.0
## Seconds weather takes to build up, and to clear.
static var BUILD_TIME := 60.0
## Seconds one land's weather takes to become the next's when you cross a pass.
static var PASS_TIME := 20.0
## Seconds weather a land never has (snow off the snowy lands) takes to stop
## when you come into it.
static var STRANGE_TIME := 3.0
## How much the night darkens rain and snow as they fall (0 not at all, 1 as
## much as the fog).
static var NIGHT_FALL_DARK := 0.6

## Rain's thin fog everywhere, a yard.
static var RAIN_FOG := 0.004
## Rain's rolling fog banks, how thick.
static var RAIN_BANKS := 0.014
## How much of the sky overhead rain's fog hides.
static var RAIN_SKY := 0.25
## How cloudy it is in rain.
static var RAIN_CLOUDS := 0.82
## How much falls in rain, as a share of the most.
static var RAIN_FALL := 0.5
## The wind in rain, in yards a second.
static var RAIN_WIND := 2.2
## A thunderstorm's thin fog everywhere, a yard.
static var STORM_FOG := 0.014
## A thunderstorm's rolling fog banks, how thick.
static var STORM_BANKS := 0.035
## How much of the sky overhead a thunderstorm's fog hides.
static var STORM_SKY := 0.75
## How cloudy it is in a thunderstorm.
static var STORM_CLOUDS := 1.0
## How much falls in a thunderstorm, as a share of the most.
static var STORM_FALL := 1.0
## The wind in a thunderstorm, in yards a second.
static var STORM_WIND := 8.5
## Snow's thin fog everywhere, a yard.
static var SNOW_FOG := 0.005
## Snow's rolling fog banks, how thick.
static var SNOW_BANKS := 0.012
## How much of the sky overhead snow's fog hides.
static var SNOW_SKY := 0.3
## How cloudy it is in snow.
static var SNOW_CLOUDS := 0.85
## How much falls in snow, as a share of the most.
static var SNOW_FALL := 0.4
## The wind in snow, in yards a second.
static var SNOW_WIND := 0.8
## A blizzard's thin fog everywhere, a yard.
static var BLIZZARD_FOG := 0.024
## A blizzard's rolling fog banks, how thick.
static var BLIZZARD_BANKS := 0.04
## How much of the sky overhead a blizzard's fog hides.
static var BLIZZARD_SKY := 0.95
## How cloudy it is in a blizzard.
static var BLIZZARD_CLOUDS := 0.95
## How much falls in a blizzard, as a share of the most.
static var BLIZZARD_FALL := 1.0
## The wind in a blizzard, in yards a second.
static var BLIZZARD_WIND := 7.5
## A sandstorm's thin dust everywhere, a yard.
static var SANDSTORM_FOG := 0.02
## A sandstorm's rolling banks of dust, how thick.
static var SANDSTORM_BANKS := 0.05
## How much of the sky overhead a sandstorm's dust hides.
static var SANDSTORM_SKY := 0.85
## How cloudy it is in a sandstorm.
static var SANDSTORM_CLOUDS := 0.45
## How much grit blows in a sandstorm, as a share of the most.
static var SANDSTORM_FALL := 1.0
## The wind in a sandstorm, in yards a second.
static var SANDSTORM_WIND := 10.0
## Mist's thin fog everywhere, a yard.
static var MIST_FOG := 0.004
## Mist's rolling banks, how thick.
static var MIST_BANKS := 0.06
## How much of the sky overhead mist hides.
static var MIST_SKY := 0.4
## How cloudy it is in mist.
static var MIST_CLOUDS := 0.82
## The wind in mist, in yards a second.
static var MIST_WIND := 0.7

## How high the fog's banks stand, in yards.
static var BANK_HEIGHT := 9.0
## Yards a second rain falls.
static var RAIN_SPEED := 21.0
## Yards a second snow falls.
static var SNOW_SPEED := 2.1
## Drops of rain round the camera in the heaviest rain at High.
static var RAIN_DROPS := 18000
## Flakes of snow round the camera in the heaviest snow at High.
static var SNOW_FLAKES := 24000
## Grains of sand round the camera in the heaviest sandstorm at High.
static var SAND_GRAINS := 4000
## How much falls at Low, as a share of High's.
static var LOW_SHARE := 0.45
## The fog's steps at High: more is smoother and costs more.
static var FOG_STEPS_HIGH := 14
## The fog's steps at Low.
static var FOG_STEPS_LOW := 8

## The least seconds between lightning in a thunderstorm.
static var LIGHTNING_SOONEST := 7.0
## The most seconds between lightning in a thunderstorm.
static var LIGHTNING_LATEST := 24.0
## How bright lightning lights the land and the fog.
static var LIGHTNING_LIGHT := 0.9
## How loud rain is, as a share of the Sound Effects volume.
static var RAIN_LOUDNESS := 0.27
## How loud wind is, as a share of the Sound Effects volume.
static var WIND_LOUDNESS := 0.45
## How loud thunder is, as a share of the Sound Effects volume.
static var THUNDER_LOUDNESS := 0.75
## How loud the weather is indoors, as a share of outdoors.
static var INDOOR_LOUDNESS := 0.4
## The pitch, in hertz, above which walls take the weather's sounds away.
static var INDOOR_MUFFLE := 800.0

const FAIR := "fair"
const KINDS: Array[String] = ["rain", "storm", "snow", "blizzard", "sandstorm", "mist"]
## What each kind is called.
const NAMES := {
	"fair": "Fair", "rain": "Rain", "storm": "Thunderstorm", "snow": "Snow",
	"blizzard": "Blizzard", "sandstorm": "Sandstorm", "mist": "Mist",
}
## What falls in each, and its fog's colour.
const FALLS := { "rain": "rain", "storm": "rain", "snow": "snow", "blizzard": "snow", "sandstorm": "sand" }
const TINTS := {
	"rain": Color(0.62, 0.67, 0.72), "storm": Color(0.33, 0.37, 0.43), "snow": Color(0.76, 0.8, 0.86),
	"blizzard": Color(0.74, 0.79, 0.85), "sandstorm": Color(0.78, 0.53, 0.34), "mist": Color(0.6, 0.65, 0.62),
}
const DATA := "res://data/weather.json"
const SOUNDS := "res://assets/audio/weather/"
const BUS := "Weather"
## Which way the wind blows.
const WAY := Vector3(0.94, 0.0, 0.34)
## The size of the box of weather round the camera, and how far ahead of it the
## box's middle is.
const BOX := Vector3(46.0, 30.0, 46.0)
const SAND_BOX := Vector3(50.0, 14.0, 50.0)
const AHEAD := 10.0
## The room the height field of what's overhead covers, how far up its middle
## is, and how far the box moves before it's moved after it.
const FIELD := Vector3(88.0, 170.0, 88.0)
const FIELD_UP := 50.0
const FIELD_SLACK := 8.0
## How many rooms the fog leaves out (weather_fog.gdshader), within how far.
const MOST_ROOMS := 8
const ROOMS_WITHIN := 45.0
## The player jumping further than this is a teleport: the weather there is all
## there at once.
const TELEPORT := 60.0

## "Off", "Low" or "High".
var quality := "High":
	set(value):
		quality = value
		_apply_quality()
## Whether the camera is in a room or cave.
var indoors := false
## The kind the `weather` command keeps wherever a land can have it, or "" for
## each land's own.
var forced := ""

## Each climate's weather now: { kind, left (seconds) }.
var _spells := {}
var _climates := {}
var _climate := ""
## How far each kind has built up here, 0 to 1.
var _shares := {}
var _crossing := false
var _look_left := 0.0
var _rooms_left := 0.0
var _player_at := Vector3.INF
var _drift := Vector3.ZERO
var _floor := 0.0
var _floor_wanted := 0.0

var _camera: Camera3D
var _player: Node3D
var _world: World
var _clouds: Clouds
var _fog: MeshInstance3D
var _fog_look: ShaderMaterial
## What falls: "rain", "snow" and "sand", each its GPUParticles3D.
var _falls := {}
var _splash: GPUParticles3D
var _field: GPUParticlesCollisionHeightField3D

var _lightning_left := 10.0
var _flash := 0.0
var _flash_light: DirectionalLight3D
var _bolt: MeshInstance3D
var _rain_sound: AudioStreamPlayer
var _wind_sound: AudioStreamPlayer
var _thunder_sound: AudioStreamPlayer
var _muffled := 0.0


func setup(camera: Camera3D, player: Node3D, world: World, clouds: Clouds) -> void:
	_camera = camera
	_player = player
	_clouds = clouds
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var data: Variant = Mods.read_json(DATA)
	_climates = data.get("climates", {}) if data is Dictionary else {}
	for kind in KINDS:
		_shares[kind] = 0.0
	var was: Variant = GameState.player_state.get("weather", {})
	restore(was if was is Dictionary else {})
	_build_fog()
	_build_falls()
	_build_lightning()
	_build_sounds()
	_world = world
	_apply_quality()


## Each climate's weather, to be saved with the character.
func saved() -> Dictionary:
	var out := {}
	for climate: String in _spells:
		out[climate] = { "kind": _spells[climate].kind, "left": snappedf(_spells[climate].left, 0.1) }
	return out


## The saved weather, and fresh weather for climates without any.
func restore(from: Dictionary) -> void:
	_spells = {}
	for climate: String in _climates:
		var was: Variant = from.get(climate)
		if was is Dictionary and _climates[climate].has(str(was.get("kind", ""))):
			_spells[climate] = { "kind": str(was.kind), "left": float(was.get("left", 0.0)) }
		else:
			_spells[climate] = _new_spell(climate)
			_spells[climate].left *= randf()


## Keeps one kind of weather, at once, in every land that can have it (the
## `weather` command); "" lets each land have its own again.
func force(kind: String) -> void:
	forced = kind
	settle()


## The weather here is all there at once, with no building up.
func settle() -> void:
	var now := kind_here()
	for kind in KINDS:
		_shares[kind] = 1.0 if kind == now else 0.0
	_crossing = false
	_tell_clouds()
	_clouds.settle()


## Whether the land here ever has a kind of weather: it never snows off the
## snowy lands.
func can_have(kind: String) -> bool:
	return kind == FAIR or float(_climates.get(_climate, {}).get(kind, 0.0)) > 0.0


## The kind of weather here now, or on its way.
func kind_here() -> String:
	if forced != "" and can_have(forced):
		return forced
	return str(_spells[_climate].kind) if _spells.has(_climate) else FAIR


## What the `weather` command says.
func report() -> String:
	var lines := PackedStringArray(["%s here%s." % [NAMES[kind_here()], " (kept by the command)" if forced == kind_here() else ""]])
	if not can_have(forced) and forced != "":
		lines[0] = "This land never has that weather (%s), so it keeps its own: %s." % [NAMES[forced], NAMES[kind_here()]]
	for climate: String in _spells:
		lines.append("%s%s: %s for %.1f more min." % [
			climate.capitalize(), " (here)" if climate == _climate else "",
			NAMES[_spells[climate].kind], _spells[climate].left / 60.0,
		])
	return "\n".join(lines)


## A new spell of weather for a climate: every kind lasts as long as any other
## on average, so how often each is picked is its share of the time.
func _new_spell(climate: String) -> Dictionary:
	var shares: Dictionary = _climates[climate]
	var all := 0.0
	for kind: String in shares:
		if NAMES.has(kind):
			all += float(shares[kind])
	var roll := randf() * all
	var picked := FAIR
	for kind: String in shares:
		if not NAMES.has(kind):
			continue
		roll -= float(shares[kind])
		if roll < 0.0:
			picked = kind
			break
	return { "kind": picked, "left": randf_range(SPELL_SHORTEST, maxf(SPELL_LONGEST, SPELL_SHORTEST)) * 60.0 }


## Time passes for every land's weather, wherever you are.
func pass_time(seconds: float) -> void:
	for climate: String in _spells:
		_spells[climate].left -= seconds
		if _spells[climate].left <= 0.0:
			_spells[climate] = _new_spell(climate)


## A kind's numbers: [fog, banks, sky, clouds, fall, wind].
static func numbers(kind: String) -> Array:
	match kind:
		"rain":
			return [RAIN_FOG, RAIN_BANKS, RAIN_SKY, RAIN_CLOUDS, RAIN_FALL, RAIN_WIND]
		"storm":
			return [STORM_FOG, STORM_BANKS, STORM_SKY, STORM_CLOUDS, STORM_FALL, STORM_WIND]
		"snow":
			return [SNOW_FOG, SNOW_BANKS, SNOW_SKY, SNOW_CLOUDS, SNOW_FALL, SNOW_WIND]
		"blizzard":
			return [BLIZZARD_FOG, BLIZZARD_BANKS, BLIZZARD_SKY, BLIZZARD_CLOUDS, BLIZZARD_FALL, BLIZZARD_WIND]
		"sandstorm":
			return [SANDSTORM_FOG, SANDSTORM_BANKS, SANDSTORM_SKY, SANDSTORM_CLOUDS, SANDSTORM_FALL, SANDSTORM_WIND]
		"mist":
			return [MIST_FOG, MIST_BANKS, MIST_SKY, MIST_CLOUDS, 0.0, MIST_WIND]
	return [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]


func _process(delta: float) -> void:
	if _world == null:
		return
	pass_time(delta)
	_look_left -= delta
	if _look_left <= 0.0:
		_look_left = 0.25
		_look_round()
	var here := kind_here()
	var step := delta / maxf(PASS_TIME if _crossing else BUILD_TIME, 0.05)
	var settled := true
	var going := false
	for kind in KINDS:
		var wanted := 1.0 if kind == here else 0.0
		_shares[kind] = move_toward(_shares[kind], wanted, step if can_have(kind) else maxf(step, delta / maxf(STRANGE_TIME, 0.05)))
		settled = settled and _shares[kind] == wanted
		going = going or _shares[kind] > 0.0
	if settled:
		_crossing = false
	_tell_clouds()
	_show(delta, going and quality != "Off")


## The climate the player is in, and the ground's height there.
func _look_round() -> void:
	var at := _player.global_position
	var zone := _world.zone_at(at)
	var climate := zone.layout.climate if zone and zone.layout else ""
	var jumped := _player_at == Vector3.INF or _player_at.distance_to(at) > TELEPORT
	_player_at = at
	if climate != _climate:
		_climate = climate
		_crossing = true
	_floor_wanted = _world.height_at(at.x, at.z, at.y)
	if jumped:
		_floor = _floor_wanted
		settle()


## The clouds gather first: they're all there by halfway.
func _tell_clouds() -> void:
	var share := 0.0
	var level := 0.0
	for kind in KINDS:
		var here := smoothstep(0.0, 0.5, float(_shares.get(kind, 0.0)))
		share += here
		level += here * float(numbers(kind)[3])
	_clouds.weather = level / share if share > 0.0 else 0.0
	_clouds.weather_share = minf(share, 1.0) if quality != "Off" else 0.0


func _show(delta: float, on: bool) -> void:
	var fog := 0.0
	var banks := 0.0
	var overhead := 0.0
	var wind := 0.0
	var tint := Vector3.ZERO
	var thick := 0.0
	var storming := 0.0
	var falling := { "rain": 0.0, "snow": 0.0, "sand": 0.0 }
	if on:
		for kind in KINDS:
			var built: float = _shares[kind]
			if built <= 0.0:
				continue
			var values := numbers(kind)
			# The fog comes with the clouds, and what falls after it.
			var fogged := smoothstep(0.0, 0.9, built)
			fog += fogged * values[0]
			banks += fogged * values[1]
			overhead += fogged * values[2]
			wind += fogged * values[5]
			var color: Color = TINTS[kind]
			tint += Vector3(color.r, color.g, color.b) * fogged
			thick += fogged
			if FALLS.has(kind):
				falling[FALLS[kind]] += smoothstep(0.35, 1.0, built) * values[4]
			if kind == "storm":
				storming = fogged
	if _climates.has(_climate):
		for kind: String in falling:
			falling[kind] *= float(_climates[_climate].get("strength", 1.0))
	_flash = move_toward(_flash, 0.0, delta * 3.5)
	_floor = lerpf(_floor, _floor_wanted, 1.0 - exp(-delta * 1.5))
	_drift += WAY * wind * 0.65 * delta
	_fog.visible = thick > 0.0
	if _fog.visible:
		tint /= thick
		_fog_look.set_shader_parameter("thin", fog)
		_fog_look.set_shader_parameter("bank", banks)
		_fog_look.set_shader_parameter("horizon", minf(thick, 1.0))
		_fog_look.set_shader_parameter("top", minf(overhead, 1.0))
		# As dark as the hour, its lightning as bright as ever.
		var tone: Color = _clouds.day.look.tone
		_fog_look.set_shader_parameter("tint", Color(tint.x, tint.y, tint.z) * tone)
		_fog_look.set_shader_parameter("drift", _drift)
		_fog_look.set_shader_parameter("floor_y", _floor - 1.0)
		_fog_look.set_shader_parameter("bank_height", maxf(BANK_HEIGHT, 0.5))
		_fog_look.set_shader_parameter("flash", _flash * LIGHTNING_LIGHT * 0.5 / maxf(tone.get_luminance(), 0.2))
		_fog_look.set_shader_parameter("steps", FOG_STEPS_HIGH if quality == "High" else FOG_STEPS_LOW)
		_rooms_left -= delta
		if _rooms_left <= 0.0:
			_rooms_left = 0.2
			_find_rooms()
	_show_falls(falling, wind)
	_show_lightning(delta, storming)
	_play(delta, falling.rain, wind)


func _build_fog() -> void:
	_fog_look = ShaderMaterial.new()
	_fog_look.shader = load("res://shaders/weather_fog.gdshader")
	_fog_look.render_priority = Clouds.PRIORITY
	_fog_look.set_shader_parameter("puffs", Clouds.puffs_texture())
	var sheet := QuadMesh.new()
	sheet.size = Vector2(2, 2)
	_fog = MeshInstance3D.new()
	_fog.name = "Fog"
	_fog.mesh = sheet
	_fog.material_override = _fog_look
	_fog.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fog.layers = Clouds.RENDER_LAYER
	# Placed by its shader: never culled.
	_fog.custom_aabb = AABB(-Vector3.ONE * 20000.0, Vector3.ONE * 40000.0)
	# Over the clouds, which are drawn at the same priority.
	_fog.sorting_offset = 50000.0
	_fog.visible = false
	add_child(_fog)


## The rooms (the buildings' dust) and caves (their air) near the camera, the
## nearest first, for the fog to leave out.
func _find_rooms() -> void:
	var eye := _camera.global_position
	var near := []
	for group: StringName in [BuildingKit.DUST_GROUP, Zone.CAVE_AIR_GROUP]:
		for air: Node3D in get_tree().get_nodes_in_group(group):
			var size: Vector3 = air.get_meta("size")
			var apart := maxf(air.global_position.distance_to(eye) - size.length() / 2.0, 0.0)
			if apart < ROOMS_WITHIN:
				near.append([apart, air, size])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var places: Array[Projection] = []
	var halves := PackedVector4Array()
	for k in MOST_ROOMS:
		if k < near.size():
			places.append(Projection((near[k][1] as Node3D).global_transform.affine_inverse()))
			var half: Vector3 = near[k][2] / 2.0
			halves.append(Vector4(half.x, half.y, half.z, 0.0))
		else:
			places.append(Projection.IDENTITY)
			halves.append(Vector4.ZERO)
	_fog_look.set_shader_parameter("rooms", mini(near.size(), MOST_ROOMS))
	_fog_look.set_shader_parameter("room_places", places)
	_fog_look.set_shader_parameter("room_halves", halves)


func _build_falls() -> void:
	_field = GPUParticlesCollisionHeightField3D.new()
	_field.name = "Overhead"
	_field.size = FIELD
	_field.resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_1024
	_field.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_WHEN_MOVED
	# The world, but not units (Targeting.UNIT_RENDER_LAYER).
	_field.heightfield_mask = 1
	_field.visible = false
	add_child(_field)
	var drop := BoxMesh.new()
	drop.size = Vector3(0.014, 0.6, 0.014)
	drop.material = _look(Color(0.78, 0.85, 0.95, 0.5), false)
	var rain := _fall("rain", RAIN_DROPS, BOX, drop)
	rain.set_shader_parameter("along", true)
	rain.set_shader_parameter("splashes", true)
	var flake := QuadMesh.new()
	flake.size = Vector2.ONE * 0.06
	flake.material = _look(Color(1, 1, 1, 0.95), true)
	var snow := _fall("snow", SNOW_FLAKES, BOX, flake)
	snow.set_shader_parameter("vary", 0.3)
	snow.set_shader_parameter("wander", 0.5)
	var grain := QuadMesh.new()
	grain.size = Vector2(0.08, 0.05)
	grain.material = _look(Color(0.95, 0.75, 0.5, 0.8), true)
	var sand := _fall("sand", SAND_GRAINS, SAND_BOX, grain)
	sand.set_shader_parameter("vary", 0.35)
	sand.set_shader_parameter("wander", 1.2)
	# The splashes rain makes where it lands.
	_splash = GPUParticles3D.new()
	_splash.name = "Splashes"
	var bounce := ParticleProcessMaterial.new()
	bounce.gravity = Vector3(0, -9.0, 0)
	_splash.process_material = bounce
	var speck := QuadMesh.new()
	speck.size = Vector2(0.09, 0.06)
	speck.material = _look(Color(0.85, 0.9, 1.0, 0.6), true)
	_pieces.append([speck.material, Color(0.85, 0.9, 1.0, 0.6)])
	_splash.draw_pass_1 = speck
	_splash.amount = 6000
	_splash.lifetime = 0.22
	_splash.emitting = false
	_plain(_splash)
	add_child(_splash)
	var drops := _falls.rain as GPUParticles3D
	drops.sub_emitter = drops.get_path_to(_splash)


func _fall(kind: String, count: int, box: Vector3, piece: Mesh) -> ShaderMaterial:
	var p := GPUParticles3D.new()
	p.name = kind.capitalize()
	var how := ShaderMaterial.new()
	how.shader = load("res://shaders/weather_fall.gdshader")
	how.set_shader_parameter("box", box)
	p.process_material = how
	p.amount = maxi(count, 1)
	# All of them at once, for a long while: each is used again and again.
	p.lifetime = 600.0
	p.explosiveness = 1.0
	p.fixed_fps = 0
	p.interpolate = false
	p.draw_pass_1 = piece
	var look := (piece as PrimitiveMesh).material as StandardMaterial3D
	_pieces.append([look, look.albedo_color])
	p.emitting = false
	p.visible = false
	_plain(p)
	add_child(p)
	_falls[kind] = p
	return how


static func _plain(p: GPUParticles3D) -> void:
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.layers = Clouds.RENDER_LAYER
	p.visibility_aabb = AABB(-Vector3.ONE * 20000.0, Vector3.ONE * 40000.0)
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## How a piece of weather is drawn: flat, over the fog, fading out right before
## the camera so none fills the view.
static func _look(color: Color, facing: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.disable_receive_shadows = true
	material.disable_fog = true
	material.render_priority = Vfx.NO_OUTLINE
	material.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	material.distance_fade_min_distance = 2.0
	material.distance_fade_max_distance = 7.0
	if facing:
		material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	return material


## What falls and its splashes, with their colours by day: [material, colour].
var _pieces := []
var _piece_tone := Color.WHITE


## Darkens what falls with the hour, though less than the world, so it shows.
func _shade_pieces() -> void:
	var tone: Color = Color.WHITE.lerp(_clouds.day.look.tone, NIGHT_FALL_DARK)
	if tone.is_equal_approx(_piece_tone):
		return
	_piece_tone = tone
	for piece: Array in _pieces:
		var color: Color = piece[1] * tone
		color.a = piece[1].a
		(piece[0] as StandardMaterial3D).albedo_color = color


func _show_falls(falling: Dictionary, wind: float) -> void:
	_shade_pieces()
	var any := false
	var at := _camera.get_global_transform_interpolated()
	var ahead := -at.basis.z
	var middle := at.origin + Vector3(ahead.x, 0.0, ahead.z) * AHEAD
	for kind: String in _falls:
		var p := _falls[kind] as GPUParticles3D
		var shown: bool = falling[kind] > 0.001
		any = any or shown
		if shown:
			var how := p.process_material as ShaderMaterial
			how.set_shader_parameter("center", middle)
			how.set_shader_parameter("amount", falling[kind] * (1.0 if quality == "High" else LOW_SHARE))
			var down := RAIN_SPEED if kind == "rain" else (SNOW_SPEED if kind == "snow" else 0.4)
			how.set_shader_parameter("wind", WAY * wind * (1.4 if kind == "sand" else 1.0) + Vector3.DOWN * down)
		if p.visible != shown:
			p.visible = shown
			p.emitting = shown
			if shown:
				p.restart()
	if any:
		var over := middle + Vector3.UP * FIELD_UP
		var off := (over - _field.global_position).abs()
		if maxf(off.x, off.z) > FIELD_SLACK or off.y > FIELD_SLACK * 2.0:
			_field.global_position = over
	if _field.visible != any:
		_field.visible = any


func _build_lightning() -> void:
	_flash_light = DirectionalLight3D.new()
	_flash_light.name = "Lightning"
	_flash_light.light_color = Color(0.8, 0.87, 1.0)
	_flash_light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_flash_light.light_volumetric_fog_energy = 0.0
	_flash_light.light_cull_mask &= ~Zone.CAVE_RENDER_LAYER
	_flash_light.rotation_degrees = Vector3(-60, 40, 0)
	_flash_light.visible = false
	add_child(_flash_light)
	_bolt = MeshInstance3D.new()
	_bolt.name = "Bolt"
	_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bolt.layers = Clouds.RENDER_LAYER
	var glow := _look(Color(0.9, 0.94, 1.0, 0.9), false)
	glow.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_DISABLED
	_bolt.material_override = glow
	_bolt.visible = false
	add_child(_bolt)


func _show_lightning(delta: float, storming: float) -> void:
	if storming > 0.6:
		_lightning_left -= delta
		if _lightning_left <= 0.0:
			_lightning_left = randf_range(LIGHTNING_SOONEST, maxf(LIGHTNING_LATEST, LIGHTNING_SOONEST))
			strike()
	_flash_light.visible = _flash > 0.01 and not indoors
	_flash_light.light_energy = _flash * LIGHTNING_LIGHT
	_bolt.visible = _flash > 0.45 and not indoors and quality == "High"


## Lightning somewhere round about: the flash now, and its thunder once the
## sound gets here.
func strike() -> void:
	if quality == "Off":
		return
	var away := randf_range(90.0, 420.0)
	_flash = lerpf(1.1, 0.65, away / 420.0)
	var ahead := -_camera.global_basis.z
	var way := atan2(ahead.x, ahead.z) + randf_range(-1.6, 1.6)
	var foot := _camera.global_position + Vector3(sin(way), 0.0, cos(way)) * away
	foot.y = _world.height_at(foot.x, foot.z)
	_bolt.mesh = _bolt_mesh(away)
	_bolt.global_position = foot
	var loud := THUNDER_LOUDNESS * lerpf(1.0, 0.45, away / 420.0)
	get_tree().create_timer(away / 190.0 + 0.1).timeout.connect(_thunder.bind(loud))


func _thunder(loud: float) -> void:
	if quality == "Off":
		return
	_thunder_sound.stream = load("%sthunder_0%d.wav" % [SOUNDS, randi_range(1, 3)])
	_thunder_sound.pitch_scale = randf_range(0.85, 1.1)
	_thunder_sound.volume_db = linear_to_db(maxf(loud * float(Settings.get_value("effects_volume")), 0.0001))
	_thunder_sound.play()


## A jagged bolt from the ground up into the clouds, with a branch or two, wide
## enough to be a couple of pixels across from `away` yards off.
func _bolt_mesh(away: float) -> ArrayMesh:
	var lines := SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := _camera.global_basis.x
	var wide := side * away * 0.0025
	var tall := away * 0.75 + 60.0
	var pieces := 14
	var at := Vector3.ZERO
	for k in pieces:
		var to := Vector3(0, tall * (k + 1) / pieces, 0) + side * randf_range(-1, 1) * tall * 0.05
		_streak(lines, at, to, wide)
		if k > 3 and randf() < 0.3:
			var tip := to + side * randf_range(-1, 1) * tall * 0.16 - Vector3(0, tall * randf_range(0.08, 0.2), 0)
			_streak(lines, to, tip, wide * 0.5)
		at = to
	return lines.commit()


static func _streak(lines: SurfaceTool, from: Vector3, to: Vector3, side: Vector3) -> void:
	for corner: Vector3 in [from - side, from + side, to + side, from - side, to + side, to - side]:
		lines.add_vertex(corner)


func _build_sounds() -> void:
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		var bus := AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, BUS)
		AudioServer.set_bus_send(bus, "Master")
		AudioServer.add_bus_effect(bus, AudioEffectLowPassFilter.new())
	_rain_sound = _sound("rain", true)
	_wind_sound = _sound("wind", true)
	_thunder_sound = _sound("thunder_01", false)


func _sound(file: String, over_and_over: bool) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = BUS
	var stream: AudioStreamWAV = load(SOUNDS + file + ".wav")
	if over_and_over:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = int(stream.get_length() * stream.mix_rate)
	player.stream = stream
	add_child(player)
	return player


func _play(delta: float, rain: float, wind: float) -> void:
	var effects: float = Settings.get_value("effects_volume")
	_hear(_rain_sound, sqrt(clampf(rain, 0.0, 1.0)) * RAIN_LOUDNESS * effects)
	_hear(_wind_sound, smoothstep(0.5, 9.0, wind) * WIND_LOUDNESS * effects)
	_muffled = move_toward(_muffled, 1.0 if indoors else 0.0, delta / 0.6)
	if not _rain_sound.playing and not _wind_sound.playing and not _thunder_sound.playing:
		return
	var bus := AudioServer.get_bus_index(BUS)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(lerpf(1.0, INDOOR_LOUDNESS, _muffled), 0.0001)))
	var walls := AudioServer.get_bus_effect(bus, 0) as AudioEffectLowPassFilter
	walls.cutoff_hz = 20000.0 * pow(maxf(INDOOR_MUFFLE, 50.0) / 20000.0, _muffled)


static func _hear(player: AudioStreamPlayer, loud: float) -> void:
	if loud <= 0.001:
		if player.playing:
			player.stop()
		return
	player.volume_db = linear_to_db(loud)
	if not player.playing:
		player.play()


func _apply_quality() -> void:
	if _world == null:
		return
	if quality == "Off":
		_flash = 0.0
		_thunder_sound.stop()
	_tell_clouds()
