class_name Combatant
extends Node
## Health, mana, combat stats and auto-attack, shared by the player and
## enemies. Hits are resolved with the classic combat table in CombatRules.
## Must be a direct child of the unit's body.

signal swung(target: Combatant)
## The off hand swung at its target (Two-Weapon Fighting).
signal off_hand_swung(target: Combatant)
## A shot with the ranged weapon left for its target (Shoot).
signal shot(target: Combatant)
signal took_damage(amount: int, source: Combatant, crit: bool)
## The school of the hit took_damage is reporting (0 physical), for the
## floating combat text's colour.
var last_damage_school := 0
## A hit that was turned away entirely, such as a miss, dodge or resist.
signal avoided(text: String, source: Combatant)
signal healed(amount: int, crit: bool)
signal stunned
signal died
## A white melee swing hit (including glancing, crushing, blocked and crits).
signal auto_attack_landed(target: Combatant)
## True while the off hand's swing resolves, so its procs (the off-hand
## weapon's enchant) know which hand hit.
var striking_off_hand := false
signal auras_changed
## This combatant's hit landed on a target (damage greater than zero).
signal dealt_damage(target: Combatant)
## A melee swing landed on this unit (damage shields answer it).
signal melee_hit_taken(attacker: Combatant)
## This unit blocked a melee swing, fully or partly.
signal blocked_attack(attacker: Combatant)
## This unit's damage of a school landed on a target (Leeching Embrace heals from shadow).
signal damage_done(target: Combatant, amount: int, school: int)
## This unit's melee attack was dodged, parried or blocked ("Dodge"...): Riposte
## Strike waits for a dodge.
signal attack_avoided(target: Combatant, text: String)
## Something tries to cut this unit's cast short (Hilt Strike, Shield Smash),
## locking the spell's school for `lockout` seconds if it was casting.
signal interrupt_requested(lockout: float)
## This unit's cast was cut short.
signal cast_interrupted
## A combat event for procs, as CMaNGOS ProcFlags (what happened, from this
## unit's side) and procEx (how it went: PROC_EX_*). `other` is the other
## unit, `spell` the ability or spell ({} for a plain swing).
signal proc_event(flags: int, ex: int, other: Combatant, spell: Dictionary, amount: int)
## Mana or rage given by a spell or talent (power: 0 mana, 1 rage; amount in
## whole points), with the spell's name, for the HUD's "+12 Mana".
signal energized(amount: int, power: int, source: String)
## A shield soaked some damage (Runic Retaliation strikes back with it).
signal absorbed(amount: int, source: Combatant)

## ProcFlags (SpellDefines.h).
const PROC_KILL := 0x2
const PROC_MELEE_HIT := 0x4
const PROC_TAKEN_MELEE_HIT := 0x8
const PROC_MELEE_ABILITY := 0x10
## Ranged hits: Auto Shot's, and ranged abilities' (CMaNGOS
## PROC_FLAG_SUCCESSFUL_RANGED_HIT and _RANGED_SPELL_HIT).
const PROC_RANGED_AUTO := 0x40
const PROC_DONE_RANGED := 0x100
## The Ranger's Auto Shot (the spell its talents name for shots).
static var AUTO_SHOT := 75
const PROC_TAKEN_MELEE_ABILITY := 0x20
const PROC_POSITIVE_SPELL := 0x4000
const PROC_TAKEN_POSITIVE_SPELL := 0x8000
const PROC_NEGATIVE_SPELL := 0x10000
const PROC_TAKEN_NEGATIVE_SPELL := 0x20000
## procEx.
const PROC_EX_NORMAL := 0x1
const PROC_EX_CRIT := 0x2
const PROC_EX_CRITICAL_HIT := PROC_EX_CRIT
const PROC_EX_MISS := 0x4
const PROC_EX_RESIST := 0x8
const PROC_EX_DODGE := 0x10
const PROC_EX_PARRY := 0x20
const PROC_EX_BLOCK := 0x40
## The school of the last damage this unit took, for threat by school.
var last_hit_school := 0

## Leaving combat takes this long without dealing or taking hits, while no
## enemy is chasing.
static var COMBAT_TIMEOUT := 5.0
static var CRUSH_MULTIPLIER := 1.5
## Rage tops out at 100 (classic's 1000 tenths).
static var MAX_RAGE := 100
## Off-hand swings deal half damage (classic, before talents).
static var OFF_HAND_DAMAGE := 0.5
static var AURA_MOD_ROOT := 26
## The Magus's Beastshape: SPELL_AURA_MOD_CONFUSE holds the creature (it can't
## act), SPELL_AURA_TRANSFORM shows it as a sheep, and it heals itself
## this share of its health a second while it lasts (classic's polymorphed
## creatures regenerate quickly; the rate is a close guess).
static var AURA_MOD_CONFUSE := 5
static var AURA_TRANSFORM := 56
static var TRANSFORMED_REGEN := 0.1
## Mana Barrier: SPELL_AURA_MANA_SHIELD soaks damage, paid from mana at
## EffectMultipleValue mana a point.
static var AURA_MANA_SHIELD := 97
static var AURA_MOD_SKILL := 98
static var SKILL_DEFENSE := 95
static var AURA_MOD_OFFHAND_DAMAGE_PCT := 122
## SPELL_AURA_MECHANIC_RESISTANCE (Iron Resolve), and the stun mechanic.
static var AURA_MECHANIC_RESISTANCE := 117
static var MECHANIC_STUN := 12
## SPELL_AURA_OBS_MOD_HEALTH: heals a percent of max health each tick (Bloodied Resolve).
const AURA_OBS_MOD_HEALTH := 20

@export var display_name := ""
@export var level := 1
@export var max_health := 100
@export var max_mana := 0
@export var melee_range := 2.5

var is_player := false
## A pet's owner: its taps and kills are its owner's.
var owner_combatant: Combatant
## True while casting a spell with a cast time. Melee swings wait until the
## cast ends, but the swing timer keeps running (Player::Update in CMaNGOS
## only swings when no non-melee spell is being cast).
var is_casting := false
## Sitting players take crits from every melee swing and stand when hit.
var sitting := false
var armor := 0
var attack_power := 0
var min_damage := 1.0
var max_damage := 2.0
var swing_interval := 2.0
## Chances in percent, before the level-difference adjustments in CombatRules.
var melee_crit := 0.0
## Crit chance with ranged attacks, or -1 for the melee one (CharacterStats
## sets it apart when a talent needs a ranged weapon).
var ranged_crit := -1.0
var spell_crit := 0.0
var dodge := 0.0
var parry := 0.0
var block := 0.0
var block_value := 0

var health := 0
## Mana, or rage for a unit whose power_type is rage (the Man-at-Arms):
## max_mana is then MAX_RAGE, and it starts empty.
var mana := 0.0
var power_type := SpellDB.POWER_MANA
## Off-hand weapon (Two-Weapon Fighting): its damage range and swing time,
## 0 for none.
var off_min_damage := 0.0
var off_max_damage := 0.0
var off_swing_interval := 0.0
## Called with the target before a main-hand swing; returns true if it made
## the attack itself (Mighty Blow and Sweeping Cut replace the swing).
var swing_replacer: Callable
## The Spellsword's power built up in the blade, 0 to 5 (SpellswordAbilities).
var resonance := 0
## The Gravecaller's Grave Dust, gathered from the dead, 0 to 5
## (GravecallerAbilities).
var grave_dust := 0
## The Lanternbearer's Kindling, built by heals and spent by its greatest
## spells, 0 to 5 (LanternbearerAbilities).
var kindling := 0
## Until this time (msec) the unit can't fall below 1 health (Last Light).
var unkillable_until := 0
## Its auras as they were when it died (cleared at once): who had a curse on it.
var auras_at_death: Array[Dictionary] = []
## Called for each tick of damage over time this unit put on another:
## (target, aura, amount) -> amount (the Gravecaller's Putrefaction crits,
## Hungry Grave, Soul Rot).
var periodic_hook: Callable
## Changes damage before shields take it: (amount, school, source) -> amount
## (the Spellsword's Mirror Guard and Warding Mana).
var damage_filter: Callable
## A unit that takes a share of this one's damage while it's near (Bastion of
## Glyphs), and the share.
var guardian: Combatant
var guardian_share := 0.0
## Swings owed right away (Swordsman's Craft, Reckoner's Fury).
var extra_attacks := 0
var invulnerable := false
## While set, swings at this combatant whenever it is in melee range.
var attack_target: Combatant
## While set, shoots this combatant with the ranged weapon whenever it can
## (Shoot): in range, faced, standing still. Melee and shooting exclude each
## other.
var shoot_target: Combatant
## The ranged weapon: { "min", "max", "speed", "school", "kind", "range",
## "min_range" } (Inventory.gear_totals, CharacterStats), or {} for none.
var ranged_weapon: Dictionary = {}
var ranged_attack_power := 0
var _shot_left := 0.0
## Optional check of whether this unit is facing a world position.
var faces_point: Callable

## Buffs and debuffs: { "spell": spell_template row, "caster": Combatant,
## "remaining": seconds (-1 until cancelled), "duration": seconds }.
## After changing the list itself (not assigning it), call forget_aura_types.
var auras: Array[Dictionary] = []:
	set(value):
		auras = value
		_aura_types_known = false
		_ticking_known = false

## Its auras' effects by aura type, [aura, effect index] each in the auras'
## order, so asking after a type doesn't go through every aura: units ask
## whether they're stunned, rooted or slowed many times a step. Worked out
## again when next asked for after the auras change.
var _aura_types: Dictionary = {}
var _aura_types_known := false
const NO_EFFECTS: Array = []


func forget_aura_types() -> void:
	_aura_types_known = false
	_ticking_known = false


## Its auras that do something as time passes: those running out, and those
## with periodic effects. The rest (passives, stances, gear) needn't be gone
## through each step.
var _ticking: Array[Dictionary] = []
var _ticking_known := false


func _effects_of(aura_type: int) -> Array:
	if not _aura_types_known:
		_aura_types_known = true
		_aura_types = {}
		for aura in auras:
			for i in 3:
				var type := int(aura.spell.get("EffectApplyAuraName%d" % (i + 1), 0))
				if type == 0:
					continue
				if not _aura_types.has(type):
					_aura_types[type] = []
				_aura_types[type].append([aura, i])
	return _aura_types.get(aura_type, NO_EFFECTS)


const MISC_FIELDS := ["EffectMiscValue1", "EffectMiscValue2", "EffectMiscValue3"]

var _stun_left := 0.0
## Beastshape's healing, carried between frames.
var _transform_regen := 0.0
var _swing_left := 0.0
var _off_swing_left := 0.0
var _combat_left := 0.0
var _since_mana_spent := INF

@onready var body: Node3D = get_parent()


func _ready() -> void:
	add_to_group("combatants")
	reset()


func reset() -> void:
	health = max_health
	mana = 0.0 if uses_rage() else max_mana
	attack_target = null
	invulnerable = false
	_stun_left = 0.0
	_combat_left = 0.0
	resonance = 0
	grave_dust = 0
	clear_auras()


func is_alive() -> bool:
	return health > 0


func is_stunned() -> bool:
	return _stun_left > 0.0 or (not auras.is_empty() and (_frozen_self() or is_transformed()))


## Frozen Vigil (the Magus's Ice Block): a stun the unit put on itself holds
## it while the aura lasts (cancelled from the buff bar, it lets go).
func _frozen_self() -> bool:
	for effect: Array in _effects_of(SpellDB.AURA_MOD_STUN):
		if effect[0].caster == self:
			return true
	return false


## Beastshape: held as a sheep until it wears off or is hurt.
func is_transformed() -> bool:
	return has_aura_type(AURA_TRANSFORM)


## Ends a stun at once (Flicker breaks free of stuns and roots).
func clear_stun() -> void:
	_stun_left = 0.0


## Units that are stunned or dead can't dodge, parry or block.
func can_react() -> bool:
	return is_alive() and not is_stunned()


func is_in_combat() -> bool:
	return _combat_left > 0.0


func enter_combat() -> void:
	_combat_left = COMBAT_TIMEOUT


func seconds_since_mana_spent() -> float:
	return _since_mana_spent


func faces(other: Combatant) -> bool:
	return not faces_point.is_valid() or faces_point.call(other.body.global_position)


## Weapon and defense skill are always at their cap of 5 per level.
func max_skill() -> int:
	return level * 5


func weapon_skill() -> int:
	return max_skill()


## Anticipation adds defense skill (SPELL_AURA_MOD_SKILL on Defense, skill 95).
func defense_skill() -> int:
	return max_skill() + int(aura_total_exact(AURA_MOD_SKILL, SKILL_DEFENSE))


func distance_to(other: Combatant) -> float:
	return body.global_position.distance_to(other.body.global_position)


## Seconds an answer of `sees` is kept: units fighting ask every step.
static var SIGHT_EVERY := 0.15
var _sight_of := 0
var _sight_at := -100000
var _sight := true


## Whether nothing of the world (a wall, a cave's rock, a hill) is between it
## and another: swings, shots, pets' attacks and creatures noticing you all
## need it, as spells do.
func sees(other: Combatant) -> bool:
	if other == null or not is_instance_valid(other) or not body.is_inside_tree() or not other.body.is_inside_tree():
		return false
	var now := Time.get_ticks_msec()
	if _sight_of != other.get_instance_id() or now - _sight_at > SIGHT_EVERY * 1000.0:
		_sight_of = other.get_instance_id()
		_sight_at = now
		_sight = open_between(body, body.global_position, other.body.global_position)
	return _sight


## Whether nothing of the world is between two places, at eye height over each.
static func open_between(node: Node3D, from: Vector3, to: Vector3) -> bool:
	var eye := Vector3.UP * SpellCaster.EYE_HEIGHT
	var query := PhysicsRayQueryParameters3D.create(from + eye, to + eye, SpellCaster.WORLD_LAYER)
	return node.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Adds or refreshes an aura. The same spell replaces itself. Effect amounts
## are rolled once, at the caster's level, when the aura lands.
## Auras that stack (Rend Armor, up to five) add a stack instead, multiplying
## their amounts and refreshing the time.
func add_aura(spell: Dictionary, caster: Combatant) -> void:
	var stacks := 1
	var most := int(spell.get("StackAmount", 0))
	if most > 1:
		for old in auras:
			if int(old.spell.Id) == int(spell.Id) and old.caster == caster:
				stacks = mini(int(old.get("stacks", 1)) + 1, most)
	# A buff refreshed or stacked keeps its place among the others (its icon
	# stays where it was in the buff bar).
	var place := -1
	for n in auras.size():
		if int(auras[n].spell.Id) == int(spell.Id):
			place = n
			break
	remove_aura(int(spell.Id), false)
	# The caster's talents may lengthen it or strengthen its effects, and its
	# damage over time (SpellMods DURATION, ALL_EFFECTS, DOT).
	var length := SpellDB.duration(spell, caster)
	# Steadfast Glyphs shortens fears and stuns put on the unit.
	if length > 0.0 and caster != self and (SpellDB.has_effect(spell, SpellDB.AURA_MOD_FEAR, true) or SpellDB.has_effect(spell, SpellDB.AURA_MOD_STUN, true)):
		length *= 1.0 - minf(aura_total(SpellDB.AURA_CONTROL_DURATION_PCT), 100.0) / 100.0
	var amounts := []
	for i in 3:
		var amount := SpellDB.effect_value(spell, i, caster.level, caster) * stacks
		if int(spell.get("EffectApplyAuraName%d" % (i + 1), 0)) in [SpellDB.AURA_PERIODIC_DAMAGE, SpellDB.AURA_PERIODIC_LEECH]:
			amount = SpellMods.apply(caster, spell, SpellMods.DOT, amount)
		amounts.append(amount)
	var aura := { "spell": spell, "caster": caster, "remaining": length, "duration": length, "amounts": amounts }
	if stacks > 1:
		aura.stacks = stacks
	# Auras used up after a number of procs (Radiant Bulwark's blocks); talents
	# may add more (SpellMods CHARGES: Improved Shield Brace).
	if int(spell.get("ProcCharges", 0)) > 0:
		aura.charges = roundi(SpellMods.apply(caster, spell, SpellMods.CHARGES, int(spell.ProcCharges)))
	if place >= 0 and place <= auras.size():
		auras.insert(place, aura)
	else:
		auras.append(aura)
	forget_aura_types()
	auras_changed.emit()
	# A buff cast on the unit (not a passive, nor a debuff from the other
	# side): a ring rising from its feet.
	var hostile_caster := caster != null and is_instance_valid(caster) and (caster.body is Enemy) != (body is Enemy)
	if not hostile_caster and not SpellDB.is_passive(spell):
		Vfx.buff(body, int(spell.get("School", 0)))


## Sum of an aura type's amounts, optionally only effects whose misc value
## (a school mask for resistances, damage taken and immunities) overlaps mask.
func aura_total(aura_type: int, misc_mask := -1) -> float:
	var total := 0.0
	for effect: Array in _effects_of(aura_type):
		if misc_mask >= 0 and int(effect[0].spell[MISC_FIELDS[effect[1]]]) & misc_mask == 0:
			continue
		total += effect[0].amounts[effect[1]]
	return total


## Sum of an aura type's amounts whose misc value is exactly misc (a stat
## index for Litany of Fortitude; -1 there means every stat).
func aura_total_exact(aura_type: int, misc: int) -> float:
	var total := 0.0
	for effect: Array in _effects_of(aura_type):
		if int(effect[0].spell[MISC_FIELDS[effect[1]]]) == misc:
			total += effect[0].amounts[effect[1]]
	return total


## The strongest (most negative) amount of an aura type, or 0: slows don't add up.
func aura_lowest(aura_type: int) -> float:
	var lowest := 0.0
	for effect: Array in _effects_of(aura_type):
		lowest = minf(lowest, effect[0].amounts[effect[1]])
	return lowest


func uses_rage() -> bool:
	return power_type == SpellDB.POWER_RAGE


## Whether this unit has mana (not rage) to drink for and run out of.
func has_mana() -> bool:
	return max_mana > 0 and not uses_rage()


## Rage from a hit dealt (7.5 parts) or taken (2.5 parts) for its damage, as
## Player::RewardRage in CMaNGOS classic: damage / conversion * parts, the
## conversion growing with level.
func reward_rage(damage: int, dealt: bool) -> void:
	if not uses_rage() or damage <= 0:
		return
	var conversion := 0.0091107836 * level * level + 3.225598133 * level + 4.2652911
	gain_rage(damage / conversion * (7.5 if dealt else 2.5))


func gain_rage(amount: float) -> void:
	mana = clampf(mana + amount, 0.0, max_mana)


## Taunted units must attack whoever taunted them (Goad, Daring Roar).
func taunted_by() -> Combatant:
	for aura in auras:
		if SpellDB.has_effect(aura.spell, SpellDB.AURA_MOD_TAUNT, true) and is_instance_valid(aura.caster) and aura.caster.is_alive():
			return aura.caster
	return null


## Threat this unit causes with a school, as a factor (stances, Stubborn
## Defiance, Quiet Resolve: SPELL_AURA_MOD_THREAT by school; Shadow Kinship's
## threat modifier on Shadow spells).
func threat_multiplier(school := 0) -> float:
	var percent := aura_total(SpellDB.AURA_MOD_THREAT, 1 << school)
	if school == SpellDB.School.SHADOW:
		for aura in auras:
			for i in 3:
				var kind := int(aura.spell.get("EffectApplyAuraName%d" % (i + 1), 0))
				if kind == SpellMods.AURA_PCT and int(aura.spell.get("EffectMiscValue%d" % (i + 1), -1)) == SpellMods.THREAT:
					percent += aura.amounts[i]
	return maxf(1.0 + percent / 100.0, 0.0)


## Armor less any armor debuffs (Rend Armor), and percentage changes (Death
## Craving). A player's own armor auras are counted in CharacterStats.
func effective_armor() -> float:
	var total := float(armor)
	if not is_player:
		total += aura_total(SpellDB.AURA_MOD_RESISTANCE, 1)
	total *= 1.0 + aura_total(SpellDB.AURA_MOD_RESISTANCE_PCT, 1) / 100.0
	return maxf(total, 0.0)


## Rooted units can't move (Improved Hobble), but can still fight.
func is_rooted() -> bool:
	return has_aura_type(AURA_MOD_ROOT)


## Feared units run from whoever frightened them and can't fight.
static var AURA_MOD_FEIGN_DEATH := 66


## Still as Death (SPELL_AURA_FEIGN_DEATH): creatures pay no heed.
func is_feigning_death() -> bool:
	return has_aura_type(AURA_MOD_FEIGN_DEATH)


func is_feared() -> bool:
	return has_aura_type(SpellDB.AURA_MOD_FEAR)


## The unit that feared this one, or null.
func fear_source() -> Combatant:
	for aura in auras:
		if SpellDB.has_effect(aura.spell, SpellDB.AURA_MOD_FEAR, true) and is_instance_valid(aura.caster):
			return aura.caster
	return null


## Movement speed factor from speed auras: the strongest slow (Mind Rend) and
## any speed-ups.
func speed_multiplier() -> float:
	return maxf(1.0 + aura_total(SpellDB.AURA_MOD_INCREASE_SPEED) / 100.0 + aura_lowest(SpellDB.AURA_MOD_DECREASE_SPEED) / 100.0, 0.0)


## Damage done bonus in percent for a school (Kindled Power, Shroud of Shadow);
## ones that need a ranged weapon (Ranged Weapon Mastery) are for ranged
## attacks only (ranged_damage_percent).
func damage_done_percent(school: int) -> float:
	return aura_total(SpellDB.AURA_MOD_DAMAGE_PERCENT_DONE, 1 << school) - aura_total_ranged_only(SpellDB.AURA_MOD_DAMAGE_PERCENT_DONE, 1 << school)


## Ranged attacks' own damage bonus in percent, on top of damage_done_percent.
func ranged_damage_percent() -> float:
	return aura_total_ranged_only(SpellDB.AURA_MOD_DAMAGE_PERCENT_DONE, 1)


## Ranged weapon subclasses: bows, guns, thrown, crossbows and wands.
const RANGED_SUBCLASSES := (1 << 2) | (1 << 3) | (1 << 16) | (1 << 18) | (1 << 19)


## Whether a passive needs a ranged weapon (its EquippedItemSubClassMask
## names only ranged weapons): its bonus is for ranged attacks.
static func ranged_only(spell: Dictionary) -> bool:
	var mask := int(spell.get("EquippedItemSubClassMask", 0))
	return int(spell.get("EquippedItemClass", -1)) == 2 and mask > 0 and mask & ~RANGED_SUBCLASSES == 0


## aura_total of only the auras that need a ranged weapon.
func aura_total_ranged_only(aura_type: int, misc_mask := -1) -> float:
	var total := 0.0
	for aura in auras:
		if not ranged_only(aura.spell):
			continue
		for i in 3:
			if int(aura.spell["EffectApplyAuraName%d" % (i + 1)]) != aura_type:
				continue
			if misc_mask >= 0 and int(aura.spell["EffectMiscValue%d" % (i + 1)]) & misc_mask == 0:
				continue
			total += aura.amounts[i]
	return total


## This unit's creature type as a mask bit (1 << (CreatureType - 1)), for
## Monster Hunter and Manhunter: a creature's own, beasts for pets, and
## humanoids for player characters.
func creature_type_mask() -> int:
	if body is Enemy:
		return 1 << maxi((body as Enemy).creature_type() - 1, 0)
	if body is Pet:
		return 1
	return 1 << 6


func has_aura_type(aura_type: int, misc_mask := -1) -> bool:
	var effects := _effects_of(aura_type)
	if misc_mask < 0:
		return not effects.is_empty()
	for effect: Array in effects:
		if int(effect[0].spell[MISC_FIELDS[effect[1]]]) & misc_mask != 0:
			return true
	return false


## Divine Protection and Blessing of Protection: immune to a school.
func is_immune(school: int) -> bool:
	return has_aura_type(SpellDB.AURA_SCHOOL_IMMUNITY, 1 << school)


## Pacified units can't melee (Divine Protection, Blessing of Protection).
func is_pacified() -> bool:
	return has_aura_type(SpellDB.AURA_MOD_PACIFY)


## Puts back a saved aura with its remaining time and rolled amounts.
func restore_aura(spell: Dictionary, caster: Combatant, remaining: float, length: float, amounts: Array) -> void:
	remove_aura(int(spell.Id), false)
	auras.append({ "spell": spell, "caster": caster, "remaining": remaining, "duration": length, "amounts": amounts })
	forget_aura_types()
	auras_changed.emit()


## Auras kept across a save (the player's and playerbots'): ones it cast on
## itself and ones another player unit (the player or a playerbot) cast on it,
## with the caster's name, but not food and drink, which end when you stand.
## Creatures' debuffs aren't kept.
func saved_auras() -> Array:
	var saved := []
	for aura in auras:
		if int(aura.spell.get("AuraInterruptFlags", 0)) & SpellDB.AURA_INTERRUPT_NOT_SEATED != 0:
			continue
		# Passive talents (and pets' passives) are put back from the talents
		# themselves; saved, they'd come back as plain buffs that never proc.
		if aura.get("talent", false):
			continue
		var caster: Combatant = aura.caster if is_instance_valid(aura.caster) else null
		var caster_name: String = aura.get("caster_name", "")
		if caster_name == "" and caster != self:
			if caster == null or not caster.is_player:
				continue
			caster_name = caster.display_name
		var entry := { "id": int(aura.spell.Id), "remaining": aura.remaining, "duration": aura.duration, "amounts": aura.amounts }
		if caster_name != "":
			entry.caster = caster_name
		saved.append(entry)
	return saved


## Puts back saved_auras with the time they had left. One another unit cast
## goes back with that unit as its caster if it's in the world; otherwise it
## keeps the name until relink_auras finds it.
func restore_saved_auras(saved: Array) -> void:
	for entry: Dictionary in saved:
		var spell := SpellDB.get_spell(int(entry.id))
		if spell.is_empty():
			continue
		# Older saves kept passive talents: Talents.sync_passives puts them back.
		if SpellDB.is_passive(spell) and TalentText.is_talent_rank(int(entry.id)):
			continue
		var caster_name := str(entry.get("caster", ""))
		var caster := _player_unit_named(caster_name) if caster_name != "" else self
		restore_aura(spell, caster if caster else self, float(entry.remaining), float(entry.duration), entry.amounts)
		if caster == null:
			auras[-1].caster_name = caster_name


## After the spell data is read again (the spell editor's Apply Live): every
## unit's auras take their spell's new data, passive talents their new
## amounts, so a changed talent works at once.
static func refresh_aura_spells(tree: SceneTree) -> void:
	for node in tree.get_nodes_in_group("combatants"):
		var unit := node as Combatant
		for aura in unit.auras:
			var spell := SpellDB.get_spell(int(aura.spell.get("Id", 0)))
			if spell.is_empty():
				continue
			aura.spell = spell
			# A character's talents (a pet's passives scale with its owner's
			# talents, so they keep theirs).
			if aura.get("talent", false) and unit.body is PlayerUnit:
				for i in 3:
					aura.amounts[i] = SpellDB.effect_value(spell, i, unit.level)
		unit.forget_aura_types()
		unit.auras_changed.emit()


## Once every unit is in the world: auras restored before their caster was
## (the player loads before the bots) get their caster back.
static func relink_auras(tree: SceneTree) -> void:
	for node in tree.get_nodes_in_group("player_units"):
		var unit := (node as PlayerUnit).combatant
		for aura in unit.auras:
			if aura.has("caster_name"):
				var caster := unit._player_unit_named(aura.caster_name)
				if caster:
					aura.caster = caster
					aura.erase("caster_name")


func _player_unit_named(unit_name: String) -> Combatant:
	for node in get_tree().get_nodes_in_group("player_units"):
		var unit := (node as PlayerUnit).combatant
		if unit.display_name == unit_name:
			return unit
	return null


func remove_aura(spell_id: int, notify := true) -> void:
	var before := auras.size()
	auras = auras.filter(func(aura: Dictionary) -> bool: return int(aura.spell.Id) != spell_id)
	if notify and auras.size() != before:
		auras_changed.emit()


func find_aura(test: Callable) -> Dictionary:
	for aura in auras:
		if test.call(aura.spell):
			return aura
	return {}


## Takes every aura off but passive talents, which belong to the character.
func clear_auras() -> void:
	var before := auras.size()
	auras = auras.filter(func(aura: Dictionary) -> bool: return aura.get("talent", false))
	if auras.size() != before:
		auras_changed.emit()


## A passive talent's aura: permanent, from the unit itself, its amounts at
## the unit's level. Talents.sync_passives puts these on and takes them off.
## `modified_by` is a unit whose talents change it (a pet's passives, by
## its owner's).
func add_passive_aura(spell: Dictionary, modified_by: Combatant = null) -> void:
	var amounts := []
	for i in 3:
		amounts.append(SpellDB.effect_value(spell, i, level, modified_by))
	var aura := { "spell": spell, "caster": self, "remaining": -1.0, "duration": -1.0, "amounts": amounts, "talent": true }
	if int(spell.get("ProcCharges", 0)) > 0:
		aura.charges = int(spell.ProcCharges)
	auras.append(aura)
	forget_aura_types()


## Death removes every aura but stances, paladin auras, passive talents and
## death-persistent ones.
func _clear_auras_on_death() -> void:
	var before := auras.size()
	auras = auras.filter(func(aura: Dictionary) -> bool: return aura.get("talent", false) or SpellDB.persists_through_death(aura.spell))
	if auras.size() != before:
		auras_changed.emit()


func spend_mana(amount: int) -> void:
	if amount > 0:
		mana -= amount
		_since_mana_spent = 0.0


## Weapon damage plus the attack power bonus of AP / 14 per second of swing time.
## Flat physical damage done auras (Feeble Hex and Withering Touch lower it)
## apply too. A creature's attack power auras (Daunting Roar) count here, and
## a disarmed creature hits for half.
func roll_weapon_damage() -> float:
	var power := float(attack_power) + (0.0 if is_player else aura_total(SpellDB.AURA_MOD_ATTACK_POWER))
	var damage := randf_range(min_damage, max_damage) + maxf(power, 0.0) / 14.0 * swing_interval
	if not is_player and has_aura_type(SpellDB.AURA_MOD_DISARM):
		damage *= 0.5
	return maxf(damage + aura_total(SpellDB.AURA_MOD_DAMAGE_DONE, 1), 0.0)


## Weapon damage with the attack power bonus at a normalized speed (2.4 s for
## one-handers, 3.3 s for two-handers, 1.7 s for daggers), as abilities with
## SPELL_EFFECT_NORMALIZED_WEAPON_DMG roll it.
func roll_normalized_damage(speed: float) -> float:
	var damage := randf_range(min_damage, max_damage) + attack_power / 14.0 * speed
	return maxf(damage + aura_total(SpellDB.AURA_MOD_DAMAGE_DONE, 1), 0.0)


## Resolves a melee weapon attack from an ability (Mighty Blow, Riposte
## Strike): the yellow table, armor, and no rage. Returns whether it landed.
## `dodgeable` false leaves dodge, parry and block out (Riposte Strike).
## `spell` is the ability: talents may add to its crit chance (SpellMods).
func strike(target: Combatant, damage: float, dodgeable := true, spell: Dictionary = {}) -> bool:
	var extra_crit := SpellMods.flat(self, spell, SpellMods.CRITICAL_CHANCE)
	var outcome := CombatRules.roll_melee_ability(self, target, extra_crit)
	if not dodgeable and outcome in [CombatRules.Outcome.DODGE, CombatRules.Outcome.PARRY, CombatRules.Outcome.BLOCK]:
		outcome = CombatRules.Outcome.CRIT if randf() * 100.0 < CombatRules.melee_crit_chance(self, target) + extra_crit else CombatRules.Outcome.HIT
	return _resolve_melee(target, damage, outcome, false, spell)


## Resolves a melee ability against the target. Returns whether it landed.
func strike_with_ability(target: Combatant, damage: float) -> bool:
	return _resolve_melee(target, damage, CombatRules.roll_melee_ability(self, target))


## Resolves a harmful spell of a school (a SpellDB.School) against the
## target. Returns whether it landed.
func hit_with_spell(target: Combatant, damage: float, school := 0) -> bool:
	_engage(target)
	var outcome := CombatRules.roll_spell(self, target)
	if outcome == CombatRules.Outcome.RESIST:
		target.avoid(CombatRules.OUTCOME_TEXT[outcome], self)
		return false
	var crit := outcome == CombatRules.Outcome.CRIT
	var dealt := roundi(damage * (CombatRules.SPELL_CRIT_MULTIPLIER if crit else 1.0))
	target.take_damage(dealt, self, crit, school)
	var ex := PROC_EX_CRIT if crit else PROC_EX_NORMAL
	proc_event.emit(PROC_NEGATIVE_SPELL, ex, target, {"School": school}, dealt)
	target.proc_event.emit(PROC_TAKEN_NEGATIVE_SPELL, ex, self, {"School": school}, dealt)
	return true


## `spell` is the heal, for the healer's procs (Hearten, Inner Light).
func heal_with_spell(amount: float, healer: Combatant = null, extra_crit := 0.0, spell: Dictionary = {}) -> void:
	var crit := CombatRules.roll_heal(healer if healer else self, extra_crit) == CombatRules.Outcome.CRIT
	if healer:
		var ex := PROC_EX_CRIT if crit else PROC_EX_NORMAL
		healer.proc_event.emit(PROC_POSITIVE_SPELL, ex, self, spell, roundi(amount))
		proc_event.emit(PROC_TAKEN_POSITIVE_SPELL, ex, healer, spell, roundi(amount))
	# Kindled Power raises healing done.
	if healer:
		amount *= 1.0 + healer.aura_total(SpellDB.AURA_MOD_HEALING_DONE_PERCENT) / 100.0
	heal(roundi(amount * (CombatRules.SPELL_CRIT_MULTIPLIER if crit else 1.0)), crit, healer)


## School is a SpellDB.School. Flat "damage taken" auras for that school (such
## as Judgement of the Crusader for Holy) add to the hit.
func take_damage(amount: int, source: Combatant, crit := false, school := 0) -> void:
	if not is_alive() or invulnerable:
		return
	if is_immune(school):
		avoid("Immune", source)
		return
	amount += int(aura_total(SpellDB.AURA_MOD_DAMAGE_TAKEN, 1 << school))
	# Percentage damage done (Kindled Power, Shroud of Shadow) and taken.
	var percent := 1.0 + aura_total(SpellDB.AURA_MOD_DAMAGE_PERCENT_TAKEN, 1 << school) / 100.0
	if source and is_instance_valid(source):
		percent *= 1.0 + source.damage_done_percent(school) / 100.0
		# Monster Hunter, Manhunter: more damage, and more on crits, to a kind.
		var kind := creature_type_mask()
		percent *= 1.0 + source.aura_total(SpellDB.AURA_MOD_DAMAGE_DONE_VERSUS, kind) / 100.0
		if crit:
			percent *= 1.0 + source.aura_total(SpellDB.AURA_MOD_CRIT_DAMAGE_VERSUS, kind) / 100.0
	# Rooted Stance: critical strikes on the unit hurt less.
	if crit:
		percent *= 1.0 - aura_total(SpellDB.AURA_CRIT_DAMAGE_TAKEN_PCT) / 100.0
	amount = maxi(roundi(amount * percent), 0)
	if damage_filter.is_valid():
		amount = int(damage_filter.call(amount, school, source))
	# Shelter of Wicks (a Lanternbearer's talent): its party near it takes
	# less from creatures' spells.
	if school != 0 and is_player and source and source.body is Enemy and amount > 0:
		amount = roundi(amount * (1.0 - LanternbearerAbilities.shelter_for(self)))
	# Bastion of Glyphs: a guardian close by takes a share.
	if guardian and is_instance_valid(guardian) and guardian != self and guardian.is_alive() and amount > 0 			and guardian.guardian_share > 0.0 and distance_to(guardian) <= 10.0:
		var share := roundi(amount * guardian.guardian_share)
		amount -= share
		guardian.take_damage(share, source, false, school)
	amount = _absorb(amount, school, source)
	enter_combat()
	# Last Light: held at 1 health while it lasts.
	if amount >= health and unkillable_until > Time.get_ticks_msec():
		amount = health - 1
	if amount <= 0:
		return
	health = maxi(health - amount, 0)
	last_hit_school = school
	reward_rage(amount, false)
	last_damage_school = school
	took_damage.emit(amount, source, crit)
	Vfx.hit(body, school, crit)
	if source and is_instance_valid(source) and amount > 0:
		source.dealt_damage.emit(self)
		source.damage_done.emit(self, amount, school)
	_break_on_damage(amount)
	if health == 0:
		attack_target = null
		auras_at_death = auras.duplicate()
		_clear_auras_on_death()
		died.emit()
		if source and is_instance_valid(source):
			source.proc_event.emit(PROC_KILL, PROC_EX_NORMAL, self, {}, amount)


## Absorb shields (Sanctified Ward) soak damage of their schools until used up;
## Mana Barrier pays for what it soaks with mana, ending when that runs out.
func _absorb(amount: int, school: int, source: Combatant) -> int:
	for aura in auras.duplicate():
		var spell: Dictionary = aura.spell
		for i in 3:
			if amount > 0 and int(spell["EffectApplyAuraName%d" % (i + 1)]) == AURA_MANA_SHIELD \
					and int(spell["EffectMiscValue%d" % (i + 1)]) & (1 << school) != 0:
				var per_point := float(spell.get("EffectMultipleValue%d" % (i + 1), 2.0))
				# Improved Mana Barrier lowers it (the caster's spell modifiers).
				per_point = maxf(SpellMods.apply(self, spell, SpellMods.MULTIPLE_VALUE, per_point), 0.01)
				var shielded := mini(mini(amount, int(aura.amounts[i])), int(mana / per_point))
				if shielded > 0:
					aura.amounts[i] -= shielded
					mana -= shielded * per_point
					amount -= shielded
					absorbed.emit(shielded, source)
					if amount <= 0:
						avoid("Absorb", source)
				if aura.amounts[i] <= 0 or mana < per_point:
					remove_aura(int(spell.Id))
				continue
			if amount <= 0 or int(spell["EffectApplyAuraName%d" % (i + 1)]) != SpellDB.AURA_SCHOOL_ABSORB:
				continue
			if int(spell["EffectMiscValue%d" % (i + 1)]) & (1 << school) == 0:
				continue
			var soaked := mini(amount, int(aura.amounts[i]))
			aura.amounts[i] -= soaked
			amount -= soaked
			if soaked > 0:
				absorbed.emit(soaked, source)
			if amount <= 0:
				avoid("Absorb", source)
			if aura.amounts[i] <= 0:
				remove_aura(int(spell.Id))
	return amount


## Damage ends auras that break on it (Bind the Dead, Featherfall), and may
## break fear: the chance is the damage over 25 per level less 150 (at least
## 50), as HandleRemoveByDamageChanceProc in CMaNGOS.
func _break_on_damage(amount: int) -> void:
	if not is_alive():
		return
	var limit := 25.0 * level - 150.0 if level > 8 else 50.0
	for aura in auras.duplicate():
		var spell: Dictionary = aura.spell
		var breaks := int(spell.get("AuraInterruptFlags", 0)) & SpellDB.AURA_INTERRUPT_DAMAGE != 0
		if SpellDB.has_effect(spell, SpellDB.AURA_MOD_FEAR, true) and randf() * 100.0 < amount / limit * 100.0:
			breaks = true
		if breaks:
			remove_aura(int(spell.Id))
			if SpellDB.has_effect(spell, SpellDB.AURA_MOD_STUN, true) or SpellDB.has_effect(spell, AURA_MOD_CONFUSE, true):
				_stun_left = 0.0


func avoid(text: String, source: Combatant) -> void:
	if is_alive() and not invulnerable:
		enter_combat()
		avoided.emit(text, source)
		if text in ["Parry", "Block"]:
			Vfx.deflect(body)
			Sfx.play_at("parry", body.global_position)


## The healer, when there is one, draws threat from the creatures fighting
## this unit.
func heal(amount: int, crit := false, healer: Combatant = null) -> void:
	if not is_alive():
		return
	# Feeble Hex lowers healing taken.
	amount = maxi(roundi(amount * (1.0 + aura_total(SpellDB.AURA_MOD_HEALING_PCT) / 100.0)), 0)
	var gained := mini(amount, max_health - health)
	health = mini(health + amount, max_health)
	healed.emit(amount, crit)
	if amount > 0:
		Vfx.heal(body, crit)
	if healer and healer.is_player and is_player and gained > 0:
		Enemy.add_heal_threat(self, healer, gained)


## Interrupts the spell this unit is casting, if any (an effect like Hilt
## Strike's): its school is locked for `lockout` seconds.
func interrupt_cast(lockout := 0.0) -> void:
	if is_alive() and is_casting:
		interrupt_requested.emit(lockout)


## Whether an aura makes it immune to a mechanic (Beast Fury: stuns).
func is_immune_to_mechanic(mechanic: int) -> bool:
	for aura in auras:
		for i in 3:
			if int(aura.spell.get("EffectApplyAuraName%d" % (i + 1), 0)) == SpellDB.AURA_MECHANIC_IMMUNITY 					and int(aura.spell.get("EffectMiscValue%d" % (i + 1), 0)) == mechanic:
				return true
	return false


func stun(duration: float) -> void:
	if not is_alive() or invulnerable:
		return
	# Beast Fury: immune to stuns (SPELL_AURA_MECHANIC_IMMUNITY).
	if is_immune_to_mechanic(MECHANIC_STUN):
		avoid("Immune", null)
		return
	# Iron Resolve and Unbending Will: a chance to shrug stuns off.
	if randf() * 100.0 < aura_total_exact(AURA_MECHANIC_RESISTANCE, MECHANIC_STUN):
		avoid("Resist", null)
		return
	# Steadfast Glyphs shortens them.
	duration *= 1.0 - minf(aura_total(SpellDB.AURA_CONTROL_DURATION_PCT), 100.0) / 100.0
	_stun_left = maxf(_stun_left, duration)
	stunned.emit()


func _physics_process(delta: float) -> void:
	if not is_alive():
		return
	_stun_left = maxf(_stun_left - delta, 0.0)
	_swing_left = maxf(_swing_left - delta, 0.0)
	_combat_left = maxf(_combat_left - delta, 0.0)
	_off_swing_left = maxf(_off_swing_left - delta, 0.0)
	_since_mana_spent += delta
	_tick_auras(delta)
	if is_transformed() and health < max_health:
		_transform_regen += max_health * TRANSFORMED_REGEN * delta
		var regained := int(_transform_regen)
		_transform_regen -= regained
		health = mini(health + regained, max_health)

	if attack_target and (not is_instance_valid(attack_target) or not attack_target.is_alive()):
		attack_target = null
	var can_swing := attack_target and not is_stunned() and not is_pacified() and not is_feared() and not is_casting
	if can_swing and extra_attacks > 0 and distance_to(attack_target) <= melee_range and sees(attack_target):
		extra_attacks -= 1
		swung.emit(attack_target)
		var extra_target := attack_target
		if _resolve_melee(extra_target, roll_weapon_damage(), CombatRules.roll_auto_attack(self, extra_target), true):
			auto_attack_landed.emit(extra_target)
	elif not can_swing:
		extra_attacks = 0
	if can_swing and attack_target and faces(attack_target) and distance_to(attack_target) <= melee_range and sees(attack_target):
		if _swing_left == 0.0:
			swung.emit(attack_target)
			var target := attack_target
			if not (swing_replacer.is_valid() and swing_replacer.call(target)):
				if _resolve_melee(target, roll_weapon_damage(), CombatRules.roll_auto_attack(self, target), true):
					auto_attack_landed.emit(target)
			_swing_left = swing_interval * _creature_swing_factor()
		# The off hand swings on its own timer, for half damage.
		if off_swing_interval > 0.0 and _off_swing_left == 0.0 and attack_target:
			var target := attack_target
			off_hand_swung.emit(target)
			# Two-Weapon Craft raises the off hand's share (SPELL_AURA_MOD_OFFHAND_DAMAGE_PCT).
			var share := OFF_HAND_DAMAGE * (1.0 + aura_total(AURA_MOD_OFFHAND_DAMAGE_PCT) / 100.0)
			var damage := (randf_range(off_min_damage, off_max_damage) + attack_power / 14.0 * off_swing_interval) * share
			striking_off_hand = true
			var landed := _resolve_melee(target, damage, CombatRules.roll_auto_attack(self, target), true)
			striking_off_hand = false
			if landed:
				auto_attack_landed.emit(target)
			_off_swing_left = off_swing_interval
	_tick_shooting(delta)


# Shooting.

## Starts shooting a target with the ranged weapon (stopping melee); the first
## shot goes after half a second, as classic's Auto Shot.
func start_shooting(target: Combatant) -> void:
	attack_target = null
	if shoot_target != target:
		_shot_left = maxf(_shot_left, SHOT_DELAY)
	shoot_target = target
	_engage(target)


func stop_shooting() -> void:
	shoot_target = null


## Why it can't shoot a target now, or "" (the range checks of Shoot).
func shot_problem(target: Combatant) -> String:
	if ranged_weapon.is_empty():
		return "You need a ranged weapon equipped."
	var distance := distance_to(target)
	if distance > float(ranged_weapon.range):
		return "Out of range."
	if distance < float(ranged_weapon.min_range):
		return "Target is too close."
	if not sees(target):
		return SpellCaster.ERR_LINE_OF_SIGHT
	return ""


static var SHOT_DELAY := 0.5
## Yards a second arrows, shot and wand bolts fly.
static var SHOT_SPEED := 40.0


func _tick_shooting(delta: float) -> void:
	_shot_left = maxf(_shot_left - delta, 0.0)
	if shoot_target == null:
		return
	if not is_instance_valid(shoot_target) or not shoot_target.is_alive() or ranged_weapon.is_empty():
		shoot_target = null
		return
	if _shot_left > 0.0 or is_stunned() or is_pacified() or is_feared() or is_casting:
		return
	# Moving holds the shot (classic's Auto Shot and wands need you still).
	if body.has_method("is_moving") and body.is_moving():
		return
	if not faces(shoot_target) or not shot_problem(shoot_target).is_empty():
		return
	_shot_left = float(ranged_weapon.speed)
	var target := shoot_target
	shot.emit(target)
	_launch_shot(target)


## Sends a shot flying; it lands when it gets there.
func _launch_shot(target: Combatant) -> void:
	launch_shot_flight(target, _land_shot.bind(target))


## A shot from its ranged weapon flying at a target, running `on_hit` when it
## gets there (an ability's shot, which lands at once, passes nothing): an
## arrow from a bow or crossbow, a bullet from a gun, else a small block
## (a wand's in its school's colour).
func launch_shot_flight(target: Combatant, on_hit := Callable()) -> void:
	if ranged_weapon.is_empty() or body == null or not body.is_inside_tree():
		return
	var flight := Projectile.new()
	var mesh := MeshInstance3D.new()
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var kind := int(ranged_weapon.get("kind", 0))
	if kind in BOW_KINDS or kind == GUN_KIND:
		mesh.mesh = Vfx.shot_mesh("arrow" if kind in BOW_KINDS else "bullet")
		flight.point_along = true
	else:
		var box := BoxMesh.new()
		var wand := int(ranged_weapon.school) != 0
		box.size = Vector3.ONE * (0.18 if wand else 0.08)
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = SHOT_COLORS.get(int(ranged_weapon.school), Color(0.85, 0.8, 0.6))
		box.material = material
		mesh.mesh = box
	flight.add_child(mesh)
	body.get_parent().add_child(flight)
	flight.launch(body.global_position + Vector3.UP * 1.3, target, SHOT_SPEED, on_hit if on_hit.is_valid() else func() -> void: pass)
	if flight.point_along:
		flight.point_at(target.body.global_position + Vector3.UP * Projectile.AIM_HEIGHT)


## Ranged weapon subclasses that shoot arrows (bows, crossbows) and bullets
## (guns).
const BOW_KINDS := [2, 18]
const GUN_KIND := 3


## Bolt colours by school (physical, holy, fire, nature, frost, shadow, arcane).
const SHOT_COLORS := {
	1: Color(1, 0.95, 0.6), 2: Color(1, 0.5, 0.15), 3: Color(0.4, 0.9, 0.3), 4: Color(0.5, 0.8, 1),
	5: Color(0.55, 0.25, 0.75), 6: Color(0.85, 0.6, 1),
}


## A shot arrives: wands are spells of their school (a resist roll, spell
## crits, no armour); bows, guns and thrown weapons are physical (miss,
## block, crit, armour), with ranged attack power, as CMaNGOS's ranged
## attacks. Neither can be dodged or parried, and they earn no rage.
func _land_shot(target: Combatant) -> void:
	if not is_instance_valid(target) or not target.is_alive() or ranged_weapon.is_empty():
		return
	var weapon := ranged_weapon
	var school := int(weapon.school)
	var damage := randf_range(float(weapon.min), float(weapon.max))
	if school != 0:
		var outcome := CombatRules.roll_spell(self, target)
		if outcome == CombatRules.Outcome.RESIST:
			target.avoid("Resist", self)
			return
		var crit := outcome == CombatRules.Outcome.CRIT
		target.take_damage(roundi(damage * (CombatRules.SPELL_CRIT_MULTIPLIER if crit else 1.0)), self, crit, school)
		return
	# Quarry's Mark adds ranged attack power against its target.
	damage += (ranged_attack_power + target.aura_total(127)) / 14.0 * float(weapon.speed)
	var shot_outcome := CombatRules.roll_ranged(self, target)
	match shot_outcome:
		CombatRules.Outcome.MISS:
			target.avoid("Miss", self)
			return
		CombatRules.Outcome.CRIT:
			# Grievous Shots raises Auto Shot's crit bonus.
			damage *= 1.0 + (CombatRules.MELEE_CRIT_MULTIPLIER - 1.0) * (1.0 + SpellMods.percent(self, SpellDB.get_spell(Combatant.AUTO_SHOT), SpellMods.CRIT_DAMAGE_BONUS) / 100.0)
	damage *= 1.0 + ranged_damage_percent() / 100.0
	damage = CombatRules.reduce_by_armor(damage, target, self)
	if shot_outcome == CombatRules.Outcome.BLOCK:
		target.blocked_attack.emit(self)
		damage = maxf(damage - target.block_value, 0.0)
		if damage <= 0.0:
			target.avoid("Block", self)
			return
	target.take_damage(roundi(damage), self, shot_outcome == CombatRules.Outcome.CRIT)
	# Auto Shot's hit, for procs (Hawk Spirit's Quick Shots).
	proc_event.emit(PROC_RANGED_AUTO, PROC_EX_CRIT if shot_outcome == CombatRules.Outcome.CRIT else PROC_EX_NORMAL, target, SpellDB.get_spell(Combatant.AUTO_SHOT), roundi(damage))


## Ground Slam slows a creature's swings (players' haste is in CharacterStats).
func _creature_swing_factor() -> float:
	if is_player:
		return 1.0
	var haste := aura_total(SpellDB.AURA_MOD_MELEE_HASTE)
	return 1.0 / (1.0 + haste / 100.0) if haste >= 0.0 else 1.0 - haste / 100.0


const TICK_KEYS := ["tick0", "tick1", "tick2"]


func _tick_auras(delta: float) -> void:
	if not _ticking_known:
		_ticking_known = true
		_ticking = auras.filter(func(aura: Dictionary) -> bool: return aura.remaining > 0.0 or not _periodic_effects(aura.spell).is_empty())
	if _ticking.is_empty():
		return
	var expired := false
	# (The list is made afresh when the auras change, never changed in place.)
	for aura in _ticking:
		_tick_periodic(aura, delta)
		if aura.remaining > 0.0:
			aura.remaining -= delta
			expired = expired or aura.remaining <= 0.0
	if expired:
		# A negative duration means the aura lasts until cancelled.
		auras = auras.filter(func(aura: Dictionary) -> bool: return aura.duration < 0.0 or aura.remaining > 0.0)
		auras_changed.emit()


## Periodic effects tick every EffectAmplitude milliseconds: mana (Boon of
## Clarity), damage and healing over time, draining life (Ravening Blight)
## and spells triggered on each tick (Cleanse Sickness).
const PERIODIC_KINDS := [
	SpellDB.AURA_PERIODIC_ENERGIZE, SpellDB.AURA_PERIODIC_DAMAGE, SpellDB.AURA_PERIODIC_HEAL,
	SpellDB.AURA_PERIODIC_LEECH, SpellDB.AURA_PERIODIC_TRIGGER_SPELL, AURA_OBS_MOD_HEALTH,
]


## Each spell's periodic effects, [index, aura kind, period], worked out once.
static var _periodic_of: Dictionary = {}


static func _periodic_effects(spell: Dictionary) -> Array:
	var id := int(spell.get("Id", 0))
	if _periodic_of.has(id):
		return _periodic_of[id]
	var effects := []
	for i in 3:
		var kind := int(spell.get("EffectApplyAuraName%d" % (i + 1), 0))
		var period := int(spell.get("EffectAmplitude%d" % (i + 1), 0)) / 1000.0
		if kind in PERIODIC_KINDS and period > 0.0:
			effects.append([i, kind, period])
	if id != 0:
		_periodic_of[id] = effects
	return effects


func _tick_periodic(aura: Dictionary, delta: float) -> void:
	var spell: Dictionary = aura.spell
	for effect: Array in _periodic_effects(spell):
		var i: int = effect[0]
		var kind: int = effect[1]
		var period: float = effect[2]
		var key: String = TICK_KEYS[i]
		aura[key] = aura.get(key, 0.0) + delta
		while aura[key] >= period:
			aura[key] -= period
			var amount: float = aura.amounts[i]
			var caster: Combatant = aura.caster if is_instance_valid(aura.caster) else null
			if kind == SpellDB.AURA_PERIODIC_ENERGIZE:
				# Rage comes in tenths (Blood Fury's misc value 1 is rage).
				var rage := int(spell.get("EffectMiscValue%d" % (i + 1), 0)) == SpellDB.POWER_RAGE
				if rage == uses_rage():
					mana = minf(mana + (amount / 10.0 if rage else amount), max_mana)
			elif not is_alive():
				return
			elif kind == SpellDB.AURA_PERIODIC_HEAL:
				heal(roundi(amount), false, caster)
			elif kind == AURA_OBS_MOD_HEALTH:
				heal(roundi(max_health * amount / 100.0), false, caster)
			elif kind == SpellDB.AURA_PERIODIC_TRIGGER_SPELL:
				_triggered(SpellDB.get_spell(int(spell.get("EffectTriggerSpell%d" % (i + 1), 0))))
			else:
				var before := health
				if caster and caster.periodic_hook.is_valid():
					amount = float(caster.periodic_hook.call(self, aura, amount))
				take_damage(roundi(amount), caster, false, int(spell.get("School", 0)))
				# Draining life heals the caster by what it took, times the effect's multiplier.
				if kind == SpellDB.AURA_PERIODIC_LEECH and caster and caster.is_alive():
					var multiplier := float(spell.get("EffectMultipleValue%d" % (i + 1), 1.0))
					caster.heal(roundi((before - health) * (multiplier if multiplier > 0.0 else 1.0)), false, caster)
			if not aura in auras:
				return


## A spell an aura on this unit triggers each tick. Only dispels so far
## (Cleanse Sickness Effect): one harmful effect of the type, from a creature.
func _triggered(spell: Dictionary) -> void:
	if int(spell.get("Effect1", 0)) != SpellDB.EFFECT_DISPEL:
		return
	var kind := int(spell.get("EffectMiscValue1", 0))
	for aura in auras:
		var caster: Combatant = aura.caster if is_instance_valid(aura.caster) else null
		var from_creature := caster == null or not caster.is_player
		if from_creature and int(aura.spell.get("Dispel", 0)) == kind:
			remove_aura(int(aura.spell.Id))
			return


func _engage(target: Combatant) -> void:
	enter_combat()
	target.enter_combat()


## `white` marks an auto-attack swing, which earns rage.
func _resolve_melee(target: Combatant, damage: float, outcome: CombatRules.Outcome, white := false, spell: Dictionary = {}) -> bool:
	_engage(target)
	# Procs see a plain swing or an ability, and how it went.
	var dealt := PROC_MELEE_HIT if spell.is_empty() else PROC_MELEE_ABILITY
	var taken := PROC_TAKEN_MELEE_HIT if spell.is_empty() else PROC_TAKEN_MELEE_ABILITY
	match outcome:
		CombatRules.Outcome.MISS, CombatRules.Outcome.DODGE, CombatRules.Outcome.PARRY:
			target.avoid(CombatRules.OUTCOME_TEXT[outcome], self)
			if outcome != CombatRules.Outcome.MISS:
				attack_avoided.emit(target, CombatRules.OUTCOME_TEXT[outcome])
			var avoided_ex: int = {CombatRules.Outcome.MISS: PROC_EX_MISS, CombatRules.Outcome.DODGE: PROC_EX_DODGE}.get(outcome, PROC_EX_PARRY)
			proc_event.emit(dealt, avoided_ex, target, spell, 0)
			target.proc_event.emit(taken, avoided_ex, self, spell, 0)
			return false
		CombatRules.Outcome.GLANCE:
			damage *= CombatRules.glance_multiplier(self, target)
		CombatRules.Outcome.CRIT:
			# Deep Thrust raises an ability's crit bonus (SpellMods CRIT_DAMAGE_BONUS).
			var bonus := (CombatRules.MELEE_CRIT_MULTIPLIER - 1.0) * (1.0 + SpellMods.percent(self, spell, SpellMods.CRIT_DAMAGE_BONUS) / 100.0)
			damage *= 1.0 + bonus
		CombatRules.Outcome.CRUSH:
			damage *= CRUSH_MULTIPLIER
	damage = CombatRules.reduce_by_armor(damage, target, self)
	var ex := PROC_EX_CRIT if outcome == CombatRules.Outcome.CRIT else PROC_EX_NORMAL
	if outcome == CombatRules.Outcome.BLOCK:
		target.blocked_attack.emit(self)
		attack_avoided.emit(target, CombatRules.OUTCOME_TEXT[outcome])
		damage = maxf(damage - target.block_value, 0.0)
		ex = PROC_EX_BLOCK | (PROC_EX_NORMAL if damage > 0.0 else 0)
		if damage <= 0.0:
			target.avoid(CombatRules.OUTCOME_TEXT[outcome], self)
			proc_event.emit(dealt, ex, target, spell, 0)
			target.proc_event.emit(taken, ex, self, spell, 0)
			return true
	if white:
		reward_rage(roundi(damage), true)
	target.take_damage(roundi(damage), self, outcome == CombatRules.Outcome.CRIT)
	if target.is_alive():
		target.melee_hit_taken.emit(self)
	proc_event.emit(dealt, ex, target, spell, roundi(damage))
	target.proc_event.emit(taken, ex, self, spell, roundi(damage))
	return true
