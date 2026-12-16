# Lanterns (concept)

The Lanternbearer's off-hand item: a lantern held by its handle, its glass
glowing gold (the prop's `blade` slot lit like the enchant glow), with a small
light while it's drawn. Lanterns are held off-hand items (class 4, subclass 0)
with Intellect, Spirit and spell power; the word "lantern" in an item's name
picks the shape (`HumanoidModel.PROP_SHAPES`, a new `orb_lantern` family member).

Four shapes, built with the game's own prop builder (`build_human.Prop`),
front and turned 40 degrees, beside the game's orb, tome and stein for scale
(`lanterns/lanterns.png`; `lanterns/lanterns_game_size.png` is the same at
about the game view's pixel size; `lanterns/render_lanterns.py` renders them):

| | Shape | Looks |
|---|---|---|
| 1 | Tin lantern | a ring and two chain links, a cone cap, a glass drum with four tin ribs |
| 2 | Shrine lamp | a gilt cage round a square glass box, a peaked roof, a bail handle |
| 3 | Horn lantern | six horn panes between iron frames, a band at the middle, a dome and ring |
| 4 | Storm lantern | a glass globe in a wire guard, a hood and a fuel tank, a wire bail |

Proposed by quality: common the tin lantern (the Tin Lantern in the kit),
uncommon the horn lantern, rare the storm lantern, epic the shrine lamp; or a
word in the name picks one ("Shrine", "Storm", "Horn"), as other props do.
