extends Node
## Bakes every building in one piece (BuildingBake): builds each region of
## zones as the game does, with BuildingBake.collecting on, then joins each
## building's parts not baked yet by a CSG union and saves it to
## BuildingBake.DIR. Run with a window or headless:
##   <console exe> --headless --path C:/ai-rpg res://tools/models/buildings/bake_buildings.tscn
## (`-- --zone=<key>,...` for some zones only, `-- --again` to bake every
## building again), then re-import. Files no building uses any more are
## counted, and deleted with `-- --prune`.


## Buildings joined a frame.
static var BATCH := 20


func _ready() -> void:
	var only := PackedStringArray()
	var again := false
	var prune := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--zone="):
			only = arg.trim_prefix("--zone=").split(",")
		elif arg == "--again":
			again = true
		elif arg == "--prune":
			prune = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(BuildingBake.DIR))
	BuildingBake.collecting = true
	var done := {}
	var used := {}
	var made := 0
	var failed := 0
	var started := Time.get_ticks_msec()
	for continent: String in World.CONTINENTS:
		for zone_name: String in World.CONTINENTS[continent]:
			if done.has(zone_name):
				continue
			var region: Array = World.region_of(zone_name)
			var wanted := region.filter(func(each: String) -> bool:
				return only.is_empty() or ZoneEdits.key_for(each) in only)
			for each in region:
				done[each] = true
			if wanted.is_empty():
				continue
			BuildingBake.collected = {}
			GameState.player_state = { "continent": continent, "zone": zone_name }
			var world: World = load("res://scenes/levels/world.tscn").instantiate()
			add_child(world)
			for i in 3:
				await get_tree().process_frame
			var found: Dictionary = BuildingBake.collected
			print("%s: %d buildings" % [", ".join(region), found.size()])
			world.queue_free()
			await get_tree().process_frame
			var waiting: Array[String] = []
			for key: String in found:
				used[key] = true
				if again or not FileAccess.file_exists(BuildingBake.DIR + key + ".res"):
					waiting.append(key)
			# A batch at a time: Godot works the unions out on the next frame.
			for from in range(0, waiting.size(), BATCH):
				var unions := []
				for key in waiting.slice(from, from + BATCH):
					unions.append([key, BuildingBake.union_of(found[key], self)])
				await get_tree().process_frame
				for pair: Array in unions:
					var mesh := BuildingBake.joined(pair[1])
					if mesh == null:
						failed += 1
						print("  couldn't join ", pair[0])
						continue
					ResourceSaver.save(mesh, BuildingBake.DIR + pair[0] + ".res", ResourceSaver.FLAG_COMPRESS)
					made += 1
				print("  joined %d of %d (%d s)" % [mini(from + BATCH, waiting.size()), waiting.size(), (Time.get_ticks_msec() - started) / 1000])
	print("Joined %d buildings, %d couldn't be, in %d s." % [made, failed, (Time.get_ticks_msec() - started) / 1000])
	if only.is_empty():
		var unused := 0
		for file in DirAccess.get_files_at(BuildingBake.DIR):
			if file.ends_with(".res") and not used.has(file.get_basename()):
				unused += 1
				if prune:
					DirAccess.remove_absolute(ProjectSettings.globalize_path(BuildingBake.DIR + file))
		if unused > 0:
			print("%d baked files no building uses any more%s." % [unused, ", deleted" if prune else ""])
	get_tree().quit()
