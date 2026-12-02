extends Node
## Builds a zone as the game does and saves what it looks like for the
## editor (addons/zone_editor): build/zone_preview/<zone key>.scn, its ground,
## water, caves, buildings, trees and rocks with their collision, and a grid
## of the ground's heights (the root's metadata) for the layout handles. The
## zones joined to it are built too, so they're saved as well. Run by the
## editor's Zone menu (Refresh Preview), or by hand:
##   <console exe> --headless --path C:/ai-rpg res://tools/zones/zone_preview.tscn -- --zone=ashford_vale --save=build/zone_preview/bake_save.json
## Creatures, NPCs, nodes to gather, clutter, lights and effects are left
## out: the preview is the zone's lie of the land and what's built on it.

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
	GameState.player_state = { "continent": World.continent_of(zone_name), "zone": zone_name }
	var world: World = load("res://scenes/levels/world.tscn").instantiate()
	add_child(world)
	# Zones finish what they build over a frame or two.
	for i in 3:
		await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	for zone: Zone in world.zones:
		var path := OUT_DIR + zone.layout_key() + ".scn"
		var preview := _preview_of(zone)
		var packed := PackedScene.new()
		packed.pack(preview)
		var error := ResourceSaver.save(packed, path, ResourceSaver.FLAG_COMPRESS)
		print("zone_preview: %s -> %s (%s)" % [zone.zone_name, path, error_string(error)])
		preview.free()
	print("zone_preview: done in %d ms" % (Time.get_ticks_msec() - started))
	get_tree().quit()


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
	return root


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
			var copy := MeshInstance3D.new()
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


func _place(copy: GeometryInstance3D, from: GeometryInstance3D, root: Node3D) -> void:
	copy.name = "%s_%d" % [from.name, root.get_child_count()]
	root.add_child(copy)
	copy.owner = root
	copy.transform = from.global_transform
