// The turning night sky, shared by the stars (night_sky.gdshader) and the
// galaxy's dust behind them (day_sky.gdshader). NightSky strews the stars
// along the same band.

// How far the sky has turned.
uniform float turn = 0.0;
// The galaxy we're in, seen from inside: toward its heart, along its band, and
// square to it, at a turn of 0.
uniform vec3 galaxy_heart = vec3(0.0, 0.0, -1.0);
uniform vec3 galaxy_along = vec3(1.0, 0.0, 0.0);
uniform vec3 galaxy_up = vec3(0.0, 1.0, 0.0);
// What the sky turns about.
const vec3 POLE = vec3(0.0, 0.5, -0.8660254);

vec3 turned(vec3 d, float by) {
	float c = cos(by);
	float s = sin(by);
	return d * c + cross(POLE, d) * s + POLE * dot(POLE, d) * (1.0 - c);
}
