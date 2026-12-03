extends Node
## Loads a release's packs (the first autoload, before anything reads data).
## A release is the launcher (AI RPG.exe, launcher/Launcher.cs), the engine
## in engine/ with the boot pack of the version being played (AI RPG.pck: the
## project's settings, its class list and this script), and a folder per
## version, versions/<x.y.z>/, holding that version's packs and its
## manifest.json (tools/release/). The version run is `--version=<v>` (the
## launcher's Play), else the launcher's choice (launcher.cfg), else the
## newest there; here its
## packs are loaded, over the boot pack: the game pack, every core pack and
## each continent pack present. Then the mods the launcher profile has on
## (`--mod=<name>`, from mods/ beside the launcher, in that order; content
## mods go to Mods). A continent's pack
## missing (a new continent, or one deleted) is fetched when a character goes
## there (fetch_continent, from LoadingScreen). Editor runs load nothing.

signal fetch_progress(fraction: float)

const REPO := "BountieHuntre/ai-rpg"
## A release's assets, by its version and file name.
const ASSET_URL := "https://github.com/%s/releases/download/v%s/%s"
## For tests: a folder holding the packs, copied from instead of downloaded.
const SOURCE_ENV := "AI_RPG_PACK_SOURCE"

## The running version's folder ("" when not run from one).
var dir := ""
var manifest := {}
## Pack files loaded, and the mods.
var loaded: Array[String] = []
var mods: Array[String] = []


func _init() -> void:
	if OS.has_feature("template"):
		_load_version()
	_load_mods()
	if OS.has_feature("template") or not Mods.mods.is_empty():
		print("Packs: %s%s" % [", ".join(loaded) if not loaded.is_empty() else "no packs", "; mods: " + ", ".join(mods) if not mods.is_empty() else ""])


func _load_version() -> void:
	var version := chosen_version()
	if version == "":
		print("Packs: no version installed")
		return
	dir = root().path_join("versions").path_join(version)
	var text := FileAccess.get_file_as_string(dir.path_join("manifest.json"))
	var parsed: Variant = JSON.parse_string(text) if text != "" else null
	manifest = parsed if parsed is Dictionary else {}
	for pack: Dictionary in manifest.get("packs", []):
		var file: String = pack.file
		# The boot pack is the engine's own already.
		if pack.kind == "boot":
			continue
		var path := dir.path_join(file)
		if FileAccess.file_exists(path) and ProjectSettings.load_resource_pack(path):
			loaded.append(file)
		elif pack.kind == "core":
			push_error("Packs: the core pack %s is missing or damaged" % path)


## The mods the launcher profile has turned on (`--mod=<name>`, each a folder
## or file in mods_dir(), in the order given). Content mods (with a mod.json)
## go to Mods; other .pck and .zip files are packs laid over the game's files
## (later ones win).
func _load_mods() -> void:
	var sources := []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mod="):
			sources.append(mods_dir().path_join(arg.trim_prefix("--mod=").get_file()))
	for source: String in Mods.setup(sources):
		if source.get_extension().to_lower() in ["pck", "zip"] and ProjectSettings.load_resource_pack(source):
			mods.append(source.get_file())
	for mod in Mods.mods:
		mods.append(mod.name)


## Where mods are: mods/ beside the launcher, or in the project's own folder
## for editor runs (a folder Godot and git leave alone).
static func mods_dir() -> String:
	if OS.has_feature("template"):
		return root().path_join("mods")
	return ProjectSettings.globalize_path("res://").path_join("mods")


## The install's folder: the one holding the engine's folder (engine/, where
## the launcher keeps the Godot exe and the boot pack), else the exe's.
static func root() -> String:
	var here := OS.get_executable_path().get_base_dir()
	return here.get_base_dir() if here.get_file() == "engine" else here


## The version to run: `--version=`, else the launcher's choice, else the
## newest installed, else "".
static func chosen_version() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--version="):
			return arg.trim_prefix("--version=")
	var config := ConfigFile.new()
	if config.load(root().path_join("launcher.cfg")) == OK:
		var picked := str(config.get_value("launcher", "version", ""))
		if picked != "" and FileAccess.file_exists(root().path_join("versions").path_join(picked).path_join("manifest.json")):
			return picked
	var newest := ""
	for folder in DirAccess.get_directories_at(root().path_join("versions")):
		if FileAccess.file_exists(root().path_join("versions").path_join(folder).path_join("manifest.json")) 				and (newest == "" or _newer(folder, newest)):
			newest = folder
	return newest


static func _newer(a: String, b: String) -> bool:
	var pa := a.split(".")
	var pb := b.split(".")
	for i in maxi(pa.size(), pb.size()):
		var x := pa[i].to_int() if i < pa.size() else 0
		var y := pb[i].to_int() if i < pb.size() else 0
		if x != y:
			return x > y
	return false


## Whether the game was started by the launcher (which does the updating).
static func launched() -> bool:
	return "--launched" in OS.get_cmdline_user_args()


## Whether a continent's zones can be built: always in the editor and in a
## single-pack game; else when its pack is loaded.
func has_continent(continent: String) -> bool:
	var pack := _continent_pack(continent)
	return pack.is_empty() or loaded.has(pack.file)


func _continent_pack(continent: String) -> Dictionary:
	for pack: Dictionary in manifest.get("packs", []):
		if pack.kind == "continent" and pack.get("continent", "") == continent:
			return pack
	return {}


## Fetches a continent's pack into the version's folder (from the release, or
## SOURCE_ENV's folder), checks it and loads it. Returns "" or what went wrong.
func fetch_continent(continent: String) -> String:
	var pack := _continent_pack(continent)
	if pack.is_empty() or loaded.has(pack.file):
		return ""
	var path := dir.path_join(pack.file)
	var source := OS.get_environment(SOURCE_ENV)
	if source != "":
		fetch_progress.emit(0.5)
		if DirAccess.copy_absolute(source.path_join(pack.file), path) != OK:
			return "The %s pack isn't in %s." % [continent.capitalize(), source]
	else:
		var http := HTTPRequest.new()
		http.download_file = path + ".part"
		http.max_redirects = 10
		add_child(http)
		if http.request(ASSET_URL % [REPO, manifest.get("version", ""), pack.file], PackedStringArray(["User-Agent: AI-RPG"])) != OK:
			http.queue_free()
			return "The download couldn't start."
		var done := false
		var result := []
		http.request_completed.connect(func(r: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
			result.append_array([r, code])
			done = true)
		while not done:
			await get_tree().process_frame
			if http.get_body_size() > 0:
				fetch_progress.emit(float(http.get_downloaded_bytes()) / http.get_body_size())
		http.queue_free()
		if result[0] != HTTPRequest.RESULT_SUCCESS or result[1] != 200:
			DirAccess.remove_absolute(path + ".part")
			return "The download failed (%s)." % (str(result[1]) if result[0] == HTTPRequest.RESULT_SUCCESS else "no connection")
		DirAccess.rename_absolute(path + ".part", path)
	fetch_progress.emit(1.0)
	if pack.has("sha256") and FileAccess.get_sha256(path) != pack.sha256:
		DirAccess.remove_absolute(path)
		return "The %s pack was damaged; try again." % continent.capitalize()
	if not ProjectSettings.load_resource_pack(path):
		return "The %s pack couldn't be loaded." % continent.capitalize()
	loaded.append(pack.file)
	return ""
