# Painted zone maps

The world map's zone view would show a painted map of the zone in place of the top-down render. Each map is drawn from the zone as the game builds it (`tools/world/export_zone_maps.gd`), in world yards with no bending, so the player's arrow, party, quest markers and place names sit exactly where they are in the world. Names stay the game's own, drawn over the picture in Cinzel as the continent view does.

Five looks, all in the world map's own style: watercolour pixels on parchment, an inked coast with ripples, dashed ink borders, and the world map's own mountain, hill and tree glyphs. They differ in how much of the zone they show. Each is shown on Ashford Vale and Harrowfield, enlarged as the game would show them. The painter is `tools/world/paint_zone_maps.py --style=<name>`.

## 1. Atlas: the world map, close up (3 yards a pixel)
Biome washes, mountains on the edge ridges, hill glyphs on rises, a tree glyph where each tree stands (thinned so they don't touch), roads dotted in ink, and each building as a little pixel icon in its roof's colour (a house, a chapel with its cross, a tower, a barn, a hall, a hut), with walls drawn as battlemented lines.

![](1_atlas_ashford_vale.png)
![](1_atlas_harrowfield.png)

## 2. Relief atlas (3 yards a pixel)
The atlas over the land's shape: slopes lit from the north-west and faint contour lines every 9 yards of height.

![](2_relief_ashford_vale.png)
![](2_relief_harrowfield.png)

## 3. Survey (2 yards a pixel)
Finer and truer: buildings as their real outlines seen from above in their roofs' colours, every tree, the ground's rock, dirt and sand, light shading and contours every 6 yards.

![](3_survey_ashford_vale.png)
![](3_survey_harrowfield.png)

## 4. Sepia survey (2.5 yards a pixel)
An old surveyor's map: brown ink on parchment, coloured only by water and woods, slopes hatched on their shaded side, contours, roads as ruled double lines, buildings as inked outlines, and trees as stippled dots.

![](4_sepia_ashford_vale.png)
![](4_sepia_harrowfield.png)

## 5. Painted relief (2.5 yards a pixel)
The land's shape painted boldly: strong light and shade, woods as deep green washes in place of tree glyphs, roads and rock as the ground shows them, building outlines, and only a few peaks.

![](5_painted_ashford_vale.png)
![](5_painted_harrowfield.png)

## 6. Chart, the one chosen (2.5 yards a pixel)
The sepia survey (4) in colour: the land's own washes (red earth, snow, dead grass...), woods in green, roads filled in between their ink lines, rock in its stone's colour. Landmarks stand on round badges: caves (a big mouth for a lair, a small one for a den), campfires, the graveyard, forges and moonwells. Passes are red arrows pointing out across the border. In the game, hovering a landmark names it, and each pass is labelled "To <zone>".

![](6_chart_ashford_vale.png)
![](6_chart_harrowfield.png)

## Either way
- **One picture a zone:** `assets/textures/zone_maps/<zone>.png`, and `data/world_map/zones/<zone>.json` with its corner and yards a pixel. They're baked like the world map: run the export, then the painter, then re-import.
- **In the world map,** the zone view draws the picture, zooms with the wheel and drags to pan like the continent view, with the player, party, quest givers, objectives and place names over it. Zones without a picture yet fall back to the render.
- **Rebuilding:** after a zone changes (layout, edits, new buildings), bake its map again.

# Barriers where a zone's links lead to unbuilt zones

Every zone is built as it would be with its linked zones built: the pass to each linked zone is carved where the world map draws it (the middle of the shared edge, where the map's ridge opens), with the road running to it. Where the zone on the other side isn't built yet, a barrier stands across the pass. These are the sixteen links from built zones to unbuilt ones, in world yards:

| Zone | To | Pass at | Today |
|---|---|---|---|
| Harrowfield | Aldgate | (−500, 600), west edge | edge mountains |
| Harrowfield | Dunmarch | (−500, 1100), west edge | edge mountains |
| Harrowfield | Redcrag | (500, 750), east edge | edge mountains |
| Harrowfield | Gloamwood | (0, 1200), south edge | the south watch and bridge |
| Highpeak | Anvilhold | (−400, −1400), north edge | Anvilhold Gate, shut |
| Highpeak | Brannoch | (500, −950), east edge | Southgate, shut |
| Duskmoor Glades | the Ossuary | (−1400, −4800), north edge | edge mountains |
| Duskmoor Glades | Ashpine | (−1700, −3600), south edge | edge mountains |
| Duskmoor Glades | the Withering | (−1100, −4650), east edge | the east barricade |
| Eldergrove Isle | Silverbough | (−2600, −4200), west edge | Silverbough Gate |
| Redsand Coast | Ironmaw Hold | (2300, −2150), east edge | Ironmaw's gate, shut |
| Redsand Coast | the Sunburnt Steppe | (1300, −1500), west edge | edge mountains |
| Redsand Coast | Fogmarsh | (1800, −1400), south edge | edge mountains |
| the Tallgrass | Windspire | (−1000, 1000), south edge | the Windspire lifts |
| the Tallgrass | the Sunburnt Steppe | (−300, 400), east edge | edge mountains |
| the Tallgrass | Cragspire | (−900, −200), north edge | edge mountains |

The barrier fits the place:
- **The shut gates already there** (Anvilhold, Southgate, Silverbough, Ironmaw) stay, moved onto the pass if they aren't on it.
- **Elsewhere:** a rockslide of the zone's own crag rocks heaped across the pass's floor, with an invisible wall across the gap. A sign or a guard says why where it suits (a Wexford guard at the Gloamwood road: "The road south is closed until the bridge is mended.").
- **When the far zone is built,** its barrier is taken away and the pass joins as the passes do today.
