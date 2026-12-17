class_name Bot
extends PlayerUnit
## A playerbot: a computer-run player character, like the playerbots of
## classic private servers. On its own it takes quests from the quest givers,
## does them and turns them in (BotQuests), hunts creatures near its level,
## sits down to eat and drink when low, and gets back up after dying. In the
## player's party it follows, fights what the group fights (by the Playerbots
## options), and keeps its buffs on the party. BotManager makes
## bots from saved profiles.

enum Command { FOLLOW, STAY }

static var RUN_SPEED := 7.0
static var GRAVITY := 19.29
static var JUMP_SPEED := 7.96
## Seconds between decisions; bots far from the player think less often.
static var THINK_INTERVAL := 0.25
static var FAR_THINK_INTERVAL := 0.75
## Seconds between thinks for a bot on its own with nothing to fight. Being
## hit makes it think at once.
static var CALM_THINK_INTERVAL := 0.5
## The most bots on their own that think in one physics step; the rest wait
## for the next, so many never land on one frame.
static var THINKS_PER_STEP := 2
static var _thinks := 0
static var _thinks_step := -1
## Seconds between working out what its quests need and which quest giver it
## has business with.
static var QUEST_CHECK := 2.0
## Yards a bot on its own looks around for creatures to hunt.
static var HUNT_RANGE := 30.0
## How far away a creature attacking it can be: past its leash it gives up.
static var LEASH_REACH := 70.0
## A bot on its own leaves creatures this many levels above it alone.
static var HUNT_LEVELS_ABOVE := 2
## Party bots fight creatures within this many yards of the leader.
static var ASSIST_RANGE := 30.0
## Yards from a party bot within which a creature attacking it is fought
## back however far it is from the leader.
static var FIGHT_BACK_RANGE := 8.0
## Seconds before a dead bot gets back up with half its health and mana, as
## if it had run back from the graveyard. Party bots wait for the fight to end.
static var REVIVE_TIME := 30.0
## Party bots further than this from the leader catch up by teleporting, when
## the Playerbots options allow it, as playerbots do.
static var TELEPORT_DISTANCE := 40.0
## Following bots also teleport after this many seconds of getting no closer
## while more than BEHIND_DISTANCE yards away (stuck on a wall or a tree).
static var BEHIND_TIME := 4.0
static var BEHIND_DISTANCE := 12.0
## Sits down to eat below half health, to drink below a third of its mana,
## and stands once both are nearly full.
static var REST_HEALTH := 0.5
static var REST_MANA := 0.35
static var REST_UNTIL := 0.95
## Playerbots eat and drink food for their level: a twentieth of health and
## mana back each second.
static var REST_RATE := 0.05
static var FOOD_SPELL := 433
static var DRINK_SPELL := 430
## Seconds of running without getting anywhere before jumping and stepping
## aside.
static var STUCK_TIME := 0.6
static var SIDESTEP_TIME := 0.8
## Yards from a quest giver to talk to them, and seconds spent talking.
static var NPC_REACH := 3.0
static var TALK_TIME := 1.5
## Buffs are renewed with this many seconds left (or a quarter of their time).
static var BUFF_REFRESH := 30.0
## Buff categories per class for the party bar, and the spells in each.
## Auto leaves the choice to the bot (as below); a spell keeps that one up;
## None keeps none.
const BUFF_CATEGORIES := {
	ClassicData.CharClass.SPELLSWORD: ["Edge", "Form"],
	ClassicData.CharClass.GRAVECALLER: ["Thrall"],
	ClassicData.CharClass.LANTERNBEARER: ["Shroud", "Beacon"],
}
const CATEGORY_SPELLS := {
	"Edge": ["Flame Edge", "Frost Edge", "Storm Edge", "Warding Edge"],
	"Form": ["Bladesong Form", "Wardweave Form"],
}
## Categories whose choices are who gets the spell, not which spell: the
## Lanternbearer's Shroud of Embers and Beacon, on the tank or on itself.
const TARGET_CHOICES := {
	"Shroud": { "spell": "Shroud of Embers", "choices": ["On the Tank", "On Me"] },
	"Beacon": { "spell": "Beacon", "choices": ["On the Tank"] },
}
## Categories whose choices aren't spells: the Gravecaller's thrall, a
## Skeleton or (with the Bonewarden talent) a Bonewarden; their icons.
const CHOICE_ICONS := { "Skeleton": "tooth", "Bonewarden": "shield_common", "On the Tank": "shield_common", "On Me": "candle" }
## A bot that shoots stands this far from its enemy.
static var SHOOT_RANGE := 25.0
## How far a bot with Tame Beast and no pet looks for a beast, and how often.
static var TAME_SEARCH := 100.0
static var TAME_EVERY := 5.0
## A bot with a wand stands this far back to shoot it.
static var CASTER_RANGE := 25.0

## Set by BotManager: where bots on their own go hunting.
## Far from the player, the BotManager ticks the bot itself, a slice of the
## far bots each frame, in bigger steps: its nodes' own per-frame work is
## switched off.
## Moving, for casting: a far bot walks the ground's height without
## collision, so it's never "on the floor" and only its walking counts
## (otherwise far bots could never cast a spell with a cast time).
func is_moving() -> bool:
	if _far:
		return Vector2(velocity.x, velocity.z).length() > 0.1
	return super()


func set_far(far: bool) -> void:
	if far == _far:
		return
	_far = far
	# Far bots walk through walls: one that comes near standing in one steps
	# out to the nearest open place.
	if not far and manager and combatant.is_alive():
		global_position = manager.paths.free_spot(global_position)
		_detour.clear()
		# In a building, perhaps: its way on goes by the door.
		_find_way_again()
	for node: Node in [self, combatant, stats, spells, spells.get_node_or_null("SpellProcs")]:
		if node:
			node.set_physics_process(not far)
	# Its class's abilities; the ones of other classes switch themselves off.
	for part: String in CLASS_PARTS:
		spells.get_node(part).set_physics_process(not far)
	_feedback.set_running(not far)
	if model:
		model.set_animating(not far)
	if pet and is_instance_valid(pet):
		pet.set_far(far)


## Past the draw distance (BotManager.DRAW_DISTANCE): not drawn, nor its
## pet, and ticked only every BotManager.HIDDEN_EVERY seconds.
var hidden := false


func set_hidden(on: bool) -> void:
	if on == hidden:
		return
	hidden = on
	_visual.visible = not on
	if pet and is_instance_valid(pet):
		pet.set_hidden(on)


## The SpellCaster's nodes holding each class's own abilities.
const CLASS_PARTS := {
	"SpellswordAbilities": ClassicData.CharClass.SPELLSWORD,
	"FalconerAbilities": ClassicData.CharClass.FALCONER,
	"GravecallerAbilities": ClassicData.CharClass.GRAVECALLER,
	"LanternbearerAbilities": ClassicData.CharClass.LANTERNBEARER,
}


## One slow tick for a far bot: what its nodes would do over `delta` seconds.
func far_tick(delta: float) -> void:
	combatant._physics_process(delta)
	stats._physics_process(delta)
	spells._physics_process(delta)
	# At most a second at a time, as their heals and strikes tick by the second.
	for part: String in CLASS_PARTS:
		if CLASS_PARTS[part] == profile.char_class:
			var node := spells.get_node(part)
			var left := delta
			while left > 0.0:
				node._physics_process(minf(left, 1.0))
				left -= 1.0
	_physics_process(delta)
	if pet and is_instance_valid(pet):
		pet.far_tick(delta)


## Brought back to life: raised by a spell, or got up after the wait.
signal revived(raised: bool)
## Reached the player it was walking to (to trade).
signal arrived

var manager: BotManager
## What it remembers, for what it says: { "killer", "place", "time" } of its
## last death, { "title", "time" } of the last quest it handed in, and the
## creature entry it last killed.
var last_death := {}
var last_quest_done := {}
var last_kill := 0
## Kills of its own so far (BotProfessions looks for a corpse to skin after each).
var kills := 0
var _last_attacker := ""
## Its quest log, saved in its roster entry.
var quests := BotQuests.new()
## Its loot and money, for trading; saved in its roster entry.
var bag := BotBag.new()
## Its professions at work (BotProfessions): gathering, skinning, making.
var professions := BotProfessions.new()
## Standing still for a trade with the player.
var trading := false
## Walking over to the player (to trade), until this time (seconds).
var _coming_until := 0.0
## Yards from the player that count as there, and how long it keeps trying.
static var COME_REACH := 4.0
static var COME_TIME := 120.0
var in_party := false
var command := Command.FOLLOW
## How it picks fights in a party ("Assist", "Defend" or "Passive"), or "" for
## the Party Bots Attack option. Set from the party bar (PartyBar).
var behavior := ""
const BEHAVIORS := ["Assist", "Defend", "Passive"]
## The role it plays, set from the party bar: "Tank", "Healer", "Damage", or
## "" for its class's usual one (current_role). Its talents follow it.
var role := ""
const CLASS_ROLES := {
	ClassicData.CharClass.SPELLSWORD: ["Tank", "Damage"],
	ClassicData.CharClass.FALCONER: ["Damage"],
	ClassicData.CharClass.GRAVECALLER: ["Damage"],
	ClassicData.CharClass.LANTERNBEARER: ["Healer", "Damage"],
}
## Below this share of mana, a fighting Spellsword bot calls on Sap Edge.
static var SPELLSWORD_SAP_BELOW := 0.4
## Abilities bots leave alone on purpose (ClassRules' bot rule asks every
## other active ability to be used in this file, by name).
const SKIPPED_ABILITIES: Array[String] = ["Hawk's Eye", "Dismiss Thrall", "Torchlit Road"]
## A Falconer bot mends its falcon out of a fight below this share of the
## falcon's health (the falcon hoods itself, its Hood on autocast).
static var FALCON_MEND_BELOW := 0.7
## A Gravecaller bot mends its thrall below this share of its health, and
## taps its health for mana below this share of mana while above
## GRAVE_TAP_HEALTH; it siphons below GRAVE_SIPHON_BELOW of its health.
static var THRALL_MEND_BELOW := 0.5
static var GRAVE_TAP_MANA := 0.3
static var GRAVE_TAP_HEALTH := 0.7
static var GRAVE_SIPHON_BELOW := 0.6
## A Lanternbearer bot (LanternbearerAbilities): heals below these shares of
## health (Hearthlight, Kindle, Mending Glow on the tank, Light of Dawn with
## two or more below LANTERN_DAWN_BELOW), lets Mending Glow and Lantern Ward
## spend its Kindling only on the tank below LANTERN_SPEND_BELOW, and swings
## its mace below LANTERN_MELEE_BELOW of its mana.
static var LANTERN_HEARTH_BELOW := 0.9
static var LANTERN_KINDLE_BELOW := 0.7
static var LANTERN_GLOW_BELOW := 0.5
static var LANTERN_DAWN_BELOW := 0.7
static var LANTERN_SPEND_BELOW := 0.4
static var LANTERN_MELEE_BELOW := 0.08
## Below this share of mana it spends its Kindling on Kindle Hope.
static var LANTERN_HOPE_BELOW := 0.25
## Below this share of health, a bot that isn't the healer still heals.
static var EMERGENCY_HEAL := 0.35
## Which buff it keeps up in each of its class's categories (BUFF_CATEGORIES):
## "Auto" (its own judgement), "None", or a spell's name.
var buff_choices := {}
## Spells are known up to this level: a bot on its own trains as it levels,
## a party bot when the player takes it to its trainer (train()). 0 is its level.
var trained_level := 0
## Its level before the last level-up (several can come at once).
var _level_before := 1
## A creature it was told to attack, before anything else.
var _ordered_target: Combatant
## An errand the party window sent it on: { "kind": "sell" or "train", "npc",
## "all" (sell everything, not only junk) }.
var _errand := {}
## Its place in the party, which spreads the members out behind the leader.
var party_slot := 0

var _enemy: Combatant
var _friend: Combatant
var _think_left := 0.0
## Seconds the timers counted in thinks go down by at this one.
var _think_step := THINK_INTERVAL
var _think_wait := THINK_INTERVAL
var _dead_for := 0.0
var _resting := false
## How close a bot must pass a vendor to sell its trash.
static var VENDOR_REACH := 15.0
var _rest_carry := Vector2.ZERO
var _destination := Vector3.ZERO
var _has_destination := false
## Waypoints to the destination, through gates (BotManager.route).
var _route: Array[Vector3] = []
var _stuck_for := 0.0
## Seconds a following bot has gone without closing in on the leader.
var _behind_for := 0.0
var _last_leader_distance := 0.0
var _sidestep_left := 0.0
## Waypoints round something in the way (BotPaths.detour), walked before the
## route; and when it's given up on.
var _detour: Array[Vector3] = []
## Where the leg to the route's next waypoint began.
var _leg_start := Vector3.ZERO
var _detour_until := 0.0
## Stuck indoors, its way is worked out afresh at most this often (seconds);
## stuck again sooner, it looks for a way round what's in front of it.
static var DOOR_AGAIN := 5.0
var _door_again := 0.0
## Seconds a detour may take before the bot looks again.
static var DETOUR_TIME := 20.0
var _sidestep_side := 1.0
var _stay_at := Vector3.ZERO
var _roam_left := 0.0
var _talk_left := 0.0
## Creatures its quests still need, and the quest giver it has business with,
## worked out every QUEST_CHECK seconds.
var _wanted: Array[int] = []
var _business: Npc
var _quest_check_left := 0.0
## The place an exploration quest sends it to, and the game object (a
## Bundle of Wood) holding an item its quests need, worked out with the rest.
var _explore := ""
var _chest: GameObject
var _far := false
## When the BotManager last ticked it while far (BotManager.far_schedule).
var far_clock := 0.0
## Its pet's record while it isn't out (RangedAbilities keeps it here;
## out, the pet holds it), saved in its roster entry.
var pet_record: Dictionary = {}
## A beast it is going to tame, and when it next looks for one.
var _tame_target: Enemy
var _tame_search_left := 0.0


@onready var stats: CharacterStats = $CharacterStats
@onready var progression: Progression = $Progression
@onready var spells: SpellCaster = $SpellCaster
@onready var _feedback: UnitFeedback = $UnitFeedback


func _ready() -> void:
	professions.bot = self
	combatant.display_name = profile.char_name
	apply_race_look()
	add_child(Footsteps.new())
	combatant.faces_point = is_facing
	combatant.took_damage.connect(func(_amount: int, source: Combatant, _crit: bool) -> void:
		sitting = false
		_resting = false
		if source and is_instance_valid(source):
			_last_attacker = source.display_name
		if _enemy == null:
			_think_left = 0.0
	)
	combatant.took_damage.connect(_on_group_hit)
	combatant.died.connect(_on_died)
	progression.leveled_up.connect(_on_leveled_up)
	_level_before = profile.level
	learn_spells()
	combatant.health = combatant.max_health
	combatant.mana = combatant.max_mana if combatant.has_mana() else 0.0
	_stay_at = global_position
	_think_left = randf() * THINK_INTERVAL


func enemy_target() -> Combatant:
	return _enemy


func friendly_target() -> Combatant:
	return _friend


## Knows every spell its class trains up to its level, every rank, as a
## player who kept up with their trainer, and spends its talent points
## (Talents.spend_for_bot). Later ranks of talent abilities need the talent.
func learn_spells() -> void:
	var known: Array[int] = [SpellDB.ATTACK, SpellDB.SHOOT]
	for id in SpellDB.start_spells(profile.race, profile.char_class):
		known.append(int(id))
	profile.known_spells = known
	profile.talents = {}
	Talents.spend_for_bot(profile, Talents.bot_trees(profile.char_class, current_role()))
	# By level, so each rank comes after the one before it; up to the level
	# it has trained to.
	var up_to := profile.level if trained_level <= 0 else mini(trained_level, profile.level)
	var list := SpellDB.class_trainer_list(profile.char_class, profile.race)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.level) < int(b.level))
	for entry: Dictionary in list:
		if int(entry.level) > up_to:
			continue
		var previous := SpellDB.previous_rank(int(entry.spells[0]))
		if previous != 0 and not previous in known:
			continue
		for id in entry.spells:
			if not int(id) in known:
				known.append(int(id))
	profile.known_spells = known
	# Weapon skills its class may learn, as from the Weapon Master.
	for entry: Dictionary in SpellDB.trainer_list(SpellDB.WEAPON_TRAINER, profile.race, profile.char_class):
		if int(entry.level) <= profile.level:
			for id in entry.spells:
				for proficiency in SpellDB.proficiencies_of(SpellDB.get_spell(int(id))):
					if not proficiency in profile.proficiencies:
						profile.proficiencies.append(proficiency)
	# Its professions' ranks and recipes, kept up as its spells are.
	BotProfessions.keep_up(profile)
	stats.refresh()


## Where the bot is and how it's doing, for the roster file, so it carries
## on from there next time: zone, position, facing, health, mana, how long
## it's been dead, a Stay order, and the buffs it cast on itself.
func saved_state() -> Dictionary:
	var p := global_position
	# Its buffs, its own and ones the player or other bots put on it, as the
	# player's are saved.
	var auras := combatant.saved_auras()
	return {
		"zone": manager.zone_name_at(p) if manager else AshfordVale.ZONE_NAME, "position": [p.x, p.y, p.z], "facing": facing,
		"health": combatant.health, "mana": combatant.mana, "dead_for": _dead_for,
		"stay": [_stay_at.x, _stay_at.y, _stay_at.z] if command == Command.STAY else [], "auras": auras,
		"item_cooldowns": spells.saved_item_cooldowns(),
		"behavior": behavior, "buffs": buff_choices, "trained_level": trained_level, "role": role,
		"pet": pet.saved_record() if pet and is_instance_valid(pet) else pet_record,
	}


## Puts back a saved state from a zone in the world (anything else starts
## afresh).
func restore_state(state: Dictionary) -> void:
	if manager == null or not manager.has_zone(str(state.get("zone", ""))):
		return
	var at: Array = state.position
	global_position = Vector3(at[0], at[1], at[2])
	facing = float(state.get("facing", 0.0))
	_visual.rotation.y = facing
	combatant.restore_saved_auras(state.get("auras", []))
	spells.restore_item_cooldowns(state.get("item_cooldowns", {}))
	combatant.mana = clampf(float(state.get("mana", combatant.max_mana)), 0.0, combatant.max_mana)
	var health := clampi(int(state.get("health", combatant.max_health)), 0, combatant.max_health)
	if health <= 0:
		combatant.health = 0
		combatant.clear_auras()
		_dead_for = float(state.get("dead_for", 0.0))
		_feedback.show_dead()
	else:
		combatant.health = health
	behavior = str(state.get("behavior", ""))
	role = str(state.get("role", ""))
	var buffs: Variant = state.get("buffs", {})
	buff_choices = buffs if buffs is Dictionary else {}
	trained_level = int(state.get("trained_level", 0))
	if trained_level > 0 or not role.is_empty():
		learn_spells()
	var stay: Array = state.get("stay", [])
	if stay.size() == 3:
		command = Command.STAY
		_stay_at = Vector3(stay[0], stay[1], stay[2])
	# Its pet, back at its side if it was out.
	var saved_pet: Variant = state.get("pet", {})
	if saved_pet is Dictionary and not (saved_pet as Dictionary).is_empty():
		pet_record = saved_pet
		if combatant.is_alive():
			spells.ranged()._summon_saved()


## On its own it trains as it goes; in a party it waits for the player to
## take it to its trainer, and says so.
func _on_leveled_up(_level: int) -> void:
	if not in_party:
		trained_level = 0
	elif trained_level <= 0:
		trained_level = _level_before
	_level_before = profile.level
	learn_spells()
	if in_party and not spells_to_train().is_empty():
		_party_say("I've new spells to learn, take me to my trainer when you can")


## Fresh joins start following; a party put back from the save keeps its
## orders.
func joined_party(fresh := true) -> void:
	in_party = true
	if fresh:
		command = Command.FOLLOW
	_enemy = null
	combatant.attack_target = null
	_has_destination = false
	progression.level_cap = ClassicData.MAX_LEVEL
	# Its usual role may differ in a party (a Spellsword with a shield tanks):
	# talents to match.
	learn_spells()
	stats.refresh()


func left_party() -> void:
	in_party = false
	_ordered_target = null
	_defending = null
	_errand = {}
	# On its own again, it goes and trains.
	if trained_level > 0:
		trained_level = 0
		learn_spells()
	_enemy = null
	combatant.attack_target = null
	progression.level_cap = manager.max_level() if manager else ClassicData.MAX_LEVEL


## Revival, or getting back up after the wait.
func resurrect(health: int, mana: int, raised := true) -> void:
	if combatant.is_alive():
		return
	combatant.health = clampi(health, 1, combatant.max_health)
	combatant.mana = clampf(mana, 0.0, combatant.max_mana)
	_feedback.reset()
	_dead_for = 0.0
	_stay_at = global_position
	revived.emit(raised)


func _on_died() -> void:
	last_death = {
		"killer": _last_attacker, "place": manager.place_at(global_position) if manager else "",
		"time": Time.get_ticks_msec() / 1000.0,
	}
	_dead_for = 0.0
	sitting = false
	_resting = false
	_enemy = null
	_has_destination = false
	professions.forget()


func _physics_process(delta: float) -> void:
	if _visual.rotation.y != facing:
		_visual.rotation.y = facing
	if not combatant.is_alive():
		velocity = Vector3(0.0, 0.0 if is_on_floor() else velocity.y - GRAVITY * delta, 0.0)
		if not _far:
			move_and_slide()
		_dead_for += delta
		if _dead_for >= REVIVE_TIME and _may_get_up():
			# Bots on their own come back at the zone's graveyard, like the
			# player, so they don't rise among whatever killed them.
			if not in_party:
				for enemy in _creatures():
					if is_instance_valid(enemy):
						(enemy as Enemy).forget(combatant)
				var graveyard: Vector3 = manager.graveyard_at(global_position) if manager else AshfordVale.SPAWN
				global_position = graveyard + Vector3(randf_range(-3, 3), 0.5, randf_range(-3, 3))
				velocity = Vector3.ZERO
			resurrect(combatant.max_health / 2, int(combatant.max_mana / 2.0) if combatant.has_mana() else 0, false)
		return
	_think_left -= delta
	if _think_left <= 0.0 and _may_think():
		_think_step = THINK_INTERVAL if _far else _think_wait
		_think()
		var calm := not in_party and not trading and _enemy == null and spells.casting.is_empty()
		_think_wait = FAR_THINK_INTERVAL if _far else CALM_THINK_INTERVAL if calm else THINK_INTERVAL
		_think_left = _think_wait
	if _resting:
		_rest(delta)
	_move(delta)


## Whether there's room for its think in this physics step (THINKS_PER_STEP).
## Far bots have the BotManager's own turns, and party bots never wait.
func _may_think() -> bool:
	if _far or in_party:
		return true
	var step := Engine.get_physics_frames()
	if step != _thinks_step:
		_thinks_step = step
		_thinks = 0
	_thinks += 1
	return _thinks <= THINKS_PER_STEP


## Party bots stay down until the fight is over (or someone raises them).
func _may_get_up() -> bool:
	if not in_party:
		return true
	return not Party.units().any(func(unit: PlayerUnit) -> bool: return unit.combatant.is_alive() and unit.combatant.is_in_combat())


func _think() -> void:
	# Waits where it is while trading, unless something attacks it.
	if trading and not combatant.is_in_combat():
		_has_destination = false
		combatant.attack_target = null
		return
	# Left behind, whatever it was doing: catch up first.
	if in_party and _left_behind():
		_teleport_to(_leader())
		return
	_quest_check_left -= _think_step
	if _quest_check_left <= 0.0:
		_quest_check_left = QUEST_CHECK
		_sell_trash_nearby()
		var questing: bool = manager != null and not in_party and Settings.get_value("bot_quests")
		if questing:
			_drop_unreachable_quests()
		_wanted = quests.wanted_creatures(manager.spawn_entries()) if questing else ([] as Array[int])
		# What the player's quests need is theirs: a random bot doesn't hunt it.
		if questing:
			var players: Dictionary = manager.player_needs().creatures
			_wanted.assign(_wanted.filter(func(entry: int) -> bool: return not players.has(entry)))
		_business = _quest_npc() if questing else null
		_explore = quests.place_to_explore() if questing else ""
		_chest = _nearest_chest() if questing else null
	# Walking into a place explores it, fighting or not.
	if not _explore.is_empty():
		_check_explored()
	_enemy = _choose_enemy()
	if _gave_up_unseen():
		return
	# A bot with Tame Beast and no pet tames one before hunting on.
	if _tame_step():
		return
	if spells.casting.is_empty():
		_use_spells()
	if not spells.casting.is_empty():
		_has_destination = false
		return
	if _enemy:
		_resting = false
		sitting = false
		# A bot with a wand stays back and shoots it, as does one that shoots
		# (ranged weapons have no dead zone).
		var wanding := _shoots_wand()
		var shooting := _shoots_ranged()
		# A Lanternbearer stands back and casts (in melee only out of mana).
		var standing_back := _stands_back()
		if standing_back:
			combatant.attack_target = null
			combatant.stop_shooting()
		elif wanding or shooting:
			combatant.attack_target = null
			if combatant.shoot_target != _enemy and combatant.shot_problem(_enemy).is_empty():
				combatant.start_shooting(_enemy)
		else:
			combatant.stop_shooting()
			combatant.attack_target = _enemy
		var reach := CASTER_RANGE if wanding or standing_back else SHOOT_RANGE if shooting else combatant.melee_range * 0.8
		# (Behind a wall: round to where it can be seen.)
		if combatant.distance_to(_enemy) > reach or not combatant.sees(_enemy):
			_go_to(_enemy.body.global_position)
		else:
			_has_destination = false
		return
	combatant.attack_target = null
	combatant.stop_shooting()
	if not _errand.is_empty() and _do_errand():
		return
	if in_party:
		_party_idle()
	else:
		_solo_idle()


# Choosing what to fight.

## Seconds a bot tries to get to where it can see its enemy before giving up:
## beside its leader if they can see it, else leaving it alone for IGNORE_TIME.
static var UNSEEN_TIME := 12.0
## The same for a party bot whose leader can see it.
static var UNSEEN_TIME_PARTY := 5.0
static var IGNORE_TIME := 60.0
var _unseen := 0
var _unseen_since := 0
## Enemies it couldn't get at (instance ids), and until when it leaves them.
var _ignored: Dictionary = {}


## Gives up on an enemy it hasn't been able to see for too long. Returns
## whether it did.
func _gave_up_unseen() -> bool:
	var now := Time.get_ticks_msec()
	if _enemy == null or _enemy.get_instance_id() != _unseen or combatant.sees(_enemy):
		_unseen = _enemy.get_instance_id() if _enemy else 0
		_unseen_since = now
		return false
	if now - _unseen_since < UNSEEN_TIME_PARTY * 1000.0:
		return false
	var leader := _leader()
	var leader_sees := in_party and leader != null and leader.combatant.sees(_enemy)
	if not leader_sees and now - _unseen_since < UNSEEN_TIME * 1000.0:
		return false
	_unseen_since = now
	if leader_sees:
		if command != Command.FOLLOW or not Settings.get_value("bot_teleport"):
			return false
		var kept := _defending
		_teleport_to(leader)
		_defending = kept
		return true
	# Nobody ordered or attacked by it can be reached: leave it.
	_ignored[_enemy.get_instance_id()] = now + int(IGNORE_TIME * 1000.0)
	var body := _enemy.body as Enemy
	if body and not in_party:
		body.forget(combatant)
	_ordered_target = null
	_defending = null
	_enemy = null
	combatant.attack_target = null
	combatant.stop_shooting()
	_has_destination = false
	return true


func _is_ignored(enemy: Combatant) -> bool:
	var until: int = _ignored.get(enemy.get_instance_id(), 0)
	if until == 0:
		return false
	if Time.get_ticks_msec() < until:
		return true
	_ignored.erase(enemy.get_instance_id())
	return false


## What a party bot told to Defend is fighting: like a defensive pet's target,
## it's whatever last hit its leader or itself while it had nothing else to
## fight, until that's dead or gone home.
var _defending: Combatant


## Its leader or itself was hit: a defending bot turns on the attacker, as a
## defensive pet does (Pet._on_owner_hit).
func _on_group_hit(_amount: int, source: Combatant, _crit: bool) -> void:
	if not in_party or fight_mode() != "Defend" or _defended_enemy() != null:
		return
	if source == null or not is_instance_valid(source) or not source.is_alive() or not source.body is Enemy:
		return
	_defending = source
	_think_left = 0.0


func _defended_enemy() -> Combatant:
	if not is_instance_valid(_defending):
		_defending = null
	if _defending and (not _defending.is_alive() or (_defending.body as Enemy).state == Enemy.State.RETURN):
		_defending = null
	return _defending


func _choose_enemy() -> Combatant:
	if not in_party:
		return _solo_enemy()
	var leader := _leader()
	# Told to attack something: that, until it's dead.
	if _ordered_target and is_instance_valid(_ordered_target) and _ordered_target.is_alive():
		return _ordered_target
	_ordered_target = null
	var mode := fight_mode()
	if leader and not leader.combatant.took_damage.is_connected(_on_group_hit):
		leader.combatant.took_damage.connect(_on_group_hit)
	if mode == "Defend":
		var defended := _defended_enemy()
		if defended and not _near_group(defended, leader, true):
			_defending = null
			return null
		return defended
	_defending = null
	# What the leader is attacking, or has targeted and is fighting.
	if mode == "Assist" and leader and leader.combatant.is_alive():
		var target := leader.combatant.attack_target
		if target == null:
			var picked := leader.targeting.target_combatant()
			var enemy := picked.body as Enemy if picked else null
			if enemy and enemy.state == Enemy.State.CHASE and _fights_group(enemy):
				target = picked
		if target and target.is_alive() and target.distance_to(leader.combatant) <= ASSIST_RANGE:
			return target
	# Creatures attacking the group (Passive only fights back for itself).
	var best: Combatant = null
	for node in _creatures():
		if not is_instance_valid(node):
			continue
		var enemy := node as Enemy
		if enemy.state != Enemy.State.CHASE or not enemy.combatant.is_alive():
			continue
		var attacks_me := enemy.threat.has(combatant)
		if not attacks_me and (mode == "Passive" or not _fights_group(enemy)):
			continue
		if not _near_group(enemy.combatant, leader, attacks_me):
			continue
		if _is_ignored(enemy.combatant):
			continue
		if _enemy == enemy.combatant:
			return _enemy
		if best == null or combatant.distance_to(enemy.combatant) < combatant.distance_to(best):
			best = enemy.combatant
	return best


## Whether a party bot may fight this: within ASSIST_RANGE of its leader, or
## attacking it right beside it. Else it keeps with the group rather than
## running after creatures far off.
func _near_group(enemy: Combatant, leader: PlayerUnit, attacks_me: bool) -> bool:
	if leader == null:
		return true
	if enemy.body.global_position.distance_to(leader.global_position) <= ASSIST_RANGE:
		return true
	return attacks_me and combatant.distance_to(enemy) <= FIGHT_BACK_RANGE


## The roles its class can play.
func roles() -> Array:
	if ClassicData.mod_classes.has(profile.char_class):
		return ClassicData.mod_classes[profile.char_class].roles
	return CLASS_ROLES.get(profile.char_class, ["Damage"])


## The role it plays: the one set, or its class's usual one (Spellswords
## tank with a shield in a party).
func current_role() -> String:
	if role in roles():
		return role
	# A mod's class: the first role its file lists.
	if ClassicData.mod_classes.has(profile.char_class):
		return str(roles()[0]) if not roles().is_empty() else "Damage"
	if profile.char_class == ClassicData.CharClass.SPELLSWORD:
		return "Tank" if in_party and _has_shield_on() else "Damage"
	# Lanternbearers heal a party, and fight on their own.
	if profile.char_class == ClassicData.CharClass.LANTERNBEARER:
		return "Healer" if in_party else "Damage"
	return "Damage"


## Takes up a role ("" for its usual one): its talents are spent again for it.
func set_role(new_role: String) -> void:
	if new_role == role:
		return
	role = new_role
	learn_spells()
	stats.refresh()
	if in_party:
		_party_say({ "Tank": "I'll tank", "Healer": "I'll keep you all alive", "Damage": "I'll go all out on damage" }.get(current_role(), "ok"))


## How hurt someone must be before it heals them: the Bots Heal Below option
## for healers, only emergencies for the rest.
func _heal_below() -> float:
	return heal_threshold() if current_role() == "Healer" else EMERGENCY_HEAL


## How it picks fights: its own setting, or the Party Bots Attack option's.
func fight_mode() -> String:
	if behavior in BEHAVIORS:
		return behavior
	return { "Assist My Target": "Assist", "Passive": "Passive" }.get(Settings.get_value("bot_assist"), "Defend")


## Attack this, whatever its fighting mode, until it's dead.
func order_attack(target: Combatant) -> void:
	_ordered_target = target
	_errand = {}
	_resting = false
	sitting = false
	_think_left = 0.0


## The spells of a buff category it knows.
func buff_options(category: String) -> Array[String]:
	var known: Array[String] = []
	if category == "Thrall":
		if spells.gravecaller()._knows("Bonewarden"):
			known.assign(["Bonewarden", "Skeleton"])
		return known
	if TARGET_CHOICES.has(category):
		if profile.best_rank(TARGET_CHOICES[category].spell) != 0:
			known.assign(TARGET_CHOICES[category].choices)
		return known
	for spell_name: String in CATEGORY_SPELLS.get(category, []):
		if profile.best_rank(spell_name) != 0:
			known.append(spell_name)
	return known


func buff_choice(category: String) -> String:
	return str(buff_choices.get(category, "Auto"))


## Whether a unit has an aura of the spell (any rank), from this bot or anyone.
func _wears(target: Combatant, spell_name: String, mine := false) -> bool:
	for aura in target.auras:
		if aura.spell.SpellName == spell_name and (not mine or aura.caster == combatant):
			return true
	return false


# Errands from the party window: selling at a vendor, training at a trainer.

## Walks to a vendor and sells its junk (or everything in its bag).
func send_to_vendor(npc: Npc, everything: bool) -> void:
	_errand = { "kind": "sell", "npc": npc, "all": everything }
	_ordered_target = null
	_resting = false
	sitting = false
	_think_left = 0.0


## Walks to its class trainer and learns what it's ready for.
func send_to_trainer(npc: Npc) -> void:
	_errand = { "kind": "train", "npc": npc }
	_ordered_target = null
	_resting = false
	sitting = false
	_think_left = 0.0


func errand() -> String:
	return str(_errand.get("kind", ""))


## On its way, or there and done: true while the errand takes its time.
func _do_errand() -> bool:
	var npc: Npc = _errand.get("npc")
	if npc == null or not is_instance_valid(npc):
		_errand = {}
		return false
	if not _reaches(npc):
		_go_to(npc.global_position)
		return true
	_has_destination = false
	_face(npc.global_position)
	var kind: String = _errand.kind
	var everything: bool = _errand.get("all", false)
	_errand = {}
	if kind == "sell":
		var sold := bag.sell_all() if everything else bag.sell_trash_count()
		_party_say("sold %d item%s to %s for %s" % [sold[0], "" if sold[0] == 1 else "s", npc.npc_name, ItemDB.money_text(sold[1])] if sold[0] > 0 else "nothing to sell")
	elif kind == "train":
		_party_say(train())
	return true


func _party_say(text: String) -> void:
	if manager and in_party:
		manager.party_say(self, text)


# Training: party bots learn new spells at their trainer.

## Trainer entries for spells it could know at its level and doesn't: as a
## player's trainer lists them (each rank after the one before).
func spells_to_train() -> Array[Dictionary]:
	var known: Array[int] = profile.known_spells.duplicate()
	var wanted: Array[Dictionary] = []
	var list := SpellDB.class_trainer_list(profile.char_class, profile.race)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.level) < int(b.level))
	for entry: Dictionary in list:
		if int(entry.level) > profile.level:
			continue
		var previous := SpellDB.previous_rank(int(entry.spells[0]))
		if previous != 0 and not previous in known:
			continue
		var new_spell := false
		for id in entry.spells:
			if not int(id) in known:
				known.append(int(id))
				new_spell = true
		if new_spell:
			wanted.append(entry)
	return wanted


func training_cost() -> int:
	var cost := 0
	for entry in spells_to_train():
		cost += int(entry.get("cost", 0))
	return cost


## Learns everything it's ready for, paying from its own money and the
## player's for the rest. Says how it went.
func train() -> String:
	var wanted := spells_to_train()
	if wanted.is_empty():
		return "nothing new for me to learn yet"
	var cost := training_cost()
	if bag.money + GameState.money < cost:
		return "training costs %s, and we've only %s between us" % [ItemDB.money_text(cost), ItemDB.money_text(bag.money + GameState.money)]
	var from_me := mini(bag.money, cost)
	bag.money -= from_me
	if cost > from_me:
		GameState.money -= cost - from_me
		GameState.inventory_changed.emit()
	trained_level = profile.level
	learn_spells()
	Sfx.play_at("level_up", global_position)
	var names: Array[String] = []
	for entry in wanted:
		var spell_name := str(SpellDB.get_spell(int(entry.spells[0])).get("SpellName", ""))
		if not spell_name in names:
			names.append(spell_name)
	var paid := "" if cost == 0 else (" (%s, %s of it yours)" % [ItemDB.money_text(cost), ItemDB.money_text(cost - from_me)] if cost > from_me else " (%s)" % ItemDB.money_text(cost))
	return "learned %s%s" % [", ".join(names), paid]


func _fights_group(enemy: Enemy) -> bool:
	for unit in Party.units():
		if enemy.threat.has(unit.combatant):
			return true
	return false


## On its own: whatever is attacking it, then the creature it's fighting,
## then the nearest creature worth hunting, unless it needs a rest.
func _solo_enemy() -> Combatant:
	var attacker: Combatant = null
	for node in _creatures_near(LEASH_REACH):
		var enemy := node as Enemy
		if enemy.state == Enemy.State.CHASE and enemy.combatant.is_alive() and enemy.threat.has(combatant):
			if attacker == null or combatant.distance_to(enemy.combatant) < combatant.distance_to(attacker):
				attacker = enemy.combatant
	if attacker:
		return _enemy if _enemy and _enemy.is_alive() and (_enemy.body as Enemy).threat.has(combatant) else attacker
	if _enemy and _enemy.is_alive() and _can_hunt(_enemy.body as Enemy, true):
		return _enemy
	if _resting or _needs_rest():
		return null
	# On its way to the player or a quest giver it only fights what attacks it.
	if is_coming() or _quest_business():
		return null
	# Creatures its quests need come first, then anything worth hunting.
	var best: Combatant = null
	var best_wanted := false
	for node in _creatures_near(HUNT_RANGE):
		var enemy := node as Enemy
		if global_position.distance_to(enemy.global_position) > HUNT_RANGE or not _can_hunt(enemy, false):
			continue
		var wanted := enemy.creature_entry in _wanted
		if best_wanted and not wanted:
			continue
		if best == null or (wanted and not best_wanted) or combatant.distance_to(enemy.combatant) < combatant.distance_to(best):
			best = enemy.combatant
			best_wanted = wanted
	return best


## A creature it can take on: alive, near its level, and nobody else's.
func _can_hunt(enemy: Enemy, already_fighting: bool) -> bool:
	if enemy == null or not enemy.combatant.is_alive() or enemy.state == Enemy.State.RETURN:
		return false
	if enemy.tapped_by and is_instance_valid(enemy.tapped_by) and enemy.tapped_by != combatant:
		return false
	if not already_fighting and (enemy.state == Enemy.State.CHASE or _is_ignored(enemy.combatant)):
		return false
	# A random bot leaves creatures the player's quests need to the player
	# (party bots help with them).
	if not already_fighting and not in_party and manager and manager.player_needs().creatures.has(enemy.creature_entry):
		return false
	var level := profile.level
	# Grey creatures are still worth killing for a quest.
	var worth := enemy.level > CombatRules.gray_level(level) or enemy.creature_entry in _wanted
	return enemy.level <= level + HUNT_LEVELS_ABOVE and worth


## The zone's creatures (a list kept by the BotManager, cheaper than asking
## the tree).
func _creatures() -> Array:
	return manager.creatures() if manager else get_tree().get_nodes_in_group("enemies")


## The creatures within about `radius` yards (BotManager.creatures_near).
func _creatures_near(radius: float) -> Array:
	return manager.creatures_near(global_position, radius) if manager else _creatures()


func _leader() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


# Out of combat.

func _needs_rest() -> bool:
	var c := combatant
	if c.is_in_combat():
		return false
	return c.health < c.max_health * REST_HEALTH or (c.has_mana() and c.mana < c.max_mana * REST_MANA)


## Quest givers with something to hand in or take, then the creatures its
## quests need, or else hunting grounds near its level.
func _solo_idle() -> void:
	if _resting:
		return
	if _needs_rest():
		_start_rest()
		return
	if _talk_left > 0.0:
		_talk_left -= _think_step
		return
	if is_coming():
		_come_closer()
		return
	# Herbs, ore and corpses near it, and making things at a forge.
	if professions.step(false):
		return
	if _quest_business():
		var npc := _business
		if npc:
			if _reaches(npc):
				_talk_to(npc)
			else:
				_go_to(npc.global_position)
			return
	if _explore_quest() or _fetch_from_chest():
		return
	_roam_left -= _think_step
	var arrived := not _has_destination or global_position.distance_to(_destination) < 2.0
	if (arrived or _roam_left <= 0.0) and manager:
		_go_to(manager.hunting_spot(profile.level, _wanted, global_position))
		_roam_left = 20.0


## Walks to the place an exploration quest sends it to; well inside it, the
## place is explored. Returns whether it's on its way.
func _explore_quest() -> bool:
	if _explore.is_empty() or manager == null:
		return false
	var place := manager.place_named(_explore)
	if place.is_empty():
		_explore = ""
		return false
	var center: Vector2 = place[1]
	_go_to(Vector3(center.x, manager.ground_height(center.x, center.y), center.y))
	return true


## Inside the place an exploration quest sends it to: explored.
func _check_explored() -> void:
	var place := manager.place_named(_explore) if manager else []
	if place.is_empty() or Vector2(global_position.x, global_position.z).distance_to(place[1]) <= float(place[2]) * 0.6:
		if not place.is_empty():
			quests.explored(_explore)
		_explore = ""


## Walks to a game object holding an item its quests need and takes it.
## Returns whether it's busy with one.
func _fetch_from_chest() -> bool:
	if _chest == null or not is_instance_valid(_chest) or not _chest.is_spawned():
		_chest = null
		return false
	if global_position.distance_to(_chest.global_position) > CHEST_REACH:
		_go_to(_chest.global_position)
		return true
	for item in quests.object_items_needed():
		if _chest.holds(item):
			quests.took_item(item)
			break
	_chest.take_for_bot()
	_chest = _nearest_chest()
	return true


## The nearest game object holding an item its quests still need, within
## CHEST_SEARCH yards, or null.
func _nearest_chest() -> GameObject:
	var needed := quests.object_items_needed()
	# Not ones holding what the player's quests need.
	if manager and not in_party:
		var players: Dictionary = manager.player_needs().items
		needed.assign(needed.filter(func(item: int) -> bool: return not players.has(item)))
	if needed.is_empty():
		return null
	var best: GameObject = null
	var best_distance := CHEST_SEARCH
	for node in get_tree().get_nodes_in_group("game_objects"):
		var chest := node as GameObject
		var distance := global_position.distance_to(chest.global_position)
		if distance >= best_distance or not chest.is_spawned() or not needed.any(func(item: int) -> bool: return chest.holds(item)):
			continue
		if manager and not manager.reachable(global_position, chest.global_position):
			continue
		if distance < best_distance:
			best = chest
			best_distance = distance
	return best


static var CHEST_REACH := 3.0
static var CHEST_SEARCH := 600.0


## Sets off to walk over to the player, to trade.
func come_to_player() -> void:
	_coming_until = Time.get_ticks_msec() / 1000.0 + COME_TIME
	_resting = false
	sitting = false


func is_coming() -> bool:
	return not in_party and Time.get_ticks_msec() / 1000.0 < _coming_until


func _come_closer() -> void:
	var player := _leader()
	if player == null or not player.combatant.is_alive():
		return
	if global_position.distance_to(player.global_position) <= COME_REACH:
		_coming_until = 0.0
		_has_destination = false
		_face(player.global_position)
		arrived.emit()
	else:
		_go_to(player.global_position)


func _quest_business() -> bool:
	return _business != null and not in_party


## Passing a vendor (within VENDOR_REACH), it sells its trash.
func _sell_trash_nearby() -> void:
	if not bag.has_trash() or combatant.is_in_combat():
		return
	for node in get_tree().get_nodes_in_group("npcs"):
		var npc := node as Npc
		if npc.vendor != 0 and global_position.distance_to(npc.global_position) <= VENDOR_REACH:
			bag.sell_trash()
			return


## The nearest quest giver it has business with: one to hand a finished
## quest to, or one with a quest it can take.
func _quest_npc() -> Npc:
	# Who it has business with, from its quests, then the nearest of them.
	var business := _quest_givers()
	if business.is_empty():
		return null
	var best: Npc = null
	for node in get_tree().get_nodes_in_group("npcs"):
		var npc := node as Npc
		if not business.has(npc.npc_id()):
			continue
		if manager and not manager.reachable(global_position, npc.global_position):
			continue
		if best == null or global_position.distance_to(npc.global_position) < global_position.distance_to(best.global_position):
			best = npc
	return best


## Who it has business with, kept until its quests, their progress or its
## level change: working it out goes through every quest in the game.
var _givers: Dictionary = {}
var _givers_for := 0


func _quest_givers() -> Dictionary:
	var now := hash([quests.active, quests.done.size(), profile.level, profile.race])
	if now == _givers_for:
		return _givers
	_givers_for = now
	var business := {}
	for id: int in quests.active:
		if quests.is_complete(id):
			business[QuestDB.get_quest(id).get("ender")] = true
	# With a full log there's nothing to take.
	if quests.active.size() < BotQuests.MAX_ACTIVE:
		for id in BotQuests.open_to(profile.level, profile.race):
			if quests.can_take(id, profile.level, profile.race):
				business[QuestDB.get_quest(id).get("giver")] = true
	_givers = business
	return business


## Gives up quests it can't hand in from here: their ender isn't in this
## world (zones not built, as after moving between unjoined zones) or can't
## be walked to.
func _drop_unreachable_quests() -> void:
	if quests.active.is_empty():
		return
	var enders := {}
	for node in get_tree().get_nodes_in_group("npcs"):
		var npc := node as Npc
		if manager.reachable(global_position, npc.global_position):
			enders[npc.npc_id()] = true
	for id: int in quests.active.keys():
		if not enders.has(str(QuestDB.get_quest(id).get("ender", ""))):
			quests.active.erase(id)


func _has_business(npc_id: String) -> bool:
	for id: int in QuestDB.all_ids():
		var quest := QuestDB.get_quest(id)
		if quest.get("ender") == npc_id and quests.is_complete(id):
			return true
		if quest.get("giver") == npc_id and quests.can_take(id, profile.level, profile.race):
			return true
	return false


## Within NPC_REACH of an NPC. A far bot walks the ground's height and never
## climbs onto floors (the King's Keep's hall stands on a terrace well above
## the ground under it), so for it only the distance across the ground counts.
func _reaches(npc: Npc) -> bool:
	var gap := npc.global_position - global_position
	if _far:
		gap.y = 0.0
	return gap.length() <= NPC_REACH

## Hands in its finished quests for their XP, then takes what's on offer.
func _talk_to(npc: Npc) -> void:
	_has_destination = false
	_face(npc.global_position)
	var npc_id := npc.npc_id()
	for id: int in quests.active.keys():
		if QuestDB.get_quest(id).get("ender") == npc_id and quests.is_complete(id):
			last_quest_done = { "title": str(QuestDB.get_quest(id).title), "time": Time.get_ticks_msec() / 1000.0 }
			progression.add_xp(quests.turn_in(id, profile.level))
			_quest_check_left = 0.0
	for id: int in QuestDB.all_ids():
		if QuestDB.get_quest(id).get("giver") == npc_id and quests.can_take(id, profile.level, profile.race):
			quests.accept(id)
			_quest_check_left = 0.0
	_talk_left = TALK_TIME


func _party_idle() -> void:
	var leader := _leader()
	if leader == null:
		return
	if command == Command.STAY:
		if global_position.distance_to(_stay_at) > 1.0:
			_go_to(_stay_at)
		elif _needs_rest() and not _resting:
			_start_rest()
		return
	# Herbs, ore and corpses near the player while nothing's going on.
	if not leader.combatant.is_in_combat() and professions.step(true):
		return
	var spot := _follow_spot(leader)
	if global_position.distance_to(spot) > 1.5:
		_resting = false
		sitting = false
		_go_to(spot)
	else:
		_has_destination = false
		if _needs_rest() and not _resting and not leader.is_moving():
			_start_rest()


## A place behind the leader, the members fanned out so they don't stack.
func _follow_spot(leader: Player) -> Vector3:
	var distance: float = Settings.get_value("bot_follow_distance")
	var angle := leader.facing + PI + (party_slot - 1.5) * 0.45
	return leader.global_position + Basis(Vector3.UP, angle) * Vector3.FORWARD * distance


## A following bot is left behind when it's out of party-frame range, or
## hasn't got any closer for a few seconds while well back. Bots told to stay
## stay, and nobody teleports to a leader who's dead or in the air.
func _left_behind() -> bool:
	var leader := _leader()
	if leader == null or command != Command.FOLLOW or not Settings.get_value("bot_teleport"):
		_behind_for = 0.0
		return false
	var distance := global_position.distance_to(leader.global_position)
	var closing := distance < _last_leader_distance - 0.5
	_last_leader_distance = distance
	# Fighting isn't falling behind, as long as it's within range.
	var following := _enemy == null and spells.casting.is_empty() and not _resting
	_behind_for = 0.0 if closing or distance <= BEHIND_DISTANCE or not following else _behind_for + _think_step
	if not leader.combatant.is_alive() or not leader.is_on_floor():
		return false
	return distance > TELEPORT_DISTANCE or _behind_for >= BEHIND_TIME


func _teleport_to(leader: Player) -> void:
	_behind_for = 0.0
	_enemy = null
	_defending = null
	combatant.attack_target = null
	sitting = false
	_resting = false
	_route.clear()
	_detour.clear()
	velocity = Vector3.ZERO
	global_position = _follow_spot(leader) + Vector3.UP * 0.5
	_has_destination = false


## Brought beside the leader at once (the party bar's Summon), leaving any
## fight or way it was on, and following again.
func summon_to(leader: Player) -> void:
	_teleport_to(leader)
	command = Command.FOLLOW


func stay() -> void:
	command = Command.STAY
	_stay_at = global_position
	_has_destination = false


func follow() -> void:
	command = Command.FOLLOW


## Sits down to eat and drink now (the party window's Rest), unless fighting.
func rest() -> bool:
	if combatant.is_in_combat() or not combatant.is_alive():
		return false
	_errand = {}
	_start_rest()
	return true


func _start_rest() -> void:
	_has_destination = false
	sitting = true
	_resting = true
	combatant.add_aura(SpellDB.get_spell(FOOD_SPELL), combatant)
	if combatant.has_mana():
		combatant.add_aura(SpellDB.get_spell(DRINK_SPELL), combatant)


func _rest(delta: float) -> void:
	var c := combatant
	if not sitting:
		_resting = false
		return
	_rest_carry += Vector2(c.max_health, c.max_mana if c.has_mana() else 0) * REST_RATE * delta
	var health := int(_rest_carry.x)
	var mana := int(_rest_carry.y)
	_rest_carry -= Vector2(health, mana)
	c.health = mini(c.health + health, c.max_health)
	c.mana = minf(c.mana + mana, c.max_mana)
	var full_mana := not c.has_mana() or c.mana >= c.max_mana * REST_UNTIL
	if c.health >= c.max_health * REST_UNTIL and full_mana:
		sitting = false
		_resting = false


## A Lanternbearer keeps its distance and casts, unless its mana has run out
## (then it swings its mace).
func _stands_back() -> bool:
	return profile.char_class == ClassicData.CharClass.LANTERNBEARER and not _shoots_wand() \
		and combatant.mana >= combatant.max_mana * LANTERN_MELEE_BELOW


## A bot holding a wand fights with it, not in melee.
func _shoots_wand() -> bool:
	return int(combatant.ranged_weapon.get("kind", 0)) == Inventory.WEAPON_SUBCLASS_WAND


func _use_spells() -> void:
	if _use_pet_spells():
		return
	if profile.char_class == ClassicData.CharClass.SPELLSWORD:
		_use_spellsword_spells()
	elif profile.char_class == ClassicData.CharClass.FALCONER:
		_use_falconer_spells()
	elif profile.char_class == ClassicData.CharClass.GRAVECALLER:
		_use_gravecaller_spells()
	elif profile.char_class == ClassicData.CharClass.LANTERNBEARER:
		_use_lanternbearer_spells()
	else:
		_use_generic_spells()


## A bot with a pet: calls it, revives it out of a fight, and sends it at
## its enemy. Returns whether it cast something.
func _use_pet_spells() -> bool:
	var record := spells.ranged().pet_record()
	if record.is_empty():
		return false
	var me := combatant
	var fighting := me.is_in_combat()
	var out := pet != null and is_instance_valid(pet)
	if not out:
		if record.get("dead", false):
			return not fighting and _try("Revive Pet", me)
		return _try("Call Pet", me)
	if not pet.combatant.is_alive():
		return not fighting and _try("Revive Pet", me)
	if _enemy and pet.target != _enemy and combatant.sees(_enemy):
		pet.order_attack(_enemy)
	return false


# Any other class (a mod's): its spells sorted by what they do. Out of a
# fight it keeps its buffs on itself (and its group, for those it can cast
# on others); in one it heals the most hurt below its heal line, puts its
# debuffs on its enemy, then casts its damage spells, else it swings.

## Known spells' names by kind ("heal", "buff", "debuff", "damage"), worked
## out again when what it knows changes.
var _generic_kinds := {}
var _generic_known := -1


func _generic_spells() -> Dictionary:
	if _generic_known == profile.known_spells.size():
		return _generic_kinds
	_generic_known = profile.known_spells.size()
	_generic_kinds = { "heal": [], "buff": [], "debuff": [], "damage": [] }
	for id in profile.known_spells:
		var spell := SpellDB.get_spell(id)
		if spell.is_empty() or SpellDB.is_passive(spell) or SpellDB.is_weapon_skill(id) or SpellDB.is_hidden(spell):
			continue
		var name := str(spell.SpellName)
		var kind := ""
		var target := SpellDB.target_type(spell)
		if SpellDB.has_effect(spell, SpellDB.EFFECT_HEAL):
			kind = "heal"
		elif target == SpellDB.TARGET_ENEMY or target == SpellDB.TARGET_ENEMIES_AROUND:
			var harms := SpellDB.DAMAGE_EFFECTS.any(func(effect: int) -> bool: return SpellDB.has_effect(spell, effect))
			kind = "damage" if harms else "debuff" if SpellDB.has_effect(spell, SpellDB.EFFECT_APPLY_AURA) else ""
		elif SpellDB.has_effect(spell, SpellDB.EFFECT_APPLY_AURA) and SpellDB.duration(spell) > 0.0:
			kind = "buff"
		if kind != "" and not name in _generic_kinds[kind]:
			_generic_kinds[kind].append(name)
	return _generic_kinds


func _use_generic_spells() -> void:
	var me := combatant
	var fighting := me.is_in_combat()
	var kinds := _generic_spells()
	var hurt := _most_hurt(_group_units())
	if hurt != null and hurt.health < hurt.max_health * _heal_below():
		for name: String in kinds.heal:
			if _try(name, hurt):
				return
	if not fighting and not _resting:
		for name: String in kinds.buff:
			var on_others := SpellDB.target_type(SpellDB.get_spell(profile.best_rank(name))) != SpellDB.TARGET_SELF
			for unit in _group_units() if on_others else [self] as Array[PlayerUnit]:
				if unit.combatant.is_alive() and me.distance_to(unit.combatant) <= 30.0 						and _lacks(unit.combatant, name) and _try(name, unit.combatant):
					return
	if _enemy == null:
		return
	for name: String in kinds.debuff:
		if _lacks(_enemy, name, false) and _try(name, _enemy):
			return
	for name: String in kinds.damage:
		if _try(name, _enemy):
			return


## Whether it fights its enemy with its ranged weapon: it knows Auto Shot
## or is a Falconer, and holds one.
func _shoots_ranged() -> bool:
	var shooter := RangedAbilities.AUTO_SHOT in profile.known_spells or profile.char_class == ClassicData.CharClass.FALCONER
	if not shooter or combatant.ranged_weapon.is_empty() or _enemy == null:
		return false
	return combatant.distance_to(_enemy) >= float(combatant.ranged_weapon.get("min_range", 0.0))


## A bot that knows Tame Beast and has no pet tames the nearest beast it can
## (one of its level or below, not fighting): it walks up and holds Tame
## Beast. Returns true while it's busy with that.
func _tame_step() -> bool:
	if profile.best_rank("Tame Beast") == 0:
		return false
	if not spells.ranged().pet_record().is_empty() or combatant.is_in_combat() or (in_party and command == Command.STAY):
		return false
	if _tame_target == null or not is_instance_valid(_tame_target) or not _tame_target.combatant.is_alive() \
			or not _tame_target.visible or _tame_target.state == Enemy.State.RETURN:
		_tame_target = null
		_tame_search_left -= _think_step
		if _tame_search_left > 0.0:
			return false
		_tame_search_left = TAME_EVERY
		var best_distance := TAME_SEARCH
		for node in _creatures_near(TAME_SEARCH):
			var beast := node as Enemy
			if not beast.combatant.is_alive() or not beast.visible or beast.state == Enemy.State.CHASE or beast.level > profile.level:
				continue
			if not PetDB.is_tameable(beast.creature_entry) or (beast.tapped_by != null and beast.tapped_by != combatant):
				continue
			var distance := global_position.distance_to(beast.global_position)
			if distance < best_distance:
				best_distance = distance
				_tame_target = beast
		if _tame_target == null:
			return false
	var target := _tame_target.combatant
	if combatant.distance_to(target) > 18.0:
		_go_to(_tame_target.global_position)
		return true
	_has_destination = false
	_enemy = target
	_face(_tame_target.global_position)
	if _try("Tame Beast", target):
		return true
	_enemy = null
	return false


# Spellsword spells: a tank in Wardweave Form with Warding Edge (with a
# shield in a party, or when told), else a damage dealer in Bladesong Form
# with Flame or Storm Edge; Release when the Resonance is worth it.

## Whether this Spellsword tanks: told to (its Form choice), or holding a
## shield in a party.
func _spellsword_tanks() -> bool:
	var choice := buff_choice("Form")
	if choice == "Wardweave Form":
		return true
	if choice == "Bladesong Form":
		return false
	return current_role() == "Tank" and profile.best_rank("Wardweave Form") != 0


func _use_spellsword_spells() -> void:
	var me := combatant
	var fighting := me.is_in_combat()
	var tank := _spellsword_tanks()
	# The form: the one chosen, or the role's.
	var form_choice := buff_choice("Form")
	var form := "Wardweave Form" if tank else "Bladesong Form"
	if form_choice != "Auto" and form_choice != "None":
		form = form_choice
	var form_id := profile.best_rank(form)
	if form_choice != "None" and form_id != 0 and spells.current_form() != SpellDB.stance_form(SpellDB.get_spell(form_id)) and _try(form, me):
		return
	# The Edge: the one chosen, or Warding for tanks, Storm when crowded,
	# Flame otherwise.
	var crowd := _crowd_near(8.0)
	var edge_choice := buff_choice("Edge")
	var edge := edge_choice
	if edge_choice == "Auto":
		edge = "Flame Edge"
		if tank and profile.best_rank("Warding Edge") != 0:
			edge = "Warding Edge"
		elif crowd < 2 and profile.best_rank("Storm Edge") != 0:
			edge = "Storm Edge"
	if edge_choice != "None" and profile.best_rank(edge) != 0 and _lacks(me, edge, false) and _try(edge, me):
		return
	if fighting and me.health < me.max_health * 0.3 and _try("Last Sigil", me):
		return
	if fighting and tank and me.health < me.max_health * 0.6 and _lacks(me, "Runic Ward") and _try("Runic Ward", me):
		return
	if fighting and me.mana < me.max_mana * SPELLSWORD_SAP_BELOW and _try("Sap Edge", me):
		return
	if _enemy == null:
		return
	var distance := me.distance_to(_enemy)
	# Closing in: tanks throw a blade to pull, others step in; before those
	# are learned, a Spark pulls from range.
	if not fighting and distance > 8.0 and _try("Hurl Blade" if tank else "Phase Step", _enemy):
		return
	if not fighting and distance > 8.0 and distance <= 20.0 and _try("Spark", _enemy):
		return
	# A caster: cut it off, else turn its spell back.
	if _enemy.is_casting and (_try("Severing Sigil", _enemy) or _try("Mirror Guard", me)):
		return
	if distance <= me.melee_range + 1.0 and _has_magic_buff(_enemy) and _try("Spell Shatter", _enemy):
		return
	# Crowded: whirl glyphs round it, and root those coming in.
	if fighting and crowd >= 3 and _try("Glyph Storm", me):
		return
	if fighting and _loose_enemies() + crowd >= 3 and _try("Binding Glyph", _enemy):
		return
	var resonance := me.resonance
	if tank:
		var victim: Combatant = (_enemy.body as Enemy).current_victim() if _enemy.body is Enemy else null
		if in_party and victim != null and victim != me and _try("Mark of Challenge", _enemy):
			return
		if in_party and _loose_enemies() >= 3 and _try("Challenging Glyph", me):
			return
		if _try("Reprisal", _enemy):
			return
		if resonance >= 3 and _try("Release", me):
			return
	else:
		var elite := _enemy.body is Enemy and ((_enemy.body as Enemy).elite or (_enemy.body as Enemy).boss)
		if elite and _try("Arcane Surge", me):
			return
		if resonance >= 5 and _try("Release", me):
			return
	if distance > me.melee_range + 1.0:
		return
	if crowd >= 2 and _try("Arc Cleave", _enemy):
		return
	_try("Arcane Strike", _enemy)


## A Falconer: the falcon sent first and mended after a fight (its own
## Harry, Stoop, Screech and Hood are on autocast), Quarry on elites, the
## crowd shot down with Talon Storm, Hail of Arrows, Spread Shot, Volley and
## traps, casters hushed, those chasing it pinned, snared or leapt away from,
## Stillness when a party's creature turns on it, then Hooded Fury, Signal
## Arrow, Barbed Arrow, Piercing Arrow, Aimed Shot and Steady Shot.
func _use_falconer_spells() -> void:
	var me := combatant
	# Its group's fight counts, though nothing has hit it yet.
	var fighting := me.is_in_combat() or _enemy != null
	var falcon := spells.falconer().falcon()
	if falcon:
		var share := float(falcon.combatant.health) / maxf(falcon.combatant.max_health, 1.0)
		if not fighting and share < FALCON_MEND_BELOW and _try("Mend Feathers", me):
			return
	if _enemy == null:
		return
	var distance := me.distance_to(_enemy)
	var crowd := _crowd_round(_enemy, 8.0)
	if falcon and not falcon.is_hooded() and falcon.target != _enemy and _try("Talons", _enemy):
		return
	var elite := _enemy.body is Enemy and ((_enemy.body as Enemy).elite or (_enemy.body as Enemy).boss)
	if (elite or crowd >= 2) and _lacks(_enemy, "Quarry", false) and _try("Quarry", _enemy):
		return
	if _enemy.is_casting and _try("Hushing Arrow", _enemy):
		return
	# Crowded.
	if crowd >= 3:
		if _try("Talon Storm", _enemy) or (_lacks(me, "Hail of Arrows") and _try("Hail of Arrows", me)) or _try("Spread Shot", _enemy) or _try("Volley", _enemy):
			return
		if _crowd_near(10.0) >= 2 and (_enemy.body as Enemy) and (_enemy.body as Enemy).combatant.creature_type_mask() & 1 and _try("Startle", me):
			return
	if fighting and _crowd_near(6.0) >= 2:
		if _lacks(me, "Lay of the Land") and _try("Lay of the Land", me):
			return
		if _try("Thorn Trap", me) or _try("Smoke Trap", me):
			return
	# Chased and hurt: get away.
	var victim: Combatant = (_enemy.body as Enemy).current_victim() if _enemy.body is Enemy else null
	if victim == me and distance <= me.melee_range + 1.0 and me.health < me.max_health * 0.5:
		if _try("Snare Trap", me) or _try("Wingbeat", me) or _try("Fleet Foot", me):
			return
	if victim == me and in_party and current_role() != "Tank" and _lacks(me, "Stillness") and _try("Stillness", me):
		return
	if victim == me and _lacks(_enemy, "Pinning Shot") and _try("Pinning Shot", _enemy):
		return
	if elite and _try("Hooded Fury", me):
		return
	if falcon and _try("Signal Arrow", _enemy):
		return
	if _lacks(_enemy, "Barbed Arrow", false) and _try("Barbed Arrow", _enemy):
		return
	if crowd >= 2 and _try("Piercing Arrow", _enemy):
		return
	if _try("Aimed Shot", _enemy):
		return
	_try("Steady Shot", _enemy)


# Gravecaller spells: its thrall raised and sent in first, Bone Armor kept
# up; Rot and Wither on its enemy with Grave Bolt between, Grave Dust spent
# on Deathknell or a Corpse Burst among three, Plague Cloud on a crowd; it
# siphons when hurt, taps its health for mana, mends its thrall, hushes
# casters and frightens or binds a second attacker.

func _use_gravecaller_spells() -> void:
	var me := combatant
	var fighting := me.is_in_combat() or _enemy != null
	var grave := spells.gravecaller()
	var thrall := grave.thrall()
	if thrall == null and not fighting and _try("Raise Thrall", me):
		return
	if not fighting and _lacks(me, "Bone Armor") and _try("Bone Armor", me):
		return
	if thrall and thrall.combatant.health < thrall.combatant.max_health * THRALL_MEND_BELOW and _try("Mend Bones", me):
		return
	var tap := me.mana < me.max_mana * GRAVE_TAP_MANA and me.health > me.max_health * GRAVE_TAP_HEALTH
	if _enemy == null:
		if tap:
			_try("Soul Tap", me)
		return
	if thrall and thrall.target != _enemy and me.sees(_enemy):
		thrall.order_attack(_enemy)
	if _enemy.is_casting and _try("Hush of the Grave", _enemy):
		return
	# A second attacker: frightened or bound in bones.
	var second := _second_attacker()
	if second:
		var main := _enemy
		_enemy = second
		var done := _try("Dread Howl", second) or (_lacks(second, "Bone Prison", false) and _try("Bone Prison", second))
		_enemy = main
		if done:
			return
	if me.health < me.max_health * GRAVE_SIPHON_BELOW and (_try("Death Coil", _enemy) or _try("Siphon", _enemy)):
		return
	if tap and _try("Soul Tap", me):
		return
	var elite := _enemy.body is Enemy and ((_enemy.body as Enemy).elite or (_enemy.body as Enemy).boss)
	var crowd := _crowd_round(_enemy, 8.0)
	if (elite or crowd >= 2) and _try("Ossuary", me):
		return
	if crowd >= 3 and (_try("Plague Cloud", _enemy) or (_crowd_near(8.0) >= 2 and _try("Unhallowed Ground", me))):
		return
	if crowd >= 2 and not _lacks(_enemy, "Rot", false) and _try("Pestilence", _enemy):
		return
	if (elite or crowd >= 2) and not _lacks(_enemy, "Rot", false) and _try("Blight", _enemy):
		return
	# Grave Dust: a Corpse Burst among three, else Deathknell at three or more;
	# Soul Harvest when there's little and the dead lie near.
	if me.grave_dust >= 1 and _corpse_crowd(grave) >= 3 and _try("Corpse Burst", me):
		return
	if me.grave_dust >= 3 and _try("Deathknell", _enemy):
		return
	if me.grave_dust <= 1 and elite and _try("Soul Harvest", me):
		return
	if _lacks(_enemy, "Rot", false) and _try("Rot", _enemy):
		return
	if _lacks(_enemy, "Wither", false) and _try("Wither", _enemy):
		return
	var victim: Combatant = (_enemy.body as Enemy).current_victim() if _enemy.body is Enemy else null
	if victim == me and _lacks(_enemy, "Grave Chill", false) and _try("Grave Chill", _enemy):
		return
	if elite and _try("Death Coil", _enemy):
		return
	_try("Grave Bolt", _enemy)


# Lanternbearer spells: a healer by need (Hearthlight, Kindle, Mending Glow,
# Light of Dawn when it has the Kindling), wards on the tank, Purge, Snuff,
# Rekindle; Shroud of Embers, Beacon and Gloamward kept up. In the Damage
# role (and on its own) Candlemark, Searing Gaze, Ember Bolt, Dawnfire at
# full Kindling and Flare among three.

func _use_lanternbearer_spells() -> void:
	var me := combatant
	var fighting := me.is_in_combat() or _enemy != null
	var healer := current_role() == "Healer"
	var group := _group_units()
	var tank := _party_tank()
	# The dead first, out of a fight.
	if not fighting:
		for unit in group:
			if not unit.combatant.is_alive() and unit is Bot and _try("Rekindle", unit.combatant):
				return
	# Healing, most hurt first.
	var hurt := _most_hurt(group)
	var heal_below := LANTERN_KINDLE_BELOW if healer else _heal_below()
	var below_dawn := 0
	for unit in group:
		var c := unit.combatant
		if c.is_alive() and me.distance_to(c) <= 30.0 and c.health < c.max_health * LANTERN_DAWN_BELOW:
			below_dawn += 1
	if below_dawn >= 2 and me.kindling >= 3 and _try("Light of Dawn", me):
		return
	if hurt:
		var share := float(hurt.health) / hurt.max_health
		var spend := hurt == tank and share < LANTERN_SPEND_BELOW
		if spend and _lacks(hurt, "Lantern Ward") and _try("Lantern Ward", hurt):
			return
		if healer and hurt == tank and share < LANTERN_GLOW_BELOW and (spend or me.kindling == 0) and not me.is_casting and _try("Mending Glow", hurt):
			return
		if share < heal_below and _try("Kindle", hurt):
			return
		if (healer or share < heal_below) and share < LANTERN_HEARTH_BELOW and _lacks(hurt, "Hearthlight") and _try("Hearthlight", hurt):
			return
	# Cleansing.
	for unit in group:
		if unit.combatant.is_alive() and _has_harm(unit.combatant) and _try("Purge", unit.combatant):
			return
	# A ward on the tank before and through a fight.
	if healer and tank and tank.is_alive() and tank.health < tank.max_health and _lacks(tank, "Lantern Ward") and me.kindling == 0 and _try("Lantern Ward", tank):
		return
	# Buffs, out of a fight.
	if not fighting:
		if _lacks(me, "Gloamward", false) and _try("Gloamward", me):
			return
		var shroud_on := _choice_target("Shroud", tank)
		if shroud_on and _lacks(shroud_on, "Shroud of Embers") and _try("Shroud of Embers", shroud_on):
			return
		var beacon_on := _choice_target("Beacon", tank)
		if beacon_on and beacon_on != me and _lacks(beacon_on, "Beacon", false) and _try("Beacon", beacon_on):
			return
		if me.mana < me.max_mana * REST_MANA and in_party and _try("Lantern's Rest", me):
			return
		if me.mana < me.max_mana * LANTERN_HOPE_BELOW and me.kindling >= 3 and _try("Kindle Hope", me):
			return
		return
	if me.mana < me.max_mana * LANTERN_HOPE_BELOW and me.kindling >= 3 and _try("Kindle Hope", me):
		return
	if tank and tank.health < tank.max_health * EMERGENCY_HEAL and _try("Last Light", tank):
		return
	if group.size() >= 3 and _crowd_near(15.0) >= 2 and _try("Hearthstone Lantern", me):
		return
	if _enemy == null:
		return
	if _enemy.is_casting and _try("Snuff", _enemy):
		return
	var elite := _enemy.body is Enemy and ((_enemy.body as Enemy).elite or (_enemy.body as Enemy).boss)
	if in_party and group.size() >= 3 and (elite or _crowd_near(15.0) >= 3) and _try("Pilgrim's Pace", me):
		pass
	# A healer saves its mana for heals, and fights only when the party is well.
	if healer and (hurt != null or me.mana < me.max_mana * 0.5):
		return
	if (elite or _crowd_near(15.0) >= 3) and _try("Daybreak", me):
		return
	if _crowd_near(10.0) >= 3 and me.kindling >= 3 and _try("Flare", me):
		return
	if me.kindling >= 5 and _try("Dawnfire", _enemy):
		return
	if _lacks(_enemy, "Candlemark", false) and _try("Candlemark", _enemy):
		return
	if _lacks(_enemy, "Searing Gaze", false) and _try("Searing Gaze", _enemy):
		return
	_try("Ember Bolt", _enemy)


## The party's tank: a bot playing the role, else the player leading it,
## else this bot itself.
func _party_tank() -> Combatant:
	if not in_party:
		return combatant
	for unit in Party.units():
		if unit is Bot and (unit as Bot).current_role() == "Tank" and unit.combatant.is_alive():
			return unit.combatant
	var leader := _leader()
	return leader.combatant if leader else combatant


## Who a target category (Bot.TARGET_CHOICES) puts its spell on: the tank,
## itself, or no one.
func _choice_target(category: String, tank: Combatant) -> Combatant:
	match buff_choice(category):
		"None":
			return null
		"On Me":
			return combatant
	return tank


## Whether a friend carries a magic effect or disease from a creature.
func _has_harm(target: Combatant) -> bool:
	for aura in target.auras:
		var caster: Combatant = aura.caster if is_instance_valid(aura.caster) else null
		if (caster == null or not caster.is_player) and int(aura.spell.get("Dispel", 0)) in [1, 3]:
			return true
	return false


## Another creature on this bot besides its enemy, or null.
func _second_attacker() -> Combatant:
	for node in _creatures_near(10.0):
		var enemy := node as Enemy
		if enemy.combatant != _enemy and enemy.combatant.is_alive() and enemy.state == Enemy.State.CHASE and enemy.current_victim() == combatant:
			return enemy.combatant
	return null


## Living enemies round the corpse Corpse Burst would burst.
func _corpse_crowd(grave: GravecallerAbilities) -> int:
	var corpse := grave._corpse_for(null)
	if corpse == null:
		return 0
	var count := 0
	for node in _creatures_near(40.0):
		var enemy := node as Enemy
		if enemy.combatant.is_alive() and enemy.state == Enemy.State.CHASE and enemy.global_position.distance_to(corpse.global_position) <= 8.0:
			count += 1
	return count


## Living enemies fighting within a radius of a target.
func _crowd_round(target: Combatant, radius: float) -> int:
	var count := 0
	var at := target.body.global_position
	for node in _creatures_near(30.0):
		var enemy := node as Enemy
		if enemy.combatant.is_alive() and enemy.state == Enemy.State.CHASE and at.distance_to(enemy.global_position) <= radius:
			count += 1
	return count


## Whether an enemy holds a magic buff of its own that a dispel can strike
## away (SpellCaster._dispellable's rule for enemies).
func _has_magic_buff(target: Combatant) -> bool:
	for aura in target.auras:
		if aura.caster == target and int(aura.spell.get("Dispel", 0)) == SpellDB.DISPEL_MAGIC:
			return true
	return false


## Living enemies fighting within a radius of the bot.
func _crowd_near(radius: float) -> int:
	var count := 0
	for node in _creatures_near(radius):
		var enemy := node as Enemy
		if enemy.combatant.is_alive() and enemy.state == Enemy.State.CHASE and global_position.distance_to(enemy.global_position) <= radius:
			count += 1
	return count


## Enemies fighting the party that aren't on this bot.
func _loose_enemies() -> int:
	var count := 0
	for node in _creatures_near(15.0):
		var enemy := node as Enemy
		if enemy.combatant.is_alive() and enemy.state == Enemy.State.CHASE and enemy.current_victim() != combatant and _fights_group(enemy):
			count += 1
	return count


## Whether a target lacks a spell's aura (from anyone, or only from this bot),
## or has it with under BUFF_REFRESH seconds left.
func _lacks(target: Combatant, spell_name: String, anyone := true) -> bool:
	for aura in target.auras:
		if aura.spell.SpellName == spell_name and (anyone or aura.caster == combatant):
			return aura.remaining >= 0.0 and aura.remaining < minf(BUFF_REFRESH, aura.duration * 0.25)
	return true


func _has_shield_on() -> bool:
	var off: Dictionary = profile.equipment.get(Inventory.Slot.OFF_HAND, {})
	if off.is_empty():
		return false
	var item := ItemDB.get_item(off.id)
	return int(item["class"]) == ItemDB.ITEM_CLASS_ARMOR and int(item.subclass) == Inventory.ARMOR_SUBCLASS_SHIELD


## The share of health below which a bot heals someone: the "Bots Heal
## Below" option. Every class's healing reads it.
static func heal_threshold() -> float:
	return Settings.get_value("bot_heal_threshold")


## The group it looks after: the party, or itself.
func _group_units() -> Array[PlayerUnit]:
	if in_party:
		return Party.units()
	var only: Array[PlayerUnit] = [self]
	return only


## The living unit with the lowest share of health, within healing reach.
func _most_hurt(group: Array[PlayerUnit]) -> Combatant:
	var worst: Combatant = null
	for unit in group:
		var c := unit.combatant
		if not c.is_alive() or combatant.distance_to(c) > 40.0 or c.health >= c.max_health:
			continue
		if worst == null or float(c.health) / c.max_health < float(worst.health) / worst.max_health:
			worst = c
	return worst


## Casts the best known rank of a spell at a target, if nothing stops it.
func _try(spell_name: String, target: Combatant) -> bool:
	var id := profile.best_rank(spell_name)
	if id == 0:
		return false
	var spell := SpellDB.get_spell(id)
	if SpellDB.target_type(spell) == SpellDB.TARGET_ENEMY:
		if target != _enemy:
			return false
	else:
		_friend = target
	if not target.is_alive() and not SpellCaster.is_resurrection(spell):
		return false
	# A spell with a cast time is checked as it stands still for it (it stops
	# to cast; walking was never the reason not to).
	var walking := Vector2(velocity.x, velocity.z)
	velocity.x = 0.0
	velocity.z = 0.0
	if not spells.problem(id).is_empty():
		velocity.x = walking.x
		velocity.z = walking.y
		return false
	_has_destination = false
	spells.cast(id)
	return true


# Moving.

## Works its way out again from where it stands, to where it was going.
func _find_way_again() -> void:
	if _has_destination and manager:
		_route = manager.route(global_position, _destination)
		_leg_start = global_position


## Heads for a point, by way of any gate in between. The route is worked
## out again only when the point moves a few yards (a creature or the leader
## moving), so the bot keeps going through the gate it chose.
func _go_to(point: Vector3) -> void:
	# Somewhere else entirely: the detour round the last obstacle is no use.
	if _has_destination and point.distance_to(_destination) > 15.0:
		_detour.clear()
	# Also when it's been moved off its way (raised at a graveyard, summoned).
	var off_route := not _route.is_empty() and global_position.distance_to(_route[0]) > _leg_start.distance_to(_route[0]) + 20.0
	if not _has_destination or _route.is_empty() or off_route or point.distance_to(_destination) > 3.0:
		_route = manager.route(global_position, point) if manager else ([point] as Array[Vector3])
		_leg_start = global_position
	else:
		_route[-1] = point
	_destination = point
	_has_destination = true


func _move(delta: float) -> void:
	var direction := Vector3.ZERO
	# How far the waypoint is, so a long far step stops on it, not past it.
	var to_waypoint := INF
	if not _detour.is_empty() and (not _has_destination or Time.get_ticks_msec() / 1000.0 > _detour_until):
		_detour.clear()
	if _has_destination and not sitting and spells.casting.is_empty() and not combatant.is_stunned() and not combatant.is_rooted():
		# Round an obstacle first, a waypoint at a time.
		while not _detour.is_empty() and Vector2(_detour[0].x - global_position.x, _detour[0].z - global_position.z).length() < 0.6:
			_detour.pop_front()
		var waypoint := _detour[0] if not _detour.is_empty() else _route[0] if not _route.is_empty() else _destination
		var offset := waypoint - global_position
		offset.y = 0.0
		to_waypoint = offset.length()
		if not _detour.is_empty():
			direction = offset.normalized()
		elif offset.length() > (0.3 if _route.size() <= 1 else 1.0):
			direction = offset.normalized()
		elif _route.size() > 1:
			_leg_start = _route.pop_front()
		else:
			_has_destination = false
	if direction != Vector3.ZERO and _sidestep_left > 0.0:
		_sidestep_left -= delta
		direction = (direction + Basis(Vector3.UP, PI / 2.0) * direction * _sidestep_side).normalized()
	# Faces what it swings at or shoots, else, standing, the enemy it's
	# about to cast at (shots and spells need it in front).
	var target := combatant.attack_target
	if target == null:
		target = combatant.shoot_target
	if target == null and direction == Vector3.ZERO:
		target = _enemy
	if target and is_instance_valid(target) and target.is_alive():
		_face(target.body.global_position)
	elif direction != Vector3.ZERO:
		_face(global_position + direction)
	if _far:
		# Far from the player: along the ground, no collision.
		velocity = Vector3.ZERO
		_stuck_for = 0.0
		var step := global_position + direction * minf(RUN_SPEED * combatant.speed_multiplier() * delta, to_waypoint)
		global_position = Vector3(step.x, manager.ground_height(step.x, step.z, global_position.y), step.z)
		return
	# Standing still on the ground: nothing to move, so no collision work.
	if direction == Vector3.ZERO and is_on_floor() and velocity.y <= 0.0:
		velocity = Vector3.ZERO
		_stuck_for = 0.0
		return
	if is_on_floor():
		# Slows (Chilled) and speed-ups change how fast it runs.
		velocity.x = direction.x * RUN_SPEED * combatant.speed_multiplier()
		velocity.z = direction.z * RUN_SPEED * combatant.speed_multiplier()
	else:
		velocity.y -= GRAVITY * delta
		if combatant.has_aura_type(SpellDB.AURA_FEATHER_FALL):
			velocity.y = maxf(velocity.y, -FEATHER_FALL_SPEED)
	var before := global_position
	slide_stepping(self, delta)
	if direction == Vector3.ZERO or not is_on_floor():
		_stuck_for = 0.0
		return
	var moved := Vector2(global_position.x - before.x, global_position.z - before.z).length()
	_stuck_for = _stuck_for + delta if moved < RUN_SPEED * combatant.speed_multiplier() * delta * 0.3 else 0.0
	if _stuck_for > STUCK_TIME:
		_stuck_for = 0.0
		# Find a way round what's in the way; failing that (a lip in the
		# ground, another unit), hop and sidestep.
		var goal := _route[0] if not _route.is_empty() else _destination
		# Indoors with its way leading through the wall: out by the door.
		var now := Time.get_ticks_msec() / 1000.0
		if manager and now > _door_again and manager.misses_door(global_position, goal):
			_door_again = now + DOOR_AGAIN
			_detour.clear()
			_find_way_again()
			return
		var way: Array[Vector3] = manager.paths.detour(get_instance_id(), global_position, goal) if manager else ([] as Array[Vector3])
		if way.is_empty() and manager and manager.paths.busy():
			# Still being worked out, or another bot's is: ask again next step.
			_stuck_for = STUCK_TIME
			return
		if way.size() > 0 and (_detour.is_empty() or way[0].distance_to(_detour[0]) > 0.5):
			_detour = way
			_detour_until = Time.get_ticks_msec() / 1000.0 + DETOUR_TIME
		else:
			_detour.clear()
			velocity.y = JUMP_SPEED
			_sidestep_left = SIDESTEP_TIME
			_sidestep_side = [-1.0, 1.0].pick_random()


func _face(point: Vector3) -> void:
	var offset := point - global_position
	if Vector2(offset.x, offset.z).length() > 0.01:
		facing = atan2(-offset.x, -offset.z)
