"""The Gravecaller's spec for build_class_data.py: how each designed ability
and talent works as spell_template rows, its kit and its stats.

Bolts, curses, drains, snares, fear, roots and the interrupt are rows the
SpellCaster carries out from their effects; the thrall (raising, dismissing,
mending, its own pet-bar abilities), Grave Dust spenders, the areas and
talents with rules of their own are read by name in GravecallerAbilities
(scripts/spells/gravecaller_abilities.gd).
"""
import json
import os

from class_rows import *

DESIGN = "gravecaller"
CLASS_ID = 12
FAMILY = 14
TRAINER = "gravecaller"
FIRST_SPELL = 902000
FIRST_TALENT = 9600
FIRST_TREE = 9700
# Every playable race.
RACES = [1, 2, 3, 4, 5, 6, 7, 8]
START_EXTRA = []
# Cloth only: no Mail at 40.
MAIL_AT = None

SHADOW_SCHOOL = 1 << 5
# Ground targets: an area placed with the mouse (SpellDB.GROUND_TARGETS).
TARGET_AREA_INSTANT = 16
AURA_PERIODIC_LEECH = 53
AURA_MOD_RESISTANCE = 22
AURA_MOD_HEALING_PCT = 118
# How fast its bolts fly, yards a second.
BOLT_SPEED = 20

# One bit per ability, for spell modifiers.
FLAG = {name: 1 << i for i, name in enumerate([
    "Grave Bolt", "Raise Thrall", "Rot", "Bone Armor", "Siphon", "Mend Bones", "Grave Chill", "Dread Howl",
    "Hush of the Grave", "Wither", "Soul Tap", "Corpse Burst", "Bone Prison", "Plague Cloud", "Deathknell",
    "Unhallowed Ground", "Dismiss Thrall", "Bone Strike", "Rattle", "Shield Wall",
    "Ossuary", "Pestilence", "Blight", "Death Coil", "Soul Harvest",
])}
CURSES = ["Rot", "Grave Chill", "Wither", "Plague Cloud", "Unhallowed Ground"]
SHADOW_SPELLS = ["Grave Bolt", "Rot", "Siphon", "Wither", "Corpse Burst", "Plague Cloud", "Deathknell", "Unhallowed Ground", "Death Coil"]
DOTS = ["Rot", "Wither", "Siphon", "Plague Cloud", "Unhallowed Ground"]


def spell(**more):
    return dict({"school": "shadow", "target": TARGET_ENEMY, "range": 30, "gcd": True}, **more)


ABILITY = {
    "Grave Bolt": spell(spread=True, speed=BOLT_SPEED, effects=[[EFFECT_SCHOOL_DAMAGE, 0, 0]]),
    "Raise Thrall": {"school": "shadow", "gcd": True, "effects": [[EFFECT_DUMMY, 0, 0]]},
    "Rot": spell(duration=18, ticks=6, dispel=2, effects=[[EFFECT_APPLY_AURA, AURA_PERIODIC_DAMAGE, 0]]),
    "Bone Armor": {"school": "shadow", "duration": 1800, "gcd": True, "effects": [[EFFECT_APPLY_AURA, AURA_MOD_RESISTANCE, 1]]},
    "Siphon": spell(duration=5, ticks=5, channel=True, effects=[[EFFECT_APPLY_AURA, AURA_PERIODIC_LEECH, 0]]),
    # Mend Bones: a channel healing the thrall, a tick a second (by name).
    "Mend Bones": {"school": "shadow", "range": 30, "duration": 10, "channel": True, "gcd": True, "effects": [[EFFECT_DUMMY, 0, 0]]},
    "Grave Chill": spell(duration=12, dispel=2, effects=[[EFFECT_APPLY_AURA, AURA_MOD_DECREASE_SPEED, 0, -30]]),
    "Dread Howl": spell(range=20, duration=8, mechanic=5, effects=[[EFFECT_APPLY_AURA, AURA_MOD_FEAR, 0, 0]]),
    "Hush of the Grave": spell(duration=4, gcd=False, effects=[[EFFECT_INTERRUPT, 0, 0]]),
    "Wither": spell(duration=120, ticks=40, dispel=2, effects=[[EFFECT_APPLY_AURA, AURA_PERIODIC_DAMAGE, 0], [EFFECT_APPLY_AURA, AURA_MOD_DAMAGE_PERCENT_DONE, 127, -10]]),
    "Soul Tap": {"school": "shadow", "gcd": True, "effects": [[EFFECT_DUMMY, 0, 0]]},
    # Corpse Burst: on a corpse, its Grave Dust spent (by name).
    "Corpse Burst": {"school": "shadow", "range": 30, "radius": 8, "gcd": True, "effects": [[EFFECT_DUMMY, 0, 0]]},
    "Bone Prison": spell(duration=10, mechanic=7, effects=[[EFFECT_APPLY_AURA, AURA_MOD_ROOT, 0, 0]]),
    # Plague Cloud: placed with the mouse, a tick a second for 10 sec (by name).
    "Plague Cloud": spell(radius=8, duration=10, target_a=TARGET_AREA_INSTANT, effects=[[EFFECT_DUMMY, 0, 0]]),
    "Deathknell": spell(speed=BOLT_SPEED, effects=[[EFFECT_SCHOOL_DAMAGE, 0, 0]]),
    # Unhallowed Ground: round the caster, a tick a second (by name).
    "Unhallowed Ground": {"school": "shadow", "radius": 8, "duration": 10, "gcd": True, "effects": [[EFFECT_DUMMY, 0, 0]]},
    "Dismiss Thrall": {"school": "shadow", "effects": [[EFFECT_DUMMY, 0, 0]]},
    # The thrall's own (`pet`): on its pet bar, paid in focus, learned by
    # its owner's level (GravecallerAbilities.thrall_spells), never trained.
    "Bone Strike": {"school": "physical", "target": TARGET_ENEMY, "range": 5, "pet": True, "effects": [[EFFECT_DUMMY, 0, 0]]},
    "Rattle": {"school": "physical", "target": TARGET_ENEMY, "range": 5, "duration": 3, "pet": True, "effects": [[EFFECT_ATTACK_ME, 0, 0], [EFFECT_APPLY_AURA, AURA_MOD_TAUNT, 0]]},
    "Shield Wall": {"school": "physical", "duration": 8, "pet": True, "negate": True, "effects": [[EFFECT_APPLY_AURA, AURA_MOD_DAMAGE_PERCENT_TAKEN, 127, 0]]},
}
# Talent abilities: their own rows (cost %, cooldown s, cast, range, effects).
TALENT_ABILITY = {
    "Ossuary": {"cost": 0, "cooldown": 300, "school": "shadow", "effects": [[EFFECT_DUMMY, 0, 0, 60]], "gcd": True},
    "Pestilence": {"cost": 10, "cooldown": 10, "school": "shadow", "target": TARGET_ENEMY, "range": 30, "radius": 10, "effects": [[EFFECT_DUMMY, 0, 0, 0]], "gcd": True},
    "Blight": {"cost": 0, "cooldown": 120, "school": "shadow", "target": TARGET_ENEMY, "range": 30, "radius": 10, "effects": [[EFFECT_DUMMY, 0, 0, 0]], "gcd": True},
    "Death Coil": {"cost": 14, "cooldown": 120, "school": "shadow", "target": TARGET_ENEMY, "range": 30, "effects": [[EFFECT_DUMMY, 0, 0, 0]], "gcd": True},
    "Soul Harvest": {"cost": 0, "cooldown": 180, "school": "shadow", "radius": 30, "effects": [[EFFECT_DUMMY, 0, 0, 0]], "gcd": True},
}
# Passive talents: each effect [aura, misc, value index into the design's
# values, mask names for spell modifiers, scale]. "dummy" talents are read by
# name in GravecallerAbilities, Pet and CharacterStats.
TALENT_PASSIVE = {
    # Bone: the thrall's own numbers come from these (Pet.apply_stats).
    "Thick Bones": "dummy",
    "Grave Strength": "dummy",
    "Bonemeal": [[AURA_PCT, OP_ALL_EFFECTS, 0, ["Mend Bones"]]],
    "Rattling Bones": "dummy",
    "Hollow Ribs": "dummy",
    "Bound Soul": "dummy",
    "Bonewarden": "dummy",
    "Dead Weight": "dummy",
    "Undying Servant": "dummy",
    "Marrow Feast": "dummy",
    "Grave Bond": "dummy",
    "Unbreakable": "dummy",
    "Ancient Bones": "dummy",
    "Cold Hands": "dummy",
    "Master of Bones": "dummy",
    # Rot.
    "Creeping Rot": [[AURA_PCT, OP_DOT, 0, ["Rot"]]],
    "Black Tongue": [[AURA_PCT, OP_COST, 0, CURSES, -1]],
    "Lingering Decay": [[AURA_FLAT, OP_DURATION, 0, ["Rot", "Wither"], 1000]],
    "Bitter Chill": [[AURA_FLAT, OP_ALL_EFFECTS, 0, ["Grave Chill"], -1]],
    "Putrefaction": "dummy",
    "Carrion Feast": "dummy",
    "Weakened Flesh": "dummy",
    "Fester": [[AURA_PCT, OP_DOT, 0, DOTS]],
    "Graveyard Earth": [[AURA_FLAT, OP_DURATION, 0, ["Unhallowed Ground"], 1000]],
    "Plaguebearer": "dummy",
    "Soul Rot": "dummy",
    "Hungry Grave": "dummy",
    "Malice": [[AURA_MOD_DAMAGE_PERCENT_DONE, SHADOW_SCHOOL, 0]],
    "Deep Rot": "dummy",
    # Shade.
    "Dark Bolt": [[AURA_PCT, OP_DAMAGE, 0, ["Grave Bolt"]]],
    "Quick Hands": [[AURA_FLAT, OP_CASTING_TIME, 0, ["Grave Bolt"], -1000]],
    "Deep Drink": "dummy",
    "Cold Gaze": [[AURA_MOD_SPELL_CRIT, SHADOW_SCHOOL, 0]],
    "Unseen Hand": [[AURA_MOD_THREAT, SCHOOLS_ALL, 0, None, -1]],
    "Shadow Weaving": "dummy",
    "Tomb Silence": "dummy",
    "Grave Lord": [[AURA_PCT, OP_CRIT_DAMAGE_BONUS, 0, SHADOW_SPELLS]],
    "Corpse Light": [[AURA_PCT, OP_DAMAGE, 0, ["Corpse Burst"]]],
    "Soul Tax": "dummy",
    "Final Word": "dummy",
    "Gloom": "dummy",
    "Hollow Eyes": [[AURA_FLAT, OP_COOLDOWN, 0, ["Dread Howl"], -1000]],
    "Grave Mastery": [[AURA_MOD_DAMAGE_PERCENT_DONE, SHADOW_SCHOOL, 0]],
}
# Spells the abilities and talents put on others: [name, school, duration s,
# effects, stacks]. Their amounts are set as they're put on.
HELPERS = [
    ["Shadow Weaving", "shadow", 12, [[EFFECT_APPLY_AURA, AURA_MOD_DAMAGE_PERCENT_TAKEN, SHADOW_SCHOOL, 1]], 5],
    ["Dead Weight", "physical", 2, [[EFFECT_APPLY_AURA, AURA_MOD_STUN, 0, 0]], 0],
    ["Cold Hands", "frost", 4, [[EFFECT_APPLY_AURA, AURA_MOD_DECREASE_SPEED, 0, -10]], 0],
    ["Tomb Silence", "shadow", 3, [[EFFECT_APPLY_AURA, AURA_MOD_SILENCE, 0, 0]], 0],
    ["Weakened Flesh", "shadow", 120, [[EFFECT_APPLY_AURA, AURA_MOD_TOTAL_STAT_PCT, 2, -3]], 0],
    ["Coil of Dread", "shadow", 3, [[EFFECT_APPLY_AURA, AURA_MOD_FEAR, 0, 0]], 0],
    ["Unhallowed", "shadow", 2, [[EFFECT_APPLY_AURA, AURA_MOD_HEALING_PCT, 0, -50]], 0],
]
HELPER_ICON = {"Shadow Weaving": "shadow", "Dead Weight": "stun", "Cold Hands": "frost", "Tomb Silence": "boon_quietude",
               "Weakened Flesh": "hex", "Coil of Dread": "fear", "Unhallowed": "ground"}
HELPER_TEXT = {
    "Shadow Weaving": "Shadow damage taken increased.",
    "Dead Weight": "Stunned.",
    "Cold Hands": "Movement slowed.",
    "Tomb Silence": "Silenced.",
    "Weakened Flesh": "Stamina lowered.",
    "Coil of Dread": "Fleeing in horror.",
    "Unhallowed": "Healing taken lowered.",
}
FORM_PASSIVES = {}
QUEST_SPELLS = {}
START = ["Grave Bolt", "Raise Thrall", "Dismiss Thrall"]
# Spellbook tabs by the design's categories: the thrall's on Bone's, curses
# on Rot's, shadow spells on Shade's, the rest General.
BOOK_TAB = {"Thrall": 0, "Curse": 1, "Shadow": 2, "Utility": -1, "Pet bar": 0}
FORM_TAB = {}
COST_SCALE = 0.8

# The wand every Gravecaller starts with: the game's own, a level 1 wand made
# from classic's Lesser Magic Wand, weaker; ItemDB merges the class file's items.
BONE_WAND = 902500
BONE_WAND_BASE = 11287
STARTING_DAGGER = 2092
# Classic's caster kits for the clothes: the warlock's, else the mage's,
# priest's, shaman's or druid's (races classic gave no warlock).
KIT_CLASSES = [9, 8, 5, 7, 11]


def tables_and_kits(root, by_name):
    """Player tables, starting kits and the class's own items."""
    # Player tables: each race's warrior rows plus the Undead warlock's
    # difference from the Undead warrior; health and mana as classic's warlock.
    tables = json.load(open(os.path.join(root, "data", "classic", "player_tables.json"), encoding="utf8"))
    warlock, warrior = tables["level_stats"]["5-9"], tables["level_stats"]["5-1"]
    level_stats = {}
    for race in RACES:
        rows = tables["level_stats"]["%d-1" % race]
        level_stats["%d-%d" % (race, CLASS_ID)] = [[rows[l][s] + warlock[l][s] - warrior[l][s] for s in range(5)] for l in range(60)]
    class_stats = {str(CLASS_ID): tables["class_stats"]["9"]}
    # Starting kits: the race's classic caster clothes, food and water, with
    # a dagger and the Bone Wand; proficiencies: daggers, staves, one-handed
    # swords, wands; cloth.
    kits = json.load(open(os.path.join(root, "data", "classic", "characters.json"), encoding="utf8"))
    classic_items = json.load(open(os.path.join(root, "data", "classic", "items.json"), encoding="utf8"))
    def is_weapon(item_id):
        item = classic_items.get(str(item_id), {})
        return item.get("class") == 2 or (item.get("class") == 4 and item.get("subclass") == 6)
    characters = {}
    for race in RACES:
        kit = next(kits["%d-%d" % (race, c)] for c in KIT_CLASSES if "%d-%d" % (race, c) in kits)
        items = [i for i in kit["items"] if not is_weapon(i[0])]
        items[0:0] = [[STARTING_DAGGER, 1], [BONE_WAND, 1]]
        characters["%d-%d" % (race, CLASS_ID)] = {"items": items, "proficiencies": ["2:15", "2:10", "2:7", "2:19", "4:0", "4:1"]}

    wand = dict(classic_items[str(BONE_WAND_BASE)])
    wand.update({"entry": BONE_WAND, "name": "Bone Wand", "description": "", "RequiredLevel": 1,
                 "ItemLevel": 1, "Quality": 1, "dmg_min1": 3, "dmg_max1": 6, "dmg_type1": 5, "delay": 1800,
                 "BuyPrice": 0, "SellPrice": 1, "bonding": 0, "MaxDurability": 20})
    return {"items": {str(BONE_WAND): wand}, "level_stats": level_stats, "class_stats": class_stats, "characters": characters}
