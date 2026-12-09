# Aldgate, the kingdom's capital

**Pictures:** [layout](aldgate/layout.svg) (rendered: [layout.png](aldgate/layout.png)); the 3D prototype's views in [aldgate/prototype/](aldgate/prototype/) (run it: `<console exe> --path C:/ai-rpg res://tools/concepts/aldgate/prototype.tscn`, fly with WASD, Q/E, Shift and right-drag; 1-9 and 0 jump to the first ten views)

## What it is, and why
Aldgate is the Humans' walled capital on Aldmark's western harbour. The world plan already has it (`docs/world/`, stands in for classic's Stormwind City). Harrowfield's west pass leads to its shut gate today.

It is the crown of the Alliance, and it must look it: the grandest place in the game, white stone and blue slate and gold, with giant statues and towers that stand over everything. It's also the first capital, and the first place in the game where every class and profession trains under one roof. That makes it worth the walk from Harrowfield at level 8-12.

It is **a city and nothing else**: no wild land, no creatures to hunt. It is kept **tight and crowded**: a walled ring about 310 by 370 yards by the bay, its districts packed against each other with narrow lanes between close-set, two-storey houses, and hills closing in round the walls, so it never feels empty.

## Where it goes
- **Square:** the plan's 800 by 800 yards at x -1300 to -500, z 200 to 1000, west of Harrowfield. The world map gives it land over all of it, except a bay in the north-west corner (x -1300 to -1150, z 220 to 500), which is the Harbour. The city stands in the west of the square by the bay (walls at x -1100 to -790, z 325 to 710); the rest is steep hills, with one valley running east from the walls to Harrowfield's pass, the Kings' Road, and the Aldwater coming down from the south-east.
- **Levels:** none; it's a city (`levels: null` in the plan). It sits in Harrowfield's map group, so its map is reached from Harrowfield's.
- **Links:** only Harrowfield's west pass at (-500, 600), which opens. The city is a dead end: the Dunmarch, south of it, doesn't join it (the world plan's link is gone), so the south side is edge mountains like the north and west.

## The city
The city walls stand about 310 by 370 yards, with a round tower every 70 yards or so, and two gates:
- **the Gate of Kings** in the east, at the end of the Kings' Road from Harrowfield's pass;
- **the Harbour Gate** in the west wall, as great as the Gate of Kings, the way between the city and its harbour, which lies outside the wall on the bay.

The Aldwater comes down from the south-east hills, runs west through the south of the city as a stone-banked canal under three bridges, out under the west wall and along it into the bay.

### How it looks
The style is the city's own: a high, pale, gilded Gothic, unlike the timber and thatch of the farm towns.
- **Stone and colour:** white limestone walls with a warm cream trim, deep blue slate roofs, gold on every finial, spire tip, window frame and statue's sword. Blue and gold banners hang from the walls and towers.
- **Skyline:** tall and pointed. The towers have steep conical blue roofs with gold finials. The Cathedral's twin spires (about 55 yards) and the Keep's great tower (about 60) can be seen from Harrowfield's pass.
- **The Gate of Kings:** a great gatehouse between two round towers. Before it, a bridge over a moat; beyond it, **the Kings' Walk**, a broad avenue lined with eight colossal statues (about 15 yards tall on 4-yard plinths) of the kingdom's founding kings and champions, swords point-down before them. The first thing anyone coming from Harrowfield sees.
- **Cathedral Square:** the Cathedral of the Dawn, with flying buttresses, a rose window over a great arched door, and gold-tipped pinnacles. Before it, **the Dawnbringer**, the city's greatest statue (about 25 yards): a robed figure with her hands raised, standing in a round fountain about 22 yards across. Over her hands floats **the Dawnbringer's Sun**, a holy artifact: a glowing white-gold orb in a ring of the same light like a halo, the ring turning round the orb as a ring round a globe, the orb bobbing, little dots of light floating up from it in a soft plume of sparkles, their glow spreading wide round them and their warm light on the square. A glowing healing mist rises round her: big soft puffs of mist in the sun's own pale gold light curl up from her fountain, swelling, turning and fading as they climb round her to the sun, over a soft gold glow about 18 yards across at her foot narrowing up to the sun (never even: uneven bands rise through it and brighter streaks drift round it), with motes of light rising in it; the same mist wreathes the sun itself, curling up round it.
- **The King's Keep:** on its rise, up a grand stair flanked by stone lions. A tall square keep with corner turrets, ringed by round towers, all roofed in blue cones.
- **The Harbour:** outside the west wall: a quay along the bay with wooden piers and moored ships, warehouses and cranes between the quay and the wall, the Harbour Gate behind them, a lighthouse at the end of the breakwater, and **the Harbour Lion**, a giant stone lion on the breakwater watching the sea.
- **The Starward Spire:** the tallest thing in the Lower Town, about 100 yards to the crystal: a round white tower 22 yards across on a plinth, five floors of 9 yards each, two slim turrets bound to its sides, buttresses with pinnacles round its foot, a balcony ringing its fourth floor, and a crown of corbels and merlons under a violet spire. Over the point a violet crystal floats inside two tilted gold rings, shining a little itself in **a soft violet glow**, with sparks and motes thrown out from it every way. Round the tower: glowing violet shards circle it at three heights (the lowest well out from the balcony and turrets), each bobbing and turning; motes spiral slowly up its sides; and a circle of runes glows on the gravel round its foot, slowly turning. Inside: open double doors under an arch; every floor a ring round a central column with a stair winding up it through each floor's railed well; tall windows all round; bookcases against the walls and lamps, violet and warm. Its magisters will be the mages' trainers when the game has a mage class; for now the Spire holds the Enchanting trainer and supplies.
- **Streets:** all paved. The Kings' Walk is the one broad avenue, lamps all down it. Off it, a few main streets wind through the city (to the Harbour Gate, along both banks of the canal, north to south over its bridges), and each district is cut into small, uneven blocks by crooked lanes and alleys, 3.5 to 8 yards wide, meeting in little squares with a well.
- **Buildings:** never in rows or a grid. They follow the streets, fronting them at uneven widths, set back a little more or less and turned slightly off true, with gaps and alleys between; behind them, back houses, sheds and workshops fill the blocks' insides at odd angles. White stone and timber under blue slate and red tile, one to two storeys of every height.

### Districts
| District | Where | What's there |
|---|---|---|
| **The Kings' Walk and the Trade Row** | from the Gate of Kings west to Cathedral Square, about 130 yards: the statues, the keep's stair off its north side, a row of shops wall to wall down its south side | Provisioner, armourer, weaponsmith, clothier, bags and Trade Supplies. The Weapon Master **Aldric Vane**. |
| **The King's Keep** | north-east, on its terrace inside its own wall, its stair down to the Walk | The great hall you walk into: **King Edmund Aldane** on his throne with his court (a steward, a herald, guards). |
| **The Cathedral of the Dawn** | at the head of the Walk, its front to the gate, on Cathedral Square with the Dawnbringer | A cathedral you walk into: pews, an aisle and an altar. **Archbishop Oswin Hale**. Its churchyard is the city's graveyard. |
| **The Old Town** | north-west, between the cathedral, the keep and the Harbour Gate | Lanes of close-packed houses. The inn, **the Gilded Gull**, on the street to the Harbour Gate, with **Marta Gull** behind the bar. The class trainers' halls. |
| **The Lower Town and Crafters' Lane** | the south, either side of the Aldwater's canal | Crowded houses over the canal; Crafters' Lane at its west end holds the profession trainers (Herbalism, Mining with a forge, Skinning). |
| **The Magisters' Quarter** | the south-east corner, both banks of the canal, behind a low wall with iron railings | The city's green: lawns with oaks, clumps of shrubs and drifts of flowers (the game's own herbs: Mageblossom, Crownblood, Violet Lotus...); gravel walks between clipped hedges and flower boxes, with openings onto the lawns; rings of flower beds round the fountain's pool and the Spire's gravel; clipped topiaries in stone pots (cones by the Spire's steps, balls by the walks); shrubs along the railings; statues of magisters; and its own bridge. At its south end, **the Starward Spire**, the magisters' great tower you walk into (below). |
| **The Harbour** | outside the west wall, through the Harbour Gate | The quay, piers, warehouses and cranes. Ships are moored as scenery; ships to sail come later. **Harbourmaster Wenna Pike**. |

### Trainers and services
- **Every class:**
  - Spellsword: **the Hall of Edges**, Old Town;
  - Falconer: **the Mews**, a loft with perches, Old Town;
  - Gravecaller: **the Lamplit Crypt**, under the Old Town.
- **Every profession:** Crafters' Lane, but Enchanting in the Starward Spire.
- **The inn,** with a hearthstone keeper as in other towns.
- **The weapon master** in the Trade Row.
- **City guards (NPCs)** at the gate, the keep and the squares. They don't fight, but bots asked where something is answer from the layout, as now.

### Not in it yet (left for later)
The plan's theme names these, but each is a system the game doesn't have. They'd each need their own plan:
- **The bank:** there's no bank system yet.
- **The ships:** there's no sailing yet.

## Quests
- **Shipment to Stormwind** (classic Elwynn, left out of Harrowfield because the city didn't exist): now Harrowfield's delivery to Aldgate's Harbour, under the game's own name.
- **A short welcome chain** from Wexford's Marshal Edric Thorne: report to the Gate of Kings' guard captain, then to the King's Keep. Each step is a delivery or talk-to with modest XP. It uses classic's Stormwind arrival quests, renamed, wherever they fit.

## What it reuses, and what's new
**Reused:**
- `Zone` (ground, edge mountains, passes, pass gates, water, roads, clutter, enclosures);
- the city's own ground textures (Harrowfield's grass, cobbles for streets);
- `BuildingKit`/`Buildings` (`house` with timber and storeys, hollow rooms and `furnish`, `chapel`, `wall`, `tower`, `battlements`, `well`, `stall`, `crate`, `barrel`);
- `Npc` trainers and vendors, `Fire`, lights and dust shafts, the vale's bridge.

**New:**
- `Buildings.city_wall`, `round_tower` (a drum tower with a conical roof and gold finial) and `gatehouse`, built from `wall` and `battlements`;
- `Buildings.cathedral` (a long nave with aisles, flying buttresses, two west spires and a rose window), from `chapel`'s parts;
- `Buildings.keep` (a square keep with corner turrets over a great hall), and a throne for `furnish`;
- statues, each one baked solid mesh: eight kings for the Kings' Walk, the Dawnbringer, the Harbour Lion and the stair's lions; a fountain, lamp posts and planters;
- the two lights, in the effects' pixel look (`Vfx`'s sprites, no outline, glowing past white so the Bloom option makes them shine): a soft rising-glow shader (brightest on its axis, soft edges, fading in at its foot and out up high, faint bands drifting up), glows, the healing mist (soft puffs painted in code, added over what's behind), sparks thrown out in a sphere, rising and circling motes, the circling shards, the rune circle on the ground (painted in code) and the floating sun; each kept to the Spell Effects option (Off: the beam and glow only) and skipped far off as other effects are, with their numbers on the Tuning tab;
- a texture for the white stone and the blue slate, if the existing stone and slates don't take the colours well;
- harbour pieces: quays, piers, cranes and warehouses from blocks and planks, and one baked ship model (scenery, one solid mesh);
- vendors' and trainers' lists for the new NPCs (existing classic lists, renamed);
- 25-35 NPCs.

## Files and data it touches
**New:**
- `scenes/levels/aldgate/aldgate.gd` and `.tscn`
- `data/zones/aldgate.tres` (layout)
- `data/world/zone_land/aldgate.*`
- `data/zone_edits/aldgate/` (none at first)

**Changed:**
- `World.CONTINENTS` and `World.LINKS`: the city added, and Harrowfield's west pass opened;
- `scenes/levels/buildings.gd`: the new pieces;
- the ship model, baked to `assets/models/nature/ship.res` or `art/models/`;
- the quest data: `tools/classic_db/extract.py`'s `QUESTS` and `data/quests.json`;
- `data/classic/vendors.json`, where needed;
- the creature and NPC looks: `data/looks/outfits.tres` for the guards and the royal court;
- the zone maps: Harrowfield's map gets Aldgate's marker as a hotspot (the capital art from `TODO.md`), and Aldgate gets its own parchment map; the continent maps are redrawn without the Dunmarch road;
- `CLAUDE.md` and `TODO.md`.

## How it's checked
- **Ground joins:** Aldgate's and Harrowfield's heights match along their shared border, and the west pass is walked end to end.
- **The look:** the prototype's views against the built city's, from the same places.
- **Bots:** they walk in through the Gate of Kings, train at each trainer (through the enclosures), and leave.
- **Performance:** frame time in the city with 200 bots, measured against Wexford side by side, as the walk-in buildings and NPC count are the cost.
- **Zone maps:** both maps rebaked; the Aldgate marker opens the city's map, and right-click goes back to Harrowfield.
- **Quests:** the delivery and welcome quests run end to end with a scratch save.
- **Logs:** no errors.
