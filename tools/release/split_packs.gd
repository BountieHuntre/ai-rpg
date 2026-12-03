extends SceneTree
## Splits an exported game (a zip from `--export-pack`) into the release's
## packs, by tools/release/packs.json:
##   <console exe> --headless --path C:/ai-rpg -s res://tools/release/split_packs.gd -- --zip=<all.zip> --out=<dir>
## Each file goes to the first pack whose paths match it, else game; scripts
## (.gdc, .gd and their .remap) always to game, as other code refers to their
## classes; a converted or imported file (.godot/exported, .godot/imported) to
## its source's pack, found through the source's .remap or .import. Writes
## <out>/<pack>.pck and <out>/packs.json (each pack's kind, continent, files
## and bytes), and fails if a file would be in two packs or none.

const RULES := "res://tools/release/packs.json"


func _init() -> void:
	var zip_path := ""
	var out := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--zip="):
			zip_path = arg.trim_prefix("--zip=")
		elif arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	if zip_path == "" or out == "":
		printerr("split_packs: give --zip=<exported zip> and --out=<folder>")
		quit(1)
		return
	quit(_split(zip_path, out))


func _split(zip_path: String, out: String) -> int:
	var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RULES))
	var zip := ZIPReader.new()
	if zip.open(zip_path) != OK:
		printerr("split_packs: can't open ", zip_path)
		return 1
	var files := zip.get_files()
	# Each source file's pack, then what its .remap or .import points at.
	var pack_of := {}
	var follows := {}
	for file in files:
		if file.ends_with("/") or file.begins_with(".godot/"):
			continue
		var source := file.trim_suffix(".remap").trim_suffix(".import")
		var pack := _pack_for(source, rules.packs)
		pack_of[file] = pack
		if file.ends_with(".remap") or file.ends_with(".import"):
			var text := zip.read_file(file).get_string_from_utf8()
			var found := RegEx.create_from_string("\"res://([^\"]+)\"")
			for match in found.search_all(text):
				follows[match.get_string(1)] = pack
	for file in files:
		if file.ends_with("/") or pack_of.has(file):
			continue
		pack_of[file] = follows.get(file, _pack_for(file, rules.packs))
	# Every file in exactly one pack.
	if pack_of.size() != Array(files).filter(func(f: String) -> bool: return not f.ends_with("/")).size():
		printerr("split_packs: some files weren't given a pack")
		return 1
	DirAccess.make_dir_recursive_absolute(out)
	var temp := out.path_join("_files")
	var summary := {}
	for rule: Dictionary in rules.packs:
		var name: String = rule.name
		var packer := PCKPacker.new()
		var pck_path := out.path_join(name + ".pck")
		if packer.pck_start(pck_path) != OK:
			printerr("split_packs: can't write ", pck_path)
			return 1
		var count := 0
		var bytes := 0
		for file: String in pack_of:
			if pack_of[file] != name:
				continue
			var data := zip.read_file(file)
			var on_disk := temp.path_join(file)
			DirAccess.make_dir_recursive_absolute(on_disk.get_base_dir())
			var handle := FileAccess.open(on_disk, FileAccess.WRITE)
			handle.store_buffer(data)
			handle.close()
			packer.add_file("res://" + file, on_disk)
			count += 1
			bytes += data.size()
		packer.flush()
		summary[name] = { "kind": rule.kind, "continent": rule.get("continent", ""), "files": count, "bytes": bytes }
		print("split_packs: %s.pck %d files, %.1f MB" % [name, count, bytes / 1e6])
	zip.close()
	_remove(temp)
	var handle := FileAccess.open(out.path_join("packs.json"), FileAccess.WRITE)
	handle.store_string(JSON.stringify(summary, "\t"))
	handle.close()
	return 0


## The first pack whose paths match a file (scripts always go to game, but
## the boot pack's own).
static func _pack_for(path: String, packs: Array) -> String:
	var script := path.ends_with(".gd") or path.ends_with(".gdc")
	for rule: Dictionary in packs:
		if script and rule.name != "boot":
			continue
		for pattern: String in rule.paths:
			if path.match(pattern):
				return rule.name
	return "game"


static func _remove(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for sub in DirAccess.get_directories_at(path):
		_remove(path.path_join(sub))
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)
