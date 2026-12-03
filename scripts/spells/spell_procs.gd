class_name SpellProcs
extends Node
## Spell effects that fire from combat rather than from a cast: weapon
## enchants and a weapon's own "Chance on hit:" spell on melee hits, damage
## shields striking back at attackers (in their spell's school), auras whose
## linked spell strikes back (SPELL_AURA_PROC_TRIGGER_SPELL), charges used up
## by blows, and the Spellsword's Reprisal.
## Child of the SpellCaster; follows CMaNGOS classic's proc handling.

## SPELL_EFFECT_HEALTH_LEECH: Life Steal.
const EFFECT_HEALTH_LEECH := 9
## ProcFlags: struck by a melee swing (charges used up by blows).
const PROC_TAKEN_MELEE_HIT := 0x8

var _unit: PlayerUnit
var _combatant: Combatant


func _ready() -> void:
	_unit = get_parent().get_parent()
	_combatant = _unit.get_node("Combatant")
	_combatant.melee_hit_taken.connect(_on_hit_taken)
	_combatant.proc_event.connect(_on_proc_event)


## A melee hit landed, a swing or an ability that strikes with the weapon:
## the hand's weapon enchant may fire (CMaNGOS CastItemCombatSpell, run for
## melee swings and melee abilities alike). The off hand's swing rolls its own
## weapon's enchant. Each has a flat chance per hit (the game's own; classic
## scaled a rate per minute by weapon speed).
func _on_proc_event(flags: int, ex: int, target: Combatant, _spell: Dictionary, _amount: int) -> void:
	if flags & (Combatant.PROC_MELEE_HIT | Combatant.PROC_MELEE_ABILITY) == 0 or target == null:
		return
	if ex & (Combatant.PROC_EX_NORMAL | Combatant.PROC_EX_CRIT) == 0:
		return
	var off := _combatant.striking_off_hand
	var stack: Dictionary = _unit.profile.equipment.get(Inventory.Slot.OFF_HAND if off else Inventory.Slot.MAIN_HAND, {})
	if stack.is_empty():
		return
	for proc: Array in Enchanting.proc_spells(stack):
		if randf() * 100.0 < float(proc[1]):
			_enchant_effect(proc[0], target)
	# The weapon's own "Chance on hit:" spell.
	var item := ItemDB.get_item(int(stack.id))
	if int(item.get("spelltrigger_1", -1)) == ItemDB.TRIGGER_ON_HIT:
		var spell := SpellDB.get_spell(int(item.get("spellid_1", 0)))
		if not spell.is_empty() and randf() * 100.0 < ItemDB.on_hit_chance(item):
			_enchant_effect(spell, target)


## A proc enchant's spell: damage (Smite Demon only on demons), a leech, a
## heal and buff on you (Holy Strength) or a debuff on the target, which may
## resist it.
func _enchant_effect(spell: Dictionary, target: Combatant) -> void:
	var level := _unit.profile.level
	var only_type := int(spell.get("TargetCreatureType", 0))
	if only_type != 0 and target.body is Enemy and only_type & (1 << ((target.body as Enemy).creature_type() - 1)) == 0:
		return
	var school := int(spell.get("School", SpellDB.School.PHYSICAL))
	var aura_on_target := false
	for i in 3:
		var value := SpellDB.effect_value(spell, i, level, _combatant)
		var on_self := int(spell.get("EffectImplicitTargetA%d" % (i + 1), 0)) == SpellDB.TARGET_SELF
		match int(spell.get("Effect%d" % (i + 1), 0)):
			SpellDB.EFFECT_SCHOOL_DAMAGE:
				if target.is_alive():
					target.take_damage(roundi(value), _combatant, false, school)
			EFFECT_HEALTH_LEECH:
				if target.is_alive():
					target.take_damage(roundi(value), _combatant, false, school)
					_combatant.heal(roundi(value), false, _combatant)
			SpellDB.EFFECT_HEAL:
				_combatant.heal(roundi(value), false, _combatant)
			SpellDB.EFFECT_APPLY_AURA:
				if on_self:
					_combatant.add_aura(spell, _combatant)
				else:
					aura_on_target = true
	if aura_on_target and target.is_alive():
		if CombatRules.roll_spell(_combatant, target) == CombatRules.Outcome.RESIST:
			target.avoid("Resist", _combatant)
		else:
			target.add_aura(spell, _combatant)
			# A stun (Demonslaying's, a mace's) stops it, as aura 12 does.
			if SpellDB.has_effect(spell, SpellDB.AURA_MOD_STUN, true):
				target.stun(SpellDB.duration(spell, _combatant))


## Struck in melee: damage shields strike back in their spell's school, an
## aura that triggers a linked spell casts it at the attacker, and charges
## run down. Reprisal answers each blow from in front with a weapon strike.
func _on_hit_taken(attacker: Combatant) -> void:
	if attacker == null or not attacker.is_alive():
		return
	for aura in _combatant.auras.duplicate():
		var spell: Dictionary = aura.spell
		for i in 3:
			var kind := int(spell.get("EffectApplyAuraName%d" % (i + 1), 0))
			if kind == SpellDB.AURA_DAMAGE_SHIELD or kind == SpellDB.AURA_PROC_TRIGGER_DAMAGE:
				attacker.take_damage(roundi(aura.amounts[i]), _combatant, false, int(spell.get("School", SpellDB.School.PHYSICAL)))
		var strike := SpellDB.get_spell(SpellDB.linked_spell(int(spell.Id)))
		var struck_back := not strike.is_empty() and SpellDB.has_effect(spell, SpellDB.AURA_PROC_TRIGGER_SPELL, true)
		if struck_back and attacker.is_alive():
			_strike_back(strike, attacker)
		if spell.SpellName == "Reprisal" and attacker.is_alive() and _combatant.faces(attacker):
			_combatant.strike(attacker, _combatant.roll_weapon_damage())
		if aura.has("charges") and (struck_back or int(spell.get("ProcFlags", 0)) & PROC_TAKEN_MELEE_HIT):
			aura.charges -= 1
			if aura.charges <= 0:
				_combatant.remove_aura(int(spell.Id))


## A linked spell striking back: its damage, and its debuff if it has one.
func _strike_back(strike: Dictionary, attacker: Combatant) -> void:
	var school := int(strike.get("School", SpellDB.School.PHYSICAL))
	attacker.take_damage(roundi(SpellDB.effect_value(strike, 0, _unit.profile.level, _combatant)), _combatant, false, school)
	if attacker.is_alive() and SpellDB.has_effect(strike, SpellDB.EFFECT_APPLY_AURA):
		attacker.add_aura(strike, _combatant)
