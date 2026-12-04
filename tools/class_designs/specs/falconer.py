"""The Falconer's spec for build_class_data.py: how each designed ability and
talent works as spell_template rows, its kit and its stats.

Shots are ranged abilities (DmgClass 3) that RangedAbilities carries out from
their effects: weapon damage plus an amount, debuff shots, ground rain;
traps summon a trap whose own spell is made here a rank at a time. The
falcon's commands, multi-target shots and talents with rules of their own
are read by name in FalconerAbilities (scripts/spells/falconer_abilities.gd).
"""
import json
import os

from class_rows import *

DESIGN = "falconer"
CLASS_ID = 6
FAMILY = 13
TRAINER = "falconer"
FIRST_SPELL = 901000
FIRST_TALENT = 9200
FIRST_TREE = 9300
# Every playable race.
RACES = [1, 2, 3, 4, 5, 6, 7, 8]
# Start spells besides the first ranks of START: none (no Parry).
START_EXTRA = []

SHOT_RANGE = 35
# Ranged weapons (bows, guns, thrown, crossbows): a talent needing one is
# for ranged attacks only (Combatant.ranged_only).
RANGED_WEAPONS = (1 << 2) | (1 << 3) | (1 << 16) | (1 << 18)
# One-handed axes and daggers, for Hatchet Work.
HAND_WEAPONS = (1 << 0) | (1 << 15)
# Creature types as a mask: beasts and humanoids (Bloodhound).
BEASTS_AND_HUMANOIDS = (1 << 0) | (1 << 6)
TRAP_CATEGORY = 901

# One bit per ability, for spell modifiers.
FLAG = {name: 1 << i for i, name in enumerate([
    "Steady Shot", "Talons", "Quarry", "Barbed Arrow", "Mend Feathers", "Stoop", "Snare Trap", "Screech",
    "Pinning Shot", "Thorn Trap", "Hood", "Volley", "Fleet Foot", "Aimed Shot", "Smoke Trap", "Spread Shot",
    "Startle", "Hawk's Eye", "Hooded Fury", "Piercing Arrow", "Wingbeat", "Talon Storm", "Hail of Arrows",
    "Lay of the Land", "Harry", "Signal Arrow", "Hushing Arrow", "Stillness",
])}
SHOTS = ["Steady Shot", "Barbed Arrow", "Pinning Shot", "Aimed Shot", "Spread Shot", "Piercing Arrow", "Volley", "Signal Arrow", "Hushing Arrow"]
# Abilities added after the class was first built: their rows come after
# everything else (build_class_data.py), so saved characters' spell ids hold.
ADDED_LATER = ["Harry", "Signal Arrow", "Hushing Arrow", "Stillness"]
# The magnitude of a hit-chance aura (SPELL_AURA_MOD_HIT_CHANCE).
AURA_MOD_HIT_CHANCE = 54
TRAPS = ["Snare Trap", "Thorn Trap", "Smoke Trap"]

SHOT = {"school": "physical", "target": TARGET_ENEMY, "range": SHOT_RANGE, "dmg_class": DMG_CLASS_RANGED, "gcd": True}


def shot(**more):
    return dict(SHOT, **more)


def trap(name, duration, effects, **more):
    return {"school": "physical", "category": TRAP_CATEGORY, "gcd": True,
            "trap": dict({"name": name, "duration": duration, "effects": effects}, **more)}


ABILITY = {
    "Steady Shot": shot(effects=[[EFFECT_WEAPON_DAMAGE_PLUS, 0, 0]]),
    "Talons": {"school": "physical", "target": TARGET_ENEMY, "range": 40, "effects": [[EFFECT_DUMMY, 0, 0]]},
    "Quarry": {"school": "physical", "target": TARGET_ENEMY, "range": 50, "duration": 120, "effects": [[EFFECT_APPLY_AURA, AURA_MOD_DAMAGE_TAKEN, 1]], "gcd": True},
    "Barbed Arrow": shot(duration=15, ticks=5, mechanic=15, effects=[[EFFECT_APPLY_AURA, AURA_PERIODIC_DAMAGE, 0]]),
    "Mend Feathers": {"school": "nature", "range": 40, "duration": 10, "channel": True, "effects": [[EFFECT_DUMMY, 0, 0]]},
    # The falcon's own (`pet`): on its pet bar, paid in focus, learned by
    # its owner's level (FalconerAbilities.falcon_spells), never trained.
    "Stoop": {"school": "physical", "target": TARGET_ENEMY, "range": 40, "pet": True, "effects": [[EFFECT_DUMMY, 0, 0]]},
    "Snare Trap": trap("Snared", 8, [[EFFECT_APPLY_AURA, AURA_MOD_ROOT, 0, 0]], icon="hobble", text="Rooted by a snare."),
    "Screech": {"school": "physical", "target": TARGET_ENEMY, "range": 40, "duration": 3, "pet": True, "effects": [[EFFECT_INTERRUPT, 0, 0], [EFFECT_APPLY_AURA, AURA_MOD_TAUNT, 0]]},
    "Pinning Shot": shot(duration=10, effects=[[EFFECT_APPLY_AURA, AURA_MOD_DECREASE_SPEED, 0, -50]]),
    "Thorn Trap": trap("Thorns", 15, [[EFFECT_PERSISTENT_AREA_AURA, AURA_PERIODIC_DAMAGE, 0]], radius=5, ticks=15, icon="bleed", text="Bleeding from thorns."),
    "Hood": {"school": "physical", "pet": True, "effects": [[EFFECT_DUMMY, 0, 0]]},
    # Harry: the target's chance to hit lowered (a negative hit aura on it).
    "Harry": {"school": "physical", "target": TARGET_ENEMY, "range": 5, "duration": 8, "pet": True, "negate": True,
              "effects": [[EFFECT_APPLY_AURA, AURA_MOD_HIT_CHANCE, 0]]},
    # Signal Arrow's mark for the falcon and Hushing Arrow's interrupt are
    # FalconerAbilities'; Stillness halves threat there too.
    "Signal Arrow": shot(effects=[[EFFECT_WEAPON_DAMAGE_PLUS, 0, 0]]),
    "Hushing Arrow": shot(effects=[[EFFECT_INTERRUPT, 0, 0]]),
    "Stillness": {"school": "physical", "duration": 6, "effects": [[EFFECT_APPLY_AURA, AURA_MOD_DODGE_PERCENT, 0, 15]]},
    "Volley": shot(gcd=True, channel=True, duration=6, radius=8, ticks=6, target_a=TARGET_GROUND_CHANNELED,
                   effects=[[EFFECT_PERSISTENT_AREA_AURA, AURA_PERIODIC_DAMAGE, 0]]),
    "Fleet Foot": {"school": "physical", "duration": 6, "effects": [[EFFECT_APPLY_AURA, AURA_MOD_INCREASE_SPEED, 0, 40]]},
    "Aimed Shot": shot(effects=[[EFFECT_WEAPON_DAMAGE_PLUS, 0, 0]]),
    "Smoke Trap": trap("Smoke Blind", 10, [[EFFECT_APPLY_AURA, AURA_MOD_CONFUSE, 0, 0]], aura_flags=AURA_INTERRUPT_DAMAGE, icon="cyclone", text="Blinded by smoke."),
    "Spread Shot": shot(radius=8, effects=[[EFFECT_WEAPON_DAMAGE_PLUS, 0, 0]]),
    "Startle": {"school": "physical", "radius": 10, "duration": 6, "creature_type": 1, "effects": [[EFFECT_APPLY_AURA, AURA_MOD_FEAR, 0, 0]], "gcd": True},
    "Hawk's Eye": {"school": "physical", "range": 100, "duration": 60, "channel": True, "effects": [[EFFECT_ADD_FARSIGHT, 0, 0]]},
}
# Talent abilities: their own rows (cost %, cooldown s, cast, range, effects).
TALENT_ABILITY = {
    "Hooded Fury": {"cost": 0, "cooldown": 120, "school": "physical", "duration": 15, "effects": [[EFFECT_APPLY_AURA, AURA_DUMMY, 0, 40]]},
    "Piercing Arrow": dict(SHOT, cost=6, cooldown=10, effects=[[EFFECT_WEAPON_DAMAGE_PLUS, 0, 0, 0]], radius=30),
    "Wingbeat": {"cost": 5, "cooldown": 20, "school": "physical", "effects": [[EFFECT_DUMMY, 0, 0, 15]]},
    "Talon Storm": {"cost": 0, "cooldown": 120, "school": "physical", "target": TARGET_ENEMY, "range": 40, "radius": 8, "effects": [[EFFECT_DUMMY, 0, 0, 3]], "gcd": True},
    "Hail of Arrows": {"cost": 0, "cooldown": 60, "school": "physical", "duration": 20, "charges": 3, "effects": [[EFFECT_APPLY_AURA, AURA_DUMMY, 0, 3]]},
    "Lay of the Land": {"cost": 0, "cooldown": 180, "school": "physical", "duration": 20, "effects": [[EFFECT_APPLY_AURA, AURA_DUMMY, 0, 2]]},
}
# Passive talents: each effect [aura, misc, value index into the design's
# values, mask names for spell modifiers, scale, stances, weapon subclasses].
# "dummy" talents are read by name in FalconerAbilities, Pet and CharacterStats.
TALENT_PASSIVE = {
    # Aerie: the falcon's own numbers come from these (Pet.apply_stats).
    "Fed Well": "dummy",
    "Sharp Talons": "dummy",
    "High Circling": [[AURA_FLAT, OP_COOLDOWN, 0, ["Stoop"], -1000]],
    "Trained Eye": "dummy",
    "Bond of the Glove": [[AURA_PCT, OP_ALL_EFFECTS, 0, ["Mend Feathers"]]],
    "Twin Wings": "dummy",
    "Screaming Dive": "dummy",
    "One Mind": [[AURA_MOD_TOTAL_STAT_PCT, 1, 0]],
    "Watchful Wings": "dummy",
    "Swift Return": "dummy",
    "Kindred Spirit": "dummy",
    "Hunter's Bond": "dummy",
    "Old Feathers": "dummy",
    "Sky Lord": "dummy",
    # Fletching.
    "Straight Shafts": [[AURA_MOD_CRIT, 0, 0, None, 1, 0, RANGED_WEAPONS]],
    "Steady Hands": [[AURA_PCT, OP_DAMAGE, 0, ["Steady Shot"]]],
    "Long Draw": [[AURA_FLAT, OP_RANGE, 0, SHOTS]],
    "Barbed Heads": [[AURA_FLAT, OP_DURATION, 0, ["Barbed Arrow"], 1000]],
    "Light Feet": [[AURA_MOD_INCREASE_SPEED, 0, 0]],
    "Swift Nock": [[AURA_MOD_RANGED_HASTE, 0, 0]],
    "Patient Aim": [[AURA_FLAT, OP_CASTING_TIME, 0, ["Aimed Shot"], -1000]],
    "Mortal Shots": [[AURA_PCT, OP_CRIT_DAMAGE_BONUS, 0, SHOTS]],
    "Light Quivers": [[AURA_PCT, OP_COST, 0, SHOTS, -1]],
    "Pinning": [[AURA_FLAT, OP_DURATION, 0, ["Pinning Shot"], 1000]],
    "Deadeye": "dummy",
    "Crosswind": [[AURA_PCT, OP_DOT, 0, ["Volley"]]],
    "Fletcher's Pride": "dummy",
    "Marksman's Calm": "dummy",
    # Wildcraft.
    "Woodwise": [[AURA_PCT, OP_ALL_EFFECTS, 0, TRAPS], [AURA_PCT, OP_DURATION, 0, TRAPS]],
    "Hide and Seek": [[AURA_MOD_DETECT_RANGE, 0, 0, None, -1]],
    "Quick Set": [[AURA_FLAT, OP_COOLDOWN, 0, TRAPS, -1000]],
    "Thick Hide": [[AURA_MOD_BASE_RESISTANCE_PCT, 1, 0]],
    "Hatchet Work": [[AURA_MOD_DAMAGE_PERCENT_DONE, 1, 0, None, 1, 0, HAND_WEAPONS]],
    "Survivalist": [[AURA_MOD_TOTAL_STAT_PCT, 2, 0]],
    "Cold Trail": "dummy",
    "Trapper": "dummy",
    "Barbed Wire": "dummy",
    "Clever Escapes": [[AURA_FLAT, OP_COOLDOWN, 0, ["Wingbeat"], -1000]],
    "Wild Snare": "dummy",
    "Lucky Feather": [[AURA_MOD_DODGE_PERCENT, 0, 0]],
    "Bloodhound": [[AURA_MOD_DAMAGE_DONE_VERSUS, BEASTS_AND_HUMANOIDS, 0]],
    "Dead Fall": "dummy",
}
# Spells the abilities and talents put on others: [name, school, duration s,
# effects, stacks].
HELPERS = [
    ["Screaming Dive", "physical", 2, [[EFFECT_APPLY_AURA, AURA_MOD_STUN, 0, 0]], 0],
    ["Cold Trail", "frost", 6, [[EFFECT_APPLY_AURA, AURA_MOD_DECREASE_SPEED, 0, -10]], 0],
    ["Barbed Wire", "physical", 6, [[EFFECT_APPLY_AURA, AURA_PERIODIC_DAMAGE, 0, 1, 2000]], 0],
    ["Dead Fall", "physical", 15, [[EFFECT_APPLY_AURA, AURA_MOD_DAMAGE_PERCENT_TAKEN, 127, 2]], 0],
    ["Watchful Wings", "physical", 10, [[EFFECT_APPLY_AURA, AURA_MOD_DAMAGE_PERCENT_DONE, 127, -5]], 0],
]
HELPER_ICON = {"Screaming Dive": "stun", "Cold Trail": "frost", "Barbed Wire": "bleed", "Dead Fall": "stone", "Watchful Wings": "shout_red"}
HELPER_TEXT = {
    "Screaming Dive": "Stunned.",
    "Cold Trail": "Movement slowed.",
    "Barbed Wire": "Bleeding.",
    "Dead Fall": "Damage taken increased.",
    "Watchful Wings": "Damage dealt lowered.",
}
FORM_PASSIVES = {}
QUEST_SPELLS = {}
START = ["Steady Shot", "Talons"]
# It has more ranks to train early than the Spellsword, so each costs less
# (ClassRules: training costs at most half what a character has made).
COST_SCALE = 0.8
# Spellbook tabs by the design's categories: the falcon's on Aerie's, shots
# on Fletching's, traps on Wildcraft's, the rest General.
BOOK_TAB = {"Falcon": 0, "Shot": 1, "Trap": 2, "Utility": -1, "Pet bar": 0}
FORM_TAB = {}

# The bow and hand axe every Falconer starts with: classic's Weathered
# Shortbow and Chipped Hatchet (renamed in the item data).
STARTING_BOW = 2504
STARTING_AXE = 37


def tables_and_kits(root, by_name):
    """Player tables, starting kits and the class's own items."""
    # Player tables: each race's warrior rows plus the Dwarf hunter's
    # difference from the Dwarf warrior; health and mana as classic's hunter.
    tables = json.load(open(os.path.join(root, "data", "classic", "player_tables.json"), encoding="utf8"))
    hunter, warrior = tables["level_stats"]["3-3"], tables["level_stats"]["3-1"]
    level_stats = {}
    for race in RACES:
        rows = tables["level_stats"]["%d-1" % race]
        level_stats["%d-%d" % (race, CLASS_ID)] = [[rows[l][s] + hunter[l][s] - warrior[l][s] for s in range(5)] for l in range(60)]
    class_stats = {str(CLASS_ID): tables["class_stats"]["3"]}
    # Starting kits: the race's classic warrior kit (its clothes, food and
    # Homing Token) with a bow and a hand axe in place of its weapons, and
    # the class's proficiencies: one-handed axes, daggers, bows, crossbows,
    # thrown; cloth and leather.
    kits = json.load(open(os.path.join(root, "data", "classic", "characters.json"), encoding="utf8"))
    classic_items = json.load(open(os.path.join(root, "data", "classic", "items.json"), encoding="utf8"))
    def is_weapon(item_id):
        item = classic_items.get(str(item_id), {})
        return item.get("class") == 2 or (item.get("class") == 4 and item.get("subclass") == 6)
    characters = {}
    for race in RACES:
        items = [i for i in kits["%d-1" % race]["items"] if not is_weapon(i[0])]
        items[0:0] = [[STARTING_BOW, 1], [STARTING_AXE, 1]]
        characters["%d-%d" % (race, CLASS_ID)] = {"items": items, "proficiencies": ["2:0", "2:15", "2:2", "2:18", "2:16", "4:0", "4:1", "4:2"]}
    return {"items": {}, "level_stats": level_stats, "class_stats": class_stats, "characters": characters}
