class_name BeastModel
extends Node3D
## A beast's model: wolf, boar, bear, spider, the birds, the raptor... (assets/models/<species>/<species>.glb,
## built by tools/models/beasts/build_beasts.py), coloured from slot colours by
## shaders/character.gdshader like HumanoidModel, and animated from the
## creature it stands for: idle, ready, walk, run, attack, hit, death, dead.
## Lighter than HumanoidModel: one mesh and an AnimationPlayer crossfading
## between animations, advanced by hand less often the further off it is.

const SHADER := preload("res://shaders/character.gdshader")
const LOOPS := ["idle", "ready", "walk", "run", "dead"]
## The two-legged ones (tools/models/beasts/build_beasts.py's BIRDS).
const BIRDS := ["tallbird", "swoop", "owl", "falcon"]
## Speeds the walk and run cycles were made for, in yards per second.
static var WALK_SPEED := 2.5
static var RUN_SPEED := 7.0
static var BLEND := 0.15
## How fast a dust devil whirls, in degrees a second, under every animation.
static var DUST_DEVIL_SPIN := 360.0
## How many times its own speed a dying dust devil whirls as it bursts.
static var DUST_DEVIL_BURST_SPIN := 3.0
## Seconds into its death that a dust devil bursts (build_beasts.py's
## DEVIL_BURST frame at 30 a second).
static var DUST_DEVIL_BURST_AT := 0.6
## Beasts whose bones are turned about their own length all the time by
## code rather than by their animations (build_beasts.py's dust devil).
const SPINNING_BONES := { "dust_devil": ["Spin1", "Spin2", "Spin3", "Spin4"] }

static var _scenes: Dictionary = {}

## "wolf", "boar", "bear" or "spider". Set before adding.
var species := "wolf"
## Slot (HumanoidModel's enum) -> colour.
var colors: Dictionary = {}
var _material := ShaderMaterial.new()
var _player: AnimationPlayer
var _meshes: Array[MeshInstance3D] = []
var _body: CharacterBody3D
var _combatant: Combatant
var _anim_time := 0.0
var _loop := ""
## Seconds left of a one-shot (attack, hit, death) before loops resume.
var _busy := 0.0
var _spin_skeleton: Skeleton3D
## [bone index, rest rotation] of each bone turned by `spin`.
var _spin_bones: Array = []
var _spin_angle := 0.0
var _spin_speed := 0.0
var _burst := false
## A dust devil's swirl of dust (Vfx.dust_swirl), on while it whirls.
var _swirl: Node3D


func _init() -> void:
	name = "Model"
	add_to_group("character_models")
	_material.shader = SHADER


func _ready() -> void:
	if not _scenes.has(species):
		var scene: PackedScene = load("res://assets/models/%s/%s.glb" % [species, species])
		var probe: Node = scene.instantiate()
		var player: AnimationPlayer = probe.get_node("AnimationPlayer")
		for anim_name in player.get_animation_list():
			player.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR if anim_name in LOOPS else Animation.LOOP_NONE
		probe.free()
		_scenes[species] = scene
	var model: Node3D = _scenes[species].instantiate()
	add_child(model)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = _material
		mesh.layers = Targeting.UNIT_RENDER_LAYER
		_meshes.append(mesh)
	refresh_graphics()
	_player = model.get_node("AnimationPlayer")
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_anim_time = randf() * 0.1
	var slots := PackedColorArray()
	slots.resize(HumanoidModel.SLOT_COUNT)
	slots.fill(Color.WHITE)
	# Nothing for its skeleton to do on its own each frame (no modifiers).
	for skeleton: Skeleton3D in find_children("*", "Skeleton3D", true, false):
		skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
		for bone_name: String in SPINNING_BONES.get(species, []):
			var bone := skeleton.find_bone(bone_name)
			if bone >= 0:
				_spin_skeleton = skeleton
				_spin_bones.append([bone, skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()])
	if not _spin_bones.is_empty():
		_swirl = Vfx.dust_swirl(self, colors.get(HumanoidModel.SKIN, Color(0.9, 0.8, 0.6)))
	_spin_angle = randf() * TAU
	_spin_speed = deg_to_rad(DUST_DEVIL_SPIN)
	for slot: int in colors:
		slots[slot] = (colors[slot] as Color).srgb_to_linear()
	_material.set_shader_parameter("slot_colors", slots)
	_play_loop("idle")


## The coat, markings, belly, eyes and teeth/tusks from one coat colour.
static func coat_colors(coat: Color, species_name: String) -> Dictionary:
	if species_name == "bat":
		# Dark membranes, pale inner ears and face, glinting red eyes.
		return {
			HumanoidModel.SKIN: coat.lightened(0.1),
			HumanoidModel.HAIR: coat.lerp(Color(0.5, 0.36, 0.34), 0.45),
			HumanoidModel.CHEST: coat.lightened(0.35).lerp(Color(0.78, 0.52, 0.5), 0.35),
			HumanoidModel.EYES: Color(0.85, 0.15, 0.1),
			HumanoidModel.TRIM: Color(0.92, 0.88, 0.76),
		}
	if species_name == "dust_devil":
		# Sand whirling, darker streaks and pale dust through it, grey-brown
		# stones and twigs caught up in it.
		return {
			HumanoidModel.SKIN: coat,
			HumanoidModel.HAIR: coat.darkened(0.15),
			HumanoidModel.CHEST: coat.lightened(0.35),
			HumanoidModel.EYES: coat,
			HumanoidModel.TRIM: Color(0.42, 0.37, 0.32),
		}
	if species_name == "plainsrunner":
		# A pale coat under black stripes, mane and tail tuft.
		return {
			HumanoidModel.SKIN: coat,
			HumanoidModel.HAIR: Color(0.08, 0.07, 0.07),
			HumanoidModel.CHEST: coat.lightened(0.2),
			HumanoidModel.EYES: Color(0.06, 0.05, 0.04),
			HumanoidModel.TRIM: Color(0.15, 0.13, 0.12),
		}
	if species_name == "sheep":
		# White fleece, dark face and legs (Beastshape's sheep).
		return {
			HumanoidModel.SKIN: coat,
			HumanoidModel.HAIR: Color(0.2, 0.18, 0.17),
			HumanoidModel.CHEST: coat.darkened(0.08),
			HumanoidModel.EYES: Color(0.06, 0.05, 0.04),
			HumanoidModel.TRIM: Color(0.25, 0.22, 0.2),
		}
	if species_name in BIRDS:
		# Birds: yellow beak, legs and claws; an owl's great eyes yellow too.
		return {
			HumanoidModel.SKIN: coat,
			HumanoidModel.HAIR: coat.darkened(0.4),
			HumanoidModel.CHEST: coat.lightened(0.35),
			HumanoidModel.EYES: Color(0.95, 0.75, 0.15) if species_name == "owl" else Color(0.08, 0.06, 0.05),
			HumanoidModel.TRIM: Color(0.85, 0.65, 0.25),
		}
	return {
		HumanoidModel.SKIN: coat,
		HumanoidModel.HAIR: coat.darkened(0.45),
		HumanoidModel.CHEST: coat.lightened(0.3) if species_name != "spider" else coat.darkened(0.2),
		HumanoidModel.EYES: Color(0.9, 0.2, 0.1) if species_name == "spider" else Color(0.95, 0.75, 0.15) if species_name == "raptor" 			else Color(0.08, 0.06, 0.05),
		HumanoidModel.TRIM: Color(0.92, 0.88, 0.76),
	}


func attach_creature(body: CharacterBody3D, c: Combatant) -> void:
	_body = body
	_combatant = c
	c.swung.connect(func(_target: Combatant) -> void: _one_shot("attack"))
	c.took_damage.connect(func(_amount: int, _source: Combatant, _crit: bool) -> void:
		if _busy <= 0.0 and c.is_alive():
			_one_shot("hit"))
	c.died.connect(func() -> void:
		_one_shot("death")
		_loop = "dead")


## Character Shadows (HumanoidModel.set_graphics): beasts cast one unless Off.
func refresh_graphics() -> void:
	for mesh in _meshes:
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if HumanoidModel.character_shadows == "Off" \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func set_animating(on: bool) -> void:
	set_process(on)


func set_corpse(on: bool) -> void:
	_material.set_shader_parameter("tint", Color(0.3, 0.28, 0.28, 0.7) if on else Color(0, 0, 0, 0))


func set_flash(on: bool) -> void:
	_material.set_shader_parameter("flash", 1.0 if on else 0.0)


## Shows the creature as already dead (a corpse restored from a save).
func show_dead() -> void:
	_busy = 0.0
	_loop = ""
	_play_loop("dead")


func _process(delta: float) -> void:
	if _combatant:
		_update_state(delta)
	_advance(delta)


func _update_state(delta: float) -> void:
	_busy -= delta
	if _busy > 0.0:
		return
	var c := _combatant
	if not c.is_alive():
		_play_loop("dead")
		return
	var speed := Vector2(_body.velocity.x, _body.velocity.z).length()
	if speed > 0.3:
		var running := speed >= 4.0
		_play_loop("run" if running else "walk")
		_player.speed_scale = clampf(speed / (RUN_SPEED if running else WALK_SPEED), 0.4, 2.0)
		return
	_player.speed_scale = 1.0
	_play_loop("ready" if c.is_in_combat() else "idle")


## Poses a beast with no creature (an NPC's, such as Mist): "idle" or "walk".
func pose(anim: String) -> void:
	if not _combatant:
		_play_loop(anim)


func _play_loop(anim: String) -> void:
	if anim == _loop and _player.current_animation == anim:
		return
	_loop = anim
	_player.play(anim, BLEND)


func _one_shot(anim: String) -> void:
	if not _player or not _player.has_animation(anim):
		return
	_player.speed_scale = 1.0
	_player.play(anim, BLEND * 0.5)
	_busy = _player.get_animation(anim).length
	if anim == "death":
		_player.queue("dead")



var _fade := 1.0


## Fading out at the Draw Distance: 1 drawn, 0 gone (the shader's dither).
func set_fade(amount: float) -> void:
	if amount != _fade:
		_fade = amount
		_material.set_shader_parameter("fade", amount)


## As HumanoidModel._advance: every frame in view, twice a second out of it.
func _advance(delta: float) -> void:
	_anim_time += delta
	var interval := 0.0
	var camera := get_viewport().get_camera_3d()
	if camera:
		var distance := camera.global_position.distance_to(global_position)
		if not camera.is_position_in_frustum(global_position + Vector3.UP * 0.5) and distance > 3.0:
			interval = HumanoidModel.OFF_SCREEN_STEP
	if _anim_time >= interval:
		_player.advance(_anim_time)
		spin(_anim_time)
		_anim_time = 0.0


## Turns the spinning bones on by `delta` seconds, after the animation has
## posed them: a steady whirl; dying, faster and faster till it bursts
## (throwing out its dust, Vfx.dust_burst), then still.
func spin(delta: float) -> void:
	if _spin_bones.is_empty():
		return
	var full := deg_to_rad(DUST_DEVIL_SPIN)
	var anim := _player.current_animation
	if anim == "death" and _player.current_animation_position < DUST_DEVIL_BURST_AT:
		_spin_speed = full * lerpf(1.0, DUST_DEVIL_BURST_SPIN, _player.current_animation_position / DUST_DEVIL_BURST_AT)
	elif anim in ["death", "dead"] or (anim == "" and _burst):
		# Dead (or its death played out with nothing queued): still.
		if anim == "death" and not _burst:
			_burst = true
			Vfx.dust_burst(self, global_position, colors.get(HumanoidModel.SKIN, Color(0.9, 0.8, 0.6)), global_basis.get_scale().x)
		_spin_speed = 0.0
	else:
		_spin_speed = full
		_burst = false
	if _swirl:
		var on := _spin_speed > 0.0 and Vfx.near(self, global_position)
		for p: CPUParticles3D in _swirl.get_children():
			if p.emitting != on:
				p.emitting = on
	_spin_angle = fmod(_spin_angle + _spin_speed * delta, TAU)
	for entry: Array in _spin_bones:
		_spin_skeleton.set_bone_pose_rotation(entry[0], (entry[1] as Quaternion) * Quaternion(Vector3.UP, _spin_angle))
