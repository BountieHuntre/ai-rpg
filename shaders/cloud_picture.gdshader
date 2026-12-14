shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled, depth_draw_never, skip_vertex_transform;
// Lays the clouds' own picture (Clouds) on the sky, behind everything.
uniform sampler2D picture : source_color, filter_nearest;

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.0000001, 1.0);
}

void fragment() {
	vec4 c = texture(picture, SCREEN_UV);
	if (c.a < 0.01) discard;
	// The picture's colours come already dimmed by their own see-through.
	ALBEDO = c.rgb / c.a;
	ALPHA = c.a;
}
