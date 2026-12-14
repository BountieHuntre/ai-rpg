class_name MeleeAbilities
extends Node
## Building blocks for melee classes, for the SpellCaster (no class's own
## abilities: those are its class's file, as SpellswordAbilities):
##   Forms and stances: shapeshift auras (SpellDB.stance_form), one at a time,
##   each with its passive (SpellDB.linked_spell); a spell's Stances mask
##   names the forms it needs. Rage users lose their rage changing form.
##   Rage costs (Combatant.power_type), the can't-use-in-combat and
##   minimum-range checks.
##   Abilities on the next swing (ATTR_ON_NEXT_SWING): queued, paid and struck
##   when the swing lands (Combatant.swing_replacer).
##   Charges (SPELL_EFFECT_CHARGE): rushing at the target, then the spell's
##   energize and triggered stun.
##   Melee abilities at an enemy with weapon or flat damage, debuffs, stuns
##   and interrupts (`_melee_ability`), and the helpers class files use
##   (`_melee_roll`, `_normal_speed`, `_enemies_near`).
## Formulas follow CMaNGOS classic (Spell::EffectWeaponDmgNoSchool,
## EffectNormalizedWeaponDamage, EffectCharge). Child of the SpellCaster.

const ERR_NO_RAGE := "Not enough rage"
const ERR_FORM := "Must be in %s"
const ERR_TOO_CLOSE := "Target too close"
const ERR_NOT_NOW := "You can't do that yet"
## Charges: yards per second.
static var RUSH_SPEED := 25.0
## Normalized weapon speeds: one-handers, two-handers, daggers.
static var NORMAL_SPEED := 2.4
static var NORMAL_SPEED_TWO_HAND := 3.3
static var NORMAL_SPEED_DAGGER := 1.7
static var WEAPON_SUBCLASS_DAGGER := 15

var caster: SpellCaster
## The spell waiting for the next swing, or {}.
var queued: Dictionary = {}
var _unit: PlayerUnit
var _combatant: Combatant
## A charge under way: { spell, target }, or {}.
var _rush: Dictionary = {}


func _ready() -> void:
	caster = get_parent()
	_unit = caster.get_parent()
	_combatant = _unit.get_node("Combatant")
	_combatant.swing_replacer = _on_swing


## The form or stance the unit is in, or 0.
func current_form() -> int:
	for aura in _combatant.auras:
		var form := SpellDB.stance_form(aura.spell)
		if form != 0:
			return form
	return 0


## Why a spell can't be used right now by these rules, or "".
func problem(spell: Dictionary, target: Combatant) -> String:
	if SpellDB.uses_rage(spell) and _combatant.mana < caster.mana_cost(spell):
		return ERR_NO_RAGE
	var form := SpellDB.stance_form(spell)
	if form != 0 and form == current_form():
		return ERR_NOT_NOW
	var needed := int(spell.get("Stances", 0))
	var now := current_form()
	if needed != 0 and not SpellDB.is_passive(spell) and (now == 0 or needed & (1 << (now - 1)) == 0):
		return ERR_FORM % ", ".join(_form_names(needed))
	if int(spell.get("Attributes", 0)) & SpellDB.ATTR_CANT_USE_IN_COMBAT and _combatant.is_in_combat():
		return SpellCaster.ERR_IN_COMBAT
	if not queued.is_empty() and int(spell.Id) == int(queued.Id):
		return ERR_NOT_NOW
	if target and target != _combatant and target.is_alive():
		if SpellDB.min_range(spell) > 0.0 and _combatant.distance_to(target) < SpellDB.min_range(spell):
			return ERR_TOO_CLOSE
	return ""


## The names of the forms a Stances mask names, from the known form spells.
func _form_names(mask: int) -> PackedStringArray:
	var names := PackedStringArray()
	for id: int in _unit.profile.known_spells:
		var spell := SpellDB.get_spell(id)
		var form := SpellDB.stance_form(spell)
		if form != 0 and mask & (1 << (form - 1)) and not str(spell.SpellName) in names:
			names.append(str(spell.SpellName))
	if names.is_empty():
		names.append("the right form")
	return names


## Abilities on the next swing wait for it: nothing is spent until it lands.
## Returns whether the spell was queued.
func queue(spell: Dictionary) -> bool:
	if int(spell.get("Attributes", 0)) & SpellDB.ATTR_ON_NEXT_SWING == 0:
		return false
	queued = spell
	if _combatant.attack_target == null:
		var target := _unit.enemy_target()
		if target and target.is_alive():
			_combatant.attack_target = target
	return true


## The main-hand swing, if an ability is queued: it strikes harder by its
## first effect's amount. Without the power to pay, it's a plain swing.
## Returns whether it made the attack.
func _on_swing(target: Combatant) -> bool:
	if queued.is_empty():
		return false
	var spell := queued
	queued = {}
	var cost := caster.mana_cost(spell)
	if _combatant.mana < cost:
		return false
	_combatant.spend_mana(cost)
	var bonus := SpellDB.effect_value(spell, 0, _unit.profile.level, _combatant)
	_combatant.strike(target, _combatant.roll_weapon_damage() + bonus, true, spell)
	Sfx.play_at("swing", _unit.global_position)
	return true


func _physics_process(delta: float) -> void:
	if _rush.is_empty():
		set_physics_process(false)
		return
	var target: Combatant = _rush.target if is_instance_valid(_rush.target) else null
	if target == null or not target.is_alive() or not _combatant.is_alive():
		_rush = {}
		return
	var to := target.body.global_position - _unit.global_position
	var flat := Vector2(to.x, to.z)
	var stop := _combatant.melee_range * 0.7
	_unit.facing = atan2(-to.x, -to.z)
	if flat.length() <= stop + RUSH_SPEED * delta:
		_unit.global_position += Vector3(to.x, 0.0, to.z).normalized() * maxf(flat.length() - stop, 0.0)
		_unit.global_position.y = target.body.global_position.y
		_arrive(_rush.spell, target)
		_rush = {}
		return
	var step := Vector3(to.x, 0.0, to.z).normalized() * RUSH_SPEED * delta
	_unit.global_position += step
	_unit.global_position.y = lerpf(_unit.global_position.y, target.body.global_position.y, 0.2)
	_unit.velocity = Vector3.ZERO


func is_rushing() -> bool:
	return not _rush.is_empty()


## A charge arriving: its energize (rage) and the stun its spell triggers,
## with that spell's damage.
func _arrive(spell: Dictionary, target: Combatant) -> void:
	for i in 3:
		match int(spell.get("Effect%d" % (i + 1), 0)):
			SpellDB.EFFECT_ENERGIZE:
				_combatant.gain_rage(SpellDB.effect_value(spell, i, _unit.profile.level, _combatant) / 10.0)
			SpellDB.EFFECT_TRIGGER_SPELL:
				var stun := SpellDB.get_spell(int(spell.get("EffectTriggerSpell%d" % (i + 1), 0)))
				if not stun.is_empty():
					_apply_stun(stun, target)
					if SpellDB.has_effect(stun, SpellDB.EFFECT_SCHOOL_DAMAGE):
						target.take_damage(roundi(SpellDB.effect_value(stun, 1, _unit.profile.level, _combatant)), _combatant)
	_combatant.attack_target = target
	Sfx.play_at("swing", _unit.global_position)


## Carries out a spell these rules cover once its cost is paid: forms and
## stances, charges and melee abilities. Returns false for other spells.
func cast(spell: Dictionary, target: Combatant) -> bool:
	if SpellDB.stance_form(spell) != 0:
		_enter_form(spell)
		return true
	if SpellDB.has_effect(spell, SpellDB.EFFECT_CHARGE) and target:
		_combatant.enter_combat()
		if target.body is Enemy:
			(target.body as Enemy).provoke(_combatant)
		_rush = { "spell": spell, "target": target }
		set_physics_process(true)
		return true
	return _melee_ability(spell, target)


## Abilities that hit with the yellow melee table and then leave a debuff or
## deal flat damage. Returns false for spells that aren't these.
func _melee_ability(spell: Dictionary, target: Combatant) -> bool:
	if target == null or SpellDB.target_type(spell) != SpellDB.TARGET_ENEMY or SpellDB.spell_range(spell, _combatant) > 5.0 or not SpellDB.uses_rage(spell):
		return false
	var me := _combatant
	var damage := 0.0
	for i in 3:
		if int(spell.get("Effect%d" % (i + 1), 0)) == SpellDB.EFFECT_SCHOOL_DAMAGE:
			damage += SpellDB.effect_value(spell, i, _unit.profile.level, _combatant)
	# Weapon damage effects (a design's weapon_percent_damage...): a weapon hit.
	var weapon := SpellDB.weapon_strike_damage(spell, me, _unit.profile.level, _normal_speed())
	if weapon >= 0.0:
		damage += weapon
	var landed := false
	if damage > 0.0:
		landed = me.strike(target, damage, true, spell)
	else:
		landed = _melee_roll(target)
	# Interrupt effects cut a cast short and lock its school.
	if landed and target.is_alive() and SpellDB.has_effect(spell, SpellDB.EFFECT_INTERRUPT_CAST):
		target.interrupt_cast(SpellDB.duration(spell, _combatant))
	if landed and target.is_alive() and SpellDB.has_effect(spell, SpellDB.EFFECT_APPLY_AURA):
		target.add_aura(spell, me)
		if SpellDB.has_effect(spell, SpellDB.AURA_MOD_STUN, true):
			target.stun(SpellDB.duration(spell, _combatant))
	if target.body is Enemy:
		(target.body as Enemy).provoke(me)
	return true


## A melee ability's miss, dodge and parry roll with no damage of its own.
func _melee_roll(target: Combatant) -> bool:
	var outcome := CombatRules.roll_melee_ability(_combatant, target)
	if outcome in [CombatRules.Outcome.MISS, CombatRules.Outcome.DODGE, CombatRules.Outcome.PARRY]:
		target.avoid(CombatRules.OUTCOME_TEXT[outcome], _combatant)
		return false
	_combatant.enter_combat()
	target.enter_combat()
	return true


func _apply_stun(stun: Dictionary, target: Combatant) -> void:
	target.add_aura(stun, _combatant)
	target.stun(SpellDB.duration(stun, _combatant))


## Changing form: the old form and its passive go, the new one and its
## passive come, and rage is lost.
func _enter_form(spell: Dictionary, sound := true) -> void:
	var me := _combatant
	for aura in me.auras.duplicate():
		var other: Dictionary = aura.spell
		if SpellDB.stance_form(other) != 0 or SpellDB.is_form_passive(other):
			me.remove_aura(int(other.Id), false)
	me.add_aura(spell, me)
	var passive := SpellDB.get_spell(SpellDB.linked_spell(int(spell.Id)))
	if not passive.is_empty():
		me.add_aura(passive, me)
	if me.power_type == SpellDB.POWER_RAGE:
		me.mana = 0.0
	if sound:
		Sfx.play_at("buff", _unit.global_position)


## Normalized speed for the main-hand weapon.
func _normal_speed() -> float:
	var weapon: Dictionary = _unit.profile.equipment.get(Inventory.Slot.MAIN_HAND, {})
	if weapon.is_empty():
		return NORMAL_SPEED
	var item := ItemDB.get_item(weapon.id)
	if Inventory.is_two_hander(weapon):
		return NORMAL_SPEED_TWO_HAND
	return NORMAL_SPEED_DAGGER if int(item.subclass) == WEAPON_SUBCLASS_DAGGER else NORMAL_SPEED


## Living enemies within a radius of a point, nearest first, at most `count`,
## leaving out `except`.
func _enemies_near(point: Vector3, radius: float, count: int, except: Combatant = null) -> Array[Combatant]:
	var near: Array[Enemy] = []
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy.combatant.is_alive() and enemy.combatant != except and enemy.state != Enemy.State.RETURN \
				and point.distance_to(enemy.global_position) <= radius and Combatant.open_between(enemy, point, enemy.global_position):
			near.append(enemy)
	near.sort_custom(func(a: Enemy, b: Enemy) -> bool: return point.distance_to(a.global_position) < point.distance_to(b.global_position))
	var found: Array[Combatant] = []
	for enemy in near.slice(0, count):
		found.append(enemy.combatant)
	return found
