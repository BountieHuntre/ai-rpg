# Moonshore

**Status:** approved (2026-12-17); built one at a time. One of the four 10-20 zones ([overview](levels_10_20.md)).

**Picture:** [layout](moonshore/layout.png), from `moonshore/draw_layout.py` over the world map's land. Redraw it with `python docs/concepts/zones/moonshore/draw_layout.py`, then `<console exe> --path C:/ai-rpg -s res://docs/concepts/zones/render_layout.gd -- moonshore`.

## What it is, and why
Moonshore is the world plan's stand-in for classic's Darkshore, levels 10 to 20, and the Wood Elves' next step after Eldergrove Isle.

It is a long, dark coast of ruined elven towns under blue-green woods, running north to south across a narrow channel from the isle. Starhaven, the elves' harbour town, is its heart. Round it:
- the old towns' ruins are haunted by their highborne dead;
- Mossback bearfolk (classic's furbolgs) have gone mad in their den;
- Dusk cultists (classic's Twilight's Hammer and Dark Strand) gather in the south and the north-east;
- naga come ashore at the northern ruins;
- owlfolk keep their isle in the Cliffwater Mere.

Its creatures, loot and quests are Darkshore's.

## Where it goes
- **The whole planned zone:** x -1200 to -200, z -4400 to -2600 (1000 by 1800), across the channel east of Eldergrove Isle.
- **Its land:** the world map gives it land from about z -4650 to -2600. That's the coast down its west side and the land east to the Rotwood and Starfall Glade.
- **Its square:** x -1200 to -200 by z -4100 to -3100 (1000 yards), its middle. The north and south ends lie outside it, as the Steppe's do (about 17% of its land).
- **Passes:**

  | Pass | Where | State |
  |---|---|---|
  | Dimwood | (-700, -2600) | shut gate |
  | the Rotwood | (-200, -3400) | shut gate |

  Neither neighbour is built, so Moonshore has no land way in.

## The ferry
The world plan joins Moonshore to Eldergrove Isle by ship. The world map's land puts the isle's Eastern Strand only 160 yards of sea from Moonshore's coast at Starhaven, across a channel from z -4050 to -3500. So the crossing is a real boat:
- **The boat:** a small elven sailing boat, from Aldgate's moored ships' pieces, made smaller. It sails between a new pier on Eldergrove's Eastern Strand (-1390, -3820) and Starhaven's pier (-1225, -3820): about 25 seconds across, waiting about 20 seconds at each pier.
- **The ride:** it's a moving platform. The player, bots, pets and anyone else standing on its deck ride with it. A bell rings as it leaves.
- **The region:** Moonshore joins Eldergrove's region through the ferry, so Mossglen, Eldergrove Isle and Moonshore load together. It's a link of a new kind in `World.LINKS`, a ferry rather than a pass.
- **Bots** route over it: they walk to the pier, wait, board and get off at the far pier. A far bot (one ticked by the BotManager) crosses at the ferry's next arrival.
- **Where the land meets:** north of the channel the two zones' land touches. The edge mountains stand there as at any border without a pass, so the ferry is the way across.

The ferry is the first moving transport. The world plan's other ships, airships and the tram can be built on it later.

## How it looks
- **Ground:** the elven woods' textures (Mossglen's and Eldergrove's), darker: blue-green grass and moss, pale blue rock. Elven ruins of white stone, broken arches and fallen pillars in the north and middle.
- **Trees:** the elven trees, taller and darker. There's moonlight blue in the leaves, and old dead ones in the south.
- **Water:**
  - the sea all down the west;
  - the Cliffwater Mere in the north, with the Owlfolk Isle in it;
  - the Cliffwater running from the mere to the sea, with falls where it drops to the shore;
  - the channel to the isle.
- **Settlements:** Starhaven is Eldergrove's style: bowers, a walk-in long bower for the inn, a moonwell, the pier and a lighthouse of white stone. The ruins are white stone gone grey.
- **Climate:** elven, as the isle's, with more mist on the coast.

## Places
| Place | Where | What's there |
|---|---|---|
| **Starhaven** (classic's Auberdine) | (-1150, -3820), on the coast | The hub: bowers, the walk-in inn (an innkeeper), vendors, the pier and its ferry, a lighthouse, a moonwell and the zone's quest givers. The graveyard. |
| the Ruins of Elathien (Ruins of Mathystra) | (-780, -4540), the north | naga on the shore, 18-20 |
| the Tower of Vaelthas (Tower of Althalaxx) | (-430, -4330) | Dusk cultists round a broken tower, 17-19 |
| **the Owlfolk Isle** | (-850, -4250), in the Cliffwater Mere | owlfolk, 13-16 |
| the Sunken Spire (Bashal'Aran) | (-580, -4080) | a ruined shrine; ghosts and cultists, 12-14 |
| the Ithral Ruins (Ameth'Aran) | (-730, -3650) | restless highborne ghosts in a ruined town, 14-17 |
| Mossback Den (Blackwood Den) | (-420, -3560) | the Mossback bearfolk's camps and cave, 15-18 |
| the Hazeshore (Mist's Edge) | (-1180, -3480) | Greywater mirefin and crabs on the shore, 12-15 |
| the Old Grove (Grove of the Ancients) | (-620, -3080) | rotting barklings, 17-19 |
| Pellwick's Dig (Remtravel's Excavation) | (-1150, -3120), on the shore | a dig; its scholar's quests, 16-18 |
| the Duskwater Vale (Twilight Vale) | (-1000, -2850) | Dusk cultists' camp, 18-20 |
| **the Fallen Glaive** (the Master's Glaive) | (-620, -2760) | a great crashed glaive (a huge curved blade of dark metal half buried in a crater), cultists, 19-20 |

Beasts roam between:
- foreststriders (tallbirds) and crabs near Starhaven;
- moonstalkers (shadecats) and thistle bears in the middle;
- bears and tallbirds in the south.

## Roads
- **The Shore Road** runs from Dimwood's pass north past the Fallen Glaive and through the woods to Starhaven.
- **The north road** goes on past the Sunken Spire and the mere to the Ruins of Elathien.
- **The Rotwood road** branches east to the Rotwood's pass.

## Creatures, quests and loot
- **Creatures:** Darkshore's, renamed:
  - Blackwood furbolgs as Mossback bearfolk;
  - moonkin as owlfolk;
  - Greymist murlocs as Greywater mirefin;
  - Stormscale naga as Tidescale;
  - Twilight's Hammer and Dark Strand cultists as Dusk cultists (dressed Humans and Wood Elves);
  - the highborne ghosts;
  - rotting ancients as rotting barklings;
  - foreststriders, moonstalkers, thistle bears and tide crawlers;
  - the rares (renamed): Murkdeep, Lady Moongazer, the Den Mother and others.
- **Quests:** about 30 of Darkshore's:
  - Starhaven's (the bearfolk's corruption, the mirefin, the shore's wrecks, the cultists, the ruins' ghosts, the owlfolk);
  - the Dig's;
  - the ferry quests to and from Eldergrove;
  - an escort or two (Darkshore has the game's kind: a follower walks home).
  Classic's Darkshore threshers live underwater, and the game has no swimming creatures yet; their quests are left out, noted in TODO.md.
- **Loot, vendors and objects:** classic's.

## What it reuses, and what's new
**Reused:**
- `Zone`, the elven textures, elf trees, bowers and the moonwell;
- the long bower;
- Aldgate's ship and lighthouse pieces;
- the Wood Elf and Human models;
- the Ditchjaw (bearfolk), mirefin (naga too), barkling, tallbird, tiger (moonstalkers), bear and crab models.

**New:**
- **The zone:** `scenes/levels/moonshore/` (`Moonshore`) and `data/zones/moonshore.tres`.
- **The ferry**, as above: `scenes/objects/ferry.gd` (`Ferry`), its route in the layout, and the ferry link in `World` and `BotManager.route`. Eldergrove gets its pier.
- **The owlfolk:** a new model, rendered and sent to you first. A great owl-bear on two legs: a heavy feathered body, a round owl face with huge eyes and a beak, antlers, wings folded as arms, and taloned feet. It's on the humanoid rig (as the harpy's wings are), so it casts with its wings raised. It's kept for later zones' owlfolk.
- **The ghost look:** a pale, softly glowing, half-see-through setting on the character shader, for the Ithral Ruins' highborne and later zones' ghosts.
- **The Fallen Glaive:** the crashed blade, baked as one solid.
- **Ruins:** broken arches, fallen pillars and roofless halls of white stone, as `Buildings` pieces.

## Files and data it touches
**New:**
- `scenes/levels/moonshore/*`, `data/zones/moonshore.tres`;
- `scenes/objects/ferry.gd`;
- its land file;
- creature looks;
- baked buildings;
- its two checks.

**Changed:**
- `World.CONTINENTS` and `LINKS`: Moonshore, joined to Eldergrove Isle by the ferry.
- `BotManager.route`: crossing by ferry.
- Eldergrove Isle: its pier on the Eastern Strand, and its map repainted, with Mossglen's, Kareth's and the world's.
- `Zone.PASSES["kareth"]`: Moonshore's two passes.
- `export_zone_land.py`, `extract.py`, `renames.py`, `data/quests.json`.
- `build_human.py`, for the owlfolk; `shaders/character.gdshader`, for the ghost look.
- `CLAUDE.md` and `TODO.md`.

## Order of the build
1. **Land:** ground, the coast and the mere, passes, roads. Then the concept check.
2. **The ferry** and Eldergrove's pier. Then a player and a party bot crossing both ways.
3. **Render the owlfolk** for approval.
4. **Starhaven, the ruins, the Fallen Glaive and the camps;** nature and clutter.
5. **Creatures and loot,** then the quests.
6. **Maps** and measurements (the region's load with the ferry).
7. **Docs** and the full check run.
