# Ashpine Forest

**Status:** approved (2026-12-17); built one at a time. One of the four 10-20 zones ([overview](levels_10_20.md)).

**Picture:** [layout](ashpine_forest/layout.png), from `ashpine_forest/draw_layout.py` over the world map's land. Redraw it with `python docs/concepts/zones/ashpine_forest/draw_layout.py`, then `<console exe> --path C:/ai-rpg -s res://docs/concepts/zones/render_layout.gd -- ashpine_forest`.

## What it is, and why
Ashpine Forest is the world plan's stand-in for classic's Silverpine Forest, levels 10 to 20, and the Undead's next step after the Duskmoor Glades.

It is a grey pine forest on a cold coast, the dead's road south to the human lands. The risen hold the Grave Watch, barrow-halls dug among old graves. Wolfmen haunt the forest round them, out of the Wolf Lord's Keep on its crag above the southern shore, and the villagers of Emberwick turn into them by night. The Spireward mages of Thistlemere (classic's Dalaran wizards) work their own ends by the lake. Grimhide gnolls (the Glades' own) dig in the north.

Its creatures, loot and quests are Silverpine's.

## Where it goes
- **The whole planned zone:** x -2300 to -1100, z -3600 to -2400 (1200 by 1200), south of the Duskmoor Glades.
- **Its square:** the same rectangle.
- **Its land** reaches well past the square: about 39% of it lies outside. There's a coast down its west side (land to x -2650) and land south of the square to a southern shore (z -2100). The Wolf Lord's Keep stands on that southern land.
- **Passes:**

  | Pass | Where | State |
  |---|---|---|
  | the Duskmoor Glades | (-1700, -3600) | open: the Glades' shut gate there goes |
  | Hallowbrook Foothills | (-1100, -3100) | shut gate |

  The Wolfcrag Peaks touch its north-east corner but aren't linked.

## How it looks
- **Ground:** the dead lands' textures (Gravesend's and the Glades': dead grass, dead leaves, mud, slate), greener and denser. Grey-green needles over dark earth, moss on the rocks and grey stone hills in the north-west. Pale grass grows round the old farms. The south's woods round the keep are darker.
- **Trees:** dark pines everywhere, thicker than any zone so far, with dead trees among them. It's the zone's look: a forest you walk through rather than a plain.
- **Water:** Shrouded Lake in the east, with the Lone Isle (classic's Fenris Isle) in it and a wolfman tower on the isle. There's also the sea along the west and south.
- **Settlements:**
  - the Grave Watch: barrow-halls with stone doors in a hill, graves and crooked lamps round them, in the Undead's dark slate style;
  - Thistlemere: a mages' village of pale stone with a violet-lit tower;
  - Emberwick: a timber village gone quiet;
  - the Wolf Lord's Keep: a grim castle on a crag (the outside only; its gate sealed).
- **Climate:** dead: fog, drizzle, grey skies.

## Places
| Place | Where | What's there |
|---|---|---|
| **The Grave Watch** (classic's Sepulcher) | (-1950, -3150) | The hub: walk-in barrow-halls in a hill (the Watch's dark lady and her deathguards, an innkeeper in the largest barrow, vendors, the zone's quest givers) and graves round them. The graveyard. |
| the Ruined Mill (Malden's Orchard and the Dead Field) | (-1760, -3420) | Grimhide gnolls, 10-12, round a broken mill |
| the Webbed Dark (the Skittering Dark) | (-2250, -3430) | a spider lair in the north-west hills, 11-13 |
| the Saltreach Hollow (North Tide's Hollow) | (-2530, -3180), on the coast | Tidefin mirefin, 11-14 |
| the West Strand | (-2560, -2800) | crabs along the coast, 12-15 |
| Orrin's Farthing (Olsen's Farthing) | (-1960, -2830) | a lost farm; wolves, bears, 13-15 |
| the Deepvein Mine (Deep Elem Mine) | (-1200, -2900) | Grimhide in a cave lair, 13-16 |
| **Thistlemere** (Ambermill) | (-1380, -2730) | the Spireward mages' town, 14-18 |
| the Lone Isle (Fenris Isle) | (-1360, -3300), in the lake | the wolfmen's tower, 16-18 |
| **Emberwick** (Pyrewood Village) | (-1700, -2500) | a village whose people are villagers by day and wolfmen after dark, 15-19 |
| the Peril Pines (Beren's Peril) | (-1550, -2250) | wolfmen camps, 17-20 |
| the Shore of Bones | (-2150, -2150), the south shore | wolfmen and shellbacks, 18-20 |
| **The Wolf Lord's Keep** (Shadowfang Keep) | (-2290, -2360), on a crag | a dungeon, 22-30: the castle's outer walls and towers on its crag, the gate sealed for now |

Beasts roam the woods:
- wolves and bats in the north;
- wolves, bears and spiders in the middle;
- bears and wolfmen scouts in the south-east;
- wolves and wolfmen in the south-west.

## Roads
- **The North Road** comes from the Glades' pass south past the Ruined Mill and the Grave Watch, through Emberwick, and on up to the Wolf Lord's Keep.
- **The Hallowbrook road** branches east along the lake's south shore to Hallowbrook's pass.

## Creatures, quests and loot
- **Creatures:** Silverpine's, renamed:
  - the Moonrage and Bloodfang worgen as wolfmen (their own names);
  - Rot Hide gnolls as Grimhide, the Glades' name;
  - Torn Fin murlocs as Tidefin mirefin;
  - Dalaran mages as Spireward;
  - Pyrewood villagers;
  - grey wolves, bears, Moonrage glutton spiders, vile bats, giant crabs;
  - the rares (renamed): Snarlmane, Gorefang, Ataeric and Old Vicejaw;
  - the wolfmen's chief on the Lone Isle (classic's Thule Ravenclaw), renamed.
- **Quests:** about 22 of Silverpine's, the Horde's:
  - the Grave Watch's deathguards' (gnolls, wolves, the mill);
  - the apothecary's errands for samples;
  - the Spireward mages and their orbs;
  - Emberwick's night;
  - the Lone Isle's chief;
  - the coast's mirefin;
  - the courier quests to and from the Glades.
- **Loot, vendors and objects:** classic's.

## What it reuses, and what's new
**Reused:**
- `Zone`, the dead lands' textures, pines and dead trees, caves;
- the Glades' houses, the mill and `chapel`;
- the Undead and Human models (the Spireward mages are dressed Humans in violet);
- the Ditchjaw (Grimhide), mirefin, wolf, bear, spider, bat and crab models;
- the sealed-gate grate.

**New:**
- **The zone:** `scenes/levels/ashpine/` (`AshpineForest`) and `data/zones/ashpine.tres`.
- **The wolfman:** a new humanoid model, rendered and sent to you first. Hunched and lean, with a wolf's head (a long snout, pointed ears, fangs, glowing eyes), a shaggy mane over the shoulders, clawed hands, digitigrade legs and a tail. It's on the humanoid rig, so it swings weapons and wears rags. Fur grey, brown or black by clan; it's kept for later zones' wolfmen.
- **Emberwick by night:** the village's people are Humans by day and wolfmen by night, using the day-night cycle's hour (`DayCycle`). They're two spawn sets that trade places at dusk and dawn.
- **The barrow-halls:** walk-in rooms dug into a hill, with stone fronts and doors.
- **The Wolf Lord's Keep's outside:** walls, towers and a gatehouse on the crag. A castle front of `Buildings.wall`, `tower` and `battlements`.

## Files and data it touches
**New:**
- `scenes/levels/ashpine/*`, `data/zones/ashpine.tres`;
- its land file;
- creature looks;
- baked buildings;
- its two checks.

**Changed:**
- `World.CONTINENTS` and `LINKS`: Ashpine, joined to the Duskmoor Glades.
- `Zone.PASSES["aldmark"]`: the Hallowbrook pass; the Glades' gate opens.
- The Glades' and Gravesend's maps are repainted, with Aldmark's and the world's.
- `export_zone_land.py`, `extract.py`, `renames.py`, `data/quests.json`.
- `build_human.py`'s `RACES`, for the wolfman.
- `CLAUDE.md` and `TODO.md`.

## Order of the build
1. **Land:** ground, the coast, the lake and its isle, joined to the Glades, the passes and roads. Then the concept and seam checks and the walk through the pass.
2. **Render the wolfman** for approval.
3. **The Grave Watch, Thistlemere, Emberwick, the keep's front, the mill and the caves;** the forest.
4. **Creatures and loot** (Emberwick's two sets), then the quests.
5. **Maps** and measurements.
6. **Docs** and the full check run.
