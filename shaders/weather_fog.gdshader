shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled, depth_draw_never, depth_test_disabled, skip_vertex_transform;
// The weather's fog (Weather), laid over the finished view: the air between the
// camera and what's there, walked in a few steps through thin fog everywhere
// and rolling banks near the ground. Drawn after the outlines and clouds, so
// it hides far hills, their outlines, the sky and the clouds.

uniform sampler2D depths : hint_depth_texture, filter_nearest;
uniform sampler3D puffs : repeat_enable, filter_linear;
uniform vec3 tint : source_color = vec3(0.6);
// Fog a yard, everywhere and in the thick of a bank.
uniform float thin = 0.0;
uniform float bank = 0.0;
// How much of the sky is hidden, at the horizon and overhead.
uniform float horizon = 0.0;
uniform float top = 0.0;
// How far the wind has carried the banks, and the ground's height here.
uniform vec3 drift = vec3(0.0);
uniform float floor_y = 0.0;
uniform float bank_height = 9.0;
// Lightning's light in the fog.
uniform float flash = 0.0;
uniform int steps = 14;
// Rooms and caves near the camera, where there's no fog: each one's world to
// local transform, and half its size.
uniform int rooms = 0;
uniform mat4 room_places[8];
uniform vec4 room_halves[8];

const float REACH = 160.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

bool in_room(vec3 p) {
	for (int i = 0; i < rooms; i++) {
		vec3 inside = abs((room_places[i] * vec4(p, 1.0)).xyz);
		if (all(lessThan(inside, room_halves[i].xyz))) {
			return true;
		}
	}
	return false;
}

void fragment() {
	float raw = texture(depths, SCREEN_UV).r;
	bool sky = raw <= 0.0;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, max(raw, 0.00001), 1.0);
	vec3 ray = v.xyz / v.w;
	float far = length(ray);
	vec3 dir = (INV_VIEW_MATRIX * vec4(ray / far, 0.0)).xyz;
	float reach = sky ? REACH : min(far, REACH);
	// Each pixel's steps start a little apart, so the steps don't show as bands.
	float apart = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	float thick = 0.0;
	float bright = 0.0;
	float last = 0.0;
	for (int i = 0; i < steps; i++) {
		float share = (float(i) + 1.0) / float(steps);
		float next = reach * share * share;
		float stride = next - last;
		vec3 p = CAMERA_POSITION_WORLD + dir * (last + stride * apart);
		last = next;
		if (rooms > 0 && in_room(p)) {
			continue;
		}
		vec3 q = p - drift;
		float puff = texture(puffs, q.xzy / vec3(64.0, 64.0, 30.0)).r * 0.65 + texture(puffs, q.xzy / 19.0).r * 0.35;
		float low = exp(-max(p.y - floor_y, 0.0) / bank_height);
		float here = (thin + bank * smoothstep(0.35, 0.65, puff) * low) * stride;
		bright += exp(-thick) * here * puff;
		thick += here;
	}
	if (!sky) {
		thick += max(far - REACH, 0.0) * thin;
	}
	float a = 1.0 - exp(-thick);
	if (sky) {
		a = max(a, mix(horizon, top, smoothstep(0.0, 0.6, dir.y)));
	}
	ALBEDO = tint * (mix(0.9, 1.12, clamp(bright * 1.2, 0.0, 1.0)) + flash);
	// A few flat tones, broken up a little where they meet.
	ALPHA = floor(clamp(a, 0.0, 1.0) * 24.0 + apart) / 24.0;
}
