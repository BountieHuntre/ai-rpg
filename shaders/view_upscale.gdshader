shader_type canvas_item;

// Enlarges the 3D view to the window (main.gd's _fit_game_view):
// each of its pixels stays a flat square, with only the window pixels that
// straddle two of them mixing the two, so pixels that aren't a whole number of
// the window's across still look even. At a whole number it's exact copies.
// Needs linear filtering.

void fragment() {
	vec2 at = UV / TEXTURE_PIXEL_SIZE;
	vec2 window_pixel = max(fwidth(at), vec2(1e-5));
	vec2 within = fract(at);
	vec2 edge = clamp(within / window_pixel, 0.0, 0.5) + clamp((within - 1.0) / window_pixel + 0.5, 0.0, 0.5);
	COLOR = texture(TEXTURE, (floor(at) + edge) * TEXTURE_PIXEL_SIZE);
}
