class_name FalconerAbilities
extends Node
## The Falconer's abilities, for the SpellCaster (the game's own class; its
## data is data/classes/falconer.json, built from its design by
## tools/class_designs/build_class_data.py falconer). Child of the
## SpellCaster, asked before RangedAbilities:
##   The falcon: a companion Pet (Pet.is_companion) every Falconer has from
##   level 1, made and kept out here; dead, it comes back by itself once its
##   owner is out of combat a while. Talons sends it and Mend Feathers heals
##   it. Its own abilities (FALCON_SPELLS: Harry, Stoop diving, Screech
##   interrupting and drawing the target to it, Hood sending it up out of
##   reach) are on its pet bar, learned by its owner's level (falcon_spells)
##   and paid in its focus; Pet.cast brings them here (falcon_cast).
##   Signal Arrow marks a target for the falcon's next attack to crit;
##   Hushing Arrow interrupts; Stillness halves its threat.
##   Shots go to RangedAbilities (weapon shots, debuff shots, Volley's rain,
##   Hawk's Eye's far sight); Spread Shot and Piercing Arrow hit several
##   here, and any shot starts Shoot.
##   Traps are RangedAbilities' too; their limit, and what talents add when
##   one springs, are here.
##   Talents with rules of their own are read from their auras (`_talent`).

const ERR_NO_FALCON := "Your falcon isn't here"
const ERR_FALCON_DEAD := "Your falcon is dead"
const ERR_EVADING := "That target is going home"
const FAMILY := 13
## The falcon's look (data/creatures/901900_falcon.tres).
const FALCON_ENTRY := 901900
const FALCON_NAMES := ["Kestrel", "Swiftwing", "Talon", "Merlin", "Gale", "Ashfeather", "Shrike", "Brightwing",
	"Sable", "Skye", "Rook", "Ember", "Flint", "Wren", "Harrow", "Vesper"]
const SHOTS := ["Steady Shot", "Barbed Arrow", "Pinning Shot", "Aimed Shot", "Spread Shot", "Piercing Arrow", "Signal Arrow"]
## The falcon's own abilities, on its pet bar: learned by its owner's level,
## never trained, autocast to start with.
const FALCON_SPELLS := ["Harry", "Stoop", "Screech", "Hood"]
## Seconds out of combat before a dead falcon comes back.
static var FALCON_RETURN := 10.0
## How often the falcon is looked after (made, called back out).
static var CHECK_EVERY := 1.0
## Spread Shot and Hail of Arrows: enemies hit besides the target.
static var EXTRA_TARGETS := 2
## Piercing Arrow: its line's length and half width in yards.
static var PIERCE_LENGTH := 30.0
static var PIERCE_HALF_WIDTH := 1.5
## Deadeye: the share of the target's armour Aimed Shot ignores.
static var DEADEYE_ARMOR := 0.25
## Stoop: a share of the falcon's attack power added to its damage.
static var STOOP_ATTACK_POWER := 0.15
## Screech: seconds the target's school is locked.
static var SCREECH_LOCKOUT := 4.0
## Talon Storm: how far round its target it strikes.
static var STORM_RADIUS := 8.0
## Wingbeat: how far back it leaps (also its row's value).
static var WINGBEAT_YARDS := 15.0
## Hooded Fury: the falcon's attack speed while it lasts.
static var FURY_HASTE := 0.4
## Kindred Spirit: the share of the falcon's damage its owner takes instead.
static var KINDRED_SHARE := 0.2
## Hushing Arrow: seconds the target's school is locked.
static var HUSH_LOCKOUT := 3.0
## Signal Arrow: seconds the falcon has to make its next attack a crit.
static var SIGNAL_TIME := 10.0
## Stillness: the share of its threat it keeps on every enemy.
static var STILLNESS_THREAT := 0.5
## Wild Snare's reach when the Snare Trap springs.
static var WILD_SNARE_RADIUS := 6.0

var caster: SpellCaster
var _unit: PlayerUnit
var _combatant: Combatant
var _check_left := 0.0
var _out_of_combat := 0.0
## Hail of Arrows' shots left.
var _hail_left := 0
## Hunter's Bond: the falcon's next hit is this much stronger (%).
var _bond_bonus := 0.0
## Signal Arrow's mark: the target and when it runs out.
var _signal: Combatant = null
var _signal_until := 0.0
## Traps set, oldest first.
var _traps: Array[Trap] = []
## The falcon whose signals are connected.
var _watched: Pet
var _mend_tick := 0.0


func _ready() -> void:
	caster = get_parent()
	_unit = caster.get_parent()
	_combatant = _unit.get_node("Combatant")
	_combatant.proc_event.connect(_on_own_proc)


func _is_falconer() -> bool:
	return ClassicData.rules_class(_unit.profile.char_class) == ClassicData.CharClass.FALCONER


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _level() -> int:
	return _unit.profile.level


## A passive talent's amount from its aura, or 0 without it.
func _talent(talent_name: String, effect := 0) -> float:
	for aura in _combatant.auras:
		if aura.spell.SpellName == talent_name and int(aura.spell.get("Attributes", 0)) & SpellDB.ATTR_PASSIVE:
			return float(aura.amounts[effect])
	return 0.0


func _has_aura(spell_name: String) -> bool:
	return not _combatant.find_aura(func(spell: Dictionary) -> bool: return spell.SpellName == spell_name).is_empty()


## The falcon, out and alive, or null.
func falcon() -> Pet:
	var pet: Pet = _unit.pet
	if pet and is_instance_valid(pet) and pet.is_companion() and pet.combatant.is_alive():
		return pet
	return null


static func _helper(spell_name: String) -> Dictionary:
	return SpellDB.get_spell(SpellswordAbilities._spell_id(spell_name))


func _helper_aura(helper: String, target: Combatant, length: float, amount := INF) -> void:
	var spell := _helper(helper)
	if spell.is_empty() or target == null or not target.is_alive():
		return
	target.add_aura(spell, _combatant)
	var aura := target.find_aura(func(other: Dictionary) -> bool: return int(other.Id) == int(spell.Id))
	if aura.is_empty():
		return
	aura.remaining = length
	aura.duration = length
	if amount != INF:
		aura.amounts[0] = amount
	if SpellDB.has_effect(spell, SpellDB.AURA_MOD_STUN, true):
		target.stun(length)
	target.auras_changed.emit()


# The falcon.

## A new falcon's record: a companion named for its owner.
func _new_falcon() -> Dictionary:
	var record := PetDB.new_record(FALCON_ENTRY, _level())
	record.companion = true
	record.name = FALCON_NAMES[abs(hash(_unit.profile.char_name)) % FALCON_NAMES.size()]
	record.family = 0
	record.spells = []
	record.autocast = []
	return record


## Keeps the falcon: made the first time, out whenever its owner is alive,
## and back from death once its owner has been out of combat a while.
func _keep_falcon() -> void:
	if not _combatant.is_alive():
		return
	var ranged := caster.ranged()
	var record := ranged.pet_record()
	if record.is_empty() or not record.get("companion", false):
		ranged._set_record(_new_falcon())
		record = ranged.pet_record()
	var pet: Pet = _unit.pet
	var out := pet != null and is_instance_valid(pet)
	var dead: bool = record.get("dead", false) or (out and not pet.combatant.is_alive())
	_drop_falcon_spells()
	if dead:
		if _out_of_combat >= FALCON_RETURN:
			if out:
				pet.queue_free()
				_unit.pet = null
			record.dead = false
			record.health = -1
			ranged._summon(record)
		return
	if not out:
		ranged._summon(record)
	_watch(_unit.pet)


## The falcon's own events: Twin Wings, Hunter's Bond, Kindred Spirit.
func _watch(pet: Pet) -> void:
	if pet == null or pet == _watched or not is_instance_valid(pet):
		return
	_watched = pet
	pet.combatant.proc_event.connect(_on_falcon_proc)
	pet.combatant.took_damage.connect(func(amount: int, source: Combatant, _crit: bool) -> void:
		if _talent("Kindred Spirit") > 0.0 and amount > 0 and pet.combatant.is_alive() and _combatant.is_alive():
			var share := roundi(amount * KINDRED_SHARE)
			pet.combatant.health = mini(pet.combatant.health + share, pet.combatant.max_health)
			_combatant.take_damage(share, source))


func _on_falcon_proc(flags: int, ex: int, other: Combatant, _spell: Dictionary, amount: int) -> void:
	if flags & Combatant.PROC_MELEE_HIT == 0 or other == null or not other.is_alive() or amount <= 0:
		return
	if ex & (Combatant.PROC_EX_NORMAL | Combatant.PROC_EX_CRIT) == 0:
		return
	var pet := falcon()
	if pet == null:
		return
	if _bond_bonus > 0.0:
		other.take_damage(roundi(amount * _bond_bonus / 100.0), pet.combatant)
		_bond_bonus = 0.0
	# Signal Arrow: its next attack on the marked target is a critical strike
	# (a melee crit doubles the hit, so the other half lands as one).
	if other == _signal and _now() < _signal_until:
		_signal = null
		if ex & Combatant.PROC_EX_CRIT == 0 and other.is_alive():
			other.take_damage(amount, pet.combatant, true)
	if other.is_alive() and randf() * 100.0 < _talent("Twin Wings"):
		other.take_damage(amount, pet.combatant, ex & Combatant.PROC_EX_CRIT != 0)


## Hunter's Bond: the owner's critical strikes make the falcon's next hit stronger.
func _on_own_proc(_flags: int, ex: int, _other: Combatant, _spell: Dictionary, _amount: int) -> void:
	if ex & Combatant.PROC_EX_CRIT and _talent("Hunter's Bond") > 0.0:
		_bond_bonus = _talent("Hunter's Bond")


func _physics_process(delta: float) -> void:
	if not _is_falconer():
		set_physics_process(false)
		return
	_out_of_combat = 0.0 if _combatant.is_in_combat() else _out_of_combat + delta
	_check_left -= delta
	if _check_left <= 0.0:
		_check_left = CHECK_EVERY
		_keep_falcon()
	# Mend Feathers: its heal a second while channelled.
	if caster.channeling and str(caster.casting.get("SpellName", "")) == "Mend Feathers":
		_mend_tick -= delta
		if _mend_tick <= 0.0:
			_mend_tick += 1.0
			var pet := falcon()
			if pet:
				var spell := caster.casting
				var length := maxf(SpellDB.duration(spell, _combatant), 1.0)
				pet.combatant.heal(roundi(SpellDB.effect_value(spell, 0, _level(), _combatant) / length), false, _combatant)
	else:
		_mend_tick = 0.0
	_traps.assign(_traps.filter(func(trap: Variant) -> bool: return is_instance_valid(trap) and not (trap as Trap).is_queued_for_deletion()))


# Casting.

## Why a Falconer ability can't be used now, or "".
func problem(spell: Dictionary, target: Combatant) -> String:
	if int(spell.get("SpellFamilyName", 0)) != FAMILY:
		return ""
	match str(spell.SpellName):
		"Talons", "Mend Feathers", "Talon Storm", "Hooded Fury":
			var record := caster.ranged().pet_record()
			if record.is_empty():
				return ERR_NO_FALCON
			if falcon() == null:
				return ERR_FALCON_DEAD
			# A creature going home leaves the falcon nothing to strike, and
			# it drops such a target at once (Pet._think).
			if str(spell.SpellName) == "Talons" and target and target.body is Enemy and (target.body as Enemy).state == Enemy.State.RETURN:
				return ERR_EVADING
	return ""


## Carries out a Falconer ability once paid for. False for spells it leaves
## to the building blocks.
func cast(spell: Dictionary, target: Combatant) -> bool:
	if int(spell.get("SpellFamilyName", 0)) != FAMILY:
		return false
	var me := _combatant
	var level := _level()
	var name: String = spell.SpellName
	var pet := falcon()
	if name in SHOTS:
		_shoot(spell, target)
		if name == "Signal Arrow":
			_signal = target
			_signal_until = _now() + SIGNAL_TIME
		return true
	match name:
		"Talons":
			if pet.is_hooded():
				pet.set_hooded(false)
			pet.order_attack(target)
			Sfx.play_at("buff", _unit.global_position)
		"Hushing Arrow":
			target.interrupt_cast(HUSH_LOCKOUT)
			_provoke(target)
			Sfx.play_at("bolt_hit", target.body.global_position)
		"Stillness":
			caster._buff(spell, me)
			for node in get_tree().get_nodes_in_group("enemies"):
				var enemy := node as Enemy
				if enemy.threat.has(me):
					enemy.threat[me] = float(enemy.threat[me]) * STILLNESS_THREAT
			Sfx.play_at("buff", _unit.global_position)
		"Mend Feathers":
			if _talent("Bond of the Glove") > 0.0:
				for aura in pet.combatant.auras.duplicate():
					if SpellDB.has_effect(aura.spell, SpellDB.AURA_MOD_DECREASE_SPEED, true):
						pet.combatant.remove_aura(int(aura.spell.Id))
			caster._start_channel(spell, pet.combatant)
			_mend_tick = 1.0
		"Quarry":
			caster._replace_own(spell, target, func(other: Dictionary) -> bool: return other.SpellName == spell.SpellName)
		"Fleet Foot", "Lay of the Land":
			caster._buff(spell, me)
		"Startle":
			for enemy in caster._melee._enemies_near(_unit.global_position, SpellDB.effect_radius(spell, 0, me), 99):
				if enemy.creature_type_mask() & 1:
					enemy.add_aura(spell, me)
			Sfx.play_at("buff", _unit.global_position)
		"Hooded Fury":
			_call_down(pet)
			caster._buff(spell, me)
			pet.combatant.swing_interval = Pet.COMPANION_SWING / (1.0 + FURY_HASTE)
			get_tree().create_timer(SpellDB.duration(spell, me), false).timeout.connect(func() -> void:
				if is_instance_valid(pet):
					pet.apply_stats())
		"Talon Storm":
			_call_down(pet)
			var hits := int(SpellDB.effect_value(spell, 0, level, me))
			for enemy in caster._melee._enemies_near(target.body.global_position, STORM_RADIUS, 99):
				for i in hits:
					if enemy.is_alive():
						enemy.take_damage(roundi(randf_range(pet.combatant.min_damage, pet.combatant.max_damage) + pet.combatant.attack_power / 14.0 * Pet.COMPANION_SWING), pet.combatant)
				_provoke(enemy, pet)
			pet.order_attack(target)
			Sfx.play_at("swing", target.body.global_position)
		"Wingbeat":
			var back := Basis(Vector3.UP, _unit.facing) * Vector3(0.0, 0.0, WINGBEAT_YARDS)
			_unit.global_position += back + Vector3.UP * 0.5
			_unit.velocity = Vector3.ZERO
			if pet and _unit.enemy_target():
				_screech(_unit.enemy_target(), pet)
			Sfx.play_at("buff", _unit.global_position)
		"Hail of Arrows":
			caster._buff(spell, me)
			_hail_left = int(SpellDB.effect_value(spell, 0, level, me))
		_:
			return false
	return true


## The falcon's own abilities (Pet.cast, paid in its focus): Stoop, Screech
## and Hood here, with its owner's talents; false for those PetAbilities
## carries out from their effects (Harry).
func falcon_cast(pet: Pet, spell: Dictionary, target: Combatant) -> bool:
	var me := _combatant
	match str(spell.SpellName):
		"Stoop":
			# It flies down at the target, striking when it gets there.
			_call_down(pet)
			var damage := (SpellDB.effect_value(spell, 0, _level(), me) + pet.combatant.attack_power * STOOP_ATTACK_POWER) * (1.0 + _talent("Sharp Talons") / 100.0)
			pet.dive_at(target, func() -> void:
				if not is_instance_valid(pet) or not is_instance_valid(target) or not target.is_alive():
					return
				target.take_damage(roundi(damage), pet.combatant)
				_provoke(target, pet)
				pet.order_attack(target)
				var dive := _talent("Screaming Dive")
				if dive > 0.0:
					_helper_aura("Screaming Dive", target, dive)
				Sfx.play_at("swing", target.body.global_position))
		"Screech":
			_call_down(pet)
			_screech(target, pet)
		"Hood":
			pet.set_hooded(not pet.is_hooded())
			Sfx.play_at("buff", pet.global_position)
		_:
			return false
	return true


## The falcon's abilities known at a level: the highest rank of each of
## FALCON_SPELLS learned by then (SpellLevel), in that order.
static func falcon_spells(level: int) -> Array[int]:
	var known: Array[int] = []
	for spell_name: String in FALCON_SPELLS:
		var best := 0
		for id in _ranks_of(spell_name):
			if int(SpellDB.get_spell(id).get("SpellLevel", 1)) <= level:
				best = id
		if best:
			known.append(best)
	return known


## Every rank of a falcon ability, lowest first.
static var _ranks := {}
static func _ranks_of(spell_name: String) -> Array:
	if not _ranks.has(spell_name):
		var ids: Array = []
		for extra: Dictionary in ClassicData.class_files():
			for key: String in extra.get("spells", {}):
				if str(extra.spells[key].SpellName) == spell_name and int(extra.spells[key].get("PowerType", 0)) == SpellDB.POWER_FOCUS:
					ids.append(int(key))
		ids.sort()
		_ranks[spell_name] = ids
	return _ranks[spell_name]


## Whether a spell is one of the falcon's own (not its owner's to cast).
static func is_falcon_spell(id: int) -> bool:
	var spell := SpellDB.get_spell(id)
	return int(spell.get("SpellFamilyName", 0)) == FAMILY and int(spell.get("PowerType", 0)) == SpellDB.POWER_FOCUS


## The falcon's abilities were once its owner's: taken out of what an older
## character knows and off its bars.
func _drop_falcon_spells() -> void:
	var profile := _unit.profile
	var gone := profile.known_spells.filter(func(id: int) -> bool: return is_falcon_spell(id))
	if gone.is_empty():
		return
	profile.known_spells.assign(profile.known_spells.filter(func(id: int) -> bool: return not is_falcon_spell(id)))
	if profile == GameState:
		for i in GameState.action_bar.size():
			if int(GameState.action_bar[i]) in gone:
				GameState.action_bar[i] = 0
		GameState.spells_changed.emit()


## The falcon comes down from Hood to do what it's told.
func _call_down(pet: Pet) -> void:
	if pet.is_hooded():
		pet.set_hooded(false)


## Screech: the target's spell broken and its school locked, and it turns on
## the falcon a while; Watchful Wings weakens it.
func _screech(target: Combatant, pet: Pet) -> void:
	target.interrupt_cast(SCREECH_LOCKOUT)
	if target.body is Enemy:
		(target.body as Enemy).taunt(pet.combatant)
	pet.order_attack(target)
	var weaken := _talent("Watchful Wings")
	if weaken > 0.0:
		_helper_aura("Watchful Wings", target, 10.0, -weaken)
	Sfx.play_at("buff", target.body.global_position)


func _provoke(target: Combatant, pet: Pet = null) -> void:
	if target.body is Enemy:
		(target.body as Enemy).provoke(pet.combatant if pet else _combatant)


## A shot: its own way for those that hit several, else RangedAbilities';
## Hail of Arrows' extra targets, Marksman's Calm's refund and Deadeye's
## armour, then Shoot carries on.
func _shoot(spell: Dictionary, target: Combatant) -> void:
	var me := _combatant
	var ranged := caster.ranged()
	var name: String = spell.SpellName
	var extra := SpellDB.effect_value(spell, 0, _level(), me)
	var ignored := 0
	if name == "Aimed Shot" and _talent("Deadeye") > 0.0:
		ignored = roundi(target.armor * DEADEYE_ARMOR)
		target.armor -= ignored
	match name:
		"Spread Shot":
			ranged._weapon_shot(spell, target, extra)
			for enemy in caster._melee._enemies_near(target.body.global_position, maxf(SpellDB.effect_radius(spell, 0, me), 8.0), EXTRA_TARGETS, target):
				ranged._weapon_shot(spell, enemy, extra)
		"Piercing Arrow":
			for enemy in _in_line(target):
				ranged._weapon_shot(spell, enemy, extra)
		_:
			ranged.cast(spell, target)
	if ignored:
		target.armor += ignored
	if _hail_left > 0 and name != "Spread Shot":
		_hail_left -= 1
		for enemy in caster._melee._enemies_near(target.body.global_position, 8.0, EXTRA_TARGETS, target):
			ranged.cast(spell, enemy)
		if _hail_left <= 0:
			for aura in me.auras.duplicate():
				if aura.spell.SpellName == "Hail of Arrows":
					me.remove_aura(int(aura.spell.Id))
	# Marksman's Calm: the shot's mana back.
	if randf() * 100.0 < _talent("Marksman's Calm"):
		me.mana = minf(me.mana + caster.mana_cost(spell), me.max_mana)
	if me.shoot_target != target and me.shot_problem(target).is_empty():
		me.start_shooting(target)


## Enemies in a line from the Falconer through the target, nearest first.
func _in_line(target: Combatant) -> Array[Combatant]:
	var from := _unit.global_position
	var way := target.body.global_position - from
	way.y = 0.0
	var found: Array[Combatant] = [target]
	if way.length() < 0.1:
		return found
	way = way.normalized()
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if not enemy.combatant.is_alive() or enemy.combatant == target or enemy.state == Enemy.State.RETURN:
			continue
		var to := enemy.global_position - from
		to.y = 0.0
		var along := to.dot(way)
		if along > 0.0 and along <= PIERCE_LENGTH and (to - way * along).length() <= PIERCE_HALF_WIDTH and Combatant.open_between(enemy, from, enemy.global_position):
			found.append(enemy.combatant)
	return found


# Traps.

## A trap just set (RangedAbilities.trap_set): the oldest goes past the
## limit (one, more with Trapper); Lay of the Land arms it at once for two.
func on_trap_set(trap: Trap) -> void:
	_traps.append(trap)
	var most := 1 + int(_talent("Trapper"))
	while _traps.size() > most:
		var old: Variant = _traps.pop_front()
		if is_instance_valid(old):
			(old as Trap).queue_free()
	if _has_aura("Lay of the Land"):
		trap.arm_now()
		trap.uses = 2
	trap.sprung.connect(_on_trap_sprung.bind(trap))


## What talents add when a trap springs on an enemy.
func _on_trap_sprung(enemy: Combatant, trap: Trap) -> void:
	var name := str(trap.spell.get("SpellName", ""))
	var dead_fall := _talent("Dead Fall")
	if dead_fall > 0.0:
		_helper_aura("Dead Fall", enemy, 15.0, dead_fall)
	var bleed := _talent("Barbed Wire")
	if bleed > 0.0:
		var damage := SpellDB.effect_value(trap.spell, 0, _level(), _combatant)
		_helper_aura("Barbed Wire", enemy, 6.0, maxf(damage * bleed / 100.0 / 3.0, 1.0))
	if name == "Snared":
		var cold := _talent("Cold Trail")
		if cold > 0.0:
			var root_left := SpellDB.duration(trap.spell, _combatant)
			get_tree().create_timer(root_left, false).timeout.connect(func() -> void:
				if is_instance_valid(enemy) and enemy.is_alive():
					_helper_aura("Cold Trail", enemy, 6.0, -cold))
		if _talent("Wild Snare") > 0.0:
			for other in caster._melee._enemies_near(trap.global_position, WILD_SNARE_RADIUS, 99, enemy):
				other.add_aura(trap.spell, _combatant)
