class_name Mods
extends RefCounted
## Content mods (docs/MODDING.md): a folder, or a zip of one, holding a
## mod.json and data laid out as the game's own: `data/...` patches over the
## game's JSON at the same paths, `classes/`, `races/`, `looks/`, `zones/` and
## `icons/`. Packs hands over the turned-on mods (`--mod=`) at start; every
## data loader reads through `read_json`, which lays the mods' patches over
## the game's file in load order (requirements first).
##
## Mods name their content (`"@flame_blade"`, or `"@other_mod:name"` for a
## mod it requires) wherever the game's files have a number, and each name
## gets a number for this run of the game: from NUMBERS_FROM up, skipping the
## numbers the game's own data uses and those other mods took; classes and
## races from their own small ranges (their masks are bits). Numbers aren't
## kept from run to run, so saves hold mod content by name (`name_of`,
## `number_of`), and turning a mod off frees its numbers.

const MOD_FILE := "mod.json"
## A file's keys and values naming a thing by number, which define a name.
const DEFINING_KEYS := ["id", "Id", "entry", "Entry"]
## The game's own files whose numbers mods' names never take.
const GAME_FILES := ["data/classic/items.json", "data/items.json", "data/classic/creatures.json",
	"data/classic/quests.json", "data/own_quests.json", "data/classic/gameobjects.json", "data/classic/spells.json",
	"data/classic/loot_tables.json", "data/classic/vendors.json", "data/classic/professions.json"]
const GAME_DIRS := ["data/classes", "data/designs", "data/designs/professions"]

## The first number mods' names take (spells, items, creatures, quests,
## talents and everything else but classes and races).
static var NUMBERS_FROM := 2000000
## Mod classes' numbers: from here to MOST_NUMBER (classic's are 1-11, the
## Gravecaller's 12, the Lanternbearer's 13).
static var CLASS_NUMBERS_FROM := 14
## Mod races' numbers: from here to MOST_NUMBER (classic's are 1-8).
static var RACE_NUMBERS_FROM := 9
## The highest class or race number (their masks are 64-bit).
static var MOST_NUMBER := 62

## The content mods loaded, in load order: { id, name, version, author,
## description, game, requires, source, root, zip, files }.
static var mods: Array[Dictionary] = []
## Problems found: shown by the `mods` command and in mods.log.
static var warnings: Array[String] = []
## Mod files parsed and resolved, by "mod id|path".
static var _parsed: Dictionary = {}
## "mod:name" -> number and back, for this run.
static var _numbers: Dictionary = {}
static var _names: Dictionary = {}
## Classes' and races' numbers back to their names (their ranges overlap).
static var _class_names: Dictionary = {}
static var _race_names: Dictionary = {}
static var _assigned := false
## Which mod set each value of each file, to name two setting one.
static var _set_by: Dictionary = {}


## Takes the `--mod=` sources (folders or zips) in the order given. Returns
## those that aren't content mods (file-replacement packs), for Packs.
static func setup(sources: Array) -> Array:
	mods.clear()
	warnings.clear()
	_parsed.clear()
	_numbers.clear()
	_names.clear()
	_class_names.clear()
	_race_names.clear()
	_set_by.clear()
	_assigned = false
	var found: Array[Dictionary] = []
	var packs := []
	for source: String in sources:
		var mod := _open(source)
		if mod.is_empty():
			packs.append(source)
		elif mod.has("error"):
			warnings.append(mod.error)
		elif found.any(func(m: Dictionary) -> bool: return m.id == mod.id):
			warnings.append("%s: another mod already has the id \"%s\"; left out" % [source.get_file(), mod.id])
		else:
			found.append(mod)
	mods = _ordered(found)
	return packs


## A mod's mod.json and files, {} when the source isn't a content mod, or
## { error } when it's broken.
static func _open(source: String) -> Dictionary:
	var mod := { "source": source, "zip": null, "root": "", "files": PackedStringArray() }
	if DirAccess.dir_exists_absolute(source):
		if not FileAccess.file_exists(source.path_join(MOD_FILE)):
			return {}
		mod.root = source
		mod.files = _files_under(source, "")
	elif source.get_extension().to_lower() == "zip" and FileAccess.file_exists(source):
		var zip := ZIPReader.new()
		if zip.open(source) != OK:
			return { "error": "%s: not a readable zip" % source.get_file() }
		# mod.json at the top, or in one folder at the top.
		var top := ""
		var has := false
		for file in zip.get_files():
			if file.get_file() == MOD_FILE and file.count("/") <= 1 and (not has or file.length() < (top + MOD_FILE).length()):
				top = file.trim_suffix(MOD_FILE)
				has = true
		if not has:
			zip.close()
			return {}
		mod.zip = zip
		mod.root = top
		for file in zip.get_files():
			if file.begins_with(top) and not file.ends_with("/"):
				mod.files.append(file.trim_prefix(top))
	else:
		return {}
	var info: Variant = _parse(_bytes(mod, MOD_FILE).get_string_from_utf8(), source.get_file() + "/" + MOD_FILE)
	if not info is Dictionary or str(info.get("id", "")) == "":
		return { "error": "%s: its mod.json has no id" % source.get_file() }
	var id := str(info.id)
	if not id.is_valid_identifier():
		return { "error": "%s: its id \"%s\" must be letters, digits and _ only" % [source.get_file(), id] }
	mod.merge({ "id": id, "name": str(info.get("name", id)), "version": str(info.get("version", "")),
		"author": str(info.get("author", "")), "description": str(info.get("description", "")),
		"game": str(info.get("game", "")), "requires": Array(info.get("requires", [])).map(func(r: Variant) -> String: return str(r)) })
	return mod


static func _files_under(root: String, sub: String) -> PackedStringArray:
	var out := PackedStringArray()
	var here := root.path_join(sub)
	for file in DirAccess.get_files_at(here):
		out.append(sub.path_join(file) if sub != "" else file)
	for folder in DirAccess.get_directories_at(here):
		out.append_array(_files_under(root, sub.path_join(folder) if sub != "" else folder))
	return out


## Requirements first, else the order given; a mod whose requirement isn't
## on is left out. Mods made for a newer game are warned about.
static func _ordered(found: Array[Dictionary]) -> Array[Dictionary]:
	var by_id := {}
	for mod in found:
		by_id[mod.id] = mod
	var out: Array[Dictionary] = []
	var left := found.duplicate()
	# Leave out mods needing ones that aren't here (and those needing them).
	var changed := true
	while changed:
		changed = false
		for mod: Dictionary in left.duplicate():
			for need: String in mod.requires:
				if not by_id.has(need):
					warnings.append("%s needs the mod \"%s\", which isn't on; left out" % [mod.name, need])
					left.erase(mod)
					by_id.erase(mod.id)
					changed = true
					break
	while not left.is_empty():
		var moved := false
		for mod: Dictionary in left:
			if mod.requires.all(func(need: String) -> bool: return out.any(func(m: Dictionary) -> bool: return m.id == need)):
				out.append(mod)
				left.erase(mod)
				moved = true
				break
		if not moved:
			for mod: Dictionary in left:
				warnings.append("%s: its requirements go round in a circle; left out" % mod.name)
			break
	var game := str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
	for mod in out:
		if mod.game != "" and _newer(mod.game, game):
			warnings.append("%s was made for version %s, newer than this game (%s)" % [mod.name, mod.game, game])
	return out


static func _newer(a: String, b: String) -> bool:
	var pa := a.split(".")
	var pb := b.split(".")
	for i in maxi(pa.size(), pb.size()):
		var x := pa[i].to_int() if i < pa.size() else 0
		var y := pb[i].to_int() if i < pb.size() else 0
		if x != y:
			return x > y
	return false


## Whether a mod is on (loaded).
static func is_on(id: String) -> bool:
	return mods.any(func(m: Dictionary) -> bool: return m.id == id)


## A mod's name for players, by its id (the id when it isn't on).
static func title_of(id: String) -> String:
	for mod in mods:
		if mod.id == id:
			return mod.name
	return id.capitalize()


# Files.

static func _bytes(mod: Dictionary, rel: String) -> PackedByteArray:
	if mod.zip != null:
		return (mod.zip as ZIPReader).read_file(mod.root + rel)
	return FileAccess.get_file_as_bytes(str(mod.root).path_join(rel))


static func _rel(path: String) -> String:
	return path.trim_prefix("res://")


## The last mod's copy of a file (raw bytes), or an empty array.
static func file(path: String) -> PackedByteArray:
	var rel := _rel(path)
	for i in range(mods.size() - 1, -1, -1):
		if rel in mods[i].files:
			return _bytes(mods[i], rel)
	return PackedByteArray()


## Every mod's files in a folder ("classes", "zones"...), as [mod id, path],
## in load order.
static func files_in(folder: String, extension := "json") -> Array:
	var out := []
	for mod in mods:
		for rel: String in mod.files:
			if rel.get_base_dir() == folder and rel.get_extension().to_lower() == extension:
				out.append([mod.id, rel])
	return out


## A mod's JSON file, parsed and with its names turned into numbers.
static func json_of(mod_id: String, rel: String) -> Variant:
	var key := mod_id + "|" + rel
	if not _parsed.has(key):
		_assign_numbers()
		for mod in mods:
			if mod.id == mod_id:
				var data: Variant = _resolve(_raw(mod, rel), mod_id, rel)
				# A class's spells copy with "like" too, from its own file or
				# the game's classes' designs (looks and races read their
				# "like" themselves).
				if rel.get_base_dir() == "classes" and data is Dictionary and data.get("design") is Dictionary:
					data.design = _likes(data.design, [data.design] + _game_designs(), mod_id, rel)
				_parsed[key] = data
	return _parsed.get(key, null)


## The game's class designs (data/designs/*.json), read once: where a mod
## class's ranks find the spells they're "like".
static func _game_designs() -> Array:
	if not _parsed.has("game designs"):
		var designs := []
		for name in DirAccess.get_files_at("res://data/designs"):
			if name.get_extension() == "json" and name != "names.json":
				designs.append(JSON.parse_string(FileAccess.get_file_as_string("res://data/designs/" + name)))
		_parsed["game designs"] = designs
	return _parsed["game designs"]


## A spell of the game's spell data (data/classic/spells.json, read once) as
## a design rank, or null. Loaded by path, as this script is in the boot pack.
static func _game_spell_design(id: int) -> Variant:
	if not _parsed.has("game spells"):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/classic/spells.json"))
		_parsed["game spells"] = data.get("spells", {}) if data is Dictionary else {}
	var row: Variant = (_parsed["game spells"] as Dictionary).get(str(id))
	if not row is Dictionary:
		return null
	return load("res://scripts/spells/spell_designs.gd").encode(row)


## A mod file parsed as written (read once).
static func _raw(mod: Dictionary, rel: String) -> Variant:
	var key: String = "raw|" + mod.id + "|" + rel
	if not _parsed.has(key):
		_parsed[key] = _parse(_bytes(mod, rel).get_string_from_utf8(), "%s: %s" % [mod.name, rel])
	return _parsed[key]


static func _parse(text: String, what: String) -> Variant:
	var json := JSON.new()
	if json.parse(text) != OK:
		warnings.append("%s: %s (line %d)" % [what, json.get_error_message(), json.get_error_line()])
		return null
	return json.data


## The game's JSON file with every mod's patch laid over it, in load order:
## objects merge key by key (null deletes), arrays of objects with an id or
## a name merge element by element (new ones added), other arrays and values
## are replaced. Without mods, the game's file as it is.
static func read_json(path: String) -> Variant:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return patched(path, data)


## A value read from the game's file, with the mods' patches at its path.
static func patched(path: String, data: Variant) -> Variant:
	var rel := _rel(path)
	for mod in mods:
		if not rel in mod.files:
			continue
		var patch: Variant = json_of(mod.id, rel)
		if patch == null:
			continue
		data = _merge(data, patch, mod.id, rel, "") if data != null else _copy(patch)
		data = _likes(data, data, mod.id, rel)
	return data


## Entries written with `"like": <key or id>` start as a copy of that entry
## (a sibling key, an element of the same array with that id, else any
## object in the file with that id), with what they give laid over it; the
## copy's own key or id fields that named the original name the new entry.
static func _likes(value: Variant, root: Variant, mod_id: String, rel: String, own_key := "") -> Variant:
	if value is Dictionary:
		for key: Variant in value.keys():
			var element: Variant = value[key]
			if element is Dictionary and element.has("like"):
				value[key] = _like(element, value.get(_key(element.like)), root, mod_id, rel, str(key))
			value[key] = _likes(value[key], root, mod_id, rel, str(key))
	elif value is Array:
		for i in (value as Array).size():
			var element: Variant = value[i]
			if element is Dictionary and element.has("like"):
				var sibling: Variant = null
				for other: Variant in value:
					if other is Dictionary and other.has("id") and _key(other.id) == _key(element.like):
						sibling = other
				value[i] = _like(element, sibling, root, mod_id, rel, "")
			value[i] = _likes(value[i], root, mod_id, rel)
	return value


static func _like(entry: Dictionary, source: Variant, root: Variant, mod_id: String, rel: String, own_key: String) -> Dictionary:
	var like := _key(entry.like)
	if not source is Dictionary:
		source = _find_id(root, like)
	# A class's spell may copy any spell of the game's data (a creature's, or
	# one of classic's spells no class teaches now), read as its design.
	if not source is Dictionary and rel.get_base_dir() == "classes" and like.is_valid_int():
		source = _game_spell_design(int(like))
	if not source is Dictionary:
		var who := own_key if own_key != "" else _key(entry.get("id", "an entry"))
		if who.is_valid_int() and name_of(int(who)) != "":
			who = "@" + name_of(int(who))
		warnings.append("%s: %s has \"like\": %s, which isn't in %s" % [title_of(mod_id), who, like, rel])
		var bare := entry.duplicate(true)
		bare.erase("like")
		return bare
	var out: Dictionary = source.duplicate(true)
	# The copy's fields naming the original now name the new entry.
	var new_id: Variant = entry.get("id", int(own_key) if own_key.is_valid_int() else null)
	for key in DEFINING_KEYS:
		if out.has(key) and _key(out[key]) == like and new_id != null:
			out[key] = new_id
	for key: Variant in entry:
		if key == "like":
			continue
		if entry[key] == null:
			out.erase(key)
		else:
			out[key] = _copy(entry[key])
	return out


## The first object in a value holding this id (its "id" or "Id").
static func _find_id(value: Variant, id: String) -> Variant:
	if value is Dictionary:
		if _key(value.get("id", value.get("Id", ""))) == id:
			return value
		for key: Variant in value:
			var found: Variant = _find_id(value[key], id)
			if found != null:
				return found
	elif value is Array:
		for element: Variant in value:
			var found: Variant = _find_id(element, id)
			if found != null:
				return found
	return null


## A key or id as text, whole numbers without ".0" (JSON reads numbers as
## floats).
static func _key(value: Variant) -> String:
	if value is float and value == floorf(value):
		return str(int(value))
	return str(value)


static func _copy(value: Variant) -> Variant:
	return value.duplicate(true) if value is Dictionary or value is Array else value


static func _merge(base: Variant, patch: Variant, mod_id: String, rel: String, where: String) -> Variant:
	if base is Dictionary and patch is Dictionary:
		for key: Variant in patch:
			var value: Variant = patch[key]
			var at := where + "/" + str(key)
			if value == null:
				(base as Dictionary).erase(key)
				_mark(rel, at, mod_id)
			elif base.has(key) and (base[key] is Dictionary and value is Dictionary or base[key] is Array and value is Array):
				base[key] = _merge(base[key], value, mod_id, rel, at)
			else:
				# Setting a value to what it already is changes nothing.
				if not (base.has(key) and _key(base[key]) == _key(value)):
					_mark(rel, at, mod_id)
				base[key] = _copy(value)
		return base
	if base is Array and patch is Array:
		var key := _array_key(patch)
		if key != "" and (base.is_empty() or _array_key(base) == key):
			for element: Dictionary in patch:
				var found := -1
				for i in (base as Array).size():
					if base[i] is Dictionary and _key(base[i].get(key)) == _key(element.get(key)):
						found = i
						break
				var at := "%s[%s]" % [where, _key(element.get(key))]
				if found >= 0:
					base[found] = _merge(base[found], element, mod_id, rel, at)
				else:
					_mark(rel, at, mod_id)
					base.append(_copy(element))
			return base
	_mark(rel, where, mod_id)
	return _copy(patch)


## "id" or "name" when every element is an object holding it (ids first).
static func _array_key(array: Array) -> String:
	if array.is_empty() or not array.all(func(e: Variant) -> bool: return e is Dictionary):
		return ""
	for key in ["id", "name"]:
		if array.all(func(e: Dictionary) -> bool: return e.has(key)):
			return key
	return ""


static func _mark(rel: String, at: String, mod_id: String) -> void:
	var set: Dictionary = _set_by.get_or_add(rel, {})
	var before: String = set.get(at, "")
	if before != "" and before != mod_id:
		warnings.append("%s and %s both change %s %s; %s wins" % [title_of(before), title_of(mod_id), rel, at, title_of(mod_id)])
	set[at] = mod_id


# Names and numbers.

## This run's number for a mod's name ("mod:name"), or -1.
static func number_of(full_name: String) -> int:
	_assign_numbers()
	return int(_numbers.get(full_name, -1))


## The mod name ("mod:name") behind a number, or "" when it isn't a mod's.
static func name_of(number: int) -> String:
	if mods.is_empty():
		return ""
	_assign_numbers()
	return str(_names.get(number, ""))


## Whether a number is a mod's (this run).
static func is_mod_number(number: int) -> bool:
	return name_of(number) != ""


## The mod a saved name ("mod:name") belongs to.
static func mod_of(full_name: String) -> String:
	return full_name.get_slice(":", 0)


## Gives every turned-on mod's names their numbers: classes' and races'
## from their own ranges, the rest from NUMBERS_FROM, skipping the game's
## own numbers; in load order, each mod's names sorted.
static func _assign_numbers() -> void:
	if _assigned or mods.is_empty():
		return
	_assigned = true
	var taken := _game_numbers()
	var classes := {}
	var races := {}
	for mod in mods:
		for pair: Array in [["classes", classes], ["races", races]]:
			for rel: String in mod.files:
				if rel.get_base_dir() == pair[0] and rel.get_extension() == "json":
					var raw: Variant = _raw(mod, rel)
					if raw is Dictionary and str(raw.get("id", "")).begins_with("@"):
						pair[1][_full(str(raw.id).substr(1), mod.id)] = true
	var next := NUMBERS_FROM
	var next_class := CLASS_NUMBERS_FROM
	var next_race := RACE_NUMBERS_FROM
	for mod in mods:
		var used := {}
		var defined := {}
		for rel: String in mod.files:
			if rel.get_extension().to_lower() == "json" and rel != MOD_FILE:
				_collect(_raw(mod, rel), mod.id, used, defined, false)
		var own: Array = used.keys().filter(func(n: String) -> bool: return mod_of(n) == mod.id)
		own.sort()
		for full: String in own:
			if not defined.has(full):
				warnings.append("%s: @%s is used but never made (no entry has it as its key or id)" % [mod.name, full.get_slice(":", 1)])
			if classes.has(full):
				if next_class > MOST_NUMBER:
					warnings.append("%s: no class numbers left for @%s (too many mod classes on)" % [mod.name, full.get_slice(":", 1)])
					continue
				_give(full, next_class, _class_names)
				next_class += 1
			elif races.has(full):
				if next_race > MOST_NUMBER:
					warnings.append("%s: no race numbers left for @%s (too many mod races on)" % [mod.name, full.get_slice(":", 1)])
					continue
				_give(full, next_race, _race_names)
				next_race += 1
			else:
				while taken.has(next):
					next += 1
				_give(full, next, _names)
				next += 1
		for full: String in used:
			var other := mod_of(full)
			if other != mod.id and not other in mod.requires:
				warnings.append("%s: @%s is another mod's; add \"%s\" to its requires" % [mod.name, full, other])


static func _give(full: String, number: int, names: Dictionary) -> void:
	_numbers[full] = number
	names[number] = full


## "mod:name" for a name written in a mod ("name" its own, "other:name").
static func _full(token: String, mod_id: String) -> String:
	return token if ":" in token else mod_id + ":" + token


## Every name a value uses (and those it makes: keys, and ids' values).
static func _collect(value: Variant, mod_id: String, used: Dictionary, defined: Dictionary, defining: bool) -> void:
	if value is Dictionary:
		for key: Variant in value:
			_collect_text(str(key), mod_id, used, defined, true)
			_collect(value[key], mod_id, used, defined, str(key) in DEFINING_KEYS)
	elif value is Array:
		for element: Variant in value:
			_collect(element, mod_id, used, defined, false)
	elif value is String:
		_collect_text(value, mod_id, used, defined, defining)


static func _collect_text(text: String, mod_id: String, used: Dictionary, defined: Dictionary, defining: bool) -> void:
	if not "@" in text or text.begins_with("@@"):
		return
	for part in _parts(text):
		if part.begins_with("@") and part.length() > 1:
			var full := _full(part.substr(1), mod_id)
			used[full] = true
			if defining:
				defined[full] = true


## A text's parts: the whole of it, or its pieces between dashes when it's a
## composite key ("@knight-1", "8-@ember").
static func _parts(text: String) -> PackedStringArray:
	if text.begins_with("@"):
		if not "-" in text:
			return PackedStringArray([text])
	return text.split("-")


## A mod file's value with its names as numbers.
static func _resolve(value: Variant, mod_id: String, rel: String) -> Variant:
	if value is Dictionary:
		var out := {}
		for key: Variant in value:
			out[_resolve_text(str(key), mod_id, rel, true)] = _resolve(value[key], mod_id, rel)
		return out
	if value is Array:
		return (value as Array).map(func(e: Variant) -> Variant: return _resolve(e, mod_id, rel))
	if value is String:
		return _resolve_text(value, mod_id, rel, false)
	return value


static func _resolve_text(text: String, mod_id: String, rel: String, as_key: bool) -> Variant:
	if text.begins_with("@@"):
		return text.substr(1)
	if not text.begins_with("@") and not "-@" in text:
		return text
	var parts := _parts(text)
	if parts.size() == 1:
		var number := _number_for(parts[0], mod_id, rel)
		return str(number) if as_key else number
	var out := PackedStringArray()
	for part in parts:
		out.append(str(_number_for(part, mod_id, rel)) if part.begins_with("@") else part)
	return "-".join(out)


static func _number_for(token: String, mod_id: String, rel: String) -> int:
	var full := _full(token.substr(1), mod_id)
	if not _numbers.has(full):
		warnings.append("%s: %s names %s, which no mod that's on makes" % [title_of(mod_id), rel, token])
		return 0
	return _numbers[full]


## The numbers the game's own content uses at NUMBERS_FROM and up (keys, and
## ids' values), which mods' names never take.
static func _game_numbers() -> Dictionary:
	var taken := {}
	var files := GAME_FILES.duplicate()
	for folder: String in GAME_DIRS:
		for name in DirAccess.get_files_at("res://" + folder):
			if name.get_extension() == "json":
				files.append(folder.path_join(name))
	for rel: String in files:
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://" + rel)) if FileAccess.file_exists("res://" + rel) else null
		_scan_numbers(data, taken, false)
	return taken


static func _scan_numbers(value: Variant, taken: Dictionary, defining: bool) -> void:
	if value is Dictionary:
		for key: Variant in value:
			if str(key).is_valid_int() and int(str(key)) >= NUMBERS_FROM:
				taken[int(str(key))] = true
			_scan_numbers(value[key], taken, str(key) in DEFINING_KEYS)
	elif value is Array:
		for element: Variant in value:
			_scan_numbers(element, taken, false)
	elif defining and (value is float or value is int) and int(value) >= NUMBERS_FROM:
		taken[int(value)] = true


# Saves: mod content is saved by name ("@mod:name"), as its numbers last one
# run of the game, and read back as this run's numbers; a name whose mod
# isn't on stays a name (kept, and saved again as it was).

## Keys whose values are amounts, never content.
const AMOUNT_KEYS := ["money", "xp", "created", "level", "count", "durability", "health", "mana"]


## Whether a saved value is a mod's name ("@mod:name").
static func is_name(value: Variant) -> bool:
	return value is String and value.begins_with("@") and ":" in value


## The mod a saved name belongs to ("" for anything else).
static func mod_of_name(value: Variant) -> String:
	return mod_of(str(value).substr(1)) if is_name(value) else ""


## A class or race as saved: its name when it's a mod's, else its number.
static func saved_class(number: int) -> Variant:
	_assign_numbers()
	return "@" + _class_names[number] if _class_names.has(number) else number


static func saved_race(number: int) -> Variant:
	_assign_numbers()
	return "@" + _race_names[number] if _race_names.has(number) else number


## A saved class or race read back: its number, or 0 when it's a mod's and
## that mod isn't on.
static func read_class(value: Variant) -> int:
	return _read_small(value)


static func read_race(value: Variant) -> int:
	return _read_small(value)


static func _read_small(value: Variant) -> int:
	if is_name(value):
		return maxi(number_of(str(value).substr(1)), 0)
	return int(value) if value is float or value is int or (value is String and value.is_valid_int()) else 0


## A value to save, with every mod number in it (values, and keys) written
## as its name. Amounts (AMOUNT_KEYS) are left alone.
static func names_in(value: Variant) -> Variant:
	if mods.is_empty():
		return value
	_assign_numbers()
	if value is Dictionary:
		var out := {}
		for key: Variant in value:
			var saved_key: Variant = key
			if str(key).is_valid_int() and _names.has(int(str(key))):
				saved_key = "@" + _names[int(str(key))]
			out[saved_key] = value[key] if str(key) in AMOUNT_KEYS else names_in(value[key])
		return out
	if value is Array:
		return (value as Array).map(names_in)
	if (value is int or value is float) and value == floorf(value) and value >= NUMBERS_FROM:
		var full := name_of(int(value))
		return "@" + full if full != "" else value
	return value


## A saved value read back: every name whose mod is on becomes this run's
## number (keys too, as text); others stay names.
static func numbers_in(value: Variant) -> Variant:
	if value is Dictionary:
		var out := {}
		for key: Variant in value:
			var read_key: Variant = key
			if is_name(key) and number_of(str(key).substr(1)) >= 0:
				read_key = str(number_of(str(key).substr(1)))
			out[read_key] = numbers_in(value[key])
		return out
	if value is Array:
		return (value as Array).map(numbers_in)
	if is_name(value):
		var number := number_of(str(value).substr(1))
		return number if number >= 0 else value
	return value


## Whether a value still holds a name whose mod isn't on.
static func has_names(value: Variant) -> bool:
	if value is Dictionary:
		for key: Variant in value:
			if is_name(key) or has_names(value[key]):
				return true
		return false
	if value is Array:
		return (value as Array).any(has_names)
	return is_name(value)


## A value without what holds names whose mods aren't on: each entry of a
## dictionary or array holding one is left out (a buff of an off mod's
## spell, its cooldown).
static func without_names(value: Variant) -> Variant:
	if value is Dictionary:
		var out := {}
		for key: Variant in value:
			if not is_name(key) and not has_names(value[key]):
				out[key] = without_names(value[key])
		return out
	if value is Array:
		return (value as Array).filter(func(e: Variant) -> bool: return not has_names(e)).map(without_names)
	return value


# Reporting.

## What's loaded and what went wrong, for the `mods` command and mods.log.
static func report() -> String:
	var lines := PackedStringArray()
	if mods.is_empty():
		lines.append("No content mods on.")
	for mod in mods:
		lines.append("%s %s%s (%s)" % [mod.name, mod.version, " by " + mod.author if mod.author != "" else "", mod.source.get_file()])
	if not warnings.is_empty():
		lines.append("%d problem%s:" % [warnings.size(), "" if warnings.size() == 1 else "s"])
		for warning in warnings:
			lines.append("  " + warning)
	return "\n".join(lines)


## Writes report() into the profile's mods.log (only when mods are on or
## something went wrong; else removes an old one).
static func write_log(profile_dir: String) -> void:
	var path := profile_dir.path_join("mods.log")
	if mods.is_empty() and warnings.is_empty():
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
		return
	var out := FileAccess.open(path, FileAccess.WRITE)
	if out:
		out.store_string(report() + "\n")
