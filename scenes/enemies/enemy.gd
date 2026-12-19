class_name Enemy
extends CharacterBody3D
## Placeholder enemy. Wanders near its spawn point, chases whoever it has the
## most threat on (the player or a playerbot), auto-attacks in melee, and runs
## home to reset if pulled too far. When killed it stays as its corpse,
## lootable if the player's group tapped it; at its respawn time a new Enemy
## takes its place (_come_back), and the corpse stays on by itself while it
## holds loot (left_behind). Stats, money, loot, respawn time and wander
## distance come from the classic creature entry in data/classic/creatures.json.

enum State { IDLE, CHASE, RETURN, DEAD }

const CREATURES_PATH := "res://data/classic/creatures.json"
static var CREATURE_TYPE_HUMANOID := 7
## Dead units move to this physics layer so their corpses can be clicked.
static var CORPSE_LAYER := 4
static var UNIT_LAYER := 2
## Creature run speed is its SpeedRun times the base run speed of 7 yards/s,
## and walk speed its SpeedWalk times 2.5 yards/s.
static var BASE_RUN_SPEED := 7.0
static var BASE_WALK_SPEED := 2.5
## RandomMovementGenerator in CMaNGOS: wait 0.5 to 10 s between wanders.
static var WANDER_PAUSE_MIN := 0.5
static var WANDER_PAUSE_MAX := 10.0
static var CREATURE_TYPE_BEAST := 1
## ThreatManager in CMaNGOS: a creature changes victim only when another unit
## has 110% of the current victim's threat in melee range, 130% beyond it.
static var THREAT_SWITCH_MELEE := 1.1
static var THREAT_SWITCH_RANGED := 1.3
## Healing draws half its amount as threat (HostileRefManager::threatAssist).
static var HEAL_THREAT := 0.5

@export var acceleration := 60.0
@export var gravity := 19.29
## Seconds to respawn and yards to wander; below zero takes the classic
## spawn's values from the data.
@export var respawn_override := -1.0
## Respawn times are this share of classic's (unlike classic, which with few
## players about leaves hunting grounds empty too long).
static var RESPAWN_SCALE := 0.5
@export var wander_override := -1.0
## Never attacks on sight, whatever its classic faction: it only fights back.
@export var passive := false
## Distance from home that makes it give up and evade.
@export var leash_radius := 60.0
@export var stop_distance := 2.0
var respawn_time := 180.0
## creature_template entry, such as 299 for Young Wolf.
@export var creature_entry := 299

static var _creatures: Dictionary
static var _class_stats: Dictionary

const CLASS_STATS_PATH := "res://data/classic/creature_class_stats.json"
## creature_template Rank: 0 normal, 1 elite, 2 rare elite, 3 boss, 4 rare.
const RANK_NORMAL := 0
const RANK_ELITE := 1
const RANK_BOSS := 3
## What a rank made by "spawn" multiplies a normal creature's health and
## damage by, and its size. The game's own numbers: classic's elite and boss
## templates carry their own stats instead.
const RANK_HEALTH := { RANK_ELITE: 3.0, RANK_BOSS: 15.0 }
const RANK_DAMAGE := { RANK_ELITE: 1.5, RANK_BOSS: 2.5 }
const RANK_SIZE := { RANK_ELITE: 1.2, RANK_BOSS: 1.6 }

var state := State.IDLE:
	set(value):
		state = value
		# Only the dead have per-frame work (_process); it stops itself after.
		if value == State.DEAD:
			set_process(true)
var level := 1
var elite := false
## A boss (classic rank 3, a world boss): its level shows as "??".
var boss := false
## Set before it's added (the dev console's "spawn"): a level to scale the
## creature to (0 keeps the template's), a rank (-1 keeps the template's;
## RANK_NORMAL, RANK_ELITE, RANK_BOSS), and whether it's gone for good once
## its corpse would respawn (and isn't saved).
var level_override := 0
var rank_override := -1
var temporary := false
## What's left on the corpse: { "id", "count" } entries, and copper.
var loot: Array[Dictionary] = []
var loot_money := 0
## Skinned already (Skinning): its loot is its skinning loot, and once that's
## taken the corpse is gone.
var skinned := false
## Unix time (seconds) when a dead enemy comes back. Real time, so it keeps
## counting while the game is closed, like a classic server's respawn timer.
var respawn_at := 0.0
## A corpse whose creature has come back as another Enemy: it stays while it
## holds loot, and EMPTY_CORPSE_TIME after.
var left_behind := false
## Seconds a corpse stays once it's empty and its creature is back (time to
## skin it).
static var EMPTY_CORPSE_TIME := 60.0
## The most corpses left behind with loot on them; past it the oldest go.
static var MOST_LEFT_BEHIND := 200
## Seconds a corpse that's gone is kept, out of sight, before it's freed, so
## nothing still holding it is caught out.
static var FREE_AFTER := 30.0
## Unix time an emptied corpse may go, or 0 while it holds loot.
var _empty_until := 0.0
## The frame a creature last came back on: one a frame, as each is built anew.
static var _came_back_on := -1
## Threat on each player unit fighting it: Combatant -> threat.
var threat: Dictionary = {}
## The first player unit to strike it. Its group gets the kill: XP, quest
## credit and the loot. Others see the creature grey.
var tapped_by: Combatant
## Its classic spellcasting, for creatures whose EventAI casts spells; else null.
var ai: CreatureAI
var _victim: Combatant
## Seconds to the next look around for players to attack (staggered, so
## creatures don't all look on the same frame).
var _aggro_left := randf() * AGGRO_CHECK
## Seconds a creature stands at a wall with its victim out of sight behind it
## (getting no further than HELD_WITHIN yards) before it gives up and goes home.
static var HELD_TIME := 8.0
static var HELD_WITHIN := 2.0
var _held_at := Vector3.INF
var _held_since := 0
static var AGGRO_CHECK := 0.2
## Creatures' aggro radius times this (classic's is 1: about 20 yards at
## equal level); the game's own, shorter.
static var AGGRO_SCALE := 0.65
## Player units by square of the world, GRID yards on a side, made once a
## physics frame, so a creature looking for someone to attack only checks
## the squares around it. Classic's widest aggro radius is 45 yards.
static var GRID := 50.0
## Physics steps between makings of that list: creatures look for players only
## every AGGRO_CHECK seconds.
static var GRID_STEPS := 6
static var _grid: Dictionary = {}
static var _grid_frame := -1
static var _player_at := Vector3.ZERO
## Far from the player (BotManager.DRAW_DISTANCE), the BotManager ticks the creature itself
## within its time budget (BotManager.far_schedule), in bigger steps, with its
## nodes' own per-frame work switched off; far_clock is when it last did.
var _far := false
var far_clock := 0.0

## Seconds left fleeing in a panic (flee), or 0.
var panic_left := 0.0
## Call for help on a pull: who it noted, against whom, and when they come.
static var ASSIST_RADIUS := 5.0
static var ASSIST_DELAY := 2.0
var _assist_left := -1.0
var _assist_receivers: Array[Enemy] = []
var _assist_enemy: Combatant

var _home := Vector3.ZERO
var _data: Dictionary
var _wander_distance := 0.0
var _wander_target := Vector3.ZERO
var _wander_wait := 0.0

@onready var combatant: Combatant = $Combatant
@onready var _visual: Node3D = $Visual
## Beastshape's sheep, while the creature is one (_update_sheep).
var _sheep: BeastModel
## The sheep's wool.
static var SHEEP_WOOL := Color(0.9, 0.88, 0.82)
@onready var _collision: CollisionShape3D = $CollisionShape3D
@onready var _feedback: UnitFeedback = $UnitFeedback
@onready var _sparkle := _build_sparkle()

static var SPARKLE_SPIN := 2.0
## Extra yards around a corpse's body that still count as clicking it.
static var CORPSE_CLICK_MARGIN := 0.2


## A creature_template entry's data from data/classic/creatures.json.
static func creature_data(entry: int) -> Dictionary:
	if _creatures.is_empty():
		_creatures = Mods.read_json(CREATURES_PATH)
	return _creatures.get(str(entry), {})


## Every creature entry in the data (the dev console's "spawn" picks one).
static func creature_entries() -> Array[int]:
	creature_data(0)
	var entries: Array[int] = []
	for key: String in _creatures:
		entries.append(int(key))
	return entries


func _ready() -> void:
	_home = global_position
	_data = creature_data(creature_entry)
	var c := combatant
	c.display_name = _data.Name
	c.min_damage = _data.MinMeleeDmg
	c.max_damage = _data.MaxMeleeDmg
	c.swing_interval = _data.MeleeBaseAttackTime / 1000.0
	c.attack_power = int(_data.MeleeAttackPower)
	c.armor = int(_data.Armor)
	c.melee_crit = CombatRules.NPC_CRIT
	c.dodge = CombatRules.NPC_AVOIDANCE
	c.parry = CombatRules.NPC_AVOIDANCE if int(_data.CreatureType) == CREATURE_TYPE_HUMANOID else 0.0
	var rank := rank_override if rank_override >= 0 else int(_data.Rank)
	elite = rank > 0
	boss = rank == RANK_BOSS
	respawn_time = respawn_override if respawn_override >= 0.0 else float(_data.get("Respawn", 180)) * RESPAWN_SCALE
	_wander_distance = wander_override if wander_override >= 0.0 else float(_data.get("Wander", 0))
	_wander_target = _home
	_wander_wait = randf_range(WANDER_PAUSE_MIN, WANDER_PAUSE_MAX)
	_apply_look()
	if rank_override > 0:
		_visual.scale *= float(RANK_SIZE.get(rank_override, 1.0))
	c.faces_point = _is_facing
	_roll_level()
	c.took_damage.connect(func(amount: int, source: Combatant, _crit: bool) -> void: _on_attacked(source, amount))
	c.avoided.connect(func(_text: String, source: Combatant) -> void: _on_attacked(source, 0))
	c.died.connect(_on_died)
	# Beastshape (the Magus's Polymorph) shows it as a sheep while it lasts.
	c.auras_changed.connect(_update_sheep)
	if not _data.get("Events", []).is_empty():
		ai = CreatureAI.new()
		ai.name = "CreatureAI"
		add_child(ai)
		ai.setup(self, _data)
		ai.on_spawn()


func _physics_process(delta: float) -> void:
	_refresh_frame()
	# Corpses stay where they fell: no gravity or sliding with the corpse shape.
	if state == State.DEAD:
		velocity = Vector3.ZERO
		return
	var destination := global_position

	var speed: float = _data.SpeedRun * BASE_RUN_SPEED
	match state:
		State.IDLE:
			_aggro_left -= delta
			if _aggro_left <= 0.0 and is_aggressive():
				_aggro_left = AGGRO_CHECK
				for unit: PlayerUnit in _units_near():
					if unit.combatant.is_alive() and not unit.combatant.is_feigning_death() \
							and global_position.distance_to(unit.global_position) <= aggro_radius(unit.combatant.level) and combatant.sees(unit.combatant):
						add_threat(unit.combatant, 0.0)
						_start_chase(unit.combatant)
						break
			if state == State.IDLE:
				destination = _wander(delta)
				speed = _data.SpeedWalk * BASE_WALK_SPEED
		State.CHASE:
			_victim = _pick_victim()
			_update_assistance(delta)
			var feared := combatant.fear_source()
			if panic_left > 0.0 and _victim:
				# Fleeing in a panic: away from its victim, without fighting.
				panic_left -= delta
				combatant.attack_target = null
				combatant.enter_combat()
				var flight := global_position - _victim.body.global_position
				flight.y = 0.0
				destination = global_position + (flight.normalized() if flight.length() > 0.1 else Vector3.FORWARD) * 5.0
				_face(destination)
			elif feared:
				# Runs from whoever frightened it, without fighting.
				combatant.attack_target = null
				combatant.enter_combat()
				var away := global_position - feared.body.global_position
				away.y = 0.0
				destination = global_position + (away.normalized() if away.length() > 0.1 else Vector3.FORWARD) * 5.0
				_face(destination)
			elif _victim == null or global_position.distance_to(_home) > leash_radius:
				_start_return()
			else:
				var at := _victim.body.global_position
				combatant.attack_target = _victim
				combatant.enter_combat()
				_victim.enter_combat()
				# Casters stand off to cast, and hold still while casting.
				var seen := combatant.sees(_victim)
				if (global_position.distance_to(at) > stop_distance or not seen) and not (ai and ai.holds_ground(_victim)):
					destination = at
				_face(at)
				# Held up by a wall with its victim behind it: it gives up.
				var now := Time.get_ticks_msec()
				if seen or global_position.distance_to(_held_at) > HELD_WITHIN:
					_held_at = global_position
					_held_since = now
				elif now - _held_since > HELD_TIME * 1000.0:
					_start_return()
		State.RETURN:
			destination = _home
			if Vector2(global_position.x - _home.x, global_position.z - _home.z).length() < 0.5:
				combatant.reset()
				state = State.IDLE
				_wander_target = _home

	speed *= combatant.speed_multiplier() if not combatant.is_rooted() else 0.0
	var offset := destination - global_position
	offset.y = 0.0
	var direction := offset.normalized() if state != State.DEAD and not combatant.is_stunned() else Vector3.ZERO
	if state in [State.IDLE, State.RETURN] and direction != Vector3.ZERO:
		_face(global_position + direction)
	var horizontal := Vector3(velocity.x, 0.0, velocity.z).move_toward(direction * speed, acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	if _far and World.current:
		# Far from the player: along the ground, no collision (as far bots),
		# its long steps stopping where it's going rather than overshooting.
		var reach := minf(Vector2(velocity.x, velocity.z).length() * delta, Vector2(offset.x, offset.z).length())
		var step := global_position + Vector3(velocity.x, 0.0, velocity.z).normalized() * reach
		global_position = Vector3(step.x, World.current.height_at(step.x, step.z, global_position.y), step.z)
		velocity.y = 0.0
		return
	# Standing still on the ground: nothing to move, so no collision work.
	if horizontal == Vector3.ZERO and is_on_floor() and velocity.y <= 0.0:
		velocity.y = 0.0
		return
	if not is_on_floor():
		velocity.y -= gravity * delta
	PlayerUnit.slide_stepping(self, delta)


func set_far(far: bool) -> void:
	if far == _far:
		return
	_far = far
	for node: Node in [self, combatant, ai]:
		if node:
			node.set_physics_process(not far)
	_feedback.set_running(not far)
	if model:
		model.call("set_animating", not far)


## Past the draw distance (BotManager.DRAW_DISTANCE): not drawn.
var hidden := false


func set_hidden(on: bool) -> void:
	if on == hidden:
		return
	hidden = on
	_visual.visible = not on and _sheep == null


## One slow tick for a far creature: what its nodes would do over `delta`.
func far_tick(delta: float) -> void:
	combatant._physics_process(delta)
	if ai:
		ai._physics_process(delta)
	_physics_process(delta)


func is_far() -> bool:
	return _far


## Once a physics frame, for every creature: where the player is, and the
## player units by square.
func _refresh_frame() -> void:
	var frame := Engine.get_physics_frames()
	if _grid_frame >= 0 and frame - _grid_frame < GRID_STEPS:
		return
	_grid_frame = frame
	_grid.clear()
	for node in get_tree().get_nodes_in_group("player_units"):
		if node.is_in_group("player"):
			_player_at = node.global_position
		var key := Vector2i(floori(node.global_position.x / GRID), floori(node.global_position.z / GRID))
		if not _grid.has(key):
			_grid[key] = []
		_grid[key].append(node)


## The living and dead player units in the squares around this creature.
func _units_near() -> Array:
	var near := []
	var cell := Vector2i(floori(global_position.x / GRID), floori(global_position.z / GRID))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for unit in _grid.get(cell + Vector2i(dx, dz), []):
				if is_instance_valid(unit):
					near.append(unit)
	return near


## Idle wandering: walk to a random point near home, pause, pick another.
func _wander(delta: float) -> Vector3:
	if _wander_distance <= 0.0:
		return global_position
	var offset := _wander_target - global_position
	offset.y = 0.0
	if offset.length() > 0.3:
		return _wander_target
	_wander_wait -= delta
	if _wander_wait <= 0.0:
		var angle := randf() * TAU
		var reach := sqrt(randf()) * _wander_distance
		_wander_target = _home + Vector3(cos(angle), 0.0, sin(angle)) * reach
		_wander_wait = randf_range(WANDER_PAUSE_MIN, WANDER_PAUSE_MAX)
	return global_position


## Creatures' looks (size, colour, model, gear) are CreatureLooks in
## data/creatures/; the brigands' band colour, for their leather chests.
const BRIGAND_RED := Color(0.55, 0.12, 0.1)
## The creature's model (HumanoidModel or BeastModel), for creatures whose
## look has one.
var model: Node3D


## Its look read again (ContentWatch, when its CreatureLook is saved): the
## model made afresh at its rank's size, a dead one lying as it was.
func refresh_look() -> void:
	if model:
		model.free()
		model = null
	var body: MeshInstance3D = $Visual/Body
	var nose: MeshInstance3D = $Visual/Nose
	body.visible = true
	nose.visible = true
	body.rotation = Vector3.ZERO
	body.position = Vector3(0, 0.9, 0)
	body.material_override = null
	nose.position = Vector3(0, 1.3, -0.45)
	_feedback.fall_axis = "x"
	_visual.rotation.x = 0.0
	_visual.rotation.z = 0.0
	_apply_look()
	if rank_override > 0:
		_visual.scale *= float(RANK_SIZE.get(rank_override, 1.0))
	if not combatant.is_alive():
		_feedback.show_dead()


func _apply_look() -> void:
	# Out of the target ring's projection (models mark their own meshes).
	Targeting.mark_unit(_visual)
	var look := CreatureLooks.of(creature_entry)
	if look and look.dressed:
		_apply_human_look(look)
		return
	if look and look.model != "":
		_apply_creature_model(look)
		return
	var body: MeshInstance3D = $Visual/Body
	var skin := StandardMaterial3D.new()
	skin.albedo_color = look.color if look else Color(0.75, 0.25, 0.25)
	body.material_override = skin
	if int(_data.CreatureType) == CREATURE_TYPE_BEAST:
		# On all fours: the capsule lies along the facing direction.
		body.rotation.x = PI / 2
		body.position = Vector3(0, 0.5, 0)
		$Visual/Nose.position = Vector3(0, 0.6, -1.0)
		# Dead beasts roll onto their side rather than tipping up on end.
		_feedback.fall_axis = "z"
	_visual.scale = look.size if look else Vector3.ONE


## A beast or humanoid creature with a model of its own (its look's model):
## sized by its look's size over the model's base size, coloured by its colour.
func _apply_creature_model(look: CreatureLook) -> void:
	for part in ["Body", "Nose"]:
		get_node("Visual/" + part).visible = false
	var kind := look.model
	var info := CreatureLooks.model(kind)
	_visual.scale = Vector3.ONE * (look.size.x / (info.base_size if info else 1.0))
	if model:
		return
	var color := look.color
	if info and info.beast:
		var beast := BeastModel.new()
		beast.species = kind
		beast.colors = BeastModel.coat_colors(color, kind)
		model = beast
		_visual.add_child(beast)
		beast.attach_creature(self, combatant)
		return
	var creature := HumanoidModel.new()
	creature.race = kind
	creature.set_appearance({ "body": 0, "skin": 0, "hair": 3, "hair_color": 0, "face": 0 })
	creature.skin_override = color
	creature.creature_gear = look.gear()
	# Rags: a dark loincloth and, on the furred ones, a vest.
	if kind == "harpy":
		# Pale skin, her feathers (wings, crest, thighs, tail) the creature's
		# colour, yellow shins and talons.
		creature.skin_override = Color(0.78, 0.7, 0.66).lerp(color, 0.2)
		creature.outfit = { HumanoidModel.CHEST: creature.skin_override, HumanoidModel.LEGS: color.darkened(0.1),
			HumanoidModel.FEET: Color(0.8, 0.62, 0.28), HumanoidModel.HANDS: creature.skin_override,
			HumanoidModel.WAIST: color.darkened(0.3), "hair_slot": color,
			"patterns": { HumanoidModel.LEGS: HumanoidModel.Pattern.NONE } }
		model = creature
		_visual.add_child(creature)
		creature.attach_creature(self, combatant)
		return
	if kind == "centaur":
		# Weathered skin over a horse's coat in the creature's colour, dark
		# hooves, a black mane and tail.
		creature.skin_override = color.lerp(Color(0.62, 0.45, 0.32), 0.5)
		creature.outfit = { HumanoidModel.CHEST: creature.skin_override, HumanoidModel.HANDS: creature.skin_override,
			HumanoidModel.LEGS: color.darkened(0.15), HumanoidModel.FEET: Color(0.28, 0.24, 0.2),
			HumanoidModel.WAIST: color.darkened(0.45), "hair_slot": Color(0.12, 0.1, 0.08),
			"patterns": { HumanoidModel.LEGS: HumanoidModel.Pattern.NONE } }
		model = creature
		_visual.add_child(creature)
		creature.attach_creature(self, combatant)
		return
	if kind == "barkling":
		# Bark all over in the creature's colour, darker roots, and leaves and
		# moss green, greener on the mire's.
		color = color.lightened(0.3)
		creature.skin_override = color
		creature.outfit = { HumanoidModel.CHEST: color, HumanoidModel.LEGS: color.darkened(0.08),
			HumanoidModel.FEET: color.darkened(0.25), HumanoidModel.HANDS: color.lightened(0.05),
			HumanoidModel.WAIST: color.darkened(0.12), "hair_slot": Color(0.3, 0.5, 0.18).lerp(color, 0.25) }
		var wood := HumanoidModel.Pattern.WOOD
		creature.outfit.patterns = { HumanoidModel.CHEST: wood, HumanoidModel.WRISTS: wood, HumanoidModel.LEGS: wood,
			HumanoidModel.HANDS: wood, HumanoidModel.FEET: wood, HumanoidModel.WAIST: wood }
		model = creature
		_visual.add_child(creature)
		creature.attach_creature(self, combatant)
		return
	if kind == "scarecrow":
		# Sacking in the creature's colour bound in iron hoops, plank boots,
		# straw at the wrists and neck, and the pumpkin head lit orange.
		creature.skin_override = Color(0.92, 0.56, 0.16)
		creature.outfit = { HumanoidModel.CHEST: color, HumanoidModel.LEGS: color.darkened(0.1),
			HumanoidModel.WAIST: color.darkened(0.2), HumanoidModel.FEET: Color(0.42, 0.3, 0.2),
			HumanoidModel.HANDS: Color(0.35, 0.3, 0.16), HumanoidModel.TRIM: Color(0.3, 0.3, 0.32),
			"hair_slot": Color(0.86, 0.73, 0.38) }
		var weave := HumanoidModel.Pattern.WEAVE
		creature.outfit.patterns = { HumanoidModel.CHEST: weave, HumanoidModel.LEGS: weave, HumanoidModel.WAIST: weave,
			HumanoidModel.FEET: HumanoidModel.Pattern.WOOD, HumanoidModel.TRIM: HumanoidModel.Pattern.HAMMERED }
		model = creature
		_visual.add_child(creature)
		creature.attach_creature(self, combatant)
		return
	var rag := color.darkened(0.55)
	creature.outfit = { HumanoidModel.CHEST: color if kind == "mirefin" else rag.lightened(0.15), HumanoidModel.LEGS: rag,
		HumanoidModel.FEET: color, HumanoidModel.HANDS: color, HumanoidModel.WAIST: rag.darkened(0.2),
		HumanoidModel.HAIR: color.darkened(0.4) }
	model = creature
	_visual.add_child(creature)
	creature.attach_creature(self, combatant)


func _apply_human_look(dressed: CreatureLook) -> void:
	for part in ["Body", "Nose"]:
		get_node("Visual/" + part).visible = false
	_visual.scale = Vector3.ONE
	if model:
		return
	# Each brigand its own face: seeded by its place in the world.
	var human := dressed_model(dressed, hash(str(name) + str(creature_entry)))
	model = human
	_visual.add_child(human)
	human.attach_creature(self, combatant)


## A dressed creature look's model (Enemy's and the Gravecaller's thrall's,
## Pet): its race's body with a face from `seed_value`, its gear, and its
## band's colours on its head and chest.
static func dressed_model(dressed: CreatureLook, seed_value: int) -> HumanoidModel:
	var gear := dressed.gear()
	var human := HumanoidModel.new()
	human.race = dressed.model
	var look := HumanoidModel.random_appearance(seed_value)
	look.body = 0 if seed_value % 4 != 0 else 1
	human.set_appearance(look)
	human.creature_gear = gear
	var outfit := HumanoidModel.outfit_for("", seed_value)
	var band := dressed.band
	outfit[HumanoidModel.HEAD] = band
	outfit[HumanoidModel.CHEST] = CharacterLooks.outfits().leather[absi(seed_value) % CharacterLooks.outfits().leather.size()] if band == BRIGAND_RED else band
	outfit[HumanoidModel.LEGS] = Color(0.22, 0.2, 0.2)
	if not gear.has("helm") and dressed.cloak:
		outfit[HumanoidModel.BACK] = band
	human.outfit = outfit
	return human


func face_toward(point: Vector3) -> void:
	_face(point)


func _face(point: Vector3) -> void:
	var offset := point - global_position
	_visual.rotation.y = atan2(-offset.x, -offset.z)


func _is_facing(point: Vector3) -> bool:
	var forward := _visual.global_basis * Vector3.FORWARD
	var offset := point - global_position
	return Vector2(forward.x, forward.z).dot(Vector2(offset.x, offset.z)) >= 0.0


## Pulled: it chases, and creatures of its faction close by may join in.
func _start_chase(enemy: Combatant = null) -> void:
	Sfx.play_at("aggro", global_position)
	var pulled := state == State.IDLE
	state = State.CHASE
	if pulled and enemy:
		_mark_assistance(enemy)


func _update_assistance(delta: float) -> void:
	if _assist_left < 0.0:
		return
	_assist_left -= delta
	if _assist_left > 0.0:
		return
	_assist_left = -1.0
	if is_instance_valid(_assist_enemy) and _assist_enemy.is_alive():
		for other in _assist_receivers:
			if is_instance_valid(other):
				other._join(_assist_enemy)
	_assist_receivers.clear()


## Calling for help on a pull (Creature::MarkCallAssistanceOnPull and
## Unit::TriggerAggroLinkingEvent in CMaNGOS): creatures of the same faction
## within its call-for-help radius (5 yards unless the data gives one) that
## see it, aren't fighting and attack on sight are noted now, and join the
## fight 2 s later if it's still going. Their own pulls can bring in more.
func _mark_assistance(enemy: Combatant) -> void:
	_assist_enemy = enemy
	_assist_receivers = _helpers(_assist_radius())
	_assist_left = ASSIST_DELAY if not _assist_receivers.is_empty() else -1.0


func _assist_radius() -> float:
	var radius := float(_data.get("CallForHelp", 0))
	return radius if radius > 0.0 else ASSIST_RADIUS


## Creatures that would come to its aid: same faction, alive, not fighting,
## not passive, within the radius and in sight.
func _helpers(radius: float) -> Array[Enemy]:
	var found: Array[Enemy] = []
	var faction := int(_data.get("Faction", 0))
	for node in get_tree().get_nodes_in_group("enemies"):
		var other := node as Enemy
		if other == self or other.state != State.IDLE or global_position.distance_squared_to(other.global_position) > radius * radius:
			continue
		if int(other._data.get("Faction", -1)) != faction or not other.combatant.is_alive() or not other.is_aggressive():
			continue
		var eye := Vector3.UP * 1.0
		var query := PhysicsRayQueryParameters3D.create(global_position + eye, other.global_position + eye, 1)
		if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			found.append(other)
	return found


## Called for help (EventAI ACTION_T_CALL_FOR_HELP, Creature::CallForHelp):
## creatures of its faction within the radius join the fight now.
func call_for_help(radius: float) -> void:
	var victim := current_victim()
	if victim == null:
		return
	for other in _helpers(radius if radius > 0.0 else _assist_radius()):
		other._join(victim)


func _join(enemy: Combatant) -> void:
	if state != State.IDLE or not combatant.is_alive() or not is_instance_valid(enemy) or not enemy.is_alive():
		return
	add_threat(enemy, 0.0)
	_start_chase(enemy)


## Runs off in a panic for a while (EventAI ACTION_T_FLEE_FOR_ASSIST, at low
## health for creatures the data scripts that way): it doesn't fight, then
## comes back. Returns whether it could.
func flee(duration: float) -> bool:
	if state != State.CHASE or combatant.is_stunned() or combatant.is_rooted():
		return false
	panic_left = duration
	Chat.monster(combatant.display_name, "tries to run away in fear!", global_position, true)
	return true


func _start_return() -> void:
	state = State.RETURN
	combatant.attack_target = null
	combatant.invulnerable = true
	threat.clear()
	tapped_by = null
	_victim = null
	panic_left = 0.0
	_assist_left = -1.0
	if ai:
		ai.on_leave_combat()


## Adds threat on a player unit, putting it on the threat list.
func add_threat(unit: Combatant, amount: float) -> void:
	if unit == null or not unit.is_player or state == State.DEAD:
		return
	threat[unit] = threat.get(unit, 0.0) + amount


## The living unit with the most threat, keeping the current victim until
## another passes it by the classic margin.
func _pick_victim() -> Combatant:
	# Untyped: a playerbot that left the world is a freed key.
	for unit in threat.keys():
		if not is_instance_valid(unit) or not (unit as Combatant).is_alive():
			threat.erase(unit)
	if not is_instance_valid(_victim):
		_victim = null
	if threat.is_empty():
		return null
	# A taunt holds it on the taunter while it lasts.
	var taunter := combatant.taunted_by()
	if taunter and threat.has(taunter):
		return taunter
	var best: Combatant = null
	for unit: Combatant in threat:
		if best == null or _threat_of(unit) > _threat_of(best):
			best = unit
	if _victim and threat.has(_victim) and best != _victim:
		var margin := THREAT_SWITCH_MELEE if combatant.distance_to(best) <= combatant.melee_range else THREAT_SWITCH_RANGED
		if _threat_of(best) <= _threat_of(_victim) * margin:
			return _victim
	return best


## Goad: the taunter's threat rises to the top of the list (Spell::EffectTaunt),
## and it attacks them.
func taunt(unit: Combatant) -> void:
	_on_attacked(unit, 0)
	var top := 0.0
	for other: Combatant in threat:
		if is_instance_valid(other):
			top = maxf(top, threat[other])
	threat[unit] = maxf(threat.get(unit, 0.0), top)
	_victim = unit


## Threat on a unit, less what Veil of Humility hides for as long as it lasts
## (SPELL_AURA_MOD_TOTAL_THREAT).
func _threat_of(unit: Combatant) -> float:
	return threat[unit] + unit.aura_total(SpellDB.AURA_MOD_TOTAL_THREAT)


## Who it's fighting now, or null.
func current_victim() -> Combatant:
	return _victim if is_instance_valid(_victim) else null


## A player unit left the world (a playerbot removed): off the threat list.
func forget(unit: Combatant) -> void:
	threat.erase(unit)
	if _victim == unit:
		_victim = null
		combatant.attack_target = null
	if tapped_by == unit:
		tapped_by = null


## Healing a unit draws threat from every creature fighting it, half the
## amount healed, split between them.
static func add_heal_threat(healed: Combatant, healer: Combatant, amount: int) -> void:
	var fighting: Array[Enemy] = []
	for node in healed.get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy.state == State.CHASE and enemy.threat.has(healed):
			fighting.append(enemy)
	# The Lanternbearer's Gentle Glow: its heals draw less.
	var gentle := healer.find_aura(func(spell: Dictionary) -> bool: return spell.SpellName == "Gentle Glow" and int(spell.get("Attributes", 0)) & SpellDB.ATTR_PASSIVE != 0)
	var calmer := 1.0 - (float(gentle.amounts[0]) / 100.0 if not gentle.is_empty() else 0.0)
	for enemy in fighting:
		enemy.add_threat(healer, amount * HEAL_THREAT * healer.threat_multiplier(SpellDB.School.HOLY) * calmer / fighting.size())


## Whether someone outside the player's group tapped it: grey to the player.
func is_tapped_by_others() -> bool:
	return tapped_by != null and is_instance_valid(tapped_by) and not Party.has_unit(tapped_by)


## Whether this creature attacks the player on sight. Neutral creatures,
## hostile ones flagged to wait, and ones set `passive` only fight back.
func is_aggressive() -> bool:
	return not passive and ClassicData.aggressive(_data, GameState.race)


## A harmful spell without damage (a fear, a slow) landed: the creature
## fights back as if hit.
func provoke(source: Combatant) -> void:
	_on_attacked(source, 0)


func _on_attacked(source: Combatant, damage: int) -> void:
	if source == null or not source.is_player or state == State.RETURN or state == State.DEAD:
		return
	if tapped_by == null or not is_instance_valid(tapped_by):
		# A pet taps for its owner.
		tapped_by = source.owner_combatant if source.owner_combatant and is_instance_valid(source.owner_combatant) else source
	# Stances change how much threat damage causes.
	add_threat(source, float(damage) * source.threat_multiplier(combatant.last_hit_school))
	if state == State.IDLE:
		_start_chase(source)


## Classic aggro radius: about 20 yards at equal level, one yard less per level
## the player is above it and one more per level below (counted up to 25),
## never under 5 yards. From Creature::GetAttackDistance in CMaNGOS.
## Calm Mind shortens it (SPELL_AURA_MOD_DETECT_RANGE). Unlike classic, all of
## it is scaled by AGGRO_SCALE.
func aggro_radius(player_level: int) -> float:
	var level_difference := maxi(player_level - level, -25)
	return maxf((maxf(20.0 - level_difference, 5.0) + combatant.aura_total(SpellDB.AURA_MOD_DETECT_RANGE)) * AGGRO_SCALE, 0.0)


func has_loot() -> bool:
	return state == State.DEAD and (loot_money > 0 or not loot.is_empty())


## Its classic skinning loot table (SkinningLootId), or 0.
func skinning_loot_id() -> int:
	return int(_data.get("SkinningLootId", 0))


## A corpse with skinning loot not yet skinned, loot left on it or not (its
## tooltip says Skinnable).
func has_skinning() -> bool:
	return state == State.DEAD and visible and not skinned and skinning_loot_id() != 0 \
		and not ProfessionDB.skinning_loot(skinning_loot_id()).is_empty()


## A corpse that can be skinned: it has skinning loot, nothing else left on
## it, and hasn't been skinned (classic's UNIT_FLAG_SKINNABLE once looted).
func skinnable() -> bool:
	return state == State.DEAD and visible and not skinned and not has_loot() and skinning_loot_id() != 0 \
		and not ProfessionDB.skinning_loot(skinning_loot_id()).is_empty()


## Skinned: its skinning loot is rolled onto it, to take like any loot.
func skin() -> void:
	skinned = true
	loot = LootTable.roll_entries(ProfessionDB.skinning_loot(skinning_loot_id()))
	loot_money = 0
	_sparkle.visible = false


## A skinned corpse emptied: out of sight, and gone when its creature is back.
func _check_skinned_empty() -> void:
	if skinned and state == State.DEAD and visible and not has_loot():
		visible = false
		collision_layer = 0


## Level is rolled between the template's min and max, with health scaled
## linearly between the min-level and max-level values.
func _roll_level() -> void:
	if level_override > 0 or rank_override > 0:
		_scale_to_level(level_override if level_override > 0 else int(_data.MinLevel))
		return
	var min_level := int(_data.MinLevel)
	var max_level := int(_data.MaxLevel)
	level = randi_range(min_level, max_level)
	var t := 0.0 if max_level == min_level else float(level - min_level) / (max_level - min_level)
	combatant.level = level
	combatant.max_health = roundi(lerpf(_data.MinLevelHealth, _data.MaxLevelHealth, t))
	combatant.max_mana = roundi(lerpf(_data.get("MinLevelMana", 0), _data.get("MaxLevelMana", 0), t))
	combatant.reset()


## A creature made at any level: its class's base stats at that level, as
## CMaNGOS's Creature::SelectLevel works them out from
## creature_template_classlevelstats with every multiplier 1 (health, mana,
## armor; damage from base damage to 1.5 times it, plus attack power / 14 per
## second of swing, added in Combatant), then a spawned rank's multipliers.
## The template still gives its class, look, spells, speed and faction.
func _scale_to_level(new_level: int) -> void:
	if _class_stats.is_empty():
		_class_stats = Mods.read_json(CLASS_STATS_PATH)
	var table: Array = _class_stats.get(str(int(_data.get("UnitClass", 1))), _class_stats.get("1"))
	level = clampi(new_level, 1, table.size())
	var row: Array = table[level - 1]
	var health_mod: float = RANK_HEALTH.get(rank_override, 1.0)
	var damage_mod: float = RANK_DAMAGE.get(rank_override, 1.0)
	var c := combatant
	c.level = level
	c.max_health = maxi(roundi(float(row[0]) * health_mod), 1)
	c.max_mana = int(row[1])
	c.min_damage = float(row[2]) * damage_mod
	c.max_damage = float(row[2]) * 1.5 * damage_mod
	c.attack_power = roundi(float(row[3]) * damage_mod)
	c.armor = int(row[4])
	c.reset()


## Beastshape: the creature's own look hidden and a sheep shown in its place
## while it's transformed (Combatant.is_transformed).
func _update_sheep() -> void:
	var transformed := combatant.is_transformed() and combatant.is_alive()
	if transformed == (_sheep != null):
		return
	if transformed:
		_sheep = BeastModel.new()
		_sheep.species = "sheep"
		_sheep.colors = BeastModel.coat_colors(SHEEP_WOOL, "sheep")
		_sheep.name = "Sheep"
		add_child(_sheep)
		_sheep.attach_creature(self, combatant)
		Targeting.mark_unit(_sheep)
		Vfx.release(self, SpellDB.School.ARCANE)
	else:
		_sheep.queue_free()
		_sheep = null
		Vfx.release(self, SpellDB.School.ARCANE)
	_visual.visible = not transformed


func _on_died() -> void:
	state = State.DEAD
	# Gravecallers near gather Grave Dust from it.
	GravecallerAbilities.creature_died(self)
	collision_layer = CORPSE_LAYER
	_fit_corpse_shape()
	# The tapping unit's group gets the kill. Loot is only kept for the
	# player's group: bots don't loot.
	if Party.reward_kill(self, tapped_by if tapped_by and is_instance_valid(tapped_by) else null):
		loot = LootTable.roll_creature(int(_data.LootId))
		# What its kin carry for the player's quests (QuestDrops).
		for item: int in QuestDrops.kin_items(self):
			if not loot.any(func(stack: Dictionary) -> bool: return int(stack.id) == item):
				loot.append({ "id": item, "count": 1 })
		# The game's own world drops: bags (WorldDrops).
		loot.append_array(WorldDrops.roll(level, rank_override if rank_override >= 0 else int(_data.Rank)))
		loot_money = LootTable.roll_money(int(_data.MinLootGold), int(_data.MaxLootGold))
	threat.clear()
	_victim = null
	panic_left = 0.0
	_assist_left = -1.0
	if ai:
		ai.on_leave_combat()
	_sparkle.visible = has_loot()
	respawn_at = Time.get_unix_time_from_system() + respawn_time


## Saved state for a dead enemy, or {} while it's alive.
func corpse_state() -> Dictionary:
	if state != State.DEAD or temporary:
		return {}
	var p := global_position
	return {
		"entry": creature_entry,
		"respawn_at": respawn_at, "level": level, "position": [p.x, p.y, p.z],
		"facing": _visual.rotation.y, "loot": loot, "money": loot_money, "skinned": skinned,
	}


## What's dead among some enemies, for the save or a zone built again:
## "corpses" by the name of the creature still to come back, "left_behind"
## those whose creature is back already.
static func saved_corpses(enemies: Array) -> Dictionary:
	var corpses := {}
	var behind := []
	for enemy: Enemy in enemies:
		var corpse := enemy.corpse_state()
		if corpse.is_empty():
			continue
		if not enemy.left_behind:
			corpses[String(enemy.name)] = corpse
		elif enemy.has_loot():
			behind.append(corpse)
	return { "corpses": corpses, "left_behind": behind }


## Puts saved_corpses back among a world's creatures. One whose creature has
## come back since is left beside it while it holds loot.
static func restore_corpses(enemies: Array, saved: Dictionary, world: World) -> void:
	var corpses: Dictionary = saved.get("corpses", {})
	var behind: Array = saved.get("left_behind", []).duplicate()
	for enemy: Enemy in enemies:
		if not corpses.has(String(enemy.name)):
			continue
		var corpse: Dictionary = corpses[String(enemy.name)]
		if float(corpse.respawn_at) > Time.get_unix_time_from_system():
			enemy.restore_corpse(corpse)
		else:
			behind.append({ "entry": enemy.creature_entry }.merged(corpse, true))
	for corpse: Dictionary in behind:
		if creature_data(int(corpse.entry)).is_empty() or _read_loot(corpse.loot).is_empty() and int(corpse.money) <= 0:
			continue
		var at := Vector3(corpse.position[0], corpse.position[1], corpse.position[2])
		var zone := world.zone_at(at)
		var creatures := zone.get_node_or_null("Creatures") if zone else null
		var left: Enemy = load("res://scenes/enemies/enemy.tscn").instantiate()
		left.creature_entry = int(corpse.entry)
		left.name = "Corpse"
		left.position = at
		(creatures if creatures else world).add_child(left, true)
		left.restore_corpse(corpse)
		left._leave_behind()


## Saved loot still in the game (a mod's may be off).
static func _read_loot(saved: Array) -> Array:
	return saved.filter(func(drop: Dictionary) -> bool: return not drop.id is String and not ItemDB.get_item(int(drop.id)).is_empty()) \
		.map(func(drop: Dictionary) -> Dictionary: return { "id": int(drop.id), "count": int(drop.count) })


## Makes it the corpse a saved state tells of.
func restore_corpse(saved: Dictionary) -> void:
	level = int(saved.level)
	combatant.level = level
	combatant.health = 0
	state = State.DEAD
	collision_layer = CORPSE_LAYER
	var at: Array = saved.position
	global_position = Vector3(at[0], at[1], at[2])
	_visual.rotation.y = float(saved.facing)
	loot.assign(_read_loot(saved.loot))
	loot_money = int(saved.money)
	skinned = bool(saved.get("skinned", false))
	respawn_at = float(saved.respawn_at)
	if skinned and not has_loot():
		visible = false
		collision_layer = 0
		return
	_feedback.show_dead()
	_fit_corpse_shape()


## Corpses lie down, so clicks (and loot) need a shape around the fallen body,
## not the standing capsule: a box around its meshes in their final pose.
func _fit_corpse_shape() -> void:
	var fall := Vector3(0.0, _visual.rotation.y, -PI / 2.0) if _feedback.fall_axis == "z" else Vector3(-PI / 2.0, _visual.rotation.y, 0.0)
	var fallen := Transform3D(Basis.from_euler(fall) * Basis.from_scale(_visual.scale), Vector3.ZERO)
	var bounds := AABB()
	var first := true
	for mesh: MeshInstance3D in _visual.find_children("*", "MeshInstance3D", true, false):
		if mesh == _sparkle or _sparkle.is_ancestor_of(mesh):
			continue
		# The mesh's place in the visual, in the visual's fallen pose.
		var box := fallen * (_visual.global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	# Half the fallen body is below the feet; the box stays above the ground.
	var bottom := maxf(bounds.position.y, 0.0)
	bounds.size.y = maxf(bounds.end.y - bottom, 0.3)
	bounds.position.y = bottom
	var shape := BoxShape3D.new()
	shape.size = bounds.size + Vector3.ONE * CORPSE_CLICK_MARGIN
	_collision.shape = shape
	_collision.transform = Transform3D(Basis.IDENTITY, bounds.get_center())


## A corpse's: its loot's sparkle, its creature coming back, and its end.
func _process(delta: float) -> void:
	if state != State.DEAD:
		_sparkle.visible = false
		set_process(false)
		return
	var now := Time.get_unix_time_from_system()
	if has_loot():
		_empty_until = 0.0
	elif _empty_until == 0.0:
		_empty_until = now + EMPTY_CORPSE_TIME
	if not left_behind and now >= respawn_at and _came_back_on != Engine.get_process_frames():
		_came_back_on = Engine.get_process_frames()
		if not temporary:
			_come_back()
		_leave_behind()
	_check_skinned_empty()
	if left_behind and not has_loot() and (not visible or now >= _empty_until):
		_remove()
		return
	_sparkle.visible = has_loot() and not skinned
	if _sparkle.visible:
		_sparkle.rotate_y(SPARKLE_SPIN * delta)


## Its respawn time is up: a new creature, an Enemy of its own, at its home.
## It takes the name, as the spawn is known by it; this one is only a corpse
## from now on.
func _come_back() -> void:
	var fresh: Enemy = load("res://scenes/enemies/enemy.tscn").instantiate()
	fresh.creature_entry = creature_entry
	fresh.passive = passive
	fresh.respawn_override = respawn_override
	fresh.wander_override = wander_override
	fresh.leash_radius = leash_radius
	fresh.level_override = level_override
	fresh.rank_override = rank_override
	fresh.position = (get_parent() as Node3D).to_local(_home) if get_parent() is Node3D else _home
	var spawn_name := name
	name = "%s_corpse" % spawn_name
	fresh.name = spawn_name
	add_sibling(fresh)
	_tell_bots()


## Leaves it as a corpse with no creature to come back from it.
func _leave_behind() -> void:
	left_behind = true
	add_to_group("corpses_left")
	var left := get_tree().get_nodes_in_group("corpses_left")
	if left.size() <= MOST_LEFT_BEHIND:
		return
	var oldest: Enemy = left[0]
	for corpse: Enemy in left:
		if corpse.respawn_at < oldest.respawn_at:
			oldest = corpse
	oldest._remove()


## Takes the corpse out of the world: out of sight and of every list of
## creatures at once, freed FREE_AFTER seconds later.
func _remove() -> void:
	visible = false
	collision_layer = 0
	for group in ["enemies", "corpses_left"]:
		if is_in_group(group):
			remove_from_group(group)
	combatant.remove_from_group("combatants")
	for node: Node in [self, combatant, ai, _feedback]:
		if node:
			node.set_process(false)
			node.set_physics_process(false)
	_tell_bots()
	get_tree().create_timer(FREE_AFTER).timeout.connect(queue_free)


## The BotManager keeps a list of the creatures.
func _tell_bots() -> void:
	var manager := get_tree().get_first_node_in_group("bot_manager") as BotManager
	if manager:
		manager.creatures_changed()


## Tamed by a Ranger: it leaves the world (it is their pet now), and a new
## one comes at its respawn time, with no corpse, loot or XP.
func vanish() -> void:
	state = State.DEAD
	threat.clear()
	tapped_by = null
	_victim = null
	combatant.attack_target = null
	collision_layer = 0
	visible = false
	if ai:
		ai.on_leave_combat()
	respawn_at = Time.get_unix_time_from_system() + respawn_time


## Gold cubes over a corpse that still has loot, standing in for WoW's sparkles.
func _build_sparkle() -> Node3D:
	var sparkle := Node3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * 0.12
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1, 0.85, 0.3)
	mesh.material = material
	for i in 4:
		var cube := MeshInstance3D.new()
		cube.mesh = mesh
		cube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var angle := TAU * i / 4.0
		cube.position = Vector3(cos(angle) * 0.6, 0.4 + 0.15 * (i % 2), sin(angle) * 0.6)
		sparkle.add_child(cube)
	sparkle.visible = false
	add_child(sparkle)
	return sparkle


## Its classic CreatureType (1 beast ... 7 humanoid).
func creature_type() -> int:
	return int(_data.get("CreatureType", 7))
