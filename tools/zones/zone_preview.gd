extends Node
## Builds a zone as the game does and saves what it looks like for the
## editor (addons/zone_editor): build/zone_preview/<zone key>.scn, its ground,
## water, caves, buildings, trees and rocks with their collision, and a grid
## of the ground's heights (the root's metadata) for the layout handles. The
## zones joined to it are built too, so they're saved as well. Run by the
## editor's Zone menu (Refresh Preview), or by hand:
##   <console exe> --headless --path C:/ai-rpg res://tools/zones/zone_preview.tscn -- --zone=ashford_vale --save=build/zone_preview/bake_save.json
## NPCs, nodes to gather, clutter, lights and effects are left out: the
## preview is the zone's lie of the land and what's built on it. Creatures
## aren't placed, but each kind's look is kept (CreatureLooks, hidden) with
## what the editor needs to place them as spawn_creatures does, so a spawn's
## creature, count or circle changed in the editor shows at once.
## With --serve it stays running after the first bake: ContentWatch rebuilds
## a zone whose layout or edits are saved, and its preview is saved again
## (a few seconds, against starting over). It quits when the editor that
## started it (--editor-pid=) is gone.

const OUT_DIR := "res://build/zone_preview/"
## Yards between the height grid's points.
static var HEIGHT_STEP := 2.0


func _ready() -> void:
	var key := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--zone="):
			key = arg.trim_prefix("--zone=")
	var zone_name := _zone_named(key)
	if zone_name == "":
		push_error("zone_preview: no zone with the key '%s'" % key)
		get_tree().quit(1)
		return
	var started := Time.get_ticks_msec()
	Nature.keep_transforms = true
	BuildingKit.keep_pieces = true
	GameState.player_state = { "continent": World.continent_of(zone_name), "zone": zone_name }
	var world: World = load("res://scenes/levels/world.tscn").instantiate()
	add_child(world)
	# Zones finish what they build over a frame or two.
	for i in 3:
		await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	for zone: Zone in world.zones:
		_save(zone)
	print("zone_preview: done in %d ms" % (Time.get_ticks_msec() - started))
	if not "--serve" in OS.get_cmdline_user_args():
		get_tree().quit()
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--editor-pid="):
			_editor_pid = int(arg.trim_prefix("--editor-pid="))
	world.zone_rebuilt.connect(_on_zone_rebuilt)


var _editor_pid := -1
var _check_left := 0.0


func _process(delta: float) -> void:
	_check_left -= delta
	if _editor_pid > 0 and _check_left <= 0.0:
		_check_left = 1.0
		if not OS.is_process_running(_editor_pid):
			get_tree().quit()


## A zone rebuilt for a saved layout or edit: its preview saved again once
## it has finished building.
func _on_zone_rebuilt(zone: Zone) -> void:
	for i in 3:
		await get_tree().process_frame
	if is_instance_valid(zone):
		_save(zone)


## Saved beside and then moved over the old one, so the editor never reads
## half a file.
func _save(zone: Zone) -> void:
	var started := Time.get_ticks_msec()
	var path := OUT_DIR + zone.layout_key() + ".scn"
	var preview := _preview_of(zone)
	var packed := PackedScene.new()
	packed.pack(preview)
	var temp := OUT_DIR + zone.layout_key() + ".tmp.scn"
	var error := ResourceSaver.save(packed, temp, ResourceSaver.FLAG_COMPRESS)
	preview.free()
	if error == OK:
		error = DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(path))
	print("zone_preview: %s -> %s (%s, %d ms)" % [zone.zone_name, path, error_string(error), Time.get_ticks_msec() - started])


## The zone's name for its layout key (its scene's folder).
static func _zone_named(key: String) -> String:
	for which: String in World.CONTINENTS:
		for zone_name: String in World.CONTINENTS[which]:
			if String(World.CONTINENTS[which][zone_name]).get_base_dir().get_file() == key:
				return zone_name
	return ""


## Copies of what's drawn and solid in a zone, in world yards, with nothing
## of the game's scripts.
func _preview_of(zone: Zone) -> Node3D:
	var root := Node3D.new()
	root.name = "ZonePreview"
	var body := StaticBody3D.new()
	body.name = "Collision"
	root.add_child(body)
	body.owner = root
	_copy(zone, root, body)
	_add_buildings(zone, root)
	# The ground's heights on a grid over the zone's square.
	var count := int(ceil(zone.size / HEIGHT_STEP)) + 1
	var corner := zone.center - Vector2.ONE * zone.size / 2.0
	var heights := PackedFloat32Array()
	heights.resize(count * count)
	for row in count:
		for column in count:
			heights[row * count + column] = zone.ground_height(corner.x + column * HEIGHT_STEP, corner.y + row * HEIGHT_STEP)
	root.set_meta("zone_name", zone.zone_name)
	root.set_meta("corner", corner)
	root.set_meta("step", HEIGHT_STEP)
	root.set_meta("count", count)
	root.set_meta("heights", heights)
	# For placing creatures as spawn_creatures does.
	root.set_meta("spawn_seed", zone.spawn_seed)
	root.set_meta("water_level", zone.spawn_water)
	var cave_spawns := {}
	for group in zone.spawns.size():
		var spawn: Array = zone.spawns[group]
		if spawn.size() > 4 and not (spawn[4] as Array).is_empty():
			var spots := PackedVector3Array()
			for spot: Vector3 in spawn[4]:
				spots.append(Vector3(spot.x, zone.ground_height(spot.x, spot.z, spot.y), spot.z))
			cave_spawns[group] = [spawn[1], spots]
	root.set_meta("cave_spawns", cave_spawns)
	_keep_creature_looks(zone, root)
	return root


## One copy of each kind of creature's look, standing at the origin, hidden:
## the editor shows copies of it where its spawns put them.
func _keep_creature_looks(zone: Zone, root: Node3D) -> void:
	var looks := Node3D.new()
	looks.name = "CreatureLooks"
	looks.visible = false
	root.add_child(looks)
	looks.owner = root
	for enemy: Enemy in zone.find_children("*", "Enemy", true, false):
		var key := str(enemy.creature_entry)
		if looks.has_node(key) or not enemy.visible:
			continue
		var look := Node3D.new()
		look.name = key
		looks.add_child(look)
		look.owner = root
		var origin := Transform3D(Basis(), enemy.global_position).affine_inverse()
		for mesh: MeshInstance3D in enemy.find_children("*", "MeshInstance3D", true, false):
			if not mesh.mesh or not mesh.is_visible_in_tree():
				continue
			var copy := MeshInstance3D.new()
			copy.name = "%s_%d" % [mesh.name, look.get_child_count()]
			copy.mesh = mesh.mesh
			copy.material_override = _without_patterns(mesh.material_override)
			for i in mesh.get_surface_override_material_count():
				copy.set_surface_override_material(i, mesh.get_surface_override_material(i))
			look.add_child(copy)
			copy.owner = root
			copy.transform = origin * mesh.global_transform


func _skipped(node: Node) -> bool:
	return node is PlayerUnit or node is Enemy or node is Npc or node is GameObject or node is GatherNode \
		or node is ClutterField or node is GPUParticles3D or node is CPUParticles3D or node is FogVolume \
		or node is Decal or node is Light3D


func _copy(node: Node, root: Node3D, body: StaticBody3D) -> void:
	for child in node.get_children():
		if _skipped(child):
			continue
		var visual := child as VisualInstance3D
		if visual and not visual.is_visible_in_tree():
			continue
		if child is MeshInstance3D and (child as MeshInstance3D).mesh:
			var from := child as MeshInstance3D
			# A kit's merged mesh: drawn a building at a time instead.
			if child.name == &"Mesh" and node.has_meta("kit_pieces"):
				continue
			var copy := MeshInstance3D.new()
			if from.has_meta("building_id"):
				copy.set_meta("building_id", from.get_meta("building_id"))
			copy.mesh = from.mesh
			copy.material_override = from.material_override
			for i in from.get_surface_override_material_count():
				copy.set_surface_override_material(i, from.get_surface_override_material(i))
			copy.cast_shadow = from.cast_shadow
			_place(copy, from, root)
		elif child is MultiMeshInstance3D and (child as MultiMeshInstance3D).multimesh:
			var from := child as MultiMeshInstance3D
			var copy := MultiMeshInstance3D.new()
			copy.multimesh = from.multimesh
			# The editor puts them back (a headless run's MultiMesh forgets them).
			copy.set_meta("transforms", from.multimesh.get_meta("transforms", []))
			copy.material_override = from.material_override
			_place(copy, from, root)
		elif child is CollisionShape3D and child.get_parent() is StaticBody3D and (child as CollisionShape3D).shape \
				and not (child as CollisionShape3D).disabled:
			var shape := CollisionShape3D.new()
			shape.shape = (child as CollisionShape3D).shape
			body.add_child(shape)
			shape.owner = root
			shape.transform = (child as CollisionShape3D).global_transform
		_copy(child, root, body)


## Each building its own mesh (named by its id, with its id in its
## metadata), so the editor can move it as it's dragged; and the root's
## "buildings" list: id, kind, movable, the move it was built with, and its
## middle and outline unmoved.
func _add_buildings(zone: Zone, root: Node3D) -> void:
	var listed: Array = []
	for piece: Dictionary in zone.building_pieces:
		listed.append({ "id": piece.id, "kind": piece.kind, "movable": piece.movable, "move": piece.move,
			"pivot": piece.pivot, "hull": piece.hull })
		if not piece.has("surfaces"):
			continue
		var mesh := ArrayMesh.new()
		for color: Color in piece.surfaces:
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = piece.surfaces[color][0]
			arrays[Mesh.ARRAY_NORMAL] = piece.surfaces[color][1]
			if (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
				continue
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(mesh.get_surface_count() - 1, Props.material(color))
		if mesh.get_surface_count() == 0:
			continue
		var view := MeshInstance3D.new()
		view.name = str(piece.id).validate_node_name()
		view.mesh = mesh
		view.set_meta("building_id", piece.id)
		root.add_child(view)
		view.owner = root
	root.set_meta("buildings", listed)


func _place(copy: GeometryInstance3D, from: GeometryInstance3D, root: Node3D) -> void:
	copy.name = "%s_%d" % [from.name, root.get_child_count()]
	root.add_child(copy)
	copy.owner = root
	copy.transform = from.global_transform


## A character material without its gear patterns, which a headless run
## can't keep (an empty Texture2DArray); the editor gives them back.
static func _without_patterns(material: Material) -> Material:
	var shader := material as ShaderMaterial
	if shader == null or shader.get_shader_parameter("gear_patterns") == null:
		return material
	var copy := shader.duplicate() as ShaderMaterial
	copy.set_shader_parameter("gear_patterns", null)
	return copy
