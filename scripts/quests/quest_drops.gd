class_name QuestDrops
extends RefCounted
## Unlike classic, a quest's item drops from every creature like the ones
## that carry it, not only from the kinds the loot tables name: of the same
## faction and creature type, within KIN_LEVELS levels of one that drops it,
## and spawned within KIN_RANGE yards of where that one spawns (the brigands
## of one camp all carry its bandanas). Enemy._on_died adds them to the
## player's loot; bots count them for their own quests (BotQuests.on_kill).

## How near a spawn of a creature that drops the item one must spawn to
## carry it too, in yards.
static var KIN_RANGE := 80.0
## How many levels apart the two may be (between their level ranges).
static var KIN_LEVELS := 2

## Worked out once a creature (by its node) and item: id:item -> bool.
static var _known: Dictionary = {}


## The items the player's quests still need that this creature carries as
## kin of one that drops them (its own loot table doesn't hold them).
static func kin_items(enemy: Enemy) -> Array[int]:
	var items: Array[int] = []
	for id: int in GameState.quests:
		var quest := QuestDB.get_quest(id)
		var needs: Array = quest.items.duplicate()
		needs.append_array(quest.get("sources", []))
		for need: Array in needs:
			var item := int(need[0])
			if not item in items and QuestLog.needs_item(item) and kin_drops(enemy, item):
				items.append(item)
	return items


## Whether the creature carries the item as kin of one that drops it (false
## when its own loot table holds it: that rolls as it is).
static func kin_drops(enemy: Enemy, item: int) -> bool:
	var key := "%d:%d" % [enemy.get_instance_id(), item]
	if not _known.has(key):
		_known[key] = _work_out(enemy, item)
	return _known[key]


static func _work_out(enemy: Enemy, item: int) -> bool:
	var own := Enemy.creature_data(enemy.creature_entry)
	if own.is_empty() or LootTable.drop_chance(int(own.get("LootId", 0)), item) > 0.0 or World.current == null:
		return false
	var home := Vector2(enemy._home.x, enemy._home.z)
	var checked := {}
	for spawn: Array in World.current.spawns():
		var entry := int(spawn[0])
		if entry == enemy.creature_entry or Vector2(spawn[1]).distance_to(home) > KIN_RANGE + float(spawn[2]):
			continue
		if not checked.has(entry):
			checked[entry] = _kin(own, Enemy.creature_data(entry), item)
		if checked[entry]:
			return true
	return false


## Whether `other` drops the item and is kin to `own`.
static func _kin(own: Dictionary, other: Dictionary, item: int) -> bool:
	if other.is_empty() or LootTable.drop_chance(int(other.get("LootId", 0)), item) <= 0.0:
		return false
	if int(other.get("Faction", -1)) != int(own.get("Faction", -2)) or int(other.get("CreatureType", -1)) != int(own.get("CreatureType", -2)):
		return false
	# The level ranges no further apart than KIN_LEVELS.
	var gap := maxi(int(own.MinLevel) - int(other.MaxLevel), int(other.MinLevel) - int(own.MaxLevel))
	return gap <= KIN_LEVELS
