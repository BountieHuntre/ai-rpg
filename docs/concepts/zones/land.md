# Zones take the world map's land

Every built zone grows to the land the world map gives it, out to the map's coastline, with sand and shallow, wadeable sea beyond. The map itself doesn't change. The pictures are drawn from the map's own data: run `tools/world/export_zone_land.py`, then `tools/world/export_zone_layouts.tscn`.

- [All zones on one page](land/sheet.html)

Inside each zone's square, the map and the game already agree, except for the Redsand Coast's sea. The new land lies outside the squares.

## What changes in every zone
- **Coast sides open up.** On sides where the map's land runs on, the wall of edge mountains is taken away and the land rolls on: hills, woods and the zone's own ground textures.
- **The shore.** A beach about 12 yards wide runs down into wadeable sea. Where nothing lies beyond (the end of the sea margin), an invisible wall stops you.
- **Borders.** Wherever new land meets another zone's land, a band of mountains stands on the border, as on the squares' shared edges. The passes are unchanged.
- **Herbs, ore and caves.** Herbs and ore come at the usual density for the land's area (20 herbs and 8 ore per 400 by 400 yards), never on the beach. Wild dens come two per 400 by 400 yards, up to four.
- **Creatures.** Creatures on the new land are the zone's own, at its levels; every creature named below already lives in that zone. The new land is open hunting ground, with no new quests unless asked for. New spawn groups go after the old ones, so saved corpses keep their names.
- **Roads.** A dirt road runs from the nearest existing road to each new place.

## The zones

### Ashford Vale (1–6): [picture](land/ashford_vale.svg)
Two wedges of about 40,000 square yards each, west and east of the vale, between Highpeak and Harrowfield.
- **West:** *the Westbrook Terraces*, vineyard terraces stepping down from the vale, with its wolves among the vines.
- **East:** *Brigand's Lookout*, a rocky knoll with a brigand watch camp of Brigand Footpads (5–6) and a lean-to.

### Harrowfield (6–12): [picture](land/harrowfield.svg)
Two small wedges in the north, beside Ashford Vale (about 40,000 and 20,000 square yards).
- **North-west:** *the Fallow Downs*, rough grazing with Flintback Boars (7–8) and Mangy Wolves (5–6).
- **North-east:** *Ridgewood Copse*, a stand of trees with Forest Spiders (5–6) and a Young Forest Bear (8–9).

### Frosthollow (1–6): [picture](land/frosthollow.svg)
A big snowfield west of the valley (260,000 square yards; 62% of its map land), down to a frozen western shore.
- *Rimewater Strand*: a snowy beach with ice floes. Ragged Young Wolves (1–2) roam the drifts.
- *The West Diggings*: a Stonejaw trogg dig in the foothills, with Stonejaw Troggs (1–2) and Raiders (3–4), in a wild den.
- *Boar Downs*: Small Crag Boars (3) between the valley and the shore.
- *Icemane Floe Camp*: an Icemane Troll Whelps' fishing camp on the ice (3–4).

### Highpeak (6–12): [picture](land/highpeak.svg)
- **South-west:** a broad strip of about 200,000 square yards running to a shore.
  - *Coldwater Strand*, with an Icemane fishing camp of Icemane Trolls (7–8) and a Headhunter (8–9).
  - *the Leopard Shelf*: rocky slopes with Snow Leopards (7–8).
  - Winter Wolves (7–8) between them.
- **North-west, south-east and north:** thin strips of snowy hills with Crag Boars of the zone's levels. No new places.

### Gravesend (1–6): [picture](land/gravesend.svg)
The biggest change: about 410,000 square yards to the west (75% of its map land) and a separate island of 84,000 square yards to the north-west.
- *The Gravesend Barrows*: rolling downs of old barrow mounds and leaning stones, with Rattlebone Skeletons (2–3).
- *The Drowned Hamlet*: a ruined fishing hamlet on the shore (three roofless cottages), with Wretched Zombies (1–2) shambling in the shallows.
- *Scavenger's Strand*: Young and Ragged Scavengers (1–3) on the beach.
- *The Webbed Thicket*: a dead wood with Young Duskweb Spiders (2–3) and Duskweb Spiders (3–4).
- *The Sea Caves*: a wild den in the coastal cliffs, with Mangy Gloombats (3–4).
- *The Isle of Lanterns*: the north-west island, reached by wading. A broken lighthouse stands there, the Sunward Crusade's lookout, held by Sunward Converts (3–4) and Initiates (4–5).

### Duskmoor Glades (6–12): [picture](land/duskmoor_glades.svg)
- **North-west** (about 215,000 square yards, running to the sea):
  - *the North Shore*: a Murkfin village of huts on the sand, with Murkfin Shorecreepers (9–10), Tidecallers (9–10) and Puddlejumpers (7–8);
  - *the Gallows Point*: a headland with a gibbet, haunted by Wailing Ancestors (9–10).
- **South-west** (about 78,000 square yards): *the Ashworth Woods*, dark woods with Cursed Darkhounds (7–8) and Greater Gloombats (6–7).

### Emberhollow (1–6): [picture](land/emberhollow.svg)
A red beach and dunes south-east of the canyon (about 180,000 square yards).
- *The Ember Sands*: dunes with Sand Scorpions (3) and Dustback Boars (1–2).
- *The Cinder Shrine*: an Ember Cult shrine of standing red stones on the shore, with Ember Imps and Ashstalkers (3–4).

### Redsand Coast (6–12): [picture](land/redsand_coast.svg)
This zone follows the map and changes most inside its square. As built (the map gives it no west coast, so everything by the sea went to the north-east inlet):
- **The south sea became land:** the red flats run to the mountains on the Fogmarsh border. The old shores are *the Redclaw flats* (west) and *the salt flats* (east), with the Redclaw lizards still on them.
- **The north-east inlet,** past the hills north of the Ironmaw road, round a bay of sea:
  - *The Tidebone trolls' stilt village* on its eastern shore (Elder Rokaji, Healer Vashi, Tazgo), with Venomtail Scorpions south of it.
  - *The Tidebone Isles* in the inlet, with Vazzar, his Cursecallers and Thralled Trolls, and the cage.
  - The Saltmarch humans' *Stranded Keep* on the rise above it, and their *wreck* in its shallows with the toolboxes, with Sailors, Marines and Lieutenant Harwick.
  - The Clawfolk and the shore crabs on its shores.
  - A road north from the Ironmaw road to the keep, with a branch to the village.
- **The Redwater** runs south to *the Redwater pools*, where the Mudjaw Crocodiles are.
- **What stays:** everything else keeps its place, including Spikewall, Skull Rock, Ironmaw Hold's gate, the harpies, the centaurs, the tuskfolk gulch and the Ember Cult camp. Quests keep their objectives; the givers who moved went with their camps, and the quest texts say where.
- **Left out:** the Elder Dustback Boars weren't added to the old south.

### Sunfold Camp (1–6): [picture](land/sunfold_camp.svg)
South of the camp (about 75,000 square yards), *the Southern Breaks*: grassy breaks with Tallbirds (1–2), Mountain Cougars (3–4) and Battleboars (3–4).

### The Tallgrass (6–12): [picture](land/the_tallgrass.svg)
Two tiny corners (about 10,000 square yards each). They're open grass with Prairie Wolves (5–6); no new places.

### Mossglen (1–6): [picture](land/mossglen.svg)
A ring of land round the north, west and east of the glade (about 195,000 square yards; 55% of its map land), down to the sea all round.
- *The Starwater Strand*: a moonlit beach with Young Shadecats (1–2) and Thistle Boars (2–3).
- *Fenhollow*: a fenling camp in the shore reeds, with Fenlings (2–3) and Fenkin (3–4).
- *The Webbed Grove*: Silkwood Spiders (3–4) among the trees.

### Eldergrove Isle (6–12): [picture](land/eldergrove_isle.svg)
- **East and round the island** (about 440,000 square yards, out to the sea):
  - *the Eastern Strand*, with Strigid Owls and Hunters (5–9) in the shore woods;
  - *Twistbark Shore*, a Twistbark bearfolk camp of log huts with Warriors, Shamans and Defenders (6–8);
  - *the Mirewood*, a boggy grove of Barkling Rippers and Mirebeasts (7–10);
  - *the Drowned Shrine*, a ruined moonwell half in the sea, with Dark Sprites (6–7).
- **North-west** (about 46,000 square yards): *Silkwood Hollow*, with Silkwood Silkspinners (8–9) and a Giant Silkwood Spider (10).

## Questions for the user
1. Are these new places right for each zone, or should some new land stay as plain open ground?
2. Should the new land have new quests now, or only hunting ground for now?
3. For the Redsand Coast: do the moves (the troll village and isles to the west coast, the keep and wreck to the north-east inlet) look right?
