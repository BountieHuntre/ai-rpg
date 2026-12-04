"""The Spellsword's spec for build_class_data.py: how each designed ability
and talent works as spell_template rows, its kit and its stats."""
import json
import os

from class_rows import *

DESIGN = "spellsword"
CLASS_ID = 10
FAMILY = 12
TRAINER = "spellsword"
# The two-handed sword Spellswords start with: the game's own (every classic
# two-hander needs level 2), made from classic's Practice Sword and weaker,
# in its own id range; ItemDB merges the class file's items.
STARTING_SWORD = 900500
STARTING_SWORD_BASE = 8177
# Every playable race (Human, Orc, Dwarf, Wood Elf, Undead, Hornkin, Gnome,
# Troll): the Spellsword is the game's only class.
RACES = [1, 2, 3, 4, 5, 6, 7, 8]
FIRST_SPELL = 900000
FIRST_TALENT = 9000
FIRST_TREE = 9100

# Forms: shapeshift ids no classic form uses; their Stances bits.
FORM_BLADESONG, FORM_WARDWEAVE = 20, 21
STANCE_BLADESONG, STANCE_WARDWEAVE = 1 << (FORM_BLADESONG - 1), 1 << (FORM_WARDWEAVE - 1)
# Weapon classes for talents that need a sword.
SWORDS = (1 << 7) | (1 << 8)

# One bit per ability, for spell modifiers.
FLAG = {name: 1 << i for i, name in enumerate([
    "Arcane Strike", "Flame Edge", "Spark", "Release", "Bladesong Form", "Wardweave Form", "Frost Edge",
    "Runic Ward", "Phase Step", "Severing Sigil", "Storm Edge", "Mark of Challenge", "Mirror Guard",
    "Arc Cleave", "Sap Edge", "Warding Edge", "Binding Glyph", "Hurl Blade", "Challenging Glyph",
    "Arcane Surge", "Spell Shatter", "Last Sigil", "Glyph Storm", "Sigil Flurry", "Reprisal",
    "Aegis of Runes", "Arcane Lance", "Overload", "Thousand Cuts", "Bastion of Glyphs", "Arc of Ruin",
])}
EDGES = ["Flame Edge", "Frost Edge", "Storm Edge", "Warding Edge"]
ALL_SPELLS = sum(FLAG.values())
EDGE_MASK = sum(FLAG[n] for n in EDGES)

# How each ability works as a row: school, target, range, duration, effects
# (each [effect, aura, misc] or None; values come from the design's ranks),
# and the forms it needs. "cost" overrides the design's (percent of base
# mana). Most behave by name in SpellswordAbilities; the rows carry their
# numbers, costs, cooldowns, ranges and what the rest of the game reads.
ABILITY = {
    "Arcane Strike": {"school": "arcane", "target": TARGET_ENEMY, "range": 5, "effects": [[EFFECT_SCHOOL_DAMAGE, 0, 0]], "gcd": True},
    "Flame Edge": {"school": "fire", "edge": True, "duration": 3600},
    "Spark": {"school": "arcane", "target": TARGET_ENEMY, "range": 20, "effects": [[EFFECT_SCHOOL_DAMAGE, 0, 0]], "gcd": True},
    "Release": {"school": "arcane", "target": TARGET_SELF, "range": 20, "effects": [[EFFECT_DUMMY, 0, 0], [EFFECT_DUMMY, 0, 0], [EFFECT_DUMMY, 0, 0]], "extra": 3, "gcd": True},
    "Bladesong Form": {"form": FORM_BLADESONG, "duration": -1},
    "Wardweave Form": {"form": FORM_WARDWEAVE, "duration": -1},
    "Frost Edge": {"school": "frost", "edge": True, "duration": 3600},
    "Storm Edge": {"school": "nature", "edge": True, "duration": 3600},
    "Warding Edge": {"school": "arcane", "edge": True, "duration": 3600},
    "Runic Ward": {"school": "arcane", "duration": 30, "effects": [[EFFECT_APPLY_AURA, AURA_SCHOOL_ABSORB, SCHOOLS_ALL]], "gcd": True},
    "Phase Step": {"school": "arcane", "target": TARGET_ENEMY, "range": 20, "min_range": 8, "duration": 5, "effects": [[EFFECT_APPLY_AURA, AURA_DUMMY, 0]], "gcd": True},
    "Severing Sigil": {"school": "arcane", "target": TARGET_ENEMY, "range": 5, "duration": 4, "effects": [[EFFECT_INTERRUPT, 0, 0]], "gcd": True},
    "Mark of Challenge": {"school": "arcane", "target": TARGET_ENEMY, "range": 20, "duration": 3, "effects": [[EFFECT_ATTACK_ME, 0, 0], [EFFECT_APPLY_AURA, AURA_MOD_TAUNT, 0]]},
    "Mirror Guard": {"school": "arcane", "duration": 5, "effects": [[EFFECT_APPLY_AURA, AURA_MOD_PARRY, 0, 50], [EFFECT_APPLY_AURA, AURA_DUMMY, 0]]},
    "Arc Cleave": {"school": "arcane", "target": TARGET_ENEMY, "range": 5, "radius": 8, "effects": [[EFFECT_DUMMY, 0, 0]], "gcd": True},
    "Sap Edge": {"school": "arcane", "duration": 15, "effects": [[EFFECT_APPLY_AURA, AURA_DUMMY, 0, 20]]},
    "Binding Glyph": {"school": "arcane", "target": TARGET_ENEMY, "range": 30, "duration": 20, "effects": [[EFFECT_DUMMY, 0, 0, 3]], "gcd": True},
    "Hurl Blade": {"school": "physical", "target": TARGET_ENEMY, "range": 25, "effects": [[EFFECT_WEAPON_DAMAGE, 0, 0]], "gcd": True},
    "Challenging Glyph": {"school": "arcane", "radius": 10, "duration": 6, "effects": [[EFFECT_APPLY_AURA, AURA_MOD_TAUNT, 0]]},
    "Arcane Surge": {"school": "arcane", "duration": 15, "effects": [[EFFECT_APPLY_AURA, AURA_MOD_DAMAGE_PERCENT_DONE, SCHOOLS_ALL, 20]]},
    "Spell Shatter": {"school": "arcane", "target": TARGET_ENEMY, "range": 5, "effects": [[EFFECT_DISPEL, 0, 1, 1]], "gcd": True},
    "Last Sigil": {"school": "arcane", "duration": 8, "effects": [[EFFECT_APPLY_AURA, AURA_MOD_DAMAGE_PERCENT_TAKEN, SCHOOLS_ALL, -50]]},
    "Glyph Storm": {"school": "arcane", "radius": 10, "duration": 6, "channel": True, "effects": [[EFFECT_DUMMY, 0, 0]], "gcd": True},
}
# Talent abilities: their own rows (cost %, cooldown s, cast, range, effects).
TALENT_ABILITY = {
    "Sigil Flurry": {"cost": 15, "cooldown": 20, "target": TARGET_ENEMY, "range": 5, "school": "physical", "effects": [[EFFECT_DUMMY, 0, 0, 60]], "gcd": True},
    "Reprisal": {"cost": 5, "cooldown": 6, "target": TARGET_ENEMY, "range": 5, "school": "physical", "effects": [[EFFECT_DUMMY, 0, 0, 2]], "gcd": True},
    "Aegis of Runes": {"cost": 0, "cooldown": 60, "school": "arcane", "duration": 10, "effects": [[EFFECT_APPLY_AURA, AURA_SCHOOL_ABSORB, SCHOOLS_ALL, 0]]},
    "Arcane Lance": {"cost": 15, "cooldown": 0, "cast": "2 sec", "target": TARGET_ENEMY, "range": 30, "school": "arcane", "effects": [[EFFECT_SCHOOL_DAMAGE, 0, 0, 0]], "gcd": True, "scale": 3.0},
    "Overload": {"cost": 0, "cooldown": 60, "school": "arcane", "duration": 30, "effects": [[EFFECT_APPLY_AURA, AURA_DUMMY, 0, 5]]},
    "Thousand Cuts": {"cost": 25, "cooldown": 60, "school": "physical", "radius": 8, "duration": 6, "effects": [[EFFECT_APPLY_AURA, AURA_DUMMY, 0, 100]], "gcd": True},
    "Bastion of Glyphs": {"cost": 0, "cooldown": 120, "school": "arcane", "duration": 12, "effects": [[EFFECT_APPLY_AURA, AURA_SCHOOL_ABSORB, SCHOOLS_ALL, 0]]},
    "Arc of Ruin": {"cost": 25, "cooldown": 60, "cast": "2.5 sec", "target": TARGET_ENEMY, "range": 20, "radius": 20, "school": "arcane", "effects": [[EFFECT_SCHOOL_DAMAGE, 0, 0, 0]], "gcd": True, "scale": 4.0},
}
# Passive talents: each effect [aura, misc, value index into the design's
# values (or a fixed number with "fixed"), mask names for spell modifiers].
# "dummy" talents are read by name in SpellswordAbilities.
TALENT_PASSIVE = {
    "Keen Edges": [[AURA_MOD_CRIT, 0, 0]],
    "Honed Sigils": "dummy",
    "Quick Draw": [[AURA_FLAT, OP_COOLDOWN, 0, ["Arcane Strike"], -1000]],
    "Resonant Steel": "dummy",
    "Bladesong Cadence": [[AURA_MOD_MELEE_HASTE, 0, 0, None, 1, STANCE_BLADESONG]],
    "Searing Edge": "dummy",
    "Biting Frost": "dummy",
    "Blade Mastery": [[AURA_MOD_DAMAGE_PERCENT_DONE, 1, 0, None, 1, 0, SWORDS]],
    "Overflow": "dummy",
    "Twin Edge": "dummy",
    "Stormcaller": "dummy",
    "Duelist's Footing": [[AURA_FLAT, OP_COOLDOWN, 0, ["Phase Step"], -1000]],
    "Spellsteel Fury": "dummy",
    "Momentum": "dummy",
    "Woven Mail": [[AURA_MOD_BASE_RESISTANCE_PCT, 1, 0]],
    "Steady Mind": "dummy",
    "Parrying Sigils": [[AURA_MOD_PARRY, 0, 0]],
    "Thick Wards": [[AURA_PCT, OP_ALL_EFFECTS, 0, ["Runic Ward"]]],
    "Commanding Glyphs": [[AURA_FLAT, OP_COOLDOWN, 0, ["Mark of Challenge"], -1000]],
    "Hardened Spirit": [[AURA_MOD_TOTAL_STAT_PCT, 2, 0]],
    "Spell Turning": [[AURA_FLAT, OP_COOLDOWN, 0, ["Mirror Guard"], -1000]],
    "Bulwark Weave": [[AURA_PCT, OP_ALL_EFFECTS, 0, ["Warding Edge"]], [AURA_DUMMY, 0, 1]],
    "Unyielding": "dummy",
    "Steadfast Glyphs": [[AURA_CONTROL_DURATION_PCT, 0, 0]],
    "Glyph Echo": [[AURA_FLAT, OP_COOLDOWN, 0, ["Challenging Glyph"], -60000]],
    "Runic Retaliation": "dummy",
    "Rooted Stance": [[AURA_CRIT_DAMAGE_TAKEN_PCT, 0, 0, None, 1, STANCE_WARDWEAVE]],
    "Arcane Insight": [[AURA_MOD_SPELL_CRIT, SCHOOLS_MAGIC, 0]],
    "Focused Study": [[AURA_MOD_TOTAL_STAT_PCT, 3, 0]],
    "Quickened Spark": [[AURA_FLAT, OP_CASTING_TIME, 0, ["Spark"], -1000]],
    "Mana Edge": [[AURA_FLAT, OP_COOLDOWN, 0, ["Sap Edge"], -1000]],
    "Far Reach": [[AURA_FLAT, OP_RANGE, 0, ["Spark", "Hurl Blade", "Release"]]],
    "Clear Mind": [[AURA_PCT, OP_COST, 0, "all", -1]],
    "Silencing Sigil": "dummy",
    "Empowered Release": [[AURA_PCT, OP_DAMAGE, 0, ["Release"]]],
    "Warding Mana": [[AURA_DUMMY, 0, 0, None, 1, STANCE_BLADESONG]],
    "Arcane Momentum": "dummy",
    "Glyph Mastery": [[AURA_DUMMY, 0, 0], [AURA_FLAT, OP_COOLDOWN, 1, ["Glyph Storm"], -1000]],
    "Spellweaver's Haste": [[AURA_MOD_MELEE_HASTE, 0, 0], [AURA_PCT, OP_CASTING_TIME, 0, "all", -1]],
    "Resonant Surge": "dummy",
}
# Spells the abilities put on others or themselves, not trained: their names
# show in the buff bars. [name, school, duration s, effects, stacks].
HELPERS = [
    ["Searing Brand", "fire", 4, [[EFFECT_APPLY_AURA, AURA_PERIODIC_DAMAGE, 0, 1, 2000]], 0],
    ["Rime Chill", "frost", 4, [[EFFECT_APPLY_AURA, AURA_MOD_DECREASE_SPEED, 0, -30]], 0],
    ["Rime Lance Hold", "frost", 5, [[EFFECT_APPLY_AURA, AURA_MOD_ROOT, 0, 0]], 0],
    ["Ward of the Edge", "arcane", 30, [[EFFECT_APPLY_AURA, AURA_SCHOOL_ABSORB, SCHOOLS_ALL, 1]], 5],
    ["Bulwark of Runes", "arcane", 15, [[EFFECT_APPLY_AURA, AURA_SCHOOL_ABSORB, SCHOOLS_ALL, 1]], 0],
    ["Glyph Binding", "arcane", 4, [[EFFECT_APPLY_AURA, AURA_MOD_ROOT, 0, 0]], 0],
    ["Sigil Silence", "arcane", 2, [[EFFECT_APPLY_AURA, AURA_MOD_SILENCE, 0, 0]], 0],
    ["Unhinging Daze", "arcane", 2, [[EFFECT_APPLY_AURA, AURA_MOD_DECREASE_SPEED, 0, -50]], 0],
    ["Wall of Wards", "arcane", 12, [[EFFECT_APPLY_AURA, AURA_DUMMY, 0, 30]], 0],
    ["Whirling Steel", "physical", 6, [[EFFECT_APPLY_AURA, AURA_MOD_DECREASE_SPEED, 0, -50]], 0],
    ["Bladesong", "physical", -1, [[EFFECT_APPLY_AURA, AURA_MOD_DAMAGE_PERCENT_DONE, SCHOOLS_ALL, 10]], 0],
    ["Wardweave", "arcane", -1, [[EFFECT_APPLY_AURA, AURA_MOD_THREAT, SCHOOLS_ALL, 45], [EFFECT_APPLY_AURA, AURA_MOD_DAMAGE_PERCENT_TAKEN, SCHOOLS_ALL, -10], [EFFECT_APPLY_AURA, AURA_MOD_DAMAGE_PERCENT_DONE, SCHOOLS_ALL, -10]], 0],
]
# Form passives (SPELL_LINKS): form -> its passive helper.
FORM_PASSIVES = {"Bladesong Form": "Bladesong", "Wardweave Form": "Wardweave"}
# Trainer: the class quest at 10 gives Wardweave Form free; Mail at 40.
QUEST_SPELLS = {"Wardweave Form": 10}
START = ["Arcane Strike", "Flame Edge"]
# Talent trees' columns and the order the window shows them.
BOOK_TAB = {"Strike": 0, "Edge": 0, "Form": -1, "Spell": 2, "Defence": 1, "Utility": -1}
FORM_TAB = {"Bladesong Form": 0, "Wardweave Form": 1}


HELPER_ICON = {
    "Searing Brand": "burn", "Rime Chill": "frost", "Rime Lance Hold": "frost", "Ward of the Edge": "aegis",
    "Bulwark of Runes": "ward", "Glyph Binding": "ground", "Sigil Silence": "hex", "Unhinging Daze": "stun",
    "Wall of Wards": "presence_hallowed", "Whirling Steel": "cyclone", "Bladesong": "stance_fury", "Wardweave": "stance_bastion",
}
HELPER_TEXT = {
    "Searing Brand": "Burning.",
    "Rime Chill": "Movement slowed.",
    "Rime Lance Hold": "Rooted in place by frost.",
    "Ward of the Edge": "Absorbs damage. Builds with each hit of your Warding Edge.",
    "Bulwark of Runes": "Absorbs damage.",
    "Glyph Binding": "Rooted in place by a glyph.",
    "Sigil Silence": "Silenced.",
    "Unhinging Daze": "Dazed.",
    "Wall of Wards": "Takes a share of nearby allies' damage.",
    "Whirling Steel": "Whirling: moving at half speed.",
    "Bladesong": "Bladesong Form: 10% more damage.",
    "Wardweave": "Wardweave Form: more threat, less damage taken and dealt.",
}


def tables_and_kits(root, by_name):
    """Player tables, start spells, starting kits and the class's own items."""
    # Player tables: each race's warrior rows plus the Human Templar's
    # difference from the Human Man-at-Arms; health and mana as the Templar's.
    tables = json.load(open(os.path.join(root, "data", "classic", "player_tables.json"), encoding="utf8"))
    paladin, warrior = tables["level_stats"]["1-2"], tables["level_stats"]["1-1"]
    level_stats = {}
    for race in RACES:
        rows = tables["level_stats"]["%d-1" % race]
        level_stats["%d-%d" % (race, CLASS_ID)] = [[rows[l][s] + paladin[l][s] - warrior[l][s] for s in range(5)] for l in range(60)]
    class_stats = {str(CLASS_ID): tables["class_stats"]["2"]}
    # Starting kits: the race's classic warrior kit (its clothes, food and
    # Homing Token) with a two-handed sword (the Initiate's Greatsword, below)
    # in place of its weapons and shield (shields come with Wardweave), and
    # the class's proficiencies.
    kits = json.load(open(os.path.join(root, "data", "classic", "characters.json"), encoding="utf8"))
    classic_items = json.load(open(os.path.join(root, "data", "classic", "items.json"), encoding="utf8"))
    def is_weapon(item_id):
        item = classic_items.get(str(item_id), {})
        return item.get("class") == 2 or (item.get("class") == 4 and item.get("subclass") == 6)
    characters = {}
    for race in RACES:
        items = [i for i in kits["%d-1" % race]["items"] if not is_weapon(i[0])]
        items.insert(0, [STARTING_SWORD, 1])
        characters["%d-%d" % (race, CLASS_ID)] = {"items": items, "proficiencies": ["2:7", "2:8", "2:15", "4:0", "4:1", "4:2", "4:6"]}

    sword = dict(classic_items[str(STARTING_SWORD_BASE)])
    sword.update({"entry": STARTING_SWORD, "name": "Initiate's Greatsword", "description": "", "RequiredLevel": 1,
                  "ItemLevel": 1, "Quality": 1, "dmg_min1": 5, "dmg_max1": 9, "delay": 3400, "BuyPrice": 0, "SellPrice": 1})
    return {"items": {str(STARTING_SWORD): sword}, "level_stats": level_stats, "class_stats": class_stats, "characters": characters}
