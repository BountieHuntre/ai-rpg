class_name HumanoidModel
extends Node3D
## A character model: one of the playable races (assets/models/<race>/<race>.glb,
## all built by tools/models/human/build_human.py on one skeleton): a body,
## hair and beard from an appearance, the gear worn (armour colours, helm,
## cloak, weapons and shield in hand, the ranged weapon while shooting), and
## animations driven by the unit it stands for.
##
## Set `race` (RACE_MODELS), put it under a unit's Visual and call
## `attach(unit)` for a player unit or `attach_creature(enemy)`; without one
## (the character preview, NPCs) it idles. Colours come from one
## ShaderMaterial a model (shaders/character.gdshader), its slots in the enum.

const SHADER := preload("res://shaders/character.gdshader")
## Races with a model: ClassicData.Race -> its file's name.
const RACE_MODELS := {
	ClassicData.Race.HUMAN: "human", ClassicData.Race.DWARF: "dwarf", ClassicData.Race.GNOME: "gnome",
	ClassicData.Race.ORC: "orc", ClassicData.Race.NIGHT_ELF: "wood_elf", ClassicData.Race.UNDEAD: "undead",
	ClassicData.Race.TROLL: "troll", ClassicData.Race.TAUREN: "hornkin",
}
## Colour slots, as the build script's SLOT_NAMES; the shader has room for 32.
static var SLOT_COUNT := 32

enum { SKIN, HAIR, EYES, CHEST, LEGS, FEET, HANDS, WAIST, SHOULDERS, WRISTS, HEAD, TRIM, BLADE, HANDLE, SHIELD, SHIELD_TRIM,
	BACK, RANGED, RANGED_TRIM, HELM_TRIM, TUSK, PAINT, GEM, STRAP, EMBLEM, SCLERA, LAMP }

## Patterns laid under a slot's colour (the shader's slot_pattern): what the
## gear is made of, by armour type and item (_armor_pattern). Each is a
## painted tile (tools/textures/texture_painter.gd, assets/textures/gear_*.png),
## in this order from 1; 0 is none.
enum Pattern { NONE, WEAVE, QUILTED, STRIPES, LEATHER, STUDDED, TOOLED, CHAIN, SCALE, PLATE, BANDED, WOOD, PLANKS,
	WRAP, BRUSHED, HAMMERED }
const GEAR_PATTERNS := ["gear_weave", "gear_quilted", "gear_stripes", "gear_leather", "gear_studded", "gear_tooled",
	"gear_chain", "gear_scale", "gear_plate", "gear_banded", "gear_wood", "gear_planks", "gear_wrap",
	"gear_brushed", "gear_hammered"]
## Patterns by armour subclass (cloth, leather, mail, plate), one picked per
## item; and words in an item's name that choose one.
const ARMOR_PATTERNS := {
	0: [Pattern.WEAVE, Pattern.QUILTED, Pattern.STRIPES], 1: [Pattern.WEAVE, Pattern.QUILTED, Pattern.STRIPES],
	2: [Pattern.LEATHER, Pattern.STUDDED, Pattern.TOOLED], 3: [Pattern.CHAIN, Pattern.SCALE],
	4: [Pattern.PLATE, Pattern.BANDED],
}
const NAME_PATTERNS := {
	"quilted": Pattern.QUILTED, "padded": Pattern.QUILTED, "studded": Pattern.STUDDED, "tooled": Pattern.TOOLED,
	"inscribed": Pattern.TOOLED, "scale": Pattern.SCALE, "scaled": Pattern.SCALE, "chain": Pattern.CHAIN,
	"ringmail": Pattern.CHAIN, "banded": Pattern.BANDED, "splint": Pattern.BANDED, "striped": Pattern.STRIPES,
}
## The patterns as one texture array, made once.
static var _pattern_array: Texture2DArray

## Hair meshes per body ("" is none), then beards (men only).
const HAIR_STYLES := [["HairShort", "HairLong", "HairCrest", ""], ["HairFLong", "HairFTail", "HairFBun", "HairShort"]]
const FACES := [["", "BeardShort", "BeardLong"], [""]]
## Other races' hair and beards, as many of each as the Human's (so an
## appearance fits any race); races not named wear the Human's.
const RACE_HAIR_STYLES := {
	"orc": [["HairTopknot", "HairMohawk", "HairLong", ""], ["HairFTail", "HairTopknot", "HairFLong", "HairFBun"]],
	"troll": [["HairMohawk", "HairTopknot", "HairStringy", "HairCrest"], ["HairMohawk", "HairFTail", "HairTopknot", "HairFLong"]],
	"undead": [["HairStringy", "HairShort", "HairLong", ""], ["HairStringy", "HairFLong", "HairFTail", "HairFBun"]],
	"wood_elf": [["HairElfLong", "HairFTail", "HairCrest", "HairShort"], ["HairElfLong", "HairFTail", "HairFBun", "HairFLong"]],
	"hornkin": [["ManeShort", "ManeBraids", "HairMohawk", ""], ["ManeBraids", "ManeShort", "HairFTail", ""]],
}
const RACE_FACES := {
	"orc": [["", "BeardGoatee", "BeardShort"], [""]],
	"troll": [["", "BeardGoatee", "BeardShort"], [""]],
	"wood_elf": [["", "BeardGoatee", "BeardLong"], [""]],
	"hornkin": [["", "BeardHornkin", "BeardHornkinLong"], [""]],
}
## Every hair and beard mesh any race wears, to hide the ones not chosen.
const ALL_HAIR := ["HairShort", "HairLong", "HairCrest", "HairFLong", "HairFTail", "HairFBun", "BeardShort", "BeardLong",
	"HairMohawk", "HairTopknot", "HairStringy", "HairElfLong", "ManeShort", "ManeBraids", "BeardGoatee",
	"BeardHornkin", "BeardHornkinLong"]
const BODIES := ["BodyMale", "BodyFemale"]
## Each body's head, and the ears that stand out of a helm, are parts of their
## own (the build script's `body`), hidden under helms as HELM_HIDES says.
const HEADS := ["HeadMale", "HeadFemale"]
const EARS := ["EarsMale", "EarsFemale"]
## Races' colours (skins, hair colours, eyes, tusks) and their own choices at
## character creation (feature and markings, the model's Feature0-2 /
## FeatureF0-2 and Marks0-2 / MarksF0-2 parts) are RaceLooks in data/looks/
## (CharacterLooks); gear's colours are data/looks/outfits.tres.
static var FEATURE_COUNT := 3
static var MARKS_COUNT := 4
## What character creation calls each hair style and beard mesh.
const STYLE_NAMES := {
	"": "None", "HairShort": "Short", "HairLong": "Long", "HairCrest": "Crest", "HairFLong": "Long", "HairFTail": "Tail",
	"HairFBun": "Bun", "HairMohawk": "Mohawk", "HairTopknot": "Topknot", "HairStringy": "Stringy", "HairElfLong": "Flowing",
	"ManeShort": "Mane", "ManeBraids": "Braided Mane", "BeardShort": "Short", "BeardLong": "Long", "BeardGoatee": "Goatee",
	"BeardHornkin": "Chin Beard", "BeardHornkinLong": "Long Chin Beard",
}


## The look choices a race's model offers for a body, as character creation
## shows them: [[appearance key, title, [[name, swatch colour or null], ...]], ...].
static func appearance_choices(race_name: String, body: int, look_name := "") -> Array:
	var swatches := func(colors: Array, word: String) -> Array:
		var out := []
		for i in colors.size():
			out.append(["%s %d" % [word, i + 1], colors[i]])
		return out
	var named := func(parts: Array) -> Array:
		return parts.map(func(part: String) -> Array: return [STYLE_NAMES.get(part, part), null])
	var look := CharacterLooks.race(look_name if look_name != "" else race_name)
	var choices := [
		["skin", "Skin", swatches.call(Array(look.skins), "Skin")],
		["hair", "Hair", named.call(RACE_HAIR_STYLES.get(race_name, HAIR_STYLES)[body])],
		["hair_color", "Hair Color", swatches.call(Array(look.hair_colors), "Color")],
	]
	var faces: Array = RACE_FACES.get(race_name, FACES)[body]
	if faces.size() > 1:
		choices.append(["face", "Beard", named.call(faces)])
	for option: Array in [["feature", look.feature_title, look.feature_names], ["marks", look.marks_title, look.marks_names]]:
		if option[1] != "":
			choices.append([option[0], option[1], Array(option[2]).map(func(n: String) -> Array: return [n, null])])
	return choices
static var INVTYPE_ROBE := 20

## Weapon subclass -> prop.
const MAIN_PROPS := {
	0: "axe", 1: "axe2h", 4: "mace", 5: "mace2h", 6: "polearm", 7: "sword", 8: "sword2h",
	10: "staff", 13: "fist", 15: "dagger", 20: "staff",
}
const OFF_PROPS := { 0: "axe", 4: "mace", 7: "sword", 13: "fist", 15: "dagger" }
## Weapon subclasses with a blade: axes, polearms, swords and daggers.
const BLADED := [0, 1, 6, 7, 8, 15]
## Each prop's shapes (the build script's WEAPON_KINDS): words in an item's
## name that pick one, the common shapes one of which is picked for any other
## item (_pick), and the fine one rare and better items get.
const PROP_SHAPES := {
	"sword": { "words": { "sword_curved": ["scimitar", "sabre", "saber", "machete", "cutlass", "falchion", "clipper"],
		"sword_short": ["shortsword", "gladius", "short"], "sword_broad": ["broadsword", "broad", "northern"],
		"sword_ornate": ["fine", "gleaming", "ornate", "jeweled", "ceremonial"] },
		"common": ["sword", "sword_broad"], "fine": "sword_ornate" },
	"sword2h": { "words": { "sword2h_claymore": ["claymore"], "sword2h_great": ["greatsword", "bastard", "blunt", "broad", "heavy"],
		"sword2h_ornate": ["gleaming", "flamberge", "ornate"] }, "common": ["sword2h", "sword2h_great"], "fine": "sword2h_ornate" },
	"axe": { "words": { "axe_hatchet": ["hatchet", "hand", "tomahawk", "scalping"], "axe_double": ["twin", "double"],
		"axe_pick": ["pick", "mattock"] }, "common": ["axe", "axe_double"] },
	"axe2h": { "words": { "axe2h_bearded": ["broad", "battle", "greataxe", "beaten"],
		"axe2h_cleaver": ["chopper", "cleaver", "slayer", "severing", "barbaric"], "axe2h": ["twin", "double"] },
		"common": ["axe2h", "axe2h_bearded"] },
	"mace": { "words": { "mace_club": ["club", "cudgel", "wooden", "plank", "billy", "stick", "branch", "bludgeon"],
		"mace_hammer": ["hammer", "mallet", "warhammer", "battlehammer"], "mace_spiked": ["spiked", "morningstar", "stinging", "flail"],
		"mace_scepter": ["scepter", "sceptre", "ornamental", "ceremonial", "chaplain"], "mace": ["flanged"] },
		"common": ["mace", "mace_spiked"], "fine": "mace_scepter" },
	"mace2h": { "words": { "mace2h_maul": ["maul", "sledge", "warhammer", "hammer", "mallet", "bonecracker"],
		"mace2h_club": ["club", "cudgel", "knobbed", "oak", "birchwood", "wooden", "log"], "mace2h_shovel": ["shovel", "spade"] },
		"common": ["mace2h", "mace2h_maul"] },
	"dagger": { "words": { "dagger_knife": ["knife", "carving", "whittling", "skinning", "camping", "paper", "fisherman"],
		"dagger_curved": ["curved", "hook", "jagged", "kris"], "dagger_stiletto": ["stiletto", "dirk", "bayonet", "needle"] },
		"common": ["dagger", "dagger_knife"] },
	"staff": { "words": { "staff_gnarled": ["gnarled", "knotted", "crooked", "withered", "twisted", "branch", "driftwood",
		"walking", "stick", "cane", "rough", "whittled", "primitive", "broom", "gritroot", "thistlewood"],
		"staff_quarter": ["quarterstaff", "fighting", "balanced", "sturdy", "smooth", "long"],
		"staff_runed": ["oracle", "elder", "executor", "dreamwatcher", "medicine", "darkwood", "runed"] },
		"common": ["staff", "staff_gnarled"], "fine": "staff_runed" },
	"polearm": { "words": { "polearm_halberd": ["halberd", "poleaxe", "bardiche"], "polearm_glaive": ["glaive", "scythe", "bill"],
		"polearm": ["spear", "pike", "lance"] }, "common": ["polearm", "polearm_halberd", "polearm_glaive"] },
	"wand": { "words": {}, "common": ["wand", "wand_twisted"] },
	"fist": { "words": {}, "common": ["fist"] },
	"orb": { "words": { "orb_tome": ["tome", "book", "codex", "grimoire", "journal"], "orb_stein": ["stein", "mug", "tankard", "flagon"],
		"orb_rod": ["rod", "branch", "stave", "willow"], "orb": ["orb", "sphere", "globe", "crystal"] }, "common": ["orb", "orb_tome"] },
	"shield": { "words": { "Shield_buckler": ["buckler", "roundel", "small", "targe"], "Shield_round": ["round"],
		"Shield_heater": ["heater", "standard", "issue", "militia", "veteran"], "Shield_kite": ["kite"],
		"Shield_tower": ["tower", "large", "rectangular", "thick", "wall"] }, "common": ["Shield_round", "Shield_kite", "Shield_heater"] },
}
## Held props that hang and swing (`_show_lantern`).
const LANTERN_PREFIX := "Off_orb_lantern"
## The lantern's pendulum: how much of its swing it keeps each 60th of a
## second, how hard its weight pulls down (yards a second squared; heavier than true gravity, so a running arm sways it rather than flinging it), the
## furthest it swings from hanging (degrees), and how many steps a second
## it's worked out in.
static var LANTERN_DAMPING := 0.88
static var LANTERN_GRAVITY := 20.0
static var LANTERN_MOST_ANGLE := 55.0
static var LANTERN_STEPS_PER_SECOND := 120.0
var _lantern_pivot: Node3D
var _lantern_length := 0.2
var _lantern_bob := Vector3.ZERO
var _lantern_last := Vector3.ZERO
var _lantern_from := Vector3.ZERO
var _lantern_fresh := true
## A lantern's shape by its quality: poor and common tin, uncommon horn,
## rare storm, epic and better the shrine lamp.
const LANTERN_BY_QUALITY := ["orb_lantern_tin", "orb_lantern_tin", "orb_lantern_horn", "orb_lantern_storm",
	"orb_lantern_shrine", "orb_lantern_shrine"]
const LANTERN_WORDS := { "orb_lantern_shrine": ["shrine"], "orb_lantern_storm": ["storm"], "orb_lantern_horn": ["horn"],
	"orb_lantern_tin": ["tin"] }
## The colour a lantern's glass and flame glow (the shader's lamp slot).
static var LAMP_COLOR := Color(1.0, 0.72, 0.32)
## How strongly a lantern's glass glows (the shader's lamp_glow).
static var LAMP_GLOW := 1.4
## Head armour subclass -> its helms (cloth hood or hat, leather caps, mail
## coif or nasal helm, plate helms), and words in a name that pick one.
const HELMS := { 0: ["Helm_hood", "Helm_hat"], 1: ["Helm_hood", "Helm_hat"], 2: ["Helm_cap", "Helm_capflaps"],
	3: ["Helm_coif", "Helm_nasal"], 4: ["Helm_plate", "Helm_plate_visor"] }
const HELM_WORDS := { "mask": "Helm_mask", "hat": "Helm_hat", "cap": "Helm_cap", "hood": "Helm_hood", "cowl": "Helm_hood",
	"coif": "Helm_coif" }
const ALL_HELMS := ["Helm_hood", "Helm_hat", "Helm_cap", "Helm_capflaps", "Helm_coif", "Helm_nasal", "Helm_plate",
	"Helm_plate_visor", "Helm_mask"]
## Helms that cover the face (and so the beard).
const CLOSED_HELMS := ["Helm_plate", "Helm_plate_visor", "Helm_mask"]
## Helms look the same on every race; what of a head would stand out of them
## is hidden instead: under any helm the ears that stand out (EARS) and the
## chosen feature of races whose feature is on top of the head (Wood Elves'
## ears, Hornkin horns); under a helm that closes over the face, the whole
## head with its feature and markings.
const FULL_HELMS := ["Helm_plate", "Helm_plate_visor"]
const HELM_HIDES_FEATURE := ["wood_elf", "hornkin"]
## Shoulder pieces by armour subclass.
const SHOULDER_PARTS := { 0: "Shoulders_cloth", 1: "Shoulders_cloth", 2: "Shoulders_leather", 3: "Shoulders_mail",
	4: "Shoulders_plate" }
## Ranged weapon subclass -> the prop drawn while shooting, and how it's shot.
const RANGED_PROPS := { 2: "Ranged_bow", 3: "Ranged_gun", 18: "Ranged_crossbow", 16: "Ranged_thrown", 19: "Main_wand" }
## Words that pick another shape for a ranged weapon.
const RANGED_WORDS := { "Ranged_bow": { "Ranged_longbow": ["long", "longbow", "heavy", "hickory", "yew", "war"] },
	"Ranged_gun": { "Ranged_blunderbuss": ["blunderbuss", "handgonne", "shotgun"] },
	"Ranged_thrown": { "Ranged_thrown_axe": ["axe", "hatchet", "tomahawk"] } }
const RANGED_SHOTS := { 2: "shoot_bow", 3: "shoot_gun", 18: "shoot_gun", 16: "throw", 19: "shoot_wand" }

## Animations that loop.
const LOOPS := ["idle", "ready", "walk", "run", "backpedal", "strafe_left", "strafe_right", "fall", "sit",
	"stunned", "dead", "cast", "channel", "dance", "aim_bow", "aim_gun", "ready_2h"]
const LOCO := ["idle", "ready", "walk", "run", "backpedal", "strafe_left", "strafe_right", "fall", "sit",
	"stunned", "dead", "cast", "channel", "dance", "aim_bow", "aim_gun", "ready_2h"]
const UPPER := ["attack_1h", "attack_1h_b", "attack_2h", "attack_off", "punch", "block", "parry", "dodge", "hit",
	"cast_release", "shoot_bow", "shoot_gun", "throw", "shoot_wand", "attack_2h_b", "parry_2h", "hit_2h",
	"draw_hip", "draw_hips", "draw_back", "draw_back_left", "draw_shield",
	"sheathe_hip", "sheathe_hips", "sheathe_back", "sheathe_back_left", "sheathe_shield"]
## When a draw's weapon reaches the hand, and a sheathe's leaves it (seconds).
const DRAW_SWAP := 7.0 / 30.0
const SHEATHE_SWAP := 13.0 / 30.0
## Creature props held in both hands, as two-handed items are.
const TWO_HANDED_PROPS := ["sword2h", "axe2h", "mace2h", "staff", "polearm"]
const FULL := ["jump", "land", "sit_down", "stand_up", "death", "wave", "bow", "cheer", "nod", "laugh", "cry"]
## Bones the upper-body actions move; the legs keep walking.
const UPPER_BONES := ["Spine", "Chest", "Neck", "Head", "RightShoulder", "RightUpperArm", "RightLowerArm",
	"RightHand", "LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand", "WeaponR", "WeaponL", "ShieldL"]
## Emote commands -> animations.
const EMOTES := {
	"wave": "wave", "hello": "wave", "bye": "wave", "bow": "bow", "cheer": "cheer", "thank": "nod",
	"laugh": "laugh", "cry": "cry", "dance": "dance",
}
## Speeds the walk and run cycles were made for, in yards per second.
static var WALK_SPEED := 2.5
static var RUN_SPEED := 7.0
## Out of view: just enough to keep the pose right when turned to.
static var OFF_SCREEN_STEP := 0.5
## The graphics options (set_graphics): Character Shadows ("Off", "Normal":
## not weapons, hair or beards, "Full") and Cloak Physics ("Off", "Player
## Only", "Everyone"). Beasts follow the same shadows.
static var character_shadows := "Normal"
static var cloak_physics := "Everyone"


## Applies the graphics options to every character and beast model.
static func set_graphics(shadows: String, cloaks: String) -> void:
	character_shadows = shadows
	cloak_physics = cloaks
	var tree := Engine.get_main_loop() as SceneTree
	if tree:
		tree.call_group("character_models", "refresh_graphics")
## How often gear is checked for changes, in seconds.
static var GEAR_CHECK := 0.5

## Per race: meshes and skins of every part, from its model file, by name.
static var _parts_by_race: Dictionary = {}
## Per race: the model without its parts, instanced for each character.
static var _bare_by_race: Dictionary = {}
static var _tree_root: AnimationNodeBlendTree

## Which model: "human", "dwarf", "gnome", "orc"... (RACE_MODELS). Set before adding.
var race := "human"
## The look it wears (CharacterLooks: a mod race's colours), else race's.
## Set before adding.
var look_name := ""
## Props for a creature, which has no gear: { "main": prop, "off": prop,
## "helm": helm part } (MAIN_PROPS values, "Off_..." or "Shield_..." parts).
var creature_gear: Dictionary = {}
var appearance: Dictionary = {}
## A creature's own skin, scales or fur (the humanoid creatures), over the
## appearance's skin colour; none while its alpha is 0.
var skin_override := Color(0, 0, 0, 0)
## Clothes shown where nothing is worn (slot enum -> colour), for NPCs.
var outfit: Dictionary = {}
## Each colour slot's Pattern.
var _patterns := PackedInt32Array()
var _material := ShaderMaterial.new()
var _model: Node3D
var _skeleton: Skeleton3D
var _tree: AnimationTree
var _shown: Dictionary = {}
## The unit it stands for: a player unit (_unit) or a creature, with its body
## and combatant.
var _unit: PlayerUnit
var _body: CharacterBody3D
var _combatant: Combatant
var _caster: SpellCaster
var _parts: Dictionary
## Shooting: the ranged weapon is drawn in place of the melee ones.
var _drawn := false
## Classic's sheath states (UNIT_FIELD_BYTES_2): weapons put away, melee
## weapons in hand, or the ranged weapon in hand. Put away, weapons hang at
## the hips and on the back (`_sheath_place`) as still copies of their props
## on a body bone, `_sheathed` (part -> MeshInstance3D).
## A change plays classic's draw or sheathe (`_sheath_anim`) and swaps the
## props when the hand reaches the weapon (`_swap_left`); `_sheath_shown` is
## what's shown meanwhile.
enum Sheath { UNARMED, MELEE, RANGED }
var sheath_state := Sheath.MELEE:
	set(value):
		if value == sheath_state:
			return
		sheath_state = value
		# Put away at once for a cast, which has its own pose.
		var casting: bool = _caster != null and not _caster.casting.is_empty()
		var anim := "" if _sheath_instant or not _skeleton or casting else _sheath_anim(_sheath_shown, value)
		if anim == "" or _loco in ["dead", "sit", "stunned"] or _tree.get("parameters/upper/active"):
			_show_sheath(value)
			return
		_upper(anim)
		_swap_left = DRAW_SWAP if anim.begins_with("draw") else SHEATHE_SWAP
		if anim.begins_with("draw") and is_inside_tree():
			Sfx.play_at("draw_blade" if value == Sheath.MELEE and _bladed() else "draw_other", global_position)
var _sheath_shown := Sheath.MELEE
var _sheath_instant := false
var _swap_left := 0.0
var _sheathed: Dictionary = {}
var _was_casting := false
## While casting, the hands glow in the spell's school colour (the shader's
## hand_glow, pulsing) and cubes drift up from each (Vfx.hand_glow on the hand
## bones, made on the first cast); the school of the spell being cast.
var _glows: Array[CPUParticles3D] = []
## An enchanted main-hand weapon (Enchanting.weapon_look): its blade glows in
## the enchant's colour, pulsing, in a mist of it while drawn.
var _weapon_look: Dictionary = {}
var _weapon_motes: CPUParticles3D
var _weapon_light: OmniLight3D
## The same mist and light on the weapon put away (its still copy on the hip
## or back, _show_sheathed), made when that copy is: the prop it's for, the
## copy it rides, and its frame (the grip bone's frame where the copy hangs).
var _weapon_prop := ""
var _sheath_host: Node3D
var _sheath_frame: Node3D
var _sheath_motes: CPUParticles3D
var _sheath_light: OmniLight3D
var _weapon_time := 0.0
var _cast_school := 0
var _glow_time := 0.0
var _hands_lit := false
## Cape stiffness: how hard the cape springs back to its resting shape (0 to about 2; 0 is loose cloth).
static var CAPE_STIFFNESS := 0.0
## Cape drag: how quickly its swinging dies away (0 to 1; higher settles sooner).
static var CAPE_DRAG := 0.15
## Cape weight: how strongly it hangs down (0 to about 10).
static var CAPE_WEIGHT := 0.5
## Cape wind from running: how far moving blows it back, for each yard a second.
static var CAPE_WIND := 0.1
## Cape wind from turning: how far turning swings it sideways.
static var CAPE_TURN_WIND := 0.15
## Cape wind smoothing: how fast the wind on it catches up with a change of pace or direction (higher is quicker).
static var CAPE_WIND_SMOOTHING := 8.0
## Cape flutter: how strong the flapping is, as a share of the wind.
static var CAPE_FLUTTER := 0.15
## Cape flaps a second.
static var CAPE_FLUTTER_RATE := 2.0
## The stiffness, drag and weight its springs last took (_update_cape).
var _cape_set := Vector3.ZERO
## The body the cape can't pass through, as capsules on its bones: [bone,
## the bone it reaches to, how far along it the capsule's middle is, radius,
## half its length (to the end of a cap), and "across" (lying left to right:
## the torso, wide and flat, where a capsule round the spine would let the
## cape's sides and upper part sink in) or "along" the bone (limbs)]. Sizes
## are the Human's, from the build script's torso rings with a little room for
## clothes, scaled by each race's width (the skeleton's shoulder span) and
## placed from its own bones (_cape_collider).
const CAPE_COLLIDERS := [
	["Chest", "Neck", 0.85, 0.15, 0.29, "across"],
	["Chest", "Neck", 0.5, 0.175, 0.3, "across"],
	["Spine", "Chest", 0.5, 0.145, 0.24, "across"],
	["Hips", "Spine", 0.2, 0.14, 0.21, "across"],
	["RightUpperLeg", "RightLowerLeg", 0.45, 0.095, 0.27, "along"],
	["LeftUpperLeg", "LeftLowerLeg", 0.45, 0.095, 0.27, "along"],
	["RightLowerLeg", "RightFoot", 0.5, 0.08, 0.25, "along"],
	["LeftLowerLeg", "LeftFoot", 0.5, 0.08, 0.25, "along"],
	["RightUpperArm", "RightLowerArm", 0.5, 0.075, 0.18, "along"],
	["LeftUpperArm", "LeftLowerArm", 0.5, 0.075, 0.18, "along"],
]
## The Human's shoulder span (the upper arms' heads apart), which races'
## widths are measured against.
static var HUMAN_SHOULDERS := 0.56
## The cape's joints' radius: the cloth between them (the chains are a hand's
## width apart) stays out of the body as long as a leg can't slip between two.
static var CAPE_JOINT_RADIUS := 0.055
var _springs: Array[SpringBoneSimulator3D] = []
## The cape's chains (left edge, middle, right edge; the build script's
## CAPE_CHAINS), bones in each, and how far out of step each chain's flutter
## is with the next (radians).
const CAPE_CHAINS := ["L", "C", "R"]
static var CAPE_BONES := 5
static var CAPE_PHASE_STEP := 1.1
var _cape_wind := Vector3.ZERO
## The flapping's phase (see _update_cape).
var _flutter_time := randf() * TAU
var _last_yaw := 0.0
## How fast the hands' glow pulses, and its strength's range.
static var GLOW_PULSE := 5.0
static var GLOW_LOW := 0.45
static var GLOW_HIGH := 0.9
var _profile: CharacterProfile
var _equipment: Dictionary = {}
var _gear_key := -1
var _gear_check := 0.0
var _loco := ""
var _was_sitting := false
var _airborne := 0.0
var _dancing := false
var _dead := false
var _swing := 0
var _colors: Array[Color] = []
## Time not yet given to the AnimationTree (see _advance).
var _anim_time := 0.0


func _init() -> void:
	name = "Model"
	add_to_group("character_models")
	_colors.resize(SLOT_COUNT)
	_colors.fill(Color.WHITE)
	_colors[LAMP] = LAMP_COLOR
	_patterns.resize(SLOT_COUNT)
	_material.shader = SHADER
	_material.set_shader_parameter("gear_patterns", _gear_patterns())
	_material.set_shader_parameter("lamp_glow", LAMP_GLOW)


func _ready() -> void:
	_load(race)
	_parts = _parts_by_race[race]
	_model = _bare_by_race[race].instantiate()
	add_child(_model)
	_skeleton = _model.get_node("Armature/Skeleton3D")
	_tree = AnimationTree.new()
	_tree.name = "AnimationTree"
	add_child(_tree)
	_tree.root_node = _tree.get_path_to(_model)
	_tree.anim_player = _tree.get_path_to(_model.get_node("AnimationPlayer"))
	_tree.tree_root = _tree_root
	_tree.active = true
	# Advanced by hand in _process, less often the further off it is.
	_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_anim_time = randf() * 0.1
	if appearance.is_empty():
		set_appearance(random_appearance(randi()))
	else:
		_apply_appearance()
	_apply_equipment()
	_set_skeleton_running()
	_set_loco("idle")


## Reads a race's model file once: its parts' meshes and a copy without them.
static func _load(race_name: String) -> void:
	if _bare_by_race.has(race_name):
		return
	var scene: Node3D = load("res://assets/models/%s/%s.glb" % [race_name, race_name]).instantiate()
	var skeleton: Skeleton3D = scene.get_node("Armature/Skeleton3D")
	var parts := {}
	for child in skeleton.get_children():
		if child is MeshInstance3D:
			parts[child.name] = [child.mesh, child.skin]
			skeleton.remove_child(child)
			child.free()
	var player: AnimationPlayer = scene.get_node("AnimationPlayer")
	for anim_name in player.get_animation_list():
		player.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR if anim_name in LOOPS else Animation.LOOP_NONE
	var bare := PackedScene.new()
	bare.pack(scene)
	scene.free()
	_parts_by_race[race_name] = parts
	_bare_by_race[race_name] = bare
	if not _tree_root:
		_tree_root = _build_tree()


## The model a race uses, or "" for none yet (the placeholder capsule): a
## mod race's own choice of the races' models, else the race it follows'.
static func model_race(race_id: int) -> String:
	if ClassicData.mod_races.has(race_id):
		var chosen := str(ClassicData.mod_races[race_id].model)
		if chosen in RACE_MODELS.values():
			return chosen
		return RACE_MODELS.get(ClassicData.rules_race(race_id), "")
	return RACE_MODELS.get(race_id, "")


## The look (CharacterLooks) a race's model wears: a mod race's own, else
## its model's.
static func look_race(race_id: int) -> String:
	if ClassicData.mod_races.has(race_id):
		return CharacterLooks.MOD_PREFIX + str(race_id)
	return model_race(race_id)


## Locomotion and lasting states (a crossfading choice, sped up to match the
## unit's speed), with upper-body actions over it and whole-body ones over
## that.
static func _build_tree() -> AnimationNodeBlendTree:
	var tree := AnimationNodeBlendTree.new()
	var loco := AnimationNodeTransition.new()
	loco.xfade_time = 0.18
	_add_choices(tree, loco, "loco", LOCO, Vector2(-600, 0))
	var speed := AnimationNodeTimeScale.new()
	tree.add_node("speed", speed, Vector2(-300, 0))
	tree.connect_node("speed", 0, "loco")
	var upper := AnimationNodeOneShot.new()
	upper.fadein_time = 0.06
	upper.fadeout_time = 0.15
	upper.filter_enabled = true
	for bone in UPPER_BONES:
		upper.set_filter_path(NodePath("Armature/Skeleton3D:" + bone), true)
	var upper_pick := AnimationNodeTransition.new()
	_add_choices(tree, upper_pick, "upper_pick", UPPER, Vector2(-300, 300))
	tree.add_node("upper", upper, Vector2(0, 0))
	tree.connect_node("upper", 0, "speed")
	tree.connect_node("upper", 1, "upper_pick")
	var full := AnimationNodeOneShot.new()
	full.fadein_time = 0.1
	full.fadeout_time = 0.2
	var full_pick := AnimationNodeTransition.new()
	_add_choices(tree, full_pick, "full_pick", FULL, Vector2(0, 300))
	tree.add_node("full", full, Vector2(300, 0))
	tree.connect_node("full", 0, "upper")
	tree.connect_node("full", 1, "full_pick")
	tree.connect_node("output", 0, "full")
	return tree


static func _add_choices(tree: AnimationNodeBlendTree, node: AnimationNodeTransition, node_name: String,
		anims: Array, at: Vector2) -> void:
	tree.add_node(node_name, node, at)
	for i in anims.size():
		var anim := AnimationNodeAnimation.new()
		anim.animation = anims[i]
		var anim_node: String = "%s_%s" % [node_name, anims[i]]
		tree.add_node(anim_node, anim, at + Vector2(-250, i * 60))
		node.add_input(anims[i])
		tree.connect_node(node_name, i, anim_node)


# ---------------------------------------------------------------- looks

## A random look, the same for the same seed.
static func random_appearance(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var body := rng.randi_range(0, 1)
	return {
		"body": body,
		"skin": rng.randi_range(0, CharacterLooks.race("human").skins.size() - 1),
		"hair": rng.randi_range(0, HAIR_STYLES[body].size() - 1),
		"hair_color": rng.randi_range(0, CharacterLooks.race("human").hair_colors.size() - 1),
		"face": rng.randi_range(0, FACES[body].size() - 1),
		"feature": rng.randi_range(0, FEATURE_COUNT - 1),
		"marks": rng.randi_range(0, MARKS_COUNT - 1),
	}


## Fills in what an appearance lacks and keeps its choices in range.
static func clean_appearance(look: Dictionary) -> Dictionary:
	var body := clampi(int(look.get("body", 0)), 0, 1)
	return {
		"body": body,
		"skin": clampi(int(look.get("skin", 0)), 0, CharacterLooks.race("human").skins.size() - 1),
		"hair": clampi(int(look.get("hair", 0)), 0, HAIR_STYLES[body].size() - 1),
		"hair_color": clampi(int(look.get("hair_color", 0)), 0, CharacterLooks.race("human").hair_colors.size() - 1),
		"face": clampi(int(look.get("face", 0)), 0, FACES[body].size() - 1),
		"feature": clampi(int(look.get("feature", 0)), 0, FEATURE_COUNT - 1),
		"marks": clampi(int(look.get("marks", 0)), 0, MARKS_COUNT - 1),
	}


func set_appearance(look: Dictionary) -> void:
	appearance = clean_appearance(look)
	if _skeleton:
		_apply_appearance()
		_apply_equipment()


func _apply_appearance() -> void:
	var body: int = appearance.body
	for i in BODIES.size():
		_show(BODIES[i], i == body)
	var look := CharacterLooks.race(look_name if look_name != "" else race)
	var skins := look.skins
	_colors[SKIN] = skins[mini(appearance.skin, skins.size() - 1)] if skin_override.a <= 0.0 else skin_override
	_colors[TUSK] = look.tusk_color
	# Humanoid creatures' own head and tail (burrowlings, mirefin, ditchjaw).
	for part in ["Species_head", "Species_tail"]:
		_show(part, _parts.has(part))
	_colors[PAINT] = look.paint
	var hairs := look.hair_colors
	_colors[HAIR] = hairs[mini(appearance.hair_color, hairs.size() - 1)]
	_colors[EYES] = look.eye_color
	# The whites of the eyes; races whose eyes glow glow all over.
	_colors[SCLERA] = look.eye_color if look.glowing_eyes else Color(0.92, 0.9, 0.86)
	_colors[TRIM] = outfit.get(TRIM, _gear_colors().trim)
	# Women are a little smaller.
	_model.scale = Vector3.ONE * (0.95 if body == 1 else 1.0)


## The head, ears, the race's chosen feature and markings (the race's RaceLook), in
## the body's shape, less what the helm worn hides (FULL_HELMS,
## HELM_HIDES_FEATURE).
func _apply_head(helm: String) -> void:
	var body: int = appearance.get("body", 0)
	var full := helm in FULL_HELMS
	var any := helm != ""
	for i in HEADS.size():
		_show(HEADS[i], i == body and not full)
		_show(EARS[i], i == body and not any)
	var feature := not full and not (any and race in HELM_HIDES_FEATURE)
	var woman := "F" if body == 1 else ""
	for i in FEATURE_COUNT:
		_show("Feature%d" % i, feature and i == int(appearance.get("feature", 0)) and woman == "")
		_show("FeatureF%d" % i, feature and i == int(appearance.get("feature", 0)) and woman == "F")
	for i in MARKS_COUNT - 1:
		_show("Marks%d" % i, not full and i == int(appearance.get("marks", 0)) - 1 and woman == "")
		_show("MarksF%d" % i, not full and i == int(appearance.get("marks", 0)) - 1 and woman == "F")


func _show(part: String, on: bool) -> void:
	if on == _shown.has(part) or (on and not _parts.has(part)):
		return
	if not on:
		if part.begins_with(LANTERN_PREFIX):
			_lantern_pivot = null
		var gone: Node = _shown[part]
		(gone.get_parent() if part.begins_with(LANTERN_PREFIX) else gone).queue_free()
		_shown.erase(part)
		return
	if part.begins_with(LANTERN_PREFIX):
		_show_lantern(part)
		return
	var mesh := MeshInstance3D.new()
	mesh.name = part
	mesh.mesh = _parts[part][0]
	mesh.skin = _parts[part][1]
	mesh.material_override = _material
	mesh.layers = Targeting.UNIT_RENDER_LAYER
	_part_graphics(part, mesh)
	_skeleton.add_child(mesh)
	mesh.skeleton = mesh.get_path_to(_skeleton)
	_shown[part] = mesh


## A lantern hangs from the fist on a pivot of its own and swings (`_update_lantern`):
## its mesh unskinned, its vertices taken into the WeaponL bone's space by the
## bone's bind pose, so the bone's -Y (where the build script hangs it) points
## along the pendulum.
func _show_lantern(part: String) -> void:
	var pivot := Node3D.new()
	pivot.name = "LanternPivot"
	_skeleton.add_child(pivot)
	var mesh := MeshInstance3D.new()
	mesh.name = part
	mesh.mesh = _parts[part][0]
	mesh.material_override = _material
	mesh.layers = Targeting.UNIT_RENDER_LAYER
	_part_graphics(part, mesh)
	pivot.add_child(mesh)
	var skin: Skin = _parts[part][1]
	var bone := _skeleton.find_bone("WeaponL")
	var bind := Transform3D.IDENTITY
	for i in skin.get_bind_count():
		if skin.get_bind_name(i) == "WeaponL" or (skin.get_bind_name(i) == "" and skin.get_bind_bone(i) == bone):
			bind = skin.get_bind_pose(i)
	mesh.transform = bind
	# How far down its weight hangs: the middle of the mesh in the bone's space.
	var middle := bind * mesh.mesh.get_aabb().get_center()
	_lantern_length = maxf(middle.length(), 0.05)
	_lantern_pivot = pivot
	_lantern_fresh = true
	_shown[part] = mesh
	_update_lantern(0.0)


## The lantern on its pivot as a pendulum, worked out in the world each drawn
## frame from where the model is drawn (so the steps of physics movement
## never reach it): its weight pulled down and held at its length from the
## fist, so it trails, swings and settles as the character runs, stops, turns
## and swings its arm, never further than LANTERN_MOST_ANGLE from hanging.
func _update_lantern(delta: float) -> void:
	if _lantern_pivot == null or not is_instance_valid(_lantern_pivot):
		return
	var bone := _skeleton.find_bone("WeaponL")
	var hand := _skeleton.get_bone_global_pose(bone)
	var place := _skeleton.get_global_transform_interpolated()
	var pivot := place * hand.origin
	var length := _lantern_length * place.basis.get_scale().y
	if _lantern_fresh or delta <= 0.0 or _lantern_bob.distance_to(pivot) > length * 4.0:
		if _lantern_fresh or _lantern_bob.distance_to(pivot) > length * 4.0:
			_lantern_bob = pivot + Vector3.DOWN * length
			_lantern_last = _lantern_bob
			_lantern_from = pivot
		_lantern_fresh = false
	else:
		var span := minf(delta, 0.1)
		var steps := clampi(ceili(span * LANTERN_STEPS_PER_SECOND), 1, 12)
		var step := span / steps
		var keep := pow(LANTERN_DAMPING, step * 60.0)
		var most := deg_to_rad(LANTERN_MOST_ANGLE)
		# The fist's own movement a step, so only the swing about it is damped
		# (damping the world speed would trail it behind a runner like a gale).
		var carried := (pivot - _lantern_from) / steps
		for i in steps:
			var at := _lantern_from.lerp(pivot, float(i + 1) / steps)
			var swing := _lantern_bob - _lantern_last - carried
			var next := _lantern_bob + carried + swing * keep + Vector3.DOWN * LANTERN_GRAVITY * step * step
			var along := (next - at).normalized()
			var angle := along.angle_to(Vector3.DOWN)
			if angle > most:
				# Held at its furthest: along the cone's edge, its swing lost.
				var side := Vector3.DOWN.cross(along).normalized()
				along = Vector3.DOWN.rotated(side, most) if not side.is_zero_approx() else Vector3.DOWN
				next = at + along * length
				_lantern_last = next
			else:
				next = at + along * length
				_lantern_last = _lantern_bob
			_lantern_bob = next
	_lantern_from = pivot
	# Its -Y along the pendulum (in the skeleton's space), turned about it as the hand is.
	var y := -(place.affine_inverse() * _lantern_bob - hand.origin).normalized()
	if y.is_zero_approx():
		y = hand.basis.y.normalized()
	var x := hand.basis.x - y * hand.basis.x.dot(y)
	if x.length() < 0.01:
		x = hand.basis.z.cross(y)
	x = x.normalized()
	_lantern_pivot.transform = Transform3D(Basis(x, y, x.cross(y)).scaled(hand.basis.get_scale()), hand.origin)


## Shows what's worn: Inventory.Slot -> item stack.
func show_equipment(equipment: Dictionary) -> void:
	_equipment = equipment
	if _skeleton:
		_apply_equipment()


func _apply_equipment() -> void:
	var skin: Color = _colors[SKIN]
	var shirt := _armor_color(Inventory.Slot.SHIRT, outfit.get(CHEST, skin))
	var chest := _armor_color(Inventory.Slot.CHEST, shirt)
	_colors[CHEST] = chest
	# Sleeves are the chest piece's, or the shirt's, where no bracers are worn.
	_colors[WRISTS] = _armor_color(Inventory.Slot.WRIST, chest if _item(Inventory.Slot.CHEST).size() > 0 else shirt)
	_colors[HANDS] = _armor_color(Inventory.Slot.HANDS, outfit.get(HANDS, skin))
	_colors[LEGS] = _armor_color(Inventory.Slot.LEGS, outfit.get(LEGS, _gear_colors().smallclothes))
	# A robe's skirt covers the legs.
	if int(_item(Inventory.Slot.CHEST).get("InventoryType", 0)) == INVTYPE_ROBE:
		_colors[LEGS] = chest
	_colors[FEET] = _armor_color(Inventory.Slot.FEET, outfit.get(FEET, skin))
	# A creature's hair slot (a harpy's feathers, a barkling's leaves) in a
	# colour of its own.
	if outfit.has("hair_slot"):
		_colors[HAIR] = outfit.hair_slot
	_colors[WAIST] = _armor_color(Inventory.Slot.WAIST, outfit.get(WAIST, _colors[LEGS].darkened(0.25)))
	_colors[SHOULDERS] = _armor_color(Inventory.Slot.SHOULDER, chest)
	var shoulder := _item(Inventory.Slot.SHOULDER)
	var shoulder_part: String = SHOULDER_PARTS.get(int(shoulder.get("subclass", 1)), "Shoulders_cloth") if shoulder.size() > 0 else ""
	for part: String in SHOULDER_PARTS.values():
		_show(part, part == shoulder_part)
	# What it's made of: each slot's pattern, by the same rules as its colour.
	var worn: Dictionary = outfit.get("patterns", {})
	_patterns.fill(Pattern.NONE)
	var shirt_pattern := _armor_pattern(Inventory.Slot.SHIRT, worn.get(CHEST, Pattern.NONE))
	var chest_pattern := _armor_pattern(Inventory.Slot.CHEST, shirt_pattern)
	_patterns[CHEST] = chest_pattern
	_patterns[WRISTS] = _armor_pattern(Inventory.Slot.WRIST, chest_pattern if _item(Inventory.Slot.CHEST).size() > 0 else worn.get(WRISTS, shirt_pattern))
	_patterns[HANDS] = _armor_pattern(Inventory.Slot.HANDS, worn.get(HANDS, Pattern.NONE))
	_patterns[LEGS] = _armor_pattern(Inventory.Slot.LEGS, worn.get(LEGS, Pattern.WEAVE))
	if int(_item(Inventory.Slot.CHEST).get("InventoryType", 0)) == INVTYPE_ROBE:
		_patterns[LEGS] = chest_pattern
	_patterns[FEET] = _armor_pattern(Inventory.Slot.FEET, worn.get(FEET, Pattern.NONE))
	_patterns[WAIST] = _armor_pattern(Inventory.Slot.WAIST, worn.get(WAIST, _patterns[LEGS]))
	_patterns[SHOULDERS] = _armor_pattern(Inventory.Slot.SHOULDER, worn.get(SHOULDERS, chest_pattern))
	_patterns[HEAD] = _armor_pattern(Inventory.Slot.HEAD, chest_pattern)
	_patterns[BACK] = _armor_pattern(Inventory.Slot.BACK, Pattern.WEAVE)
	_patterns[STRAP] = Pattern.LEATHER
	# A helm hides the hair (and a closed one the beard).
	var head := _item(Inventory.Slot.HEAD)
	var helm: String = creature_gear.get("helm", _helm_for(head) if head.size() > 0 else "")
	for part: String in ALL_HELMS:
		_show(part, part == helm)
	_apply_head(helm)
	_colors[HEAD] = _armor_color(Inventory.Slot.HEAD, outfit.get(HEAD, chest))
	_colors[HELM_TRIM] = _gear_colors().trim if int(head.get("Quality", 1)) >= 3 else Color(0.5, 0.5, 0.53)
	var body: int = appearance.get("body", 0)
	var hair: String = RACE_HAIR_STYLES.get(race, HAIR_STYLES)[body][appearance.get("hair", 0)] if helm == "" else ""
	var face: String = RACE_FACES.get(race, FACES)[body][appearance.get("face", 0)] if helm not in CLOSED_HELMS else ""
	for style: String in ALL_HAIR:
		_show(style, style == hair or style == face)
	# A cloak.
	var cloak := _item(Inventory.Slot.BACK)
	_show("Cloak", cloak.size() > 0 or outfit.has(BACK))
	_cape_springs(_shown.has("Cloak") and _cape_moves())
	_colors[BACK] = _armor_color(Inventory.Slot.BACK, outfit.get(BACK, _gear_colors().cloth[0]))
	_apply_props()
	_apply_weapon_glow()


## The main hand's enchant: the blade's glow colour, and its sprites on the
## weapon bone, sized to the weapon's length.
func _apply_weapon_glow() -> void:
	var stack = _equipment.get(Inventory.Slot.MAIN_HAND)
	_weapon_look = Enchanting.weapon_look(stack) if stack is Dictionary and not stack.is_empty() else {}
	if _weapon_motes and is_instance_valid(_weapon_motes):
		_weapon_motes.get_parent().queue_free()
	_weapon_motes = null
	_weapon_light = null
	_drop_sheath_glow()
	if _weapon_look.is_empty():
		_material.set_shader_parameter("blade_glow", Color(0, 0, 0, 0))
		return
	# Only where the blade is (an axe's or mace's head, a sword's blade):
	# the main prop's own blade faces.
	_weapon_prop = str(_prop_names()[0])
	var blade := _blade_box(_weapon_prop)
	var attach := BoneAttachment3D.new()
	attach.bone_name = "WeaponR"
	_skeleton.add_child(attach)
	_weapon_motes = Vfx.weapon_mist(attach, _weapon_look.color, str(_weapon_look.motion), blade)
	_weapon_light = Vfx.weapon_light(attach, _weapon_look.color, blade.get_center())


func _drop_sheath_glow() -> void:
	if _sheath_frame and is_instance_valid(_sheath_frame):
		_sheath_frame.queue_free()
	_sheath_frame = null
	_sheath_host = null
	_sheath_motes = null
	_sheath_light = null


## The weapon put away: its mist and light on the still copy, made when a new
## copy of the enchanted prop is hung (frame: the copy's transform without
## its bind pose, the grip bone where it hangs).
func _sheath_glow() -> void:
	var copy: Node3D = _sheathed.get(_weapon_prop)
	if copy == null or not is_instance_valid(copy) or copy.is_queued_for_deletion():
		if _sheath_host != null:
			_drop_sheath_glow()
		return
	if copy == _sheath_host:
		return
	_drop_sheath_glow()
	_sheath_host = copy
	_sheath_frame = Node3D.new()
	_sheath_frame.transform = copy.transform * _grip_bind(_weapon_prop).affine_inverse()
	copy.get_parent().add_child(_sheath_frame)
	var blade := _blade_box(_weapon_prop)
	_sheath_motes = Vfx.weapon_mist(_sheath_frame, _weapon_look.color, str(_weapon_look.motion), blade)
	_sheath_light = Vfx.weapon_light(_sheath_frame, _weapon_look.color, blade.get_center())


## A prop's bind pose to its grip bone (WeaponR, or WeaponL for the left
## hand's), as _show_sheathed and _blade_box take it.
func _grip_bind(part: String) -> Transform3D:
	var bind := Transform3D.IDENTITY
	if not _parts.has(part):
		return bind
	var grip: String = _sheath_place(part)[0]
	var skin: Skin = _parts[part][1]
	for i in skin.get_bind_count():
		if skin.get_bind_name(i) == grip:
			bind = skin.get_bind_pose(i)
	return bind


## The box round a weapon prop's blade (its faces in the BLADE colour slot:
## a sword's blade, an axe's or mace's head), in the WeaponR bone's space,
## from the prop's mesh and its bind pose; a guess along the bone without one.
func _blade_box(part: String) -> AABB:
	if _blade_boxes.has(part):
		return _blade_boxes[part]
	var box := AABB(Vector3(-0.02, 0.2, -0.02), Vector3(0.04, 0.7, 0.04))
	if _parts.has(part):
		var mesh: Mesh = _parts[part][0]
		var skin: Skin = _parts[part][1]
		var bind := Transform3D.IDENTITY
		for i in skin.get_bind_count():
			if skin.get_bind_name(i) == &"WeaponR":
				bind = skin.get_bind_pose(i)
		var found := false
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			for k in points.size():
				if clampi(int(uvs[k].x * SLOT_COUNT), 0, SLOT_COUNT - 1) != BLADE:
					continue
				var at := bind * points[k]
				if not found:
					box = AABB(at, Vector3.ZERO)
					found = true
				else:
					box = box.expand(at)
	_blade_boxes[part] = box
	return box

static var _blade_boxes: Dictionary = {}


## The weapon's glow pulses between these strengths, this fast.
static var WEAPON_GLOW_LOW := 0.25
static var WEAPON_GLOW_HIGH := 0.55
static var WEAPON_GLOW_PULSE := 2.5


## Pulses the enchanted blade's glow, with its mist while it's drawn and
## near.
func _update_weapon_glow(delta: float) -> void:
	if _weapon_look.is_empty():
		return
	_weapon_time += delta
	var color: Color = _weapon_look.color
	var strength := lerpf(WEAPON_GLOW_LOW, WEAPON_GLOW_HIGH, 0.5 + 0.5 * sin(_weapon_time * WEAPON_GLOW_PULSE))
	_material.set_shader_parameter("blade_glow", Color(color.srgb_to_linear(), strength))
	_sheath_glow()
	var alive := _combatant != null and _combatant.is_alive()
	var near := Vfx.near(self, global_position)
	var camera := get_viewport().get_camera_3d()
	var lit := camera != null and camera.global_position.distance_to(global_position) < Vfx.WEAPON_LIGHT_NEAR and Vfx.quality == "High"
	# In hand, the hand's mist and light; put away, the hanging copy's.
	var put_away := _sheath_host != null and is_instance_valid(_sheath_host)
	var drawn := not put_away
	if _weapon_motes and is_instance_valid(_weapon_motes):
		# Put away, the hand's mist goes at once, puffs already out too, rather
		# than lingering where the weapon was; drawn again, it starts afresh.
		if _weapon_motes.visible != drawn:
			if drawn:
				_weapon_motes.restart()
			_weapon_motes.visible = drawn
		_weapon_motes.emitting = drawn and alive and near
		if _weapon_motes.emitting:
			Vfx.aim_mist(_weapon_motes, str(_weapon_look.motion))
		if _weapon_light and is_instance_valid(_weapon_light):
			_weapon_light.visible = drawn and alive and lit
			_weapon_light.light_energy = Vfx.WEAPON_LIGHT_ENERGY * (0.6 + strength)
	if put_away and _sheath_motes and is_instance_valid(_sheath_motes):
		_sheath_motes.emitting = alive and near
		if _sheath_motes.emitting:
			Vfx.aim_mist(_sheath_motes, str(_weapon_look.motion))
		if _sheath_light and is_instance_valid(_sheath_light):
			_sheath_light.visible = alive and lit
			_sheath_light.light_energy = Vfx.WEAPON_LIGHT_ENERGY * (0.6 + strength)


## Weapons and shield in hand, or the ranged weapon while shooting, and what
## isn't in hand put away at the hips and on the back.
func _apply_props() -> void:
	var main := _item(Inventory.Slot.MAIN_HAND)
	var off := _item(Inventory.Slot.OFF_HAND)
	var names := _prop_names()
	var main_prop: String = names[0]
	var off_prop: String = names[1]
	var ranged_prop: String = names[2]
	var ranged := _item(Inventory.Slot.RANGED)
	if ranged.size() > 0:
		_colors[RANGED] = _handle_color(ranged).lightened(0.15)
		_colors[RANGED_TRIM] = Color(0.3, 0.3, 0.33)
	var hand_main := main_prop
	var hand_off := off_prop
	var put_away := {}
	if _sheath_shown != Sheath.MELEE:
		hand_main = ""
		hand_off = ""
		put_away[main_prop] = true
		put_away[off_prop] = true
	if _sheath_shown == Sheath.RANGED and ranged_prop != "":
		hand_main = ranged_prop
		if ranged_prop == "Main_wand":
			# The wand takes the main hand's colours; the weapon it replaces
			# isn't shown at the hip meanwhile.
			main = ranged
			put_away.erase(main_prop)
	elif ranged_prop.begins_with("Ranged_") and not ranged_prop.begins_with("Ranged_thrown"):
		put_away[ranged_prop] = true
	# A bow or gun shows on the back only where no melee weapon or shield
	# hangs there.
	for part: String in put_away.keys():
		if part != "" and not part.begins_with("Ranged_") and _sheath_place(part)[1] == "Chest":
			for ranged_part: String in put_away.keys():
				if ranged_part.begins_with("Ranged_"):
					put_away.erase(ranged_part)
	# Held off-hand things, wands and thrown weapons aren't worn put away.
	for part: String in put_away.keys():
		if part == "" or part.begins_with("Off_orb") or part.begins_with("Main_wand") or part.begins_with("Ranged_thrown"):
			put_away.erase(part)
	for part: String in _parts:
		if part.begins_with("Main_") or part.begins_with("Ranged_"):
			_show(part, part == hand_main)
		elif part.begins_with("Off_") or part.begins_with("Shield_"):
			_show(part, part == hand_off)
	_show_sheathed(put_away)
	_patterns[BLADE] = Pattern.NONE
	_patterns[HANDLE] = Pattern.WOOD
	_patterns[RANGED] = Pattern.WOOD
	_patterns[SHIELD] = Pattern.NONE
	_patterns[SHIELD_TRIM] = Pattern.NONE
	if main.size() > 0:
		_colors[BLADE] = _blade_color(main)
		_colors[HANDLE] = _handle_color(main)
		# Metal blades and heads brushed; staves' and wands' gems and carved
		# heads plain. Grips of wood, or wrapped.
		_patterns[BLADE] = Pattern.NONE if int(main.get("subclass", 0)) in [10, 19, 20] else Pattern.BRUSHED
		_patterns[HANDLE] = [Pattern.WOOD, Pattern.WRAP][_pick(main, 2)] if int(main.get("subclass", 0)) not in [10, 20] else Pattern.WOOD
		_colors[TRIM] = _gear_colors().trim if int(main.get("Quality", 1)) >= 2 else Color(0.42, 0.42, 0.44)
	if off.size() > 0:
		if off_prop.begins_with("Shield"):
			_colors[SHIELD] = _armor_color(Inventory.Slot.OFF_HAND, _gear_colors().wood)
			_colors[SHIELD_TRIM] = _gear_colors().trim if int(off.get("Quality", 1)) >= 3 else Color(0.5, 0.5, 0.53)
			# Boards, painted or not, or (the grey ones) beaten metal.
			_patterns[SHIELD] = Pattern.HAMMERED if _name_color(off).a == 0.0 and _pick(off, 4) == 3 else Pattern.PLANKS
			_patterns[SHIELD_TRIM] = Pattern.BRUSHED
		else:
			_colors[SHIELD_TRIM] = _blade_color(off)
			_patterns[SHIELD_TRIM] = Pattern.BRUSHED
			_colors[SHIELD] = _gear_colors().trim if int(off.get("Quality", 1)) >= 2 else Color(0.42, 0.42, 0.44)
			if main.size() == 0:
				_colors[HANDLE] = _handle_color(off)
	# Gems by quality, leather bindings, a shield's device or a book's pages.
	var fine := main if main.size() > 0 else off
	_colors[GEM] = _gear_colors().gem_colors[clampi(int(fine.get("Quality", 1)), 0, _gear_colors().gem_colors.size() - 1)]
	_colors[STRAP] = _gear_colors().strap
	if off_prop.begins_with("Shield"):
		var device := _name_color(off)
		_colors[EMBLEM] = device if device.a > 0.0 and device != _colors[SHIELD] else (_gear_colors().trim if int(off.get("Quality", 1)) >= 2 else _gear_colors().parchment)
	else:
		_colors[EMBLEM] = _gear_colors().parchment
	if not creature_gear.is_empty():
		_patterns[BLADE] = Pattern.BRUSHED
		_patterns[SHIELD] = Pattern.PLANKS
		_colors[BLADE] = _gear_colors().steel.darkened(0.15)
		_colors[HANDLE] = _gear_colors().wood
		_colors[SHIELD] = _gear_colors().wood
		_colors[SHIELD_TRIM] = _gear_colors().steel.darkened(0.15)
	_push_colors()


## Sends the slots' colours and patterns to the shader.
func _show_sheath(state: Sheath) -> void:
	_swap_left = 0.0
	_sheath_shown = state
	_drawn = state == Sheath.RANGED
	if _skeleton:
		_apply_props()
		_push_colors()


## The draw or sheathe going from what's shown to `to`, or "" for none: the
## melee weapons' by where they hang (a two-hander or one weapon at the back
## over the shoulder, a weapon and shield the hip and shoulder, two weapons
## both hips, one the hip), the ranged weapon's over the shoulder (a bow the
## left), wands and thrown weapons none.
func _sheath_anim(from: Sheath, to: Sheath) -> String:
	var names := _prop_names()
	var main: String = names[0]
	var off: String = names[1]
	var ranged: String = names[2]
	var ranged_anim := ""
	if ranged.begins_with("Ranged_bow") or ranged.begins_with("Ranged_longbow"):
		ranged_anim = "back_left"
	elif ranged.begins_with("Ranged_") and not ranged.begins_with("Ranged_thrown"):
		ranged_anim = "back"
	if to == Sheath.RANGED:
		return "draw_" + ranged_anim if ranged_anim != "" else ""
	if from == Sheath.RANGED and to == Sheath.UNARMED:
		return "sheathe_" + ranged_anim if ranged_anim != "" else ""
	var melee := ""
	if main != "" and _sheath_place(main)[1] == "Chest":
		melee = "back"
	elif off.begins_with("Shield_"):
		melee = "shield"
	elif main != "" and off.begins_with("Off_") and not off.begins_with("Off_orb"):
		melee = "hips"
	elif main != "" or (off.begins_with("Off_") and not off.begins_with("Off_orb")):
		melee = "hip"
	if melee == "":
		return ""
	return ("draw_" if to == Sheath.MELEE else "sheathe_") + melee


## Whether the main hand holds a blade (axes, swords, daggers, polearms),
## for the sound of drawing it; maces, staves, fists and ranged weapons
## sound otherwise.
func _bladed() -> bool:
	var main := _item(Inventory.Slot.MAIN_HAND)
	return main.size() > 0 and int(main.get("class", 0)) == 2 and int(main.get("subclass", -1)) in BLADED


## The props for what's worn: [main hand, off hand, ranged], "" for none.
func _prop_names() -> Array:
	var main := _item(Inventory.Slot.MAIN_HAND)
	var off := _item(Inventory.Slot.OFF_HAND)
	var main_prop := ""
	if main.size() > 0 and int(main.get("class", 0)) == 2:
		main_prop = "Main_" + _shape(MAIN_PROPS.get(int(main.subclass), ""), main)
	var off_prop := ""
	if off.size() > 0:
		if int(off.get("class", 0)) == 2:
			off_prop = "Off_" + _shape(OFF_PROPS.get(int(off.subclass), "sword"), off)
		elif int(off.get("subclass", 0)) == Inventory.ARMOR_SUBCLASS_SHIELD:
			off_prop = _shape("shield", off)
		else:
			off_prop = "Off_" + (_lantern_shape(off) if _named(off, ["lantern", "lamp"]) else _shape("orb", off))
	if not creature_gear.is_empty():
		main_prop = "Main_" + str(creature_gear.get("main", "")) if creature_gear.get("main", "") != "" else ""
		off_prop = str(creature_gear.get("off", ""))
	var ranged := _item(Inventory.Slot.RANGED)
	var ranged_prop := ""
	if ranged.size() > 0:
		ranged_prop = RANGED_PROPS.get(int(ranged.subclass), "")
		for shape: String in RANGED_WORDS.get(ranged_prop, {}):
			if _named(ranged, RANGED_WORDS[ranged_prop][shape]):
				ranged_prop = shape
	return [main_prop, off_prop, ranged_prop]


## Shows still copies of the props in `parts` where they hang put away, and
## takes away any others.
func _show_sheathed(parts: Dictionary) -> void:
	for part: String in _sheathed.keys():
		if not parts.has(part):
			_sheathed[part].get_parent().queue_free()
			_sheathed.erase(part)
	for part: String in parts:
		if _sheathed.has(part) or not _parts.has(part):
			continue
		var place := _sheath_place(part)
		var grip: String = place[0]
		var attach := BoneAttachment3D.new()
		attach.bone_name = place[1]
		_skeleton.add_child(attach)
		var mesh := MeshInstance3D.new()
		mesh.name = part
		mesh.mesh = _parts[part][0]
		mesh.material_override = _material
		mesh.layers = Targeting.UNIT_RENDER_LAYER
		_part_graphics(part, mesh)
		attach.add_child(mesh)
		# The prop's vertices as bound to its grip bone, with that bone where
		# it hangs, seen from the body bone it hangs on.
		var skin: Skin = _parts[part][1]
		var grip_bone := _skeleton.find_bone(grip)
		var bind := Transform3D.IDENTITY
		for i in skin.get_bind_count():
			if skin.get_bind_name(i) == grip or (skin.get_bind_name(i) == "" and skin.get_bind_bone(i) == grip_bone):
				bind = skin.get_bind_pose(i)
		var body_rest := _skeleton.get_bone_global_rest(_skeleton.find_bone(place[1]))
		mesh.transform = body_rest.affine_inverse() * place[2] * bind
		_sheathed[part] = mesh


## Where a prop hangs put away, as classic wears them: [its grip bone, the
## body bone it hangs on, its grip bone's frame there (skeleton space)].
## One-handers at the hips (the main hand's on the left, for a cross draw;
## the off hand's on the right), hilts at the belt just touching the hips,
## blades down, back and out, clear of the legs as they swing; two-handed swords
## across the back, hilt over the right shoulder; other two-handers, staves
## and polearms across it head up; shields, bows, guns and crossbows on the
## back. Staves and polearms, held by the middle, hang by the middle. Sized
## from the skeleton, so it fits every race.
func _sheath_place(part: String) -> Array:
	var grip := "WeaponR"
	if part.begins_with("Off_") or part.begins_with("Ranged_bow") or part.begins_with("Ranged_longbow"):
		grip = "WeaponL"
	elif part.begins_with("Shield_"):
		grip = "ShieldL"
	var hips := _rest("Hips").origin
	var chest := _rest("Chest").origin
	var tall := hips.y / 0.96
	var legs := absf(_rest("LeftUpperLeg").origin.x) / 0.11
	var wide := absf(_rest("RightUpperArm").origin.x) / 0.28
	var weapon := _rest(grip)
	var body := "Chest"
	var at := Vector3.ZERO
	var turn := Basis.IDENTITY
	var two_hand := false
	for kind: String in TWO_HANDED_PROPS:
		if part.begins_with("Main_" + kind):
			two_hand = true
	if part.begins_with("Shield_"):
		turn = Basis(Vector3.UP, PI / 2.0)
		at = chest + Vector3(0, -0.05 * tall, 0.2 * wide)
	elif part.begins_with("Ranged_bow") or part.begins_with("Ranged_longbow"):
		turn = Basis(Vector3.BACK, 0.6) * Basis(Vector3.UP, PI / 2.0)
		at = chest + Vector3(0, 0, 0.24 * wide)
	elif part.begins_with("Ranged_"):
		turn = _aim(Vector3(-0.35, 1, 0), Vector3.BACK)
		at = chest + Vector3(0.12 * wide, -0.2 * tall, 0.22 * wide)
	elif part.begins_with("Main_sword2h"):
		turn = _aim(Vector3(-0.45, -1, 0), Vector3.BACK)
		at = chest + Vector3(0.17 * wide, 0.28 * tall, 0.2 * wide)
	elif part.begins_with("Main_staff") or part.begins_with("Main_polearm"):
		# Held by the middle, so hung by the middle, steeply across.
		turn = _aim(Vector3(0.75, 1, 0), Vector3.BACK)
		at = chest + Vector3(0, 0.02 * tall, 0.2 * wide)
	elif two_hand:
		turn = _aim(Vector3(0.4, 1, 0), Vector3.BACK)
		at = chest + Vector3(-0.12 * wide, -0.2 * tall, 0.2 * wide)
	elif part.begins_with("Off_"):
		body = "Hips"
		turn = _aim(Vector3(0.28, -1, 0.45), Vector3.RIGHT)
		at = hips + Vector3(0.2 * legs, 0.1 * tall, -0.06 * tall)
	else:
		body = "Hips"
		turn = _aim(Vector3(-0.28, -1, 0.45), Vector3.LEFT)
		at = hips + Vector3(-0.2 * legs, 0.1 * tall, -0.06 * tall)
	return [grip, body, Transform3D(turn * weapon.basis, at)]


func _rest(bone: String) -> Transform3D:
	return _skeleton.get_bone_global_rest(_skeleton.find_bone(bone))


## The turn that points a prop's length (forward, -Z, as held at rest) along
## `along` and its side (+X) toward `side`.
static func _aim(along: Vector3, side: Vector3) -> Basis:
	var d := along.normalized()
	var x := (side - d * side.dot(d)).normalized()
	var z := -d
	return Basis(x, z.cross(x), z)


func _push_colors() -> void:
	_material.set_shader_parameter("slot_colors", PackedColorArray(_colors.map(func(c: Color) -> Color: return c.srgb_to_linear())))
	_material.set_shader_parameter("slot_pattern", _patterns)


## The gear patterns as a texture array (each tile with its own mipmaps, so
## they repeat without bleeding into each other).
static func _gear_patterns() -> Texture2DArray:
	if _pattern_array:
		return _pattern_array
	var images: Array[Image] = []
	for key: String in GEAR_PATTERNS:
		var image: Image = (load("res://assets/textures/%s.png" % key) as Texture2D).get_image()
		image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		image.generate_mipmaps()
		images.append(image)
	_pattern_array = Texture2DArray.new()
	_pattern_array.create_from_images(images)
	return _pattern_array


## Clothes for an NPC by its trade (a trainer list: "paladin" in plate,
## "warrior" in mail, "priest" in robes), else plain cloth, picked by seed.
static func outfit_for(trade: String, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var gear := _gear_colors()
	var body: Color = gear.cloth[rng.randi_range(0, gear.cloth.size() - 1)]
	var legs: Color = gear.leather[rng.randi_range(0, gear.leather.size() - 1)]
	var cloth: Array = ARMOR_PATTERNS[1]
	var body_pattern: int = cloth[rng.randi_range(0, cloth.size() - 1)]
	var legs_pattern := Pattern.LEATHER
	# The trade's own (data/looks/outfits.tres): a colour and pattern picked
	# where there's a choice, legs like the chest for robes and suits.
	var trade_outfit := gear.for_trade(trade)
	if trade_outfit:
		var colors := gear.palette(trade_outfit.body_palette)
		if colors.is_empty():
			colors = trade_outfit.body_colors
		if colors.size() == 1:
			body = colors[0]
		elif colors.size() > 1:
			body = colors[rng.randi_range(0, colors.size() - 1)]
		if trade_outfit.body_darken > 0.0:
			body = body.darkened(trade_outfit.body_darken)
		var patterns := trade_outfit.body_patterns
		if patterns.size() == 1:
			body_pattern = patterns[0]
		elif patterns.size() > 1:
			body_pattern = patterns[rng.randi_range(0, patterns.size() - 1)]
		if trade_outfit.legs_like_body:
			legs = body.darkened(trade_outfit.legs_darken) if trade_outfit.legs_darken > 0.0 else body
		if trade_outfit.legs_pattern_like_body:
			legs_pattern = body_pattern
	var boots: Color = gear.leather[rng.randi_range(0, gear.leather.size() - 1)].darkened(0.2)
	return { CHEST: body, LEGS: legs, FEET: boots, HANDS: boots, WAIST: boots.darkened(0.2),
		"patterns": { CHEST: body_pattern, WRISTS: body_pattern, SHOULDERS: body_pattern, LEGS: legs_pattern,
			FEET: Pattern.LEATHER, HANDS: Pattern.LEATHER, WAIST: Pattern.TOOLED } }


func _item(slot: int) -> Dictionary:
	var stack = _equipment.get(slot)
	if not stack is Dictionary or stack.is_empty():
		return {}
	return ItemDB.get_item(int(stack.id))


## Which of a prop's shapes (PROP_SHAPES) an item is: by a word in its name,
## else the fine shape for rare and better items, else a common one picked
## for it, so the same item always looks the same.
static func _shape(family: String, item: Dictionary) -> String:
	var shapes: Dictionary = PROP_SHAPES.get(family, {})
	if shapes.is_empty():
		return family
	for shape: String in shapes.words:
		if _named(item, shapes.words[shape]):
			return shape
	if shapes.has("fine") and int(item.get("Quality", 1)) >= 3:
		return shapes.fine
	var common: Array = shapes.common
	return common[_pick(item, common.size())]


## A lantern's shape: by a word in its name (Tin, Horn, Storm, Shrine), else
## by its quality (LANTERN_BY_QUALITY).
static func _lantern_shape(item: Dictionary) -> String:
	for shape: String in LANTERN_WORDS:
		if _named(item, LANTERN_WORDS[shape]):
			return shape
	return LANTERN_BY_QUALITY[clampi(int(item.get("Quality", 1)), 0, LANTERN_BY_QUALITY.size() - 1)]


## Whether an item's name has any of these words.
static func _named(item: Dictionary, words: Array) -> bool:
	for word in str(item.get("name", "")).to_lower().replace("'", " ").replace("-", " ").split(" "):
		if word in words:
			return true
	return false


## The helm an item shows as: a word in its name (a mask, hat, cap...), else
## one of its armour type's.
static func _helm_for(item: Dictionary) -> String:
	for word: String in HELM_WORDS:
		if _named(item, [word]):
			return HELM_WORDS[word]
	var choices: Array = HELMS.get(int(item.get("subclass", 1)), HELMS[1])
	return choices[_pick(item, choices.size())]


## A stable choice of n for an item.
static func _pick(item: Dictionary, n: int) -> int:
	return absi(hash(int(item.get("entry", 0)) * 7919)) % n


func _armor_color(slot: int, bare: Color) -> Color:
	var item := _item(slot)
	if item.is_empty():
		return bare
	var color := Color()
	var named := _name_color(item)
	if named.a > 0.0:
		color = named
	else:
		var gear := _gear_colors()
		var palette: Array = Array(gear.cloth)
		match int(item.get("subclass", 0)):
			2:
				palette = Array(gear.leather)
			3:
				palette = Array(gear.mail)
			4:
				palette = Array(gear.plate)
			6:
				palette = [gear.wood, Color(0.55, 0.15, 0.12), Color(0.2, 0.28, 0.5), Color(0.5, 0.5, 0.52)]
		color = palette[_pick(item, palette.size())]
	return _by_quality(color, int(item.get("Quality", 1)))


## The pattern of what's worn in an equipment slot, or `bare` with nothing
## there: by the item's armour type, a word in its name, else one picked for
## it (_pick, so the same item always looks the same).
func _armor_pattern(slot: int, bare: int) -> int:
	var item := _item(slot)
	if item.is_empty():
		return bare
	for word in str(item.get("name", "")).to_lower().replace("'", " ").replace("-", " ").split(" "):
		if NAME_PATTERNS.has(word):
			return NAME_PATTERNS[word]
	var choices: Array = ARMOR_PATTERNS.get(int(item.get("subclass", 0)), ARMOR_PATTERNS[1])
	return choices[_pick(item, choices.size())]


func _name_color(item: Dictionary) -> Color:
	for word in str(item.get("name", "")).to_lower().replace("'", " ").split(" "):
		if _gear_colors().name_colors.has(word):
			return _gear_colors().name_colors[word]
	return Color(0, 0, 0, 0)


## The gear's colours (data/looks/outfits.tres).
static func _gear_colors() -> OutfitLooks:
	return CharacterLooks.outfits()


static func _by_quality(color: Color, quality: int) -> Color:
	if quality == 0:
		return color.lerp(Color(0.52, 0.5, 0.46), 0.35)
	if quality >= 3:
		return color.lightened(0.1)
	return color


func _blade_color(item: Dictionary) -> Color:
	var subclass := int(item.get("subclass", 0))
	if subclass in [10, 19, 20]:
		# Staves and wands: a gem or a carved head.
		var gems := [Color(0.3, 0.6, 0.9), Color(0.8, 0.3, 0.2), Color(0.5, 0.85, 0.4), Color(0.75, 0.5, 0.9), _gear_colors().wood.lightened(0.2)]
		return gems[_pick(item, gems.size())]
	var named := _name_color(item)
	if named.a > 0.0 and int(item.get("Quality", 1)) >= 2:
		return _gear_colors().steel.lerp(named, 0.4)
	return _by_quality(_gear_colors().steel, int(item.get("Quality", 1)))


func _handle_color(item: Dictionary) -> Color:
	return [_gear_colors().wood, Color(0.3, 0.2, 0.12), Color(0.2, 0.16, 0.14)][_pick(item, 3)]


## A tint over the whole model: the corpse's grey, or none.
func set_corpse(on: bool) -> void:
	_material.set_shader_parameter("tint", Color(0.3, 0.28, 0.28, 0.7) if on else Color(0, 0, 0, 0))


func set_flash(on: bool) -> void:
	_material.set_shader_parameter("flash", 1.0 if on else 0.0)

# ---------------------------------------------------------------- animation

## Drives the animations from a player unit (the player or a playerbot).
func attach(unit: PlayerUnit) -> void:
	_unit = unit
	_profile = unit.profile
	_caster = unit.get_node_or_null("SpellCaster")
	_follow(unit, unit.combatant)
	# As the unit's weapons are, without drawing or sheathing them.
	_sheath_instant = true
	sheath_state = unit.sheath_state
	_sheath_instant = false
	if _caster:
		_caster.spell_finished.connect(_on_spell)


## Drives the animations from a creature (Human brigands and the like).
func attach_creature(creature: CharacterBody3D, c: Combatant) -> void:
	_follow(creature, c)


func _follow(body: CharacterBody3D, c: Combatant) -> void:
	_body = body
	_combatant = c
	c.shot.connect(_on_shot)
	c.swung.connect(func(_target: Combatant) -> void: _attack(false))
	c.off_hand_swung.connect(func(_target: Combatant) -> void: _attack(true))
	c.took_damage.connect(func(_amount: int, _source: Combatant, _crit: bool) -> void: _upper("hit_2h" if _two_handed() else "hit", true))
	c.avoided.connect(_on_avoided)
	c.blocked_attack.connect(func(_attacker: Combatant) -> void: _upper("block"))
	c.died.connect(_on_died)


## Stops or restarts animating (far units hold their pose).
func set_animating(on: bool) -> void:
	if _tree:
		_tree.active = on
	for springs in _springs:
		springs.active = on
	set_process(on)
	_set_skeleton_running()


## Weapons, hair and beards cast no shadow at Normal character shadows (each is
## its own draw); none at Off, all at Full. Every part is drawn as far as the
## body is (the Draw Distance).
func _part_graphics(part: String, mesh: MeshInstance3D) -> void:
	var small := part.begins_with("Main_") or part.begins_with("Off_") or part.begins_with("Ranged_") \
		or part.begins_with("Hair") or part.begins_with("Beard") or part.begins_with("Mane")
	var casts := character_shadows == "Full" or (character_shadows == "Normal" and not small)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Whether this model's cloak swings (Cloak Physics); otherwise it hangs still.
func _cape_moves() -> bool:
	return cloak_physics == "Everyone" or (cloak_physics == "Player Only" and _unit is Player)


## The graphics options changed (set_graphics).
## Its colours worked out again (ContentWatch, when a RaceLook or the
## outfits' colours are saved).
func refresh_looks() -> void:
	if _skeleton:
		_apply_appearance()
		_apply_equipment()


func refresh_graphics() -> void:
	for part: String in _shown:
		_part_graphics(part, _shown[part])
	if _skeleton:
		_cape_springs(_shown.has("Cloak") and _cape_moves())


## The cape swings: spring simulations on the cape's three chains of bones
## (CAPE_CHAINS: its left edge, middle and right edge, five bones each, built
## for it) while a cloak is worn, held off the body and legs by capsules on
## their bones (CAPE_COLLIDERS). Each chain is its own simulation with its own
## flutter, so the cloth between them ripples and folds; it trails when
## running, sways on turning and lifts when the legs kick back.
func _cape_springs(on: bool) -> void:
	_make_cape_springs(on)
	_set_skeleton_running()


## A skeleton runs every frame on its own only for its modifiers, the cape's
## springs: without a moving cape it only follows the animation, which doesn't
## need it. With hundreds of characters about, most of them far, that's a
## millisecond a frame.
func _set_skeleton_running() -> void:
	if _skeleton:
		_skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_IDLE if is_processing() and not _springs.is_empty() \
			else Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL


func _make_cape_springs(on: bool) -> void:
	if not on:
		for springs in _springs:
			springs.queue_free()
		_springs.clear()
		return
	if not _springs.is_empty() or _skeleton.find_bone("CapeC1") < 0:
		return
	for chain: String in CAPE_CHAINS:
		var springs := SpringBoneSimulator3D.new()
		springs.name = "CapeSprings" + chain
		_skeleton.add_child(springs)
		springs.setting_count = 1
		springs.set_root_bone_name(0, "Cape%s1" % chain)
		springs.set_end_bone_name(0, "Cape%s%d" % [chain, CAPE_BONES])
		springs.set_extend_end_bone(0, true)
		springs.set_end_bone_length(0, 0.1)
		springs.set_radius(0, CAPE_JOINT_RADIUS)
		springs.set_enable_all_child_collisions(0, true)
		var width := _skeleton_width()
		for collider: Array in CAPE_COLLIDERS:
			var capsule := _cape_collider(collider, width)
			if capsule:
				springs.add_child(capsule)
		# Simulated in the character's own space, every drawn frame like its
		# animation: its movement and turning reach the cape only as the
		# smoothed wind of _update_cape (the steps of physics movement would
		# shake it).
		springs.set_center_from(0, SpringBoneSimulator3D.CENTER_FROM_NODE)
		springs.set_center_node(0, springs.get_path_to(self))
		springs.active = is_processing()
		_springs.append(springs)
	_set_cape_springs()
	_cape_wind = Vector3.ZERO
	_last_yaw = global_rotation.y


## How wide this model's body is against the Human's, from its shoulders.
func _skeleton_width() -> float:
	var right := _skeleton.find_bone("RightUpperArm")
	var left := _skeleton.find_bone("LeftUpperArm")
	if right < 0 or left < 0:
		return 1.0
	var span := _skeleton.get_bone_global_rest(right).origin.distance_to(_skeleton.get_bone_global_rest(left).origin)
	return span / HUMAN_SHOULDERS


## A CAPE_COLLIDERS capsule on its bone: placed in the skeleton's rest pose
## between the bone and the next, then held in the bone's own space so it
## follows the animation.
func _cape_collider(collider: Array, width: float) -> SpringBoneCollisionCapsule3D:
	var bone := _skeleton.find_bone(collider[0])
	var next := _skeleton.find_bone(collider[1])
	if bone < 0 or next < 0:
		return null
	var rest := _skeleton.get_bone_global_rest(bone)
	var from := rest.origin
	var to := _skeleton.get_bone_global_rest(next).origin
	var middle := from.lerp(to, collider[2])
	var axis := Vector3.RIGHT if collider[5] == "across" else (to - from).normalized()
	# A capsule lies along its own Y.
	var up := axis
	var side := up.cross(Vector3.BACK)
	if side.length() < 0.01:
		side = up.cross(Vector3.UP)
	side = side.normalized()
	var placed := Transform3D(Basis(side, up, side.cross(up)), middle)
	var local := rest.affine_inverse() * placed
	var capsule := SpringBoneCollisionCapsule3D.new()
	capsule.bone_name = collider[0]
	var scale := width if collider[5] == "across" else 1.0
	capsule.radius = collider[3] * width
	capsule.height = 2.0 * collider[4] * scale
	capsule.position_offset = local.origin
	capsule.rotation_offset = local.basis.get_rotation_quaternion()
	return capsule


## The springs' stiffness, drag and weight.
func _set_cape_springs() -> void:
	_cape_set = Vector3(CAPE_STIFFNESS, CAPE_DRAG, CAPE_WEIGHT)
	for springs in _springs:
		springs.set_stiffness(0, CAPE_STIFFNESS)
		springs.set_drag(0, CAPE_DRAG)
		springs.set_gravity(0, CAPE_WEIGHT)


## The wind on the cape from moving and turning, smoothed: it blows back
## against the way the character goes and sideways as it turns.
func _update_cape(delta: float) -> void:
	if _springs.is_empty() or not _body or delta <= 0.0:
		return
	# Changed on the Tuning tab.
	if _cape_set != Vector3(CAPE_STIFFNESS, CAPE_DRAG, CAPE_WEIGHT):
		_set_cape_springs()
	var yaw := global_rotation.y
	var turn := angle_difference(_last_yaw, yaw) / delta
	_last_yaw = yaw
	var local := global_basis.orthonormalized().inverse() * _body.velocity
	var wind := Vector3(local.x, 0.0, local.z) * -CAPE_WIND + Vector3(turn * CAPE_TURN_WIND, 0.0, 0.0)
	# Never forward (the model faces -Z): backing up, a cloak just hangs; blown
	# forward, its edges wrapped round the hips and through the legs.
	wind.z = maxf(wind.z, 0.0)
	_cape_wind = _cape_wind.lerp(wind, 1.0 - exp(-CAPE_WIND_SMOOTHING * delta))
	# Flapping: gusts rising and falling on top of the wind, mostly up and
	# down with a little side to side and back, at frequencies that don't
	# line up (so it never looks mechanical), as strong as the wind is, so
	# it billows running, ripples walking and stops standing still. Each
	# chain is a little out of step with the next, so waves run across it.
	_flutter_time += delta * TAU * CAPE_FLUTTER_RATE
	var gust := _cape_wind.length() * CAPE_FLUTTER
	for i in _springs.size():
		var t := _flutter_time + i * CAPE_PHASE_STEP
		var flutter := Vector3(sin(t * 0.63 + 1.0) * 0.4, sin(t), sin(t * 1.37 + 2.0) * 0.3) * gust
		_springs[i].external_force = _cape_wind + flutter


func _process(delta: float) -> void:
	if _body:
		_update_unit(delta)
	# A draw's or sheathe's weapon reaching the hand.
	if _swap_left > 0.0:
		_swap_left -= delta
		if _swap_left <= 0.0:
			_show_sheath(sheath_state)
	_advance(delta)



var _fade := 1.0


## Fading out at the Draw Distance: 1 drawn, 0 gone (the shader's dither).
func set_fade(amount: float) -> void:
	if amount != _fade:
		_fade = amount
		_material.set_shader_parameter("fade", amount)


## Plays the animations on: every frame for everything drawn (the Draw
## Distance keeps crowds small), and every OFF_SCREEN_STEP out of view (each
## step covering the time since the last). The player's always runs.
func _advance(delta: float) -> void:
	_anim_time += delta
	var interval := 0.0
	var camera := get_viewport().get_camera_3d()
	if camera and not _unit is Player:
		var at := global_position
		var distance := camera.global_position.distance_to(at)
		if not camera.is_position_in_frustum(at + Vector3.UP) and distance > 3.0:
			interval = OFF_SCREEN_STEP
	if _anim_time >= interval:
		_tree.advance(_anim_time)
		_anim_time = 0.0


func _update_unit(delta: float) -> void:
	_gear_check -= delta
	if _gear_check <= 0.0 and _profile:
		_gear_check = GEAR_CHECK
		# Enchants too, so a new one shows (Enchanting).
		var key := hash(_profile.equipment.values().map(func(s: Dictionary) -> int: return int(s.get("id", 0)) * 100000 + int(s.get("enchant", 0))))
		if key != _gear_key:
			_gear_key = key
			show_equipment(_profile.equipment)
	# Weapons in hand or put away: a player's or bot's by classic's rules
	# (PlayerUnit.update_sheath); anyone else's in hand, the ranged one while
	# shooting.
	if _unit:
		_unit.update_sheath(delta)
		_sheath_instant = _unit.sheath_quietly
		sheath_state = _unit.sheath_state
		_sheath_instant = false
		_unit.sheath_quietly = false
	else:
		sheath_state = Sheath.RANGED if _combatant.shoot_target != null else Sheath.MELEE
	_update_loco(delta)
	_update_glow()
	_update_weapon_glow(delta)
	_update_cape(delta)
	_update_lantern(delta)


## Glowing cubes at the hands while casting, in the spell's school colour.
func _update_glow() -> void:
	var spell: Dictionary = {}
	if _caster:
		spell = _caster.casting
	elif _combatant.is_casting:
		var ai = _body.get("ai")
		if ai:
			spell = ai.casting
	if spell.is_empty() or not _combatant.is_alive():
		for glow in _glows:
			glow.emitting = false
		if _hands_lit:
			_hands_lit = false
			_material.set_shader_parameter("hand_glow", Color(0, 0, 0, 0))
		return
	_cast_school = int(spell.get("School", 0))
	if _glows.is_empty():
		for hand in ["RightHand", "LeftHand"]:
			var attach := BoneAttachment3D.new()
			attach.bone_name = hand
			_skeleton.add_child(attach)
			# The hand's middle, down the bone from the wrist.
			var glow := Vfx.hand_glow(attach, 0.07)
			glow.position = Vector3(0, 0.08, 0)
			_glows.append(glow)
	var color := Vfx.school_color(_cast_school)
	var near := Vfx.near(self, global_position)
	for glow in _glows:
		glow.color = color
		glow.emitting = near
	_glow_time += get_process_delta_time()
	var strength := lerpf(GLOW_LOW, GLOW_HIGH, 0.5 + 0.5 * sin(_glow_time * GLOW_PULSE))
	_hands_lit = true
	_material.set_shader_parameter("hand_glow", Color(color.srgb_to_linear(), strength))


func _update_loco(delta: float) -> void:
	var c := _combatant
	if not c.is_alive():
		_set_loco("dead")
		return
	_dead = false
	var velocity := _body.velocity
	var local := global_transform.basis.orthonormalized().inverse() * velocity
	var forward := -local.z
	var side := local.x
	var speed := Vector2(velocity.x, velocity.z).length()
	var on_floor := _body.is_on_floor() or (_unit != null and _unit.flying)
	_airborne = 0.0 if on_floor else _airborne + delta
	var sitting := _unit != null and _unit.sitting
	if sitting != _was_sitting:
		_was_sitting = sitting
		_full("sit_down" if sitting else "stand_up")
	# A creature's spell going off.
	if not _unit:
		if _was_casting and not c.is_casting and c.is_alive():
			_upper("cast_release")
			Vfx.release(_body, _cast_school)
		_was_casting = c.is_casting
	if speed > 0.3 or not on_floor:
		_dancing = false
	var scale := 1.0
	var state := "idle"
	if c.is_stunned():
		state = "stunned"
	elif _airborne > 0.3:
		state = "fall"
	elif sitting:
		state = "sit"
	elif speed > 0.3:
		if forward >= absf(side) * 0.7:
			state = "walk" if speed < 4.0 else "run"
			scale = speed / (WALK_SPEED if speed < 4.0 else RUN_SPEED)
		elif forward < 0.0 and -forward >= absf(side) * 0.7:
			state = "backpedal"
			scale = speed / 3.2
		else:
			state = "strafe_left" if side < 0.0 else "strafe_right"
			scale = speed / RUN_SPEED
	elif _caster and not _caster.casting.is_empty():
		state = "channel" if _caster.channeling else "cast"
	elif not _unit and c.is_casting:
		state = "cast"
	elif _dancing:
		state = "dance"
	elif _drawn:
		var shots := str(RANGED_SHOTS.get(int(_item(Inventory.Slot.RANGED).get("subclass", 0)), ""))
		state = "aim_bow" if shots == "shoot_bow" else "aim_gun" if shots == "shoot_gun" else "ready"
	elif c.is_in_combat() or c.attack_target:
		state = "ready_2h" if _two_handed() else "ready"
	_tree.set("parameters/speed/scale", clampf(scale, 0.3, 2.5))
	_set_loco(state)


## Poses a model with no unit (an NPC): "sit" sits down (a sleeping peon),
## "idle" stands, "walk" walks in place while its NPC moves it (an escort).
func pose(state: String) -> void:
	if _body:
		return
	if state == "sit" and _loco != "sit":
		_full("sit_down")
	elif state != "sit" and _loco == "sit":
		_full("stand_up")
	_set_loco(state)


func _set_loco(state: String) -> void:
	if state == _loco:
		return
	# Leaving the ground with a jump, and landing.
	if state == "fall" and _loco != "fall" and _body and _body.velocity.y > 0.0:
		_full("jump")
	if _loco == "fall" and state != "fall":
		_full("land")
	_loco = state
	_tree.set("parameters/loco/transition_request", state)


func _upper(anim: String, only_if_free := false) -> void:
	if only_if_free and _tree.get("parameters/upper/active"):
		return
	if _loco in ["dead", "sit", "stunned"]:
		return
	_tree.set("parameters/upper_pick/transition_request", anim)
	_tree.set("parameters/upper/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func _full(anim: String) -> void:
	_tree.set("parameters/full_pick/transition_request", anim)
	_tree.set("parameters/full/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func _attack(off_hand: bool) -> void:
	if off_hand:
		_upper("attack_off")
		return
	var main := _item(Inventory.Slot.MAIN_HAND)
	_swing += 1
	if _two_handed():
		_upper("attack_2h" if _swing % 2 == 0 else "attack_2h_b")
	elif not creature_gear.is_empty():
		_upper("punch" if creature_gear.get("main", "") == "" else "attack_1h" if _swing % 2 == 0 else "attack_1h_b")
	elif main.is_empty():
		_upper("punch")
	else:
		_upper("attack_1h" if _swing % 2 == 0 else "attack_1h_b")


## Holding a two-handed weapon (not while its ranged weapon is out): it's
## held in both hands in a fight.
func _two_handed() -> bool:
	if _sheath_shown != Sheath.MELEE:
		return false
	if not creature_gear.is_empty():
		return str(creature_gear.get("main", "")) in TWO_HANDED_PROPS
	return int(_item(Inventory.Slot.MAIN_HAND).get("InventoryType", 0)) == Inventory.INVTYPE_TWO_HAND


## A shot with the ranged weapon.
func _on_shot(_target: Combatant) -> void:
	var anim: String = RANGED_SHOTS.get(int(_item(Inventory.Slot.RANGED).get("subclass", 0)), "shoot_wand")
	_upper(anim)


func _on_avoided(text: String, _source: Combatant) -> void:
	match text.to_lower():
		"parry":
			_upper("parry_2h" if _two_handed() else "parry")
		"block":
			_upper("block")
		"dodge":
			_upper("dodge")


func _on_spell(spell: Dictionary) -> void:
	# Melee abilities swing the weapon; other spells are thrown from the hands.
	if int(spell.get("DmgClass", 0)) == 2:
		_attack(false)
	elif not _caster.channeling:
		_upper("cast_release")
		Vfx.release(_body, int(spell.get("School", 0)))


func _on_died() -> void:
	_full("death")
	_set_loco("dead")


## Shows the unit as already dead (a corpse restored from a save).
func show_dead() -> void:
	_set_loco("dead")


## Plays an emote ("wave", "dance"...) if there's an animation for it.
func emote(command: String) -> void:
	var anim: String = EMOTES.get(command, "")
	if anim == "dance":
		_dancing = true
	elif anim != "":
		_full(anim)
