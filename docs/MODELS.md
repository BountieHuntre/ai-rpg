# Models in Blender

The game's characters, creatures and gear are built by two Blender scripts:
- `tools/models/human/build_human.py`: every race and humanoid creature, with all the gear;
- `tools/models/beasts/build_beasts.py`: beasts, spiders, birds and bats.

Each build makes the skeleton, the meshes and every animation, then exports `assets/models/<name>/<name>.glb` for the game. You can tune a model's proportions with sliders, or take its mesh over and shape it by hand. The skeleton and animations always come from the scripts, so changes to them still reach hand-made models.

## Opening a model

To open a model in Blender:
- in the game, use the Developer tab's **Edit Model in Blender** (pick the model, then Open), or the console's `editmodel <name>`;
- or by hand:
  ```
  blender tools/models/human/orc.blend --python tools/models/model_panel.py -- orc
  ```

Blender opens with the **AI RPG** tab in the 3D view's sidebar (press N). If there's no `.blend` for the model yet, the panel builds one first.

Every export also starts Godot importing the new `.glb` in the background, which takes about 10 seconds. A running game shows it after Reload Game (Developer tab).

## Sliders: models built from code

- **Sliders:** the panel shows the model's shape numbers from the build script's JSON:
  - `tools/models/human/races.json`: legs, torso, width, head, hands, props and limbs;
  - `tools/models/beasts/species.json`: legs, length, width and head;
  - `tools/models/beasts/birds.json`: hip, length, girth, neck, beak, wing, tail...

  Each entry's `note` says what it is.
- **Rebuild and Export:** builds the model again in this window with the sliders' numbers and exports it. It takes about 25 seconds for a race and a few for a beast.
- **Save Numbers:** writes the sliders to the JSON, so every later build uses them.
- **Reset:** puts the sliders back to the JSON's numbers.

The scripts are read again on each Rebuild, so code changes count without restarting Blender. Spiders, scorpions, crabs and bats have no numbers of their own.

## Hand-made models

**Make Hand-made** saves the model's own meshes to `art/models/<name>.blend` (kept in git) and lists the model in `tools/models/hand_made.json`. From then on its build loads those meshes onto the skeleton instead of building them. The race's shared gear (weapons, shields, helms, shoulders, cloak) still comes from code, or from the hand-made gear below.

To work on a hand-made model:
1. Open it as above. The panel rebuilds it with your meshes, skeleton and animations, so you can scrub through the animations to check poses.
2. Shape the meshes freely: sculpt, add, delete.
3. Press **Save Mesh and Export**. It keeps the meshes in `art/models/` and exports the model. **Rebuild and Export** on a hand-made model saves your meshes first too, so it never throws away unsaved shaping.

**The game's rules for a mesh:**

| Rule | Why | Panel tool |
|---|---|---|
| Every face has a colour slot | U picks the slot (skin, chest, blade...), V the shade (0.5 is the slot's colour). The game colours each slot from the gear worn; there's no texture. | Paint Slot; Show Slots previews them in Material Preview |
| A pattern UV map in yards (`UVPattern`) | Lays weave, mail or planks under the colour | Pattern UVs, for new faces |
| Every vertex on a bone | Parts are rigid on their bone | Weight to Bone |
| Part names the game knows | `BodyMale`/`BodyFemale`, `HeadMale`/`HeadFemale`, `EarsMale`/`EarsFemale`, `Hair*`, `Beard*`, `Mane*`, `Feature0-2`/`FeatureF0-2`, `Marks*`, `Species_*`. The game shows and hides parts by name. | |
| Each part one closed solid | The one-piece rule | |

**Check** lists anything that breaks these rules. Save Mesh warns but still saves.

**The skeleton comes from the numbers.** Sliders on a hand-made model move its bones, but not your mesh, so set proportions before taking a model over.

**Back to Built** returns the model to code-built. Its `art/models/` file is kept, and Make Hand-made takes it up again.

## Hand-made gear

Gear is shaped on the Human. Open the Human, shape a part (`Main_sword`, `Shield_kite`, `Helm_plate`...), select it and press **Save Selected Gear**. It's kept as `art/models/gear/<Part>.blend`.

Every race's build then uses the hand-made part in place of the code's, reshaped for the race the same way built gear is, so a sword shaped once fits Dwarves and Gnomes too.
- **Rebuild All Races** puts the change on all of them (a few minutes).
- **Selected Gear Back to Built** removes a part's file, so the part is built from code again.

The same rules apply as for bodies: colour slots, pattern UVs, one bone (the weapon, shield or head bone it hangs from) and a closed solid.

## Buildings

Buildings are made in code when a zone loads, so they're edited through **Edit Zone in Blender** (`editzone`) like the ground and caves. See the zone edits notes in CLAUDE.md.
