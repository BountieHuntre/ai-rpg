class_name BotRewards
extends RefCounted
## Quest rewards for the bots in the player's party (unlike classic, where
## only the one turning in is rewarded): when the player turns a quest in,
## each party bot gets its own copy of the fixed rewards it can use, and of
## the choices the one that suits it (gear by its build's stat weights and
## the armour and weapons it can use, BestGear; mana drinks only for those
## with mana). Gear that beats what it wears is put on (BotGear), the rest
## goes in its bag. Party.share_quest_rewards gives them.

## Effects and auras that give mana (a mana potion, a drink): of no use to a
## unit without mana.
const AURA_OBS_MOD_MANA := 21
const AURA_MOD_POWER_REGEN := 85
## What a consumable is worth to a bot when picking among a quest's choices:
## more than nothing, so a choice it can use wins over one it can't.
static var CONSUMABLE_VALUE := 10.0


## The index of the choice that suits the bot best, or -1 for none.
static func pick(choices: Array, who: CharacterProfile) -> int:
	var best := -1
	var best_value := -INF
	for i in choices.size():
		var id := int(choices[i][0])
		var value := worth(id, who)
		# Nothing it can use: the one that sells for most.
		if value <= 0.0:
			value = -1.0 / (1.0 + float(ItemDB.get_item(id).get("SellPrice", 0)))
		if value > best_value:
			best_value = value
			best = i
	return best


## What an item is worth to the character: 0 if it can't use it.
static func worth(id: int, who: CharacterProfile) -> float:
	var item := ItemDB.get_item(id)
	if item.is_empty() or not suits(id, who):
		return 0.0
	if Inventory.SLOTS_FOR_TYPE.has(int(item.get("InventoryType", 0))):
		# A little over nothing, so wearable gear with no stats still counts.
		return BestGear.score(item, BestGear.spec(who)) + 0.5
	return CONSUMABLE_VALUE


## Whether the character could use the item: gear its class and
## proficiencies allow (whatever its level, as it grows into it), and
## anything else but mana for those without mana.
static func suits(id: int, who: CharacterProfile) -> bool:
	var item := ItemDB.get_item(id)
	if item.is_empty():
		return false
	if Inventory.SLOTS_FOR_TYPE.has(int(item.get("InventoryType", 0))):
		var class_mask := int(item.get("AllowableClass", -1))
		if class_mask > 0 and (class_mask & (1 << (who.char_class - 1))) == 0:
			return false
		var item_class := int(item["class"])
		var subclass := int(item.subclass)
		if item_class == ItemDB.ITEM_CLASS_WEAPON or (item_class == ItemDB.ITEM_CLASS_ARMOR and subclass != Inventory.ARMOR_SUBCLASS_MISC):
			return "%d:%d" % [item_class, subclass] in who.proficiencies
		return true
	if gives_mana(item):
		return ClassicData.base_mana(who.char_class, who.level) > 0
	return true


## Whether the item's use gives mana (a potion or a drink).
static func gives_mana(item: Dictionary) -> bool:
	var spell := SpellDB.get_spell(int(item.get("spellid_1", 0)))
	if spell.is_empty():
		return false
	for i in range(1, 4):
		var effect := int(spell.get("Effect%d" % i, 0))
		var aura := int(spell.get("EffectApplyAuraName%d" % i, 0))
		var misc := int(spell.get("EffectMiscValue%d" % i, 0))
		if (effect == SpellDB.EFFECT_ENERGIZE and misc == 0) or aura == AURA_OBS_MOD_MANA or (aura == AURA_MOD_POWER_REGEN and misc == 0):
			return true
	return false


## Gives the bot `count` of an item: put on when it can wear it now and it
## beats what's worn there, the rest in its bag. Returns whether it was put on.
static func give(bot: Bot, id: int, count: int) -> bool:
	var item := ItemDB.get_item(id)
	var stack := Inventory._stack(id, 1, false)
	var worn := false
	if BotGear.why_not(item, bot.profile).is_empty() and _beats_worn(item, bot.profile):
		worn = BotGear.equip(bot, stack).is_empty()
	var left := count - (1 if worn else 0)
	if left > 0:
		bot.bag.add(id, left, bool(stack.get("bound", false)))
	return worn


## Whether the item is worth more to the build than what's in its slots now
## (the weakest of them; a two-hander against both hands).
static func _beats_worn(item: Dictionary, who: CharacterProfile) -> bool:
	var w := BestGear.spec(who)
	var value := BestGear.score(item, w)
	var weakest := INF
	for slot: int in BotGear.slots_for(item, who):
		var worn: Dictionary = who.equipment.get(slot, {})
		var worn_value := BestGear._worn_score(worn, w, who) if not worn.is_empty() else 0.0
		if int(item.get("InventoryType", 0)) == Inventory.INVTYPE_TWO_HAND:
			var off: Dictionary = who.equipment.get(Inventory.Slot.OFF_HAND, {})
			worn_value += BestGear._worn_score(off, w, who) if not off.is_empty() else 0.0
		weakest = minf(weakest, worn_value)
	return weakest < INF and value > weakest
