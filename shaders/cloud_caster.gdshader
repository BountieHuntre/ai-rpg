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
// The light as the shadow map has it (turned in steps) and about how high the
// ground is (the camera's): each point of the sheet shades the ground along
// the light, and that ground looks up the clouds along the sun's smooth path
// (`sun`), so the shadows don't jolt when the light steps.
uniform vec3 light = vec3(0.0, 1.0, 0.0);
uniform float ground = 0.0;
varying vec2 at;

void vertex() {
	vec3 sheet = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 below = sheet - light * (sheet.y - ground) / max(light.y, 0.1);
	at = (toward_sun(below) - middle) / across + 0.5;
}

void fragment() {
	if (texture(mask, at).r <= 0.5) discard;
}
