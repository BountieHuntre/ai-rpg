"""The Lanternbearer's spec for build_class_data.py: how each designed ability
and talent works as spell_template rows, its kit and its stats.

Kindle, Mending Glow, Light of Dawn, Lantern Ward, Flare, Dawnfire, Snuff,
Purge, Rekindle and the rest are read by name in LanternbearerAbilities
(scripts/spells/lanternbearer_abilities.gd), which builds and spends
Kindling; their rows carry the effects ClassRules and the tooltips read
(a heal, an interrupt, an area). Hearthlight, Candlemark, Shroud of Embers
and Torchlit Road are the SpellCaster's, from their effects.
"""
import json
import os

from class_rows import *

DESIGN = "lanternbearer"
CLASS_ID = 13
FAMILY = 15
TRAINER = "lanternbearer"
FIRST_SPELL = 903000
FIRST_TALENT = 9800
FIRST_TREE = 9900
# Every playable race.
RACES = [1, 2, 3, 4, 5, 6, 7, 8]
START_EXTRA = []

HOLY_SCHOOL = 1 << 1
SHADOW_SCHOOL = 1 << 5
EFFECT_HEAL, EFFECT_RESURRECT = 10, 113
AURA_DAMAGE_SHIELD, AURA_TRACK_CREATURES = 15, 44
AURA_MOD_RESISTANCE, AURA_MOD_HEALING_DONE_PCT = 22, 136
AURA_MOD_MANA_REGEN_INTERRUPT, AURA_MOD_POWER_REGEN_PCT = 134, 110
AURA_MOD_DAMAGE_DONE_VERSUS, AURA_MOD_CONFUSE = 168, 5
OP_NOT_LOSE_CASTING_TIME = 9
TARGET_FRIEND, TARGET_ENEMIES_AROUND, TARGET_PARTY = 21, 22, 37
# Creature types as a mask: demons and undead (Scourge of Night).
DEMONS_AND_UNDEAD = (1 << 2) | (1 << 5)
BOLT_SPEED = 24

# One bit per ability, for spell modifiers.
FLAG = {name: 1 << i for i, name in enumerate([
    "Kindle", "Ember Bolt", "Hearthlight", "Lantern Ward", "Candlemark", "Mending Glow", "Snuff", "Purge",
    "Rekindle", "Flare", "Pilgrim's Pace", "Light of Dawn", "Torchlit Road", "Shroud of Embers", "Dawnfire",
    "Beacon", "Kindle Hope", "Lantern's Rest",
    "Hearthstone Lantern", "Gloamward", "Searing Gaze", "Last Light", "Daybreak",
])}
HEALS = ["Kindle", "Hearthlight", "Mending Glow", "Light of Dawn", "Rekindle"]
DAMAGE = ["Ember Bolt", "Candlemark", "Flare", "Dawnfire", "Searing Gaze"]
CASTS = HEALS + DAMAGE


def friend(**more):
    return dict({"school": "holy", "target": TARGET_FRIEND, "range": 40, "gcd": True}, **more)


def enemy(**more):
    return dict({"school": "holy", "target": TARGET_ENEMY, "range": 30, "gcd": True}, **more)


ABILITY = {
    "Kindle": friend(spread=True, effects=[[EFFECT_HEAL, 0, 0]]),
    "Ember Bolt": enemy(spread=True, speed=BOLT_SPEED, effects=[[EFFECT_SCHOOL_DAMAGE, 0, 0]]),
    "Hearthlight": friend(duration=12, ticks=4, effects=[[EFFECT_APPLY_AURA, AURA_PERIODIC_HEAL, 0]]),
    "Lantern Ward": friend(duration=30, effects=[[EFFECT_APPLY_AURA, AURA_SCHOOL_ABSORB, SCHOOLS_ALL]]),
    "Candlemark": enemy(duration=15, ticks=5, effects=[[EFFECT_APPLY_AURA, AURA_PERIODIC_DAMAGE, 0]]),
    "Mending Glow": friend(spread=True, effects=[[EFFECT_HEAL, 0, 0]]),
    "Snuff": enemy(duration=4, gcd=False, effects=[[EFFECT_INTERRUPT, 0, 0]]),
    # Purge: magic (1) and disease (3).
    "Purge": friend(effects=[[EFFECT_DISPEL, 0, 1, 1], [EFFECT_DISPEL, 0, 3, 1]]),
    # Rekindle: health in the first effect, mana in the second (by name).
    "Rekindle": friend(range=30, effects=[[EFFECT_RESURRECT, 0, 0], [EFFECT_DUMMY, 0, 0]]),
    "Flare": {"school": "holy", "radius": 10, "gcd": True, "effects": [[EFFECT_SCHOOL_DAMAGE, 0, 0]], "target_a": TARGET_ENEMIES_AROUND},
    "Pilgrim's Pace": {"school": "holy", "duration": 8, "radius": 30, "gcd": True, "effects": [[EFFECT_APPLY_AURA, AURA_MOD_INCREASE_SPEED, 0, 30]], "target_a": TARGET_PARTY},
    "Light of Dawn": {"school": "holy", "radius": 30, "gcd": True, "effects": [[EFFECT_HEAL, 0, 0]], "target_a": TARGET_PARTY},
    "Torchlit Road": {"school": "holy", "duration": 600, "gcd": True, "effects": [[EFFECT_APPLY_AURA, AURA_TRACK_CREATURES, -1, 0]]},
    "Shroud of Embers": friend(school="fire", duration=600, effects=[[EFFECT_APPLY_AURA, AURA_DAMAGE_SHIELD, 0]]),
    "Dawnfire": enemy(radius=8, effects=[[EFFECT_SCHOOL_DAMAGE, 0, 0]]),
    "Beacon": friend(duration=60, effects=[[EFFECT_APPLY_AURA, AURA_DUMMY, 0]]),
    "Kindle Hope": {"school": "holy", "effects": [[EFFECT_DUMMY, 0, 0, 6]]},
    # Lantern's Rest: a channel out of combat, the party round it eating and
    # drinking (by name).
    "Lantern's Rest": {"school": "holy", "duration": 20, "radius": 20, "channel": True, "gcd": True, "effects": [[EFFECT_DUMMY, 0, 0]]},
}
# Talent abilities: their own rows (cost %, cooldown s, cast, range, effects).
TALENT_ABILITY = {
    "Hearthstone Lantern": {"cost": 5, "cooldown": 60, "school": "holy", "duration": 20, "radius": 10, "effects": [[EFFECT_DUMMY, 0, 0, 1]], "gcd": True},
    "Gloamward": {"cost": 15, "cooldown": 0, "school": "holy", "duration": 600, "radius": 30, "gcd": True, "target_a": TARGET_PARTY,
                  "effects": [[EFFECT_APPLY_AURA, AURA_MOD_RESISTANCE, SHADOW_SCHOOL, 20], [EFFECT_APPLY_AURA, AURA_CONTROL_DURATION_PCT, 0, 30]]},
    "Searing Gaze": {"cost": 8, "cooldown": 12, "school": "holy", "target": TARGET_ENEMY, "range": 30, "duration": 6, "ticks": 3, "gcd": True,
                     "effects": [[EFFECT_APPLY_AURA, AURA_PERIODIC_DAMAGE, 0, 3], [EFFECT_APPLY_AURA, AURA_MOD_DAMAGE_PERCENT_TAKEN, HOLY_SCHOOL, 10]]},
    "Last Light": {"cost": 0, "cooldown": 300, "school": "holy", "target": TARGET_FRIEND, "range": 40, "duration": 8, "effects": [[EFFECT_APPLY_AURA, AURA_DUMMY, 0, 1]], "gcd": True},
    "Daybreak": {"cost": 0, "cooldown": 180, "school": "holy", "radius": 15, "duration": 6, "effects": [[EFFECT_DUMMY, 0, 0, 1]], "gcd": True},
}
# Passive talents: each effect [aura, misc, value index into the design's
# values, mask names for spell modifiers, scale]. "dummy" talents are read by
# name in LanternbearerAbilities and CharacterStats.
TALENT_PASSIVE = {
    # Hearth.
    "Warm Hands": [[AURA_MOD_HEALING_DONE_PCT, 0, 0]],
    "Steady Wick": [[AURA_PCT, OP_COST, 0, HEALS]],
    "Quick Kindling": [[AURA_FLAT, OP_CASTING_TIME, 0, ["Kindle"], -1000]],
    "Long Burn": [[AURA_FLAT, OP_DURATION, 0, ["Hearthlight"], 1000]],
    "Gentle Glow": "dummy",
    "Banked Coals": "dummy",
    "Keeper's Calm": [[AURA_MOD_MANA_REGEN_INTERRUPT, 0, 0]],
    "Gathered Warmth": [[AURA_PCT, OP_ALL_EFFECTS, 0, ["Mending Glow"]], [AURA_FLAT, OP_CASTING_TIME, 0, ["Mending Glow"], -100 / 3]],
    "Lit Window": "dummy",
    "Ember Path": [[AURA_PCT, OP_NOT_LOSE_CASTING_TIME, 0, ["Rekindle", "Mending Glow"]]],
    "Unfailing Flame": "dummy",
    "Hearthkeeper": "dummy",
    "Night Watch": [[AURA_MOD_POWER_REGEN_PCT, 0, 0]],
    "Lightbringer's Grace": [[AURA_DUMMY, 0, 0], [AURA_PCT, OP_COST, 0, ["Light of Dawn"], 4]],
    "Eternal Hearth": "dummy",
    # Vigil.
    "Thick Glass": [[AURA_PCT, OP_ALL_EFFECTS, 0, ["Lantern Ward"]]],
    "Watchful": [[AURA_MOD_TOTAL_STAT_PCT, 4, 0]],
    "Clean Flame": "dummy",
    "Unshaken": [[AURA_PCT, OP_NOT_LOSE_CASTING_TIME, 0, CASTS]],
    "Shadowproof": [[AURA_MOD_DAMAGE_PERCENT_TAKEN, SHADOW_SCHOOL, 0, None, -1]],
    "Wardlight": "dummy",
    "Lingering Ward": [[AURA_FLAT, OP_COOLDOWN, 0, ["Lantern Ward"], -1000]],
    "Bulwark of Light": "dummy",
    "Bright Vigil": [[AURA_FLAT, OP_COOLDOWN, 0, ["Snuff"], -1000]],
    "Undimmed": "dummy",
    "Keeper of the Flame": "dummy",
    "Steadfast Glow": [[AURA_MOD_TOTAL_STAT_PCT, 2, 0]],
    "Pilgrim's Road": "dummy",
    "Shelter of Wicks": "dummy",
    # Ember.
    "Hot Wick": [[AURA_PCT, OP_DAMAGE, 0, ["Ember Bolt"]]],
    "Bright Tinder": [[AURA_MOD_SPELL_CRIT, HOLY_SCHOOL, 0]],
    "Kindled Wrath": "dummy",
    "Deep Burn": [[AURA_FLAT, OP_DURATION, 0, ["Candlemark"], 1000]],
    "Sparks Fly": [[AURA_FLAT, OP_CASTING_TIME, 0, ["Ember Bolt"], -1000]],
    "Scourge of Night": [[AURA_MOD_DAMAGE_DONE_VERSUS, DEMONS_AND_UNDEAD, 0]],
    "Stoked Flames": "dummy",
    "Smoke and Glare": "dummy",
    "Burning Faith": [[AURA_MOD_DAMAGE_PERCENT_DONE, HOLY_SCHOOL, 0]],
    "Torchbearer": [[AURA_PCT, OP_COST, 0, DAMAGE]],
    "Ashes to Ashes": "dummy",
    "Dawnbreak": "dummy",
    "White Heat": [[AURA_PCT, OP_CRIT_DAMAGE_BONUS, 0, DAMAGE]],
    "Burning Hope": "dummy",
    "Sun in a Jar": "dummy",
}
# Spells the abilities and talents put on others: [name, school, duration s,
# effects, stacks]. Their amounts are set as they're put on.
HELPERS = [
    ["Snuffed", "holy", 3, [[EFFECT_APPLY_AURA, AURA_MOD_SILENCE, 0, 0]], 0],
    ["Window Light", "holy", 12, [[EFFECT_APPLY_AURA, AURA_MOD_DAMAGE_PERCENT_TAKEN, SCHOOLS_ALL, -1]], 0],
    ["Lantern's Bulwark", "holy", 30, [[EFFECT_APPLY_AURA, AURA_MOD_BASE_RESISTANCE_PCT, 1, 1]], 0],
    ["Dazzled", "holy", 1, [[EFFECT_APPLY_AURA, AURA_MOD_STUN, 0, 0]], 0],
    ["Undimmed Ward", "holy", 10, [[EFFECT_APPLY_AURA, AURA_SCHOOL_ABSORB, SCHOOLS_ALL, 1]], 0],
    ["Daybreak Flame", "holy", 6, [[EFFECT_APPLY_AURA, AURA_PERIODIC_DAMAGE, 0, 1, 2000]], 0],
    ["Daybreak Warmth", "holy", 6, [[EFFECT_APPLY_AURA, AURA_PERIODIC_HEAL, 0, 1, 2000]], 0],
    ["Hearthstone Warmth", "holy", 2.5, [[EFFECT_APPLY_AURA, AURA_DUMMY, 0, 1]], 0],
    ["Lantern Light", "holy", -1, [[EFFECT_APPLY_AURA, AURA_FLAT, OP_RANGE, 5, 0, "all"]], 0],
    ["Resting by the Lantern", "holy", 3, [[EFFECT_APPLY_AURA, AURA_DUMMY, 0, 1]], 0],
]
HELPER_ICON = {"Snuffed": "boon_quietude", "Window Light": "candle", "Lantern's Bulwark": "ward", "Dazzled": "stun",
               "Undimmed Ward": "ward", "Daybreak Flame": "pillar", "Daybreak Warmth": "heal_gold", "Hearthstone Warmth": "candle",
               "Lantern Light": "candle", "Resting by the Lantern": "presence_hallowed"}
HELPER_TEXT = {
    "Snuffed": "Silenced.",
    "Window Light": "Damage taken lowered.",
    "Lantern's Bulwark": "Armor raised.",
    "Dazzled": "Blinded by the flare.",
    "Undimmed Ward": "Absorbs damage.",
    "Daybreak Flame": "Burning in the lantern's blaze.",
    "Daybreak Warmth": "Healing in the lantern's blaze.",
    "Hearthstone Warmth": "Healing by the lantern's light.",
    "Lantern Light": "Your spells reach 5 yards further while you hold a lantern.",
    "Resting by the Lantern": "Resting by the lantern: regaining health and mana.",
}
FORM_PASSIVES = {}
QUEST_SPELLS = {}
START = ["Kindle", "Ember Bolt"]
# Spellbook tabs by the design's categories: heals on Hearth's, wards on
# Vigil's, fire on Ember's, the rest General.
BOOK_TAB = {"Heal": 0, "Ward": 1, "Fire": 2, "Utility": -1}
FORM_TAB = {}
COST_SCALE = 0.65

# The Lanternbearer's own items: its starting mace and the lanterns (held
# in the off hand), quality picking the lantern's shape
# (HumanoidModel.PROP_SHAPES).
SHRINEKEEPERS_MACE = 903500
MACE_BASE = 36
TIN_LANTERN = 903501
LANTERN_BASE = 15944
# [id, name, required level, item level, quality, intellect, spirit, stamina, price]
LANTERNS = [
    [TIN_LANTERN, "Tin Lantern", 1, 1, 1, 0, 1, 0, 0],
    [903502, "Pilgrim's Horn Lantern", 10, 15, 2, 3, 3, 0, 1800],
    [903503, "Wayshrine Horn Lantern", 20, 25, 2, 5, 5, 2, 5200],
    [903504, "Storm Lantern of the Vigil", 32, 37, 3, 8, 7, 4, 16000],
    [903505, "Dawnkeeper's Shrine Lamp", 50, 58, 4, 14, 13, 8, 60000],
]
# Classic's caster kits for the clothes: the priest's, else the mage's,
# shaman's, druid's or warlock's (races classic gave no priest).
KIT_CLASSES = [5, 8, 7, 11, 9]
# item_template stat types.
STAT_INTELLECT, STAT_SPIRIT, STAT_STAMINA = 5, 6, 7


def tables_and_kits(root, by_name):
    """Player tables, starting kits and the class's own items."""
    # Player tables: each race's warrior rows plus the Human priest's
    # difference from the Human warrior; health and mana as classic's priest.
    tables = json.load(open(os.path.join(root, "data", "classic", "player_tables.json"), encoding="utf8"))
    priest, warrior = tables["level_stats"]["1-5"], tables["level_stats"]["1-1"]
    level_stats = {}
    for race in RACES:
        rows = tables["level_stats"]["%d-1" % race]
        level_stats["%d-%d" % (race, CLASS_ID)] = [[rows[l][s] + priest[l][s] - warrior[l][s] for s in range(5)] for l in range(60)]
    class_stats = {str(CLASS_ID): tables["class_stats"]["5"]}
    # Starting kits: the race's classic caster clothes, food and water, with
    # the Shrinekeeper's Mace and the Tin Lantern; proficiencies: one-handed
    # maces, staves, daggers; cloth and leather, held off-hand things.
    kits = json.load(open(os.path.join(root, "data", "classic", "characters.json"), encoding="utf8"))
    classic_items = json.load(open(os.path.join(root, "data", "classic", "items.json"), encoding="utf8"))
    def is_weapon(item_id):
        item = classic_items.get(str(item_id), {})
        return item.get("class") == 2 or (item.get("class") == 4 and item.get("subclass") == 6) or item.get("InventoryType") == 23
    characters = {}
    for race in RACES:
        kit = next(kits["%d-%d" % (race, c)] for c in KIT_CLASSES if "%d-%d" % (race, c) in kits)
        items = [i for i in kit["items"] if not is_weapon(i[0])]
        items[0:0] = [[SHRINEKEEPERS_MACE, 1], [TIN_LANTERN, 1]]
        characters["%d-%d" % (race, CLASS_ID)] = {"items": items, "proficiencies": ["2:4", "2:10", "2:15", "4:0", "4:1", "4:2"]}

    own = {}
    mace = dict(classic_items[str(MACE_BASE)])
    mace.update({"entry": SHRINEKEEPERS_MACE, "name": "Shrinekeeper's Mace", "description": "", "BuyPrice": 0, "SellPrice": 1,
                 "bonding": 0, "MaxDurability": 20})
    own[str(SHRINEKEEPERS_MACE)] = mace
    for item_id, name, required, item_level, quality, intellect, spirit, stamina, price in LANTERNS:
        lantern = dict(classic_items[str(LANTERN_BASE)])
        stats = [[STAT_INTELLECT, intellect], [STAT_SPIRIT, spirit], [STAT_STAMINA, stamina]]
        lantern.update({"entry": item_id, "name": name, "description": "", "Quality": quality, "RequiredLevel": required,
                        "ItemLevel": item_level, "BuyPrice": price, "SellPrice": price // 4, "bonding": 2 if quality > 1 else 0,
                        "DisenchantID": 0, "stats": [s for s in stats if s[1] > 0], "AllowableClass": -1})
        own[str(item_id)] = lantern
    return {"items": own, "level_stats": level_stats, "class_stats": class_stats, "characters": characters}
