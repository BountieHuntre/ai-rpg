# Clouds

Stylized volumetric clouds, approved from mock-ups before they were built.

- **Look.** Big rounded clouds in five flat tones with crisp pixel edges, each standing at its own height with a curved underside, fading into the haze far off. Loose little puffs are part of it.
- **One number.** `cloudiness`, 0 clear, 0.35 fair, 0.65 cloudy, 0.85 overcast, 1 a storm. The clouds, the sky, the haze, the sun and the shade all follow it, so weather only has to set it (`Clouds.hold`).
- **Shade.** Patches of shade drift over the land with the clouds. They take away sunlight only, so rooms, caves and shade are left alone.
- **Depth.** The clouds stand at three heights, the higher the slower, and their shade on the ground moves slower still, so they feel far up.
- **On its own** the sky wanders slowly between fair and partly cloudy.

`clouds_levels.png` is the game at 0.2, 0.35, 0.5, 0.66, 0.85 and 1; `clouds_shade.png` a patch of shade crossing Wexford.

Cost on the dev machine (graphics card time a frame): High 0.5-0.7 ms looking ahead and 1.0-1.15 looking up, Low 0.4 and 0.6-0.7.
