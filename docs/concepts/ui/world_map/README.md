# Concept: the in-game world map

Approved and built (2026-12-03): `ui/world_map.gd`'s continent view, baked by
`tools/world/draw_game_map.py`. The page here reads the game's own files
(`data/world_map/`, `assets/textures/world_map/`).

Open `index.html` here with the world-map preview server (repo root on port 8766):
http://localhost:8766/docs/concepts/ui/world_map/index.html

## What it is

The world map (M) gets a painted map of each continent: pixel art on parchment, in
the look of an old hand-drawn map.

- Land is washed in watercolour, tinted by each zone's land.
- The coastline is inked, with ripple lines out to sea.
- Zone borders are dashed ink, and roads are dotted ink.
- Little pixel glyphs are drawn on the land:
  - mountains along the ridges between zones and in high lands;
  - leafy trees in forests, pines in the cold and dark, bare trees in the dead lands;
  - reeds in swamps, dunes in deserts and hills in rolling land.

The game draws everything else over the picture in the Gothic gilt style:
- zone names in Cinzel, coloured by faction, with their levels;
- the names of seas, capes and isles;
- a compass rose;
- the player's arrow and the party's dots.

Zones the character has never entered lie under fog, with their names in faded
italics, as in classic.

Today the World view lays the zones' minimap pictures side by side. The painted map
replaces it. A zone's own view stays the minimap picture, as now.

## Where it fits

- **The dropdown:** first the continent the character is on (Aldmark or Kareth),
  then its zones. The map opens on the zone you're in, as now. Right-click goes up
  to the continent, and clicking a zone on the continent opens it.
- **The other continent:** it isn't loaded in the world, so it isn't offered.
- **Shapes:** these come from the world map concept already approved
  (`tools/world/draw_map.py`: the plan's zones bent by noise, and the coast shaped
  by hand in `COAST`). The continent views are those same shapes, drawn again at
  10 yards a pixel. Unbuilt zones show too, always under fog, so the whole
  continent reads as a place still to explore.

## What it reuses, and what's new

**Reused:**
- `draw_map.py`'s land: zones, warp, coast, ridges, roads and outlines;
- the world map window (`ui/world_map.gd`): frame, dropdown, tooltips, quest
  markers on zone views, party dots and the player's arrow;
- `UiStyle` and the Cinzel font.

**New:**
- **`tools/world/draw_game_map.py`** (written for this concept): bakes
  `assets/textures/world_map/<continent>.png` and
  `data/world_map/<continent>.json`. The JSON holds:
  - the picture's bounds;
  - each zone's outline as polygons, its middle and its label size;
  - the named seas, capes and isles with their places;
  - a table for finding the map point of a world point, described next.
- **Placing the player:** the map bends the plan's rectangles, so a world point
  isn't drawn at the same spot on the map. The bake writes the inverse bend
  (`draw_map.unwarp`) sampled every 100 yards over the continent. The game reads
  it bilinearly, so the arrow always falls inside the zone it's really in.
- **Explored zones:** `GameState.explored_zones`, saved per character and set
  when `main.gd`'s `_check_zone` first sees you in a zone. Fog covers every other
  zone.
- **Display:**
  - The picture is shown at a whole number of screen pixels per map pixel,
    keeping the pixel look.
  - The wheel zooms in whole steps toward the mouse, and dragging pans.
  - Hovering a zone outlines it in gold and puts its name along the top. The
    hover test is `Geometry2D.is_point_in_polygon` on its outline.
- **Tuning:** label sizes, fog strength, zoom steps and the like are UPPER_CASE
  static vars on the Tuning tab.

## Files

- `tools/world/draw_game_map.py`: writes into `assets/` and `data/` once
  approved; for the concept it writes here.
- `assets/textures/world_map/`, `data/world_map/`
- `ui/world_map.gd`: the continent view, fog, zoom and pan, and placing units by
  the table.
- `scripts/autoload/game_state.gd` (`explored_zones`, saved) and `scenes/main/main.gd`
  (`_check_zone` marks them).
- `tools/release/packs.json`: the pictures go in the textures pack.
- `CLAUDE.md`, `docs/world/README.md`

## How it will be checked

1. Bake both continents, then do a headless import with no errors.
2. On a scratch save, open M at the vale, Harrowfield, Highpeak and, on Kareth,
   Emberhollow and the Tallgrass. Each time the arrow should sit inside the
   right zone and face the right way, and the party's dots should show.
3. Hover names, click into a zone and right-click back out.
4. Fog lifts from a zone on first entering it, and stays lifted after a reload.
5. Zoom steps stay crisp, with no blurred pixels.
6. Take a screenshot of each continent.

## What to decide

- **The look:** parchment and ink with watercolour land and pixel glyphs. Is that
  right, or should it be darker, closer to the gilt UI?
- **Fog:** fog over unexplored zones. Should it be on, or should everything show
  plainly?
- **Unbuilt zones:** should they show at all, fogged, or should the map show only
  the built zones' land?
