shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled, depth_draw_never, skip_vertex_transform;
// The stars (NightSky), drawn at the window's own resolution over the game view
// where nothing of the world is in front of them: each a small square with a
// bright point, a soft glow, and for the brightest a cross of light.
#include "res://shaders/night_sky.gdshaderinc"

// How much they show.
uniform float shine = 0.0;
uniform float glow = 1.0;
// The clouds' picture, which hides them.
uniform sampler2D clouds : filter_linear;
uniform bool clouded = false;
uniform vec3 moon_at = vec3(0.0, -1.0, 0.0);
uniform float moon_size = 0.058;

varying float reach;
varying float kind;
varying float seen;

void vertex() {
	// A star's way in the sky, its corner of the square in UV, and in UV2 how
	// far it reaches (pixels of a 1080 high window) and its own number.
	vec3 d = turned(VERTEX, -turn);
	vec3 v = mat3(VIEW_MATRIX) * d;
	reach = UV2.x;
	kind = UV2.y;
	float up = smoothstep(0.0, 0.22, d.y);
	float twinkle = 0.78 + 0.22 * sin(TIME * (1.2 + fract(kind * 7.13) * 2.6) + kind * 60.0);
	float near_moon = smoothstep(moon_size * 0.9, moon_size * 1.1, acos(clamp(dot(d, moon_at), -1.0, 1.0)));
	seen = up * twinkle * near_moon * shine * COLOR.a;
	vec4 at = PROJECTION_MATRIX * vec4(v, 1.0);
	if (v.z > -0.05 || seen <= 0.002) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	} else {
		float pixel = VIEWPORT_SIZE.y / 1080.0;
		vec2 corner = UV * reach * max(pixel, 0.6) / VIEWPORT_SIZE * 2.0;
		POSITION = vec4(at.xy / at.w + corner, 0.0000002, 1.0);
	}
}

void fragment() {
	float r = length(UV) * reach;
	// The point itself, and its glow falling off to nothing at the edge.
	float light = exp(-r * r / 0.9) + exp(-r / (reach * 0.2)) * 0.5 * glow * smoothstep(1.0, 0.5, length(UV));
	if (reach > 9.0) {
		vec2 p = abs(UV) * reach;
		float cross_light = exp(-p.x * 1.3) * exp(-p.y / (reach * 0.24)) + exp(-p.y * 1.3) * exp(-p.x / (reach * 0.24));
		light += cross_light * 0.7 * glow * smoothstep(1.0, 0.6, length(UV));
	}
	light = clamp(light, 0.0, 1.6);
	float hidden = clouded ? texture(clouds, SCREEN_UV).a : 0.0;
	ALBEDO = mix(COLOR.rgb, vec3(1.0), clamp(exp(-r * r / 1.2) * 0.75, 0.0, 1.0));
	ALPHA = clamp(light * seen * (1.0 - hidden), 0.0, 1.0);
}
