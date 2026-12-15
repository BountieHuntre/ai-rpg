class_name DayCycle
extends Node3D
## The hour of the day, and how the world looks at it: the sky's, haze's and
## clouds' colours (Clouds reads `look`), the one light that is the sun by day
## and the moon by night, the sky's light on everything (main.gd), and the
## sun, moon and galaxy themselves (shaders/day_sky.gdshader; the stars are
## NightSky's). Looks only: nothing in the world goes by the hour.

## Minutes of play each part of the day lasts: dawn (5 to 7), day (7 to 18),
## dusk (18 to 20) and night (20 to 5).
static var DAWN_MINUTES := 4.0
static var DAY_MINUTES := 34.0
static var DUSK_MINUTES := 4.0
static var NIGHT_MINUTES := 18.0
## The hour a new character starts at.
static var FIRST_HOUR := 8.0
## The hour it stays at with the Day and Night option off.
static var STILL_HOUR := 11.0
## When the sun comes up and goes down, and the moon.
static var SUNRISE := 5.9
static var SUNSET := 19.1
static var MOONRISE := 19.3
static var MOONSET := 5.7
## How high the sun and moon climb: more is nearer overhead.
static var CLIMB := 0.9
## How far south their way across the sky lies.
static var SOUTH := 0.55
## The moon's light, as a share of the sun's.
static var MOONLIGHT := 0.42
## Degrees above the skyline at which the sun or moon shines its full light.
static var FULL_LIGHT_AT := 12.0
## Least degrees the light comes down at, so shadows never grow endless.
static var LOWEST_LIGHT := 10.0
## Degrees the light turns at a time: less moves shadows more often, and their
## edges shimmer.
static var LIGHT_STEP := 0.25
## Nights from one full moon to the next.
static var MOON_NIGHTS := 8.0
## How big the sun and the moon are, in radians from middle to rim.
static var SUN_SIZE := 0.045
static var MOON_SIZE := 0.058
## The moon's map (NASA's) is read in this many texels round it, as pixel art.
static var MOON_TEXELS := 64.0
## How many tones of grey the moon's face is drawn in.
static var MOON_TONES := 5.0
## How bright the galaxy's dust is.
static var GALAXY_LIGHT := 0.18
## How dark the moon's shadows are at full night, as a share of the sun's.
static var NIGHT_SHADOW_OPACITY := 0.85
## How blurred the moon's shadows' edges are at full night (the sun's are 1).
static var NIGHT_SHADOW_BLUR := 1.5

## The hour each look is full at; between two it's a blend of them.
const HOURS := [[0.0, "night"], [4.6, "night"], [5.3, "gloaming"], [6.2, "dawn"], [7.4, "day"], [17.2, "day"], [18.4, "dusk"], [19.2, "gloaming"], [20.2, "night"], [24.0, "night"]]
## How the world looks: the sky overhead and at the skyline, the clouds'
## colours from lit to shaded, `tone` (what overcast skies, weather's fog and
## rain are coloured by), the sun's or moon's light, `plain` (how much of the
## light from all round is the plain `ambient` colour, times `strength`, rather
## than the sky's own), how much stars show, and how lit up windows and fires
## are. Day's sky and clouds are the Clouds' own.
const LOOKS := {
	"night": { "top": Color(0.03, 0.045, 0.115), "horizon": Color(0.09, 0.13, 0.25), "lit": Color(0.34, 0.4, 0.58), "shaded": Color(0.1, 0.13, 0.24),
		"tone": Color(0.22, 0.25, 0.34), "light": Color(0.55, 0.7, 1.0), "plain": 0.85, "ambient": Color(0.3, 0.4, 0.72), "strength": 0.55, "stars": 1.0, "lamps": 1.0 },
	"gloaming": { "top": Color(0.13, 0.15, 0.34), "horizon": Color(0.56, 0.36, 0.42), "lit": Color(0.68, 0.52, 0.6), "shaded": Color(0.24, 0.22, 0.4),
		"tone": Color(0.42, 0.38, 0.5), "light": Color(0.85, 0.6, 0.65), "plain": 0.85, "ambient": Color(0.46, 0.45, 0.68), "strength": 0.55, "stars": 0.5, "lamps": 0.85 },
	"dawn": { "top": Color(0.34, 0.42, 0.64), "horizon": Color(0.98, 0.72, 0.56), "lit": Color(1.0, 0.82, 0.72), "shaded": Color(0.55, 0.5, 0.66),
		"tone": Color(0.84, 0.72, 0.74), "light": Color(1.0, 0.74, 0.54), "plain": 0.85, "ambient": Color(0.62, 0.6, 0.72), "strength": 0.62, "stars": 0.1, "lamps": 0.45 },
	"dusk": { "top": Color(0.24, 0.25, 0.48), "horizon": Color(1.0, 0.5, 0.28), "lit": Color(1.0, 0.64, 0.42), "shaded": Color(0.42, 0.32, 0.5),
		"tone": Color(0.8, 0.6, 0.58), "light": Color(1.0, 0.55, 0.3), "plain": 0.85, "ambient": Color(0.6, 0.48, 0.6), "strength": 0.55, "stars": 0.15, "lamps": 0.65 },
	"day": { "top": Clouds.SKY_TOP[0], "horizon": Clouds.HORIZON[0], "haze": Clouds.HAZE[0], "lit": Clouds.LIT[0], "middle": Clouds.MIDDLE[0], "shaded": Clouds.SHADED[0],
		"tone": Color(1, 1, 1), "light": Color(1, 1, 1), "plain": 0.0, "ambient": Color(0.62, 0.6, 0.66), "strength": 0.6, "stars": 0.0, "lamps": 0.0 },
}
## The parts of the day `time` goes to by name.
const PARTS := { "dawn": 6.2, "day": 11.0, "dusk": 18.3, "night": 22.0 }

## The cycle in play, for what asks the hour without a path to it.
static var current: DayCycle

## The hour, 0 to 24, and nights gone by (the moon's phase).
var hour := 8.0
var nights := 0
## The Day and Night option: off, it stays STILL_HOUR.
var on := true
## Whether the clock is stopped (the `time` command).
var stopped := false
## The Night Brightness option.
var brightness := 1.0
## How it looks now: LOOKS blended for the hour.
var look: Dictionary = {}
## How much of the light's full strength there is now, 0 to 1 by day, up to
## MOONLIGHT by night.
var light := 1.0
## Which way the light comes from.
var toward := Vector3.UP
## Where the light comes from, moving smoothly rather than in LIGHT_STEP steps:
## the clouds' shadows follow it, as they're thrown from so high that each step
## would jolt them yards across the ground.
var smooth_toward := Vector3.UP
## Where the moon is, as a direction.
var moon_at := Vector3.DOWN
## The clouds' picture, which hides the stars (Clouds), or null without any.
var clouds_picture: Texture2D
var _veil := 0.0
## Shown as by day while the zones' maps are drawn (show_day).
var _for_map := false
var _was := {}

var _sun: DirectionalLight3D
var _sky: ShaderMaterial


func setup(world: World) -> void:
	current = self
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_sun = world.get_node("Sun")
	# The sun is drawn here, and the engine's sky isn't made anew as it moves.
	_sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_sky = ShaderMaterial.new()
	_sky.shader = load("res://shaders/day_sky.gdshader")
	_sky.set_shader_parameter("moon_map", load("res://assets/textures/sky/moon.jpg"))
	_sky.render_priority = Clouds.PRIORITY
	_sky.set_shader_parameter("puffs", Clouds.puffs_texture())
	NightSky.tell_galaxy(_sky)
	var sheet := QuadMesh.new()
	sheet.size = Vector2(2, 2)
	var view := MeshInstance3D.new()
	view.name = "SunMoonStars"
	view.mesh = sheet
	view.material_override = _sky
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.layers = Clouds.RENDER_LAYER
	# Placed by its shader: never culled.
	view.custom_aabb = AABB(-Vector3.ONE * 20000.0, Vector3.ONE * 40000.0)
	# Behind the clouds, which are drawn at the same priority.
	view.sorting_offset = -90000.0
	add_child(view)
	update()


func _exit_tree() -> void:
	if current == self:
		current = null


func saved() -> Dictionary:
	return { "hour": snappedf(hour, 0.001), "nights": nights }


func restore(from: Dictionary) -> void:
	hour = fposmod(float(from.get("hour", FIRST_HOUR)), 24.0)
	nights = int(from.get("nights", 0))
	update()


## The hour it looks like now.
func shown_hour() -> float:
	return hour if on else STILL_HOUR


## Moves the clock on by seconds of play.
func pass_time(seconds: float) -> void:
	var hours := 9.0
	var minutes := NIGHT_MINUTES
	if hour >= 5.0 and hour < 7.0:
		hours = 2.0
		minutes = DAWN_MINUTES
	elif hour >= 7.0 and hour < 18.0:
		hours = 11.0
		minutes = DAY_MINUTES
	elif hour >= 18.0 and hour < 20.0:
		hours = 2.0
		minutes = DUSK_MINUTES
	var before := hour
	hour += seconds / 60.0 * hours / maxf(minutes, 0.01)
	# The moon changes while it's down.
	if before < 12.0 and hour >= 12.0:
		nights += 1
	hour = fposmod(hour, 24.0)


func _process(delta: float) -> void:
	if on and not stopped:
		pass_time(delta)
	update()


## Works out the look for the hour, and puts the light where it belongs.
func update() -> void:
	var now := shown_hour()
	look = look_at_hour(now)
	var sun_at := _place(now, SUNRISE, SUNSET)
	moon_at = _place(now, MOONRISE, MOONSET)
	var by_day := sun_at.y > 0.0
	var at := sun_at if by_day else moon_at
	light = smoothstep(0.0, sin(deg_to_rad(maxf(FULL_LIGHT_AT, 0.1))), at.y) * (1.0 if by_day else MOONLIGHT * brightness)
	if _for_map:
		return
	var lowest := sin(deg_to_rad(LOWEST_LIGHT))
	var from := Vector3(at.x, 0.0, at.z).normalized() * sqrt(1.0 - lowest * lowest) + Vector3.UP * lowest if at.y < lowest else at
	smooth_toward = from
	if toward.angle_to(from) >= deg_to_rad(LIGHT_STEP):
		toward = from
		_sun.global_basis = Basis.looking_at(-toward, Vector3.UP)
	_sun.light_color = look.light
	# Moonlight's shadows are fainter and softer, by how far into the night it is.
	var night := clampf(float(look.stars), 0.0, 1.0)
	if absf(_sun.shadow_opacity - lerpf(1.0, NIGHT_SHADOW_OPACITY, night)) > 0.01:
		_sun.shadow_opacity = lerpf(1.0, NIGHT_SHADOW_OPACITY, night)
		_sun.shadow_blur = lerpf(1.0, NIGHT_SHADOW_BLUR, night)
	# The sun's shadows are hard, as the pixel look wants; the moon's soft.
	var soft := night > 0.25
	if soft != _soft_shadows:
		_soft_shadows = soft
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW if soft else RenderingServer.SHADOW_QUALITY_HARD)
	_sky.set_shader_parameter("sun_at", sun_at)
	_sky.set_shader_parameter("moon_at", moon_at)
	_sky.set_shader_parameter("sun_size", SUN_SIZE)
	_sky.set_shader_parameter("moon_size", MOON_SIZE)
	_sky.set_shader_parameter("moon_texels", MOON_TEXELS)
	_sky.set_shader_parameter("moon_tones", MOON_TONES)
	_sky.set_shader_parameter("sun_color", (look.light as Color).lerp(Color(1.0, 0.97, 0.86), 0.35 + 0.35 * (1.0 - float(look.plain))))
	# A day's plain sun has a faint glow, a low one a broad warm one.
	_sky.set_shader_parameter("sun_glow", lerpf(0.4, 0.75, float(look.plain)))
	_sky.set_shader_parameter("stars", look.stars)
	_sky.set_shader_parameter("phase", fposmod(nights / maxf(MOON_NIGHTS, 1.0), 1.0))
	_sky.set_shader_parameter("turn", turn())
	_sky.set_shader_parameter("galaxy_light", GALAXY_LIGHT)


## How overcast the sky is, 0 to 1: it hides the sun, moon and stars (Clouds).
func veil(share: float) -> void:
	_veil = share
	_sky.set_shader_parameter("veil", share)


## How much the stars show, 0 to 1: only once the sky is dark.
func stars_shown() -> float:
	return smoothstep(0.2, 1.0, float(look.get("stars", 0.0))) * (1.0 - _veil)


var _soft_shadows := false


## How far the night sky has turned.
func turn() -> float:
	return shown_hour() / 24.0 * TAU


## The world by day while a zone's map is drawn, whatever the hour
## (Minimap._capture, with the game's own view held still meanwhile).
func show_day(wanted: bool) -> void:
	if wanted == _for_map:
		return
	if wanted:
		_was = { "basis": _sun.global_basis, "color": _sun.light_color, "energy": _sun.light_energy }
		_for_map = true
		_sun.global_basis = Basis.looking_at(-_place(STILL_HOUR, SUNRISE, SUNSET), Vector3.UP)
		_sun.light_color = Color.WHITE
		_sun.light_energy = 1.0
	else:
		_for_map = false
		_sun.global_basis = _was.basis
		_sun.light_color = _was.color
		_sun.light_energy = _was.energy


func is_for_map() -> bool:
	return _for_map


## Where something that rises and sets at those hours is, as a direction: up in
## the east, over the south, down in the west, and under the land between.
static func _place(now: float, rise: float, down: float) -> Vector3:
	var up := fposmod(down - rise, 24.0)
	var since := fposmod(now - rise, 24.0)
	var turn := since / up * PI if since <= up else PI + (since - up) / (24.0 - up) * PI
	return Vector3(cos(turn), sin(turn) * CLIMB, SOUTH).normalized()


static func look_at_hour(now: float) -> Dictionary:
	for k in HOURS.size() - 1:
		if now <= HOURS[k + 1][0]:
			var share := smoothstep(float(HOURS[k][0]), float(HOURS[k + 1][0]), now)
			var from := _full(HOURS[k][1])
			var to := _full(HOURS[k + 1][1])
			if share <= 0.0 or from == to:
				return from
			var out := {}
			for key: String in from:
				out[key] = lerp(from[key], to[key], share)
			return out
	return _full("night")


## A look with the colours it doesn't name worked out.
static var _looks := {}
static func _full(which: String) -> Dictionary:
	if not _looks.has(which):
		var made: Dictionary = LOOKS[which].duplicate()
		if not made.has("haze"):
			made.haze = (made.horizon as Color).lerp(made.top, 0.3)
		if not made.has("middle"):
			made.middle = (made.lit as Color).lerp(made.shaded, 0.5)
		_looks[which] = made
	return _looks[which]


## "7:40 pm".
func clock() -> String:
	var minutes := floori(shown_hour() * 60.0)
	var at := minutes / 60
	return "%d:%02d %s" % [12 if at % 12 == 0 else at % 12, minutes % 60, "am" if at < 12 else "pm"]


## The part of the day: "Dawn", "Day", "Dusk" or "Night".
func part() -> String:
	var now := shown_hour()
	return "Dawn" if now >= 5.0 and now < 7.0 else "Day" if now >= 7.0 and now < 18.0 else "Dusk" if now >= 18.0 and now < 20.0 else "Night"
