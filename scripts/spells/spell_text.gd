class_name SpellText
extends RefCounted
## Spell descriptions for tooltips, in the game's own words, with the numbers
## worked out from each spell's data at the caster's level: amounts,
## durations, percentages and ranges. Every spell a player can see (trainer
## spells, item "Use:" spells, recipes) has one; anything else gets a plain
## description from its effects.

static var FOOD_DRINK_PERIOD := 5.0
const RESISTANCE_SCHOOLS := { 4: "Fire", 16: "Frost", 32: "Shadow", 8: "Nature", 64: "Arcane" }


## The description for a spell, or "" for none. `caster` (a SpellCaster) gives
## numbers that depend on the caster's gear, such as Oath of Valor's damage.
## Whose tooltip is being written (describe's caster), so the numbers count
## their talents (SpellMods): cast time, duration, range, radius, cost and
## effect amounts. Null for a spell seen apart from anyone.
static var _who: Combatant
## The stacks of the aura being described (a buff's tooltip): its amounts
## are that many times the spell's.
static var _stacks := 1


static func describe(spell: Dictionary, level: int, caster: Node = null, stacks := 1) -> String:
	var stacks_before := _stacks
	_stacks = maxi(stacks, 1)
	var before := _who
	if caster is SpellCaster:
		_who = (caster as SpellCaster)._unit.combatant
	elif caster is Combatant:
		_who = caster
	else:
		_who = null
	var text := _describe(spell, level, caster)
	_who = before
	_stacks = stacks_before
	return text


static func _describe(spell: Dictionary, level: int, caster: Node) -> String:
	var name := str(spell.get("SpellName", ""))
	# Text of its own: the game's own classes' spells (ClassicData.CLASS_FILES)
	# and any spell given `text` in its design, its {placeholders} filled in.
	if spell.has("Description"):
		return fill(str(spell.Description), spell, level)
	var talent := TalentText.describe(spell, level)
	if not talent.is_empty():
		return talent
	var t := _Values.new(spell, level)
	for prefix in ["Pattern: ", "Plans: ", "Recipe: ", "Formula: ", "Schematic: "]:
		if name.begins_with(prefix):
			return "Teaches you how to make %s." % name.trim_prefix(prefix)
	# Enchanting's enchants: what they put on, and on what.
	var recipe := ProfessionDB.recipe(int(spell.get("Id", 0)))
	if recipe.has("enchant"):
		var on := name.trim_prefix("Enchant ").get_slice(" - ", 0).to_lower()
		if on.begins_with("2h "):
			on = "two-handed weapon"
		var does := Enchanting.describe(int(recipe.enchant), level)
		return "Permanently enchants a %s: %s.%s" % [on, Enchanting.line(int(recipe.enchant)), " " + does if not does.is_empty() else ""]
	if SpellDB.is_weapon_skill(int(spell.get("Id", 0))):
		return "Lets you use %s." % ("thrown weapons" if name == "Thrown" else name.to_lower())
	match name:
		"Attack":
			return "Toggles melee attack on your target."
		"Parry":
			return "Gives you a chance to parry enemy melee attacks."
		"Food":
			return "Restores %d health over %s. You must stay seated while eating." % [roundi(t.low(0) * t.seconds() / FOOD_DRINK_PERIOD), t.duration()]
		"Drink":
			return "Restores %d mana over %s. You must stay seated while drinking." % [roundi(t.low(0) * t.seconds() / FOOD_DRINK_PERIOD), t.duration()]
		"Healing Potion":
			return "Restores %s health." % t.amount(0)
		"Haste":
			var lasting := "" if t.seconds() < 0.0 else " for %s" % t.duration()
			return "Increases your run speed by %s%%%s." % [t.amount(0), lasting]
		"Glimmer Mark":
			return "Lowers an enemy's armor by %s for %s. They can't stealth or turn invisible while it lasts." % [t.magnitude(0), t.duration()]
		"Slipping Beads":
			return "Scatters beads under an enemy, making them %s%% less likely to hit for %s." % [t.magnitude(0), t.duration()]
		# Creature spells, seen in debuff and target tooltips (and the cast
		# bar), named as the classic classes' spells they once were.
		"Flame Bolt":
			if not SpellDB.has_effect(spell, SpellDB.AURA_PERIODIC_DAMAGE, true):
				return "Hurls a bolt of fire at an enemy for %s Fire damage." % t.amount(0)
			return "Hurls a fiery bolt at an enemy, dealing %s Fire damage and %s more over %s." % [t.amount(0), t.over_time(1), t.duration()]
		"Shield Smash", "Hilt Strike":
			return "Strikes an enemy for %s damage and interrupts its spellcasting, keeping it from casting spells of that school for %s." % [t.amount(1 if name == "Shield Smash" else 0), t.duration()]
		"Lingering Grace":
			return "Heals a friendly target for %s over %s." % [t.over_time(0), t.duration()]
		"Lesser Mending":
			return "Heals a friendly target for %s." % t.amount(0)
		"Gnawing Shadow":
			return "A shadow gnaws at an enemy for %s Shadow damage over %s." % [t.over_time(0), t.duration()]
		"Bulwark Presence":
			return "Allies within 30 yards gain %s armor." % t.amount(0)
		"Rallying Cry":
			return "Raises the attack power of allies within 20 yards by %s for %s." % [t.amount(0), t.duration()]
		"Vanguard Stance":
			return "A balanced fighting stance that draws less threat."
		"Bastion Stance":
			return "A guarded stance: 10% less damage taken and dealt, and 30% more threat."
		"Shield Brace":
			return "Raises the chance to block by %s%% for %s or one block." % [t.amount(0), t.duration()]
		"Gash":
			return "Wounds an enemy for %s damage over %s." % [t.over_time(0), t.duration()]
		"Cowing Roar":
			return "The target cowers in place, and enemies nearby flee in fear, for %s." % t.duration()
		"Mighty Blow":
			return "The next melee swing deals %s more damage." % t.amount(0)
		"Rime Shroud":
			return "Armor raised by %s. Melee attackers are chilled, slowing their movement and attacks." % t.amount(0)
		"Chilled":
			return "Movement slowed by %s%% and attacks by %s%%." % [t.magnitude(1), t.magnitude(0)]
		"Prying Strike":
			return "Armor lowered by %s%%." % t.magnitude(0)
		"Back Thrust":
			return "Stabs an enemy in the back for %s%% weapon damage plus %s." % [t.amount(1), t.amount(0)]
		"Headlong Charge":
			return "Run speed raised by %s%% and melee damage by %s." % [t.amount(0), t.amount(1)]
		"Homing Token":
			var wait := roundi(SpellCaster.HOMING_TOKEN_COOLDOWN / 60.0)
			# Home is where the character's race begins, on this continent (World.start_zone_here).
			var home: Zone = World.current.start_zone_here(GameState.race) if World.current else null
			var where := "%s in %s" % [home.hub_name, home.zone_name] if home else "where you began"
			return "After a %d sec cast, returns you to %s. Moving cancels it. Can be used once every %d min." % [roundi(SpellDB.cast_time(spell)), where, wait]
	return _generic(spell, t)


## What each placeholder a spell's own text may hold stands for (n is the
## effect, 1 to 3), for the docs and the spell editor.
const PLACEHOLDERS := {
	"amount<n>": "the effect's value at your level: \"40 to 48\", or \"40\" when it doesn't vary",
	"min<n>": "the effect's least value", "max<n>": "the effect's most value",
	"total<n>": "a periodic effect's total over the duration (\"90\")",
	"ticks<n>": "how many times a periodic effect ticks over the duration",
	"period<n>": "seconds between a periodic effect's ticks", "radius<n>": "the effect's area in yards",
	"duration": "how long it lasts (\"30 sec\", \"2 min\", \"1 hr\")", "seconds": "how long it lasts, in seconds",
	"cast": "cast time in seconds", "cooldown": "cooldown (\"6 sec\", \"2 min\")",
	"range": "range in yards", "min_range": "least range in yards",
	"cost": "its cost (\"15 rage\", \"8% of base mana\")", "chance": "its proc chance in %",
	"stacks": "how many times it stacks", "charges": "how many charges it has", "level": "your level",
	"cost_share<n>": "an energize effect's share (%) of a mana cost given back (`cost_share`)",
	"trigger<n>:<placeholder>": "a placeholder read from the spell effect n triggers: {trigger1:cost_share1}",
}


## A spell's own text with its {placeholders} (PLACEHOLDERS) filled in from
## its data at the caster's level. Anything else in braces is left as it is.
static func fill(text: String, spell: Dictionary, level: int) -> String:
	if not "{" in text:
		return text
	# {trigger1:amount1}: a placeholder of the spell the effect triggers.
	for n in 3:
		var prefix := "{trigger%d:" % (n + 1)
		var trigger := SpellDB.get_spell(int(spell.get("EffectTriggerSpell%d" % (n + 1), 0)))
		var start := text.find(prefix)
		while start >= 0:
			var end := text.find("}", start)
			if end < 0:
				break
			var inner := "{" + text.substr(start + prefix.length(), end - start - prefix.length()) + "}"
			var filled := fill(inner, trigger, level) if not trigger.is_empty() else inner
			# Left as written when there's no such trigger or placeholder.
			var shown := text.substr(start, end - start + 1) if filled == inner else filled
			text = text.substr(0, start) + shown + text.substr(end + 1)
			start = text.find(prefix, start + shown.length())
	var t := _Values.new(spell, level)
	var values := {
		"duration": t.duration(), "seconds": _number(t.seconds()), "cast": _number(SpellDB.cast_time(spell, _who)),
		"cooldown": _Values.time_text(SpellDB.cooldown(spell, _who)), "range": _number(SpellDB.spell_range(spell, _who)),
		"min_range": _number(SpellDB.min_range(spell)), "chance": _number(SpellDB.proc_chance(spell)),
		"stacks": str(int(spell.get("StackAmount", 0))), "charges": str(int(spell.get("ProcCharges", 0))),
		"level": str(level), "cost": _cost(spell),
	}
	for n in 3:
		var span := SpellDB.effect_span(spell, n, level, _who) * _stacks
		values["amount%d" % (n + 1)] = t.amount(n)
		values["min%d" % (n + 1)] = str(roundi(absf(span.x)))
		values["max%d" % (n + 1)] = str(roundi(absf(span.y)))
		values["total%d" % (n + 1)] = t.over_time(n)
		values["ticks%d" % (n + 1)] = str(floori(t.seconds() / t.period(n) + 0.001))
		values["period%d" % (n + 1)] = _number(t.period(n))
		values["radius%d" % (n + 1)] = _number(SpellDB.effect_radius(spell, n, _who))
		values["cost_share%d" % (n + 1)] = _number(float(spell.get("EffectCostShare%d" % (n + 1), 0)))
	for key: String in values:
		text = text.replace("{%s}" % key, str(values[key]))
	return text


## "15 rage", "8% of base mana", "35 mana", or "nothing".
static func _cost(spell: Dictionary) -> String:
	var percent := int(spell.get("ManaCostPercentage", 0))
	if percent > 0:
		return "%d%% of base mana" % percent
	var cost := int(spell.get("ManaCost", 0))
	if _who and cost > 0:
		cost = roundi(maxf(SpellMods.apply(_who, spell, SpellMods.COST, cost), 0.0))
	match int(spell.get("PowerType", 0)):
		1:
			return "%s rage" % _number(cost / 10.0)
		2:
			return "%d focus" % cost
		3:
			return "%d energy" % cost
	return "%d mana" % cost if cost > 0 else "nothing"


static func _number(value: float) -> String:
	return str(int(value)) if is_equal_approx(value, roundf(value)) else "%.1f" % value


## For spells with no written description: what their effects do.
static func _generic(spell: Dictionary, t: _Values) -> String:
	var parts := PackedStringArray()
	for i in 3:
		match int(spell.get("Effect%d" % (i + 1), 0)):
			2:
				parts.append("Deals %s damage." % t.amount(i))
			10:
				parts.append("Restores %s health." % t.amount(i))
			30:
				parts.append("Restores %s mana." % t.amount(i))
			36:
				parts.append("Teaches you something new.")
			38:
				parts.append("Removes a harmful effect.")
	if parts.is_empty() and t.seconds() > 0.0:
		parts.append("Lasts %s." % t.duration())
	return " ".join(parts)


## A spell's effect numbers at a level, ready for text.
class _Values:
	var spell: Dictionary
	var level: int

	func _init(spell_data: Dictionary, caster_level: int) -> void:
		spell = spell_data
		level = caster_level

	## "40 to 48", or "40" when it doesn't vary.
	func amount(effect: int) -> String:
		var span := SpellDB.effect_span(spell, effect, level, SpellText._who) * SpellText._stacks
		var low := roundi(absf(span.x))
		var high := roundi(absf(span.y))
		return str(low) if high <= low else "%d to %d" % [low, high]

	func low(effect: int) -> float:
		return absf(SpellDB.effect_span(spell, effect, level, SpellText._who).x) * SpellText._stacks

	## The total of a periodic effect over its duration: "90", or "84 to 90".
	func over_time(effect: int) -> String:
		var ticks := floori(seconds() / period(effect) + 0.001)
		var span := SpellDB.effect_span(spell, effect, level, SpellText._who) * ticks * SpellText._stacks
		var low_total := roundi(absf(span.x))
		var high_total := roundi(absf(span.y))
		return str(low_total) if high_total <= low_total else "%d to %d" % [low_total, high_total]

	## The size of a reduction, as a positive number.
	func magnitude(effect: int) -> String:
		return str(roundi(low(effect)))

	func misc(effect: int) -> String:
		return str(int(spell.get("EffectMiscValue%d" % (effect + 1), 0)))

	func seconds() -> float:
		return SpellDB.duration(spell, SpellText._who)

	## Tick time of a periodic effect, in seconds.
	func period(effect: int) -> float:
		return maxf(float(spell.get("EffectAmplitude%d" % (effect + 1), 1000)) / 1000.0, 0.001)

	func duration() -> String:
		var time := seconds()
		if time < 0.0:
			return "as long as it lasts"
		return time_text(time)

	## "30 sec", "2 min", "1 hr".
	static func time_text(time: float) -> String:
		if time >= 3600.0:
			return "%s hr" % _number(time / 3600.0)
		if time >= 60.0:
			return "%s min" % _number(time / 60.0)
		return "%s sec" % _number(time)

	static func _number(value: float) -> String:
		return str(int(value)) if is_equal_approx(value, roundf(value)) else "%.1f" % value
