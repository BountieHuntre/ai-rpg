class_name GravecallerAbilities
extends Node
## The Gravecaller's abilities, for the SpellCaster (the game's own class; its
## data is data/classes/gravecaller.json, built from its design by
## tools/class_designs/build_class_data.py gravecaller). Child of the
## SpellCaster, asked first:
##   The thrall: a companion Pet that walks (Pet.is_thrall), raised by Raise
##   Thrall (a Bonewarden with a shield once that talent is known, unless a
##   bot is told Skeleton) and kept until it dies or is dismissed; a dead
##   one stays dead until raised again. Mend Bones heals it; its own
##   abilities (THRALL_SPELLS: Bone Strike, Rattle, a Bonewarden's Shield
##   Wall) are on its pet bar, learned by its owner's level (thrall_spells)
##   and paid in its focus; Pet.cast brings them here (thrall_cast).
##   Grave Dust (Combatant.grave_dust, 0 to 5): every enemy dying within
##   DUST_RADIUS gives 1, or 2 if one of its curses was on it
##   (creature_died); it fades DUST_FADE seconds after combat. Deathknell
##   and Corpse Burst spend it all, stronger for each.
##   Corpse Burst bursts the targeted corpse, else the nearest one with
##   enemies round it; Plague Cloud (placed with the mouse) and Unhallowed
##   Ground tick here (_areas); Soul Tap turns health into mana; Hush of the
##   Grave interrupts. Bolts, curses, drains, snares, fear and roots are the
##   SpellCaster's, from their effects.
##   Talents with rules of their own are read from their auras (`_talent`).

const ERR_NO_THRALL := "You have no thrall"
const ERR_HAVE_THRALL := "You already have a thrall"
const ERR_NO_CORPSE := "There's no corpse near"
const ERR_TOO_HURT := "You're too hurt for that"
const FAMILY := 14
## The thrall's looks (data/creatures/902900_skeletal_thrall.tres, 902901_bonewarden.tres).
const THRALL_ENTRY := 902900
const BONEWARDEN_ENTRY := 902901
const THRALL_NAMES := ["Rattlejaw", "Grimbone", "Hollowrib", "Mosskull", "Ashmarrow", "Clatter", "Dregs", "Knucklebone",
	"Sallow", "Gravel", "Tallowshank", "Wick", "Cinderjaw", "Morrow", "Brittle", "Hask"]
## The thrall's own abilities, on its pet bar: learned by its owner's level,
## never trained, autocast to start with (Shield Wall only a Bonewarden's).
const THRALL_SPELLS := ["Bone Strike", "Rattle", "Shield Wall"]
const CURSES := ["Rot", "Grave Chill", "Wither", "Plague Cloud", "Unhallowed Ground"]
const SHADOW := SpellDB.School.SHADOW
## Grave Dust: the most it holds, how near a death must be, and seconds
## after combat before it fades.
static var MAX_GRAVE_DUST := 5
static var DUST_RADIUS := 20.0
static var DUST_FADE := 30.0
## Corpse Burst and Deathknell: their damage more per Grave Dust spent.
static var BURST_PER_DUST := 0.25
static var KNELL_PER_DUST := 0.3
## Final Word: Deathknell's damage more on targets below this share of health.
static var FINAL_WORD_BELOW := 0.2
static var FINAL_WORD_BONUS := 0.4
## Spell power's share in Corpse Burst, area ticks and Death Coil.
static var BURST_COEFFICIENT := 0.43
static var AREA_TICK_COEFFICIENT := 0.05
static var DEATH_COIL_COEFFICIENT := 0.43
## Death Coil's damage a level, and its fear's length.
static var DEATH_COIL_PER_LEVEL := 4.0
static var DEATH_COIL_FEAR := 3.0
## How far a corpse is looked for (Corpse Burst without one targeted).
static var CORPSE_REACH := 30.0
## A Bonewarden sets its shield below this share of its health.
static var SHIELD_WALL_BELOW := 0.5
## Bone Strike: a share of the thrall's attack power added to its damage.
static var BONE_STRIKE_ATTACK_POWER := 0.15
## A Bonewarden's hits draw this many times their damage in threat.
static var BONEWARDEN_THREAT := 2.0
## Seconds a dead thrall lies before it falls apart.
static var THRALL_FALLS_AFTER := 5.0
## Ossuary's second thrall: how long it stands.
static var OSSUARY_TIME := 60.0
## Soul Rot: seconds between the Grave Dust its Rot ticks give.
static var SOUL_ROT_EVERY := 6.0
## How often the thrall is looked after.
static var CHECK_EVERY := 1.0
## Pestilence and Blight: how far round the target they reach.
static var SPREAD_RADIUS := 10.0
## Unbreakable: the share of damage the thrall takes less from creatures' spells.
static var UNBREAKABLE_AREA := 0.15

## Every Gravecaller's abilities, for creature_died.
static var _all: Array[GravecallerAbilities] = []

var caster: SpellCaster
var _unit: PlayerUnit
var _combatant: Combatant
var _check_left := 0.0
var _out_of_combat := 0.0
var _dead_for := 0.0
## The thrall whose signals are connected.
var _watched: Pet
var _mend_tick := 0.0
## Plague Cloud and Unhallowed Ground: { spell, at, left, tick, seconds, follows, vfx }.
var _areas: Array[Dictionary] = []
## Ossuary's thralls standing.
var _extras: Array[Pet] = []
var _soul_rot_at := 0.0


func _ready() -> void:
	caster = get_parent()
	_unit = caster.get_parent()
	_combatant = _unit.get_node("Combatant")
	_combatant.proc_event.connect(_on_own_proc)
	_combatant.periodic_hook = _on_own_tick
	_combatant.damage_filter = _grave_bond
	_combatant.died.connect(func() -> void:
		_combatant.grave_dust = 0
		_end_areas())
	_all.append(self)


func _exit_tree() -> void:
	_all.erase(self)
	_end_areas()


func _is_gravecaller() -> bool:
	return ClassicData.rules_class(_unit.profile.char_class) == ClassicData.CharClass.GRAVECALLER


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


## Whether it knows a talent ("dummy" talents with no value of their own).
func _knows(talent_name: String) -> bool:
	for aura in _combatant.auras:
		if aura.spell.SpellName == talent_name and aura.get("talent", false):
			return true
	return false


## The thrall, out and alive, or null.
func thrall() -> Pet:
	var pet: Pet = _unit.pet
	if pet and is_instance_valid(pet) and pet.is_thrall() and pet.combatant.is_alive():
		return pet
	return null


func _helper_aura(helper: String, target: Combatant, length: float, amount := INF) -> void:
	var spell := FalconerAbilities._helper(helper)
	if spell.is_empty() or target == null or not target.is_alive():
		return
	target.add_aura(spell, _combatant)
	var aura := target.find_aura(func(other: Dictionary) -> bool: return int(other.Id) == int(spell.Id))
	if aura.is_empty():
		return
	aura.remaining = length
	aura.duration = length
	if amount != INF:
		aura.amounts[0] = amount * int(aura.get("stacks", 1))
	if SpellDB.has_effect(spell, SpellDB.AURA_MOD_STUN, true):
		target.stun(length)
	if SpellDB.has_effect(spell, SpellDB.AURA_MOD_SILENCE, true):
		target.interrupt_cast(length)
	target.auras_changed.emit()


# Grave Dust.

## Grave Dust gained (or spent, negative), kept within 0 and the most.
func add_grave_dust(amount: int) -> void:
	_combatant.grave_dust = clampi(_combatant.grave_dust + amount, 0, MAX_GRAVE_DUST)


func _spend_grave_dust() -> int:
	var had := _combatant.grave_dust
	_combatant.grave_dust = 0
	return had


## A creature died (Enemy._on_died): every Gravecaller near gains Grave Dust,
## more if its curse was on it; Carrion Feast's mana from its Rot.
static func creature_died(enemy: Enemy) -> void:
	for one in _all:
		if is_instance_valid(one) and one.is_inside_tree():
			one._creature_died(enemy)


func _creature_died(enemy: Enemy) -> void:
	if not _combatant.is_alive() or not _is_gravecaller():
		return
	if enemy.global_position.distance_to(_unit.global_position) > DUST_RADIUS:
		return
	var cursed := false
	var rotting := false
	for aura in enemy.combatant.auras_at_death:
		if aura.caster == _combatant and str(aura.spell.SpellName) in CURSES:
			cursed = true
			rotting = rotting or str(aura.spell.SpellName) == "Rot"
	add_grave_dust(2 if cursed else 1)
	var feast := _talent("Carrion Feast")
	if rotting and feast > 0.0:
		var before := _combatant.mana
		_combatant.mana = minf(_combatant.mana + _combatant.max_mana * feast / 100.0, _combatant.max_mana)
		_combatant.energized.emit(roundi(_combatant.mana - before), 0, "Carrion Feast")


# The thrall.

## Whether a raised thrall will be a Bonewarden: with the talent, unless a
## bot's Thrall choice (the party bar) says Skeleton.
func wants_bonewarden() -> bool:
	if not _knows("Bonewarden"):
		return false
	var choices: Variant = _unit.get("buff_choices")
	return not (choices is Dictionary and str((choices as Dictionary).get("Thrall", "")) == "Skeleton")


## A new thrall's record: a walking companion named for its owner.
func _new_thrall(warden: bool) -> Dictionary:
	var record := PetDB.new_record(BONEWARDEN_ENTRY if warden else THRALL_ENTRY, _level())
	record.companion = true
	record.flies = false
	record.name = THRALL_NAMES[abs(hash(_unit.profile.char_name)) % THRALL_NAMES.size()]
	record.family = 0
	record.spells = []
	record.autocast = []
	return record


## Raise Thrall: a new thrall beside its owner, any old one gone.
func _raise(warden: bool) -> void:
	var ranged := caster.ranged()
	var old: Pet = _unit.pet
	if old and is_instance_valid(old):
		old.queue_free()
	_unit.pet = null
	var record := _new_thrall(warden)
	# A thrall raised again keeps what it was told (its stance, its autocast).
	var before := ranged.pet_record()
	if before.get("companion", false):
		record.mode = before.get("mode", "defensive")
		if before.has("offered"):
			record.offered = before.offered
			record.autocast = before.get("autocast", [])
	ranged._set_record(record)
	ranged._summon(record)
	_watch(_unit.pet)
	_dead_for = 0.0


## Dismiss Thrall: it falls apart, its record kept dead.
func _dismiss() -> void:
	var pet: Pet = _unit.pet
	if pet == null or not is_instance_valid(pet):
		return
	var record: Dictionary = pet.saved_record()
	record.dead = true
	record.out = false
	caster.ranged()._set_record(record)
	_unit.pet = null
	Vfx.school_burst(World.current, pet.global_position + Vector3.UP, SHADOW, 14, 0.4)
	pet.queue_free()
	caster.ranged().pet_changed.emit()


## Looks after the thrall: a dead one falls apart after a moment, and new
## ones' signals are watched.
func _keep_thrall(delta: float) -> void:
	var pet: Pet = _unit.pet
	if pet == null or not is_instance_valid(pet) or not pet.is_thrall():
		return
	if pet.combatant.is_alive():
		_dead_for = 0.0
		_watch(pet)
		return
	_dead_for += delta
	if _dead_for >= THRALL_FALLS_AFTER:
		_dismiss()


## The thrall's own events: Dead Weight, Cold Hands, Marrow Feast, a
## Bonewarden's threat; Unbreakable.
func _watch(pet: Pet) -> void:
	if pet == null or pet == _watched or not is_instance_valid(pet):
		return
	_watched = pet
	_watch_any(pet)


func _watch_any(pet: Pet) -> void:
	pet.combatant.proc_event.connect(_on_thrall_proc.bind(pet))
	pet.combatant.auras_changed.connect(func() -> void:
		if _knows("Unbreakable") and is_instance_valid(pet):
			for aura in pet.combatant.auras.duplicate():
				var from: Combatant = aura.caster if is_instance_valid(aura.caster) else null
				if from and from.body is Enemy and _is_control(aura.spell):
					pet.combatant.remove_aura(int(aura.spell.Id)))
	pet.combatant.damage_filter = func(amount: int, school: int, source: Combatant) -> int:
		if _knows("Unbreakable") and school != 0 and source and source.body is Enemy:
			return roundi(amount * (1.0 - UNBREAKABLE_AREA))
		return amount


static func _is_control(spell: Dictionary) -> bool:
	for kind in [SpellDB.AURA_MOD_STUN, SpellDB.AURA_MOD_FEAR, Combatant.AURA_MOD_ROOT, SpellDB.AURA_MOD_DECREASE_SPEED]:
		if SpellDB.has_effect(spell, kind, true):
			return true
	return false


func _on_thrall_proc(flags: int, ex: int, other: Combatant, _spell: Dictionary, amount: int, pet: Pet) -> void:
	if not is_instance_valid(pet):
		return
	if flags & Combatant.PROC_KILL:
		var feast := _talent("Marrow Feast")
		if feast > 0.0:
			pet.combatant.heal(roundi(pet.combatant.max_health * feast / 100.0), false, pet.combatant)
		return
	if flags & Combatant.PROC_MELEE_HIT == 0 or other == null or not other.is_alive() or amount <= 0:
		return
	if ex & (Combatant.PROC_EX_NORMAL | Combatant.PROC_EX_CRIT) == 0:
		return
	if other.body is Enemy:
		var threat := (BONEWARDEN_THREAT - 1.0 if pet.is_bonewarden() else 0.0) + _talent("Rattling Bones") / 100.0
		if threat > 0.0:
			(other.body as Enemy).add_threat(pet.combatant, amount * threat)
	if randf() * 100.0 < _talent("Dead Weight"):
		_helper_aura("Dead Weight", other, 2.0)
	var cold := _talent("Cold Hands")
	if cold > 0.0:
		_helper_aura("Cold Hands", other, 4.0, -cold)


## Grave Bond: a share of the damage its owner takes goes to the thrall.
func _grave_bond(amount: int, _school: int, _source: Combatant) -> int:
	var share := _talent("Grave Bond")
	var pet := thrall()
	if share <= 0.0 or pet == null or amount <= 0:
		return amount
	var moved := roundi(amount * share / 100.0)
	pet.combatant.take_damage(moved, null)
	return amount - moved


func _physics_process(delta: float) -> void:
	if not _is_gravecaller():
		set_physics_process(false)
		return
	if _combatant.is_in_combat():
		_out_of_combat = 0.0
	else:
		_out_of_combat += delta
		if _out_of_combat >= DUST_FADE:
			_combatant.grave_dust = 0
	_check_left -= delta
	if _check_left <= 0.0:
		_check_left = CHECK_EVERY
		_keep_thrall(CHECK_EVERY)
		_extras.assign(_extras.filter(func(pet: Variant) -> bool: return is_instance_valid(pet)))
	# Mend Bones: its heal a second while channelled.
	if caster.channeling and str(caster.casting.get("SpellName", "")) == "Mend Bones":
		_mend_tick -= delta
		if _mend_tick <= 0.0:
			_mend_tick += 1.0
			var pet := thrall()
			if pet:
				var spell := caster.casting
				var length := maxf(SpellDB.duration(spell, _combatant), 1.0)
				pet.combatant.heal(roundi((SpellDB.effect_value(spell, 0, _level(), _combatant) + caster._spell_power() * 0.5) / length), false, _combatant)
	else:
		_mend_tick = 0.0
	_tick_areas(delta)


# Casting.

## Why a Gravecaller ability can't be used now, or "".
func problem(spell: Dictionary, target: Combatant) -> String:
	if int(spell.get("SpellFamilyName", 0)) != FAMILY:
		return ""
	match str(spell.SpellName):
		"Raise Thrall":
			if thrall():
				return ERR_HAVE_THRALL
		"Dismiss Thrall":
			var pet: Pet = _unit.pet
			if pet == null or not is_instance_valid(pet) or not pet.is_thrall():
				return ERR_NO_THRALL
		"Mend Bones":
			if thrall() == null:
				return ERR_NO_THRALL
		"Corpse Burst":
			if _corpse_for(target) == null:
				return ERR_NO_CORPSE
		"Soul Tap":
			if _combatant.health <= roundi(SpellDB.effect_value(spell, 0, _level(), _combatant)):
				return ERR_TOO_HURT
	return ""


## Carries out a Gravecaller ability once paid for. False for spells it
## leaves to the SpellCaster (bolts, curses, drains, snares, fear, roots).
func cast(spell: Dictionary, target: Combatant) -> bool:
	if int(spell.get("SpellFamilyName", 0)) != FAMILY:
		return false
	var me := _combatant
	var level := _level()
	var name: String = spell.SpellName
	match name:
		"Raise Thrall":
			_raise(wants_bonewarden())
			Sfx.play_at("buff", _unit.global_position)
		"Dismiss Thrall":
			_dismiss()
			add_grave_dust(1)
		"Mend Bones":
			caster._start_channel(spell, thrall().combatant)
			_mend_tick = 1.0
		"Soul Tap":
			var amount := roundi(SpellDB.effect_value(spell, 0, level, me))
			me.health = maxi(me.health - amount, 1)
			var before := me.mana
			me.mana = minf(me.mana + amount * (1.0 + _talent("Soul Tax") / 100.0), me.max_mana)
			me.energized.emit(roundi(me.mana - before), 0, name)
			Vfx.release(_unit, SHADOW)
			Sfx.play_at("buff", _unit.global_position)
		"Hush of the Grave":
			target.interrupt_cast(SpellDB.duration(spell, me))
			var silence := _talent("Tomb Silence")
			if silence > 0.0:
				_helper_aura("Tomb Silence", target, silence)
			_provoke(target)
			Sfx.play_at("bolt_hit", target.body.global_position)
		"Deathknell":
			var dust := _spend_grave_dust()
			var multiplier := 1.0 + KNELL_PER_DUST * dust
			if _knows("Final Word") and target.health < target.max_health * FINAL_WORD_BELOW:
				multiplier *= 1.0 + FINAL_WORD_BONUS
			caster._spell_damage(spell, target, multiplier)
		"Corpse Burst":
			_corpse_burst(spell, target)
		"Plague Cloud":
			var at := caster.landing_point()
			if at == Vector3.INF:
				at = target.body.global_position if target else _unit.global_position
			_add_area(spell, at, false)
		"Unhallowed Ground":
			_add_area(spell, _unit.global_position, true)
		"Ossuary":
			_ossuary(spell)
		"Pestilence":
			_pestilence(target)
		"Blight":
			_blight(target)
		"Death Coil":
			_death_coil(spell, target)
		"Soul Harvest":
			var dead := 0
			for node in get_tree().get_nodes_in_group("enemies"):
				var enemy := node as Enemy
				if not enemy.combatant.is_alive() and enemy.global_position.distance_to(_unit.global_position) <= SpellDB.effect_radius(spell, 0, me):
					dead += 1
			add_grave_dust(maxi(dead, 1) * 2)
			Vfx.release(_unit, SHADOW)
			Sfx.play_at("buff", _unit.global_position)
		_:
			return false
	return true


## The thrall's own abilities (Pet.cast, paid in its focus): Bone Strike and
## Shield Wall here; false for those PetAbilities carries out from their
## effects (Rattle's taunt).
func thrall_cast(pet: Pet, spell: Dictionary, target: Combatant) -> bool:
	var me := _combatant
	match str(spell.SpellName):
		"Bone Strike":
			var c := pet.combatant
			var damage := randf_range(c.min_damage, c.max_damage) + c.attack_power / 14.0 * c.swing_interval
			damage += SpellDB.effect_value(spell, 0, _level(), me) + c.attack_power * BONE_STRIKE_ATTACK_POWER
			c.strike(target, damage, true, spell)
			c.swung.emit(target)
		"Rattle":
			if target.body is Enemy:
				(target.body as Enemy).taunt(pet.combatant)
			pet.order_attack(target)
			Sfx.play_at("buff", pet.global_position)
		"Shield Wall":
			pet.combatant.add_aura(spell, pet.combatant)
			Sfx.play_at("buff", pet.global_position)
		_:
			return false
	return true


## The thrall's abilities known at a level: the highest rank of each of
## THRALL_SPELLS learned by then, Shield Wall only a Bonewarden's.
static func thrall_spells(level: int, bonewarden: bool) -> Array[int]:
	var known: Array[int] = []
	for spell_name: String in THRALL_SPELLS:
		if spell_name == "Shield Wall" and not bonewarden:
			continue
		var best := 0
		for id in FalconerAbilities._ranks_of(spell_name):
			if int(SpellDB.get_spell(id).get("SpellFamilyName", 0)) == FAMILY and int(SpellDB.get_spell(id).get("SpellLevel", 1)) <= level:
				best = id
		if best:
			known.append(best)
	return known


## Whether a spell is one of the thrall's own (not its owner's to cast).
static func is_thrall_spell(id: int) -> bool:
	var spell := SpellDB.get_spell(id)
	return int(spell.get("SpellFamilyName", 0)) == FAMILY and int(spell.get("PowerType", 0)) == SpellDB.POWER_FOCUS


func _provoke(target: Combatant) -> void:
	if target.body is Enemy:
		(target.body as Enemy).provoke(_combatant)


# Damage.

## A shadow hit of this caster's: a crit roll, Shadow Weaving, proc events.
func _shadow_hit(spell: Dictionary, target: Combatant, amount: float) -> void:
	if target == null or not target.is_alive():
		return
	var me := _combatant
	me.enter_combat()
	amount = SpellMods.apply(me, spell, SpellMods.DAMAGE, amount)
	var crit := CombatRules.roll_heal(me, caster._talent_crit(spell)) == CombatRules.Outcome.CRIT
	var dealt := roundi(amount * (CombatRules.SPELL_CRIT_MULTIPLIER if crit else 1.0))
	target.take_damage(dealt, me, crit, SpellDB.School.SHADOW)
	var ex := Combatant.PROC_EX_CRIT if crit else Combatant.PROC_EX_NORMAL
	me.proc_event.emit(Combatant.PROC_NEGATIVE_SPELL, ex, target, spell, dealt)
	target.proc_event.emit(Combatant.PROC_TAKEN_NEGATIVE_SPELL, ex, me, spell, dealt)
	_provoke(target)


## Shadow Weaving after its shadow spells' hits; Weakened Flesh after Wither.
func _on_own_proc(flags: int, _ex: int, other: Combatant, spell: Dictionary, amount: int) -> void:
	if flags & Combatant.PROC_NEGATIVE_SPELL == 0 or other == null or not other.is_alive():
		return
	if int(spell.get("SpellFamilyName", 0)) != FAMILY:
		return
	var weaving := _talent("Shadow Weaving")
	if weaving > 0.0 and amount > 0 and int(spell.get("School", 0)) == SpellDB.School.SHADOW:
		_helper_aura("Shadow Weaving", other, 12.0, weaving)
	var flesh := _talent("Weakened Flesh")
	if flesh > 0.0 and str(spell.SpellName) == "Wither":
		_helper_aura("Weakened Flesh", other, SpellDB.duration(spell, _combatant), -flesh)


## Each tick of its damage over time: Putrefaction's crits, Hungry Grave's
## healing, Soul Rot's Grave Dust, Deep Drink's more from Siphon.
func _on_own_tick(_target: Combatant, aura: Dictionary, amount: float) -> float:
	if int(aura.spell.get("SpellFamilyName", 0)) != FAMILY:
		return amount
	if randf() * 100.0 < _talent("Putrefaction"):
		amount *= CombatRules.SPELL_CRIT_MULTIPLIER
	var hungry := _talent("Hungry Grave")
	if hungry > 0.0 and _combatant.is_alive():
		_combatant.heal(roundi(amount * hungry / 100.0), false, _combatant)
	var drink := _talent("Deep Drink")
	if drink > 0.0 and str(aura.spell.SpellName) == "Siphon" and _combatant.is_alive():
		_combatant.heal(roundi(amount * drink / 100.0), false, _combatant)
	if str(aura.spell.SpellName) == "Rot" and _knows("Soul Rot") and _now() - _soul_rot_at >= SOUL_ROT_EVERY:
		_soul_rot_at = _now()
		add_grave_dust(1)
	return amount


## The corpse Corpse Burst bursts: the targeted one, else the nearest dead
## creature within reach with a living enemy near it, else the nearest.
func _corpse_for(target: Combatant) -> Enemy:
	if target and not target.is_alive() and target.body is Enemy and not target.body.has_meta("burst") \
			and target.body.global_position.distance_to(_unit.global_position) <= CORPSE_REACH:
		return target.body as Enemy
	var best: Enemy = null
	var best_score := INF
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy.combatant.is_alive() or enemy.has_meta("burst"):
			continue
		var far := enemy.global_position.distance_to(_unit.global_position)
		if far > CORPSE_REACH:
			continue
		var score := far - 100.0 * caster._melee._enemies_near(enemy.global_position, 8.0, 99).size()
		if score < best_score:
			best_score = score
			best = enemy
	return best


func _corpse_burst(spell: Dictionary, target: Combatant) -> void:
	var corpse := _corpse_for(target)
	if corpse == null:
		return
	var me := _combatant
	var dust := _spend_grave_dust()
	corpse.set_meta("burst", true)
	var at := corpse.global_position
	var amount := (SpellDB.effect_value(spell, 0, _level(), me) + caster._spell_power() * BURST_COEFFICIENT) * (1.0 + BURST_PER_DUST * dust)
	for enemy in caster._melee._enemies_near(at, SpellDB.effect_radius(spell, 0, me), 99):
		_shadow_hit(spell, enemy, amount)
	Vfx.impact(World.current, at + Vector3.UP * 0.5, SHADOW, true)
	Vfx.shockwave(World.current, at + Vector3.UP * 0.3, Vfx.SCHOOL_COLORS[SHADOW], SpellDB.effect_radius(spell, 0, me), 0.4)
	Sfx.play_at("bolt_hit", at)


# Areas: Plague Cloud and Unhallowed Ground.

func _add_area(spell: Dictionary, at: Vector3, follows: bool) -> void:
	var me := _combatant
	for area in _areas.duplicate():
		if area.spell.SpellName == spell.SpellName:
			_end_area(area)
	var length := SpellDB.duration(spell, me)
	var look := Vfx.burning_ground(World.current, at, SpellDB.effect_radius(spell, 0, me)) if not follows else null
	_areas.append({ "spell": spell, "at": at, "left": length, "tick": 1.0, "seconds": 0, "follows": follows, "vfx": look })
	me.enter_combat()
	Sfx.play_at("buff", at)


func _tick_areas(delta: float) -> void:
	if _areas.is_empty():
		return
	var me := _combatant
	for area in _areas.duplicate():
		area.left -= delta
		area.tick -= delta
		if area.follows:
			area.at = _unit.global_position
		if area.tick <= 0.0:
			area.tick += 1.0
			area.seconds += 1
			var spell: Dictionary = area.spell
			var amount := SpellDB.effect_value(spell, 0, _level(), me) + caster._spell_power() * AREA_TICK_COEFFICIENT
			amount = SpellMods.apply(me, spell, SpellMods.DOT, amount)
			if spell.SpellName == "Plague Cloud":
				amount *= 1.0 + _talent("Plaguebearer") / 100.0 * (area.seconds - 1)
			for enemy in caster._melee._enemies_near(area.at, SpellDB.effect_radius(spell, 0, me), 99):
				var dealt := _on_own_tick(enemy, { "spell": spell }, amount)
				enemy.take_damage(roundi(dealt), me, false, SpellDB.School.SHADOW)
				me.proc_event.emit(Combatant.PROC_NEGATIVE_SPELL, Combatant.PROC_EX_NORMAL, enemy, spell, roundi(dealt))
				if spell.SpellName == "Unhallowed Ground":
					_helper_aura("Unhallowed", enemy, 1.5, -50.0)
				_provoke(enemy)
			if area.follows:
				Vfx.school_burst(World.current, area.at + Vector3.UP * 0.2, SHADOW, 18, SpellDB.effect_radius(spell, 0, me) * 0.6)
		if area.left <= 0.0:
			_end_area(area)


func _end_area(area: Dictionary) -> void:
	if area.get("vfx") and is_instance_valid(area.vfx):
		Vfx.stop_rain(area.vfx)
	_areas.erase(area)


func _end_areas() -> void:
	for area in _areas.duplicate():
		_end_area(area)


# Talent abilities.

## Ossuary: a second thrall for a minute, fighting its owner's enemy on its own.
func _ossuary(spell: Dictionary) -> void:
	var record := _new_thrall(false)
	record.temporary = true
	record.mode = "aggressive"
	record.name = "Ossuary Thrall"
	var pet := Pet.new()
	pet.setup(_unit, record)
	_unit.get_parent().add_child(pet)
	pet.global_position = _unit.global_position + Basis(Vector3.UP, _unit.facing) * Vector3(1.6, 0.0, 1.6)
	if _unit.get("_far") == true:
		pet.set_far(true)
	_watch_any(pet)
	var enemy := _unit.enemy_target()
	if enemy:
		pet.order_attack(enemy)
	_extras.append(pet)
	var length := SpellDB.effect_value(spell, 0, _level(), _combatant)
	get_tree().create_timer(length if length > 0.0 else OSSUARY_TIME, false).timeout.connect(func() -> void:
		if is_instance_valid(pet):
			Vfx.school_burst(World.current, pet.global_position + Vector3.UP, SHADOW, 14, 0.4)
			pet.queue_free())
	Sfx.play_at("buff", _unit.global_position)


## Pestilence: its curses on the target spread to every enemy near it.
func _pestilence(target: Combatant) -> void:
	var curses := target.auras.filter(func(aura: Dictionary) -> bool: return aura.caster == _combatant and str(aura.spell.SpellName) in CURSES)
	for enemy in caster._melee._enemies_near(target.body.global_position, SPREAD_RADIUS, 99, target):
		for aura: Dictionary in curses:
			var spell: Dictionary = aura.spell
			caster._replace_own(spell, enemy, func(other: Dictionary) -> bool: return other.SpellName == spell.SpellName, false)
			var copy := enemy.find_aura(func(other: Dictionary) -> bool: return int(other.Id) == int(spell.Id))
			if not copy.is_empty():
				copy.remaining = aura.remaining
		_provoke(enemy)
	Vfx.school_burst(World.current, target.body.global_position + Vector3.UP, SHADOW, 20, SPREAD_RADIUS * 0.5)
	Sfx.play_at("buff", target.body.global_position)


## Blight: every curse of its on the target and those near it ticks at once.
func _blight(target: Combatant) -> void:
	var hit: Array[Combatant] = [target]
	hit.append_array(caster._melee._enemies_near(target.body.global_position, SPREAD_RADIUS, 99, target))
	for enemy in hit:
		for aura in enemy.auras.duplicate():
			if aura.caster != _combatant or not str(aura.spell.SpellName) in CURSES:
				continue
			for effect: Array in Combatant._periodic_effects(aura.spell):
				if enemy.is_alive() and int(effect[1]) in [SpellDB.AURA_PERIODIC_DAMAGE, SpellDB.AURA_PERIODIC_LEECH]:
					var amount := _on_own_tick(enemy, aura, float(aura.amounts[int(effect[0])]))
					enemy.take_damage(roundi(amount), _combatant, false, SpellDB.School.SHADOW)
		Vfx.impact(enemy.body, enemy.body.global_position + Vector3.UP, SHADOW)
		_provoke(enemy)


## Death Coil: heavy shadow damage, the target flees a moment, and the
## Gravecaller is healed for the damage.
func _death_coil(spell: Dictionary, target: Combatant) -> void:
	var before := target.health
	var amount := _level() * DEATH_COIL_PER_LEVEL + caster._spell_power() * DEATH_COIL_COEFFICIENT
	_shadow_hit(spell, target, amount)
	_combatant.heal(maxi(before - target.health, 0), false, _combatant)
	if target.is_alive():
		_helper_aura("Coil of Dread", target, DEATH_COIL_FEAR)
		if target.body is Enemy:
			(target.body as Enemy).flee(DEATH_COIL_FEAR)
