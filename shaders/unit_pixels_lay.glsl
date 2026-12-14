#[vertex]
#version 450

// Lays the units' pixels (unit_pixels_gather.glsl) over the game view, with
// their depth and the lines every unit has: darker where the pixel beside one
// lies well behind it, round its edge and where one part is in front of
// another, as pixelart_stylizer.gdshader draws the world's. Grass, walls
// and effects in front still cover them.

void main() {
	vec2 at = vec2((gl_VertexIndex << 1) & 2, gl_VertexIndex & 2);
	gl_Position = vec4(at * 2.0 - 1.0, 0.5, 1.0);
}

#[fragment]
#version 450

layout(set = 0, binding = 0) uniform sampler2D color_tex;
layout(set = 0, binding = 1) uniform sampler2D depth_tex;
layout(set = 0, binding = 2) uniform sampler2D cover_tex;
layout(set = 0, binding = 3, std430) readonly buffer Units { vec4 grids[128]; };
layout(push_constant, std430) uniform Params {
	vec2 size;
	float near;
	float far;
	float line_strength;
	float line_step; // how far behind, in yards
	vec2 pad;
} params;
layout(location = 0) out vec4 color;
layout(location = 1) out vec4 normal;

// Yards off, from Godot's depth (1 near, 0 far).
float yards(float depth) {
	return params.near * params.far / (params.near + depth * (params.far - params.near));
}

// How far off the unit pixel over a screen pixel is; with none, well behind.
float beside(vec4 grid, vec2 block, float here) {
	ivec2 at = ivec2(floor(grid.xy + (block + 0.5) * grid.z));
	if (any(lessThan(at, ivec2(0))) || any(greaterThanEqual(at, ivec2(params.size)))) {
		return here;
	}
	return texelFetch(cover_tex, at, 0).g > 0.5 ? yards(texelFetch(depth_tex, at, 0).r) : here + 10.0;
}

void main() {
	ivec2 at = ivec2(gl_FragCoord.xy);
	color = texelFetch(color_tex, at, 0);
	if (color.a <= 0.0) {
		discard;
	}
	float depth = texelFetch(depth_tex, at, 0).r;
	vec2 cover = texelFetch(cover_tex, at, 0).rg;
	if (cover.g > 0.5 && params.line_strength > 0.0) {
		vec4 grid = grids[int(cover.g + 0.5)];
		vec2 block = floor((gl_FragCoord.xy - grid.xy) / grid.z);
		float here = yards(depth);
		float up = beside(grid, block + vec2(0, -1), here) - here;
		float down = beside(grid, block + vec2(0, 1), here) - here;
		float left = beside(grid, block + vec2(-1, 0), here) - here;
		float right = beside(grid, block + vec2(1, 0), here) - here;
		// Each side's step against the other's, so a slope isn't a line.
		float behind = max(up - max(-down, 0.0), 0.0) + max(down - max(-up, 0.0), 0.0)
				+ max(left - max(-right, 0.0), 0.0) + max(right - max(-left, 0.0), 0.0);
		color.rgb *= 1.0 - params.line_strength * smoothstep(params.line_step, params.line_step * 2.0, behind);
	}
	// Marked, so the world's outlines (pixelart_stylizer.gdshader) leave them be.
	normal = vec4(0.5, 0.5, 1.0, 3.0 / 255.0);
	// Over any unit's screen pixel there, however near that is.
	gl_FragDepth = max(depth, cover.r);
}
