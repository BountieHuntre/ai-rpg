#[vertex]
#version 450

// Puts the game view's depth into the names' view before they're drawn
// (scripts/effects/name_depth_effect.gd), so walls cover them where they're in
// front.

layout(location = 0) out vec2 uv;

void main() {
	uv = vec2((gl_VertexIndex << 1) & 2, gl_VertexIndex & 2);
	gl_Position = vec4(uv * 2.0 - 1.0, 0.5, 1.0);
}

#[fragment]
#version 450

layout(set = 0, binding = 0) uniform sampler2D game_depth;
layout(push_constant, std430) uniform Params {
	float near;
	float far;
	float behind; // yards further off everything is put
	float pad;
} params;
layout(location = 0) in vec2 uv;

void main() {
	float depth = textureLod(game_depth, uv, 0.0).r;
	// Yards off, from Godot's depth (1 near, 0 far), and back.
	float span = params.far - params.near;
	float off = params.near * params.far / (params.near + depth * span) + params.behind;
	gl_FragDepth = clamp((params.near * params.far / off - params.near) / span, 0.0, 1.0);
}
