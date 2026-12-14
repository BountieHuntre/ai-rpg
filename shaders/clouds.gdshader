shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled, depth_draw_never, skip_vertex_transform;
// Volumetric clouds in the pixel look: marched through a layer of puff noise,
// lit by the sun in a few flat tones with crisp edges. Drawn on a ball round a
// camera of its own with the game's pixels (Clouds), then laid on the sky
// (cloud_picture.gdshader).
#include "res://shaders/clouds_common.gdshaderinc"
uniform vec3 light_color : source_color = vec3(1.0);
uniform vec3 mid_color : source_color = vec3(0.86, 0.9, 0.95);
uniform vec3 dark_color : source_color = vec3(0.64, 0.72, 0.84);
uniform vec3 horizon_color : source_color = vec3(0.72, 0.78, 0.84);
uniform int steps = 48;
uniform float tones = 5.0;
// How far the sky falls away: smaller brings the clouds down to the horizon sooner.
const float ROUND = 16000.0;
varying vec3 dir;

void vertex() {
	dir = VERTEX;
	VERTEX = mat3(VIEW_MATRIX) * VERTEX;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	// On the far plane.
	POSITION.z = POSITION.w * 0.0000001;
}

// How thick the cloud is at a point, `h` of the way up the layer.
float density(vec3 p, float h, bool fine) {
	if (h <= 0.0 || h >= 1.0) return 0.0;
	float c = cover(p.xz);
	if (c <= 0.0) return 0.0;
	// Each cloud from its own height, its underside curving up to its edges.
	float up = h - lift(p.xz) - (1.0 - c) * (1.0 - c) * 0.2;
	if (up <= 0.0) return 0.0;
	float d = min(c - pow(up, 1.2) * 1.15, up * 5.0);
	if (d <= 0.0) return 0.0;
	vec3 q = p - vec3(drift.x, 0.0, drift.y);
	float b = texture(puffs, q / 480.0).r;
	if (fine) b = b * 0.74 + texture(puffs, q / 150.0).r * 0.26;
	d -= (1.0 - b) * mix(0.46, 0.6, up);
	return clamp(d * 7.0, 0.0, 1.0);
}

// How far a ray goes to a height over ground that falls away.
float reach(float up, float flat_sq, float at) {
	float a = flat_sq / (2.0 * ROUND);
	return (-up + sqrt(up * up + 4.0 * a * at)) / (2.0 * a + 0.000001);
}

vec3 place(vec3 d, float t, vec3 eye) {
	return d * t + vec3(eye.x, 0.0, eye.z);
}

float height(vec3 d, float t, float flat_sq) {
	return (d.y * t + t * t * flat_sq / (2.0 * ROUND) - base) / thick;
}

// The underside's folds, for its tones: 0 hanging low to 1 hollowed up.
float billow(vec2 xz) {
	vec2 p = xz - drift;
	return (1.0 - texture(puffs, vec3(p / 900.0, 0.6)).r) * 0.65 + (1.0 - texture(puffs, vec3(p.yx / 340.0, 0.15)).r) * 0.35;
}

void fragment() {
	vec3 d = normalize(dir);
	if (d.y < -0.01) discard;
	vec3 eye = CAMERA_POSITION_WORLD;
	float flat_sq = dot(d.xz, d.xz);
	float t0 = reach(d.y, flat_sq, base);
	float t1 = min(reach(d.y, flat_sq, base + thick), t0 + 2600.0);
	float s = (t1 - t0) / float(steps);
	float t = t0 + s * 0.5;
	float left = 1.0;
	float light = 0.0;
	float seen = 0.0;
	float under = 0.0;
	bool was_clear = true;
	for (int i = 0; i < steps; i++) {
		vec3 p = place(d, t, eye);
		float h = height(d, t, flat_sq);
		float a = density(p, h, true);
		if (a > 0.0 && was_clear && left > 0.5) {
			// Where the ray really comes into it, so the steps don't show as
			// stripes on its face.
			float near = t - s;
			float deep = t;
			for (int k = 0; k < 4; k++) {
				float mid = (near + deep) * 0.5;
				if (density(place(d, mid, eye), height(d, mid, flat_sq), true) > 0.0) deep = mid; else near = mid;
			}
			t = deep + s * 0.25;
			p = place(d, t, eye);
			h = height(d, t, flat_sq);
			a = max(density(p, h, true), 0.02);
		}
		was_clear = a <= 0.0;
		if (a > 0.0) {
			float shade = density(p + sun * 28.0, h + sun.y * 28.0 / thick, false) * 28.0;
			shade += density(p + sun * 75.0, h + sun.y * 75.0 / thick, false) * 50.0;
			shade += density(p + sun * 160.0, h + sun.y * 160.0 / thick, false) * 85.0;
			float take = 1.0 - exp(-a * s * 0.035);
			float low = lift(p.xz);
			float l = exp(-shade * 0.016) * 0.78 + clamp(h - low * 0.8, 0.0, 1.0) * 0.4;
			if (left > 0.97) {
				// The undersides' relief: folds hanging lower are darker, and
				// thin places let light through.
				under = ((billow(p.xz) - 0.4) * 1.7 + (0.75 - cover(p.xz)) * 0.45) * (1.0 - smoothstep(0.1, 0.45, h - low));
			}
			light += left * take * l;
			seen += left * take * t;
			left *= 1.0 - take;
			if (left < 0.04) break;
		}
		t += s;
	}
	float alpha = 1.0 - left;
	if (alpha < 0.45) discard;
	light = light / alpha + under * mix(0.75, 1.0, smoothstep(0.3, 0.85, cloudiness)) + 0.28 * smoothstep(0.5, 0.9, cloudiness);
	float far = smoothstep(1200.0, 4600.0, seen / alpha);
	float tone = floor(clamp(light, 0.0, 0.999) * tones) / (tones - 1.0);
	vec3 c = tone < 0.5 ? mix(dark_color, mid_color, tone * 2.0) : mix(mid_color, light_color, tone * 2.0 - 1.0);
	ALBEDO = mix(c, horizon_color, far * 0.8);
	ALPHA = 1.0 - smoothstep(0.75, 1.0, far) * 0.7;
}
