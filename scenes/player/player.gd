class_name Player
extends PlayerUnit

## A bar key pressed on a flyout (Boons): the HUD opens its menu.
signal flyout_pressed(slot: int)
## The player's character, with classic WoW movement. World units are yards.
## W and S run and backpedal, A and D turn, Q and E strafe, Space jumps,
## Num Lock autoruns and / toggles walking. While right-dragging the camera,
## the player faces where it looks and A and D strafe instead.
## Movement is instant, with no acceleration, and there's no steering in the
## air: a jump keeps the direction it started with.

## Classic base speeds in yards per second.
static var RUN_SPEED := 7.0
static var WALK_SPEED := 2.5
static var BACKPEDAL_SPEED := 4.5
## Keyboard turning: 180 degrees per second.
const TURN_RATE := PI
## Jump launch speed and gravity, giving classic WoW's jump arc.
static var JUMP_SPEED := 7.96
static var GRAVITY := 19.29

var autorunning := false
var walking := false
## True while a text field (the dev console) has the keyboard: no movement keys.
var typing := false
## Run speed multiplier, for the dev console's speed command.
var speed_scale := 1.0
## Climbing and sinking speed while flying, before the speed command's scale.
static var FLY_CLIMB_SPEED := 7.0

@onready var progression: Progression = $Progression
@onready var stats: CharacterStats = $CharacterStats
@onready var targeting: Targeting = $Targeting
@onready var spells: SpellCaster = $SpellCaster


func _init() -> void:
	profile = GameState


func _ready() -> void:
	combatant.display_name = GameState.char_name
	apply_race_look()
	add_child(Footsteps.new())
	combatant.faces_point = is_facing
	combatant.took_damage.connect(func(_amount: int, _source: Combatant, _crit: bool) -> void:
		sitting = false
		Inventory.roll_hit_wear()
	)
	combatant.dealt_damage.connect(func(_target: Combatant) -> void: Inventory.roll_hit_wear())
	combatant.avoided.connect(func(text: String, _source: Combatant) -> void:
		if text == "Parry":
			Inventory.roll_avoidance_wear(Inventory.Slot.MAIN_HAND)
		elif text == "Block":
			Inventory.roll_avoidance_wear(Inventory.Slot.OFF_HAND)
	)
	combatant.died.connect(Inventory.lose_durability_on_death)


func enemy_target() -> Combatant:
	return targeting.target_combatant()


func friendly_target() -> Combatant:
	return targeting.friendly_combatant()


## Hides the character in first person.
func set_model_visible(value: bool) -> void:
	_visual.visible = value


func _unhandled_input(event: InputEvent) -> void:
	handle_action(event)


## Bound actions: keys arrive here directly, mouse buttons through the root
## scene (the game view doesn't take mouse input).
func handle_action(event: InputEvent) -> void:
	if Settings.pressed(event, "target_next"):
		targeting.cycle()
	elif Settings.pressed(event, "autorun"):
		autorunning = not autorunning
	elif Settings.pressed(event, "sit"):
		if not flying:
			sitting = not sitting
	elif Settings.pressed(event, "toggle_sheath"):
		toggle_sheath()
	elif Settings.pressed(event, "toggle_walk"):
		walking = not walking
	elif Settings.pressed(event, "move_up") or Settings.pressed(event, "move_down"):
		autorunning = false
	# Buttons of hidden extra bars do nothing.
	for i in GameState.shown_slots():
		if Settings.pressed(event, GameState.slot_action(i)) and GameState.action_bar[i] != 0:
			if SpellDB.is_flyout(GameState.action_bar[i]):
				flyout_pressed.emit(i)
			else:
				spells.cast(GameState.action_bar[i])


func _physics_process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d() as OrbitCamera
	var alive := combatant.is_alive()
	var direction := Vector3.ZERO
	if alive and camera:
		direction = _move_direction(camera, delta)
	_visual.rotation.y = facing

	if flying:
		_fly(camera, direction, alive)
		return
	if sitting and (direction != Vector3.ZERO or (not typing and Input.is_action_just_pressed("jump") and Settings.held("jump"))):
		sitting = false
	if is_on_floor():
		velocity.x = direction.x
		velocity.z = direction.z
		if alive and (not typing and Input.is_action_just_pressed("jump") and Settings.held("jump")):
			velocity.y = JUMP_SPEED
	else:
		velocity.y -= GRAVITY * delta
		# Featherfall: a slow drift down.
		if combatant.has_aura_type(SpellDB.AURA_FEATHER_FALL):
			velocity.y = maxf(velocity.y, -FEATHER_FALL_SPEED)
	slide_stepping(self, delta)


## Flying: the movement keys as on the ground, tilted by the camera's pitch
## while steering with the mouse, Space climbing and Sit (X) sinking; no
## gravity, and still stopped by the world.
func _fly(camera: OrbitCamera, direction: Vector3, alive: bool) -> void:
	sitting = false
	var moving := direction
	if camera and camera.is_steering() and direction != Vector3.ZERO:
		var ahead := Basis(Vector3.UP, facing) * Vector3.FORWARD
		var along := direction.dot(ahead)
		if absf(along) > 0.01:
			moving += Vector3.UP * along * tan(clampf(camera.pitch, -1.3, 1.3))
	var climb := 0.0
	if alive and not typing:
		if Settings.held("jump"):
			climb += 1.0
		if Settings.held("sit"):
			climb -= 1.0
	moving.y += climb * FLY_CLIMB_SPEED * speed_scale
	velocity = moving
	move_and_slide()


## Velocity from the movement keys, already scaled to the right speed.
func _move_direction(camera: OrbitCamera, delta: float) -> Vector3:
	var forward := 0.0 if typing else Settings.axis("move_down", "move_up")
	if autorunning or camera.is_auto_running():
		forward = maxf(forward, 1.0) if forward >= 0.0 else forward
	var turn := 0.0 if typing else Settings.axis("move_left", "move_right")
	var strafe := 0.0 if typing else Settings.axis("strafe_left", "strafe_right")

	if camera.is_steering():
		facing = camera.yaw
		strafe = clampf(strafe + turn, -1.0, 1.0)
	else:
		facing = wrapf(facing - turn * TURN_RATE * delta, -PI, PI)

	var local := Vector3(strafe, 0.0, -forward)
	if local == Vector3.ZERO:
		return Vector3.ZERO
	var speed := RUN_SPEED
	if walking:
		speed = WALK_SPEED
	elif forward < 0.0:
		speed = BACKPEDAL_SPEED
	# Slows (Chilled) and speed-ups from auras.
	if combatant.is_rooted():
		return Vector3.ZERO
	return Basis(Vector3.UP, facing) * local.normalized() * speed * speed_scale * combatant.speed_multiplier()
