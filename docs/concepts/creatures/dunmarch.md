# The Dunmarch's new creature models

Status: approved 2026-12-17 (the scarecrow and the dust devil); in the game once the Dunmarch's creatures go in.

Two of classic Westfall's creatures have no model in the game to stand in for
them, so they get new ones. Every other Dunmarch creature reuses a model we
have (Humans for the Brackwater gang and farmers, mirefin for the Murkshore
murlocs, the gnoll, the boar, the vulture as the `swoop`, the crab, the
spider, the dressed `scarecrow` below for the golems).

## The harvest scarecrow (`scarecrow`, a HumanoidModel race)

![scarecrows](dunmarch/scarecrows.png)

Classic's Harvest Watcher, Harvest Reaper and Rusty Harvest Golem (levels
11-18, the Dunmarch's fields). A burlap sack of a body bound in three iron
hoops, planks nailed across its chest and back, straw spilling from the neck,
wrists and ankles, thin plank limbs in iron-bound boots, a reaper's scythe through its
right fist, the blade hanging from the shaft's far end, and a carved pumpkin for a head with its face lit from inside
(the glowing sclera slot). It moves on the humanoid rig and animations, so it
walks, swings and dies like the barklings.

- Harvest Watcher: pale sacking. Harvest Reaper: dark sacking. Rusty Harvest
  Golem: rust-red sacking, bigger.
- Built by `build_human.py` (`scarecrow_body`, `scarecrow_parts`, its head in
  `species_parts`), shape numbers in `races.json`, look in
  `data/looks/scarecrow.tres`. Rendered by `dunmarch/render_scarecrows.gd`.

## The dust devil (`dust_devil`, a BeastModel)

![dust devils](dunmarch/dust_devils.png)

Classic's Dust Devil (levels 18-20, the Dun Flats). A whirling funnel of sand,
narrow at the ground and wide at the top, streaked darker and paler as it
winds, puffs of dust round its open top and a skirt of dust at its foot, a
stone, a tangle of twigs and a stone caught up in it and riding its whirl.
While it lives, fine grains of dust spiral up round it and puffs are kicked
up round its foot, left drifting behind as it moves. Dying, it bursts: it
whirls faster and faster and swells, then the funnel is thrown flat and wide
and is gone, with what it carried, in a ring of dust blown out low along the
ground and sand raining down, and a mound of sand rises where it stood, stones
and twigs sliding out round it (its corpse, which is looted as any other).

- It whirls at a steady rate under every animation, attacks included,
  turned by the game (`BeastModel.spin`, `DUST_DEVIL_SPIN`) rather than
  keyed, so changing animation never jumps it; dying, it speeds up till it
  bursts, then stays still. Its animations only lean it forward as it moves,
  lash its top at a target and burst it (`DEVIL_BURST`; the dust is
  `Vfx.dust_burst`, set off by `BeastModel.spin` at `DUST_DEVIL_BURST_AT`,
  the whirl rising to `DUST_DEVIL_BURST_SPIN` times its speed before it).
  Four ring bones bend it, each with a spin bone carrying its sand and what
  it carries. The skirt of dust at its foot is on a bone of its own (`Base`)
  that nothing moves; the mound and each stone or twig round it are on bones
  of their own, hidden till it bursts.
- Its living dust is `Vfx.dust_swirl` (`DUST_GRAINS`, `DUST_GRAIN_LIFE`,
  `DUST_GRAIN_WHIRL`, `DUST_PUFFS`), off with Spell Effects Off and past the
  effects' range. The smoke puffs it and every smoke effect use come in
  `Vfx.WISP_SHAPES` shapes (`Vfx._puff`: soft round puffs thinning to ragged
  pixel edges), each particle showing one at random.
- One solid per bone (`JOIN_BY_BONE`), as the races' limbs are.
- Built by `build_beasts.py` (`DEVIL_BONES`, `devil_body`,
  `devil_animations`), coloured by `BeastModel.coat_colors`. Rendered by
  `dunmarch/render_dust_devils.gd`.
