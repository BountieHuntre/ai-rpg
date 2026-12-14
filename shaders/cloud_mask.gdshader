shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Where the clouds near the camera hide the sun, worked out once a frame in a
// small picture for the sheet that casts their shadows to read, as the sun's
// shadow map asks for it millions of times.
#include "res://shaders/clouds_common.gdshaderinc"
uniform vec2 middle = vec2(0.0);
uniform float across = 560.0;

void fragment() {
	// Grey is the edge of the shade, so it stays smooth between pixels.
	COLOR = vec4(vec3(clamp(0.5 + shade_under(middle + (UV - 0.5) * across) * 2.0, 0.0, 1.0)), 1.0);
}
