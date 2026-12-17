# Ironmaw Hold, the Horde's capital

**Status:** approved and built, 2026-12-17 (`scenes/levels/ironmaw/`). Where the build departs from this concept is listed under "As built" at the end.

**Pictures:** [layout](ironmaw/layout.svg) (rendered: [layout.png](ironmaw/layout.png); redraw with `python docs/concepts/zones/ironmaw/draw_layout.py`, render with `<console exe> --path C:/ai-rpg -s res://docs/concepts/zones/ironmaw/render_layout.gd`).

## What it is, and why
Ironmaw Hold is the Orcs' capital, Kareth's answer to Aldgate. The world plan already has it (`docs/world/`; it stands in for classic's Orgrimmar). The Redsand Coast's east pass ends at its shut gate today.

It's the Horde's first city: the first place on Kareth where every class and profession trains together. It is worth the walk from Spikewall at level 8-12, as Aldgate is from Wexford.

Aldgate is high, pale, gilded Gothic. Ironmaw is its opposite:
- **The look:** a fortress dug into a red mountain. Dark iron, black timber and hides under red cliffs, braziers everywhere, and smoke from the forges.
- **The plan:** the city doesn't stand inside a ring of walls. It fills a branching canyon: hollows cut into the rock, joined by narrow ways, with only the canyon's mouth walled and gated.

It is **a city and nothing else**: no wild land, no creatures, herbs, ore or wild caves (as Aldgate).

## Where it goes
- **Square:** the plan's 600 by 500 yards, x 2300 to 2900, z -2400 to -1900, east of the Redsand Coast's northern half and north of Emberhollow.
- **Land:** the world map gives it far more land than its square. It runs north to about z -2900 and east to the sea at about x 3150. All of that is the **Iron Crags**: steep red mountains with no way in, falling to sea cliffs on the east coast. The zone's land export (`export_zone_land.py`) takes it, as every built zone's does.
- **The city:** sits in the square's west half. The canyon floor is levelled at one height, `CITY_Y`; the cliffs round it rise 35 to 60 yards.
- **Levels:** none (`levels: null` in the plan). It goes in the Redsand Coast's map group, so its map opens from the Coast's, as Aldgate's does from Harrowfield's.
- **Links:** only the Redsand Coast's east pass at (2300, -2150). It opens, and the gulch from it leads straight to the Iron Gate. Emberhollow, south of it, shares no way through: edge mountains stand there, as round all its other sides.

## The city
The canyon runs east from its mouth and branches. Every part is a **hollow**: an open floor cut into the cliffs, with its buildings against the rock walls. The hollows are joined by ways 15 to 25 yards wide, never straight.

### How it looks
- **Rock and colour:** the canyon walls are the Redsand Coast's red rock, banded and cracked. Buildings are black timber, rusted iron plate and red-brown hides, with iron spikes on every ridge and post. Banners are dark red with the clan's crest, a black iron jaw.
- **Fire:** braziers line every way, and the forges' smoke and sparks rise out of the Forge Hollow.
- **Skyline:** low under high cliffs. Above the rim stand only the Skyport's tower and the two carved warriors of the Warlord's Hall.
- **The Iron Gate:** two iron-clad gate towers on rock spurs across the canyon's mouth, with a wall of logs and spiked iron plates between them, and a pair of great iron doors standing open. Beyond them is the Anvil Court.
- **The Undying Flame:** the city's great sight, as the Dawnbringer is Aldgate's. In the middle of the Anvil Court stands a ring of black iron anvils round a pit, with a column of fire rising from it about 12 yards high. It is in the effects' pixel look: tongues of flame, a white-hot heart, embers spiralling up out of it, heat shimmer above, and a warm, flickering light across the court. It is on the Spell Effects option like Aldgate's lights (Off leaves only the light and a glow).
- **The Warlord's Hall:** cut into the canyon's east wall. Its front is a facade of carved rock, with a great doorway barred by iron. Either side of the doorway stands a warrior carved out of the cliff, about 25 yards tall, leaning on his axe. Inside is a hall carved from the rock (you walk into it) with columns, braziers, hanging banners, and the Warlord's seat of black iron on a dais.
- **The Dark Rift:** a deep, narrow cleft running north-east off the Narrows. Hardly any sun reaches its floor. It is lit red from below by the sealed mouth of the Ember Chasm at its end, with smoke drifting along it.
- **Buildings:** never in rows. They are:
  - round huts and longhouses (`Buildings.round_hut`, `Zone.palisade`, Spikewall's longhouse) of the city's own size and colours;
  - shops built into the rock (a timber front over a cave);
  - stilt huts at the Spirit Pools;
  - lean-tos, racks, bone piles and weapon stands.
- **Ways:** packed red earth, edged with stones and braziers. No cobbles.

### Places
| Place | Where | What's there |
|---|---|---|
| **The Iron Gate and the gulch** | the canyon's mouth, x 2430, with the gulch west to the pass | Gate guards. The Skyport's ramp starts in the gulch. |
| **The Anvil Court** | the first hollow inside the gate, about 140 by 120 yards | The Undying Flame. The inn, **the Smoking Tusk**, with **Mother Grukka** behind the bar. Provisioner, armourer, clothier, bags and Trade Supplies in stalls and rock-shops round its walls. Guards. |
| **The Narrows** | the way north-east from the court to the Rift | The busiest way: shops in the rock on both sides. |
| **The Dark Rift** | the cleft off the Narrows' end | **The Bone Den**, the Gravecallers' trainer, in a cave lit by green candles. Enchanting's trainer and supplies. At its end, the iron-grated mouth of **the Ember Chasm**, the dungeon (13-18), shut until dungeons are built. |
| **The Warlord's Hall** | east, up a broad way from the court to a yard under the east wall | The carved hall. **Warlord Groth Ironmaw** on his seat, with his court: his advisor, the troll seer **Ka'zala**, a herald and guards. |
| **The Forge Hollow** | south-east | Smithies, a working forge (`forge_at`), and the Mining, Skinning and Herbalism trainers. **The Blade Yard**, where the Spellswords train. The Weapon Master **Gorvak Steelhand**. |
| **The Spirit Pools** | south-west, down from the court | Three pools in the rock, with the Trolls' stilt huts round them. **The Perches**, the Falconers' trainer: a ledge of poles and hoods over the pools. |
| **The Ancestors' Ledge** | a shelf east of the pools, up rock steps | Stone cairns with lamps burning on them. **The Lanternbearers' shrine** and its trainer. The city's graveyard. |
| **The Skyport** | a tower on the north rim above the gate, reached by a switchback ramp from the gulch | An iron and timber tower with a mooring arm at its top. **Skymaster Rokka** is there. Airships come later; for now it's a lookout over the whole canyon. |

### Trainers and services
- **Every class:**
  - Spellsword: the Blade Yard;
  - Falconer: the Perches;
  - Gravecaller: the Bone Den;
  - Lanternbearer: the Ancestors' Ledge.
- **Every profession:** the Forge Hollow, but Enchanting in the Dark Rift.
- **The inn,** with a hearthstone keeper as in other towns.
- **The Weapon Master** in the Forge Hollow, teaching what the other three teach.
- **City guards (NPCs)** at the gate, the court, the hall and the Skyport. They don't fight; bots asked where something is answer from the layout, as now.
- **About 30 NPCs:** Orcs most, Trolls at the pools, a few Hornkin and Undead envoys.

### Not in it yet (left for later)
Each of these is a system the game doesn't have yet, and would need its own plan:
- the bank;
- airships (the Skyport's arm stays empty);
- the Ember Chasm dungeon.

## Quests
A welcome chain mirroring Aldgate's, in `data/own_quests.json` (ids from 960020):
1. **Commander Throgg** in Spikewall sends a sealed report to the city (the Horde's own Word for the Crown).
2. You deliver it to the Iron Gate's captain.
3. The captain sends you to Ka'zala in the Warlord's Hall.
4. Ka'zala takes you to the Warlord.
5. The Warlord sends you on errands:
   - to the Smoking Tusk;
   - up to the Skymaster (who looks out for the airships to come);
   - back to the Warlord, for a choice of chest pieces, as Aldgate's last step gives.

Beside it, from Ka'zala, there is one side quest for each class, to its trainer.

Races: the Horde's (classic RequiredRaces 178: Orc, Undead, Hornkin, Troll), as Aldgate's take 77. The Undead's and Hornkin's own start zones don't lead here yet, so their characters walk or use `tele`.

Classic Durotar quests that point to Orgrimmar can be added here as they fit (a delivery from Spikewall's innkeeper), each checked against what classic has.

## What it reuses, and what's new
**Reused:**
- `Zone`: ground, edge mountains, passes, water for the pools, roads, clutter, enclosures;
- the Redsand Coast's ground textures and its red rock;
- `BuildingKit`/`Buildings`: `round_hut`, the longhouse, `palisade`, `stall`, `crate`, `barrel`, hollow rooms and `furnish`;
- Aldgate's room tools (`_hall`, `_in_room`, `_shop`, `forge_at`) and its pass, gate and map-group handling;
- `Fire` for the braziers;
- `Npc` trainers and vendors, with classic's Orgrimmar vendor lists renamed;
- the zone-map bake, and Aldgate's way of drawing a capital on its parent's map.

**New:**
- **`IronmawCity`**, as `AldgateCity`: the canyon's layout, levelled floor, cliff walls and the hollows' buildings.
- **Canyon walls:** steep banded rock faces round each hollow and way, from the ground's height function, with ledges and overhangs. They have the rock texture and are one ground mesh, not props.
- **`Buildings.rock_shop`** (a timber and iron front set into a cliff, with a room behind) and **`Buildings.stilt_hut`**.
- **`Buildings.iron_gate`**: towers on spurs, a spiked wall and the doors.
- **The Warlord's Hall:**
  - a carved facade and a carved room in the cliff, built as a hollow in the rock (`Caves`' way of cutting a room, with a flat floor and square walls);
  - the two carved warriors, each one baked solid mesh.
- **The Skyport tower:** iron and timber, a ramp and a mooring arm.
- **The Undying Flame:** the fire column, embers, shimmer and light, in Vfx's pixel look, with its numbers on the Tuning tab.
- **Spiked iron trim** (`Buildings.spikes`) for ridges and posts.

## Files and data it touches
**New:**
- `scenes/levels/ironmaw/ironmaw.gd` and `ironmaw_city.gd`, and `ironmaw.tscn` (its NPCs);
- `data/zones/ironmaw_hold.tres` (its layout, climate desert);
- `data/world/zone_land/ironmaw_hold.*`.

**Changed:**
- `World.CONTINENTS`/`LINKS`: the city added and the Redsand Coast's east pass opened (`Zone.PASSES["kareth"]`'s Ironmaw entry);
- `scenes/levels/buildings.gd`: the new pieces;
- the carved warriors' bake;
- `data/own_quests.json`, `data/quests.json` and `data/items.json` (the report);
- `data/classic/vendors.json`, where needed;
- `data/looks/outfits.tres`: the Warlord's court and the guards;
- the zone maps: the Redsand Coast's map draws the city and its hotspot, and Ironmaw gets its own parchment map;
- `tools/world/export_zone_land.py`'s `BUILT`;
- `CLAUDE.md` and `TODO.md`.

## How it's checked
- **Ground joins:** Ironmaw's and the Redsand Coast's heights match along their shared border, and the pass is walked end to end.
- **The look:** the prototype's views against the built city's, from the same places.
- **Bots:** they walk in through the Iron Gate, train at each trainer (through the enclosures), and leave.
- **Performance:** frame time in the Anvil Court with 200 bots, against Spikewall's, side by side.
- **Zone maps:** both maps rebaked; the city's hotspot opens its map, and right-click goes back to the Coast.
- **The checks** (`tools/tests/run_checks.py`):
  - an Orc's welcome chain, as `quests` does Aldgate's;
  - `start_orc`;
  - a new check that walks a bot from Spikewall to the city;
  - every other check, still passing.
- **Logs:** no errors.

## As built
- **No 3D prototype.** The city was built straight from the layout; the built city's pictures stand in for it.
- **The seer is Seer Ka'zala**, not Vashka, which was too close to the Redsand Coast's Vashka Runeblade and Vashi Duskfang.
- **The zone's square is 500 yards** (x 2300 to 2800), as every zone's is square; the plan's land east of it (the Iron Crags to the sea) is the zone's through its land file.
- **The canyon is the ground.** `Ironmaw.height_at` cuts the hollows, ways, gulch, ledges and the Skyport's ramp into a massif with crags along its top; buildings are fitted against the hollows' walls by the ground (`IronmawCity._fit`), so they follow the rims.
- **The hollows are the drawing's shapes:** each a lobed oval with the layout's size and lobes (the same formula as `draw_layout.py`'s `blob`), the Dark Rift its drawn cleft, the Skyport and its switchback ramp where drawn. Two straight faces the drawing implies: the Anvil Court ends at the Iron Gate, and the Warlord's yard at the Hall's carved front. `draw_layout.py` also writes `ironmaw/shapes.json`, and the `ironmaw` check's `concept ironmaw` holds the built ground to it.
- **A fifth hollow** in the Dark Rift holds the Bone Den.
- **The quests:** Report from Spikewall (960020), Inside the Iron Gate, Before the Warlord, A Seat at the Smoking Tusk, Eyes on the Sky, Blood and Iron (960025); the seer's class quests 960031-960034.
- **Braziers, not street lamps:** the city's braziers line every way and burn day and night, built by the city, so `place_lamps.gd` isn't run for it.
