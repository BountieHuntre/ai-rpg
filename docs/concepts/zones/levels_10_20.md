# The 10-20 zones: overview

**Status:** approved (2026-12-17); built one at a time.

The world plan has four zones for levels 10 to 20, one past each starting region that has none yet. The Horde of Kareth already has the Sunburnt Steppe.

| Zone | Classic's | For | Joins | Concept |
|---|---|---|---|---|
| **The Dunmarch** | Westfall | Humans | Harrowfield | [the_dunmarch.md](the_dunmarch.md) |
| **Lake Brannoch** | Loch Modan | Dwarves, Gnomes | Highpeak | [lake_brannoch.md](lake_brannoch.md) |
| **Ashpine Forest** | Silverpine Forest | the Undead | the Duskmoor Glades | [ashpine_forest.md](ashpine_forest.md) |
| **Moonshore** | Darkshore | Wood Elves | Eldergrove Isle, by ferry | [moonshore.md](moonshore.md) |

All four concepts are approved together, as you chose. They're then built one at a time in that order (the Dunmarch first), each one finished, checked and shown to you before the next starts.

## What they share
Each is built as the Sunburnt Steppe was, to the new-zone standard:
- **Land and ground:** the world map's land, exported to `data/world/zone_land/`. The ground is textured, with baked nature and clutter.
- **Buildings:** walk-in, with their trainers and innkeepers inside.
- **Neighbours:** joined to each neighbour's ground in one piece, through an open pass. Every other link ends at a shut gate.
- **Content:** classic's creatures, loot, vendors and quests, renamed, with text of the game's own. Herbs and ore, caves, street lamps and weather go in too.
- **Opening the way:** each one opens a gate that's shut today:
  - Harrowfield's to the Dunmarch;
  - Highpeak's Southgate;
  - the Duskmoor Glades' to Ashpine;
  - Eldergrove's shore gets a pier.
- **Its region:** each joins its neighbour's region, so it loads with it:

  | Zone | Loads with |
  |---|---|
  | The Dunmarch | Ashford Vale, Harrowfield and Aldgate |
  | Lake Brannoch | Frosthollow and Highpeak |
  | Ashpine Forest | Gravesend and the Duskmoor Glades |
  | Moonshore | Mossglen and Eldergrove Isle |

  I'll measure each load before and after.

- **Ground step:** 4 yards, as the Steppe's. Lake Brannoch, the smallest and hilliest, may take 2.5; I'll compare before settling.
- **Hubs:** each has an inn with its innkeeper, vendors, quest givers and a graveyard. Class trainers and Weapon Masters stay in the start and second towns and the capitals, as in classic, where these zones' hubs train no classes.

## New pieces, by zone
Every new model is rendered and sent to you for approval before it goes in, as the Steppe's beasts were.

| New | For | What it is |
|---|---|---|
| **Harvest golem** | the Dunmarch | A lumbering farm construct of iron hoops, planks and straw, a scythe arm and a pumpkin-lantern head. Classic's harvest watchers and reapers. |
| **Dust devil** | the Dunmarch | A spinning funnel of dust and straw, with no limbs: a model with a turning shape and a particle swirl. |
| **Ogre** | Lake Brannoch | A huge, heavy-bellied brute with a small head, an underbite and big hands. On the humanoid rig, so it takes clubs and armour. |
| **Wolfman** | Ashpine Forest | A hunched wolf-headed man with a long snout, pointed ears, a mane and digitigrade legs. Classic's worgen. On the humanoid rig. |
| **Owlfolk** | Moonshore | A great feathered owl-bear on two legs, with antlers, round eyes and wings for arms. Classic's moonkin. |
| **Ghosts** | Moonshore | Not a new model: a ghost look (pale, glowing, see-through) on Wood Elf bodies, for the Ithral Ruins' highborne. A setting in the character shader. |
| **The ferry** | Moonshore | A real boat on the channel between Eldergrove and Starhaven. See [moonshore.md](moonshore.md). |
| **Dungeon fronts** | the Dunmarch, Ashpine | The Undermines' mouth under the Mill at Brack and the Wolf Lord's Keep's gate, sealed until dungeons are built, as the Steppe's two are. |

Stand-ins, as before, where a model would be wasted on a few creatures:
- naga use the mirefin;
- bearfolk keep the Ditchjaw gnoll, as the Twistbark do;
- troggs keep the dwarf body, as the Stonejaw do.

These go in TODO.md.

## How each is checked
- **`concept <zone>`** holds the built zone to its drawing's `shapes.json`: places, roads, passes, water, and for Moonshore the ferry's line.
- **Seams:** `seams` shows 0.00 against every built neighbour, and a walk goes through each open pass.
- **Its checks:** each zone gets its own `<zone>.check` and `quests_<zone>.check`, as the Steppe's:
  - every quest giver stands in the world;
  - a quest is taken, credited and handed in;
  - an exploration place works;
  - its vendors and loot are there;
  - a bot route crosses its pass.
- **The race's start check** goes on to the new zone: a Human walks to Saltmere Watch, a Dwarf to Brannoch Hold, an Undead to the Grave Watch, and a Wood Elf takes the ferry to Starhaven.
- **The full suite** passes, and logs show no errors.
- **Measured:** load times and frames at each hub with 150 bots.
