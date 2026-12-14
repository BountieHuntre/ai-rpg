shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled, depth_draw_never, skip_vertex_transform;
// The sun, the moon and the galaxy's dust (DayCycle), drawn on the sky behind
// the clouds. The stars are drawn apart (NightSky).
#include "res://shaders/night_sky.gdshaderinc"

uniform vec3 sun_at = vec3(0.0, 1.0, 0.0);
uniform vec3 moon_at = vec3(0.0, -1.0, 0.0);
uniform float sun_size = 0.045;
uniform float moon_size = 0.058;
uniform vec3 sun_color : source_color = vec3(1.0);
uniform float sun_glow = 0.4;
// How much the galaxy shows.
uniform float stars = 0.0;
uniform sampler3D puffs : repeat_enable, filter_linear;
uniform float galaxy_light = 0.2;
// How thick its band is from its middle, in radians, and how much more at its heart.
uniform float galaxy_width = 0.26;
uniform float galaxy_heart_width = 0.26;
// The moon's phase: 0 and 1 full, 0.5 its thinnest.
uniform float phase = 0.0;
// An overcast sky hides them all.
uniform float veil = 0.0;

void vertex() {
	// Farthest of all, but in front of the sky itself.
	POSITION = vec4(VERTEX.xy, 0.0000002, 1.0);
}

// Lays a colour over what's there.
void lay(inout vec3 color, inout float alpha, vec3 over, float a) {
	float all = a + alpha * (1.0 - a);
	color = all > 0.0 ? (over * a + color * alpha * (1.0 - a)) / all : over;
	alpha = all;
}

// A soft glow round something, falling away smoothly to nothing.
float glow(float off, float tight) {
	return exp(-off * tight) * smoothstep(1.5, 0.3, off);
}

// The galaxy we're in, edge on and all round us: a band of glowing dust,
// thickest at its heart, split by dark lanes, in faint colours.
void galaxy(inout vec3 color, inout float alpha, vec3 t) {
	float l = atan(dot(t, galaxy_along), dot(t, galaxy_heart));
	float b = asin(clamp(dot(t, galaxy_up), -1.0, 1.0));
	float heart = exp(-pow(l / 0.85, 2.0));
	float wide = texture(puffs, t * 0.55).r;
	float fine = texture(puffs, t * 1.7 + 0.3).r * 0.6 + texture(puffs, t * 4.1 + 0.7).r * 0.4;
	b += (wide - 0.5) * 0.22;
	float width = galaxy_width + galaxy_heart_width * heart;
	float dust = exp(-pow(b / width, 2.0)) * (0.5 + 0.5 * exp(-abs(l) / 1.0));
	dust *= mix(0.1, 1.5, smoothstep(0.25, 0.72, fine));
	// Dark lanes along its middle.
	float lane = smoothstep(0.42, 0.62, texture(puffs, t * 0.8 + 0.15).r * 0.5 + fine * 0.5) * exp(-pow((b + 0.03) / (width * 0.4), 2.0));
	dust *= 1.0 - 0.85 * lane;
	vec3 tint = mix(vec3(0.1, 0.2, 0.85), vec3(0.4, 0.14, 0.8), smoothstep(0.35, 0.65, wide));
	tint = mix(tint, vec3(0.04, 0.45, 0.62), smoothstep(0.5, 0.7, texture(puffs, t * 0.8 + 0.5).r) * 0.6 * (1.0 - heart * 0.8));
	tint = mix(tint, vec3(0.95, 0.2, 0.48), smoothstep(0.52, 0.72, texture(puffs, t * 0.95 + 0.9).r) * 0.55);
	tint = mix(tint, vec3(1.0, 0.5, 0.24), heart * exp(-pow(b / (width * 0.6), 2.0)) * 0.8);
	// A still glow behind the dust, so the heart shines rather than clouds over.
	dust += heart * exp(-pow(b / (width * 0.5), 2.0)) * 0.35 * (1.0 - lane * 0.8);
	// Its thickest clouds shine brighter and paler.
	float thick = smoothstep(0.55, 1.3, dust);
	tint = mix(tint, vec3(1.0, 0.82, 0.75), thick * 0.15) * (1.0 + thick * 0.5);
	lay(color, alpha, tint, clamp(dust * galaxy_light * stars, 0.0, 0.8));
}

void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 0.5, 1.0);
	vec3 d = (INV_VIEW_MATRIX * vec4(normalize(v.xyz / v.w), 0.0)).xyz;
	// Nothing below the skyline.
	float above = smoothstep(-0.04, 0.02, d.y);
	vec3 color = vec3(0.0);
	float alpha = 0.0;
	if (stars > 0.0 && d.y > 0.0) {
		float a = 0.0;
		galaxy(color, a, turned(d, turn));
		alpha = a * smoothstep(0.0, 0.3, d.y);
	}
	float off = acos(clamp(dot(d, moon_at), -1.0, 1.0));
	if (moon_at.y > -0.1) {
		float up = smoothstep(-0.1, 0.1, moon_at.y);
		lay(color, alpha, vec3(0.26, 0.45, 1.0), glow(off, 9.0) * 0.4 * up * above);
		if (off < moon_size) {
			vec3 x = normalize(cross(moon_at, vec3(0.0, 1.0, 0.0)));
			vec2 p = vec2(dot(d, x), dot(d, cross(x, moon_at))) / moon_size;
			vec3 face = vec3(0.66, 0.72, 0.86);
			if (length(p - vec2(0.3, 0.25)) < 0.26 || length(p - vec2(-0.35, -0.1)) < 0.2 || length(p - vec2(0.1, -0.5)) < 0.17) {
				face *= 0.66;
			}
			// The edge of its lit side swings across as the nights go by.
			float edge = cos(phase * TAU) * sqrt(max(1.0 - p.y * p.y, 0.0));
			bool lit = phase < 0.5 ? p.x > -edge - 0.12 : p.x < edge + 0.12;
			lay(color, alpha, lit ? face : vec3(0.02, 0.03, 0.075), above);
		}
	}
	off = acos(clamp(dot(d, sun_at), -1.0, 1.0));
	if (sun_at.y > -0.15) {
		float up = smoothstep(-0.15, 0.05, sun_at.y);
		lay(color, alpha, sun_color, glow(off, 4.0) * sun_glow * up * above);
		if (off < sun_size) {
			lay(color, alpha, mix(sun_color, vec3(1.0, 0.95, 0.8), 0.6), above);
		}
	}
	ALBEDO = color;
	ALPHA = alpha * (1.0 - veil);
}
