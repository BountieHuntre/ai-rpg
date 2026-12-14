shader_type particles;
render_mode disable_velocity, keep_data;
// Rain, snow or sand (Weather): a box of it that stays round the camera, what
// leaves one side coming back in at the other, so running never leaves it
// behind. What's under a roof, a tree or the ground (Weather's height field)
// isn't drawn.

uniform vec3 center;
uniform vec3 box = vec3(46.0, 30.0, 46.0);
// Yards a second, the fall included, and how much each piece's own varies.
uniform vec3 wind = vec3(0.0, -20.0, 0.0);
uniform float vary = 0.12;
// Yards a second a flake wanders to the sides.
uniform float wander = 0.0;
// The share of the pieces shown.
uniform float amount = 1.0;
// Whether a piece is drawn along its fall, and whether it splashes.
uniform bool along = false;
uniform bool splashes = false;

float hash(uint n) {
	n = (n << 13U) ^ n;
	n = n * (n * n * 15731U + 789221U) + 1376312589U;
	return float(n & 0x7fffffffU) / float(0x7fffffff);
}

void start() {
	uint n = NUMBER * 4U + RANDOM_SEED;
	vec3 at = vec3(hash(n), hash(n + 1U), hash(n + 2U));
	TRANSFORM = mat4(vec4(0.0), vec4(0.0), vec4(0.0), vec4(center + (at - 0.5) * box, 1.0));
	COLOR = vec4(1.0);
	CUSTOM = vec4(0.0);
	// x: it was under something last time; y: it was just brought round.
	USERDATA1 = vec4(1.0, 1.0, 0.0, 0.0);
}

void process() {
	float own = hash(NUMBER * 7U + 11U);
	vec3 speed = wind * (1.0 + vary * (own * 2.0 - 1.0));
	if (wander > 0.0) {
		float turn = own * 40.0;
		speed += vec3(sin(TIME * 0.9 + turn), 0.25 * sin(TIME * 1.7 + turn * 3.0), cos(TIME * 0.7 + turn * 2.0)) * wander;
	}
	bool shown = hash(NUMBER * 5U + 3U) < amount;
	bool under = COLLIDED;
	vec3 at = TRANSFORM[3].xyz;
	if (splashes && shown && under && USERDATA1.x < 0.5 && USERDATA1.y < 0.5) {
		mat4 here = mat4(1.0);
		here[3].xyz = at + COLLISION_NORMAL * (COLLISION_DEPTH + 0.04);
		float way = hash(NUMBER + uint(TIME * 60.0)) * TAU;
		emit_subparticle(here, vec3(cos(way) * 0.5, 1.1, sin(way) * 0.5), vec4(1.0), vec4(0.0), FLAG_EMIT_POSITION | FLAG_EMIT_VELOCITY);
	}
	vec3 moved = at + speed * DELTA;
	vec3 kept = center + mod(moved - center + box * 0.5, box) - box * 0.5;
	bool brought_round = distance(moved, kept) > 0.5;
	USERDATA1.x = under ? 1.0 : 0.0;
	USERDATA1.y = brought_round ? 1.0 : 0.0;
	float size = shown && !under && !brought_round ? 1.0 : 0.0;
	vec3 up = along ? normalize(speed) : vec3(0.0, 1.0, 0.0);
	vec3 side = normalize(cross(up, vec3(0.13, 0.0, 0.99)));
	TRANSFORM = mat4(vec4(side * size, 0.0), vec4(up * size, 0.0), vec4(cross(side, up) * size, 0.0), vec4(kept, 1.0));
}
