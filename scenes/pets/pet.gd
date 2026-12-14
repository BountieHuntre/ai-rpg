class_name Pet
extends CharacterBody3D
## A Ranger's tamed beast (classic's hunter pet, as CMaNGOS's Pet and PetAI
## run it): the tamed creature's look, stats by its level and family
## (PetDB), focus for its abilities, and orders from its owner.
##   Orders: Follow (keeps beside its owner), Stay (holds where it is) and
##   Attack (its owner's target).
##   Stances: Aggressive (attacks enemies near its owner), Defensive (fights
##   whatever attacks it or its owner) and Passive (never fights on its own).
##   Abilities: Bite, Claw, Growl and the rest, cast when ready if set to
##   autocast; passives (Great Stamina...) are auras it always has.
##   It earns its owner's kill XP and levels up, never past its owner.
## Its record (PetDB.new_record) is what's saved: GameState.pet for the
## player's.
## A companion (record "companion", the Falconer's falcon) is no tamed beast:
## it is its owner's level, its stats a share of its owner's (and their
## Aerie talents, read by name), it earns no XP, and it flies, at a height
## while following and down to its target's to strike, through what's in
## the way. Hooded (record "hooded", the Hood ability) it circles high over
## its owner out of reach, healing.
## The Gravecaller's thrall is a companion that walks (record "flies" false):
## a dressed skeleton (Enemy.dressed_model), raised by Raise Thrall and kept
## until it dies or is dismissed; its stats from its owner's level, spell
## power and Bone talents (_apply_thrall_stats). Ossuary's second thrall is
## one with "temporary": no record keeps it, nor the pet bar.

signal changed

## Where it keeps when following: behind and to the left of its owner.
const FOLLOW_OFFSET := Vector3(-1.6, 0.0, 1.6)
## A companion keeps at its owner's right shoulder.
const COMPANION_OFFSET := Vector3(0.9, 0.0, 0.3)
static var RUN_SPEED := 7.0
static var ACCELERATION := 60.0
static var GRAVITY := 19.29
## Aggressive: enemies this near its owner are attacked.
const AGGRESSIVE_RADIUS := 15.0
## Further than this from its owner (left behind, a teleport, a long fall):
## it teleports beside them, as party bots do (Bot.TELEPORT_DISTANCE).
static var TELEPORT_DISTANCE := 40.0
## Following, it also teleports after this many seconds of getting no closer
## while more than BEHIND_DISTANCE yards away (stuck on a wall or a tree).
static var BEHIND_TIME := 4.0
static var BEHIND_DISTANCE := 12.0
## Health back a second out of combat: a share of its maximum (CMaNGOS
## regenerates pets as creatures out of combat).
static var REGEN_SHARE := 0.02
static var THINK := 0.25
## The hidden passive whose trigger is Frenzy's attack speed.
static var FRENZY_PASSIVE := 20784
## A companion's shares of its owner: health, armour, and ranged attack
## power as its attack power.
static var COMPANION_HEALTH := 0.5
static var COMPANION_ARMOR := 0.6
static var COMPANION_ATTACK_POWER := 0.35
## A companion's weapon damage per level (least, most) and swing time.
static var COMPANION_DAMAGE := Vector2(0.75, 1.25)
static var COMPANION_SWING := 2.0
## How high a companion flies over the ground following, and over its
## target striking (on top of its model's own hover); hooded, how high and wide it circles, and its health back
## a second while hooded (a share of its most).
static var FLY_HEIGHT := 0.8
static var STRIKE_HEIGHT := 0.0
static var HOOD_HEIGHT := 9.0
static var HOOD_RADIUS := 4.0
static var HOOD_HEAL := 0.02
## How fast a companion flies, and rises or sinks.
static var FLY_SPEED := 9.0
## Where a flying companion's click shape sits over it (its model hovers
## there), and the shape's radius, so clicks on the bird target it.
static var COMPANION_PICK_HEIGHT := 1.8
static var COMPANION_PICK_RADIUS := 0.6
## A companion's Hood on autocast: it goes up below this share of its
## health, and comes down at this share.
static var HOOD_AUTO_BELOW := 0.3
static var HOOD_AUTO_UNTIL := 0.95
## A thrall's health as a share of its owner's, its armour a level, its
## weapon damage a level (least, most) and swing time, and a Bonewarden's
## extra health (a share).
static var THRALL_HEALTH := 0.75
static var THRALL_ARMOR := 18.0
static var THRALL_DAMAGE := Vector2(0.9, 1.4)
static var THRALL_SWING := 2.0
static var BONEWARDEN_HEALTH := 0.3
## How fast a dead falcon falls, yards a second.
static var FALL_SPEED := 9.0
static var CLIMB_SPEED := 4.0
## A companion's dive (Stoop): how fast it flies at its target, yards a
## second, how near counts as there, and the longest it takes before it
## strikes anyway.
static var DIVE_SPEED := 26.0
static var DIVE_REACH := 1.5
static var DIVE_LONGEST := 3.0

var owner_unit: PlayerUnit
var record: Dictionary = {}
var combatant: Combatant
var order := "follow"
var mode := "defensive"
## Its own target (Attack, or what it chose).
var target: Combatant
var _stay_at := Vector3.ZERO
var _think_left := 0.0
## Seconds it stands at a wall with its target out of sight behind it (getting
## no further than HELD_WITHIN yards) before it goes back to its owner.
static var HELD_TIME := 4.0
static var HELD_WITHIN := 2.0
var _held_at := Vector3.INF
var _held_since := 0
## Its owner's Swift Return talent, looked up as it thinks.
var _swift_return := 0.0
## How long it has been getting no closer to its owner while well back, and
## how far it was at the last think.
var _behind_for := 0.0
var _last_owner_distance := 0.0
var _cooldowns: Dictionary = {}
var _visual: Node3D
var _model: Node3D
## Far from the player with its owner (Bot.set_far): ticked by its owner's
## far_tick, walking the ground without collision, as far bots do.
var _far := false
## The owner's talent ranks last applied (see _on_owner_auras).
var _owner_talents := ""
## Kindred Bond's aura on its owner, while it's out.
var _bond_id := 0
## A companion: what its stats were last worked out from (its owner's level
## and numbers), and its hooded circling's angle.
var _owner_key := ""
var _circle := 0.0
## A dive under way (Stoop): what it's diving at, what happens on arrival,
## and the time left before it strikes anyway.
var _dive: Combatant = null
var _dive_hit := Callable()
var _dive_left := 0.0


func is_companion() -> bool:
	return record.get("companion", false)


## A companion that flies (the falcon; older falcons' records say nothing).
func flies() -> bool:
	return is_companion() and record.get("flies", true)


## The Gravecaller's thrall (or a temporary one from Ossuary).
func is_thrall() -> bool:
	return is_companion() and not flies()


func is_hooded() -> bool:
	return flies() and record.get("hooded", false)


func setup(owner: PlayerUnit, pet_record: Dictionary) -> void:
	owner_unit = owner
	record = pet_record
	mode = str(record.get("mode", "defensive"))


func _ready() -> void:
	add_to_group("pets")
	collision_layer = Enemy.UNIT_LAYER
	collision_mask = 1
	# A companion flies through what's in the way.
	if flies():
		collision_mask = 0
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.2
	shape.shape = capsule
	shape.position.y = 0.6
	if flies():
		capsule.radius = COMPANION_PICK_RADIUS
		capsule.height = COMPANION_PICK_RADIUS * 2.0
		shape.position.y = COMPANION_PICK_HEIGHT
	add_child(shape)
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	combatant = Combatant.new()
	combatant.name = "Combatant"
	add_child(combatant)
	combatant.is_player = true
	combatant.owner_combatant = owner_unit.combatant
	combatant.power_type = SpellDB.POWER_FOCUS
	combatant.faces_point = func(_point: Vector3) -> bool: return true
	_build_model()
	var feedback := UnitFeedback.new()
	feedback.name = "UnitFeedback"
	add_child(feedback)
	apply_stats()
	var health := int(record.get("health", -1))
	combatant.health = combatant.max_health if health < 0 else clampi(health, 1, combatant.max_health)
	combatant.mana = float(record.get("focus", PetDB.MAX_FOCUS))
	if record.get("dead", false):
		combatant.health = 0
	combatant.died.connect(func() -> void:
		record.dead = true
		target = null
		changed.emit())
	combatant.took_damage.connect(func(_amount: int, source: Combatant, _crit: bool) -> void:
		if mode != "passive" and source and source.is_alive() and target == null:
			target = source)
	owner_unit.combatant.took_damage.connect(_on_owner_hit)
	owner_unit.combatant.auras_changed.connect(_on_owner_auras)
	# Gone with its owner (a bot leaving the world).
	owner_unit.tree_exiting.connect(queue_free)
	combatant.proc_event.connect(_on_proc_event)
	_owner_talents = _talent_key()
	Targeting.mark_unit(_visual)


func _exit_tree() -> void:
	if _bond_id and is_instance_valid(owner_unit):
		owner_unit.combatant.remove_aura(_bond_id)
		_bond_id = 0


## Its stats at its level, as Pet::InitStatsForLevel works out a hunter pet's:
## pet_levelstats, the family's health, damage and armour modifiers, damage
## from its level (level - level/4 to level + level/4 every 2 seconds), and
## its passive abilities.
func apply_stats() -> void:
	if is_companion():
		_apply_companion_stats()
		return
	var level := int(record.level)
	var stats := PetDB.level_stats(level)
	var modifiers: Array = PetDB.family(int(record.family)).get("modifiers", [1.0, 1.0, 1.0])
	var c := combatant
	c.display_name = str(record.name)
	c.level = level
	var strength := int(stats[2])
	var agility := int(stats[3])
	var stamina := int(stats[4])
	# Health: the table's, plus Stamina as a player's (the first 20 one each,
	# the rest 10), scaled by family.
	c.max_health = roundi((int(stats[0]) + CharacterStats.health_from_stamina(stamina)) * float(modifiers[0]))
	c.armor = roundi((int(stats[1]) + agility * 2) * float(modifiers[2]))
	c.min_damage = (level - level / 4.0) * float(modifiers[1])
	c.max_damage = (level + level / 4.0) * float(modifiers[1])
	c.swing_interval = PetDB.ATTACK_TIME
	c.attack_power = maxi(strength * 2 - 20, 0)
	c.melee_crit = CombatRules.NPC_CRIT
	c.dodge = CombatRules.NPC_AVOIDANCE
	c.max_mana = PetDB.MAX_FOCUS
	# Passive abilities are always on.
	for aura in c.auras.duplicate():
		if aura.get("talent", false):
			c.remove_aura(int(aura.spell.Id), false)
	for id in record.get("spells", []):
		var spell := SpellDB.get_spell(int(id))
		if SpellDB.is_passive(spell):
			c.add_passive_aura(spell)
	# Every hunter pet's hidden passives, whose amounts are its owner's pet
	# talents (Unbound Fury, Hardiness Training, Tough Hide, Beast Swiftness,
	# Beast Discipline, Wild Ferocity; Frenzy's chance is read on its crits).
	var owner_combatant := owner_unit.combatant if is_instance_valid(owner_unit) else null
	for id in SpellDB.pet_passives():
		c.add_passive_aura(SpellDB.get_spell(id), owner_combatant)
	c.max_health = roundi(c.max_health * (1.0 + c.aura_total(SpellDB.AURA_MOD_INCREASE_HEALTH_PERCENT) / 100.0))
	c.armor = roundi(c.armor * (1.0 + c.aura_total_exact(SpellDB.AURA_MOD_RESISTANCE_PCT, 1) / 100.0))
	c.melee_crit += c.aura_total(SpellDB.AURA_MOD_CRIT_PERCENT)
	c.health = mini(c.health, c.max_health)
	_update_bond()
	changed.emit()


## A companion's stats: its owner's level, and shares of its owner's health,
## armour and ranged attack power, raised by the owner's Aerie talents.
func _apply_companion_stats() -> void:
	if is_thrall():
		_apply_thrall_stats()
		return
	var c := combatant
	var owner_c := owner_unit.combatant
	var level := owner_unit.profile.level
	record.level = level
	c.display_name = str(record.name)
	c.level = level
	c.max_health = maxi(roundi(owner_c.max_health * COMPANION_HEALTH * (1.0 + _owner_talent("Fed Well") / 100.0)), 1)
	c.armor = roundi(owner_c.armor * COMPANION_ARMOR * (1.0 + _owner_talent("Old Feathers") / 100.0))
	var damage := 1.0 + _owner_talent("Sharp Talons") / 100.0
	c.min_damage = level * COMPANION_DAMAGE.x * damage
	c.max_damage = level * COMPANION_DAMAGE.y * damage
	c.swing_interval = COMPANION_SWING
	c.attack_power = roundi(owner_c.ranged_attack_power * (COMPANION_ATTACK_POWER + _owner_talent("Sky Lord") / 100.0) * (1.0 + _owner_talent("One Mind") / 100.0))
	c.melee_crit = CombatRules.NPC_CRIT + _owner_talent("Trained Eye")
	c.dodge = CombatRules.NPC_AVOIDANCE
	c.max_mana = PetDB.MAX_FOCUS
	c.health = mini(c.health, c.max_health)
	_learn_companion_spells(level)
	_owner_key = _companion_key()
	changed.emit()


## A thrall's stats: its owner's level, a share of its owner's health, its
## own armour and weapon by level, its owner's spell power as attack power
## (Undying Servant), and the Bone talents (read by name on its owner).
func _apply_thrall_stats() -> void:
	var c := combatant
	var owner_c := owner_unit.combatant
	var level := owner_unit.profile.level
	record.level = level
	c.display_name = str(record.name)
	c.level = level
	var stamina := 0.0
	var stats := owner_unit.get_node_or_null("CharacterStats") as CharacterStats
	if stats:
		stamina = float(stats.stats[ClassicData.Stat.STAMINA])
	var health := owner_c.max_health * THRALL_HEALTH
	# Bound Soul: a share of its owner's Stamina; Master of Bones: health and
	# damage by its owner's Stamina.
	health += stamina * _owner_talent("Bound Soul") / 100.0 * 10.0
	health *= 1.0 + _owner_talent("Thick Bones") / 100.0 + (BONEWARDEN_HEALTH if is_bonewarden() else 0.0)
	health += stamina * _owner_talent("Master of Bones") / 10.0
	c.max_health = maxi(roundi(health), 1)
	c.armor = roundi(level * THRALL_ARMOR * (1.0 + _owner_talent("Hollow Ribs") / 100.0))
	var damage := (1.0 + _owner_talent("Grave Strength") / 100.0) * (1.0 + stamina * _owner_talent("Master of Bones") / 10000.0)
	c.min_damage = maxf(level * THRALL_DAMAGE.x, 1.0) * damage
	c.max_damage = maxf(level * THRALL_DAMAGE.y, 2.0) * damage
	c.swing_interval = THRALL_SWING
	var spell_power := 0.0
	var spells := owner_unit.get("spells") as SpellCaster
	if spells:
		spell_power = spells._spell_power()
	c.attack_power = roundi(spell_power * _owner_talent("Undying Servant") / 100.0)
	c.melee_crit = CombatRules.NPC_CRIT
	c.dodge = CombatRules.NPC_AVOIDANCE
	c.parry = CombatRules.NPC_AVOIDANCE
	c.block = (CombatRules.NPC_AVOIDANCE if is_bonewarden() else 0.0) + _owner_talent("Ancient Bones")
	c.block_value = level
	c.max_mana = PetDB.MAX_FOCUS
	c.health = mini(c.health, c.max_health)
	if not record.get("temporary", false):
		_learn_companion_spells(level)
	_owner_key = _companion_key()
	changed.emit()


## A Bonewarden: a thrall raised with a shield (the Bonewarden talent).
func is_bonewarden() -> bool:
	return is_thrall() and int(record.get("entry", 0)) == GravecallerAbilities.BONEWARDEN_ENTRY


## A companion's abilities by its owner's level (FalconerAbilities.falcon_spells,
## GravecallerAbilities.thrall_spells): each new one on autocast, a new rank
## taking the old one's place there.
func _learn_companion_spells(level: int) -> void:
	var known: Array[int] = GravecallerAbilities.thrall_spells(level, is_bonewarden()) if is_thrall() else FalconerAbilities.falcon_spells(level)
	var old: Array = record.get("spells", [])
	var autocast: Array = record.get("autocast", [])
	var offered: Array = record.get("offered", [])
	for id in known:
		var spell_name := str(SpellDB.get_spell(id).SpellName)
		var before := old.filter(func(other: Variant) -> bool: return str(SpellDB.get_spell(int(other)).get("SpellName", "")) == spell_name and int(other) != id)
		for previous: Variant in before:
			if previous in autocast:
				autocast[autocast.find(previous)] = id
		if not spell_name in offered:
			offered.append(spell_name)
			if not id in autocast:
				autocast.append(id)
	record.spells = known
	record.autocast = autocast.filter(func(id: Variant) -> bool: return int(id) in known)
	record.offered = offered


## An owner's passive talent's amount (its aura's first value), or 0.
func _owner_talent(talent_name: String, effect := 0) -> float:
	if not is_instance_valid(owner_unit):
		return 0.0
	for aura in owner_unit.combatant.auras:
		if aura.get("talent", false) and str(aura.spell.SpellName) == talent_name:
			return float(aura.amounts[effect])
	return 0.0


func _companion_key() -> String:
	var o := owner_unit.combatant
	return "%d/%d/%d/%d/%d" % [owner_unit.profile.level, o.max_health, o.armor, o.ranged_attack_power, o.max_mana]


## The owner's talent auras, to notice when they change.
func _talent_key() -> String:
	if not is_instance_valid(owner_unit):
		return ""
	var ids: Array = []
	for aura in owner_unit.combatant.auras:
		if aura.get("talent", false):
			ids.append(int(aura.spell.Id))
	ids.sort()
	return str(ids)


## Its owner's talents changed (learned, unlearned): its stats follow.
func _on_owner_auras() -> void:
	var key := _talent_key()
	if key != _owner_talents:
		_owner_talents = key
		apply_stats()


## Kindred Bond: while it's out, it and its owner regain health every 10
## seconds (the talent's pet aura, spell_pet_auras in CMaNGOS).
func _update_bond() -> void:
	if not is_instance_valid(owner_unit):
		return
	var bond_id := 0
	for aura in owner_unit.combatant.auras:
		if aura.get("talent", false) and str(aura.spell.SpellName) == "Kindred Bond":
			bond_id = SpellDB.linked_spell(int(aura.spell.Id))
	if _bond_id and bond_id != _bond_id:
		owner_unit.combatant.remove_aura(_bond_id)
		combatant.remove_aura(_bond_id)
	if bond_id:
		var bond := SpellDB.get_spell(bond_id)
		if combatant.find_aura(func(spell: Dictionary) -> bool: return int(spell.Id) == bond_id).is_empty():
			combatant.add_passive_aura(bond)
		if bond_id != _bond_id:
			owner_unit.combatant.add_aura(bond, combatant)
	_bond_id = bond_id


## Frenzy: its melee crits may speed its attacks (the passive's trigger, at
## its owner's talent's chance); Menace: its next hit stuns.
func _on_proc_event(flags: int, ex: int, other: Combatant, _spell: Dictionary, _amount: int) -> void:
	if flags & Combatant.PROC_MELEE_HIT == 0 or other == null:
		return
	if ex & Combatant.PROC_EX_CRIT and is_instance_valid(owner_unit):
		var frenzy := SpellDB.get_spell(FRENZY_PASSIVE)
		var chance := SpellMods.flat(owner_unit.combatant, frenzy, SpellMods.CHANCE_OF_SUCCESS)
		if chance > 0.0 and randf() * 100.0 < chance:
			combatant.add_aura(SpellDB.get_spell(int(frenzy.EffectTriggerSpell1)), combatant)
	if ex & (Combatant.PROC_EX_NORMAL | Combatant.PROC_EX_CRIT):
		var menace := combatant.find_aura(func(spell: Dictionary) -> bool: return str(spell.SpellName) == "Menace" and SpellDB.has_effect(spell, SpellDB.AURA_PROC_TRIGGER_SPELL, true))
		if not menace.is_empty():
			combatant.remove_aura(int(menace.spell.Id))
			var stun := SpellDB.get_spell(int(menace.spell.EffectTriggerSpell1))
			if not stun.is_empty() and other.is_alive():
				other.add_aura(stun, owner_unit.combatant)
				other.stun(SpellDB.duration(stun, owner_unit.combatant))
				if other.body is Enemy:
					(other.body as Enemy).add_threat(owner_unit.combatant, SpellDB.effect_value(stun, 0, owner_unit.profile.level))


func _build_model() -> void:
	var entry := int(record.entry)
	var look := CreatureLooks.of(entry)
	var color := look.color if look else Color(0.6, 0.5, 0.4)
	# A dressed look (the thrall): the race's body in its gear.
	if look and look.dressed:
		var human := Enemy.dressed_model(look, hash(str(record.get("name", "")) + str(entry)))
		human.name = "Model"
		_visual.add_child(human)
		human.attach_creature(self, combatant)
		_model = human
		return
	if look and look.model != "" and not look.dressed:
		var kind := look.model
		var info := CreatureLooks.model(kind)
		_visual.scale = Vector3.ONE * (look.size.x / (info.base_size if info else 1.0))
		if info and info.beast:
			var beast := BeastModel.new()
			beast.species = kind
			beast.colors = BeastModel.coat_colors(color, kind)
			beast.name = "Model"
			_visual.add_child(beast)
			beast.attach_creature(self, combatant)
			_model = beast
			return
	# No model of its own: the capsule on all fours.
	var body := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.4
	mesh.height = 1.4
	body.mesh = mesh
	var skin := StandardMaterial3D.new()
	skin.albedo_color = color
	body.material_override = skin
	body.rotation.x = PI / 2
	body.position = Vector3(0, 0.5, 0)
	body.name = "Body"
	_visual.add_child(body)
	_visual.scale = look.size if look else Vector3.ONE


## Attack: its owner's target.
func order_attack(enemy: Combatant) -> void:
	if enemy and enemy.is_alive() and combatant.is_alive():
		target = enemy


func order_follow() -> void:
	order = "follow"
	target = null


func order_stay() -> void:
	order = "stay"
	_stay_at = global_position


func set_mode(new_mode: String) -> void:
	mode = new_mode
	record.mode = new_mode
	if mode == "passive":
		target = null
	changed.emit()


## Its owner was hit: a defensive or aggressive pet turns on the attacker.
func _on_owner_hit(_amount: int, source: Combatant, _crit: bool) -> void:
	if mode == "passive" or target != null or source == null or not source.is_alive() or source == owner_unit.combatant:
		return
	if source.body is Enemy:
		target = source


## Kill XP its owner earned: the same for it, up to its owner's level
## (Pet::GivePetXP).
func give_xp(amount: int) -> void:
	if is_companion() or not combatant.is_alive() or amount <= 0:
		return
	var cap := owner_unit.profile.level
	if int(record.level) >= cap:
		record.xp = 0
		return
	record.xp = int(record.xp) + amount
	var leveled := false
	while int(record.level) < cap and int(record.xp) >= PetDB.xp_to_next(int(record.level)):
		record.xp = int(record.xp) - PetDB.xp_to_next(int(record.level))
		record.level = int(record.level) + 1
		leveled = true
	if int(record.level) >= cap:
		record.xp = 0
	if leveled:
		apply_stats()
		combatant.health = combatant.max_health
		Chat.system("%s has reached level %d." % [record.name, int(record.level)]) if owner_unit is Player else null
	changed.emit()


## Training points it has to spend.
func training_points_left() -> int:
	return PetDB.training_points(int(record.level)) - int(record.get("tp_used", 0))


## Its record to save, with its health and focus as they are now.
func saved_record() -> Dictionary:
	record.health = combatant.health
	record.focus = combatant.mana
	record.dead = not combatant.is_alive()
	record.mode = mode
	return record


## Its owner went far from the player, or came back near.
func set_far(far: bool) -> void:
	if far == _far:
		return
	_far = far
	set_physics_process(not far)
	combatant.set_physics_process(not far)
	if _model and _model.has_method("set_animating"):
		_model.call("set_animating", not far)
	var feedback := get_node_or_null("UnitFeedback") as UnitFeedback
	if feedback:
		feedback.set_running(not far)


## Hidden with its owner past the draw distance.
func set_hidden(on: bool) -> void:
	if _visual:
		_visual.visible = not on


## One slow tick while far: its swings and its thinking, in a bigger step.
func far_tick(delta: float) -> void:
	combatant._physics_process(delta)
	_physics_process(delta)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(owner_unit):
		queue_free()
		return
	if not _cooldowns.is_empty():
		for id: int in _cooldowns.keys():
			_cooldowns[id] -= delta
			if _cooldowns[id] <= 0.0:
				_cooldowns.erase(id)
	if not combatant.is_alive():
		velocity = Vector3.ZERO
		# A falcon falls to the ground where it died.
		if flies():
			var floor_y := World.current.height_at(global_position.x, global_position.z, global_position.y) if World.current else owner_unit.global_position.y
			global_position.y = move_toward(global_position.y, floor_y, FALL_SPEED * delta)
		return
	# Beast Discipline speeds its focus (SPELL_AURA_MOD_POWER_REGEN_PERCENT).
	var focus_rate := 1.0 + combatant.aura_total(SpellDB.AURA_MOD_POWER_REGEN_PERCENT) / 100.0
	combatant.mana = minf(combatant.mana + PetDB.FOCUS_PER_SECOND * focus_rate * delta, combatant.max_mana)
	if not combatant.is_in_combat() and combatant.health < combatant.max_health:
		combatant.health = mini(combatant.health + maxi(roundi(combatant.max_health * REGEN_SHARE * delta), 1), combatant.max_health)
	_think_left -= delta
	if _think_left <= 0.0:
		_think_left = THINK
		_swift_return = _owner_talent("Swift Return") if flies() else 0.0
		_think()
	if flies():
		_fly(delta)
		return
	var destination := _destination()
	var offset := destination - global_position
	offset.y = 0.0
	var speed := RUN_SPEED * combatant.speed_multiplier() if not combatant.is_rooted() else 0.0
	var direction := offset.normalized() if offset.length() > 0.4 and not combatant.is_stunned() else Vector3.ZERO
	var facing_at := target.body.global_position if target else global_position + direction
	if (facing_at - global_position).length() > 0.1:
		rotation.y = atan2(-(facing_at.x - global_position.x), -(facing_at.z - global_position.z))
	if _far:
		# Far: straight there over the ground, as its owner goes.
		var step := minf(speed * delta, offset.length())
		global_position += direction * step
		global_position.y = owner_unit.global_position.y
		return
	var horizontal := Vector3(velocity.x, 0.0, velocity.z).move_toward(direction * speed, ACCELERATION * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	# Standing still on the ground: nothing to move, so no collision work.
	if horizontal == Vector3.ZERO and is_on_floor() and velocity.y <= 0.0:
		velocity.y = 0.0
		return
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	PlayerUnit.slide_stepping(self, delta)


## A companion's flight: to its target, its post or beside its owner at a
## height over the ground there (hooded, circling high over its owner),
## straight through what's in the way.
func _fly(delta: float) -> void:
	velocity = Vector3.ZERO
	if _dive:
		_fly_dive(delta)
		return
	var destination := _destination()
	var height := FLY_HEIGHT
	var ground := owner_unit.global_position.y
	if is_hooded():
		_circle += delta * 0.8
		destination = owner_unit.global_position + Vector3(cos(_circle), 0.0, sin(_circle)) * HOOD_RADIUS
		height = HOOD_HEIGHT
		combatant.health = mini(combatant.health + maxi(roundi(combatant.max_health * HOOD_HEAL * delta), 1), combatant.max_health)
	elif target and is_instance_valid(target) and target.is_alive():
		height = STRIKE_HEIGHT
		ground = target.body.global_position.y
	var offset := destination - global_position
	offset.y = 0.0
	var speed := FLY_SPEED * combatant.speed_multiplier() * (1.0 + _swift_return / 100.0) if not combatant.is_rooted() and not combatant.is_stunned() else 0.0
	if is_hooded():
		speed = maxf(speed, FLY_SPEED)
	var step := minf(speed * delta, offset.length())
	if offset.length() > 0.05:
		global_position += offset.normalized() * step
	global_position.y = move_toward(global_position.y, ground + height, CLIMB_SPEED * delta * (3.0 if absf(global_position.y - ground - height) > 4.0 else 1.0))
	var facing_at := target.body.global_position if target and not is_hooded() else global_position + offset
	if (facing_at - global_position).length() > 0.1:
		rotation.y = atan2(-(facing_at.x - global_position.x), -(facing_at.z - global_position.z))


## Dives at a target (Stoop), flying straight at it at DIVE_SPEED, and runs
## `on_hit` when it gets there (at once while far from the player).
func dive_at(at: Combatant, on_hit: Callable) -> void:
	target = at
	if _far or not is_inside_tree():
		on_hit.call()
		return
	_dive = at
	_dive_hit = on_hit
	_dive_left = DIVE_LONGEST


func _fly_dive(delta: float) -> void:
	_dive_left -= delta
	if not is_instance_valid(_dive) or not _dive.is_alive() or not combatant.is_alive():
		_dive = null
		return
	var aim := _dive.body.global_position + Vector3.UP * STRIKE_HEIGHT
	var offset := aim - global_position
	if offset.length() <= DIVE_REACH or _dive_left <= 0.0:
		_dive = null
		var hit := _dive_hit
		_dive_hit = Callable()
		hit.call()
		return
	global_position += offset.normalized() * minf(DIVE_SPEED * delta, offset.length())
	rotation.y = atan2(-offset.x, -offset.z)


## Hood: up out of reach, or back down. Creatures forget it while it circles.
func set_hooded(on: bool) -> void:
	record.hooded = on
	if on:
		target = null
		combatant.attack_target = null
		collision_layer = 0
		for node in get_tree().get_nodes_in_group("enemies"):
			(node as Enemy).forget(combatant)
	else:
		collision_layer = Enemy.UNIT_LAYER
	changed.emit()


## Where it's going: its target, its post, or beside its owner.
func _destination() -> Vector3:
	if target and is_instance_valid(target) and target.is_alive():
		var at := target.body.global_position
		if global_position.distance_to(at) > combatant.melee_range * 0.8 or not combatant.sees(target):
			return at
		return global_position
	if order == "stay":
		return _stay_at
	var owner_basis := Basis(Vector3.UP, owner_unit.facing)
	var spot := owner_unit.global_position + owner_basis * (COMPANION_OFFSET if flies() else FOLLOW_OFFSET)
	return spot if global_position.distance_to(spot) > 1.0 else global_position


## Picks what to fight and uses its abilities (PetAI::UpdateAI).
func _think() -> void:
	var owner_at := owner_unit.global_position
	if is_companion():
		if _owner_key != _companion_key():
			apply_stats()
		if is_hooded():
			target = null
			combatant.attack_target = null
			# Hood on autocast: down again once it's healed.
			if _autocasts("Hood") and combatant.health >= combatant.max_health * HOOD_AUTO_UNTIL:
				set_hooded(false)
			return
		# Hood on autocast: up out of reach when it would only die.
		if _autocasts("Hood") and combatant.is_in_combat() and combatant.health < combatant.max_health * HOOD_AUTO_BELOW:
			for id in record.get("autocast", []):
				if str(SpellDB.get_spell(int(id)).SpellName) == "Hood":
					cast(SpellDB.get_spell(int(id)), null)
			return
	# Left behind or lost: back beside its owner.
	if _left_behind():
		_teleport_to_owner()
	if not is_instance_valid(target):
		target = null
	if target and (not target.is_alive() or target.body is Enemy and (target.body as Enemy).state == Enemy.State.RETURN):
		target = null
	if target == null and mode == "aggressive":
		for node in get_tree().get_nodes_in_group("enemies"):
			var enemy := node as Enemy
			if enemy.combatant.is_alive() and enemy.state != Enemy.State.RETURN and enemy.is_aggressive() \
					and enemy.global_position.distance_to(owner_at) <= AGGRESSIVE_RADIUS and owner_unit.combatant.sees(enemy.combatant):
				target = enemy.combatant
				break
	# Out of sight behind something it can't get round: back to its owner.
	var now := Time.get_ticks_msec()
	if target == null or combatant.sees(target) or global_position.distance_to(_held_at) > HELD_WITHIN:
		_held_at = global_position
		_held_since = now
	elif now - _held_since > HELD_TIME * 1000.0:
		_held_since = now
		if order == "stay":
			target = null
		else:
			_teleport_to_owner()
	combatant.attack_target = target
	if target:
		combatant.enter_combat()
		_use_abilities()


## Left behind: further than TELEPORT_DISTANCE from its owner, or following
## and no closer for BEHIND_TIME while more than BEHIND_DISTANCE back. One
## told to stay stays, and none teleports to an owner who's dead or in the air.
func _left_behind() -> bool:
	var distance := global_position.distance_to(owner_unit.global_position)
	var closing := distance < _last_owner_distance - 0.5
	_last_owner_distance = distance
	var following := order != "stay" and target == null
	_behind_for = 0.0 if closing or distance <= BEHIND_DISTANCE or not following else _behind_for + THINK
	if order == "stay" or not owner_unit.combatant.is_alive():
		return false
	var owner_body := owner_unit as CharacterBody3D
	if owner_body and not owner_body.is_on_floor() and not owner_unit.get("_far"):
		return false
	return distance > TELEPORT_DISTANCE or _behind_for >= BEHIND_TIME


## Beside its owner at once, dropping whatever it was fighting.
func _teleport_to_owner() -> void:
	_behind_for = 0.0
	target = null
	combatant.attack_target = null
	velocity = Vector3.ZERO
	var spot := owner_unit.global_position + Basis(Vector3.UP, owner_unit.facing) * (COMPANION_OFFSET if flies() else FOLLOW_OFFSET)
	if flies():
		spot.y = owner_unit.global_position.y + FLY_HEIGHT
	else:
		spot.y = owner_unit.global_position.y + 0.3
	global_position = spot
	_last_owner_distance = global_position.distance_to(owner_unit.global_position)


## Autocast abilities, in the order it knows them, when it has the focus and
## they're ready.
func _use_abilities() -> void:
	for id in record.get("autocast", []):
		var spell := SpellDB.get_spell(int(id))
		if spell.is_empty() or SpellDB.is_passive(spell) or _cooldowns.has(int(id)):
			continue
		# A companion's Hood has its own rule (_think), and it screeches only
		# at a target casting something.
		if flies() and (spell.SpellName == "Hood" or spell.SpellName == "Screech" and not target.is_casting):
			continue
		# A Bonewarden sets its shield only when hurt.
		if is_thrall() and spell.SpellName == "Shield Wall" and combatant.health > combatant.max_health * GravecallerAbilities.SHIELD_WALL_BELOW:
			continue
		if cast(spell, target):
			return


## Casts one of its abilities. Returns whether it went off.
func cast(spell: Dictionary, on: Combatant) -> bool:
	var cost := SpellDB.mana_cost(spell, 0, combatant)
	if combatant.mana < cost or not combatant.is_alive() or combatant.is_stunned():
		return false
	var hostile := SpellDB.target_type(spell) == SpellDB.TARGET_ENEMY or SpellDB.has_effect(spell, SpellDB.EFFECT_SCHOOL_DAMAGE)
	if hostile:
		if on == null or not on.is_alive():
			return false
		var reach := maxf(SpellDB.spell_range(spell, combatant), combatant.melee_range)
		if combatant.distance_to(on) > reach or not combatant.sees(on):
			return false
	combatant.spend_mana(cost)
	# A companion's abilities are changed by its owner's talents.
	var owner_combatant := owner_unit.combatant if is_companion() and is_instance_valid(owner_unit) else combatant
	var cooldown := SpellDB.cooldown(spell, owner_combatant)
	if cooldown > 0.0:
		_cooldowns[int(spell.Id)] = cooldown
	var caster := owner_unit.get("spells") as SpellCaster if is_companion() and is_instance_valid(owner_unit) else null
	var done := false
	if caster and is_thrall():
		done = caster.gravecaller().thrall_cast(self, spell, on)
	elif caster:
		done = caster.falconer().falcon_cast(self, spell, on)
	if not done:
		PetAbilities.cast(self, spell, on)
	return true


## Whether it has an ability of that name on autocast.
func _autocasts(spell_name: String) -> bool:
	for id in record.get("autocast", []):
		if str(SpellDB.get_spell(int(id)).get("SpellName", "")) == spell_name:
			return true
	return false
