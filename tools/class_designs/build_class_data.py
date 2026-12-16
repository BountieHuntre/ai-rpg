"""Builds a designed class's game data from its design.

    python tools/class_designs/build_class_data.py [class]   (spellsword by default)

Reads docs/class_designs/<class>.json (abilities, ranks, talents) and its spec
in specs/<class>.py (how each ability and talent works as spell_template rows,
its kit and stats), and writes data/classes/<class>.json in spells.json's own
shape, plus the class's player tables and starting kits. SpellDB and
ClassicData merge it over the classic data at load (CLASS_FILES), so the
classic export can be regenerated without touching it.

Each class has its own spell id range, spell family (one SpellFamilyFlags bit
per ability, so talents change them as spell modifiers, SpellMods), talent and
tree ids, in its spec. Shared numbers and row helpers are in class_rows.py.
"""
import importlib
import re
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from class_rows import *

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def mask_of(cls, names):
    if names == "all":
        return sum(cls.FLAG.values())
    return sum(cls.FLAG[n] for n in names)


def finish_row(row, spec, values, cast, rank_index, spells, traps, new_id, cls):
    """What the Spellsword's rows never needed: values no classic index has
    (straight seconds and yards), ranged shots, ticking auras, ground
    targets, breaking on damage, and traps with their effect spells."""
    if "range" in spec and spec["range"] not in RANGE:
        row["Range"] = spec["range"]
    if "duration" in spec and spec["duration"] not in DURATION:
        row["Duration"] = spec["duration"]
    if cast not in CAST and re.fullmatch(r"[0-9.]+ sec", cast):
        row["CastTime"] = float(cast.split()[0])
    if spec.get("radius") and spec["radius"] not in (8, 10, 20):
        row["EffectRadius1"] = spec["radius"]
    if "dmg_class" in spec:
        row["DmgClass"] = spec["dmg_class"]
    if "target_a" in spec:
        row["EffectImplicitTargetA1"] = spec["target_a"]
    if "aura_flags" in spec:
        row["AuraInterruptFlags"] = spec["aura_flags"]
    if "creature_type" in spec:
        row["TargetCreatureType"] = spec["creature_type"]
    if "mechanic" in spec:
        row["Mechanic"] = spec["mechanic"]
    if "charges" in spec:
        row["ProcCharges"] = spec["charges"]
    if "category" in spec:
        row["Category"] = spec["category"]
    if "speed" in spec:
        row["Speed"] = spec["speed"]
    if "dispel" in spec:
        row["Dispel"] = spec["dispel"]
    if spec.get("spread") and len(values) > 1:
        # A damage range: the rank's two values are its least and most.
        row["EffectBasePoints1"] = int(values[0]) - 1
        row["EffectDieSides1"] = int(values[1]) - int(values[0]) + 1
    if spec.get("ticks"):
        # A periodic aura: the design gives the whole amount; each tick its share.
        for i in (1, 2, 3):
            if row["EffectApplyAuraName%d" % i] in (AURA_PERIODIC_DAMAGE, AURA_PERIODIC_HEAL):
                total = row["EffectBasePoints%d" % i] + 1
                row["EffectBasePoints%d" % i] = max(int(round(total / spec["ticks"])), 1) - 1
                length = spec.get("duration", 0)
                row["EffectAmplitude%d" % i] = int(length * 1000 / spec["ticks"])
    trap = spec.get("trap")
    if trap:
        # The trap's own spell, fired on the enemy that springs it: a row per
        # rank with the rank's values, and a game object entry for it.
        effect_id = new_id()
        effect = blank(effect_id, trap["name"], family=cls.FAMILY)
        effect["School"] = SCHOOL[trap.get("school", "physical")]
        effect["BaseLevel"] = effect["SpellLevel"] = row["BaseLevel"]
        effect["DurationIndex"] = DURATION.get(trap["duration"], 0)
        if trap["duration"] not in DURATION:
            effect["Duration"] = trap["duration"]
        effect["SpellFamilyFlags"] = row["SpellFamilyFlags"]
        for i, e in enumerate(trap["effects"]):
            value = values[i] if i < len(values) else (e[3] if len(e) > 3 else 0)
            set_effect(effect, i + 1, e[0], e[1], e[2], value, TARGET_ENEMY)
        finish_row(effect, {k: v for k, v in trap.items() if k not in ("trap", "effects", "duration", "name")} | {"duration": trap["duration"]}, values, "Instant", rank_index, spells, traps, new_id, cls)
        if trap.get("radius"):
            effect["EffectRadius1"] = trap["radius"]
        effect["Description"] = trap.get("text", "")
        effect["Icon"] = trap.get("icon", "hobble")
        spells[str(effect_id)] = effect
        entry = effect_id  # the object's entry: its spell's id, ours alone
        traps[str(entry)] = {"spell": effect_id, "radius": float(trap.get("reach", 5.0))}
        row["Effect1"] = EFFECT_SUMMON_OBJECT
        row["EffectMiscValue1"] = entry
        row["EffectImplicitTargetA1"] = TARGET_SELF


def build(name):
    cls = importlib.import_module("specs." + name)
    design = json.load(open(os.path.join(ROOT, "docs", "class_designs", cls.DESIGN + ".json"), encoding="utf8"))
    spells, chains, trainer, book_tabs, links, traps = {}, {}, [], {}, {}, {}
    next_id = [cls.FIRST_SPELL]
    by_name = {}

    def new_id():
        next_id[0] += 1
        return next_id[0]

    def add_ability(ability):
        """An ability's rows, a rank each, with its trainer entries and book tab:
        none for the pet's own (spec `pet`: paid in focus, learned by the pet)."""
        name = ability["name"]
        spec = cls.ABILITY[name]
        cost = percent(ability["cost"])
        cooldown = seconds(ability["cooldown"].split(" (")[0])
        cast = ability["cast"]
        ids = []
        for rank_index, (level, values) in enumerate(ability["ranks"]):
            spell_id = new_id()
            row = blank(spell_id, name, family=cls.FAMILY, rank_text="Rank %d" % (rank_index + 1) if len(ability["ranks"]) > 1 else "")
            row["School"] = SCHOOL[spec.get("school", "arcane")]
            row["BaseLevel"] = row["SpellLevel"] = level
            row["ManaCostPercentage"] = cost
            if spec.get("pet"):
                row["PowerType"] = POWER_FOCUS
                row["ManaCostPercentage"] = 0
                row["ManaCost"] = int(ability["cost"].split()[0]) if ability["cost"][0].isdigit() else 0
            row["RecoveryTime"] = int(cooldown * 1000)
            row["StartRecoveryTime"] = 1500 if spec.get("gcd") else 0
            row["CastingTimeIndex"] = CAST.get(cast, 1)
            row["RangeIndex"] = 902 if spec.get("min_range") else RANGE.get(spec.get("range", 0), 1)
            row["SpellFamilyFlags"] = cls.FLAG[name]
            row["DurationIndex"] = DURATION.get(spec.get("duration", 0), 0)
            target = spec.get("target", TARGET_SELF)
            if spec.get("channel"):
                row["AttributesEx"] |= ATTR_EX_CHANNELED
            if spec.get("form"):
                set_effect(row, 1, EFFECT_APPLY_AURA, AURA_MOD_SHAPESHIFT, spec["form"], 0, TARGET_SELF)
                row["Attributes"] |= 0x10000  # can't be cancelled by moving, as stances
            elif spec.get("edge"):
                set_effect(row, 1, EFFECT_APPLY_AURA, AURA_DUMMY, 0, values[0] if values else 0, TARGET_SELF)
            else:
                for i, effect in enumerate(spec.get("effects", [])):
                    value = values[i] if i < len(values) else (effect[3] if len(effect) > 3 else 0)
                    set_effect(row, i + 1, effect[0], effect[1], effect[2], value, target)
                if spec.get("extra") is not None and len(values) > spec["extra"]:
                    row["ExtraValue"] = values[spec["extra"]]
            if spec.get("radius"):
                row["EffectRadiusIndex1"] = {8: 14, 10: 13, 20: 9}.get(spec["radius"], 0)
            finish_row(row, spec, values, cast, rank_index, spells, traps, new_id, cls)
            row["Description"] = fill(ability["text"], values)
            row["Icon"] = ability["icon"]
            spells[str(spell_id)] = row
            chains[str(spell_id)] = {"prev": ids[-1] if ids else 0, "first": ids[0] if ids else spell_id, "rank": rank_index + 1}
            ids.append(spell_id)
            if spec.get("negate"):
                row["EffectBasePoints1"] = -(row["EffectBasePoints1"] + 1) - 1
            if spec.get("pet"):
                continue
            entry = {"teach": spell_id, "spells": [spell_id], "cost": 0, "level": level}
            if name in cls.QUEST_SPELLS and rank_index == 0:
                entry["quest"] = True
            trainer.append(entry)
            tab = cls.FORM_TAB.get(name, cls.BOOK_TAB[ability["category"]])
            book_tabs[str(spell_id)] = tab
        by_name[name] = ids

    # Abilities, a row per rank: those added after the class was first built
    # (the spec's ADDED_LATER) come after everything else, so no spell id
    # changes under saved characters.
    later = getattr(cls, "ADDED_LATER", [])
    for ability in design["abilities"]:
        if ability["name"] not in later:
            add_ability(ability)

    # Helper spells, then the forms' passives.
    helper_ids = {}
    for name, school, duration, effects, stacks in cls.HELPERS:
        spell_id = new_id()
        row = blank(spell_id, name, family=cls.FAMILY)
        row["School"] = SCHOOL[school]
        row["DurationIndex"] = DURATION.get(duration, 0)
        if duration not in DURATION:
            row["Duration"] = duration
        row["StackAmount"] = stacks
        row["SpellFamilyFlags"] = 0
        for i, effect in enumerate(effects):
            # [kind, aura, misc, value, amplitude, spell names a modifier changes]
            mask = mask_of(cls, effect[5]) if len(effect) > 5 and effect[5] else 0
            set_effect(row, i + 1, effect[0], effect[1], effect[2], effect[3], TARGET_SELF, mask=mask, amplitude=effect[4] if len(effect) > 4 else 0)
        if duration == -1:
            row["Attributes"] |= ATTR_PASSIVE
        row["Description"] = cls.HELPER_TEXT.get(name, "")
        row["Icon"] = cls.HELPER_ICON.get(name, "unknown")
        spells[str(spell_id)] = row
        helper_ids[name] = spell_id
    for form, passive in cls.FORM_PASSIVES.items():
        for spell_id in by_name[form]:
            links[str(spell_id)] = helper_ids[passive]

    # Mail proficiency at 40 (none for a class whose spec sets MAIL_AT None).
    mail_at = getattr(cls, "MAIL_AT", 40)
    mail_id = new_id() if mail_at else -1
    if mail_at:
        mail = blank(mail_id, "Mail", family=cls.FAMILY)
        mail["Effect1"] = EFFECT_PROFICIENCY
        mail["EquippedItemClass"] = 4
        mail["EquippedItemSubClassMask"] = 1 << 3
        mail["Attributes"] = ATTR_PASSIVE
        mail["BaseLevel"] = mail["SpellLevel"] = mail_at
        mail["Description"] = "Lets you wear mail armor."
        mail["Icon"] = "chest_mail_common"
        spells[str(mail_id)] = mail
        trainer.append({"teach": mail_id, "spells": [mail_id], "cost": 0, "level": mail_at})

    # Talents: trees, and a row per rank.
    trees = []
    talent_id = cls.FIRST_TALENT
    talent_ids = {}
    for order, tree in enumerate(design["trees"]):
        entries = []
        for talent in tree["talents"]:
            talent_id += 1
            talent_ids[talent["name"]] = talent_id
            ranks = []
            for rank in range(talent["ranks"]):
                spell_id = new_id()
                row = blank(spell_id, talent["name"], "Rank %d" % (rank + 1), cls.FAMILY)
                row["BaseLevel"] = row["SpellLevel"] = 10 + (talent["row"] - 1) * 5
                if talent["name"] in cls.TALENT_ABILITY:
                    spec = cls.TALENT_ABILITY[talent["name"]]
                    row["School"] = SCHOOL[spec["school"]]
                    row["ManaCostPercentage"] = spec["cost"]
                    row["RecoveryTime"] = int(spec["cooldown"] * 1000)
                    row["StartRecoveryTime"] = 1500 if spec.get("gcd") else 0
                    row["CastingTimeIndex"] = CAST.get(spec.get("cast", "Instant"), 1)
                    row["RangeIndex"] = RANGE.get(spec.get("range", 0), 1)
                    row["DurationIndex"] = DURATION.get(spec.get("duration", 0), 0)
                    row["SpellFamilyFlags"] = cls.FLAG[talent["name"]]
                    if spec.get("channel"):
                        row["AttributesEx"] |= ATTR_EX_CHANNELED
                    if spec.get("radius"):
                        row["EffectRadiusIndex1"] = {8: 14, 10: 13, 20: 9}.get(spec["radius"], 0)
                    if spec.get("scale"):
                        row["DmgMultiplier1"] = spec["scale"]
                    target = spec.get("target", TARGET_SELF)
                    for i, effect in enumerate(spec["effects"]):
                        set_effect(row, i + 1, effect[0], effect[1], effect[2], effect[3], target)
                    finish_row(row, spec, [e[3] for e in spec["effects"]], spec.get("cast", "Instant"), rank, spells, traps, new_id, cls)
                else:
                    row["Attributes"] = ATTR_PASSIVE
                    passive = cls.TALENT_PASSIVE[talent["name"]]
                    if passive == "dummy":
                        passive = [[AURA_DUMMY, 0, i] for i in range(len(talent.get("values", [[1]])))] or [[AURA_DUMMY, 0, 0]]
                    for i, effect in enumerate(passive):
                        aura, misc, value_index = effect[0], effect[1], effect[2]
                        values = talent.get("values", [[1] * talent["ranks"]])
                        value = values[value_index][rank] if value_index < len(values) else 1
                        if isinstance(value, str):
                            value = 1 if value else 0
                        scale = effect[4] if len(effect) > 4 and effect[4] is not None else 1
                        mask = mask_of(cls, effect[3]) if len(effect) > 3 and effect[3] else 0
                        # Times in modifiers are milliseconds; values scale by sign/unit.
                        amount = value * scale if aura in (AURA_FLAT,) else value * (scale if scale != 1 else 1)
                        if aura == AURA_FLAT and misc == OP_RANGE:
                            amount = value
                        set_effect(row, i + 1, EFFECT_APPLY_AURA, aura, misc, amount, TARGET_SELF, mask)
                        if len(effect) > 5 and effect[5]:
                            row["Stances"] = effect[5]
                        if len(effect) > 6 and effect[6]:
                            row["EquippedItemClass"] = ITEM_CLASS_WEAPON
                            row["EquippedItemSubClassMask"] = effect[6]
                    # Percent cost and cast-time cuts are negative.
                    for i in (1, 2, 3):
                        if row["EffectApplyAuraName%d" % i] == AURA_PCT and row["EffectMiscValue%d" % i] in (OP_COST, OP_CASTING_TIME):
                            row["EffectBasePoints%d" % i] = -abs(row["EffectBasePoints%d" % i] + 1) - 1
                values = [v[rank] for v in talent.get("values", [])]
                row["Description"] = fill(talent["text"], values)
                row["Icon"] = talent["icon"]
                spells[str(spell_id)] = row
                if ranks:
                    chains[str(spell_id)] = {"prev": ranks[-1], "first": ranks[0], "rank": rank + 1}
                else:
                    chains[str(spell_id)] = {"prev": 0, "first": spell_id, "rank": 1}
                ranks.append(spell_id)
                book_tabs[str(spell_id)] = order
            prereq = []
            if talent.get("requires"):
                required = next(t for t in tree["talents"] if t["name"] == talent["requires"])
                prereq = [[talent_ids[talent["requires"]], required["ranks"]]]
            entries.append({"id": talent_id, "tier": talent["row"] - 1, "column": talent["col"], "ranks": ranks, "prereq": prereq})
        trees.append({"id": cls.FIRST_TREE + order, "name": tree["name"], "order": order, "talents": entries})

    for later_name in later:
        add_ability(next(a for a in design["abilities"] if a["name"] == later_name))

    # Something new to train every 2 levels (check_design.py's rule): the
    # build stops rather than write a class with an empty trainer level.
    import sys
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from check_design import training_gaps, TRAIN_EVERY
    gaps = training_gaps([entry["level"] for entry in trainer])
    if gaps:
        raise SystemExit("Nothing to train at level %s: every %d levels needs a new ability or rank." % (", ".join(map(str, gaps)), TRAIN_EVERY))

    # Trainer costs by level (TRAINER_COSTS), times the class's COST_SCALE
    # (a class with more to train each level pays less for each).
    paid = TRAINER_COSTS
    scale = getattr(cls, "COST_SCALE", 1.0)
    def cost_at(level):
        known = sorted(paid)
        below = [l for l in known if l <= level]
        return int(round((paid[below[-1]] if below else 10) * scale))
    for entry in trainer:
        if not entry.get("quest"):
            entry["cost"] = cost_at(entry["level"])
        if entry["teach"] == mail_id:
            entry["cost"] = 2000

    # Start spells for each race: the first ranks of cls.START, and Parry.
    start = {"%d-%d" % (race, cls.CLASS_ID): [by_name[n][0] for n in cls.START] + getattr(cls, "START_EXTRA", [3127]) for race in cls.RACES}
    extra = cls.tables_and_kits(ROOT, by_name)
    out = {
        "class": cls.CLASS_ID,
        "items": extra["items"],
        "spells": spells, "chains": chains, "trainers": {cls.TRAINER: trainer}, "start_spells": start,
        "talents": {str(cls.CLASS_ID): trees}, "book_tabs": {str(cls.CLASS_ID): book_tabs}, "links": links,
        **({"traps": traps} if traps else {}),
        "level_stats": extra["level_stats"], "class_stats": extra["class_stats"], "characters": extra["characters"],
    }
    os.makedirs(os.path.join(ROOT, "data", "classes"), exist_ok=True)
    path = os.path.join(ROOT, "data", "classes", cls.DESIGN + ".json")
    json.dump(out, open(path, "w", encoding="utf8", newline="\n"), indent="\t", ensure_ascii=False)
    print("Wrote %s: %d spells, %d trainer entries, %d talents" % (path, len(spells), len(trainer), sum(len(t["talents"]) for t in trees)))
    return out


if __name__ == "__main__":
    build(sys.argv[1] if len(sys.argv) > 1 else "spellsword")
