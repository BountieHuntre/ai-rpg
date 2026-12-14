shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, blend_mul, cull_disabled, depth_test_disabled, depth_draw_never, skip_vertex_transform;
// The clouds' shadows past the reach of the sun's shadow map, where they can
// only be laid over the picture: the ground in them darkened as it would be.
#include "res://shaders/clouds_common.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 shade_color : source_color = vec3(0.6, 0.66, 0.78);
// Where the shadow map's shadows start to fade out, and where they're gone.
uniform float fade_from = 72.0;
uniform float fade_to = 90.0;
uniform float fog_density = 0.0025;

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.5, 1.0);
}

void fragment() {
	float z = texture(depth_tex, SCREEN_UV).r;
	if (z < 0.000002) discard;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	v.xyz /= v.w;
	float s = smoothstep(fade_from, fade_to, -v.z);
	if (s <= 0.0) discard;
	if (shaded((INV_VIEW_MATRIX * vec4(v.xyz, 1.0)).xyz) <= 0.0) discard;
	// The fog in front of it isn't shaded.
	ALBEDO = mix(vec3(1.0), shade_color, s * exp(-length(v.xyz) * fog_density));
}
