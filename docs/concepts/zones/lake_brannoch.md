# Lake Brannoch

**Status:** approved (2026-12-17); built one at a time. One of the four 10-20 zones ([overview](levels_10_20.md)).

**Picture:** [layout](lake_brannoch/layout.png), from `lake_brannoch/draw_layout.py` over the world map's land. Redraw it with `python docs/concepts/zones/lake_brannoch/draw_layout.py`, then `<console exe> --path C:/ai-rpg -s res://docs/concepts/zones/render_layout.gd -- lake_brannoch`.

## What it is, and why
Lake Brannoch is the world plan's stand-in for classic's Loch Modan, levels 10 to 20, and the Dwarves' and Gnomes' next step after Highpeak.

It is a long lake among green hills and pines, held back by the dwarves' Great Dam at its north end. The dwarves of Brannoch Hold mine the hills and keep the dam. Several enemies press them:
- Shalebreak troggs out of the southern valley;
- Ashgrim dwarves (classic's Dark Iron) creeping in to blow the dam and raid the dig;
- burrowlings in the Silvervein Mine;
- Gorlash ogres on their mound in the north-east.

Its creatures, loot and quests are Loch Modan's.

## Where it goes
- **The whole planned zone:** x 500 to 1500, z -1400 to -500 (1000 by 900), east of Highpeak.
- **Its land** is just that rectangle: the world map gives it no coast and no land outside.
- **Its square:** zones are squares, so its square is x 500 to 1400 by z -1400 to -500 (900 yards). The last 100 yards east, to the Ochre Waste, are its own through its land file, as the Steppe's ends are.
- **Its neighbours:**
  - Highpeak (west);
  - the Greymire Fens (north);
  - the Ochre Waste (east);
  - Cinderreach (south), which isn't linked: mountains stand there.
- **Passes:**

  | Pass | Where | State |
  |---|---|---|
  | Highpeak | (500, -950) | open: Highpeak's shut Southgate opens |
  | The Greymire Fens | (1000, -1400), behind the dam | shut gate |
  | The Ochre Waste | (1500, -950) | shut gate |

## How it looks
- **Ground:** Highpeak's lands without the snow: green grass and meadows, pine woods on the ridges, grey rock outcrops and the troggs' rocky valley in the south. It uses Highpeak's stone and the farmland's grass. A new set of ground textures isn't needed.
- **Trees:** pines (Highpeak's, without snow) on the ridges, a few oaks by the lake.
- **Water:** the lake, long from north to south (overlapping rounds, as zones' lakes are), with the Fisher's Isle in it. Under the dam, a spillway falls north toward the Greymire road.
- **The Great Dam:** a massive curved stone dam across the lake's north end, with buttresses, a walkway along its top and towers at each end. The lake stands at the top of it. It is the zone's landmark, built from `BuildingKit` blocks.
- **The Kings' Gate:** where the Highpeak road comes in, two great stone dwarf kings stand either side of the pass, axes grounded (classic's Valley of Kings). They're built from blocks as statues, like Aldgate's.
- **Settlements:** stone dwarf halls with turf roofs, as Highpeak's Kettlefold.
- **Climate:** farmland: green, rainy, with mist on the lake. Not the mountains' snow.

## Places
| Place | Where | What's there |
|---|---|---|
| **Brannoch Hold** (classic's Thelsamar) | (720, -900), on the road in | The hub: a stone hall (walk-in, the mountaineers' captain), an inn (walk-in, an innkeeper), a smithy, a provisioner and the zone's quest givers. The graveyard. |
| the Kings' Gate (Valley of Kings) | (540, -950) | the two statues by the pass |
| **the Great Dam** (Stonewrought Dam) | (1000, -1310) | the dam and its keepers; Ashgrim saboteurs, 15-17 |
| the Silvervein Mine (Silver Stream Mine) | (700, -1250) | burrowlings, 12-15: a cave lair |
| the Gorlash Mound (Mo'grosh Stronghold) | (1300, -1200) | ogres, 16-20: a walled hilltop of rough stone huts and a great fire |
| the Rangers' Lodge (Farstrider Lodge) | (1280, -880), on the east shore | a timber hunting lodge of elven rangers (Wood Elves); the hunting quests |
| Ironvein Dig (Ironband's Excavation) | (1300, -620) | the Hold's dig, raided by Ashgrim diggers, 16-19 |
| the Shalebreak Valley (Stonesplinter Valley) | (850, -580) | Shalebreak troggs, 11-15, in a rocky valley with their cave |
| Bearback Ridge (Grizzlepaw Ridge) | (620, -650) | bears, 13-16 |
| the Lakeshore farm | (860, -720) | a farm by the water; boars, 10-12 |

Beasts roam between them:
- boars and spiders near the Hold;
- crocodiles along the lake shore;
- bears and boars in the east;
- ogres wandering in the north-east.

## Roads
- **The King's Road** comes from Highpeak's Southgate past the Kings' Gate and Brannoch Hold, round the lake's south end, and up the east side to the Ochre Waste's pass.
- **The dam road** runs north up the west shore to the Great Dam and over it to the Greymire pass.
- **A track** leads to the Silvervein Mine.

## Creatures, quests and loot
- **Creatures:** Loch Modan's, renamed:
  - Stonesplinter troggs as Shalebreak;
  - Dark Iron dwarves as Ashgrim;
  - the Tunnel Rat kobolds as burrowlings;
  - Mo'grosh ogres as Gorlash;
  - mountain boars, elder black bears, forest lurkers (spiders) and loch crocodiles;
  - the rares (renamed): Lord Condar, the great loch crocodile, Grizlak.
- **Quests:** about 20 of Loch Modan's:
  - the Hold's Mountaineers' patrol quests (troggs, burrowlings);
  - the dam's Ashgrim saboteurs;
  - the Rangers' Lodge's hunting quests;
  - the dig's;
  - the ogres';
  - the lake's fish and crocodiles;
  - the courier quests between the Hold and Highpeak.
- **Loot, vendors and objects:** classic's.

## What it reuses, and what's new
**Reused:**
- `Zone`, Highpeak's textures and stone halls (`Kettlefold`'s pieces);
- pines, boulders, caves;
- the dwarf model (dwarves, and the troggs, as the Stonejaw are);
- the burrowling, boar, bear, spider and thunder lizard (crocodiles) models;
- Aldgate's statue piece for the kings.

**New:**
- **The zone:** `scenes/levels/lake_brannoch/` (`LakeBrannoch`) and `data/zones/lake_brannoch.tres`.
- **The ogre:** a new humanoid model, rendered and sent to you first. It's a hulking brute half again as tall as a Human, with a belly, a small head with an underbite and tusks, big hands and thick legs. It's on the humanoid rig, so it holds clubs and wears hides and armour. Gorlash ogres are grey-green; it's kept for every later zone's ogres.
- **The Great Dam** and **the Kings' Gate's statues**, built in code from blocks and baked.

## Files and data it touches
**New:**
- `scenes/levels/lake_brannoch/*`, `data/zones/lake_brannoch.tres`;
- its land file;
- creature looks;
- baked buildings;
- its two checks.

**Changed:**
- `World.CONTINENTS` and `LINKS`: Lake Brannoch, joined to Highpeak.
- `Zone.PASSES["aldmark"]`: its two other passes; Highpeak's Southgate opens.
- Highpeak's and Frosthollow's maps are repainted, with Aldmark's and the world's.
- `export_zone_land.py`, `extract.py`, `renames.py`, `data/quests.json`.
- `build_human.py`'s `RACES`, for the ogre.
- `CLAUDE.md` and `TODO.md`.

## Order of the build
1. **Land:** ground, the lake and its dam's levels, joined to Highpeak, passes and roads. Then the concept and seam checks and the walk through the Southgate.
2. **Render the ogre** for approval.
3. **Brannoch Hold, the dam, the statues, the lodge, the mound, the dig and the mine;** nature and clutter.
4. **Creatures and loot,** then the quests.
5. **Maps** and measurements.
6. **Docs** and the full check run.
