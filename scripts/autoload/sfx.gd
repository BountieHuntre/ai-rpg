extends Node
## Plays named sound effects. Each name picks randomly from its files, with a
## little pitch variation so repeats don't sound identical.

const SOUND_DIR := "res://assets/audio/rpg_sfx/"
static var POOL_SIZE := 12
## Every sound plays at a random pitch within this share above or below its
## own, so repeats don't sound the same.
static var PITCH_VARIATION := 0.06
## Every sound's base level: three quarters of the old -6 dB.
const VOLUME_DB := -6.0 + 20.0 * log(0.75) / log(10.0)
## World sounds fade with distance from you: full within NEAR, nothing
## beyond HEARING_RANGE, and a smooth falloff between.
static var NEAR := 4.0
static var HEARING_RANGE := 40.0
## Footsteps carry less far: full only right by you, gone at STEP_RANGE.
static var STEP_NEAR := 1.0
static var STEP_RANGE := 20.0
## World sounds come from where they're made, left or right, in front or
## behind, as heard from your character's head (EAR_HEIGHT yards up) facing
## where the camera looks; this many can sound at once.
static var POOL_3D := 32
static var EAR_HEIGHT := 1.6
## How fully a sound to one side is panned to that side, 0 to 1.
static var PANNING := 0.8

const SOUNDS: Dictionary[String, Array] = {
	"swing": ["res://assets/audio/rpg_sound_pack/swing_1.wav", "res://assets/audio/rpg_sound_pack/swing_2.wav"],
	"parry": ["metal_01", "metal_02", "metal_03"],
	"draw_blade": ["res://assets/audio/rpg_sound_pack/unsheathe_1.wav", "res://assets/audio/rpg_sound_pack/unsheathe_2.wav"],
	"draw_other": ["res://assets/audio/kenney/draw_knife.ogg"],
	"step_grass": ["res://assets/audio/kenney/footstep_grass_000.ogg", "res://assets/audio/kenney/footstep_grass_002.ogg"],
	"step_stone": ["res://assets/audio/fantasy_library/footstep_dirt_00.wav", "res://assets/audio/fantasy_library/footstep_dirt_04.wav", "res://assets/audio/fantasy_library/footstep_dirt_08.wav"],
	"step_wood": ["res://assets/audio/kenney/footstep_wood_000.ogg", "res://assets/audio/kenney/footstep_wood_001.ogg", "res://assets/audio/kenney/footstep_wood_002.ogg", "res://assets/audio/kenney/footstep_wood_003.ogg", "res://assets/audio/kenney/footstep_wood_004.ogg"],
	# Dirt sounds as grass does.
	"step_dirt": ["res://assets/audio/kenney/footstep_grass_000.ogg", "res://assets/audio/kenney/footstep_grass_002.ogg"],
	"window_open": ["res://assets/audio/kenney/book_open.ogg"],
	"window_close": ["res://assets/audio/kenney/book_open.ogg"],
	"click": ["res://assets/audio/kenney/click_002.ogg"],
	"gear": ["res://assets/audio/kenney/drop_leather.ogg"],
	"chest": ["res://assets/audio/kenney/door_open.ogg"],
	"enemy_hurt": ["creature_hurt_01", "creature_hurt_02"],
	"player_hurt": ["metal_01", "metal_02", "metal_03"],
	"enemy_die": ["creature_die_01"],
	"player_die": ["creature_roar_02"],
	"aggro": ["creature_monster_01", "creature_monster_02", "creature_monster_03"],
	"cast": ["spell_01"],
	"bolt_launch": ["spell_fire_01", "spell_fire_02"],
	"bolt_hit": ["spell_fire_07"],
	"heal": ["spell_02"],
	"stun": ["chain_01", "chain_02"],
	"target": ["acquire_target"],
	"error": ["lock_01"],
	"level_up": ["item_gem_04"],
	"coins": ["res://assets/audio/fantasy_library/pickup_gold_00.wav", "res://assets/audio/fantasy_library/pickup_gold_01.wav", "res://assets/audio/fantasy_library/pickup_gold_02.wav", "res://assets/audio/fantasy_library/pickup_gold_03.wav", "res://assets/audio/fantasy_library/pickup_gold_04.wav"],
	"loot": ["item_misc_02"],
	"buff": ["spell_01"],
	"eat": ["item_misc_03"],
	"sell": ["res://assets/audio/fantasy_library/pickup_gold_00.wav", "res://assets/audio/fantasy_library/pickup_gold_02.wav", "res://assets/audio/fantasy_library/pickup_gold_04.wav"],
}

## Playback speed for sounds that need it. Raising speed also raises pitch.
const SPEEDS: Dictionary[String, float] = {
	"target": 5.0,
}

var _players: Array[AudioStreamPlayer] = []


func _ready() -> void:
	# Every button clicks when pressed, wherever it is.
	get_tree().node_added.connect(func(node: Node) -> void:
		if node is BaseButton and not node.has_meta("silent"):
			(node as BaseButton).pressed.connect(play.bind("click"))
	)
	for i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.volume_db = VOLUME_DB
		add_child(player)
		_players.append(player)


## Windows (each a key, `UiStyle.window_key`) and how many of their drag
## handles are shown: a window rebuilding itself drops its handle and makes
## another in the same frame, so it's only opened or closed once the count
## settles (`_settle`).
var _windows_shown: Dictionary[String, int] = {}
var _windows_open: Dictionary[String, bool] = {}
var _settling: Dictionary[String, bool] = {}


## A window's handle came into view (`shown`) or went out of it.
func window_shown(key: String, shown: bool) -> void:
	_windows_shown[key] = maxi(_windows_shown.get(key, 0) + (1 if shown else -1), 0)
	if not _settling.has(key):
		_settling[key] = true
		_settle.call_deferred(key)


func _settle(key: String) -> void:
	_settling.erase(key)
	var shown: bool = _windows_shown.get(key, 0) > 0
	if shown == _windows_open.get(key, false):
		return
	_windows_open[key] = shown
	play("window_open" if shown else "window_close")


## Plays a sound made somewhere in the world from where it's made, quieter
## the further it is from you (the player, or the camera without one), and
## not at all out of earshot (footsteps' earshot is shorter).
func play_at(sound_name: String, at: Vector3, share := 1.0) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var camera := player.get_viewport().get_camera_3d() if player else get_viewport().get_camera_3d()
	if camera == null:
		play(sound_name, share)
		return
	var ear := player.global_position + Vector3.UP * EAR_HEIGHT if player else camera.global_position
	var steps := sound_name.begins_with("step_")
	var loudness := falloff(ear.distance_to(at), STEP_NEAR if steps else NEAR, STEP_RANGE if steps else HEARING_RANGE) * share
	if loudness <= 0.0:
		return
	_place_ear(camera, ear)
	var files: Array = SOUNDS[sound_name]
	if files.is_empty():
		return
	for sound in _players_3d:
		if not sound.playing:
			sound.global_position = at
			_start(sound, sound_name, files, loudness)
			return


## The ear follows the character and camera while sounds play.
func _process(_delta: float) -> void:
	if _ear == null or not is_instance_valid(_ear) or not _ear.is_inside_tree():
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var camera := _ear.get_viewport().get_camera_3d()
	if camera == null:
		return
	var ear := player.global_position + Vector3.UP * EAR_HEIGHT if player else camera.global_position
	_ear.global_transform = Transform3D(camera.global_transform.basis, ear)


## How loud a sound is at a distance, 1 to 0: full within `near`, then fading
## as the square of how far into the hearing range it is.
static func falloff(distance: float, near := NEAR, hearing := HEARING_RANGE) -> float:
	if distance <= near:
		return 1.0
	if distance >= hearing:
		return 0.0
	var t := (distance - near) / (hearing - near)
	return (1.0 - t) * (1.0 - t)


var _players_3d: Array[AudioStreamPlayer3D] = []
var _ear: AudioListener3D


## The ear and the world's sound players, in the game's 3D world (its
## viewport, which must listen), made again when that world is new; then the
## ear put at the character's head facing as the camera does.
func _place_ear(camera: Camera3D, ear: Vector3) -> void:
	var view := camera.get_viewport()
	if _ear == null or not is_instance_valid(_ear) or _ear.get_viewport() != view:
		view.audio_listener_enable_3d = true
		_ear = AudioListener3D.new()
		_ear.name = "Ear"
		_ear.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		view.add_child(_ear)
		_ear.make_current()
		_players_3d.clear()
		for i in POOL_3D:
			var sound := AudioStreamPlayer3D.new()
			sound.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			# Loudness is falloff()'s, set on each play; only the side it's
			# on comes from where it is.
			sound.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
			sound.panning_strength = PANNING
			sound.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
			view.add_child(sound)
			_players_3d.append(sound)
	_ear.global_transform = Transform3D(camera.global_transform.basis, ear)


## Plays a sound at a share of its full volume (1 for interface sounds).
func play(sound_name: String, loudness := 1.0) -> void:
	var files: Array = SOUNDS[sound_name]
	if files.is_empty():
		return
	for player in _players:
		if not player.playing:
			_start(player, sound_name, files, loudness)
			return


## Starts a player (2D or 3D) on one of a sound's files, picked at random, at
## a random pitch near its own and at a share of the effects volume.
func _start(player: Node, sound_name: String, files: Array, loudness: float) -> void:
	var file: String = files.pick_random()
	# A whole path for sounds from other packs, else a name in rpg_sfx.
	player.set("stream", load(file if file.begins_with("res://") else "%s%s.ogg" % [SOUND_DIR, file]))
	var speed: float = SPEEDS.get(sound_name, 1.0)
	player.set("pitch_scale", speed * randf_range(1.0 - PITCH_VARIATION, 1.0 + PITCH_VARIATION))
	var effects: float = Settings.get_value("effects_volume")
	player.set("volume_db", VOLUME_DB + linear_to_db(maxf(effects * loudness, 0.0001)))
	player.call("play")
