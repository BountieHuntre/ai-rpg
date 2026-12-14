# Editing content

Much of the game's content is in Godot resource files (`.tres`) rather than in scripts. Open one in Godot's FileSystem dock and edit it in the Inspector: colours have pickers, numbers have fields, some text fields offer dropdowns, and every field shows a tooltip saying what it does. The scripts keep only the rules.

**Live while the game runs.** In editor and debug runs, `ContentWatch` (`scripts/content/content_watch.gd`, an autoload) checks the content folders every half second (`CHECK_EVERY`). A file saved with Ctrl+S is read again and put into the running game at once, and the chat says what reloaded. Release builds don't watch; they just read the files.

| What | Where | Class (in `scripts/content/`) | On save |
|---|---|---|---|
| A creature's look | `data/creatures/<entry>_<name>.tres` | `CreatureLook`, read by `CreatureLooks` | Its creatures in the world take the new look |
| Creature models | `data/creatures/models.tres` | `CreatureModels` of `CreatureModelInfo` | Every creature with that model updates |
| A race's colours and choices | `data/looks/<race>.tres` | `RaceLook`, read by `CharacterLooks` | Every character model re-colours |
| Gear colours, NPC outfits | `data/looks/outfits.tres` | `OutfitLooks` with `TradeOutfit`s | NPCs pick their outfits again, and models re-colour |
| A zone's layout | `data/zones/<zone>.tres` | `ZoneLayout`, read by `ZoneLayouts` | The zone is rebuilt in place (about 2.5 s) |
| Icon maps | `data/icons.tres` | `IconMaps` with `IconWord`s | The interface redraws |

Script changes still need Reload Game (Developer tab) or a restart: Godot can't swap a running script.

## Creatures: `data/creatures/`

There is one `CreatureLook` per creature, named by its classic entry and its name (`3122_redclaw_lasher.tres`). A creature with no file is a capsule in a default colour.

- **size, color**:
  - Without a model, these are the capsule's scale and colour.
  - With one, the model's size is `size.x` over the model's base size (`models.tres`). The colour is a beast's coat or a humanoid creature's skin.
- **model**: one of `models.tres`'s models (`wolf`, `raptor`, `harpy`...), or a playable race for dressed creatures. Leave it empty for the capsule.
- **dressed**: a person of the model's race with a face of its own, wearing its band's colour (`band`) on head and chest, and a cloak (`cloak`) when it has no helm. The brigands' red gives them leather chests.
- **Gear**:
  - `main`: a weapon shape (`sword`, `axe2h`, `staff`...). Leave it empty for bare hands.
  - `off`: an `Off_*` or `Shield_*` part.
  - `helm`: a `Helm_*` part.

  Gear only shows on humanoid creatures.

**Adding a creature** (one that's in the classic data, `extract.py`'s `CREATURES`): duplicate a similar creature's file, rename it, and set `entry`.

**Adding a model** means building it in the Blender build scripts (`tools/models/...`), then adding it to `models.tres` with its base size and whether it's a beast.

## Characters: `data/looks/`

- **`<race>.tres` (`RaceLook`)**:
  - skins and hair colours to choose from;
  - eye colour, and `glowing_eyes` (the whites glow too);
  - tusk, horn and bone colour;
  - for character creation, the feature and markings' titles and choice names, plus the markings' `paint` colour.

  A race with no file takes the Human's. Keep as many skins and hair colours as the Human has, so any look fits any race.
- **`outfits.tres` (`OutfitLooks`)**:
  - armour palettes (`cloth`, `leather`, `mail`, `plate`; each item picks one colour);
  - `name_colors`: words in item names that set a colour;
  - gems by quality, and the smallclothes, trim, wood, steel, strap and parchment colours;
  - `trades`: what each trade's NPCs wear (`TradeOutfit`):
	- the chest from a palette or from colours of its own, darkened if set;
	- its patterns, one picked;
	- whether the legs and their pattern match the chest.

	A trade with no entry wears the everyday outfit.

The model parts (hair styles, beards, helms, shoulder pieces) are named in `scenes/characters/humanoid_model.gd`, as they belong to the model files.

## Zones: `data/zones/<zone>.tres`

The file is named after the zone script's folder (`ashford_vale`, `harrowfield`...). It is a `ZoneLayout`:

| Field | What it holds |
|---|---|
| **places** | Named circles: bots' talk, the world map's names and places to explore. List them smallest first. |
| **flats** | Level ground for camps and towns. A flat's `key` is the name the zone's code uses for it (`DELVE` → `FLATS[DELVE]`), so its buildings follow it wherever it is in the list. Keep the key, and change the centre, radius and height freely. |
| **hills** | Rounded hills: centre, radius and height. |
| **stream, roads** | Lists of points. |
| **woods** | Circles where the trees grow. |
| **spawns** | A creature `entry` (its name is filled in beside it in the editor), a centre and radius, and how many. Order matters: it names the creatures, and saved corpses go by name. Add new groups at the end. |
| **chests, quest_objects, enclosures, spell_focuses** | Scattered chests; quest bodies and barrels (named for `quests.json`); walled places with their gates (for bots); spell focus points. |

Saving the file rebuilds the zone in place (`World.rebuild_zone`):

- **Kept:** corpses, the player and the party.
- **Lifted:** anyone standing in the zone is put on the new ground if it rose.
- **Let go:** targets and debuffs from the old zone's creatures.
- **Worked out again:** the minimap, bots' path cells and nameplates.
- **Not kept:** emptied chests come back full.

`rebuildzone` (the Developer tab's Rebuild Zone button) does the same after a script change to a zone's builders.

### Placing in the editor

Open a zone's scene (`scenes/levels/<zone>/<zone>.tscn`). The Zone Editor plugin (`addons/zone_editor/`) shows the zone behind its NPCs as the game builds it: ground, water, caves, buildings, trees and rocks. Its layout is drawn on the ground, each kind in its colour with its name:

| Colour | Kind |
|---|---|
| white | places |
| green | woods |
| brown | hills |
| yellow | flats (code key in brackets) |
| tan | roads |
| light blue | the stream |
| blue | walled places |
| red | spawns (creature and count) |
| orange | chests |
| cyan | quest objects |
| violet | spell focuses |
| pink | buildings and props (their outlines) |
| mint | buildings and props added in the editor |

**Moving things:**
- Click the ground to select the zone, then drag the handles:
  - a circle's middle moves it, and the point on its rim sizes it;
  - roads and the stream move a point at a time;
  - a walled place has its two corners, and its gate's outside and inside.
- Handles are their kind's colour. Handles sharing a spot (a camp's place, flat and spawns all centred on it) are spread round it on short lines, and dragging one moves its own entry's spot; names near each other are stacked.
- **Show Kinds** in the Zone menu turns kinds off (their lines, handles and names), to get at the others; it's remembered for the project, and adding one of a hidden kind shows it again.
- Dragging an entry's handle also shows it in the Inspector, for its other fields (a spawn's creature and count, a flat's height).
- Values changed in the Inspector (a spawn's count, a circle's radius, a name) redraw its circle, name and creatures as you change them.
- **Each change saves the layout file at once**, Inspector edits included:
  - Ctrl+Z undoes it;
  - a running game rebuilds the zone live;
  - the preview is baked again a few seconds later, so buildings follow their flats.
- Each spawn's creatures stand where the game puts them, and are added, taken away or moved as its count or circle changes (a creature new to the zone shows as a red capsule until the next preview).

**The Zone menu** (in the 3D view's toolbar):
- **Add at View Centre:** a new place, flat, hill, wood, spawn, chest, spell focus, road or walled place at the ground in the middle of the view. Spawns, chests and focuses copy the one last picked (else the first).
- **Add Point After Selected:** adds a point to a road or the stream after the point last dragged.
- **Delete Selected:** deletes the entry last picked. Flats with a code key can't be deleted, only moved. Deleting a spawn renames the ones after it.
- **Refresh Preview**, **Show Preview** and **Show Names**.

**Moving things together:**
- NPCs have handles too (light blue, with their names and a line the way they face), so they can be moved with the layout.
- **Shift-click** handles to gather a group: the one picked before joins too, and Shift-clicking a member takes it out. The group's handles turn yellow.
- Dragging any member's handle moves the whole group: entries, buildings, props, added buildings and NPCs, each NPC kept on the ground. A circle's rim still sizes just that one.
- Dragging a building's (or an added building's) turning handle turns the whole group about it, NPCs and quest objects facing round with it.
- **Select Everything Inside** (Zone menu) groups everything inside the circle or walled place last picked, with it: a camp, a village or the priory in one go. **Clear Group**, or clicking a handle outside the group, ends it.
- **What stands in a building goes with it.** An NPC or walled place whose middle is inside a building's outline (the smallest one, if they nest) moves and turns with that building, shown by a pink line to its middle; with a group, with each building in it.
- **Detach / Attach Picked** (Zone menu): click an NPC's or walled place's handle, then this, and it stays put when its building moves (its line goes); again puts it back. Kept in the layout's `detached` list, with undo.
- One Ctrl+Z puts the whole group back. When NPCs moved, the change is the scene's: save the scene (Ctrl+S) to keep them; the layout saves itself as ever.

**NPCs** are the scene's own nodes. Move them with their handles or Godot's gizmo. The preview has collision, so Snap Object to Floor (Page Down) stands them on the ground or a floor.

**The preview:**
- It's baked by a headless run of the game (`tools/zones/zone_preview.tscn`, about 20-50 s) into `build/zone_preview/<zone>.scn`, which isn't saved in the scene and isn't in git. The run also bakes the zones joined to that one.
- The baker keeps running while the editor is open, so after a saved change the zone is rebuilt and its preview swapped in within a few seconds. It's started again on opening a zone outside the ones it built, or whose scene or script changed since.
- Clutter, lights and effects aren't in it.

**Buildings and props** are laid out in the zone's script, and moved from there in the editor. Each one the code builds (a `BuildingKit` building such as a house, chapel, wall, well, stall or crate; a baked solid such as a tipi, bower or great tree; a `Props` box, roof or cylinder such as a tent, a crate or a post) is outlined in pink with a handle in its middle:
- Drag the middle handle to move it. It rises and falls with the ground between its two places.
- Pick it (click its middle) and a second handle appears beside it: drag that to turn it, in 5° steps.
- What moves with it: its collision, a building's room furniture, lamps, fires, room dust and the bare ground under it. What doesn't: NPCs (move them yourself), walled places for bots (drag their corners), and things the code places beside it on its own (a forge's spell focus, torches set by the zone).
- Each move is a `ZoneBuilding` in the layout's `buildings` list: the building's id, its middle where the code puts it, how far it's moved, how far turned, and `lift` (yards up or down, set in the Inspector). Delete Selected on a building deletes its move, putting it back.
- Smaller things a zone's code draws itself are groups of their own too: forges (their Smelting spot goes with them), anvils, gate arches and gates, the gallows, war drums, pillars, the brew kettle, fences, bales, ruined walls. A fire burning on a prop (a brazier's) moves with it.
- Ids come from where the code builds it ("Priory/Buildings:13", "BrigandCamp/prop:0"; groups by name, "Priory/Buildings:anvil"), so they hold while the zone's code builds in the same order. Adding a building or prop to the code before others in the same group gives the later ones new ids, and their moves then land on the wrong one, as reordering spawns renames creatures.
- A building edited in Blender is drawn from its saved mesh and isn't moved; move it in Blender.

**Adding buildings and props:** the Zone menu's **Add Building at View Centre** adds one where the middle of the view meets the ground:
- Houses, chapels, sheds, barns, stalls, wells, watchtowers, towers, walls and round huts, built by the zone's own builders (`Buildings`).
- Crates, barrels, tents, boxes and cylinders.
- The baked solids: tipis, log huts, longhouses, totems, bowers, the great tree, moonwell rings and the silver gate.

Each is outlined in mint with a handle in its middle to move it. Pick it and two more appear: one beside it to turn it, and one on its corner to size it (a baked solid's sets how big it's drawn). Its other fields are in the Inspector:
- **style**: its colours and textures, the ones the zones use (Plaster and thatch, Stone and tiles, Logs and hides...). A new one takes the style of the one picked.
- **hollow**: a house or chapel you can walk into, and **furnish** for a house's room (cottage, hall, inn); **storeys** (2 is jettied).
- **size**'s height, **lift**, and a **name** shown over it.

It stands with its lowest corner on the ground, so on a slope it sinks into the hill rather than floating; put it on a flat to sit level. Moving or turning it shows at once; a new size or style shows when the preview is rebuilt, a few seconds later. Delete Selected deletes it. Added buildings are the layout's `placed` list (`ZonePlaced`), built by `Zone.build_placed`, and don't need code.

Street lamps are kinds too (`lamp_iron`, `lamp_stone`, `lamp_brazier`, `lamp_crooked`, `lamp_moon`, `lamp_totem`), lit from dusk to dawn. `tools/zones/place_lamps.gd` puts them round a zone's towns; give one you want it to leave alone a name other than "Street lamp".

Fields are laid out in the zone's script. Hand-shaped ground and caves are Blender edits (`data/zone_edits/`, `editzone`).

## Icons: `data/icons.tres`

An icon key is the name of a PNG in `assets/icons/`. These are painted by `tools/icons/icon_painter.gd`; after adding a key, bake it with `tools/icons/bake_icons.gd`.

- **`spell_icons`, `weapon_skill_icons`**: icons by a spell's exact name.
- **`talent_words`, `item_words`, `creature_portraits`**: words looked for in a name, in order; the first found wins. Put a longer phrase before a shorter one it contains ("healing potion" before "potion"). Item words are lower case.

The rest of the rules are in `ui/icons.gd`: weapon types, armour slots, qualities, spell families and schools.

## How the files were made

`tools/content/extract_content.gd` wrote every file once from the tables the scripts held (`-- --only=creatures|looks|zones|icons`), keeping each table entry's code comment as its name (`tools/content/zone_notes.py` read the zones' comments). The tables are gone from the scripts now, so the files are the source, and the converter has nothing more to read.
