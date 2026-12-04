"""What every class's generated data shares: spell_template numbers, the
index tables, trainer costs and row helpers (build_class_data.py, specs/)."""

# What a spell costs at the trainer by the level it's learned at: classic's
# class trainers' (the Templar's list), written here since the classic
# classes are gone; levels 2 and 4 cheaper than classic's (2c, 50c), so the
# first visits cost under half of what a new character has made
# (ClassRules' cost rule).
TRAINER_COSTS = {1: 10, 2: 2, 4: 50, 6: 100, 8: 100, 10: 300, 12: 1000, 14: 2000, 16: 3000, 18: 3500, 20: 4000,
                 22: 4000, 24: 5000, 26: 6000, 28: 9000, 30: 11000, 32: 12000, 34: 13000, 36: 14000, 38: 16000,
                 40: 20000, 42: 21000, 44: 22000, 46: 24000, 48: 26000, 50: 28000, 52: 46000, 54: 40000,
                 56: 42000, 58: 44000, 60: 46000}

# spell_template values used here (as SpellDB names them).
SCHOOL = {"physical": 0, "holy": 1, "fire": 2, "nature": 3, "frost": 4, "shadow": 5, "arcane": 6}
EFFECT_SCHOOL_DAMAGE, EFFECT_DUMMY, EFFECT_APPLY_AURA = 2, 3, 6
EFFECT_DISPEL, EFFECT_INTERRUPT, EFFECT_PROFICIENCY = 38, 68, 60
EFFECT_ATTACK_ME, EFFECT_WEAPON_DAMAGE = 114, 17
EFFECT_PERSISTENT_AREA_AURA, EFFECT_SUMMON_OBJECT, EFFECT_ADD_FARSIGHT = 27, 104, 72
EFFECT_WEAPON_DAMAGE_PLUS = 58  # weapon damage plus an amount (shots, RangedAbilities)
AURA_PERIODIC_HEAL, AURA_MOD_FEAR, AURA_MOD_CONFUSE = 8, 7, 5
AURA_MOD_INCREASE_SPEED, AURA_MOD_DODGE_PERCENT, AURA_MOD_DETECT_RANGE = 31, 49, 91
AURA_MOD_DAMAGE_TAKEN, AURA_MOD_RANGED_HASTE, AURA_MOD_DAMAGE_DONE_VERSUS = 14, 140, 168
AURA_MOD_INCREASE_HEALTH_PERCENT = 133
OP_DOT, OP_CRIT_DAMAGE_BONUS = 22, 15
TARGET_GROUND_CHANNELED = 28
AURA_INTERRUPT_DAMAGE = 0x2
DMG_CLASS_RANGED = 3
# A pet's abilities are paid in focus (SpellDB.POWER_FOCUS).
POWER_FOCUS = 2
AURA_DUMMY, AURA_MOD_STUN, AURA_MOD_TAUNT, AURA_MOD_ROOT = 4, 12, 11, 26
AURA_MOD_DAMAGE_PERCENT_DONE, AURA_MOD_DAMAGE_PERCENT_TAKEN = 79, 87
AURA_MOD_DECREASE_SPEED, AURA_PERIODIC_DAMAGE = 33, 3
AURA_SCHOOL_ABSORB, AURA_MOD_SHAPESHIFT, AURA_MOD_THREAT = 69, 36, 10
AURA_MOD_PARRY, AURA_MOD_CRIT, AURA_MOD_SPELL_CRIT = 47, 52, 71
AURA_MOD_BASE_RESISTANCE_PCT, AURA_MOD_TOTAL_STAT_PCT, AURA_MOD_MELEE_HASTE = 142, 137, 138
AURA_MOD_SILENCE = 27
AURA_FLAT, AURA_PCT = 107, 108
# Our own aura types (no classic number): read by Combatant.
AURA_CONTROL_DURATION_PCT = 1001  # stuns and fears on the unit last this much shorter
AURA_CRIT_DAMAGE_TAKEN_PCT = 1002  # critical strikes on the unit deal this much less
# SpellMods operations.
OP_DAMAGE, OP_DURATION, OP_ALL_EFFECTS, OP_RANGE = 0, 1, 8, 5
OP_CASTING_TIME, OP_COOLDOWN, OP_COST = 10, 11, 14
TARGET_SELF, TARGET_ENEMY = 1, 6
ATTR_PASSIVE = 0x40
ATTR_EX_CHANNELED = 0x4
SCHOOLS_MAGIC = 0x7E  # holy to arcane
SCHOOLS_ALL = 0x7F
# SpellDB index tables (casting times, durations, ranges), ours from 900.
CAST = {"Instant": 1, "1 sec": 4, "1.5 sec": 16, "2 sec": 5, "2.5 sec": 19}
DURATION = {0: 0, 1: 36, 2: 39, 3: 27, 4: 35, 5: 28, 6: 32, 8: 31, 10: 1, 12: 29, 15: 8, 20: 18, 30: 9, 60: 3, 1800: 30, 3600: 42, -1: 21}
RANGE = {0: 1, 5: 2, 8: 7, 10: 7, 20: 3, 25: 901, 30: 4, 40: 5}
# Weapon classes for talents that need a sword.
ITEM_CLASS_WEAPON = 2
SWORDS = (1 << 7) | (1 << 8)


def fill(text, values):
    """The design's text with a rank's values for {0}, {1}..."""
    for i, value in enumerate(values):
        shown = ("%g" % value) if isinstance(value, (int, float)) else str(value)
        text = text.replace("{%d}" % i, shown)
    return text


def blank(spell_id, name, rank_text="", family=0):
    row = {
        "Id": spell_id, "SpellName": name, "Rank1": rank_text, "School": 0, "Category": 0, "Dispel": 0, "Mechanic": 0,
        "Attributes": 0, "AttributesEx": 0, "AttributesEx2": 0, "AttributesEx3": 0, "Targets": 0,
        "CastingTimeIndex": 1, "RecoveryTime": 0, "CategoryRecoveryTime": 0, "StartRecoveryCategory": 0,
        "StartRecoveryTime": 0, "InterruptFlags": 0, "AuraInterruptFlags": 0, "ProcFlags": 0, "ProcChance": 101,
        "ProcCharges": 0, "MaxLevel": 0, "BaseLevel": 1, "SpellLevel": 1, "DurationIndex": 0, "PowerType": 0,
        "ManaCost": 0, "ManaCostPercentage": 0, "RangeIndex": 1, "Speed": 0, "StackAmount": 0, "DmgClass": 1,
        "SpellFamilyName": family, "SpellFamilyFlags": 0, "SpellIconID": 0, "PreventionType": 1,
        "TargetCreatureType": 0, "Stances": 0, "EquippedItemClass": -1, "EquippedItemSubClassMask": -1,
        "EquippedItemInventoryTypeMask": 0,
    }
    for i in (1, 2, 3):
        row.update({
            "Effect%d" % i: 0, "EffectDieSides%d" % i: 0, "EffectBaseDice%d" % i: 0, "EffectDicePerLevel%d" % i: 0,
            "EffectRealPointsPerLevel%d" % i: 0, "EffectBasePoints%d" % i: 0, "EffectMechanic%d" % i: 0,
            "EffectImplicitTargetA%d" % i: 0, "EffectImplicitTargetB%d" % i: 0, "EffectRadiusIndex%d" % i: 0,
            "EffectApplyAuraName%d" % i: 0, "EffectAmplitude%d" % i: 0, "EffectMiscValue%d" % i: 0,
            "EffectTriggerSpell%d" % i: 0, "EffectMultipleValue%d" % i: 0, "DmgMultiplier%d" % i: 1,
            "EffectItemType%d" % i: 0,
        })
    return row


def set_effect(row, i, kind, aura, misc, value, target, mask=0, amplitude=0):
    """Effect i (1-3): `value` exactly (base points value - 1, one die side)."""
    row["Effect%d" % i] = kind
    row["EffectApplyAuraName%d" % i] = aura
    row["EffectMiscValue%d" % i] = misc
    row["EffectBasePoints%d" % i] = int(round(value)) - 1
    row["EffectBaseDice%d" % i] = 1
    row["EffectDieSides%d" % i] = 1
    row["EffectImplicitTargetA%d" % i] = target
    row["EffectItemType%d" % i] = mask
    row["EffectAmplitude%d" % i] = amplitude


def percent(text):
    return int(text.split("%")[0]) if "%" in text else 0


def seconds(text):
    if text.startswith("None"):
        return 0
    number = float(text.split()[0])
    return number * 60 if "min" in text.split()[1] else number


