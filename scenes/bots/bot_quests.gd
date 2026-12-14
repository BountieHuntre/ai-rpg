class_name BotQuests
extends RefCounted
## A playerbot's quest log: the same quests and classic rules as the player's
## (QuestLog), kept apart. Kill objectives count the bot's own kills; item
## objectives roll the creature's classic drop chance for the item, since bots
## don't loot. Saved in the bot's roster entry.

## Bots keep a short log so they finish what they take.
static var MAX_ACTIVE := 3

## Quest id -> { "kills": [count per kill objective], "items": [count per item objective] }.
var active: Dictionary = {}
var done: Array[int] = []


## The quests bots of a level and race may ever take (can_take checks what a
## bot's own log says besides), worked out once for each.
static var _open_to: Dictionary = {}


static func open_to(level: int, race: int) -> Array[int]:
	var key := Vector2i(level, race)
	if not _open_to.has(key):
		var ids: Array[int] = []
		for id: int in QuestDB.all_ids():
			var quest := QuestDB.get_quest(id)
			if int(quest.min_level) <= level and QuestDB.bots_can_do(quest) and (race <= 0 or QuestDB.race_allowed(quest, race)):
				ids.append(id)
		_open_to[key] = ids
	return _open_to[key]


func can_take(id: int, level: int, race := 0) -> bool:
	var quest := QuestDB.get_quest(id)
	if quest.is_empty() or id in done or active.has(id) or active.size() >= MAX_ACTIVE:
		return false
	if race > 0 and not QuestDB.race_allowed(quest, race):
		return false
	if not QuestDB.bots_can_do(quest):
		return false
	# Grey quests are taken too: they open the chains behind them.
	if int(quest.min_level) > level:
		return false
	# A negative PrevQuestId is a quest to have underway (QuestLog.can_take).
	var prev := int(quest.prev)
	if prev < 0:
		return active.has(-prev)
	return prev == 0 or prev in done


func accept(id: int) -> void:
	var quest := QuestDB.get_quest(id)
	var kills := []
	kills.resize(quest.kills.size())
	kills.fill(0)
	var items := []
	items.resize(quest.items.size())
	items.fill(0)
	# What the giver hands over to deliver (a letter, a pie) is had already.
	for i in quest.items.size():
		if int(quest.items[i][0]) == int(quest.get("source_item", 0)):
			items[i] = int(quest.items[i][1])
	active[id] = { "kills": kills, "items": items }
	if not QuestLog.explore_place(id).is_empty():
		active[id].explored = false


func is_complete(id: int) -> bool:
	if not active.has(id):
		return false
	var quest := QuestDB.get_quest(id)
	var progress: Dictionary = active[id]
	for i in quest.kills.size():
		if int(progress.kills[i]) < int(quest.kills[i][1]):
			return false
	for i in quest.items.size():
		if int(progress.items[i]) < int(quest.items[i][1]):
			return false
	return progress.get("explored", true)


## The place an exploration quest underway still sends it to, or "".
func place_to_explore() -> String:
	for id: int in active:
		if not active[id].get("explored", true):
			return QuestLog.explore_place(id)
	return ""


## It walked into a place: exploration quests sending it there are done.
func explored(place: String) -> void:
	for id: int in active:
		if QuestLog.explore_place(id) == place:
			active[id].explored = true


## Items its quests still need that game objects hold (Bundles of Wood).
func object_items_needed() -> Array[int]:
	var items: Array[int] = []
	for id: int in active:
		var quest := QuestDB.get_quest(id)
		for i in quest.items.size():
			if int(active[id].items[i]) < int(quest.items[i][1]):
				items.append(int(quest.items[i][0]))
	return items


## It took an item from a game object.
func took_item(item_id: int) -> void:
	for id: int in active:
		var quest := QuestDB.get_quest(id)
		for i in quest.items.size():
			if int(quest.items[i][0]) == item_id and int(active[id].items[i]) < int(quest.items[i][1]):
				active[id].items[i] = int(active[id].items[i]) + 1
				return


## The first finished quest, or 0.
func finished() -> int:
	for id: int in active:
		if is_complete(id):
			return id
	return 0


## Turns a quest in and returns its classic XP for the bot's level.
func turn_in(id: int, level: int) -> int:
	active.erase(id)
	done.append(id)
	return QuestDB.xp_value(QuestDB.get_quest(id), level)


## Kill credit and quest drops for a creature the bot killed.
## Quest items always drop for it, as for the player (LootTable), from the
## creature's own loot or as kin of those that carry them (QuestDrops).
func on_kill(creature_entry: int, enemy: Enemy = null) -> void:
	var loot_id := int(Enemy.creature_data(creature_entry).get("LootId", 0))
	for id: int in active:
		var quest := QuestDB.get_quest(id)
		var progress: Dictionary = active[id]
		for i in quest.kills.size():
			if int(quest.kills[i][0]) == creature_entry:
				progress.kills[i] = mini(int(progress.kills[i]) + 1, int(quest.kills[i][1]))
		for i in quest.items.size():
			var item := int(quest.items[i][0])
			if int(progress.items[i]) < int(quest.items[i][1]) and (LootTable.drop_chance(loot_id, item) > 0.0 or (enemy != null and QuestDrops.kin_drops(enemy, item))):
				progress.items[i] = int(progress.items[i]) + 1


## Items that start a quest when used (item_template.startquest): a bot
## that finds one on its kill takes its quest at once, as a player would by
## reading it, when it may (The Coin Collection Ledger, leading to Manhunt).
## The chance is the creature's classic drop chance, as for quest items.
## Returns the quest taken, or 0.
func on_kill_starters(creature_entry: int, level: int, race: int) -> int:
	var loot_id := int(Enemy.creature_data(creature_entry).get("LootId", 0))
	if loot_id <= 0:
		return 0
	for item: int in starter_items():
		var quest := QuestLog.quest_from_item(item)
		if not can_take(quest, level, race):
			continue
		if randf() * 100.0 < LootTable.drop_chance(loot_id, item):
			accept(quest)
			return quest
	return 0


## Every item that starts a quest, found once.
static var _starters: Array[int] = []
static var _starters_found := false


static func starter_items() -> Array[int]:
	if not _starters_found:
		_starters_found = true
		for id: Variant in ItemDB.all_ids():
			if QuestLog.quest_from_item(int(id)) > 0:
				_starters.append(int(id))
	return _starters


## Creature entries the active quests still need: to kill, or that drop a
## wanted item.
func wanted_creatures(spawn_entries: Array) -> Array[int]:
	var wanted: Array[int] = []
	for id: int in active:
		var quest := QuestDB.get_quest(id)
		var progress: Dictionary = active[id]
		for i in quest.kills.size():
			if int(progress.kills[i]) < int(quest.kills[i][1]) and not int(quest.kills[i][0]) in wanted:
				wanted.append(int(quest.kills[i][0]))
		for i in quest.items.size():
			if int(progress.items[i]) >= int(quest.items[i][1]):
				continue
			for entry: int in droppers(int(quest.items[i][0]), spawn_entries):
				if not entry in wanted:
					wanted.append(entry)
	return wanted


## The creatures, of those spawned in the world, that can drop an item
## (worked out once per item: the loot tables don't change).
static var _droppers: Dictionary = {}


static func droppers(item_id: int, spawn_entries: Array) -> Array:
	if not _droppers.has(item_id):
		var entries := []
		for entry: int in spawn_entries:
			var loot_id := int(Enemy.creature_data(entry).get("LootId", 0))
			if LootTable.drop_chance(loot_id, item_id) > 0.0:
				entries.append(entry)
		_droppers[item_id] = entries
	return _droppers[item_id]


## How far along a quest is, 0 to 1, over all its objectives.
func progress(id: int) -> float:
	if not active.has(id):
		return 0.0
	var quest := QuestDB.get_quest(id)
	var have := 0
	var need := 0
	for i in quest.kills.size():
		need += int(quest.kills[i][1])
		have += mini(int(active[id].kills[i]), int(quest.kills[i][1]))
	for i in quest.items.size():
		need += int(quest.items[i][1])
		have += mini(int(active[id].items[i]), int(quest.items[i][1]))
	return 1.0 if need == 0 else float(have) / need


## Item ids its quests still need and it has none of yet.
func items_needed() -> Array[int]:
	var items: Array[int] = []
	for id: int in active:
		var quest := QuestDB.get_quest(id)
		for i in quest.items.size():
			if int(active[id].items[i]) == 0:
				items.append(int(quest.items[i][0]))
	return items


## What it's on, for its tooltip: the first quest's title, or "".
func current_title() -> String:
	for id: int in active:
		return str(QuestDB.get_quest(id).get("title", ""))
	return ""


func to_dict() -> Dictionary:
	var saved := {}
	for id: int in active:
		saved[str(id)] = active[id]
	return { "active": saved, "done": done }


static func from_dict(data: Dictionary) -> BotQuests:
	var quests := BotQuests.new()
	var saved: Dictionary = data.get("active", {})
	for key: String in saved:
		if QuestDB.get_quest(int(key)).is_empty():
			continue
		quests.active[int(key)] = {
			"kills": saved[key].get("kills", []).map(func(n: Variant) -> int: return int(n)),
			"items": saved[key].get("items", []).map(func(n: Variant) -> int: return int(n)),
		}
		if saved[key].has("explored"):
			quests.active[int(key)].explored = bool(saved[key].explored)
	quests.done.assign(data.get("done", []).map(func(id: Variant) -> int: return int(id)))
	return quests
