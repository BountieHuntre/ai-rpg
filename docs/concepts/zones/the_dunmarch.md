# The Dunmarch

**Status:** approved (2026-12-17) and built (2026-12-19); the harvest scarecrow and dust devil approved 2026-12-18. 26 quests rather than about 30 (the dungeon's and the Thornwild's wait), and the People's Watch's agent stands in the Watch's inn. One of the four 10-20 zones ([overview](levels_10_20.md)).

**Picture:** [layout](the_dunmarch/layout.png), from `the_dunmarch/draw_layout.py` over the world map's own land (`the_dunmarch/land.*`). Redraw it with `python docs/concepts/zones/the_dunmarch/draw_layout.py`, then `<console exe> --path C:/ai-rpg -s res://docs/concepts/zones/render_layout.gd -- the_dunmarch`.

## What it is, and why
The Dunmarch is the world plan's stand-in for classic's Westfall, levels 10 to 20. It's the Humans' next step after Harrowfield.

It is abandoned coastal farmland, gone to stubble and dust, where the brigands (the brotherhood Harrowfield's masked thieves belong to) gather an army of the dispossessed in the old town of Brack. A people's watch of farmers holds the one hill left to the Crown.

Its creatures, loot and quests are Westfall's:
- the harvest scarecrows the brigands set working the fields;
- the boars, coyotes and vultures;
- the Ditchjaw gnolls, Harrowfield's;
- the mirefin on the coast;
- the brigands themselves.

## Where it goes
- **The whole planned zone:** x -1700 to -500, z 1000 to 2200 (1200 by 1200), south-west of Harrowfield and south of Aldgate.
- **Its square:** that same rectangle, so its edge mountains are laid round it.
- **Its land** (from the world map): a coast all down its west side, with a cape in the south-west where the lighthouse stands, and a strip north of the square between Aldgate's hills and the sea. About 18% of its land lies outside the square: the coast and that northern strip.
- **Passes**, at the middle of each shared border:

  | Pass | Where | State |
  |---|---|---|
  | Harrowfield | (-500, 1100) | open: Harrowfield's shut gate there goes |
  | Gloamwood | (-500, 1700) | shut gate |
  | The Thornwild | (-1100, 2200) | shut gate |

  Aldgate shares its north border but isn't linked (no pass, as in classic), so Aldgate's hills stand there as mountains.

## How it looks
- **Ground:** Harrowfield's farmland textures, drier and paler: gold stubble and fallow fields gone to weeds, a few ploughed ones round the farms still worked, broken fences and empty barns. In the south-east the Dun Flats are dust and dry dirt. The Knife Hills are rocky in the south. Sandy cliffs and beaches line the coast.
- **Trees:** few. A thin scatter of Harrowfield's oaks, wind-bent along the coast, and orchards by the farms.
- **Water:** the sea along the west, the Brack Water creek from the Knife Hills to the sea, and the millpond at the Mill at Brack.
- **Settlements:** Harrowfield's timbered plaster farmhouses and barns, many roofless or burnt (`house` with no roof, scorched colours). Saltmere Watch is a palisaded hilltop with a stone watchtower. The Mill at Brack is a ruined town of stone and timber round a great broken mill.
- **Climate:** farmland, as Harrowfield's. More wind and dust, with rain off the sea.

## Places
These are in the layout's places. **Towns:**

| Place | Where | What's there |
|---|---|---|
| **Saltmere Watch** (classic's Sentinel Hill) | (-1100, 1600), on a hill in the middle | The People's Watch: a palisade round the hilltop, a stone watchtower, a walk-in inn (an innkeeper), a smith and a provisioner, the Watch's captain and most of the zone's quest givers. The graveyard. |
| **Gullcove** (Longshore) | (-1800, 1500), on the shore | A fishers' hamlet, overrun by mirefin. Its last fisher gives the coast's quests. |

**The farms**, from the north:

| Place | Where | What's there |
|---|---|---|
| the Pellmoor farm (Furlbrow's) | (-800, 1100), by the Harrowfield road | a pumpkin farm, its scarecrows 10-11; a deed to find |
| the Tolley stead (the Saldeans') | (-900, 1290) | a family still holding out; the stew and pie quests |
| the Marlow farm (the Molsens') | (-1300, 1330) | brigands, scarecrows, 12-14 |
| the Hedley stead (the Jansens') | (-650, 1300) | Ditchjaw gnolls, 12-14 |
| the Alder farm (Alexston's) | (-1430, 1680) | harvest reapers, 14-16 |
| the Barren Acre (the Dead Acre) | (-700, 1550) | scarecrows, 14-16 |
| Hollin's Rest (Demont's Place) | (-1500, 2050) | a haunted farmstead, 18-20 |

**The wild places:**

| Place | Where | Who's there |
|---|---|---|
| Rookhole Mine (Jangolode) | (-1550, 880), north of the square | burrowlings, 11-13: a cave lair |
| Sandcliff Quarry (the Gold Coast Quarry) | (-1620, 1200) | brigand miners, 13-15: a quarry pit and a cave |
| The Dun Flats (the Dust Plains) | (-750, 1950) | dust devils, Ditchjaw, 16-18 |
| **The Drowned Lighthouse** (Westfall Lighthouse) | (-1980, 1950), on the cape | mirefin round its foot, Old Gloom-Eye, 15-18. A tall stone lighthouse, its lamp out (the Keeper of the Flame quest lights it). |
| **The Mill at Brack** (Moonbrook) | (-1250, 2000) | the brigands' town, 16-20: ruined houses, a great broken mill over the millpond, the brotherhood's hall |
| **The Undermines** (the Deadmines) | (-1290, 2050) | a dungeon, 17-26: its mouth in the mill's cellar, sealed for now |
| The Knife Hills (the Dagger Hills) | (-950, 2120) | a brigand camp, Ditchjaw, 18-20 |

Between them, beasts roam the open fields:
- boars and coyotes in the north;
- fleshripper vultures in the middle;
- coyotes and dust devils in the south-east.

## Roads
- **The Coast Road** runs from Harrowfield's pass west past the Pellmoor farm, south-west to Saltmere Watch, then south through the Mill at Brack to the Thornwild's pass.
- **Branches** run:
  - east from Saltmere Watch to Gloamwood's pass;
  - west to the Drowned Lighthouse;
  - north-west to Sandcliff Quarry.

## Creatures, quests and loot
- **Creatures:** Westfall's, from their classic `creature_template` entries, renamed:
  - the Defias as brigands (Harrowfield's names, and new ones for the Pillagers, Highwaymen and Knuckledusters);
  - the Riverpaw as Ditchjaw;
  - the murlocs as mirefin (coastrunners, raiders, oracles);
  - Goretusk boars, coyotes, fleshripper vultures, dust devils;
  - the harvest watchers, reapers and rust golems as harvest scarecrows and reapers;
  - the rares (renamed): the Foe Reaper, Vultros, Sergeant Brashclaw, Master Digger, Old Murk-Eye.
- **Quests:** about 30 of Westfall's, given by their places' stand-ins:
  - the stew, pie and heirloom quests at the Tolley stead;
  - Pellmoor's deed;
  - the Watch's militia and patrol quests (gnoll paws, brigand bandanas);
  - the harvest scarecrows;
  - the coast's mirefin and Old Gloom-Eye;
  - Keeper of the Flame at the lighthouse;
  - a hidden treasure chain;
  - the brotherhood chain up to the Undermines' door.
  Quests that go into the dungeon or other zones are left out until those are built.
- **Loot, vendors and quest objects:** classic's, through `extract.py`'s lists, as every zone's.

## What it reuses, and what's new
**Reused:**
- `Zone`, Harrowfield's textures, oaks and farm buildings;
- `palisade`, `watchtower`, `house` (hollow and roofless), `barn`, `well`, `furnish`;
- Aldgate's lighthouse piece for the Drowned Lighthouse;
- the sealed-mouth grate;
- the brigands' dressed Humans, the Ditchjaw, mirefin, boar, wolf (coyotes, sandy), swoop (vultures), crab and burrowling models.

**New:**
- **The zone:** `scenes/levels/dunmarch/` (`Dunmarch`, its `.tscn` with its NPCs) and `data/zones/dunmarch.tres`.
- **The harvest scarecrow:** a new humanoid model, as the barkling was. Lumbering, of iron hoops and planks with straw spilling out, a scythe for one arm and a carved pumpkin-lantern head that glows. It's in one colour set for the watchers and darker, rustier ones for the reapers and golems.
- **The dust devil:** a spinning funnel of sand and straw, with a swirl of particles, sliding over the ground.
- **The Mill at Brack's great mill:** a broken stone mill tower with its sails torn, from `BuildingKit` pieces.

Both new models are rendered and sent to you before they go in.

## Files and data it touches
**New:**
- `scenes/levels/dunmarch/*`, `data/zones/dunmarch.tres`;
- `data/world/zone_land/the_dunmarch.*`;
- creature looks in `data/creatures/`;
- baked buildings;
- `tests/checks/dunmarch.check` and `quests_dunmarch.check`.

**Changed:**
- `World.CONTINENTS` and `LINKS`: the Dunmarch, joined to Harrowfield.
- `Zone.PASSES["aldmark"]`: its two other passes; Harrowfield's gate opens.
- Harrowfield's, Aldgate's and Ashford Vale's maps are repainted; so are the Aldmark and world maps.
- `export_zone_land.py`'s `BUILT`.
- `extract.py` and `renames.py`, re-exported; `data/quests.json`.
- `build_human.py`'s `RACES`, for the scarecrow.
- `CLAUDE.md` and `TODO.md`.

## Order of the build
1. **Land:** ground, heights joined to Harrowfield, passes, roads, water, the coast. Then `concept`, `seams` and the walk through the pass.
2. **Renders for approval:** the harvest scarecrow and the dust devil.
3. **Saltmere Watch, Gullcove, the farms, the Mill at Brack, the lighthouse and the sealed mouth;** nature and clutter.
4. **Creatures and loot,** then the quests.
5. **Maps,** land export, measurements.
6. **Docs** and the full check run.
