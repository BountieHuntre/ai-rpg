class_name LanternbearerAbilities
extends Node
## The Lanternbearer's abilities, for the SpellCaster (the game's own class;
## its data is data/classes/lanternbearer.json, built from its design by
## tools/class_designs/build_class_data.py lanternbearer). Child of the
## SpellCaster, asked first:
##   Kindling (Combatant.kindling, 0 to 5): each heal landing on a wounded
##   target gives 1 (Light of Dawn once a cast), a critical Ember Bolt 1, and
##   with Kindled Wrath Ember Bolt, Candlemark, Searing Gaze and Flare a chance
##   on a hit; Banked Coals a chance more on each heal. It fades KINDLING_FADE
##   seconds after combat. Held, each keeps KINDLING_REGEN % of Spirit's mana
##   regeneration going while casting (CharacterStats). Light of Dawn,
##   Dawnfire, Lantern Ward, Flare, Rekindle and Kindle Hope spend it all, for
##   more; Mending Glow (up to 2), Snuff (2), Purge (1) and Pilgrim's Pace
##   (up to 3) take a little for an extra.
##   Heals, wards, Flare, Dawnfire, Snuff, Purge, Rekindle, Beacon, Pilgrim's
##   Pace, Lantern's Rest, Kindle Hope and the talent abilities are carried
##   out here by name; Hearthlight, Candlemark, Shroud of Embers and Torchlit
##   Road are the SpellCaster's from their effects, with talents added here.
##   Holding a lantern keeps Lantern Light on (spells 5 yards further).
##   Talents with rules of their own are read from their auras (`_talent`).

const FAMILY := 15
const HOLY := SpellDB.School.HOLY
const ERR_NO_KINDLING := "You have no Kindling"
const ERR_NOT_DEAD := "Target is not dead"

## The most Kindling held.
static var MAX_KINDLING := 5
## Seconds out of combat before Kindling fades.
static var KINDLING_FADE := 15.0
## Mana regeneration kept going while casting, in % of Spirit's, for each
## Kindling held.
static var KINDLING_REGEN := 4.0
## Light of Dawn and Dawnfire: more for each Kindling spent.
static var DAWN_PER_KINDLING := 0.2
## Lantern Ward: more absorb for each Kindling spent, and from how many what's
## left of it heals when it ends.
static var WARD_PER_KINDLING := 0.15
static var WARD_HEALS_FROM := 3
## Flare: more damage for each Kindling spent, and from how many it knocks
## enemies back, how far.
static var FLARE_PER_KINDLING := 0.15
static var FLARE_KNOCKS_FROM := 3
static var FLARE_KNOCKBACK := 6.0
## Rekindle: more health and mana for each Kindling spent.
static var REKINDLE_PER_KINDLING := 0.1
## Mending Glow: at most this much Kindling taken, each this much faster and
## this much stronger.
static var GLOW_KINDLING := 2
static var GLOW_FASTER := 0.5
static var GLOW_PER_KINDLING := 0.1
## Snuff's silence: Kindling taken, seconds.
static var SNUFF_KINDLING := 2
static var SNUFF_SILENCE := 3.0
## Pilgrim's Pace: at most this much Kindling, each this many seconds more.
static var PACE_KINDLING := 3
static var PACE_PER_KINDLING := 2.0
## Kindle Hope: the share of mana each Kindling gives back, in %.
static var HOPE_PER_KINDLING := 6.0
## Light of Dawn heals this many, most hurt first (Lightbringer's Grace adds).
static var DAWN_TARGETS := 5
## Unfailing Flame: heals on targets below this share of health are this much stronger.
static var UNFAILING_BELOW := 0.35
static var UNFAILING_BONUS := 0.2
## Eternal Hearth: Hearthlight also on the party this near its target, this share as strong.
static var ETERNAL_RADIUS := 8.0
static var ETERNAL_SHARE := 0.5
## Hearthstone Lantern: heals this % of health every HEARTH_TICK seconds.
static var HEARTH_HEAL := 1.0
static var HEARTH_TICK := 2.0
## Lantern's Rest: % of health and mana a second to the party near.
static var REST_PER_SECOND := 4.0
## Searing Gaze's burn: per level, besides a third of spell power.
static var GAZE_PER_LEVEL := 3.0
## Daybreak: damage and healing per level over its time.
static var DAYBREAK_PER_LEVEL := 6.0
## Dawnbreak: Dawnfire's extra damage at 5 Kindling.
static var DAWNBREAK_BONUS := 0.3
## Last Light: a third of the target's health when it ends.
static var LAST_LIGHT_HEAL := 0.33
## Undimmed: how often it can ward the Lanternbearer, seconds.
static var UNDIMMED_EVERY := 60.0
## Ashes to Ashes: how near the fallen the party is healed.
static var ASHES_RADIUS := 8.0
## Shelter of Wicks: how near the party must be.
static var SHELTER_RANGE := 30.0
## How often the lantern in hand is looked at, seconds.
static var CHECK_EVERY := 1.0

static var _all: Array[LanternbearerAbilities] = []

var caster: SpellCaster
var _unit: PlayerUnit
var _combatant: Combatant
var _check_left := 0.0
var _out_of_combat := 0.0
## Lantern Wards out: { "target", "aura", "kindled", "start" } (what's left
## heals at the end, Wardlight heals from what it soaked).
var _wards: Array[Dictionary] = []
## Hearthstone Lanterns set down: { "node", "at", "left", "tick" }.
var _lanterns: Array[Dictionary] = []
## Last Light's target, and when it ends (msec).
var _last_light: Combatant
var _last_light_until := 0
var _beacon: Combatant
var _rest_tick := 0.0
var _undimmed_at := -INF
var _was_feared := false
## Kindling taken for the Mending Glow now being cast (its cast time was cut).
var _glow_kindling := 0


func _ready() -> void:
	caster = get_parent()
	_unit = caster.get_parent()
	_combatant = _unit.get_node("Combatant")
	_combatant.proc_event.connect(_on_own_proc)
	_combatant.stunned.connect(_undimmed)
	_combatant.died.connect(func() -> void:
		_combatant.kindling = 0
		_end_lanterns())
	_all.append(self)


func _exit_tree() -> void:
	_all.erase(self)
	_end_lanterns()


func _is_lanternbearer() -> bool:
	return ClassicData.rules_class(_unit.profile.char_class) == ClassicData.CharClass.LANTERNBEARER


func _level() -> int:
	return _unit.profile.level


## A passive talent's amount from its aura, or 0 without it.
func _talent(talent_name: String, effect := 0) -> float:
	for aura in _combatant.auras:
		if aura.spell.SpellName == talent_name and int(aura.spell.get("Attributes", 0)) & SpellDB.ATTR_PASSIVE:
			return float(aura.amounts[effect])
	return 0.0


## Whether it knows a talent ("dummy" talents with no value of their own).
func _knows(talent_name: String) -> bool:
	for aura in _combatant.auras:
		if aura.spell.SpellName == talent_name and aura.get("talent", false):
			return true
	return false


func _helper_aura(helper: String, target: Combatant, length: float, amount := INF) -> Dictionary:
	var spell := FalconerAbilities._helper(helper)
	if spell.is_empty() or target == null or not target.is_alive():
		return {}
	target.add_aura(spell, _combatant)
	var aura := target.find_aura(func(other: Dictionary) -> bool: return int(other.Id) == int(spell.Id))
	if aura.is_empty():
		return {}
	aura.remaining = length
	aura.duration = length
	if amount != INF:
		aura.amounts[0] = amount
	if SpellDB.has_effect(spell, SpellDB.AURA_MOD_STUN, true):
		target.stun(length)
	if SpellDB.has_effect(spell, SpellDB.AURA_MOD_SILENCE, true):
		target.interrupt_cast(length)
	target.auras_changed.emit()
	return aura


## Shelter of Wicks: the share (0-1) a unit takes less from creatures'
## spells, from the Lanternbearer with the most of it in its party (or
## itself) within SHELTER_RANGE.
static func shelter_for(unit: Combatant) -> float:
	var best := 0.0
	for lanternbearer in _all:
		var me := lanternbearer._combatant
		if me == null or not is_instance_valid(me) or not me.is_alive():
			continue
		if me != unit and not (Party.has_unit(me) and Party.has_unit(unit)):
			continue
		if me != unit and me.distance_to(unit) > SHELTER_RANGE:
			continue
		best = maxf(best, lanternbearer._talent("Shelter of Wicks") / 100.0)
	return best


# Kindling.

## Kindling gained (or spent, negative), kept within 0 and the most.
func gain_kindling(amount: int) -> void:
	_combatant.kindling = clampi(_combatant.kindling + amount, 0, MAX_KINDLING)
	# Gained out of combat, it lasts its fade time from now.
	if amount > 0:
		_out_of_combat = 0.0


## Takes up to `most` Kindling (all of it by default); returns what was taken.
func spend_kindling(most := MAX_KINDLING) -> int:
	var spent := mini(_combatant.kindling, most)
	_combatant.kindling -= spent
	return spent


## The chance (in %) a talent gives, rolled.
func _chance(talent_name: String) -> bool:
	var chance := _talent(talent_name)
	return chance > 0.0 and randf() * 100.0 < chance


func _physics_process(delta: float) -> void:
	if not _is_lanternbearer():
		set_physics_process(false)
		return
	if _combatant.is_in_combat():
		_out_of_combat = 0.0
	else:
		_out_of_combat += delta
		if _out_of_combat >= KINDLING_FADE:
			_combatant.kindling = 0
	_check_left -= delta
	if _check_left <= 0.0:
		_check_left = CHECK_EVERY
		_keep_lantern_light()
		var feared := _combatant.is_feared()
		if feared and not _was_feared:
			_undimmed()
		_was_feared = feared
	_watch_wards()
	_tick_lanterns(delta)
	if _last_light and _last_light_until > 0 and Time.get_ticks_msec() >= _last_light_until:
		if is_instance_valid(_last_light) and _last_light.is_alive():
			_heal(_last_light, _last_light.max_health * LAST_LIGHT_HEAL, {}, false)
		_last_light = null
		_last_light_until = 0
	# Lantern's Rest: the party near rests while it's held.
	if caster.channeling and str(caster.casting.get("SpellName", "")) == "Lantern's Rest":
		_rest_tick -= delta
		if _rest_tick <= 0.0:
			_rest_tick += 1.0
			_rest_round()
	else:
		_rest_tick = 0.0


## Lantern Light while a lantern is in the off hand.
func _keep_lantern_light() -> void:
	var holding := _holds_lantern()
	var has := not _combatant.find_aura(func(spell: Dictionary) -> bool: return spell.SpellName == "Lantern Light").is_empty()
	if holding and not has:
		_combatant.add_passive_aura(FalconerAbilities._helper("Lantern Light"), _combatant)
	elif has and not holding:
		_combatant.remove_aura(int(FalconerAbilities._helper("Lantern Light").Id), false)


## Whether a lantern is held in the off hand (a held off-hand item named so).
func _holds_lantern() -> bool:
	var stack: Dictionary = _unit.profile.equipment.get(Inventory.Slot.OFF_HAND, {})
	if stack.is_empty():
		return false
	var item := ItemDB.get_item(int(stack.get("id", 0)))
	return "lantern" in str(item.get("name", "")).to_lower() or "lamp" in str(item.get("name", "")).to_lower()


# Casting.

## Why a Lanternbearer ability can't be used now, or "".
func problem(spell: Dictionary, target: Combatant) -> String:
	if int(spell.get("SpellFamilyName", 0)) != FAMILY:
		return ""
	match str(spell.SpellName):
		"Kindle Hope":
			if _combatant.kindling <= 0:
				return ERR_NO_KINDLING
		"Lantern's Rest":
			if _combatant.is_in_combat():
				return SpellCaster.ERR_IN_COMBAT
		"Rekindle":
			if target == null or target.is_alive() or not target.body is Bot:
				return ERR_NOT_DEAD
	return ""


## A spell's cast time, Mending Glow's cut by the Kindling it will take.
func cast_time(spell: Dictionary, time: float) -> float:
	if int(spell.get("SpellFamilyName", 0)) != FAMILY or spell.SpellName != "Mending Glow":
		return time
	_glow_kindling = mini(_combatant.kindling, GLOW_KINDLING)
	return maxf(time - _glow_kindling * GLOW_FASTER, 0.5)


## Dawnbreak: Dawnfire costs nothing at full Kindling.
func costs_nothing(spell: Dictionary) -> bool:
	return int(spell.get("SpellFamilyName", 0)) == FAMILY and spell.SpellName == "Dawnfire" \
		and _combatant.kindling >= MAX_KINDLING and _knows("Dawnbreak")


## Carries out a Lanternbearer ability once paid for. False for spells it
## leaves to the SpellCaster.
func cast(spell: Dictionary, target: Combatant) -> bool:
	if int(spell.get("SpellFamilyName", 0)) != FAMILY:
		return false
	var me := _combatant
	var level := _level()
	match str(spell.SpellName):
		"Kindle":
			_heal_spell(spell, target)
		"Mending Glow":
			var taken := spend_kindling(_glow_kindling)
			_glow_kindling = 0
			_heal_spell(spell, target, 1.0 + GLOW_PER_KINDLING * taken)
		"Hearthlight":
			_hearthlight(spell, target)
		"Light of Dawn":
			var spent := spend_kindling()
			var count := DAWN_TARGETS + roundi(_talent("Lightbringer's Grace"))
			var group := caster._group_near(SpellDB.effect_radius(spell, 0, me) if SpellDB.effect_radius(spell, 0, me) > 0.0 else 30.0)
			group.sort_custom(func(a: PlayerUnit, b: PlayerUnit) -> bool:
				return float(a.combatant.health) / a.combatant.max_health < float(b.combatant.health) / b.combatant.max_health)
			var gave := false
			for unit: PlayerUnit in group.slice(0, count):
				var wounded := unit.combatant.health < unit.combatant.max_health
				_heal(unit.combatant, _heal_amount(spell, unit.combatant) * (1.0 + DAWN_PER_KINDLING * spent), spell, false)
				if wounded and not gave:
					gave = true
					gain_kindling(1)
			Vfx.release(_unit, HOLY)
		"Lantern Ward":
			_ward(spell, target)
		"Ember Bolt":
			caster._spell_damage(spell, target, _stoked())
		"Candlemark":
			if caster._debuff(spell, target):
				_scale_own_aura(target, spell, _stoked())
		"Searing Gaze":
			if caster._debuff(spell, target):
				var aura := _own_aura(target, spell)
				if not aura.is_empty():
					var ticks := maxf(SpellDB.duration(spell, me) / 2.0, 1.0)
					aura.amounts[0] = (level * GAZE_PER_LEVEL + caster._spell_power() / 3.0) / ticks
				_wrath()
		"Flare":
			_flare(spell)
		"Dawnfire":
			var full := me.kindling >= MAX_KINDLING
			var spent := spend_kindling()
			var multiplier := 1.0 + DAWN_PER_KINDLING * spent
			if full and _knows("Dawnbreak"):
				multiplier *= 1.0 + DAWNBREAK_BONUS
			var radius := maxf(SpellDB.effect_radius(spell, 0, me), 8.0)
			var center := target.body.global_position
			Vfx.pillar(_unit, center, radius)
			for enemy in caster._melee._enemies_near(center, radius, 99):
				caster._spell_damage(spell, enemy, multiplier)
		"Snuff":
			target.interrupt_cast(SpellDB.duration(spell, me))
			if me.kindling >= SNUFF_KINDLING:
				spend_kindling(SNUFF_KINDLING)
				_helper_aura("Snuffed", target, SNUFF_SILENCE)
			if target.body is Enemy:
				(target.body as Enemy).provoke(me)
			Sfx.play_at("bolt_hit", target.body.global_position)
		"Purge":
			var removals := 1 + roundi(_talent("Clean Flame"))
			if me.kindling >= 1:
				spend_kindling(1)
				removals += 1
			_purge(target, removals)
		"Rekindle":
			var spent := spend_kindling()
			var bonus := 1.0 + REKINDLE_PER_KINDLING * spent
			var bot := target.body as Bot
			if bot:
				bot.resurrect(roundi(SpellDB.effect_value(spell, 0, level, me) * bonus), roundi(SpellDB.effect_value(spell, 1, level, me) * bonus))
				Sfx.play_at("heal", _unit.global_position)
		"Pilgrim's Pace":
			var taken := spend_kindling(PACE_KINDLING)
			var length := SpellDB.duration(spell, me) + taken * PACE_PER_KINDLING + _talent("Pilgrim's Road")
			for unit in caster._group_near(30.0):
				if _knows("Pilgrim's Road"):
					for aura in unit.combatant.auras.duplicate():
						if SpellDB.has_effect(aura.spell, SpellDB.AURA_MOD_DECREASE_SPEED, true) and aura.caster != unit.combatant:
							unit.combatant.remove_aura(int(aura.spell.Id))
				unit.combatant.add_aura(spell, me)
				var aura := _own_aura(unit.combatant, spell)
				if not aura.is_empty():
					aura.remaining = length
					aura.duration = length
			Sfx.play_at("buff", _unit.global_position)
		"Gloamward":
			for unit in caster._group_near(30.0):
				caster._buff(spell, unit.combatant)
		"Beacon":
			if _beacon and is_instance_valid(_beacon) and _beacon != target:
				_beacon.remove_aura(int(spell.Id))
			_beacon = target
			caster._buff(spell, target)
		"Kindle Hope":
			var spent := spend_kindling()
			var before := me.mana
			me.mana = minf(me.mana + me.max_mana * HOPE_PER_KINDLING * spent / 100.0, me.max_mana)
			me.energized.emit(roundi(me.mana - before), 0, "Kindle Hope")
			Vfx.release(_unit, HOLY)
			Sfx.play_at("buff", _unit.global_position)
		"Lantern's Rest":
			caster._start_channel(spell, me)
			_rest_tick = 1.0
		"Hearthstone Lantern":
			_set_lantern(spell)
		"Last Light":
			_last_light = target
			_last_light_until = Time.get_ticks_msec() + roundi(SpellDB.duration(spell, me) * 1000.0)
			target.unkillable_until = _last_light_until
			caster._buff(spell, target)
		"Daybreak":
			var radius := maxf(SpellDB.effect_radius(spell, 0, me), 15.0)
			var length := SpellDB.duration(spell, me)
			var per_tick := (level * DAYBREAK_PER_LEVEL + caster._spell_power()) / maxf(length / 2.0, 1.0)
			for enemy in caster._melee._enemies_near(_unit.global_position, radius, 99):
				_helper_aura("Daybreak Flame", enemy, length, per_tick)
				if enemy.body is Enemy:
					(enemy.body as Enemy).provoke(me)
			for unit in caster._group_near(radius):
				_helper_aura("Daybreak Warmth", unit.combatant, length, per_tick)
			Vfx.release(_unit, HOLY)
			Vfx.light(_unit, _unit.global_position + Vector3.UP, Vfx.school_color(HOLY), 4.0, 1.0)
		_:
			# Shroud of Embers and Torchlit Road: the SpellCaster's.
			return false
	return true


# Heals.

## A heal's amount for a target: the spell's roll plus spell power, more on
## the badly hurt with Unfailing Flame.
func _heal_amount(spell: Dictionary, target: Combatant) -> float:
	var amount := SpellDB.effect_value(spell, 0, _level(), _combatant) + caster._spell_power() * SpellDB.direct_coefficient(int(spell.get("Id", 0)))
	if _knows("Unfailing Flame") and target.health < target.max_health * UNFAILING_BELOW:
		amount *= 1.0 + UNFAILING_BONUS
	return amount


## A direct heal spell on its target: Kindling if it was hurt.
func _heal_spell(spell: Dictionary, target: Combatant, multiplier := 1.0) -> void:
	var wounded := target.health < target.max_health
	_heal(target, _heal_amount(spell, target) * multiplier, spell)
	if wounded:
		gain_kindling(1)


## Heals a target (crits and talents as any spell heal) and echoes it to the
## Beacon; Banked Coals may give Kindling.
func _heal(target: Combatant, amount: float, spell: Dictionary, coals := true) -> void:
	if target == null or not target.is_alive():
		return
	var crit := caster._talent_crit(spell) if not spell.is_empty() else 0.0
	target.heal_with_spell(amount, _combatant, crit, spell)
	Sfx.play_at("heal", target.body.global_position)
	if coals and _chance("Banked Coals"):
		gain_kindling(1)
	if _beacon and is_instance_valid(_beacon) and _beacon != target and _beacon.is_alive() and not spell.is_empty():
		var beacon := _beacon.find_aura(func(other: Dictionary) -> bool: return other.SpellName == "Beacon")
		if beacon.is_empty():
			_beacon = null
		else:
			_beacon.heal(roundi(amount * float(beacon.amounts[0]) / 100.0), false, _combatant)


## Hearthlight: the SpellCaster's heal over time, stronger with Hearthkeeper,
## with Lit Window and Eternal Hearth.
func _hearthlight(spell: Dictionary, target: Combatant) -> void:
	var wounded := target.health < target.max_health
	caster._buff(spell, target)
	_strengthen_hearthlight(target, spell, 1.0)
	if wounded:
		gain_kindling(1)
	if _chance("Banked Coals"):
		gain_kindling(1)
	if _knows("Eternal Hearth"):
		for unit in caster._group_near(60.0):
			var friend := unit.combatant
			if friend == target or friend.distance_to(target) > ETERNAL_RADIUS:
				continue
			caster._buff(spell, friend)
			_strengthen_hearthlight(friend, spell, ETERNAL_SHARE)


func _strengthen_hearthlight(target: Combatant, spell: Dictionary, share: float) -> void:
	var aura := _own_aura(target, spell)
	if aura.is_empty():
		return
	for i in aura.amounts.size():
		aura.amounts[i] = float(aura.amounts[i]) * share * (1.0 + _talent("Hearthkeeper") / 100.0)
	var lit := _talent("Lit Window")
	if lit > 0.0:
		_helper_aura("Window Light", target, float(aura.duration), -lit)


# Wards.

## Lantern Ward: spends all Kindling for a stronger ward; one target at a
## time (two with Keeper of the Flame); Bulwark of Light's armor while it holds.
func _ward(spell: Dictionary, target: Combatant) -> void:
	var spent := spend_kindling()
	var most := 2 if _knows("Keeper of the Flame") else 1
	_wards = _wards.filter(func(ward: Dictionary) -> bool: return is_instance_valid(ward.target) and ward.aura in ward.target.auras)
	while _wards.size() >= most:
		var oldest: Dictionary = _wards.pop_front()
		if oldest.target != target:
			oldest.target.remove_aura(int(spell.Id))
	caster._buff(spell, target)
	var aura := _own_aura(target, spell)
	if aura.is_empty():
		return
	aura.amounts[0] = float(aura.amounts[0]) * (1.0 + WARD_PER_KINDLING * spent)
	_wards.append({ "target": target, "aura": aura, "kindled": spent, "start": float(aura.amounts[0]) })
	var bulwark := _talent("Bulwark of Light")
	if bulwark > 0.0:
		_helper_aura("Lantern's Bulwark", target, float(aura.duration), bulwark)


## Wards that ended: what was left heals at 3 Kindling or more, Wardlight heals
## from what was soaked; Bulwark of Light's armor goes with them.
func _watch_wards() -> void:
	if _wards.is_empty():
		return
	for ward in _wards.duplicate():
		var target: Combatant = ward.target if is_instance_valid(ward.target) else null
		if target and ward.aura in target.auras:
			continue
		_wards.erase(ward)
		if target == null or not target.is_alive():
			continue
		var left := maxf(float(ward.aura.amounts[0]), 0.0)
		var heal := 0.0
		if int(ward.kindled) >= WARD_HEALS_FROM:
			heal += left
		heal += (float(ward.start) - left) * _talent("Wardlight") / 100.0
		if heal >= 1.0:
			_heal(target, heal, {}, false)
		for aura in target.auras.duplicate():
			if aura.spell.SpellName == "Lantern's Bulwark" and aura.caster == _combatant:
				target.remove_aura(int(aura.spell.Id))


## Undimmed: stunned or feared, a ward of a share of its health, once a minute.
func _undimmed() -> void:
	var share := _talent("Undimmed")
	var now := Time.get_ticks_msec() / 1000.0
	if share <= 0.0 or now - _undimmed_at < UNDIMMED_EVERY:
		return
	_undimmed_at = now
	_helper_aura("Undimmed Ward", _combatant, 10.0, _combatant.max_health * share / 100.0)


## Purge: magic and disease effects from enemies, up to `count`.
func _purge(target: Combatant, count: int) -> void:
	for aura in target.auras.duplicate():
		if count <= 0:
			break
		if caster._dispellable(aura, target) and int(aura.spell.get("Dispel", 0)) in [1, 3]:
			target.remove_aura(int(aura.spell.Id))
			count -= 1
	Sfx.play_at("heal", _unit.global_position)


# Fire.

## Stoked Flames: Ember Bolt and Candlemark stronger for the Kindling held.
func _stoked() -> float:
	return 1.0 + _talent("Stoked Flames") * _combatant.kindling / 100.0


## Flare: holy fire round the Lanternbearer, stronger for the Kindling spent;
## at 3 or more it throws enemies back; Smoke and Glare blinds them.
func _flare(spell: Dictionary) -> void:
	var me := _combatant
	var spent := spend_kindling()
	var radius := maxf(SpellDB.effect_radius(spell, 0, me), 10.0)
	var blind := _talent("Smoke and Glare")
	var hit := false
	Vfx.shockwave(_unit, _unit.global_position + Vector3.UP * 0.5, Vfx.school_color(HOLY), radius, 0.4)
	for enemy in caster._melee._enemies_near(_unit.global_position, radius, 99):
		if caster._spell_damage(spell, enemy, 1.0 + FLARE_PER_KINDLING * spent):
			hit = true
			if enemy.is_alive() and spent >= FLARE_KNOCKS_FROM:
				_knock_back(enemy)
			if enemy.is_alive() and blind > 0.0:
				_helper_aura("Dazzled", enemy, blind)
	if hit:
		_wrath()


## Pushes an enemy away from the Lanternbearer, as far as the way is open.
func _knock_back(enemy: Combatant) -> void:
	var away := enemy.body.global_position - _unit.global_position
	away.y = 0.0
	if away.length() < 0.1:
		away = Vector3(-sin(_unit.facing), 0.0, -cos(_unit.facing))
	var to := enemy.body.global_position + away.normalized() * FLARE_KNOCKBACK
	if Combatant.open_between(enemy.body, enemy.body.global_position, to):
		var tween := enemy.body.create_tween()
		tween.tween_property(enemy.body, "global_position", to, 0.25)


## Kindled Wrath: a chance at Kindling from a damage spell landing.
func _wrath() -> void:
	if _chance("Kindled Wrath"):
		gain_kindling(1)


## The caster's own events: a critical Ember Bolt gives Kindling, Kindled
## Wrath's chance on Ember Bolt and Candlemark, Burning Hope's healing from
## damage, Ashes to Ashes on a kill.
func _on_own_proc(flags: int, ex: int, other: Combatant, spell: Dictionary, amount: int) -> void:
	if not _is_lanternbearer():
		return
	if flags & Combatant.PROC_KILL:
		var ashes := _talent("Ashes to Ashes")
		if ashes > 0.0 and other and other.last_damage_school == HOLY:
			for unit in caster._group_near(60.0):
				if unit.combatant.distance_to(other) <= ASHES_RADIUS:
					unit.combatant.heal(roundi(unit.combatant.max_health * ashes / 100.0), false, _combatant)
		return
	if not flags & Combatant.PROC_NEGATIVE_SPELL or ex & Combatant.PROC_EX_RESIST or spell.is_empty():
		return
	if int(spell.get("SpellFamilyName", 0)) != FAMILY:
		return
	var name := str(spell.SpellName)
	if name == "Ember Bolt" and ex & Combatant.PROC_EX_CRIT:
		gain_kindling(1)
	if name in ["Ember Bolt", "Candlemark"]:
		_wrath()
	var hope := _talent("Burning Hope")
	if hope > 0.0 and amount > 0:
		var hurt := _most_hurt()
		if hurt:
			hurt.heal(roundi(amount * hope / 100.0), false, _combatant)


func _most_hurt() -> Combatant:
	var worst: Combatant = null
	for unit in caster._group_near(40.0):
		var c := unit.combatant
		if c.health < c.max_health and (worst == null or float(c.health) / c.max_health < float(worst.health) / worst.max_health):
			worst = c
	return worst


# The lantern set down, and resting by it.

## Hearthstone Lantern: the lantern set down at its feet, healing the party
## round it.
func _set_lantern(spell: Dictionary) -> void:
	var holder := Node3D.new()
	holder.name = "HearthstoneLantern"
	_unit.get_parent().add_child(holder)
	holder.global_position = _unit.global_position
	Fire.make(holder, Vector3(0.0, 0.3, 0.0), 0.15, 8.0, 1.4, Color(1.0, 0.8, 0.45))
	_lanterns.append({ "node": holder, "left": SpellDB.duration(spell, _combatant), "tick": HEARTH_TICK,
		"radius": maxf(SpellDB.effect_radius(spell, 0, _combatant), 10.0) })
	Sfx.play_at("buff", _unit.global_position)


func _tick_lanterns(delta: float) -> void:
	for lantern in _lanterns.duplicate():
		lantern.left -= delta
		lantern.tick -= delta
		var node: Node3D = lantern.node
		if lantern.tick <= 0.0 and is_instance_valid(node):
			lantern.tick += HEARTH_TICK
			for unit in caster._group_near(80.0):
				if unit.global_position.distance_to(node.global_position) <= float(lantern.radius):
					unit.combatant.heal(roundi(unit.combatant.max_health * HEARTH_HEAL / 100.0), false, _combatant)
		if lantern.left <= 0.0:
			if is_instance_valid(node):
				node.queue_free()
			_lanterns.erase(lantern)


func _end_lanterns() -> void:
	for lantern in _lanterns:
		if is_instance_valid(lantern.node):
			lantern.node.queue_free()
	_lanterns.clear()


## Lantern's Rest: a second's eating and drinking for the party near.
func _rest_round() -> void:
	for unit in caster._group_near(20.0):
		var c := unit.combatant
		c.heal(roundi(c.max_health * REST_PER_SECOND / 100.0), false, null)
		if c.has_mana():
			c.mana = minf(c.mana + c.max_mana * REST_PER_SECOND / 100.0, c.max_mana)
		_helper_aura("Resting by the Lantern", c, 1.5)


# Auras.

func _own_aura(target: Combatant, spell: Dictionary) -> Dictionary:
	for aura in target.auras:
		if int(aura.spell.Id) == int(spell.Id) and aura.caster == _combatant:
			return aura
	return {}


func _scale_own_aura(target: Combatant, spell: Dictionary, multiplier: float) -> void:
	var aura := _own_aura(target, spell)
	if aura.is_empty() or is_equal_approx(multiplier, 1.0):
		return
	for i in aura.amounts.size():
		aura.amounts[i] = float(aura.amounts[i]) * multiplier
