# Weather

**Status: approved and built** (`scenes/levels/weather.gd`). The pictures are the concept's mock-ups in the real zones.

Each land has its own weather, which comes and goes by itself. Most of the time it's fair, so weather stays an event.

## Kinds

| Kind | What you see | Fog |
|---|---|---|
| Rain | streaks, little splashes where they land, grey sky | hills fade, sky hazes (`weather_rain.png`) |
| Thunderstorm | heavy slanting rain, dark, lightning and thunder | hills and sky gone, about 60-80 yards of sight (`weather_storm.png`) |
| Snow | slow drifting flakes | light (`weather_snow.png`) |
| Blizzard | thick driven snow | the thickest, about 30-40 yards of sight (`weather_blizzard.png`) |
| Sandstorm | blown grit and sand, orange light | hills and sky gone (`weather_sandstorm.png`) |
| Mist | no fall, low banks rolling by | thick along the ground, thin above (`weather_mist.png`) |

## Where, as a share of the time

| Land (zones) | Fair | Weather |
|---|---|---|
| Farmland (Ashford Vale, Harrowfield, Aldgate) | 70% | rain 20, thunderstorm 5, mist 5 |
| Snow (Frosthollow, Highpeak) | 55% | snow 35, blizzard 10 |
| Red desert (Emberhollow, Redsand Coast) | 92% | sandstorm 6, a rare thunderstorm 2 |
| Dead lands (Gravesend, Duskmoor Glades) | 45% | mist 30, rain 20, thunderstorm 5 |
| Elven woods (Mossglen, Eldergrove Isle) | 60% | rain 25 (soft), mist 15 |
| Plains (Sunfold Camp, the Tallgrass) | 80% | rain 10, thunderstorm 10 |

It never snows off the snowy lands, and no land has weather it doesn't list: the dev command won't bring it either.

A spell lasts 4 to 10 minutes and builds and clears over about a minute: the clouds gather first, then the fog and the fall. A starting area shares its 6-12 zone's weather. Walking over a pass blends one land's weather into the next.

## Fog

A pass of our own (one full-screen march, 14 steps, at the game view's pixels), drawn after the outlines and clouds and before effects. So it hides far hills, the sky, the clouds and the outlines drawn on them, and rolls by in banks close up. Godot's volumetric fog was tried first: it reaches only a short way, the outlines stayed on top of it, and the rooms' light shafts need it set another way.

## Rules

- **For looks only.** Creatures, aggro, spells and bots are the same in any weather. You can always see past the furthest spell (35-40 yards), and nameplates and the target ring stay clear.
- **Never indoors.** No rain, snow or sand in buildings and caves; through a door or window you see it outside. Roofs, trees and awnings stop it too.
- **Sound.** Rain, wind and thunder, quieter indoors. Made by a script of our own (`tools/audio/make_weather_sounds.py`).
- **Saved** with the character, so logging in doesn't reset it.

## Building it

- `scenes/levels/weather.gd` (`Weather`, beside `Clouds`, setting its `hold`), `shaders/weather_fog.gdshader`, each zone's `climate` in its layout file, and the shares in `data/weather.json`.
- Options, Performance: Weather Off / Low / High. Every number on the Tuning tab.
- Dev: `weather [kind | auto | off]` and a Developer tab row.

## Checks (done)

About 0.25 ms of GPU time in a storm, and no more slow frames than in fair weather. Pictures of each kind in each land; indoors, caves and doorways dry; crossing a pass; a long run counting each land's shares; GPU time against fair weather; Off shows and plays nothing.

## Later, if wanted

Wet ground and puddles, snow settling on the ground in a blizzard, bots remarking on the weather.
