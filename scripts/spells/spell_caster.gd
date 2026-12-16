class_name SpellCaster
extends Node
## Casts a player character's classic WoW spells: checks, global cooldown,
## cooldowns, cast times, channels and spells' effects by kind, asking each
## class's own file and the building blocks (MeleeAbilities, RangedAbilities)
## first. Formulas follow the CMaNGOS classic code; see
## data/classic/SOURCE.md.
## Must be a child of a PlayerUnit: the Player, or a playerbot, whose AI picks
## its targets.

signal failed(message: String)
## SPELL_EFFECT_SKINNING: the Skinning spell.
static var EFFECT_SKINNING := 95
## A profession's spell (Smelting, Enchanting) asks for its trade skill window.
signal trade_skill_requested(profession: String)
## A spell cast on an item (Disenchant) asks for one to be picked.
signal item_pick_requested(spell_id: int)
## A spell was cast (its cast time done, or an instant), before its effects.
signal spell_finished(spell: Dictionary)
## A spell cast at a place (SpellDB.is_ground_targeted) is waiting for the
## player to pick it with the mouse (Targeting.begin_ground); cast_at casts it.
signal ground_target_requested(id: int)
## A channel held to its end (Tame Beast tames on it).
signal channel_completed(spell: Dictionary)

## Classic error messages.
const ERR_NOT_READY := "Spell is not ready yet."
const ERR_IN_PROGRESS := "Another action is in progress"
const ERR_NO_MANA := "Not enough mana"
const ERR_NO_TARGET := "You have no target."
const ERR_RANGE := "Out of range."
const ERR_FACING := "Target needs to be in front of you."
const ERR_LINE_OF_SIGHT := "Target not in line of sight"
const ERR_MOVING := "Can't do that while moving"
const ERR_DEAD_TARGET := "Invalid target"
const ERR_NOTHING_TO_DISPEL := "Nothing to dispel"
const ERR_PASSIVE := "That ability is passive."
## Seconds before the Homing Token can be used again. Classic's is an hour
## (the spell's CategoryRecoveryTime); here it's 15 minutes.
static var HOMING_TOKEN_COOLDOWN := 900.0
## InterruptFlags: taking damage delays the cast.
const INTERRUPT_DAMAGE_PUSHBACK := 0x02
const ERR_IN_COMBAT := "You are in combat"
const ERR_ITEM_NOT_READY := "Item is not ready yet."
const ERR_CANT_YET := "You can't do that yet"
const ERR_SHAPESHIFTED := "You can't do that while shapeshifted."
## item_template spelltrigger: 0 is "Use:".
static var ITEM_SPELL_ON_USE := 0

static var WORLD_LAYER := 1
static var EYE_HEIGHT := 1.2
## SPELL_AURA_MOD_SPELL_CRIT_CHANCE_SCHOOL (Sacred Power).
static var AURA_MOD_SPELL_CRIT_SCHOOL := 71

## The spell being cast or channeled, or {} when not casting.
var casting: Dictionary = {}
## True while `casting` is a channel (Mind Rend, Falling Stars): its effect
## already landed and lasts while the caster holds still.
var channeling := false

var _cast_left := 0.0
var _cast_total := 0.0
var _cast_target: Combatant
## The cast was begun at someone, not just anywhere.
var _cast_aimed := false
var _pushbacks := 0
var _gcd_left := 0.0
var _gcd_total := 1.5
## Spell id -> seconds of cooldown left.
var _cooldowns: Dictionary = {}
## Item spell category -> seconds left.
var _item_cooldowns: Dictionary = {}
## The bag slot of an item being cast that's used up when its spell lands.
var _item_ref: Dictionary = {}
## The spell of the item being used, which costs no mana.
var _item_spell := 0
## Combat-driven effects: enchant and on-hit procs, the Spellsword's Reprisal.
var _procs := SpellProcs.new()
## Melee building blocks: forms and stances, rage, next-swing attacks, rushing in.
var _melee := MeleeAbilities.new()
## The Spellsword's: forms, Edges, Resonance and Release.
var _spellsword := SpellswordAbilities.new()
## The Falconer's: the falcon, shots that hit several, traps' talents.
var _falconer := FalconerAbilities.new()
## The Gravecaller's: the thrall, Grave Dust, its areas and talents.
var _gravecaller := GravecallerAbilities.new()
## The Lanternbearer's: heals, wards, Kindling and its talents.
var _lanternbearer := LanternbearerAbilities.new()
## Ranged building blocks: shots, traps, tracking, far sight, pets.
var _ranged := RangedAbilities.new()

@onready var _unit: PlayerUnit = get_parent()


## A quest item's spell being cast (QuestSpells), and what it's used on.
## Where the ground-targeted spell being cast lands (Vector3.INF for none):
## the point picked for it (cast_at), held through its cast time.
var _ground_point := Vector3.INF
var _cast_ground := Vector3.INF
var _landing := Vector3.INF
var _quest_spell := 0
var _quest_target: Node3D


func _ready() -> void:
	# The Player's own @onready references aren't set yet while children are readied.
	var combatant: Combatant = $"../Combatant"
	_procs.name = "SpellProcs"
	add_child(_procs)
	_melee.name = "MeleeAbilities"
	add_child(_melee)
	_spellsword.name = "SpellswordAbilities"
	add_child(_spellsword)
	_ranged.name = "RangedAbilities"
	add_child(_ranged)
	_falconer.name = "FalconerAbilities"
	add_child(_falconer)
	_ranged.trap_set.connect(_falconer.on_trap_set)
	_gravecaller.name = "GravecallerAbilities"
	add_child(_gravecaller)
	_lanternbearer.name = "LanternbearerAbilities"
	add_child(_lanternbearer)
	var talent_procs := TalentProcs.new()
	talent_procs.name = "TalentProcs"
	add_child(talent_procs)
	combatant.took_damage.connect(func(amount: int, _source: Combatant, _crit: bool) -> void:
		if amount > 0:
			_push_back()
	)
	# Stuns and interrupt effects cut a cast short, as they do a creature's.
	combatant.stunned.connect(_interrupt)
	combatant.interrupt_requested.connect(func(_lockout: float) -> void: _interrupt())


func _interrupt() -> void:
	if casting.is_empty():
		return
	if channeling:
		_stop_channel()
	else:
		casting = {}
	_action = Callable()
	_action_spell = 0
	_unit.combatant.is_casting = false
	_unit.combatant.cast_interrupted.emit()
	failed.emit("Interrupted")


## Starts casting a known spell, or reports why it can't.
func cast(id: int) -> void:
	var me := _unit.combatant
	if not me.is_alive() or not id in _unit.profile.known_spells:
		return
	if id == SpellDB.ATTACK:
		_toggle_attack()
		return
	if id == SpellDB.SHOOT or id == RangedAbilities.AUTO_SHOT:
		toggle_shoot()
		return
	var spell := SpellDB.get_spell(id)
	_item_ref = {}
	_item_spell = 0
	# Disenchant is cast on an item the player picks (Enchanting).
	if SpellDB.has_effect(spell, Enchanting.EFFECT_DISENCHANT):
		item_pick_requested.emit(id)
		return
	# Skinning is done by right-clicking a looted corpse (Skinning).
	if SpellDB.has_effect(spell, EFFECT_SKINNING):
		failed.emit("Right-click a looted corpse to skin it.")
		return
	# A profession's window (Smelting, Enchanting) opens rather than casts.
	if SpellDB.has_effect(spell, Crafting.EFFECT_TRADE_SKILL):
		var profession := Professions.profession_of_spell(id)
		if not profession.is_empty():
			trade_skill_requested.emit(profession)
		return
	# Clicking the stance you're already in does nothing, as in classic.
	var form := SpellDB.stance_form(spell)
	if form != 0 and SpellDB.uses_rage(spell) and form == current_form():
		return
	var target := _pick_target(spell)
	var problem := _find_problem(spell, target, true)
	if not problem.is_empty():
		_ground_point = Vector3.INF
		failed.emit(problem)
		return
	# A spell cast at a place: the player picks it with the mouse first; a bot
	# aims at its enemy.
	var point := _ground_point
	_ground_point = Vector3.INF
	if SpellDB.is_ground_targeted(spell) and point == Vector3.INF:
		if _unit is Player:
			ground_target_requested.emit(id)
			return
		var enemy := _unit.enemy_target()
		if enemy == null or not enemy.is_alive():
			failed.emit(ERR_NO_TARGET)
			return
		point = enemy.body.global_position
		if _unit.global_position.distance_to(point) > SpellDB.spell_range(spell, me):
			failed.emit(ERR_RANGE)
			return
	# A new spell ends a channel.
	if channeling:
		_stop_channel()
	# Casting stands you up.
	_unit.sitting = false
	var gcd := SpellDB.global_cooldown(spell)
	if gcd > 0.0:
		_gcd_left = gcd
		_gcd_total = gcd
	var time := _lanternbearer.cast_time(spell, SpellDB.cast_time(spell, me))
	if time > 0.0:
		Sfx.play_at("cast", _unit.global_position)
		casting = spell
		_unit.combatant.is_casting = true
		_pushbacks = 0
		_cast_left = time
		_cast_total = time
		_cast_target = target
		_cast_aimed = target != null
		_cast_ground = point
	else:
		_landing = point
		_finish(spell, target)
		_landing = Vector3.INF


## Casts a ground-targeted spell at a place, if it's within the spell's range.
func cast_at(id: int, point: Vector3) -> void:
	var spell := SpellDB.get_spell(id)
	if _unit.global_position.distance_to(point) > SpellDB.spell_range(spell, _unit.combatant):
		failed.emit(ERR_RANGE)
		return
	_ground_point = point
	cast(id)
	_ground_point = Vector3.INF


## Where the ground-targeted spell now landing was aimed, or Vector3.INF.
func landing_point() -> Vector3:
	return _landing


## Why a known spell can't be cast at its target right now, or "" if it can.
## Playerbots ask before casting.
func problem(id: int) -> String:
	var spell := SpellDB.get_spell(id)
	return _find_problem(spell, _pick_target(spell), true)


## How far the cast has got, 0 to 1; a channel's bar runs down instead.
func cast_fraction() -> float:
	if casting.is_empty():
		return 0.0
	return _cast_left / _cast_total if channeling else 1.0 - _cast_left / _cast_total


## How much of a spell's cooldown (or the global cooldown) is left, 1 to 0.
func cooldown_fraction(id: int) -> float:
	var spell := SpellDB.get_spell(id)
	var fraction := 0.0
	if SpellDB.global_cooldown(spell) > 0.0:
		fraction = _gcd_left / _gcd_total
	var total := SpellDB.cooldown(spell, _unit.combatant)
	if total > 0.0:
		fraction = maxf(fraction, _cooldowns.get(id, 0.0) / total)
	return fraction


## What a spell costs this caster now.
func mana_cost(spell: Dictionary) -> int:
	# Spells cast from an item cost nothing (Spell::CalculatePowerCost).
	if _item_spell != 0 and int(spell.get("Id", 0)) == _item_spell:
		return 0
	if _spellsword.costs_nothing(spell) or _lanternbearer.costs_nothing(spell):
		return 0
	return SpellDB.mana_cost(spell, ClassicData.base_mana(_unit.profile.char_class, _unit.profile.level), _unit.combatant)


## The ability waiting for the next swing, or {}: its button glows.
func queued_swing() -> Dictionary:
	return _melee.queued


## The form or stance the caster is in (SpellDB.stance_form), or 0.
func current_form() -> int:
	return _melee.current_form()


## Talents' extra crit chance for a spell: for the spell itself (SpellMods)
## and for its school (Sacred Power for Holy).
func _talent_crit(spell: Dictionary) -> float:
	var me := _unit.combatant
	return SpellMods.flat(me, spell, SpellMods.CRITICAL_CHANCE) + me.aura_total(AURA_MOD_SPELL_CRIT_SCHOOL, 1 << int(spell.get("School", 0)))


## Whether the current target is out of the spell's range, for the action bar.
func out_of_range(id: int) -> bool:
	var spell := SpellDB.get_spell(id)
	if id == SpellDB.SHOOT or id == RangedAbilities.AUTO_SHOT:
		var shot_at := _unit.enemy_target()
		return shot_at != null and not _unit.combatant.ranged_weapon.is_empty() \
			and _unit.combatant.distance_to(shot_at) > float(_unit.combatant.ranged_weapon.range)
	if id == SpellDB.ATTACK or SpellDB.target_type(spell) != SpellDB.TARGET_ENEMY:
		return false
	var target := _unit.enemy_target()
	if target == null:
		return false
	var distance := _unit.combatant.distance_to(target)
	return distance > SpellDB.spell_range(spell, _unit.combatant) or distance < SpellDB.min_range(spell)


func _physics_process(delta: float) -> void:
	_unit.combatant.is_casting = not casting.is_empty()
	_gcd_left = maxf(_gcd_left - delta, 0.0)
	# Cooldowns that ran out are dropped, so idle casters have nothing to count.
	for id: int in _cooldowns.keys():
		_cooldowns[id] -= delta
		if _cooldowns[id] <= 0.0:
			_cooldowns.erase(id)
	for category: int in _item_cooldowns.keys():
		_item_cooldowns[category] = maxf(_item_cooldowns[category] - delta, 0.0)
	if casting.is_empty():
		return
	if channeling:
		_cast_left -= delta
		var held := _cast_target != null and is_instance_valid(_cast_target) and _cast_target.is_alive()
		if _unit.is_moving() or not _unit.combatant.is_alive() or not held:
			_stop_channel()
		elif _cast_left <= 0.0:
			var held_spell := casting
			casting = {}
			channeling = false
			channel_completed.emit(held_spell)
		return
	if _unit.is_moving() or not _unit.combatant.is_alive():
		casting = {}
		_action = Callable()
		_action_spell = 0
		failed.emit("Interrupted")
		return
	_cast_left -= delta
	if _cast_left <= 0.0:
		var spell := casting
		casting = {}
		# A cast_action (gathering, smelting) does its own work.
		if _action_spell == int(spell.Id) and _action.is_valid():
			var done := _action
			_action = Callable()
			_action_spell = 0
			spell_finished.emit(spell)
			done.call()
			return
		# The target may have left the world (a pet put away, a bot gone).
		var gone := not is_instance_valid(_cast_target)
		if gone:
			_cast_target = null
		# A quest item's spell checks its own needs (its target is the beast or
		# grave QuestSpells found, not the caster the cast was held on).
		var problem: String = QuestSpells.problem(_unit, spell) if _quest_spell == int(spell.Id) else _find_problem(spell, _cast_target, false)
		if gone and _cast_aimed and problem.is_empty():
			problem = ERR_NO_TARGET
		if problem.is_empty():
			_landing = _cast_ground
			_finish(spell, _cast_target)
			_landing = Vector3.INF
			_use_up_item()
		else:
			failed.emit(problem)


## Spell::Delayed in CMaNGOS: each hit taken while casting a spell with the
## DAMAGE_PUSHBACK interrupt flag sets the cast back 1.0 s, then 0.8, 0.6, 0.4
## and 0.2 s for every later hit, never past the start of the cast.
## Talents may resist it: Mending Focus (SpellMods NOT_LOSE_CASTING_TIME) and
## Steady Casting (SPELL_AURA_RESIST_PUSHBACK), as a chance in percent.
func _push_back() -> void:
	if casting.is_empty() or channeling or int(casting.get("InterruptFlags", 0)) & INTERRUPT_DAMAGE_PUSHBACK == 0:
		return
	var me := _unit.combatant
	var resist := SpellMods.apply(me, casting, SpellMods.NOT_LOSE_CASTING_TIME, 100.0) - 100.0 + me.aura_total(SpellDB.AURA_RESIST_PUSHBACK)
	if resist > 0.0 and randf() * 100.0 < resist:
		return
	var delay := 1.0 - 0.2 * _pushbacks if _pushbacks < 5 else 0.2
	_pushbacks += 1
	_cast_left = minf(_cast_left + delay, _cast_total)


## Attack: starts or stops fighting the target, as start_auto_attack does
## (a Falconer shoots it).
func _toggle_attack() -> void:
	var me := _unit.combatant
	if me.attack_target or me.shoot_target:
		me.attack_target = null
		me.stop_shooting()
		return
	var target := _unit.enemy_target()
	if target == null or not target.is_alive():
		failed.emit(ERR_NO_TARGET)
		return
	start_auto_attack(target)


## Whether its class fights with its ranged weapon rather than in melee (the
## Falconer), when it holds one that isn't a wand.
func prefers_ranged() -> bool:
	var weapon: Dictionary = _unit.combatant.ranged_weapon
	return ClassicData.rules_class(_unit.profile.char_class) == ClassicData.CharClass.FALCONER 		and not weapon.is_empty() and int(weapon.get("kind", 0)) != Inventory.WEAPON_SUBCLASS_WAND


## Starts fighting a target: shooting it when `ranged` (by default, when its
## class prefers ranged) and a shot can reach it, else swinging at it. Keeps
## on as it is if it's already fighting that target that way.
func start_auto_attack(target: Combatant, ranged: Variant = null) -> void:
	var me := _unit.combatant
	if target == null or not target.is_alive():
		return
	var shoot: bool = prefers_ranged() if ranged == null else bool(ranged)
	if shoot and me.shot_problem(target).is_empty():
		if me.shoot_target != target:
			me.start_shooting(target)
		return
	if me.attack_target != target:
		me.stop_shooting()
		me.attack_target = target


## A harmful spell cast at an enemy starts the player fighting it: a ranged
## ability (DmgClass 3) by shooting, a melee one (2) by swinging, anything
## else as its class fights (start_auto_attack).
func _attack_after(spell: Dictionary, target: Combatant) -> void:
	if not _unit is Player or target == null or target == _unit.combatant or not target.body is Enemy:
		return
	if SpellDB.target_type(spell) != SpellDB.TARGET_ENEMY or not target.is_alive():
		return
	match int(spell.get("DmgClass", 0)):
		3:
			start_auto_attack(target, true)
		2:
			start_auto_attack(target, false)
		_:
			start_auto_attack(target)


## Shoot: starts or stops shooting the target with the ranged weapon.
func toggle_shoot() -> void:
	var me := _unit.combatant
	if me.shoot_target:
		me.stop_shooting()
		return
	var target := _unit.enemy_target()
	if target == null or not target.is_alive():
		failed.emit(ERR_NO_TARGET)
		return
	var problem := me.shot_problem(target)
	if not problem.is_empty():
		failed.emit(problem)
		return
	me.start_shooting(target)


## Harmful spells go at the current target. Friendly ones go at the target if
## it's a friendly player (a playerbot), otherwise at the caster.
func _pick_target(spell: Dictionary) -> Combatant:
	# Revival names no target type: it takes a friendly corpse.
	if is_resurrection(spell):
		return _unit.friendly_target()
	match SpellDB.target_type(spell):
		SpellDB.TARGET_ENEMY:
			return _unit.enemy_target()
		SpellDB.TARGET_ANY:
			# Radiant Jolt and Unweave: the enemy targeted, else the friend, else yourself.
			var enemy := _unit.enemy_target()
			if enemy and enemy.is_alive():
				return enemy
			var friend := _unit.friendly_target()
			return friend if friend and friend.is_alive() else _unit.combatant
		SpellDB.TARGET_FRIEND:
			var friend := _unit.friendly_target()
			return friend if friend and friend.is_alive() else _unit.combatant
		_:
			return _unit.combatant


## Revival brings back a dead friendly player.
static func is_resurrection(spell: Dictionary) -> bool:
	return int(spell.get("Effect1", 0)) == SpellDB.EFFECT_RESURRECT


func _find_problem(spell: Dictionary, target: Combatant, starting: bool) -> String:
	var me := _unit.combatant
	if starting:
		if not casting.is_empty() and not channeling:
			return ERR_IN_PROGRESS
		if SpellDB.global_cooldown(spell) > 0.0 and _gcd_left > 0.0:
			return ERR_NOT_READY
		if _cooldowns.get(int(spell.Id), 0.0) > 0.0:
			return ERR_NOT_READY
		if SpellDB.cast_time(spell, _unit.combatant) > 0.0 and _unit.is_moving():
			return ERR_MOVING
	if SpellDB.is_passive(spell):
		return ERR_PASSIVE
	# Rage, stances, shields and the moments some abilities wait for.
	var melee_problem := _melee.problem(spell, target)
	if not melee_problem.is_empty():
		return melee_problem
	var gravecaller_problem := _gravecaller.problem(spell, target)
	if not gravecaller_problem.is_empty():
		return gravecaller_problem
	var lanternbearer_problem := _lanternbearer.problem(spell, target)
	if not lanternbearer_problem.is_empty():
		return lanternbearer_problem
	var falconer_problem := _falconer.problem(spell, target)
	if not falconer_problem.is_empty():
		return falconer_problem
	var spellsword_problem := _spellsword.problem(spell, target)
	if not spellsword_problem.is_empty():
		return spellsword_problem
	var ranged_problem := _ranged.problem(spell, target)
	if not ranged_problem.is_empty():
		return ranged_problem
	if me.mana < mana_cost(spell):
		return ERR_NO_MANA
	if is_resurrection(spell):
		if target == null:
			return ERR_NO_TARGET
		if target.is_alive() or target == me:
			return ERR_DEAD_TARGET
	# (Shield Crush strikes whether or not there's anything to strip.)
	if int(spell.Effect1) == SpellDB.EFFECT_DISPEL and not SpellDB.has_effect(spell, SpellDB.EFFECT_SCHOOL_DAMAGE) and not _has_dispellable(spell, target):
		return ERR_NOTHING_TO_DISPEL
	if target and target != me and target.is_player:
		# Helping another player: in range and in sight, but facing doesn't matter.
		if me.distance_to(target) > SpellDB.spell_range(spell, _unit.combatant):
			return ERR_RANGE
		if not _has_line_of_sight(target):
			return ERR_LINE_OF_SIGHT
	var at_enemy := SpellDB.target_type(spell) == SpellDB.TARGET_ENEMY or (SpellDB.target_type(spell) == SpellDB.TARGET_ANY and target != me)
	if at_enemy:
		if target == null:
			return ERR_NO_TARGET
		if not target.is_alive():
			return ERR_DEAD_TARGET
		# Creature types the spell takes (Bind the Dead undead, Calm Mind humanoids).
		var types := int(spell.get("TargetCreatureType", 0))
		if types != 0 and (_creature_type(target) == 0 or types & (1 << (_creature_type(target) - 1)) == 0):
			return ERR_DEAD_TARGET
		if int(spell.Effect1) == SpellDB.EFFECT_POWER_BURN and target.max_mana <= 0:
			return ERR_DEAD_TARGET
		if me.distance_to(target) > SpellDB.spell_range(spell, _unit.combatant):
			return ERR_RANGE
		if not _unit.is_facing(target.body.global_position):
			return ERR_FACING
		if not _has_line_of_sight(target):
			return ERR_LINE_OF_SIGHT
	return ""


## creature_template CreatureType of an enemy, or 0.
static func _creature_type(target: Combatant) -> int:
	var enemy := target.body as Enemy
	return int(Enemy.creature_data(enemy.creature_entry).get("CreatureType", 0)) if enemy else 0


## Purify removes poisons and diseases (dispel types in the effects' misc values).
func _has_dispellable(spell: Dictionary, target: Combatant) -> bool:
	if target == null:
		return false
	var types := []
	for i in 3:
		if int(spell["Effect%d" % (i + 1)]) == SpellDB.EFFECT_DISPEL:
			types.append(int(spell["EffectMiscValue%d" % (i + 1)]))
	for aura in target.auras:
		if _dispellable(aura, target) and int(aura.spell.get("Dispel", 0)) in types:
			return true
	return false


## Cleansing a friend takes only harmful effects: ones an enemy put on them,
## not players' own buffs (most are magic effects too).
## Unweave on an enemy takes its own buffs instead.
func _dispellable(aura: Dictionary, target: Combatant) -> bool:
	var caster: Combatant = aura.caster if is_instance_valid(aura.caster) else null
	var from_creature := caster == null or not caster.is_player
	return from_creature if target.is_player else (from_creature and int(aura.spell.get("Dispel", 0)) != 0)


func _has_line_of_sight(target: Combatant) -> bool:
	var eye := Vector3.UP * EYE_HEIGHT
	var query := PhysicsRayQueryParameters3D.create(
		_unit.global_position + eye, target.body.global_position + eye, WORLD_LAYER
	)
	return _unit.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _finish(spell: Dictionary, target: Combatant) -> void:
	var me := _unit.combatant
	if _quest_spell != 0 and int(spell.Id) == _quest_spell:
		_quest_spell = 0
		spell_finished.emit(spell)
		QuestSpells.land(_unit, spell, _quest_target)
		_quest_target = null
		return
	# Abilities on the next swing wait for it, paying then.
	if _melee.queue(spell):
		return
	spell_finished.emit(spell)
	_attack_after(spell, target)
	var extra_crit := 0.0
	if int(spell.get("AttributesEx", 0)) & SpellDB.ATTR_EX_DRAIN_ALL_POWER:
		me.spend_mana(int(me.mana))
	else:
		me.spend_mana(mana_cost(spell))
	var cooldown := SpellDB.cooldown(spell, _unit.combatant)
	if cooldown > 0.0:
		_cooldowns[int(spell.Id)] = cooldown
	# Buffs this spell's own procs bring (Clear Mind from Steady Mind) are for
	# the next spell, not this one.
	var had_before := me.auras.map(func(aura: Dictionary) -> int: return int(aura.spell.Id))
	# Spells that travel (a Speed in yards a second; shots fly by their own
	# Projectile) reach an enemy after the flight, as in CMaNGOS, shown as a
	# bolt; the rest land now.
	var speed := float(spell.get("Speed", 0))
	# A shot from the ranged weapon (any ability with one, not a ground
	# rain) flies as its arrow or bullet and lands when it gets there.
	if RangedAbilities.is_shot(spell) and target and target != me and not me.ranged_weapon.is_empty() \
			and not SpellDB.has_effect(spell, SpellDB.EFFECT_PERSISTENT_AREA_AURA):
		me.shot.emit(target)
		me.launch_shot_flight(target, func() -> void:
			if is_instance_valid(self) and is_instance_valid(target) and target.is_alive():
				_flown_shot = target
				_land(spell, target, extra_crit)
				_flown_shot = null)
	elif speed > 0.0 and not RangedAbilities.is_shot(spell) and target and target != me \
			and SpellDB.target_type(spell) == SpellDB.TARGET_ENEMY:
		var flight := _unit.global_position.distance_to(target.body.global_position) / speed
		Vfx.bolt(_unit, target.body, int(spell.get("School", 0)), flight)
		get_tree().create_timer(flight, false).timeout.connect(func() -> void:
			if is_instance_valid(self) and is_instance_valid(target) and target.is_alive():
				_land(spell, target, extra_crit))
	else:
		_land(spell, target, extra_crit)
	# Helpful spells that aren't heals (heals report their own) are events for
	# procs too.
	# (Not area damage aimed at enemies round you.)
	if SpellDB.target_type(spell) != SpellDB.TARGET_ENEMY and not SpellDB.has_effect(spell, SpellDB.EFFECT_HEAL) and target 			and not SpellDB.has_effect(spell, SpellDB.EFFECT_SCHOOL_DAMAGE) and not SpellDB.has_effect(spell, SpellDB.EFFECT_PERSISTENT_AREA_AURA):
		me.proc_event.emit(Combatant.PROC_POSITIVE_SPELL, Combatant.PROC_EX_NORMAL, target, spell, 0)
		if target != me:
			target.proc_event.emit(Combatant.PROC_TAKEN_POSITIVE_SPELL, Combatant.PROC_EX_NORMAL, me, spell, 0)
	_use_modifier_charges(spell, had_before)


## A spell's effects reaching its target: a class's own, the building
## blocks', else by what its effects do.
## The target of the shot landing now, whose arrow already flew (RangedAbilities
## draws no second one).
var _flown_shot: Combatant = null


func flown_shot() -> Combatant:
	return _flown_shot


func _land(spell: Dictionary, target: Combatant, extra_crit: float) -> void:
	if not _lanternbearer.cast(spell, target) and not _gravecaller.cast(spell, target) and not _falconer.cast(spell, target) and not _spellsword.cast(spell, target) and not _ranged.cast(spell, target) and not _melee.cast(spell, target):
		_generic_spell(spell, target, extra_crit)


## Buffs that change your next few spells (Heaven's Favor: the next heal is
## a critical one) lose a charge when a spell they change is cast.
func _use_modifier_charges(spell: Dictionary, had_before: Array) -> void:
	var me := _unit.combatant
	for aura in me.auras.duplicate():
		if aura.get("talent", false) or not aura.has("charges"):
			continue
		if not int(aura.spell.Id) in had_before:
			continue
		var buff: Dictionary = aura.spell
		var changes := false
		for i in 3:
			var kind := int(buff.get("EffectApplyAuraName%d" % (i + 1), 0))
			if (kind == SpellMods.AURA_FLAT or kind == SpellMods.AURA_PCT) and int(buff.get("EffectItemType%d" % (i + 1), 0)) & int(spell.get("SpellFamilyFlags", 0)) != 0:
				changes = int(buff.get("SpellFamilyName", 0)) == int(spell.get("SpellFamilyName", 0))
		if changes and buff != spell:
			aura.charges -= 1
			if aura.charges <= 0:
				me.remove_aura(int(buff.Id))


## Every other spell, by what its effects do: weapon strikes, raising the
## dead, dispels, heals, damage, and buffs and debuffs (the Homing Token's
## teleport by name).
func _generic_spell(spell: Dictionary, target: Combatant, extra_crit: float) -> void:
	if spell.SpellName == "Homing Token":
		_go_home(spell)
		return
	if _weapon_strike(spell, target):
		return
	if is_resurrection(spell):
		var bot := target.body as Bot
		if bot:
			bot.resurrect(roundi(SpellDB.effect_value(spell, 0, _unit.profile.level, _unit.combatant)), int(spell.get("EffectMiscValue1", 0)))
			Sfx.play_at("heal", _unit.global_position)
	elif int(spell.Effect1) == SpellDB.EFFECT_DISPEL:
		_dispel(spell, target)
	elif int(spell.Effect1) == SpellDB.EFFECT_HEAL:
		_direct_heal(spell, target, extra_crit)
	elif int(spell.Effect1) == SpellDB.EFFECT_SCHOOL_DAMAGE:
		# A burn rides on its hit.
		if _spell_damage(spell, target, 1.0, true, extra_crit) and SpellDB.has_effect(spell, SpellDB.EFFECT_APPLY_AURA):
			_replace_own(spell, target, func(other: Dictionary) -> bool: return other.SpellName == spell.SpellName, false)
	elif int(spell.Effect1) == SpellDB.EFFECT_APPLY_AURA:
		if SpellDB.target_type(spell) == SpellDB.TARGET_ENEMY:
			if _debuff(spell, target) and SpellDB.is_channeled(spell):
				_start_channel(spell, target)
		else:
			# Buffs.
			_buff(spell, target)


## A buff replaces the same spell's other ranks from anyone (two Litanies
## don't stack).
func _buff(spell: Dictionary, target: Combatant) -> void:
	for aura in target.auras.duplicate():
		if aura.spell.SpellName == spell.SpellName:
			target.remove_aura(int(aura.spell.Id), false)
	target.add_aura(spell, _unit.combatant)
	Sfx.play_at("buff", _unit.global_position)


## A harmful aura on an enemy: a spell hit roll (Resist on a miss), the
## creature turning to fight (Calm Mind excepted, which draws no threat), and
## one of each spell per caster. Stuns hold the target. Returns whether it landed.
func _debuff(spell: Dictionary, target: Combatant) -> bool:
	var me := _unit.combatant
	var quiet: bool = spell.SpellName == "Calm Mind"
	if not quiet:
		me.enter_combat()
	if CombatRules.roll_spell(me, target, spell) == CombatRules.Outcome.RESIST:
		target.avoid("Resist", me)
		return false
	_replace_own(spell, target, func(other: Dictionary) -> bool: return other.SpellName == spell.SpellName, false)
	me.proc_event.emit(Combatant.PROC_NEGATIVE_SPELL, Combatant.PROC_EX_NORMAL, target, spell, 0)
	target.proc_event.emit(Combatant.PROC_TAKEN_NEGATIVE_SPELL, Combatant.PROC_EX_NORMAL, me, spell, 0)
	if SpellDB.has_effect(spell, SpellDB.AURA_MOD_STUN, true):
		target.stun(SpellDB.duration(spell, _unit.combatant))
	var enemy := target.body as Enemy
	if enemy and not quiet:
		enemy.provoke(me)
	Sfx.play_at("bolt_hit", target.body.global_position)
	return true


## Holds a channel: the bar runs down while the effect lasts, and moving, a
## new spell or the target dying ends it early, taking the effect away.
func _start_channel(spell: Dictionary, target: Combatant) -> void:
	casting = spell
	channeling = true
	_cast_target = target
	_cast_total = maxf(SpellDB.duration(spell), 0.1)
	_cast_left = _cast_total
	_unit.combatant.is_casting = true


func _stop_channel() -> void:
	if channeling and _cast_target and is_instance_valid(_cast_target):
		for aura in _cast_target.auras.duplicate():
			if aura.caster == _unit.combatant and int(aura.spell.Id) == int(casting.get("Id", 0)):
				_cast_target.remove_aura(int(aura.spell.Id))
	casting = {}
	channeling = false


## The caster's group within a radius: the party for the player and its
## members, just itself for a bot on its own.
func _group_near(radius: float) -> Array[PlayerUnit]:
	var group: Array[PlayerUnit] = []
	var units: Array[PlayerUnit] = [_unit]
	if Party.has_unit(_unit.combatant):
		units = Party.units()
	for unit in units:
		if unit.combatant.is_alive() and unit.global_position.distance_to(_unit.global_position) <= radius:
			group.append(unit)
	return group


## A direct heal from the first effect: its amount plus spell power.
func _direct_heal(spell: Dictionary, target: Combatant, extra_crit := 0.0) -> void:
	var amount := SpellDB.effect_value(spell, 0, _unit.profile.level, _unit.combatant) + _spell_power() * SpellDB.direct_coefficient(int(spell.Id))
	target.heal_with_spell(amount, _unit.combatant, extra_crit + _talent_crit(spell), spell)
	Sfx.play_at("heal", target.body.global_position)


## Puts an aura on the target, replacing any of the same kind from this caster.
func _replace_own(spell: Dictionary, target: Combatant, same_kind: Callable, sound := true) -> void:
	var me := _unit.combatant
	for aura in target.auras.duplicate():
		if aura.caster == me and same_kind.call(aura.spell):
			target.remove_aura(int(aura.spell.Id))
	target.add_aura(spell, me)
	if sound:
		Sfx.play_at("buff", _unit.global_position)


## Any class's melee spell with weapon damage effects (a design's
## weapon_percent_damage, weapon_damage...): one weapon strike, rolled on the
## melee table, then its auras on the target if it lands.
func _weapon_strike(spell: Dictionary, target: Combatant) -> bool:
	if target == null or SpellDB.target_type(spell) != SpellDB.TARGET_ENEMY:
		return false
	var me := _unit.combatant
	var damage := SpellDB.weapon_strike_damage(spell, me, _unit.profile.level)
	if damage < 0.0:
		return false
	# Damage talents for the spell count on the weapon part too.
	damage = SpellMods.apply(me, spell, SpellMods.DAMAGE, damage)
	var landed := me.strike(target, damage, true, spell)
	# School damage beside the weapon hit (Holy, say): dealt when the strike
	# lands, on its roll, in the spell's school, past armour, with spell power.
	if landed and target.is_alive() and SpellDB.has_effect(spell, SpellDB.EFFECT_SCHOOL_DAMAGE):
		var school := int(spell.get("School", SpellDB.School.HOLY))
		var amount := 0.0
		for i in 3:
			if int(spell.get("Effect%d" % (i + 1), 0)) == SpellDB.EFFECT_SCHOOL_DAMAGE:
				amount += SpellDB.effect_value(spell, i, _unit.profile.level, me)
		amount += _spell_power() * SpellDB.direct_coefficient(int(spell.Id))
		amount = SpellMods.apply(me, spell, SpellMods.DAMAGE, amount)
		var crit := not SpellDB.has_attribute_ex2(spell, SpellDB.ATTR_EX2_CANT_CRIT) \
				and CombatRules.roll_heal(me, _talent_crit(spell)) == CombatRules.Outcome.CRIT
		_holy_damage(target, roundi(amount * (CombatRules.SPELL_CRIT_MULTIPLIER if crit else 1.0)), crit, school)
	if landed and target.is_alive() and SpellDB.has_effect(spell, SpellDB.EFFECT_APPLY_AURA):
		target.add_aura(spell, me)
		if SpellDB.has_effect(spell, SpellDB.AURA_MOD_STUN, true):
			target.stun(SpellDB.duration(spell, me))
	if target.body is Enemy:
		(target.body as Enemy).provoke(me)
	return true


func _holy_damage(target: Combatant, amount: int, crit: bool, school := SpellDB.School.HOLY) -> void:
	target.take_damage(amount, _unit.combatant, crit, school)


## Learns spells from a trainer. A new spell with the same name and rank text
## as a known one replaces it (Judgement teaches a second Rank 1 Seal of
## Righteousness that can be judged). Other new ranks sit alongside the old
## ones in the spellbook, but take over their action bar slots, and a spell
## new to the player goes in the first empty slot of a shown bar. Those are
## conveniences over classic, which left the old rank on the bar and new
## spells in the spellbook.
## Uses an item's on-use spell (food and drink so far): checks it, takes one
## from the stack and applies the spell. Returns an error or "".
func use_item(ref: Dictionary) -> String:
	var stack := Inventory.stack_at(ref)
	if stack.is_empty():
		return ""
	var item := ItemDB.get_item(stack.id)
	var spell := SpellDB.get_spell(int(item.get("spellid_1", 0)))
	if spell.is_empty() or int(item.spelltrigger_1) != ITEM_SPELL_ON_USE:
		return ""
	var me := _unit.combatant
	if not me.is_alive():
		return ""
	if int(spell.Attributes) & SpellDB.ATTR_CANT_USE_IN_COMBAT and me.is_in_combat():
		return ERR_IN_COMBAT
	var category := int(item.spellcategory_1)
	if _item_cooldowns.get(category, 0.0) > 0.0:
		return ERR_ITEM_NOT_READY
	if not casting.is_empty():
		return ERR_IN_PROGRESS
	# Quest items: a phial filled at a moonwell, a totem at a well, a charm on
	# a body (QuestSpells).
	if QuestSpells.is_quest_spell(spell):
		return _use_quest_item(ref, item, spell)
	# Items thrown at an enemy (the Hedge-Witch Candle's fire) take your
	# target and are used up when the spell lands.
	if SpellDB.target_type(spell) == SpellDB.TARGET_ENEMY:
		var target := _unit.enemy_target()
		_item_spell = int(spell.Id)
		var problem := _find_problem(spell, target, true)
		if not problem.is_empty():
			_item_spell = 0
			return problem
		_item_ref = ref if int(item.spellcharges_1) < 0 else {}
		if SpellDB.cast_time(spell) > 0.0:
			return _cast_item_spell(spell, target)
		_finish(spell, target)
		_use_up_item()
		return ""
	# Items whose spell has a cast time and no aura (the Homing Token) cast
	# like a spell; the spell's own category holds the cooldown.
	if SpellDB.cast_time(spell) > 0.0 and int(spell.Effect1) != SpellDB.EFFECT_APPLY_AURA:
		return _cast_item_spell(spell)
	if int(item.spellcategorycooldown_1) > 0:
		_item_cooldowns[category] = int(item.spellcategorycooldown_1) / 1000.0
	if int(item.spellcharges_1) < 0:
		Inventory.remove_one(ref)
	# Mana stones restore mana at once (Energize).
	if int(spell.Effect1) == SpellDB.EFFECT_ENERGIZE:
		var before := me.mana
		me.mana = minf(me.mana + SpellDB.effect_value(spell, 0, _unit.profile.level), me.max_mana)
		me.energized.emit(roundi(me.mana - before), 0, str(spell.SpellName))
		Sfx.play_at("buff", _unit.global_position)
		return ""
	me.add_aura(spell, me)
	# Food and drink are taken sitting down.
	if int(spell.AuraInterruptFlags) & SpellDB.AURA_INTERRUPT_NOT_SEATED:
		_unit.sitting = true
	Sfx.play_at("eat", _unit.global_position)
	return ""


## Uses a quest item (QuestSpells): checks it can be used here, then casts
## its spell, using the item up afterwards if it has charges to spend.
func _use_quest_item(ref: Dictionary, item: Dictionary, spell: Dictionary) -> String:
	var problem: String = QuestSpells.problem(_unit, spell)
	if not problem.is_empty():
		return problem
	_quest_spell = int(spell.Id)
	_quest_target = QuestSpells.find_target(_unit, spell)
	_item_ref = ref if int(item.spellcharges_1) < 0 else {}
	# Channelled ones take their channel's time.
	var time := SpellDB.cast_time(spell)
	if time <= 0.0 and SpellDB.is_channeled(spell):
		time = SpellDB.duration(spell)
	if time > 0.0:
		var err := _cast_item_spell(spell, null, time)
		if not err.is_empty():
			_item_ref = {}
			_quest_spell = 0
		elif _quest_target is Enemy:
			# A creature turns on whoever uses it on it.
			(_quest_target as Enemy).provoke(_unit.combatant)
		return err
	_finish(spell, _unit.combatant)
	_use_up_item()
	return ""


## Starts an item's cast-time spell on yourself, checking the spell's category
## cooldown (an hour for the Homing Token, from CategoryRecoveryTime) and the
## global cooldown. Moving interrupts it, as for any cast.
func _cast_item_spell(spell: Dictionary, target: Combatant = null, time := -1.0) -> String:
	if _item_cooldowns.get(_spell_category(spell), 0.0) > 0.0:
		return ERR_ITEM_NOT_READY
	if _gcd_left > 0.0:
		return ERR_NOT_READY
	if _unit.is_moving():
		return ERR_MOVING
	_unit.sitting = false
	var gcd := SpellDB.global_cooldown(spell)
	if gcd > 0.0:
		_gcd_left = gcd
		_gcd_total = gcd
	Sfx.play_at("cast", _unit.global_position)
	casting = spell
	_unit.combatant.is_casting = true
	_pushbacks = 0
	_cast_left = time if time >= 0.0 else SpellDB.cast_time(spell)
	_cast_total = _cast_left
	_cast_target = target if target else _unit.combatant
	return ""


## Starts the cooldown every known spell of a spell's category shares (the
## traps), as Player::AddSpellAndCategoryCooldowns.
func start_category_cooldown(spell: Dictionary) -> void:
	var category := int(spell.get("Category", 0))
	var time := SpellDB.cooldown(spell, _unit.combatant)
	if category == 0 or time <= 0.0:
		return
	for id: int in _unit.profile.known_spells:
		if int(SpellDB.get_spell(id).get("Category", 0)) == category:
			_cooldowns[id] = time


## The ranged and pet building blocks: the pet's record, Beast Training.
func falconer() -> FalconerAbilities:
	return _falconer


func gravecaller() -> GravecallerAbilities:
	return _gravecaller


func lanternbearer() -> LanternbearerAbilities:
	return _lanternbearer


func ranged() -> RangedAbilities:
	return _ranged


## The tracked creature type (Track Beasts...), or 0: the minimap shows them.
func tracked_type() -> int:
	return _ranged.tracked_type()


## The resources Find Herbs (2) and Find Minerals (3) show on the minimap.
func tracked_resources() -> Array[int]:
	return _ranged.tracked_resources()


## A cast that isn't a spell's effects: gathering a herb or ore, smelting.
## It casts `spell` (for its cast time, bar and name) and, if it isn't
## interrupted, calls `done` instead of the spell's own effects.
func cast_action(spell: Dictionary, done: Callable, time := -1.0) -> String:
	if not casting.is_empty():
		return ERR_IN_PROGRESS
	# No global cooldown: gathering and recipes have no StartRecoveryTime.
	if _unit.is_moving():
		return ERR_MOVING
	if not _unit.combatant.is_alive():
		return ""
	_unit.sitting = false
	Sfx.play_at("cast", _unit.global_position)
	casting = spell
	_unit.combatant.is_casting = true
	_pushbacks = 0
	_cast_left = time if time >= 0.0 else SpellDB.cast_time(spell)
	_cast_total = maxf(_cast_left, 0.01)
	_cast_target = _unit.combatant
	_action = done
	_action_spell = int(spell.Id)
	return ""

var _action: Callable
var _action_spell := 0


## Uses up one of the item whose spell just landed.
func _use_up_item() -> void:
	_item_spell = 0
	if not _item_ref.is_empty():
		Inventory.remove_one(_item_ref)
		_item_ref = {}


## Item spells share cooldowns by spell category (so every Homing Token
## waits the same hour). Kept apart from item categories by sign.
static func _spell_category(spell: Dictionary) -> int:
	return -int(spell.get("Category", 0))


## Seconds left before an item's spell can be used again, or 0.
func item_cooldown_left(item: Dictionary) -> float:
	var spell := SpellDB.get_spell(int(item.get("spellid_1", 0)))
	var left: float = _item_cooldowns.get(int(item.get("spellcategory_1", 0)), 0.0)
	if not spell.is_empty():
		left = maxf(left, _item_cooldowns.get(_spell_category(spell), 0.0))
	return left


## Item cooldowns still running, as { category: unix time they end }, for the
## save, so an hour's wait doesn't reset on logging out.
func saved_item_cooldowns() -> Dictionary:
	var now := Time.get_unix_time_from_system()
	var saved := {}
	for category: int in _item_cooldowns:
		if _item_cooldowns[category] > 0.0:
			saved[str(category)] = now + _item_cooldowns[category]
	return saved


func restore_item_cooldowns(saved: Dictionary) -> void:
	var now := Time.get_unix_time_from_system()
	for category: String in saved:
		var left := float(saved[category]) - now
		if left > 0.0:
			_item_cooldowns[int(category)] = left


## The Homing Token's teleport: back to the start point of the race's
## starting zone (its graveyard; on this continent, else its first zone), the
## camera jumping along, and its cooldown starting once the cast lands.
func _go_home(spell: Dictionary) -> void:
	_item_cooldowns[_spell_category(spell)] = HOMING_TOKEN_COOLDOWN
	_unit.combatant.attack_target = null
	_unit.velocity = Vector3.ZERO
	var home := World.current.start_zone_here(_unit.profile.race) if World.current else null
	_unit.global_position = home.graveyard if home else AshfordVale.SPAWN
	_unit.facing = home.graveyard_facing if home else AshfordVale.SPAWN_FACING
	var camera := _unit.get_viewport().get_camera_3d() as OrbitCamera
	if camera and _unit is Player:
		camera.snap_to_target()
	Sfx.play_at("level_up", _unit.global_position)


static func learn(ids: Array) -> Array[String]:
	if ids.is_empty():
		return []
	var learned: Array[String] = []
	for id: int in ids:
		if id in GameState.known_spells:
			continue
		var spell := SpellDB.get_spell(id)
		var previous := 0
		for known: int in GameState.known_spells:
			var other := SpellDB.get_spell(known)
			if other.SpellName == spell.SpellName and other.Rank1 == spell.Rank1:
				previous = known
		if previous != 0:
			GameState.known_spells[GameState.known_spells.find(previous)] = id
		else:
			GameState.known_spells.append(id)
		var on_bar_already := false
		for i in GameState.action_bar.size():
			var on_bar := SpellDB.get_spell(GameState.action_bar[i])
			var replaces := previous != 0 and GameState.action_bar[i] == previous
			var lower_rank: bool = on_bar.get("SpellName") == spell.SpellName and int(on_bar.get("SpellLevel", 0)) < int(spell.SpellLevel)
			if replaces or lower_rank:
				GameState.action_bar[i] = id
			if GameState.action_bar[i] != 0 and SpellDB.get_spell(GameState.action_bar[i]).get("SpellName") == spell.SpellName:
				on_bar_already = true
		# A spell new to the player goes in the first empty slot, if there is
		# one. Passives stay off the bar; Presences and stances have the stance bar.
		var empty := -1
		for slot in GameState.shown_slots():
			if GameState.action_bar[slot] == 0:
				empty = slot
				break
		# Profession spells stay in the spellbook (recipes in their trade skill
		# window), and hidden spells (Herb Gathering) go nowhere.
		if not on_bar_already and empty >= 0 and not SpellDB.is_passive(spell) and not SpellDB.is_stance_bar_spell(spell) \
				and Professions.profession_of_spell(id).is_empty() and not SpellDB.is_hidden(spell):
			GameState.action_bar[empty] = id
		learned.append(SpellDB.full_name(spell))
		# Mail teaches wearing mail, Two-Handed Swords wielding them.
		for proficiency in SpellDB.proficiencies_of(spell):
			if not proficiency in GameState.proficiencies:
				GameState.proficiencies.append(proficiency)
	GameState.spells_changed.emit()
	return learned


## Damage of the spell's school from its first effect: a spell hit roll
## (Resist on a miss, unless the spell always hits) and a crit roll. Returns
## whether it hit.
func _spell_damage(spell: Dictionary, target: Combatant, multiplier := 1.0, can_miss := true, extra_crit := 0.0) -> bool:
	var me := _unit.combatant
	me.enter_combat()
	if can_miss and CombatRules.roll_spell(me, target, spell) == CombatRules.Outcome.RESIST:
		target.avoid("Resist", me)
		me.proc_event.emit(Combatant.PROC_NEGATIVE_SPELL, Combatant.PROC_EX_RESIST, target, spell, 0)
		return false
	# The damage is the spell's first School Damage effect (Rime Bolt's chill
	# comes first).
	var index := 0
	for i in 3:
		if int(spell.get("Effect%d" % (i + 1), 0)) == SpellDB.EFFECT_SCHOOL_DAMAGE:
			index = i
			break
	var amount := SpellDB.effect_value(spell, index, _unit.profile.level, _unit.combatant) + _spell_power() * SpellDB.direct_coefficient(int(spell.Id))
	# Damage talents for the spell (Scorching Light, Deepening Gloom).
	amount = SpellMods.apply(me, spell, SpellMods.DAMAGE, amount)
	var crit := not SpellDB.has_attribute_ex2(spell, SpellDB.ATTR_EX2_CANT_CRIT) and CombatRules.roll_heal(me, extra_crit + _talent_crit(spell)) == CombatRules.Outcome.CRIT
	Sfx.play_at("bolt_hit", _unit.global_position)
	var dealt := roundi(amount * multiplier * (CombatRules.SPELL_CRIT_MULTIPLIER if crit else 1.0))
	_holy_damage(target, dealt, crit, int(spell.get("School", SpellDB.School.HOLY)))
	var ex := Combatant.PROC_EX_CRIT if crit else Combatant.PROC_EX_NORMAL
	me.proc_event.emit(Combatant.PROC_NEGATIVE_SPELL, ex, target, spell, dealt)
	target.proc_event.emit(Combatant.PROC_TAKEN_NEGATIVE_SPELL, ex, me, spell, dealt)
	return true


## Cleansing: removes one harmful effect of each dispel type the spell names
## (from an enemy, Unweave takes one of its own buffs).
func _dispel(spell: Dictionary, target: Combatant) -> void:
	for i in 3:
		if int(spell["Effect%d" % (i + 1)]) != SpellDB.EFFECT_DISPEL:
			continue
		var kind := int(spell["EffectMiscValue%d" % (i + 1)])
		for aura in target.auras:
			if _dispellable(aura, target) and int(aura.spell.get("Dispel", 0)) == kind:
				target.remove_aura(int(aura.spell.Id))
				break
	if not target.is_player and target.body is Enemy:
		(target.body as Enemy).provoke(_unit.combatant)
	Sfx.play_at("heal", _unit.global_position)


## Bonus spell damage and healing from gear. Nothing grants it yet.
## Spell power: gear has none yet; Spirit's Guidance turns Spirit into it.
func _spell_power() -> float:
	var stats := _unit.get_node_or_null("CharacterStats") as CharacterStats
	if stats == null:
		return 0.0
	# Gloom (the Gravecaller's) adds a share of Spirit too.
	# So does Sun in a Jar (the Lanternbearer's).
	var share := _unit.combatant.aura_total(CharacterStats.AURA_MOD_SPELL_DAMAGE_OF_STAT) + _gravecaller._talent("Gloom") + _lanternbearer._talent("Sun in a Jar")
	return stats.stats[ClassicData.Stat.SPIRIT] * share / 100.0
