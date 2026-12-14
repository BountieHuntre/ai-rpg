#[vertex]
#version 450

// The thin outlines round the units' pixels, laid over the game view after them
// (so over whoever is behind): a rectangle over each unit, darkening the screen
// pixels within the outline's width of its blocks, corners too. Reads the blocks
// unit_pixels_gather.glsl drew. See scripts/effects/unit_pixels.gd.

struct Unit {
	vec4 grid; // x, y where the grid starts; the size of a block; the unit's number
	vec4 box; // the rectangle's corners, in pixels
};
layout(set = 0, binding = 3, std430) readonly buffer Units {
	vec4 grids[128];
	Unit units[];
};
layout(push_constant, std430) uniform Params {
	vec2 size;
	float outline_width;
	float outline_strength;
	float outline_softness;
	float outline_shade;
	vec2 pad;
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

layout(set = 0, binding = 1) uniform sampler2D depth_tex;
layout(set = 0, binding = 2) uniform sampler2D cover_tex;
layout(push_constant, std430) uniform Params {
	vec2 size;
	float outline_width;
	float outline_strength;
	float outline_softness;
	float outline_shade;
	vec2 pad;
} params;
layout(location = 0) flat in vec4 grid;
layout(location = 0) out vec4 color;
layout(location = 1) out vec4 normal;

bool is_unit(ivec2 at) {
	at = clamp(at, ivec2(0), ivec2(params.size) - 1);
	return int(texelFetch(cover_tex, at, 0).g + 0.5) == int(grid.w);
}

void main() {
	ivec2 at = ivec2(gl_FragCoord.xy);
	if (is_unit(at)) {
		discard;
	}
	const ivec2 sides[8] = ivec2[](ivec2(-1, 0), ivec2(1, 0), ivec2(0, -1), ivec2(0, 1), ivec2(-1, -1), ivec2(1, -1), ivec2(-1, 1), ivec2(1, 1));
	// Whole screen pixels, and no wider than a block, so a look that far each
	// way finds every block near enough.
	int width = int(clamp(round(params.outline_width * grid.z), 1.0, max(floor(grid.z), 1.0)));
	int nearest = width + 1;
	ivec2 beside = at;
	for (int i = 0; i < 8; i++) {
		if (is_unit(at + sides[i] * width)) {
			for (int far = 1; far < nearest; far++) {
				if (is_unit(at + sides[i] * far)) {
					nearest = far;
					beside = at + sides[i] * far;
				}
			}
		}
	}
	if (nearest > width) {
		discard;
	}
	beside = clamp(beside, ivec2(0), ivec2(params.size) - 1);
	color = vec4(vec3(params.outline_shade), params.outline_strength * (1.0 - params.outline_softness * float(nearest - 1) / float(width)));
	normal = vec4(0.5, 0.5, 1.0, 3.0 / 255.0);
	gl_FragDepth = max(texelFetch(depth_tex, beside, 0).r, texelFetch(cover_tex, at, 0).r);
}
