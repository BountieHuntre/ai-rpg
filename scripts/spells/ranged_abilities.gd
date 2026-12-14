class_name RangedAbilities
extends Node
## Building blocks for ranged and pet classes, for the SpellCaster (no
## class's own abilities, which go in its class's file, as
## SpellswordAbilities). Child of the SpellCaster:
##   Shots (ranged attacks, DmgClass 3): the ranged table (miss, block, crit;
##   no dodge or parry), as CMaNGOS runs them: weapon damage normalised to a
##   2.8-second weapon plus ranged attack power, a share of a weapon hit, flat
##   school damage, threat, debuffs, and an area that rains while channelled.
##   The game has no ammo, so the weapon alone counts (unlike classic).
##   Traps: Summon Object effects set a Trap (scenes/objects/trap.gd) that
##   fires its spell on the first enemy to come near (spells.json "traps").
##   Tracking: one at a time (Track ...), or always on (the professions' Find
##   Herbs and Find Minerals, SPELL_AURA_TRACK_RESOURCES), read by the minimap.
##   Far sight (SPELL_EFFECT_ADD_FARSIGHT): the camera rises over you.
##   Pets: Tame Beast (a channel on a tameable beast of your level or below),
##   Call Pet, Dismiss Pet, Revive Pet and Beast Training (the pet's record:
##   GameState.pet, a bot's `pet_record`; scenes/pets/).
## Spells that fit the SpellCaster's own kinds (self buffs, fear) are left to it.

static var AUTO_SHOT := 75
const ERR_NEED_RANGED := "You need a ranged weapon equipped."
const ERR_NO_PET := "You do not have a pet."
const ERR_PET_OUT := "You already have a pet out."
const ERR_HAVE_PET := "You already have a pet. Stable it or abandon it first."
const ERR_PET_DEAD := "Your pet is dead."
const ERR_PET_ALIVE := "Your pet is alive."
const ERR_NOT_OUT := "Your pet isn't out."
const ERR_NOT_TAMEABLE := "That creature can't be tamed."
const ERR_TOO_HIGH := "That creature is too high level for you to tame."
## Revive Pet brings it back with this share of its health (or its effect's
## value in percent, when higher).
static var REVIVE_SHARE := 0.15
## The pet spells, by name: a class that knows one of them has a pet.
const PET_SPELLS := ["Tame Beast", "Call Pet", "Dismiss Pet", "Revive Pet", "Beast Training", "Talons", "Raise Thrall"]

signal beast_training_requested
## The pet came out, went away, or changed (level, health, abilities).
signal pet_changed
## A trap was just set (FalconerAbilities keeps their count and talents).
signal trap_set(trap: Trap)
## Effects and auras (CMaNGOS SpellEffects, SpellAuraNames).
const EFFECT_WEAPON_DAMAGE := 58
const EFFECT_THREAT := 63
static var EFFECT_ADD_FARSIGHT := 72
static var EFFECT_SUMMON_OBJECT := 104
static var AURA_TRACK_CREATURES := 44
static var AURA_TRACK_RESOURCES := 45
static var AURA_MOD_RANGED_ATTACK_POWER_ATTACKER_BONUS := 127
## Damage classes (SpellDmgClass): ranged attacks.
static var DMG_CLASS_MELEE := 2
static var DMG_CLASS_RANGED := 3
## Normalised ranged weapon speed (Unit::CalculateDamage, normalized ranged).
static var RANGED_NORMAL_SPEED := 2.8
## Far sight: how far out the camera looks from.
static var FAR_SIGHT_DISTANCE := 60.0

var caster: SpellCaster
var _unit: PlayerUnit
var _combatant: Combatant
## A shot raining on the ground: { "spell", "at", "tick", "period", "vfx" }, while channelled.
var _rain: Dictionary = {}
## Tame Beast underway: { "target", "until" }.
var _taming: Dictionary = {}


func _ready() -> void:
	caster = get_parent()
	_unit = caster.get_parent()
	_combatant = _unit.get_node("Combatant")
	# A pet is dismissed when its owner dies; one that was out comes back
	# with them into the world.
	_combatant.died.connect(func() -> void:
		if _unit.pet and is_instance_valid(_unit.pet):
			_unsummon(false))
	_summon_saved.call_deferred()
	# Tame Beast held to its end tames the beast.
	caster.channel_completed.connect(func(spell: Dictionary) -> void:
		if str(spell.get("SpellName", "")) == "Tame Beast" and not _taming.is_empty():
			var tame_target: Combatant = _taming.target if is_instance_valid(_taming.target) else null
			_taming = {}
			if is_instance_valid(tame_target) and tame_target.is_alive():
				_finish_taming(tame_target))


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _level() -> int:
	return _unit.profile.level


## A ranged attack (a shot): it needs a ranged weapon.
static func is_shot(spell: Dictionary) -> bool:
	return int(spell.get("DmgClass", 0)) == DMG_CLASS_RANGED and int(spell.Id) != AUTO_SHOT


static func is_trap(spell: Dictionary) -> bool:
	return SpellDB.has_effect(spell, EFFECT_SUMMON_OBJECT)


## Whether a profile knows a pet spell: it can have a pet (the pet frame,
## bar and stable).
static func has_pets(profile: CharacterProfile) -> bool:
	for id: int in profile.known_spells:
		if str(SpellDB.get_spell(id).get("SpellName", "")) in PET_SPELLS:
			return true
	return false


## Tracking of any kind: Track ... and the professions' Find Herbs and Find
## Minerals (SPELL_AURA_TRACK_RESOURCES); one at a time.
static func is_tracking(spell: Dictionary) -> bool:
	return str(spell.SpellName).begins_with("Track ") or int(spell.get("EffectApplyAuraName1", 0)) == AURA_TRACK_RESOURCES


## The creature type the tracking aura shows (its misc value), or 0.
func tracked_type() -> int:
	for aura in _combatant.auras:
		for i in 3:
			if int(aura.spell.get("EffectApplyAuraName%d" % (i + 1), 0)) == AURA_TRACK_CREATURES:
				return int(aura.spell.get("EffectMiscValue%d" % (i + 1), 0))
	return 0


## The resources Find Herbs and Find Minerals auras show (their misc values,
## the Lock type: 2 herbs, 3 minerals); both when one is always on.
func tracked_resources() -> Array[int]:
	var kinds: Array[int] = []
	for aura in _combatant.auras:
		if int(aura.spell.get("EffectApplyAuraName1", 0)) == AURA_TRACK_RESOURCES:
			kinds.append(int(aura.spell.get("EffectMiscValue1", 0)))
	return kinds


## Why a shot or pet spell can't be used right now, or "".
func problem(spell: Dictionary, target: Combatant) -> String:
	if is_shot(spell) and _combatant.ranged_weapon.is_empty():
		return ERR_NEED_RANGED
	var record := pet_record()
	var out := _unit.pet != null and is_instance_valid(_unit.pet)
	match str(spell.SpellName):
		"Tame Beast":
			if not record.is_empty():
				return ERR_HAVE_PET
			var beast := target.body as Enemy if target else null
			if beast == null or not PetDB.is_tameable(beast.creature_entry):
				return ERR_NOT_TAMEABLE
			if beast.level > _level():
				return ERR_TOO_HIGH
		"Call Pet":
			if record.is_empty():
				return ERR_NO_PET
			if out:
				return ERR_PET_OUT
			if record.get("dead", false):
				return ERR_PET_DEAD
		"Dismiss Pet":
			if not out:
				return ERR_NOT_OUT
		"Revive Pet":
			if record.is_empty():
				return ERR_NO_PET
			if not record.get("dead", false) and not (out and not _unit.pet.combatant.is_alive()):
				return ERR_PET_ALIVE
	return ""


## Carries out a shot, trap, tracking, far sight or pet spell once its cost
## is paid. Returns false for spells it leaves to the SpellCaster.
func cast(spell: Dictionary, target: Combatant) -> bool:
	var me := _combatant
	if is_tracking(spell):
		# One tracking at a time, an always-on (passive) one aside.
		caster._replace_own(spell, me, func(other: Dictionary) -> bool: return is_tracking(other) and not SpellDB.is_passive(other))
		return true
	if is_trap(spell):
		_set_trap(spell)
		return true
	if SpellDB.has_effect(spell, EFFECT_ADD_FARSIGHT):
		_far_sight(spell)
		return true
	match str(spell.SpellName):
		"Tame Beast":
			_taming = { "target": target, "until": _now() + SpellDB.duration(spell, me) }
			set_physics_process(true)
			caster._start_channel(spell, target)
			if target.body is Enemy:
				(target.body as Enemy).provoke(me)
			return true
		"Call Pet":
			_summon(pet_record())
			return true
		"Dismiss Pet":
			_unsummon(true)
			return true
		"Revive Pet":
			var record := pet_record()
			if _unit.pet and is_instance_valid(_unit.pet):
				_unit.pet.queue_free()
				_unit.pet = null
			record.dead = false
			record.health = -1
			_summon(record)
			if _unit.pet:
				var share := SpellDB.effect_value(spell, 0, _level(), me) / 100.0
				_unit.pet.combatant.health = maxi(roundi(_unit.pet.combatant.max_health * maxf(share, REVIVE_SHARE)), 1)
			return true
		"Beast Training":
			beast_training_requested.emit()
			return true
	if not is_shot(spell):
		return false
	# A shot at its target flew there first (SpellCaster); others it hits
	# (Spread Shot's) show the bow drawn and an arrow of their own.
	if target and target != me and caster.flown_shot() != target:
		_unit.combatant.shot.emit(target)
		if not SpellDB.has_effect(spell, SpellDB.EFFECT_PERSISTENT_AREA_AURA):
			_unit.combatant.launch_shot_flight(target)
	if SpellDB.has_effect(spell, SpellDB.EFFECT_PERSISTENT_AREA_AURA):
		var at := caster.landing_point()
		var enemy := _unit.enemy_target()
		if at == Vector3.INF and enemy:
			at = enemy.body.global_position
		if at != Vector3.INF:
			_start_rain(spell, at)
		return true
	if SpellDB.has_effect(spell, EFFECT_THREAT):
		# A shot that only draws threat.
		if _ranged_roll(target) != CombatRules.Outcome.MISS:
			_threat_on(target, SpellDB.effect_value(spell, 0, _level(), me))
		return true
	if SpellDB.has_effect(spell, SpellDB.EFFECT_WEAPON_PERCENT_DAMAGE):
		# A share of a weapon hit, then its aura (a disorient).
		var share := 1.0
		for i in 3:
			if int(spell.get("Effect%d" % (i + 1), 0)) == SpellDB.EFFECT_WEAPON_PERCENT_DAMAGE:
				share = SpellDB.effect_value(spell, i, _level(), me) / 100.0
		if _weapon_shot(spell, target, 0.0, share) and SpellDB.has_effect(spell, SpellDB.EFFECT_APPLY_AURA):
			target.add_aura(spell, me)
			if SpellDB.has_effect(spell, SpellDB.AURA_MOD_STUN, true):
				target.stun(SpellDB.duration(spell, me))
		return true
	if SpellDB.has_effect(spell, SpellDB.EFFECT_NORMALIZED_WEAPON_DMG) or SpellDB.has_effect(spell, EFFECT_WEAPON_DAMAGE):
		var extra := 0.0
		for i in 3:
			if int(spell.get("Effect%d" % (i + 1), 0)) in [SpellDB.EFFECT_NORMALIZED_WEAPON_DMG, EFFECT_WEAPON_DAMAGE]:
				extra += SpellDB.effect_value(spell, i, _level(), me)
		_weapon_shot(spell, target, extra)
		return true
	if SpellDB.has_effect(spell, SpellDB.EFFECT_SCHOOL_DAMAGE):
		# The ranged table, then its school's flat damage.
		var outcome := _ranged_roll(target)
		if outcome != CombatRules.Outcome.MISS:
			var damage := SpellDB.effect_value(spell, 0, _level(), me)
			var crit := outcome == CombatRules.Outcome.CRIT
			damage = _shot_damage(spell, damage, crit)
			target.take_damage(roundi(damage), me, crit, int(spell.get("School", 0)))
			me.proc_event.emit(Combatant.PROC_DONE_RANGED, Combatant.PROC_EX_CRITICAL_HIT if crit else Combatant.PROC_EX_NORMAL, target, spell, roundi(damage))
		return true
	if SpellDB.has_effect(spell, SpellDB.EFFECT_APPLY_AURA):
		# A debuff shot: the shot must hit.
		var outcome := _ranged_roll(target)
		if outcome != CombatRules.Outcome.MISS:
			caster._replace_own(spell, target, func(other: Dictionary) -> bool: return other.SpellName == spell.SpellName, false)
			if SpellDB.has_effect(spell, SpellDB.AURA_MOD_STUN, true):
				target.stun(SpellDB.duration(spell, me))
			if target.body is Enemy:
				(target.body as Enemy).provoke(me)
			me.proc_event.emit(Combatant.PROC_DONE_RANGED, Combatant.PROC_EX_CRIT if outcome == CombatRules.Outcome.CRIT else Combatant.PROC_EX_NORMAL, target, spell, 0)
		return true
	return false


## The ranged table for an ability: a miss shows, the creature turns to fight.
func _ranged_roll(target: Combatant) -> CombatRules.Outcome:
	var me := _combatant
	me.enter_combat()
	var outcome := CombatRules.roll_ranged(me, target)
	if outcome == CombatRules.Outcome.MISS:
		target.avoid("Miss", me)
	if target.body is Enemy:
		(target.body as Enemy).provoke(me)
	return outcome


## Ranged attack power against a target, with what its auras add for attackers.
func _ranged_power(target: Combatant) -> float:
	return _combatant.ranged_attack_power + target.aura_total(AURA_MOD_RANGED_ATTACK_POWER_ATTACKER_BONUS)


## A weapon shot: normalised ranged weapon damage, ranged attack power and
## the ability's bonus, through armour, on the ranged table (or a share of
## it). Returns whether it landed.
func _weapon_shot(spell: Dictionary, target: Combatant, extra: float, share := 1.0) -> bool:
	var me := _combatant
	var weapon := me.ranged_weapon
	var outcome := _ranged_roll(target)
	if outcome == CombatRules.Outcome.MISS:
		return false
	var damage := (randf_range(float(weapon.min), float(weapon.max)) + _ranged_power(target) / 14.0 * RANGED_NORMAL_SPEED + extra) * share
	var crit := outcome == CombatRules.Outcome.CRIT
	damage = _shot_damage(spell, damage, crit)
	damage = CombatRules.reduce_by_armor(damage, target, me)
	if outcome == CombatRules.Outcome.BLOCK:
		target.blocked_attack.emit(me)
		damage = maxf(damage - target.block_value, 0.0)
	target.take_damage(roundi(damage), me, crit)
	me.proc_event.emit(Combatant.PROC_DONE_RANGED, Combatant.PROC_EX_CRITICAL_HIT if crit else Combatant.PROC_EX_NORMAL, target, spell, roundi(damage))
	return true


## A shot's damage after spell modifiers: damage, the crit bonus, and the
## unit's ranged damage percent.
func _shot_damage(spell: Dictionary, damage: float, crit: bool) -> float:
	var me := _combatant
	damage = SpellMods.apply(me, spell, SpellMods.DAMAGE, damage)
	if crit:
		damage *= 1.0 + (CombatRules.MELEE_CRIT_MULTIPLIER - 1.0) * (1.0 + SpellMods.percent(me, spell, SpellMods.CRIT_DAMAGE_BONUS) / 100.0)
	return damage * (1.0 + me.ranged_damage_percent() / 100.0)


func _threat_on(target: Combatant, amount: float) -> void:
	var enemy := target.body as Enemy
	if enemy:
		enemy.provoke(_combatant)
		enemy.add_threat(_combatant, amount)


## Sets a trap at your feet: it arms, then fires its spell on the first
## enemy to come within its radius.
func _set_trap(spell: Dictionary) -> void:
	for i in 3:
		if int(spell.get("Effect%d" % (i + 1), 0)) == EFFECT_SUMMON_OBJECT:
			var info := SpellDB.trap(int(spell.get("EffectMiscValue%d" % (i + 1), 0)))
			if info.is_empty():
				return
			var trap := Trap.new()
			trap.spell = SpellDB.get_spell(int(info.spell))
			trap.radius = float(info.radius)
			trap.owner_unit = _unit
			trap.lifetime = maxf(SpellDB.duration(spell, _combatant), Trap.LIFETIME)
			_unit.get_parent().add_child(trap)
			trap.global_position = _unit.global_position
			trap_set.emit(trap)
	# Every trap shares the cooldown (their spell category).
	caster.start_category_cooldown(spell)
	Sfx.play_at("buff", _unit.global_position)


## A shot that rains on the ground where it was put, every tick hurting
## enemies there, while you channel.
func _start_rain(spell: Dictionary, at: Vector3) -> void:
	var period := 1.0
	for i in 3:
		if int(spell.get("EffectApplyAuraName%d" % (i + 1), 0)) == SpellDB.AURA_PERIODIC_DAMAGE:
			period = maxf(int(spell.get("EffectAmplitude%d" % (i + 1), 1000)) / 1000.0, 0.1)
	var look := Vfx.rain(_unit, at, SpellDB.effect_radius(spell, 0, _combatant), "arrows")
	_rain = { "spell": spell, "at": at, "tick": period, "period": period, "vfx": look }
	set_physics_process(true)
	caster._start_channel(spell, _combatant)


## The pet's record: the player's in GameState; a bot's its own.
func pet_record() -> Dictionary:
	if _unit is Player:
		return GameState.pet
	return _unit.get("pet_record") if _unit.get("pet_record") is Dictionary else {}


func _set_record(record: Dictionary) -> void:
	if _unit is Player:
		GameState.pet = record
	else:
		_unit.set("pet_record", record)


## Brings the pet out beside its owner.
func _summon(record: Dictionary) -> void:
	if record.is_empty() or (_unit.pet and is_instance_valid(_unit.pet)):
		return
	record.out = true
	var pet: Pet = Pet.new()
	pet.setup(_unit, record)
	_unit.get_parent().add_child(pet)
	pet.global_position = _unit.global_position + Basis(Vector3.UP, _unit.facing) * Pet.FOLLOW_OFFSET
	_unit.pet = pet
	# A far bot's pet is far too (Bot.set_far).
	if _unit.get("_far") == true:
		pet.set_far(true)
	pet.changed.connect(func() -> void: pet_changed.emit())
	pet_changed.emit()
	Sfx.play_at("buff", _unit.global_position)


## Sends the pet away (Dismiss Pet, its owner dying); its record keeps it.
func _unsummon(by_choice: bool) -> void:
	var pet: Pet = _unit.pet
	if pet == null or not is_instance_valid(pet):
		return
	var record: Dictionary = pet.saved_record()
	record.out = false
	_set_record(record)
	_unit.pet = null
	pet.queue_free()
	pet_changed.emit()
	if by_choice:
		Sfx.play_at("buff", _unit.global_position)


## A pet that was out comes back when its owner enters the world.
func _summon_saved() -> void:
	var record := pet_record()
	if not record.is_empty() and record.get("out", false) and not record.get("dead", false) and _combatant.is_alive():
		_summon(record)


## Abandons the pet for good (the pet frame's menu).
func abandon_pet() -> void:
	if _unit.pet and is_instance_valid(_unit.pet):
		_unit.pet.queue_free()
	_unit.pet = null
	_set_record({})
	pet_changed.emit()


## Tame Beast held to its end: the beast is the unit's pet, at its own
## level, knowing its abilities, which its owner learns to teach.
func _finish_taming(target: Combatant) -> void:
	var beast := target.body as Enemy
	if beast == null or not beast.combatant.is_alive() or not pet_record().is_empty():
		return
	var record: Dictionary = PetDB.new_record(beast.creature_entry, beast.level)
	if _unit is Player:
		for id: int in record.spells:
			if not id in GameState.pet_spells:
				GameState.pet_spells.append(id)
	var at := beast.global_position
	var player := _unit as Player
	if player and player.targeting.target == beast:
		player.targeting.set_target(null)
	beast.vanish()
	_set_record(record)
	_summon(record)
	if _unit.pet:
		_unit.pet.global_position = at
	if _unit is Player:
		Chat.system("You have tamed %s." % record.name)


func _physics_process(delta: float) -> void:
	if not _taming.is_empty():
		var tame_target: Combatant = _taming.target if is_instance_valid(_taming.target) else null
		# Let go early (moving, another spell, the beast dead): no pet.
		var held := caster.channeling and str(caster.casting.get("SpellName", "")) == "Tame Beast"
		if not held or not is_instance_valid(tame_target):
			_taming = {}
	if _rain.is_empty():
		# Nothing going on: off until a taming or a rain starts.
		if _taming.is_empty():
			set_physics_process(false)
		return
	var spell: Dictionary = _rain.spell
	if not caster.channeling or int(caster.casting.get("Id", 0)) != int(spell.Id):
		Vfx.stop_rain(_rain.get("vfx"))
		_rain = {}
		return
	_rain.tick -= delta
	if _rain.tick > 0.0:
		return
	_rain.tick += _rain.period
	var radius := SpellDB.effect_radius(spell, 0, _combatant)
	var damage := 0.0
	for i in 3:
		if int(spell.get("EffectApplyAuraName%d" % (i + 1), 0)) == SpellDB.AURA_PERIODIC_DAMAGE:
			damage = SpellMods.apply(_combatant, spell, SpellMods.DOT, SpellDB.effect_value(spell, i, _level(), _combatant))
	for node in _unit.get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy.combatant.is_alive() and enemy.global_position.distance_to(_rain.at) <= radius \
				and Combatant.open_between(enemy, _rain.at, enemy.global_position):
			enemy.combatant.take_damage(roundi(damage), _combatant, false, int(spell.get("School", 0)))
			enemy.provoke(_combatant)


## Far sight: the camera rises far over you until you move.
func _far_sight(spell: Dictionary) -> void:
	var camera := _unit.get_viewport().get_camera_3d() as OrbitCamera
	if camera and _unit is Player:
		camera.far_sight(FAR_SIGHT_DISTANCE, SpellDB.duration(spell, _combatant))
