# Day and night

**Status: built** (`scenes/levels/day_cycle.gd`). The pictures here are the concept's mock-ups.

**Why.** The sky has clouds and weather now, but it's always noon. Dawns, dusks and nights make the same places look different, and give the torches, lamps and windows something to do.

## The day

A whole day takes an hour of play, so one evening's play sees several. The sky and the light change smoothly all the time, never in steps.

| Time | Hours in the game | Minutes of play | Look |
|---|---|---|---|
| Dawn | 5 to 7 | 4 | Peach and lilac sky, low sun in the east, long soft shadows |
| Day | 7 to 18 | 34 | As now, the sun crossing the sky |
| Dusk | 18 to 20 | 4 | Orange and violet sky, clouds lit from below, long shadows |
| Night | 20 to 5 | 18 | Deep blue, moon and stars |

- It's the same time everywhere. It's saved with the character, stands still while you're logged out, and a new character starts in the morning.
- A small clock by the minimap shows a sun or a moon; hover for the time.

## The look

- **Sun and moon.** Both drawn in the game's pixels, rising in the east and setting in the west. Clouds pass in front of them. The moon goes through its phases over eight nights.
- **Stars.** They come out as it gets dark: small glowing points, much finer than the game's pixels, the brightest shining with a little cross of light. Clouds and weather cover them.
- **The galaxy.** The world is inside it, so it fills a good part of the night sky: a broad slanted band of stars and faintly coloured dust right round the sky, with dark lanes through it, brightest toward its heart.
- **Street lamps.** Every town, camp and city has its own land's: iron lanterns, dwarven stone ones, braziers on logs, crooked posts burning pale green, silver stems with a violet light, and totems with fire bowls. They light at dusk and go out at dawn (the fires burn all day).
- **Night stays playable.** Moonlight is blue and casts shadows. You can always see the ground, enemies and where you're going; a brightness floor makes sure, and a Night Brightness option raises it.
- **Lights.** Windows glow warm from dusk to dawn, and torches and fires look brighter against the dark. Rooms lose their daylight at night and are lit by their fires. Caves stay as they are.
- **Weather** darkens with the hour: night rain is dark blue-grey, not daytime grey, and lightning lights up the night.

## What doesn't change

Looks only: creatures, shops, quests and bots behave the same at any hour. Later, if wanted: night sounds (crickets, owls), creatures that only come out at night, townspeople going indoors.

## How it's built

- **New:** `scenes/levels/day_cycle.gd` (`DayCycle`): the hour, and the colours of the sky, haze, clouds, sun or moon and shade light at set hours, blended between. A shader draws the sun, moon and stars.
- **Changed:**
  - the clouds and the weather's fog take their colours from the hour as well as from the cloudiness;
  - the windows' glow, which was made to be changed this way;
  - the room light in `main.gd`.
- **Shadows** move in small steps a few times a second rather than every frame, so their edges don't shimmer.
- **Options:** Day and Night (On, or Always Day) and Night Brightness, under Video.
- **Tuning tab:** the day's length, the hours, the night's brightness and the rest.
- **Dev:** `time [0-24 | 21:30 | dawn | day | dusk | night | stop | auto]` and a Time row on the Developer tab.
- Zone maps, the minimap and the character preview always show day.

## Checks

Pictures of dawn, day, dusk and night in each land, in fair weather and in storms; rooms and caves at night; a whole day run fast, watched for jumps in light or colour; the time saved and put back; creatures and the target ring readable at midnight; graphics card time against now (expected close to nothing: the same one light, and one cheap sky pass).
