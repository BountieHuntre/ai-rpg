shader_type spatial;
// Colours a character model (tools/models/human/build_human.py) by slot: each
// face's U picks one of 32 colour slots (skin, hair, chest, blade...) and V*2
// shades it, so skin, hair and gear are recoloured without textures.
// HumanoidModel sets the colours (linear) and the flash and corpse tints.
// Opaque, as the outline shader draws over transparent materials.

uniform vec4 slot_colors[32];
// A colour mixed over everything (a corpse's grey), alpha how much.
uniform vec4 tint = vec4(0.0);
// A hit flash: glows white.
uniform float flash = 0.0;
// Fading out at the Draw Distance (BotManager): 1 drawn, 0 gone; between,
// pixels left out in a 4x4 ordered dither, so it stays opaque.
uniform float fade = 1.0;
// Hands glowing while casting: the spell's colour, alpha how strongly.
uniform vec4 hand_glow = vec4(0.0);
// The hands' colour slot (HumanoidModel's HANDS).
const int HANDS_SLOT = 6;
// An enchanted weapon's blade glowing in its enchant's colour, alpha how
// strongly (HumanoidModel, Enchanting.weapon_look).
uniform vec4 blade_glow = vec4(0.0);
const int BLADE_SLOT = 12;
// What each slot is made of (HumanoidModel.Pattern: weave, leather, mail,
// plate, wood...): a grey tile from gear_patterns laid under its colour, by
// the model's second UV map (yards along and around each piece); 0 is none.
uniform int slot_pattern[32];
uniform sampler2DArray gear_patterns : filter_nearest_mipmap, repeat_enable;
// Yards each pattern's tile spans, by Pattern (index 0 unused).
const float PATTERN_YARDS[16] = float[](1.0, 0.4, 0.6, 0.6, 0.6, 0.45, 0.7, 0.28, 0.4, 0.7, 0.6, 0.45, 0.6,
	0.15, 0.4, 0.5);

// The unit's own pixels (scripts/effects/unit_pixels.gd): where on screen their
// grid starts, how many screen pixels each covers, and the unit's number. Only
// five screen pixels of each are drawn here, the middle and four round it (so
// blades and staves thinner than one aren't missed); unit_pixels_gather.glsl
// spreads them over the rest, finding the unit by the number in its roughness.
// All 0 draws it as any model.
uniform vec4 pixel_grid = vec4(0.0);
// Eyes (and mouths, and eye slits), which are smaller than a pixel of a
// character's: every pixel they touch shows them, so they never come and go.
// Their screen pixels carry the unit's number and this much more
// (UnitPixels.MOST).
const int EYES_SLOT = 2;
const int SCLERA_SLOT = 25;
const float EYES_NUMBER = 52.0;

// The screen pixel the unit's grid is drawn from, and the whole screen pixels
// a block is drawn in (the gather shader lays them out at their true size).
vec2 drawn_from() {
	return floor(pixel_grid.xy + 0.5);
}

float drawn_size() {
	return max(round(pixel_grid.z), 1.0);
}

const float SHEEN = 0.015;
const float SHEEN_EDGE = 0.06;

void vertex() {
	vec4 at = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	// Drawn a hair bigger or smaller about its grid's start, so each block's
	// middle is the same spot on the model however far off it is: drawn at its
	// true size that spot fell between screen pixels, a different one each step
	// nearer, and the colors flickered.
	if (pixel_grid.z > 0.0 && !IN_SHADOW_PASS) {
		float size = drawn_size();
		float to_middle = mod(size, 2.0) < 0.5 ? 0.5 : 0.0;
		// Screen pixels from the grid's start (times w).
		vec2 from = (at.xy * 0.5 + at.w * 0.5) * VIEWPORT_SIZE - pixel_grid.xy * at.w;
		vec2 to = from * size / pixel_grid.z + (drawn_from() + to_middle) * at.w;
		at.xy = (to / VIEWPORT_SIZE - 0.5 * at.w) * 2.0;
	}
	// Always: a shader that sets it anywhere has to everywhere.
	POSITION = at;
}

void fragment() {
	bool own_pixels = pixel_grid.z > 0.0 && !IN_SHADOW_PASS;
	vec2 block = FRAGCOORD.xy;
	int slot = clamp(int(UV.x * 32.0), 0, 31);
	bool eye = slot == EYES_SLOT || slot == SCLERA_SLOT;
	if (own_pixels) {
		block = floor((FRAGCOORD.xy - drawn_from()) / drawn_size());
		vec2 in_block = floor(FRAGCOORD.xy - drawn_from() - block * drawn_size());
		vec2 off_middle = abs(in_block - floor(0.5 * drawn_size()));
		vec2 off_low = abs(in_block - floor(0.25 * drawn_size()));
		vec2 off_high = abs(in_block - floor(0.75 * drawn_size()));
		// Blocks of two have only their middle drawn, as five would leave nothing
		// of what's behind to cover stray ones with.
		if (max(off_middle.x, off_middle.y) > 0.25 && (drawn_size() < 2.5 ? !eye : any(greaterThan(min(off_low, off_high), vec2(0.25))))) {
			discard;
		}
	}
	if (fade < 1.0) {
		ivec2 p = ((ivec2(block) % 4) + 4) % 4;
		int bayer[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
		if (float(bayer[p.y * 4 + p.x]) + 0.5 >= fade * 16.0) {
			discard;
		}
	}
	vec3 color = slot_colors[slot].rgb * UV.y * 2.0;
	int pattern = slot_pattern[slot];
	if (pattern > 0) {
		float grey = texture(gear_patterns, vec3(UV2 / PATTERN_YARDS[pattern], float(pattern - 1)), own_pixels ? log2(drawn_size()) : 0.0).r;
		// Lighter in its dark spots than doubling the grey would be, so worn
		// gear isn't muddy, with its highlights kept.
		color *= 0.45 + grey * 1.15;
	}
	color = mix(color, tint.rgb, tint.a);
	vec3 glow = slot == HANDS_SLOT ? hand_glow.rgb * hand_glow.a : vec3(0.0);
	if (slot == BLADE_SLOT) {
		glow += blade_glow.rgb * blade_glow.a;
		color = mix(color, blade_glow.rgb, min(blade_glow.a * 1.2, 0.9));
	}
	if (own_pixels) {
		// The soft sheen everything has, which the roughness can't give here.
		color += SHEEN + SHEEN_EDGE * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	}
	ALBEDO = mix(mix(color, hand_glow.rgb, slot == HANDS_SLOT ? hand_glow.a * 0.7 : 0.0), vec3(1.0), flash);
	EMISSION = vec3(flash * 0.8) + glow * 1.5;
	ROUGHNESS = own_pixels ? (pixel_grid.w + (eye ? EYES_NUMBER : 0.0)) / 127.0 : 0.9;
	// The number isn't how shiny it is.
	SPECULAR = own_pixels ? 0.0 : 0.5;
}
