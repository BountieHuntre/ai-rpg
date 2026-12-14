class_name NightSky
extends MeshInstance3D
## The stars: thousands of little glowing points, scattered over the sky and
## crowded along the band of the galaxy the world is in, which arches right
## across the sky with its bright heart in one place (its dust is drawn behind
## the clouds, day_sky.gdshader). They're in the name labels' view (Nameplates),
## which has the window's own resolution and the game view's depth, so they're
## far finer than the game's pixels and the world still hides them.

## Stars scattered over the whole sky, and along the galaxy's band.
static var STARS := 2400
static var BAND_STARS := 22000
## How much the stars glow round their points.
static var STAR_GLOW := 1.0
## How bright the stars are.
static var STAR_LIGHT := 1.0
## How many of the scattered stars are big shining ones.
static var SHINING := 0.035
## How thick the galaxy's band is, in radians from its middle, and how much
## thicker at its heart.
static var BAND_WIDTH := 0.26
static var HEART_WIDTH := 0.26

## Toward the galaxy's heart when the sky is at a turn of 0, and how its band
## leans there.
const HEART := Vector3(0.42, 0.6, -0.68)
const LEAN := 0.95
const TINTS := [Color(0.62, 0.75, 1.0), Color(0.8, 0.88, 1.0), Color(1.0, 0.97, 0.92), Color(1.0, 0.86, 0.66), Color(1.0, 0.7, 0.55), Color(0.82, 0.7, 1.0)]

static var _made: ArrayMesh
var _look := ShaderMaterial.new()


## The galaxy's [heart, along, up], square to each other.
static func galaxy() -> Array[Vector3]:
	var heart := HEART.normalized()
	var right := heart.cross(Vector3.UP).normalized()
	var up := right.cross(heart).normalized()
	var along := (right * cos(LEAN) + up * sin(LEAN)).normalized()
	return [heart, along, heart.cross(along).normalized()]


static func tell_galaxy(look: ShaderMaterial) -> void:
	var ways := galaxy()
	look.set_shader_parameter("galaxy_heart", ways[0])
	look.set_shader_parameter("galaxy_along", ways[1])
	look.set_shader_parameter("galaxy_up", ways[2])
	look.set_shader_parameter("galaxy_width", BAND_WIDTH)
	look.set_shader_parameter("galaxy_heart_width", HEART_WIDTH)


func _init() -> void:
	name = "Stars"
	if _made == null:
		_made = _strew()
	mesh = _made
	_look.shader = load("res://shaders/night_sky.gdshader")
	# Under the names.
	_look.render_priority = -10
	material_override = _look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Placed by its shader: never culled.
	custom_aabb = AABB(-Vector3.ONE * 20000.0, Vector3.ONE * 40000.0)
	visible = false


## Every star a square of its own in one mesh, the same each time.
static func _strew() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	var ways := galaxy()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in STARS:
		var y := rng.randf_range(-1.0, 1.0)
		var turn := rng.randf() * TAU
		var at := Vector3(cos(turn) * sqrt(1.0 - y * y), y, sin(turn) * sqrt(1.0 - y * y))
		var bright := 0.35 + 0.65 * pow(rng.randf(), 2.0)
		var reach := lerpf(3.0, 8.5, bright)
		if rng.randf() < SHINING:
			bright = 1.0
			reach = rng.randf_range(14.0, 30.0)
		_star(tool, at, reach, bright, rng)
	for i in BAND_STARS:
		# Half crowd round the heart, the rest run all the way round.
		var l := rng.randfn(0.0, 0.75) if rng.randf() < 0.5 else rng.randf_range(-PI, PI)
		var width := BAND_WIDTH + HEART_WIDTH * exp(-pow(l / 0.85, 2.0))
		var b := rng.randfn(0.0, width * 0.62)
		var at := (ways[0] * cos(l) + ways[1] * sin(l)) * cos(b) + ways[2] * sin(b)
		var bright := 0.26 + 0.7 * pow(rng.randf(), 3.0)
		_star(tool, at, lerpf(2.6, 7.0, bright), bright, rng)
	return tool.commit()


static func _star(tool: SurfaceTool, at: Vector3, reach: float, bright: float, rng: RandomNumberGenerator) -> void:
	var color: Color = TINTS[rng.randi() % TINTS.size()]
	color.a = bright
	var number := rng.randf()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		tool.set_color(color)
		tool.set_uv(corner)
		tool.set_uv2(Vector2(reach, number))
		tool.add_vertex(at)


func _process(_delta: float) -> void:
	var day := DayCycle.current
	var shine := day.stars_shown() if day != null else 0.0
	visible = shine > 0.01
	if not visible:
		return
	_look.set_shader_parameter("shine", shine * STAR_LIGHT)
	_look.set_shader_parameter("glow", STAR_GLOW)
	_look.set_shader_parameter("turn", day.turn())
	_look.set_shader_parameter("moon_at", day.moon_at)
	_look.set_shader_parameter("moon_size", DayCycle.MOON_SIZE)
	var picture := day.clouds_picture
	_look.set_shader_parameter("clouded", picture != null)
	if picture != null:
		_look.set_shader_parameter("clouds", picture)
