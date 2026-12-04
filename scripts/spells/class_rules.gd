class_name ClassRules
extends RefCounted
## The rules every class of the game's own keeps (class designs follow them;
## tools/spells/check_class_rules.gd and export_designs.gd's check report what
## breaks them):
##   Training: something new (an ability or a rank) every TRAIN_EVERY levels
##     (SpellDesigns.training_gaps).
##   Ranks: each rank is at least as strong as the one before, and gives no
##     less for its mana at the level it's trained.
##   Start: a new character has at least MIN_START_ABILITIES abilities it can
##     use with its starting gear.
##   Tooltips: every trainable spell and talent rank describes itself.
##   Roles: each role the class plays (Bot.CLASS_ROLES) has its tools by a set
##     level: a taunt for tanks, a heal for healers, and for every class an
##     interrupt and an area attack.
##   Bots: bots use every active ability (named in scenes/bots/bot.gd), unless
##     it's in Bot.SKIPPED_ABILITIES.
##   Costs: training everything up to a level (the start spells aside) costs
##     no more than AFFORDABLE_SHARE of the money a player of the poorest race
##     has made by then: creatures of their level and their race's quests
##     (worked out from the game's data, at the levels the world has creatures
##     for; vendor trash left out, so it errs low).

## Rank rule: a rank may give this much less for its mana than the one before
## (rounding in the data); 0.05 is 5%.
static var RANK_VALUE_SLACK := 0.05
## Start rule: abilities a new character must be able to use (besides Attack,
## Shoot and passives).
static var MIN_START_ABILITIES := 2
## Role rule: the level a tank has a taunt by.
static var TAUNT_BY := 20
## Role rule: the level a healer has a heal by.
static var HEAL_BY := 6
## Role rule: the level every class has an interrupt by.
static var INTERRUPT_BY := 20
## Role rule: the level every class has an area attack by.
static var AREA_BY := 30
## Cost rule: the share of the money made by a level that training up to it
## may cost.
static var AFFORDABLE_SHARE := 0.5

const SKIP_NAMES := ["Attack", "Shoot"]


## Every rule a game class breaks, as lines to show.
static func problems(char_class: int) -> PackedStringArray:
	var out := PackedStringArray()
	var trainer := _trainer_of(char_class)
	if trainer.is_empty():
		return out
	var list := SpellDB.trainer_list(trainer, 0, char_class)
	var gaps := SpellDesigns.training_gaps(list)
	if not gaps.is_empty():
		out.append("Training: nothing to train at level %s" % _levels(gaps))
	out.append_array(rank_problems(list, char_class))
	out.append_array(start_problems(char_class))
	out.append_array(tooltip_problems(list, char_class))
	out.append_array(role_problems(list, char_class))
	out.append_array(bot_problems(list))
	out.append_array(cost_problems(list, char_class))
	return out


## The trainer list a class learns from, or "".
static func _trainer_of(char_class: int) -> String:
	for trainer: String in SpellDB.TRAINER_CLASSES:
		if int(SpellDB.TRAINER_CLASSES[trainer]) == char_class:
			return trainer
	return ""


## Ranks: each one stronger than the one before, and no worse for its mana.
static func rank_problems(list: Array, char_class: int) -> PackedStringArray:
	var out := PackedStringArray()
	var level_of := {}
	for entry: Dictionary in list:
		for id in entry.spells:
			level_of[int(id)] = int(entry.level)
	for id: int in level_of:
		var previous := int(SpellDB._get_data().chains.get(str(id), {}).get("prev", 0))
		if previous == 0 or not level_of.has(previous):
			continue
		var spell := SpellDB.get_spell(id)
		var before := SpellDB.get_spell(previous)
		var name := "%s rank %d" % [spell.SpellName, SpellDB.rank_of(id)]
		for i in 3:
			if int(spell.get("Effect%d" % (i + 1), 0)) == 0:
				continue
			# A range's middle, not a roll within it.
			var range_now := SpellDB.effect_range(spell, i, level_of[id])
			var range_was := SpellDB.effect_range(before, i, level_of[previous])
			var now := absf((range_now.x + maxf(range_now.y, range_now.x)) / 2.0)
			var was := absf((range_was.x + maxf(range_was.y, range_was.x)) / 2.0)
			if now < was:
				out.append("Ranks: %s's effect %d (%s) is weaker than the rank before (%s)" % [name, i + 1, _num(now), _num(was)])
				continue
			# Both cast at the new rank's level, as a player choosing between
			# them would (costs in shares of base mana grow with the caster).
			var base := ClassicData.base_mana(char_class, level_of[id])
			var cost_now := SpellDB.mana_cost(spell, base)
			var cost_was := SpellDB.mana_cost(before, base)
			if cost_now > 0 and cost_was > 0 and was > 0.0 and now / cost_now < was / cost_was * (1.0 - RANK_VALUE_SLACK):
				out.append("Ranks: %s's effect %d gives %s a point of mana, less than the rank before (%s)" % [name, i + 1, _num(now / cost_now), _num(was / cost_was)])
	return out


## Start: abilities a new character can use with its starting gear, for
## every race that can be the class.
static func start_problems(char_class: int) -> PackedStringArray:
	var out := PackedStringArray()
	for race: int in ClassicData.RACE_NAMES:
		if not ClassicData.is_playable(race, char_class):
			continue
		var kit := ClassicData.starting_kit(race, char_class)
		var usable := 0
		var forms := 0
		var known := SpellDB.start_spells(race, char_class)
		for id in known:
			var form := SpellDB.stance_form(SpellDB.get_spell(int(id)))
			if form != 0:
				forms |= 1 << (form - 1)
		for id in known:
			var spell := SpellDB.get_spell(int(id))
			if spell.is_empty() or SpellDB.is_passive(spell) or str(spell.SpellName) in SKIP_NAMES:
				continue
			var stances := int(spell.get("Stances", 0))
			if stances != 0 and stances & forms == 0:
				out.append("Start: %s's %s needs a form it doesn't start with" % [ClassicData.RACE_NAMES[race], spell.SpellName])
				continue
			if not _gear_fits(spell, kit):
				out.append("Start: %s's %s needs gear its starting kit doesn't have" % [ClassicData.RACE_NAMES[race], spell.SpellName])
				continue
			usable += 1
		if usable < MIN_START_ABILITIES:
			out.append("Start: a new %s has %d usable abilities, needs %d" % [ClassicData.RACE_NAMES[race], usable, MIN_START_ABILITIES])
	return out


## Whether a spell's weapon or armour need is met by a kit's items.
static func _gear_fits(spell: Dictionary, kit: Dictionary) -> bool:
	var item_class := int(spell.get("EquippedItemClass", -1))
	if item_class < 0:
		return true
	var mask := int(spell.get("EquippedItemSubClassMask", 0))
	for pair: Array in kit.get("items", []):
		var item := ItemDB.get_item(int(pair[0]))
		if not item.is_empty() and int(item["class"]) == item_class and (mask <= 0 or mask & (1 << int(item.subclass))):
			return true
	return false


## Tooltips: every trainable rank and talent rank has a description, with
## no placeholder left unfilled.
static func tooltip_problems(list: Array, char_class: int) -> PackedStringArray:
	var out := PackedStringArray()
	var ids := []
	for entry: Dictionary in list:
		for id in entry.spells:
			ids.append([int(id), int(entry.level)])
	for tree: Dictionary in Talents.trees(char_class):
		for talent: Dictionary in tree.talents:
			for rank_id in talent.ranks:
				ids.append([int(rank_id), 10 + int(talent.tier) * 5])
	for pair: Array in ids:
		var spell := SpellDB.get_spell(pair[0])
		if spell.is_empty() or SpellDB.is_weapon_skill(int(spell.Id)):
			continue
		var text := SpellText.describe(spell, pair[1])
		if text.strip_edges().is_empty():
			out.append("Tooltips: %s (%d) has no description" % [spell.SpellName, pair[0]])
		elif "{" in text:
			out.append("Tooltips: %s (%d) leaves a placeholder: %s" % [spell.SpellName, pair[0], text])
	return out


## Roles: the level each tool is first trained, against the rule's level.
static func role_problems(list: Array, char_class: int) -> PackedStringArray:
	var out := PackedStringArray()
	var first := { "taunt": 999, "heal": 999, "interrupt": 999, "area": 999 }
	for entry: Dictionary in list:
		for id in entry.spells:
			for tool: String in tools_of(SpellDB.get_spell(int(id))):
				first[tool] = mini(first[tool], int(entry.level))
	var roles: Array = Bot.CLASS_ROLES.get(char_class, ["Damage"])
	var needed := { "interrupt": INTERRUPT_BY, "area": AREA_BY }
	if "Tank" in roles:
		needed.taunt = TAUNT_BY
	if "Healer" in roles:
		needed.heal = HEAL_BY
	for tool: String in needed:
		if first[tool] > needed[tool]:
			out.append("Roles: %s by level %d (%s)" % [tool, needed[tool], "first at %d" % first[tool] if first[tool] < 999 else "none"])
	return out


## What a spell does for a role: "taunt", "heal", "interrupt", "area".
static func tools_of(spell: Dictionary) -> Array[String]:
	var found: Array[String] = []
	if spell.is_empty() or SpellDB.is_passive(spell):
		return found
	for i in 3:
		var effect := int(spell.get("Effect%d" % (i + 1), 0))
		var aura := int(spell.get("EffectApplyAuraName%d" % (i + 1), 0))
		var target := int(spell.get("EffectImplicitTargetA%d" % (i + 1), 0))
		if effect == SpellDB.EFFECT_ATTACK_ME or aura == SpellDB.AURA_MOD_TAUNT:
			found.append("taunt")
		if effect == SpellDB.EFFECT_HEAL or aura == SpellDB.AURA_PERIODIC_HEAL:
			found.append("heal")
		if effect == SpellDB.EFFECT_INTERRUPT_CAST:
			found.append("interrupt")
		if effect != 0 and SpellDB.effect_radius(spell, i) > 0.0 and not target in [SpellDB.TARGET_PARTY_AROUND, SpellDB.TARGET_PARTY, SpellDB.TARGET_FRIEND] \
				and effect != SpellDB.EFFECT_HEAL and aura != SpellDB.AURA_PERIODIC_HEAL:
			found.append("area")
	return found


## Bots: every active ability is named in the bots' code, or skipped on
## purpose.
static func bot_problems(list: Array) -> PackedStringArray:
	var out := PackedStringArray()
	var source := FileAccess.get_file_as_string("res://scenes/bots/bot.gd")
	if source.is_empty():
		return out
	var seen := {}
	for entry: Dictionary in list:
		var spell := SpellDB.get_spell(int(entry.spells[0]))
		var name := str(spell.get("SpellName", ""))
		if spell.is_empty() or seen.has(name) or SpellDB.is_passive(spell) or SpellDB.is_weapon_skill(int(spell.Id)):
			continue
		seen[name] = true
		if not ("\"%s\"" % name) in source and not name in Bot.SKIPPED_ABILITIES:
			out.append("Bots: bots never use %s (use it in bot.gd, or list it in Bot.SKIPPED_ABILITIES)" % name)
	return out


## Costs: training up to each level against the money made by then, for
## the race that has made the least.
static func cost_problems(list: Array, char_class: int) -> PackedStringArray:
	var out := PackedStringArray()
	var money := money_by_level()
	if money.is_empty():
		return out
	var top: int = money.keys().max()
	var races: Array[int] = []
	for race: int in ClassicData.RACE_NAMES:
		if ClassicData.is_playable(race, char_class):
			races.append(race)
	var quest_money := {}
	for race in races:
		quest_money[race] = quest_money_by_level(race, top)
	var known := {}
	for race in races:
		for id in SpellDB.start_spells(race, char_class):
			known[int(id)] = true
	var costs := {}
	for entry: Dictionary in list:
		if not known.has(int(entry.spells[0])):
			costs[int(entry.level)] = int(costs.get(int(entry.level), 0)) + int(entry.get("cost", 0))
	var spent := 0
	for level in range(1, top + 1):
		spent += int(costs.get(level, 0))
		var poorest := INF
		var who := 0
		for race in races:
			var made: float = float(money.get(level, 0.0)) + float(quest_money[race].get(level, 0.0))
			if made < poorest:
				poorest = made
				who = race
		if level > 1 and spent > poorest * AFFORDABLE_SHARE:
			out.append("Costs: training up to level %d costs %s, more than %d%% of the %s a %s has made by then" % [level, _money(spent), roundi(AFFORDABLE_SHARE * 100.0), _money(roundi(poorest)), ClassicData.RACE_NAMES[who]])
	return out


## Quest money a race has been paid on reaching each level, up to `top`: its
## quests (by race) of lower levels.
static func quest_money_by_level(race: int, top: int) -> Dictionary:
	var by_level := {}
	for id in QuestDB.all_ids():
		var quest := QuestDB.get_quest(int(id))
		if quest.is_empty() or not QuestDB.race_allowed(quest, race) or QuestDB.is_repeatable(quest):
			continue
		var level := int(quest.get("level", 1))
		by_level[level] = float(by_level.get(level, 0.0)) + float(quest.get("money", 0))
	var made := {}
	var total := 0.0
	for level in range(1, top + 1):
		made[level] = total
		total += float(by_level.get(level, 0.0))
	return made


## Money a player has made on reaching each level (copper), from killing
## creatures of their level: the kills a level takes (its XP over a kill's)
## times the average money of the game's creatures of that level. Only the
## levels every level below has creatures for; empty when level 1 has none.
static func money_by_level() -> Dictionary:
	var by_level := {}
	var counts := {}
	for entry: int in Enemy.creature_entries():
		var c := Enemy.creature_data(entry)
		if int(c.get("Rank", 0)) != 0:
			continue
		var average := (float(c.get("MinLootGold", 0)) + float(c.get("MaxLootGold", 0))) / 2.0
		for level in range(int(c.get("MinLevel", 1)), int(c.get("MaxLevel", 1)) + 1):
			by_level[level] = float(by_level.get(level, 0.0)) + average
			counts[level] = int(counts.get(level, 0)) + 1
	var made := {}
	var total := 0.0
	var level := 1
	while counts.has(level) and level < ClassicData.MAX_LEVEL:
		made[level] = total
		var kills := float(ClassicData.xp_to_next(level)) / maxf(CombatRules.kill_xp(level, level), 1.0)
		total += kills * float(by_level[level]) / counts[level]
		level += 1
	made[level] = total
	return made


static func _levels(levels: Array) -> String:
	return ", ".join(levels.map(func(l: int) -> String: return str(l)))


static func _num(value: float) -> String:
	return str(int(value)) if is_equal_approx(value, roundf(value)) else "%.2f" % value


static func _money(copper: int) -> String:
	var gold := copper / 10000
	var silver := (copper / 100) % 100
	var parts := PackedStringArray()
	if gold > 0:
		parts.append("%dg" % gold)
	if silver > 0 or gold > 0:
		parts.append("%ds" % silver)
	parts.append("%dc" % (copper % 100))
	return " ".join(parts)
