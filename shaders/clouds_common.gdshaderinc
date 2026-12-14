// Where the clouds stand, shared by the sky (clouds.gdshader) and the shadows
// they throw (cloud_caster.gdshader, cloud_shade.gdshader). Clouds sets the
// uniforms (scenes/levels/clouds.gd).
uniform sampler3D puffs : repeat_enable, filter_linear;
uniform sampler2D map : repeat_enable, filter_linear;
// 0 a clear sky, 1 a storm.
uniform float cloudiness = 0.35;
// How far the wind has carried the clouds, in yards.
uniform vec2 drift = vec2(0.0);
uniform vec3 sun = vec3(0.0, 1.0, 0.0);
// The layer the clouds stand in: its floor over the ground, and its depth.
uniform float base = 330.0;
uniform float thick = 560.0;

// How much cloud stands over a place (0 none, 1 the middle of a big one).
float cover(vec2 xz) {
	vec2 p = xz - drift;
	float m = texture(map, p / 6500.0).r * 0.45 + texture(puffs, vec3(p / 2500.0, 0.37)).r * 0.55;
	float edge = 0.74 - 0.5 * min(cloudiness, 0.65) - 0.9 * max(cloudiness - 0.65, 0.0);
	return clamp((m - edge) / 0.26, 0.0, 1.0);
}

// How far up the layer the clouds over a place begin: some low, some high.
float lift(vec2 xz) {
	float n = texture(puffs, vec3((xz - drift).yx / 4300.0, 0.81)).r;
	return smoothstep(0.22, 0.72, n) * mix(0.5, 0.16, smoothstep(0.55, 0.95, cloudiness));
}

// Whether the sun is behind cloud, seen from a place: the clouds' own cover
// along the way to the sun, broken up so sun and shade come in patches. Under
// an overcast the patches go, as the sun itself is dimmed then.
uniform float patch_size = 620.0;
uniform float patch_break = 0.75;
float shade_under(vec2 over) {
	float c = cover(over);
	vec2 p = over - drift;
	float b = texture(puffs, vec3(p / patch_size, 0.5)).r * 0.75 + texture(puffs, vec3(p.yx / (patch_size * 0.3), 0.2)).r * 0.25;
	return c - (1.0 - b) * patch_break - smoothstep(0.6, 0.85, cloudiness);
}

// The place in the clouds that the sun shines through to reach a place.
vec2 toward_sun(vec3 from) {
	return from.xz + sun.xz / max(sun.y, 0.1) * (base + thick * 0.3 - from.y);
}

float shaded(vec3 from) {
	return shade_under(toward_sun(from));
}
