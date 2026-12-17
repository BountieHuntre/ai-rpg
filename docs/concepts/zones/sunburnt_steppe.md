# The Sunburnt Steppe

**Status:** approved and built (2026-12-17); the new beasts (plainsrunner, hyena, dusthorn) and the thornwood approved the same day ([renders](sunburnt_steppe/renders/)).

**Pictures:** [layout](sunburnt_steppe/layout.png) (from `sunburnt_steppe/layout.svg`). To redraw it, run `python docs/concepts/zones/sunburnt_steppe/draw_layout.py`, then render it with `<console exe> --path C:/ai-rpg -s res://docs/concepts/zones/sunburnt_steppe/render_layout.gd`. The land under it is the world map's own, from `export_zone_land.py`.

## What it is, and why
The Sunburnt Steppe is the world plan's stand-in for classic's Barrens: a vast dry savanna of plains beasts, tuskfolk, centaurs and raiders, crossed by the Horde's roads. It is levels 10 to 25.

It is the zone that joins Kareth's Horde lands. Its passes open the Redsand Coast's shut west gate (Orcs and Trolls, Ironmaw Hold) and the Tallgrass's shut east gate (Hornkin). Once it's built:
- an Orc can walk to Longhorn Village;
- a Hornkin can walk to Ironmaw Hold;
- bots travel between them.

It is also the game's first zone past level 12, so every Horde character goes on to it.

## Where it goes
- **The whole planned zone:** x -300 to 1300, z -1600 to 1000. That is 1600 by 2600 yards, 4.5 million square yards of land, about four Harrowfields.
- **Its square:** zones are squares, so its square (where its edge mountains are laid out) is the 1600 yards from z -1100 to 500. The land north and south of it is the zone's own, through its land file, as Ironmaw's crags are.
- **Its land:**
  - a wedge north-east of the rectangle, between Dimwood and the Redsand Coast;
  - in the south, a strip of coast past x 1300 down to the sea, where Rustwater Harbour stands.
- **Passes**, each at the middle of a shared border, as the world map draws them:

  | Pass | Where | State |
  |---|---|---|
  | Redsand Coast | (1300, -1500) | open (that gate exists, shut, today) |
  | The Tallgrass | (-300, 400) | open (that gate exists, shut, today) |
  | Dimwood | (200, -1600) | shut gate |
  | Cragspire Peaks | (-300, -900) | shut gate |
  | Fogmarsh | (1300, -700) | shut gate |
  | The Hundred Spires | (500, 1000) | shut gate |

## How it looks
- **Ground:** dry gold grass from horizon to horizon, rolling gently, with patches of darker scrub. Breaks of red rock where the hills rise, and red cliffs along the edge mountains. It uses the plains' textures (gold grass, ochre dirt, tan rock), as the Tallgrass does, a shade drier.
- **Trees:** the **thornwood**, a new baked tree. It has a crooked, forking trunk under one wide, flat crown of small leaves. Thornwoods stand alone or in loose groves, never in forests. A few dead thornwoods and thorny bushes go between them.
- **Water:** three pools, each with reeds and green round them:
  - the Lost Pools in the north;
  - the Greenwater Oasis by the Weeping Caves;
  - the Brackish Oasis in the south.
- **Settlements:** wood and hide, the Horde's palisades, round huts and longhouses. Rustwater is a goblin port of planks and stilts on its wharf. Camp Hornwatch is tipis round a totem.
- **Climate:** plains, as the Tallgrass. Its weather is mostly clear, with dry storms.
- **Ground step:** 4 yards (the zones so far use 2 or 2.5). The land is open and gently rolling, and 4 yards keeps its ground near the Redsand Coast's point count. Zones with different steps already meet in one piece. I'll compare it at 2.5 against 4 in the same views before settling.

## Places
These are in the layout's places, by level from north to south. The **towns** (all but Rustwater, Hornwatch and the Waymeet are small):

| Place | Where | What's there |
|---|---|---|
| **The Waymeet** (classic's Crossroads) | (500, -700), where the roads cross | The Horde's palisade fort on a low rise. The inn (walk-in, an innkeeper), a provisioner, smith, armourer and stable master's empty post. Most of the zone's quest givers. The graveyard. |
| **The North Rampart** (Mor'shan) | (220, -1460) | An orc palisade across the Gold Road, facing Dimwood's shut pass. A couple of quest givers. |
| **Thorn Watch** (Far Watch Post) | (1150, -1420) | An orc watch post up the road from the Redsand pass. A couple of quest givers. |
| **Rustwater Harbour** (Ratchet) | (1420, 300), on the coast | A neutral goblin port: a wharf, a pier with a moored ship (sailing to the Thornwild later), a walk-in inn, vendors and the port's quest givers. Its own graveyard. |
| **Camp Hornwatch** (Camp Taurajo) | (0, 450) | Hornkin tipis round a totem, a walk-in longhouse, quest givers. On the road to the Tallgrass. |

The **wild places**:

| Place | Where | Who's there |
|---|---|---|
| The Gloomcrag (Dreadmist Peak) | (-100, -1250) | Ember Cult, 12-15 |
| The Oilmire (the Sludge Fen) | (650, -1350) | the Goldtooth goblins' derrick, 13-15 |
| The Lost Pools (the Forgotten Pools) | (150, -1000) | steppe tallbirds and crocodiles, 11-13 |
| Thornhide Kraal (the Razormane grounds) | (900, -1000) | Thornhide tuskfolk, 11-14 |
| The Wailwing Cliffs (Witchwing) | (-150, -600) | Wailwing harpies, 13-17 |
| Dunestride Crag (Kolkar Crag) | (1150, -800) | Dunestride centaurs, 12-16 |
| The Greenwater Oasis (Lushwater) | (260, -330) | oasis beasts, 14-17 |
| **The Weeping Caves** (Wailing Caverns) | (140, -450) | a dungeon, 17-24. Its mouth in a green hollow by the oasis, grated shut until dungeons are built, as Ironmaw's Ember Chasm is. |
| Rockpick Mine (Boulder Lode Mine) | (1150, -250) | Goldtooth miners, 15-17. A cave lair. |
| The Raptor Grounds | (780, -60) | Sunstripe raptors, 15-18 |
| Brinecutter Beach (the Merchant Coast) | (1400, 640) | Brinecutter corsairs, 14-17 |
| The Brackish Oasis (the Stagnant Oasis) | (620, 300) | oasis beasts, Dunestride, 18-21 |
| The Field of Giants | (350, 650) | thunder lizards, 20-24 |
| Baelgrund Dig (Bael Modan) | (900, 750) | dwarf diggers, 20-24 |
| The Bramblethorn (Blackthorn Ridge) | (-150, 850) | Briartusk tuskfolk, 22-25 |
| **The Bramble Warrens** (Razorfen Kraul) | (120, 900) | a dungeon, 29-38. A mouth of great thorns, shut for now. |

Between them, plains beasts roam the open grass:
- plainsrunners (classic's zebras) and tallbirds in the north;
- prowlers (lions), plus hyenas, by the middle;
- dusthorns (classic's kodos) and thunder lizards in the south.

## Roads
- **The Gold Road** runs north to south: from Dimwood's pass, through the North Rampart and the Waymeet, past the oases, to the Hundred Spires' pass.
- **Branches** go from it to:
  - the Redsand pass, by Thorn Watch;
  - Fogmarsh;
  - Cragspire Peaks;
  - Rustwater Harbour;
  - Camp Hornwatch and the Tallgrass pass.

## Creatures, quests and loot
Its creatures, loot and quests are classic Barrens', as every zone's are classic's.
- **Creatures:** the Barrens' creature_template entries go in `extract.py`'s `CREATURES`, with names of the game's own in `renames.py`. These already have names: Thornhide (Razormane), Dunestride (Kolkar), Goldtooth (Venture Co.), Ember Cult (Burning Blade), Briartusk (Bristleback). New names are coined for:
  - Wailwing (Witchwing);
  - Brinecutter (Southsea);
  - Baelgrund (Bael'dun);
  - Sunstripe (Sunscale);
  - plainsrunner (zhevra);
  - dusthorn (kodo);
  - prowler (savannah prowler);
  - the rares and named ones.
- **Quests:** classic Barrens' quests, from the Crossroads, Far Watch, Mor'shan, Ratchet and Camp Taurajo, given by those places' stand-ins. Each gets text of the game's own in `data/quests.json`, as Durotar's and Mulgore's did. Left out, as elsewhere:
  - quests leading into zones not built yet, or into the two dungeons;
  - quests needing systems the game lacks (flight paths, the boat).
- **Quest objects and chests** go where classic has them, through `GAMEOBJECTS`.

## What it reuses, and what's new
**Reused:**
- `Zone`: ground, edge mountains, passes, roads, water, caves, clutter, enclosures, herbs and ore;
- the plains' textures;
- `palisade`, `round_hut`, `tipi`, `totem`, the longhouse, `house` (hollow) and `furnish`;
- Aldgate's pier and crane pieces for the wharf;
- the sealed-mouth grate from Ironmaw;
- every creature model it can:
  - the tallbird, raptor, thunder lizard, crocodile, tiger (prowlers), boar and wolf;
  - the harpy, centaur, tuskfolk and dwarf;
  - Humans for the corsairs, and the gnome model for goblins, as the Goldtooth already are.

**New:**
- **The zone:** `scenes/levels/sunburnt_steppe/` (`SunburntSteppe`, its `.tscn` with its NPCs) and `data/zones/sunburnt_steppe.tres` (its layout).
- **The thornwood tree:** baked by `bake_trees.gd` in its variants, with a dead one.
- **Three beast shapes** on the existing beast rig, as entries in `species.json`:
  - the **plainsrunner**, long-legged and striped, with a short upright mane;
  - the **dusthorn**, a huge grey-hided grazer with a heavy head and horns;
  - the **hyena**, a sloping-backed wolf, spotted.
- **A goblin port's look:** plank houses on stilts, the wharf and its cranes, from `BuildingKit` pieces.

Before the new models and the tree go in, I'll render them and send the renders to you, as concepts are approved. The renders are in [sunburnt_steppe/renders/](sunburnt_steppe/renders/): `beasts.png` (plainsrunner, hyena, dusthorn, and a wolf for scale) and `thornwoods.png`, with pictures of the Waymeet, Camp Hornwatch and Rustwater as built.

## Files and data it touches
**New:**
- `scenes/levels/sunburnt_steppe/*`, `data/zones/sunburnt_steppe.tres`;
- `data/world/zone_land/the_sunburnt_steppe.*`;
- its creature looks in `data/creatures/`;
- its baked buildings and trees.

**Changed:**
- `World.CONTINENTS`/`LINKS`: the Steppe added, joined to the Redsand Coast and the Tallgrass. This makes their region one.
- `Zone.PASSES["kareth"]`: the Steppe's other four passes.
- The Redsand Coast and the Tallgrass: their gates open. Their maps are repainted, as is Ironmaw's, whose map shows the Coast's west.
- `export_zone_land.py`'s `BUILT`, and Kareth's land re-exported.
- `extract.py` (`CREATURES`, `QUESTS`, `GAMEOBJECTS`), `renames.py`, and the re-exported `data/classic/*`.
- `data/quests.json`, `tools/models/beasts/species.json`, `bake_trees.gd`/`Nature`.
- `ui/dev_console.gd`: `concept` learns places, roads, passes and water (below).
- `CLAUDE.md` and `TODO.md`.

## Loading
Joined, the Horde's six Kareth zones are one region and are built together on entering the world, as you chose (no change to how the world loads):
- Emberhollow, the Redsand Coast, Ironmaw Hold;
- the Steppe;
- the Tallgrass and Sunfold Camp.

I'll measure the load from the loading screen to the world before and after, with an Orc's save and a Hornkin's, and report it. My guess is about 60-80 s in editor runs, against about 30 s now.

## How it's checked
- **The concept:** `concept sunburnt_steppe` holds the built zone to `shapes.json`. The command gets four new kinds:
  - each **place** is in the layout, named as drawn and within its circle;
  - each **road** runs within 25 yards of its drawn line;
  - each **pass** is open (or shut) where drawn;
  - each **water** is water where drawn.
- **Ground joins:** `seams` shows 0.00 against the Redsand Coast, the Tallgrass and every other built neighbour.
- **The passes:** a player walks each open pass end to end: from Spikewall to the Waymeet, and from Longhorn Village to Camp Hornwatch.
- **Bots:** a party bot follows the same walk, and a random bot from Spikewall reaches the Waymeet on its own (the check left over from Ironmaw).
- **Quests:** a new check takes the Waymeet's first quests, kills for credit, loots a quest item and hands them in. The Orc and Hornkin starts still pass.
- **Every other check** still passes. Logs show no errors.
- **Performance:** frame time at the Waymeet with 200 bots, against Spikewall's, side by side, plus the load times above.
- **Maps:** the Steppe's own map is painted. The Coast's and the Tallgrass's show their gates open, and the world map colours it in.

## Order of the build
1. **Land:** the ground, heights joined to both neighbours, passes, roads, water, the edge mountains and the layout's places. Then the concept and seam checks, and the walks through both passes.
2. **Renders for approval:** the thornwood, plainsrunner, dusthorn and hyena.
3. **Towns, buildings and the dungeon mouths;** nature and clutter.
4. **Creatures and loot** (classic's, renamed), then the quests.
5. **Maps,** land export, and the load and frame measurements.
6. **Docs** and the full check run.
