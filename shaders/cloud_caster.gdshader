shader_type spatial;
render_mode unshaded, cull_disabled;
// The clouds' shadows near the camera: a sheet overhead that only the sun's
// shadow map sees, with holes where the sun comes through. So they take away
// sunlight and nothing else: rooms, caves and shade are left alone.
#include "res://shaders/clouds_common.gdshaderinc"
// Where the clouds hide the sun (cloud_mask.gdshader), `across` yards wide.
uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec2 middle = vec2(0.0);
uniform float across = 560.0;
varying vec2 at;

void vertex() {
	at = (toward_sun((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz) - middle) / across + 0.5;
}

void fragment() {
	if (texture(mask, at).r <= 0.5) discard;
}
