#[vertex]
#version 450

// Each unit's own pixels, put together from the single screen pixels
// shaders/character.gdshader drew of them (five in each of its own pixels): a
// rectangle over each unit, where every screen pixel takes the color its block
// was drawn in. See scripts/effects/unit_pixels.gd.

struct Unit {
	vec4 grid; // x, y where the grid starts; the size of a block; the unit's number
	vec4 box; // the rectangle's corners, in pixels
};
layout(set = 0, binding = 3, std430) readonly buffer Units {
	vec4 grids[128]; // each number's grid, size 0 for none
	Unit units[];
};
layout(push_constant, std430) uniform Params {
	vec2 size;
	float near; // the camera's
	float pad;
} params;
layout(location = 0) flat out vec4 grid;

void main() {
	const vec2 corners[6] = vec2[](vec2(0, 0), vec2(1, 0), vec2(0, 1), vec2(1, 0), vec2(1, 1), vec2(0, 1));
	Unit unit = units[gl_InstanceIndex];
	grid = unit.grid;
	vec2 at = mix(unit.box.xy, unit.box.zw, corners[gl_VertexIndex]) / params.size;
	gl_Position = vec4(at * 2.0 - 1.0, 0.5, 1.0);
}

#[fragment]
#version 450

layout(set = 0, binding = 0) uniform sampler2D color_tex;
layout(set = 0, binding = 1) uniform sampler2D depth_tex;
layout(set = 0, binding = 2) uniform sampler2D normal_tex;
layout(push_constant, std430) uniform Params {
	vec2 size;
	float near; // the camera's
	float pad;
} params;
layout(set = 0, binding = 3, std430) readonly buffer Units { vec4 grids[128]; };
layout(location = 0) flat in vec4 grid;
layout(location = 0) out vec4 color;
// How near the unit's screen pixel drawn here is (any unit's), else 0: what's
// laid there has to cover it; and the number of the unit whose block this is.
layout(location = 1) out vec2 cover;

// A unit is drawn from a whole screen pixel with its blocks whole screen pixels
// big (the character shader's drawn_from, drawn_size), so each keeps to one spot
// on the model; they're laid out here at their true size.
vec2 drawn_from(vec4 its) {
	return floor(its.xy + 0.5);
}

float drawn_size(vec4 its) {
	return max(round(its.z), 1.0);
}

// The screen pixel part of the way over a block, as it was drawn.
ivec2 within(vec2 block, vec2 part) {
	float size = drawn_size(grid);
	return ivec2(drawn_from(grid) + block * size + floor(part * size));
}

// Eyes' screen pixels carry their unit's number and EYES_NUMBER more, from
// EYES_FROM up (character.gdshader, UnitPixels).
const int EYES_NUMBER = 52;
const int EYES_FROM = 60;

// The number of the unit drawn there, 0 for none: it's in the roughness (counted
// down from the top for things that move, as Godot packs it), on one of the five
// screen pixels its grid draws of a block.
int unit_at(ivec2 at) {
	if (any(lessThan(at, ivec2(0))) || any(greaterThanEqual(at, ivec2(params.size)))) {
		return 0;
	}
	int rough = int(round(texelFetch(normal_tex, at, 0).a * 255.0));
	int number = rough > 127 ? 255 - rough : rough;
	vec4 its = grids[number];
	if (its.z <= 0.0) {
		return 0;
	}
	int size = int(drawn_size(its));
	ivec2 from = at - ivec2(drawn_from(its));
	ivec2 in_block = from - ivec2(floor(vec2(from) / float(size) + 0.0001)) * size;
	if (in_block == ivec2(size / 2)) {
		return number;
	}
	// All of an eye's are drawn of blocks this small.
	if (size < 3) {
		return number >= EYES_FROM ? number : 0;
	}
	int low = size / 4;
	int high = size * 3 / 4;
	return (in_block.x == low || in_block.x == high) && (in_block.y == low || in_block.y == high) ? number : 0;
}

// How much nearer (as a share of the way) something must be to hide a unit
// rather than be what it stands on.
const float NEARER = 1.01;

int unit_of(int number) {
	return number >= EYES_FROM ? number - EYES_NUMBER : number;
}

// The screen pixel to draw a block by, or (-1, -1) where the unit isn't: its
// middle, else one of the four round it when at least two of them are on it (or
// one, when another unit or something nearer, such as grass, hides some).
ivec2 drawn_by(vec2 block) {
	int mine = int(grid.w);
	ivec2 at = within(block, vec2(0.5));
	int number = unit_of(unit_at(at));
	if (number == mine) {
		return at;
	}
	bool hidden = number > 0;
	// Another unit's screen pixel lies just on it: as the blocks beside it.
	if (hidden) {
		const vec2 beside[4] = vec2[](vec2(-1, 0), vec2(1, 0), vec2(0, -1), vec2(0, 1));
		int round_it = 0;
		ivec2 one = ivec2(-1);
		for (int i = 0; i < 4; i++) {
			at = within(block + beside[i], vec2(0.5));
			if (unit_of(unit_at(at)) == mine) {
				one = at;
				round_it++;
			}
		}
		if (round_it >= 2) {
			return one;
		}
	}
	// Only their middle is drawn of blocks this small.
	if (drawn_size(grid) < 2.5) {
		return ivec2(-1);
	}
	const vec2 parts[4] = vec2[](vec2(0.25, 0.25), vec2(0.75, 0.25), vec2(0.25, 0.75), vec2(0.75, 0.75));
	int found = 0;
	ivec2 first = ivec2(-1);
	for (int i = 0; i < 4; i++) {
		at = within(block, parts[i]);
		number = unit_of(unit_at(at));
		if (number == mine) {
			if (found == 0) {
				first = at;
			}
			found++;
		} else if (number > 0) {
			hidden = true;
		}
	}
	if (found == 1 && !hidden) {
		float near = texelFetch(depth_tex, first, 0).r * NEARER;
		hidden = texelFetch(depth_tex, clamp(within(block, vec2(0.5)), ivec2(0), ivec2(params.size) - 1), 0).r > near;
		for (int i = 0; i < 4 && !hidden; i++) {
			hidden = texelFetch(depth_tex, clamp(within(block, parts[i]), ivec2(0), ivec2(params.size) - 1), 0).r > near;
		}
	}
	return found >= (hidden ? 1 : 2) ? first : ivec2(-1);
}

// How far behind the block's own surface, in yards, an eye still shows: what
// hides it may not be drawn just there, and eyes showed through the back of heads.
const float EYE_BEHIND = 0.06;

// The color of the unit's eyes in a block (all it shows of them, mixed), alpha
// 0 for none. here is the screen pixel the block is drawn by.
vec4 eyes_in(vec2 block, ivec2 here) {
	float surface = texelFetch(depth_tex, here, 0).r;
	float hidden = surface * (1.0 - EYE_BEHIND * surface / params.near);
	const vec2 parts[5] = vec2[](vec2(0.25, 0.25), vec2(0.75, 0.25), vec2(0.25, 0.75), vec2(0.75, 0.75), vec2(0.5, 0.5));
	const vec2 pixels[4] = vec2[](vec2(0.1, 0.1), vec2(0.6, 0.1), vec2(0.1, 0.6), vec2(0.6, 0.6));
	bool small = drawn_size(grid) < 2.5;
	vec4 sum = vec4(0.0);
	for (int i = 0; i < (small ? 4 : 5); i++) {
		ivec2 at = within(block, small ? pixels[i] : parts[i]);
		if (unit_at(at) == int(grid.w) + EYES_NUMBER && texelFetch(depth_tex, at, 0).r >= hidden) {
			sum += vec4(texelFetch(color_tex, at, 0).rgb, 1.0);
		}
	}
	return sum.a > 0.0 ? sum / sum.a : sum;
}

void main() {
	vec2 at = gl_FragCoord.xy;
	vec2 block = floor((at - grid.xy) / grid.z);
	ivec2 pixel = ivec2(at);
	ivec2 here = drawn_by(block);
	int dot_of = unit_at(pixel);
	cover = vec2(dot_of > 0 ? texelFetch(depth_tex, pixel, 0).r : 0.0, 0.0);
	if (here.x >= 0) {
		vec4 eyes = eyes_in(block, here);
		color = eyes.a > 0.0 ? eyes : vec4(texelFetch(color_tex, here, 0).rgb, 1.0);
		cover.y = grid.w;
		gl_FragDepth = texelFetch(depth_tex, here, 0).r;
		return;
	}
	// Too little of the unit to draw the block: what's beside it on screen,
	// behind every unit's blocks.
	if (unit_of(dot_of) == int(grid.w)) {
		// Mixed from its sides, as copying one showed as dots in the grass.
		const ivec2 near[8] = ivec2[](ivec2(-1, 0), ivec2(1, 0), ivec2(0, -1), ivec2(0, 1), ivec2(-1, -1), ivec2(1, -1), ivec2(-1, 1), ivec2(1, 1));
		vec4 sum = vec4(0.0);
		for (int i = 0; i < 8 && (i != 4 || sum.a == 0.0); i++) {
			ivec2 beside = clamp(pixel + near[i], ivec2(0), ivec2(params.size) - 1);
			if (unit_at(beside) == 0) {
				sum += vec4(texelFetch(color_tex, beside, 0).rgb, 1.0);
			}
		}
		if (sum.a > 0.0) {
			color = sum / sum.a;
			gl_FragDepth = 0.0;
			return;
		}
	}
	discard;
}
