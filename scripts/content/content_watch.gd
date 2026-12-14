extends Node
## Content saved while the game runs takes effect at once (editor and debug
## runs only): the content folders' files are checked every CHECK_EVERY
## seconds, and a changed one is read again (CreatureLooks.reload_file...) and
## applied to what's in the world.

## How often (seconds) the content folders are checked for saved files.
static var CHECK_EVERY := 0.5

## Folders watched, each with the function that applies a saved file.
var _watched := {}
var _times := {}
var _wait := 0.0


func _ready() -> void:
	if not Settings.developer_tools():
		set_process(false)
		return
	_watched = { CreatureLooks.DIR: _creature_saved, CharacterLooks.DIR: _looks_saved, ZoneLayouts.DIR: _zone_saved, "res://data/": _data_saved }
	_look_at_files()
	_scan(true)
	_scan_edits(true)


func _process(delta: float) -> void:
	# The dates are read on a worker thread: reading them all here held up a
	# frame by about 14 ms.
	if _task != -1:
		if WorkerThreadPool.is_task_completed(_task):
			WorkerThreadPool.wait_for_task_completion(_task)
			_task = -1
			_scan(false)
			_scan_edits(false)
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = CHECK_EVERY
		_task = WorkerThreadPool.add_task(_look_at_files, false, "Checking content files")


func _exit_tree() -> void:
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## The look at the files under way, or -1, and when each file was last changed:
## content by folder then path, zone edits by zone then path. Written by the
## look only, read once it's done.
var _task := -1
var _found := {}
var _found_edits := {}


func _look_at_files() -> void:
	var found := {}
	for dir: String in _watched:
		found[dir] = {}
		for file in DirAccess.get_files_at(dir):
			if file.ends_with(".tres"):
				found[dir][dir + file] = FileAccess.get_modified_time(dir + file)
	_found = found
	var edits := {}
	var root := ZoneEdits.EDITS_DIR
	if DirAccess.dir_exists_absolute(root):
		for key in DirAccess.get_directories_at(root):
			edits[key] = {}
			var dir := root.path_join(key)
			for file in DirAccess.get_files_at(dir):
				if file.ends_with(".json") or file.ends_with(".bin"):
					edits[key][dir.path_join(file)] = FileAccess.get_modified_time(dir.path_join(file))
	_found_edits = edits


## Zone edits' files (ZoneEdits.EDITS_DIR/<zone>/: heights, caves, rocks,
## additions, cuts, buildings), by path: when last changed, and what they
## held (Blender writes every file on each save, changed or not).
var _edit_times := {}
var _edit_hashes := {}
## Zones whose edits changed, by key, rebuilt once a check finds their
## files no longer changing (Blender writes them one after another).
var _edits_pending := {}


func _scan_edits(first: bool) -> void:
	var changed := {}
	for key: String in _found_edits:
		for path: String in _found_edits[key]:
			var time: int = _found_edits[key][path]
			if _edit_times.get(path, -1) == time:
				continue
			_edit_times[path] = time
			var digest := FileAccess.get_md5(path)
			if not first and _edit_hashes.get(path, "") != digest:
				changed[key] = true
			_edit_hashes[path] = digest
	for key: String in _edits_pending.keys():
		if not changed.has(key):
			_edits_pending.erase(key)
			_zone_edits_saved(key)
	for key: String in changed:
		_edits_pending[key] = true


## A zone's hand edits saved (from Blender): the zone is built again in place
## with them (ZoneEdits.load_for reads its files afresh each time).
func _zone_edits_saved(key: String) -> void:
	var world := World.current
	if not world:
		return
	for zone in world.zones:
		if ZoneEdits.key_for(zone.zone_name) == key:
			Chat.system("Rebuilding %s with its edits..." % zone.zone_name)
			var started := Time.get_ticks_msec()
			var fresh := world.rebuild_zone(zone)
			if fresh:
				Chat.system("Rebuilt %s with its edits (%.1f s)." % [fresh.zone_name, (Time.get_ticks_msec() - started) / 1000.0])
			return


func _scan(first: bool) -> void:
	for dir: String in _watched:
		for path: String in _found[dir]:
			var time: int = _found[dir][path]
			if not first and _times.get(path, -1) != time:
				(_watched[dir] as Callable).call(path)
			_times[path] = time


## A creature's look (or the models' list): living and dead creatures of the
## entries it covers take it.
func _creature_saved(path: String) -> void:
	var entries := CreatureLooks.reload_file(path)
	var count := 0
	for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.creature_entry in entries:
			enemy.refresh_look()
			count += 1
	Chat.system("Reloaded %s (%d in the world)." % [path.get_file(), count])


## A file straight in data/: the icon maps (data/icons.tres) are read again
## and the interface drawn again with them.
func _data_saved(path: String) -> void:
	if path != IconMaps.PATH:
		return
	IconMaps.reload_file()
	for hud in get_tree().root.find_children("*", "CombatHud", true, false):
		(hud as CombatHud)._build()
	Chat.system("Reloaded %s." % path.get_file())


## A zone's layout: the zone is built again in place (World.rebuild_zone).
func _zone_saved(path: String) -> void:
	var key := ZoneLayouts.reload_file(path)
	var world := World.current
	if not world:
		return
	for zone in world.zones:
		if zone.layout_key() == key:
			Chat.system("Rebuilding %s..." % zone.zone_name)
			var started := Time.get_ticks_msec()
			var fresh := world.rebuild_zone(zone)
			if fresh:
				Chat.system("Rebuilt %s from %s (%.1f s)." % [fresh.zone_name, path.get_file(), (Time.get_ticks_msec() - started) / 1000.0])
			return


## A race's look or the outfits' colours: NPCs pick their trade's outfit
## again, dressed creatures their band's, and every character model
## re-colours.
func _looks_saved(path: String) -> void:
	CharacterLooks.reload_file(path)
	if path == CharacterLooks.OUTFITS_PATH:
		for npc: Npc in get_tree().get_nodes_in_group("npcs"):
			npc.refresh_outfit()
		for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
			var look := CreatureLooks.of(enemy.creature_entry)
			if look and look.dressed:
				enemy.refresh_look()
	var count := 0
	for model in get_tree().get_nodes_in_group("character_models"):
		if model is HumanoidModel:
			(model as HumanoidModel).refresh_looks()
			count += 1
	Chat.system("Reloaded %s (%d models)." % [path.get_file(), count])
