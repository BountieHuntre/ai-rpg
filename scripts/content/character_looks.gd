@tool
class_name CharacterLooks
extends RefCounted
## Reads the races' looks (data/looks/<race>.tres, RaceLook) and the outfits'
## colours (data/looks/outfits.tres, OutfitLooks) once. ContentWatch calls
## reload_file when one is saved.

const DIR := "res://data/looks/"
const OUTFITS_PATH := "res://data/looks/outfits.tres"

static var _races: Dictionary = {}
static var _race_paths: Dictionary = {}
static var _outfits: OutfitLooks
static var _loaded := false


## A race's look; races without a file take the Human's. A mod race's
## (MOD_PREFIX and its number) is its model's with the mod's colours.
static func race(name: String) -> RaceLook:
	_load()
	if not _races.has(name) and name.begins_with(MOD_PREFIX):
		_races[name] = _mod_race_look(int(name.trim_prefix(MOD_PREFIX)))
	return _races.get(name, _races.get("human"))


## Mod races' looks' names: this and the race's number.
const MOD_PREFIX := "mod_race_"


## A mod race's look (its race file's "look": skins, hair_colors, eye_color,
## glowing_eyes, tusk_color, paint as "#rrggbb" colours or lists of them;
## feature_title, feature_names, marks_title, marks_names), over its model's.
static func _mod_race_look(id: int) -> RaceLook:
	var def: Dictionary = ClassicData.mod_races.get(id, {})
	var base: RaceLook = _races.get(HumanoidModel.model_race(id), _races.get("human"))
	var look: RaceLook = base.duplicate()
	look.race = MOD_PREFIX + str(id)
	var fields: Variant = def.get("look", {})
	if not fields is Dictionary:
		return look
	for field in ["skins", "hair_colors"]:
		if fields.get(field) is Array:
			var colors := PackedColorArray()
			for value: Variant in fields[field]:
				colors.append(Color.from_string(str(value), Color.MAGENTA))
			look.set(field, colors)
	for field in ["eye_color", "tusk_color", "paint"]:
		if fields.has(field):
			look.set(field, Color.from_string(str(fields[field]), look.get(field)))
	if fields.has("glowing_eyes"):
		look.glowing_eyes = bool(fields.glowing_eyes)
	for field in ["feature_title", "marks_title"]:
		if fields.has(field):
			look.set(field, str(fields[field]))
	for field in ["feature_names", "marks_names"]:
		if fields.get(field) is Array:
			look.set(field, PackedStringArray(fields[field]))
	return look


## Whether a race has a file of its own.
static func has_race(name: String) -> bool:
	_load()
	return _races.has(name)


static func outfits() -> OutfitLooks:
	_load()
	return _outfits


## Reads one file again from disk (or all of them).
static func reload_file(path := "") -> void:
	if path == "" or not _loaded:
		_loaded = false
		_load(true)
		return
	var resource := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	if resource is OutfitLooks:
		_outfits = resource
	elif resource is RaceLook:
		for name: String in _race_paths.keys():
			if _race_paths[name] == path:
				_races.erase(name)
				_race_paths.erase(name)
		_races[(resource as RaceLook).race] = resource
		_race_paths[(resource as RaceLook).race] = path


static func _load(fresh := false) -> void:
	if _loaded:
		return
	_loaded = true
	_races.clear()
	_race_paths.clear()
	var mode := ResourceLoader.CACHE_MODE_IGNORE if fresh else ResourceLoader.CACHE_MODE_REUSE
	for file in ResourceLoader.list_directory(DIR):
		if not file.ends_with(".tres"):
			continue
		var resource := ResourceLoader.load(DIR + file, "", mode)
		if resource is OutfitLooks:
			_outfits = resource
		elif resource is RaceLook:
			_races[(resource as RaceLook).race] = resource
			_race_paths[(resource as RaceLook).race] = DIR + file
