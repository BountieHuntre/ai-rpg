class_name TalentProcs
extends Node
## Talents that fire from combat events (Combatant.proc_event): passive
## talents with SPELL_AURA_PROC_TRIGGER_SPELL cast their trigger spell when an
## event matches, as CMaNGOS's proc handling decides it. The event must be one
## of the talent's ProcFlags (or its spell_proc_event row's procFlags), go the
## way its procEx asks (a crit, a block; a landed hit by default), and come
## from the spells its family mask names; then its chance is rolled (procs per
## minute for weapon procs). Most trigger spells are buffs, debuffs, stuns or
## rage, applied generically. Buffs from talents that last a number of hits
## use up their charges here. Talents of SPELL_AURA_ADD_TARGET_TRIGGER put
## their trigger on the target of a landed spell of their school.
## Child of the SpellCaster.

static var AURA_DUMMY := 4
static var AURA_ADD_TARGET_TRIGGER := 109
const AURA_OBS_MOD_HEALTH := 20
const EFFECT_ADD_EXTRA_ATTACKS := 19
## procEx bits that say what to require (above them are server-internal flags).
const EX_OUTCOMES := 0xFFFF
const LANDED := Combatant.PROC_EX_NORMAL | Combatant.PROC_EX_CRIT

var _unit: PlayerUnit
var _combatant: Combatant
## Talent spell id -> time its proc can fire again.
var _ready_at: Dictionary = {}


func _ready() -> void:
	_unit = get_parent().get_parent()
	_combatant = _unit.get_node("Combatant")
	_combatant.proc_event.connect(_on_proc_event)


func _on_proc_event(flags: int, ex: int, other: Combatant, spell: Dictionary, amount: int) -> void:
	_use_charges(flags, ex, spell)
	for aura in _combatant.auras.duplicate():
		if not aura.get("talent", false):
			continue
		var talent: Dictionary = aura.spell
		for i in 3:
			var kind := int(talent.get("EffectApplyAuraName%d" % (i + 1), 0))
			if kind == AURA_ADD_TARGET_TRIGGER:
				# Landed harmful spells of the talent's school (its trigger's, else
				# any), at the talent's chance: the effect's amount (ProcChance
				# is 101 on these).
				var trigger_school := int(SpellDB.get_spell(int(talent.get("EffectTriggerSpell%d" % (i + 1), 0))).get("School", 0))
				var school_fits := trigger_school == 0 or int(spell.get("School", 0)) == trigger_school
				if flags & Combatant.PROC_NEGATIVE_SPELL and school_fits and ex & LANDED and randf() * 100.0 < aura.amounts[i]:
					_fire(talent, i, kind, other, spell, amount)
				break
			if kind == SpellDB.AURA_PROC_TRIGGER_SPELL or kind == AURA_DUMMY:
				if _matches(talent, flags, ex, spell) and _worth_it(talent, other) and _roll(talent):
					_fire(talent, i, kind, other, spell, amount)
				break


## Kill procs count only kills that give experience (as CMaNGOS's
## PROC_FLAG_KILL).
func _worth_it(talent: Dictionary, other: Combatant) -> bool:
	if int(_proc_info(talent).get("flags", talent.get("ProcFlags", 0))) & Combatant.PROC_KILL == 0:
		return true
	var enemy := other.body as Enemy if other else null
	return enemy != null and CombatRules.kill_xp(_unit.profile.level, enemy.level, enemy.elite) > 0


## Whether the event is one the talent answers.
func _matches(talent: Dictionary, flags: int, ex: int, spell: Dictionary) -> bool:
	var info := _proc_info(talent)
	var wanted_flags := int(info.get("flags", 0))
	if wanted_flags == 0:
		wanted_flags = int(talent.get("ProcFlags", 0))
	if wanted_flags & flags == 0:
		return false
	var wanted_ex := int(info.get("ex", 0)) & EX_OUTCOMES
	if wanted_ex != 0:
		if wanted_ex & ex == 0:
			return false
	elif ex & LANDED == 0:
		return false
	var mask := int(info.get("family_mask", 0))
	if mask != 0:
		if spell.is_empty() or int(spell.get("SpellFamilyFlags", 0)) & mask == 0:
			return false
		if int(info.get("family", 0)) != 0 and int(spell.get("SpellFamilyName", 0)) != int(info.family):
			return false
	var school_mask := int(info.get("school", 0))
	if school_mask != 0 and school_mask & (1 << int(spell.get("School", 0))) == 0:
		return false
	return true


## The proc's chance per hit: the row's chance, else the talent's ProcChance
## (no rates per minute, unlike classic). A cooldown keeps it from
## firing again too soon.
func _roll(talent: Dictionary) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	var id := int(talent.Id)
	if now < _ready_at.get(id, 0.0):
		return false
	var info := _proc_info(talent)
	var chance := float(talent.get("ProcChance", 100))
	if float(info.get("chance", 0.0)) > 0.0:
		chance = float(info.chance)
	if randf() * 100.0 >= chance:
		return false
	if float(info.get("cooldown", 0.0)) > 0.0:
		_ready_at[id] = now + float(info.cooldown)
	return true


func _fire(talent: Dictionary, effect: int, kind: int, other: Combatant, spell: Dictionary, _amount: int) -> void:
	var me := _combatant
	var level := _unit.profile.level
	var trigger := SpellDB.get_spell(int(talent.get("EffectTriggerSpell%d" % (effect + 1), 0)))
	if trigger.is_empty():
		return
	# A trigger put on the spell's target.
	if kind == AURA_ADD_TARGET_TRIGGER:
		if other and other.is_alive():
			other.add_aura(trigger, me)
		return
	if trigger.SpellName == "Dummy Trigger":
		return
	# Most triggers: on yourself (buffs, rage) or on the other unit.
	var target := me if int(trigger.get("EffectImplicitTargetA1", 1)) == SpellDB.TARGET_SELF else other
	if target == null or not is_instance_valid(target) or not target.is_alive():
		return
	for i in 3:
		match int(trigger.get("Effect%d" % (i + 1), 0)):
			SpellDB.EFFECT_ENERGIZE:
				var gain := SpellDB.effect_value(trigger, i, level)
				# The game's own: a share (%) of the mana the spell that set it
				# off cost (a design effect's `cost_share`).
				var share := float(trigger.get("EffectCostShare%d" % (i + 1), 0))
				if share > 0.0:
					gain = _caster().mana_cost(spell) * share / 100.0 if not spell.is_empty() else 0.0
				var before := me.mana
				var rage := int(trigger.get("EffectMiscValue%d" % (i + 1), 0)) == SpellDB.POWER_RAGE
				if rage:
					me.gain_rage(gain / 10.0)
				else:
					me.mana = minf(me.mana + gain, me.max_mana)
				# What was really gained (none past the top), for the HUD.
				if roundi(me.mana - before) > 0:
					me.energized.emit(roundi(me.mana - before), SpellDB.POWER_RAGE if rage else 0, str(talent.SpellName))
			EFFECT_ADD_EXTRA_ATTACKS:
				if me.attack_target and me.attack_target.is_alive():
					me.extra_attacks += maxi(roundi(SpellDB.effect_value(trigger, i, level)), 1)
	if SpellDB.has_effect(trigger, SpellDB.EFFECT_APPLY_AURA):
		if target != me and CombatRules.roll_spell(me, target) == CombatRules.Outcome.RESIST:
			target.avoid("Resist", me)
			return
		target.add_aura(trigger, me)
		var added := target.find_aura(func(other_spell: Dictionary) -> bool: return int(other_spell.Id) == int(trigger.Id))
		if not added.is_empty():
			added["from_talent"] = true
		if SpellDB.has_effect(trigger, SpellDB.AURA_MOD_STUN, true):
			target.stun(SpellDB.duration(trigger))
		if target.body is Enemy and target != me:
			(target.body as Enemy).provoke(me)


## Buffs from talents that last a number of hits lose one when an event they
## count happens (swings, hits, blocks).
func _use_charges(flags: int, ex: int, spell: Dictionary) -> void:
	for aura in _combatant.auras.duplicate():
		if not aura.get("from_talent", false) or not aura.has("charges"):
			continue
		var buff: Dictionary = aura.spell
		if not _matches(buff, flags, ex, spell):
			continue
		aura.charges -= 1
		if aura.charges <= 0:
			_combatant.remove_aura(int(buff.Id))


## The talent's spell_proc_event row: most are only on the first rank, and
## CMaNGOS uses it for every rank.
func _proc_info(spell: Dictionary) -> Dictionary:
	var info := SpellDB.proc_info(spell)
	if info.is_empty():
		info = SpellDB.proc_info(SpellDB.get_spell(Talents.first_rank_spell(int(spell.get("Id", 0)))))
	return info


func _caster() -> SpellCaster:
	return get_parent() as SpellCaster
