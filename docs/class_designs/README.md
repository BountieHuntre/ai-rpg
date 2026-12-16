# Class designs

Ideas for new classes, kept here until we decide whether to add them. Each
design is one JSON file (the source) and an HTML page built from it to browse
everything about the class: abilities by level, talent trees with a talent
calculator, mechanics, items it needs, playerbot behaviour and what adding it
would take.

Every class keeps the class rules (`scripts/spells/class_rules.gd`; check a
class in the game with `tools/spells/check_class_rules.gd`):

- Something new to train every 2 levels (below).
- Each rank is at least as strong as the one before, and no worse for its mana.
- A new character of every race can use at least two abilities with its
  starting gear.
- Every trainable spell and talent rank has a tooltip.
- The tools for its roles by set levels: a taunt for tanks by 20, a heal for
  healers by 6, an interrupt by 20 and an area attack by 30.
- Bots use every active ability, unless it's skipped on purpose.
- Training up to any level costs at most half the money a player has made by
  then.

Every class has something new to train every 2 levels: at each even level
from 2 to 60, at least one new ability or a new rank of one. The check below
holds a design to it, the data generator refuses to build a class that breaks
it, and the game warns about a design file that does (`SpellDesigns.TRAIN_EVERY`).

Check a design (grid slots, prerequisite lines, icons, builds against the
talent rules, something to train every 2 levels), then rebuild its page after
editing its JSON:

    python tools/class_designs/check_design.py docs/class_designs/<class>.json
    python tools/class_designs/build_viewer.py docs/class_designs/<class>.json

The page embeds the game's icons (`assets/icons/`) and opens on its own in a
browser. `tools/class_designs/viewer_template.html` is the page's template.

| Class | Status | Files | Published page |
|---|---|---|---|
| Banneret: a knight who fights with spear and polearm under their own banner and commands the party (Morale, 5 banners, 7 Orders; Standard, Command and Lance trees; 15 new low-level polearms) | Parked: designed 2026-11-10, not decided | `banneret.json`, `banneret.html` | https://claude.ai/artifact/4hQS91oo4MR3bSjrg8PzZn |
| Lanternbearer: a healer with a lantern of hallowed flame, or holy fire damage (Mana and Kindling; Hearth, Vigil and Ember trees; lanterns as a new off-hand item) | Added to the game 2026-12-15 (its data: `build_class_data.py lanternbearer` → `data/classes/lanternbearer.json`) | `lanternbearer.json`, `lanternbearer.html` | |
| Falconer: a bowman with a falcon from level 1, ranged damage with traps (Mana; Aerie, Fletching and Wildcraft trees) | Added to the game 2026-12-03 (its data: `build_class_data.py falconer` → `data/classes/falconer.json`) | `falconer.json`, `falconer.html` | |
| Alchemist: thrown flasks for damage and tonics for healing, with reactions between flasks of two elements (Mana; Volatile, Tonics and Transmutation trees) | Concept: designed 2026-12-03, not decided | `alchemist.json`, `alchemist.html` | |
| Gravecaller: a shadow caster with a skeletal thrall, curses and Grave Dust from the dead (Mana and Grave Dust; Bone, Rot and Shade trees) | Added to the game 2026-12-04 (its data: `build_class_data.py gravecaller` → `data/classes/gravecaller.json`) | `gravecaller.json`, `gravecaller.html` | |
| Nightstalker: stealth melee with poisoned daggers (Energy and Shadow; Veil, Venom and Duel trees) | Concept: designed 2026-12-03, not decided | `nightstalker.json`, `nightstalker.html` | |
| Spellsword: a swordsman who writes spells into the blade, tank or melee damage (Mana and Resonance, 4 Edges, Release, Bladesong and Wardweave Forms; Bladesong, Wardweave and Arcana trees) | Added to the game 2026-11-11 (its data: `tools/class_designs/build_class_data.py` → `data/classes/spellsword.json`) | `spellsword.json`, `spellsword.html` | https://claude.ai/artifact/4gezh7yxaAeZhQn2KayLcy |
