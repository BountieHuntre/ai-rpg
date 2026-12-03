@tool
extends EditorPlugin
## Places a zone's layout in the 3D view. Open a zone's scene
## (scenes/levels/<zone>/<zone>.tscn) and the zone as the game builds it shows
## behind its NPCs (a preview baked by tools/zones/zone_preview.gd into
## build/zone_preview/, never saved in the scene), with its layout
## (data/zones/<zone>.tres) drawn over it: places, flats, hills, woods,
## spawns, chests, quest objects, spell focuses, walled places, roads and the
## stream. Select the zone (click its ground) and drag their handles: the
## middle moves one, the rim sizes it. The Zone menu adds and deletes them
## and builds the preview again. Changes save the layout at once (undo with
## Ctrl+Z), a running game rebuilds the zone live (ContentWatch), and the
## preview is baked again a moment later so buildings follow their flats.
## Clicking the preview selects the zone, and its collision lets the
## editor's Snap Object to Floor (Page Down) put NPCs on the ground.
## Creatures stand where their spawns put them in the game, moved and
## counted again as the spawns change. The baker keeps running while a zone
## is open (--serve), rebuilding a zone whose layout is saved in a few
## seconds, and the preview is swapped in when its file changes.

const PREVIEW_DIR := "res://build/zone_preview/"
const BAKE_SCENE := "res://tools/zones/zone_preview.tscn"
const LEVELS_DIR := "res://scenes/levels/"
## Seconds between checks for layout edits made in the Inspector, and for
## a new preview.
static var CHECK_EVERY := 0.2
## Yards the names float over the ground.
static var LABEL_LIFT := 4.0
## Names whose spots are nearer than this (yards) are stacked, not overlaid.
static var LABEL_NEAR := 6.0
## Pixels between stacked names.
static var LABEL_STACK := 34.0

enum Menu { REFRESH, SHOW_PREVIEW, SHOW_NAMES, SHOW_ALL, ADD_POINT = 10, DELETE, SELECT_INSIDE, CLEAR_GROUP, DETACH, ADD = 100, SHOW = 200, ADD_PLACED = 300 }
## The Show Kinds menu's names for the layout's lists.
const KIND_NAMES := {
	"places": "Places", "woods": "Woods", "hills": "Hills", "flats": "Flats", "roads": "Roads",
	"stream": "Stream", "enclosures": "Walled Places", "spawns": "Spawns", "chests": "Chests",
	"quest_objects": "Quest Objects", "spell_focuses": "Spell Focuses", "buildings": "Buildings and Props", "placed": "Added Buildings", "npcs": "NPCs",
}
## What the Zone menu's Add makes: label, layout list, resource class.
const ADDABLE := [
	["Place", "places"], ["Flat", "flats"], ["Hill", "hills"], ["Wood", "woods"], ["Spawn", "spawns"],
	["Chest", "chests"], ["Spell Focus", "spell_focuses"], ["Road", "roads"], ["Walled Place", "enclosures"],
]

const Gizmo := preload("res://addons/zone_editor/layout_gizmo.gd")

var gizmo_plugin: EditorNode3DGizmoPlugin
var menu: MenuButton
## The zone scene open (its root), its layout and key, while one is.
var zone_root: Node3D
var layout: ZoneLayout
var layout_key := ""
var preview: Node3D
var labels: Node3D
## The height grid of the preview (zone_preview.gd's metadata).
var _corner := Vector2.ZERO
var _step := 2.0
var _count := 0
var _heights := PackedFloat32Array()
## The entry last picked by its handle: [list, index].
var selected: Array = []
## The group Shift-clicking gathers, moved and turned together: [list, index]
## each (layout_gizmo.gd, layout_group.gd).
var group: Array = []
## The scene's NPCs, as last listed (their handles' order).
var _npcs: Array = []
## A handle is being dragged: no saving until it's let go.
var dragging := false
var _saved := ""
var _check_left := 0.0
## The baker (zone_preview.tscn --serve) and the zones it has built.
var _bake_pid := -1
var _baking_keys: Array = []
var _bake_started := 0
## When the preview loaded was saved.
var _preview_time := 0
## The preview's movable buildings and props: { id, kind, pivot, hull, move
## (the one it was built with), nodes: [[node, its transform as loaded]] }.
var building_list: Array = []
## The preview's added buildings: [{ entry (the ZonePlaced it was built
## from), move, nodes }].
var _placed_nodes: Array = []
## Creatures shown, by "group_number": [entry, node].
var _creatures := {}
var _creature_root: Node3D
var _show_preview := true
var _show_names := true
## Kinds of layout entry turned off in the Show Kinds menu (kept for the project).
var hidden := {}
var _show_menu: PopupMenu


func _enter_tree() -> void:
	gizmo_plugin = Gizmo.new(self)
	add_node_3d_gizmo_plugin(gizmo_plugin)
	menu = MenuButton.new()
	menu.text = "Zone"
	menu.flat = true
	menu.visible = false
	var popup := menu.get_popup()
	popup.add_item("Refresh Preview", Menu.REFRESH)
	popup.add_check_item("Show Preview", Menu.SHOW_PREVIEW)
	popup.set_item_checked(popup.get_item_index(Menu.SHOW_PREVIEW), true)
	popup.add_check_item("Show Names", Menu.SHOW_NAMES)
	popup.set_item_checked(popup.get_item_index(Menu.SHOW_NAMES), true)
	_show_menu = PopupMenu.new()
	_show_menu.name = "Show"
	_show_menu.hide_on_checkable_item_selection = false
	for list in EditorInterface.get_editor_settings().get_project_metadata("zone_editor", "hidden", []):
		hidden[list] = true
	for i in Gizmo.LISTS.size():
		var list: String = Gizmo.LISTS[i]
		_show_menu.add_check_item(KIND_NAMES[list], Menu.SHOW + i)
		_show_menu.set_item_checked(i, not hidden.has(list))
	_show_menu.add_separator()
	_show_menu.add_item("Show All", Menu.SHOW_ALL)
	_show_menu.id_pressed.connect(_on_menu)
	popup.add_child(_show_menu)
	popup.add_submenu_node_item("Show Kinds", _show_menu)
	popup.add_separator()
	var add := PopupMenu.new()
	add.name = "Add"
	for i in ADDABLE.size():
		add.add_item(ADDABLE[i][0], Menu.ADD + i)
	add.id_pressed.connect(_on_menu)
	popup.add_child(add)
	popup.add_submenu_node_item("Add at View Centre", add)
	var add_building := PopupMenu.new()
	add_building.name = "AddBuilding"
	for i in ZonePlaced.SIZES.size():
		add_building.add_item(String(ZonePlaced.SIZES.keys()[i]).capitalize(), Menu.ADD_PLACED + i)
	add_building.id_pressed.connect(_on_menu)
	popup.add_child(add_building)
	popup.add_submenu_node_item("Add Building at View Centre", add_building)
	popup.add_item("Add Point After Selected (road, stream)", Menu.ADD_POINT)
	popup.add_item("Delete Selected (a building: put it back)", Menu.DELETE)
	popup.add_separator()
	popup.add_item("Select Everything Inside (picked circle or walled place)", Menu.SELECT_INSIDE)
	popup.add_item("Clear Group (Shift-click handles to group them)", Menu.CLEAR_GROUP)
	popup.add_item("Detach / Attach Picked NPC or Walled Place (from its building)", Menu.DETACH)
	popup.id_pressed.connect(_on_menu)
	add_control_to_container(CONTAINER_SPATIAL_EDITOR_MENU, menu)
	scene_changed.connect(_on_scene_changed)
	EditorInterface.get_inspector().property_edited.connect(_on_property_edited)
	_on_scene_changed(EditorInterface.get_edited_scene_root())


func _exit_tree() -> void:
	EditorInterface.get_inspector().property_edited.disconnect(_on_property_edited)
	_stop_baker()
	_forget_zone()
	remove_node_3d_gizmo_plugin(gizmo_plugin)
	remove_control_from_container(CONTAINER_SPATIAL_EDITOR_MENU, menu)
	menu.queue_free()


func _forget_zone() -> void:
	if is_instance_valid(preview):
		preview.queue_free()
	preview = null
	labels = null
	_creature_root = null
	_creatures.clear()
	zone_root = null
	layout = null
	selected = []
	_heights = PackedFloat32Array()


func _on_scene_changed(root: Node) -> void:
	if root == zone_root and root != null:
		return
	_forget_zone()
	menu.visible = false
	if not root is Node3D or not root.scene_file_path.begins_with(LEVELS_DIR):
		return
	var key := root.scene_file_path.get_base_dir().get_file()
	var path := ZoneLayouts.DIR + key + ".tres"
	if not ResourceLoader.exists(path):
		return
	zone_root = root
	layout_key = key
	layout = load(path)
	_saved = _snapshot()
	menu.visible = true
	_load_preview()
	# The baker serves this zone unless it was started before its scripts
	# changed or for a region without it.
	if preview == null or _preview_stale() or not _baker_running() or not layout_key in _baking_keys:
		bake()
	zone_root.update_gizmos()


## The zone's preview from its baked file, behind the scene (not saved in it).
func _load_preview() -> void:
	if is_instance_valid(preview):
		preview.queue_free()
	preview = null
	labels = null
	var path := PREVIEW_DIR + layout_key + ".scn"
	if not FileAccess.file_exists(path) or zone_root == null:
		return
	var packed := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if packed == null:
		return
	_preview_time = FileAccess.get_modified_time(path)
	preview = packed.instantiate()
	# Trees and rocks: their copies' places, kept beside them by the bake.
	for node in preview.find_children("*", "MultiMeshInstance3D", true, false):
		var kept: Array = node.get_meta("transforms", [])
		var multimesh: MultiMesh = (node as MultiMeshInstance3D).multimesh
		if multimesh and kept.size() == multimesh.instance_count:
			for i in kept.size():
				multimesh.set_instance_transform(i, kept[i])
	preview.name = "ZonePreview (not saved)"
	_corner = preview.get_meta("corner", Vector2.ZERO)
	_step = preview.get_meta("step", 2.0)
	_count = preview.get_meta("count", 0)
	_heights = preview.get_meta("heights", PackedFloat32Array())
	labels = Node3D.new()
	labels.name = "Names"
	preview.add_child(labels)
	zone_root.add_child(preview)
	preview.visible = _show_preview
	labels.visible = _show_names
	# The creatures' gear patterns, which the bake can't keep.
	var looks := preview.get_node_or_null("CreatureLooks")
	if looks:
		for mesh: MeshInstance3D in looks.find_children("*", "MeshInstance3D", true, false):
			var material := mesh.material_override as ShaderMaterial
			if material and material.shader and material.shader.resource_path.ends_with("character.gdshader"):
				material.set_shader_parameter("gear_patterns", HumanoidModel._gear_patterns())
	_list_buildings()
	update_placed()
	_creatures.clear()
	_creature_root = Node3D.new()
	_creature_root.name = "Creatures"
	preview.add_child(_creature_root)
	update_creatures()
	update_labels()
	zone_root.update_gizmos()


## Starts the baker for the zone open (about a minute for a big zone before
## the first preview), stopping one already running. It stays running,
## saving the preview again whenever the layout or edits are saved.
func bake() -> void:
	if layout_key == "":
		return
	_stop_baker()
	var args := PackedStringArray([
		"--headless", "--path", ProjectSettings.globalize_path("res://"), BAKE_SCENE, "--",
		"--zone=" + layout_key, "--save=" + ProjectSettings.globalize_path(PREVIEW_DIR + "bake_save.json"),
		"--serve", "--editor-pid=%d" % OS.get_process_id(),
	])
	_bake_pid = OS.create_process(OS.get_executable_path(), args)
	_bake_started = int(Time.get_unix_time_from_system())
	_baking_keys = [layout_key]
	menu.text = "Zone (building preview...)"
	print("Zone Editor: building %s's preview" % layout_key)


func _baker_running() -> bool:
	return _bake_pid > 0 and OS.is_process_running(_bake_pid)


func _stop_baker() -> void:
	if _baker_running():
		OS.kill(_bake_pid)
	_bake_pid = -1
	_baking_keys = []


## Whether the zone's script or layout changed since its preview was baked.
func _preview_stale() -> bool:
	var baked := FileAccess.get_modified_time(PREVIEW_DIR + layout_key + ".scn")
	var script_path := zone_root.scene_file_path.get_basename() + ".gd"
	for path in [layout.resource_path, script_path, zone_root.scene_file_path, "res://scenes/levels/zone.gd"]:
		if FileAccess.file_exists(path) and FileAccess.get_modified_time(path) > baked:
			return true
	return false


func _process(delta: float) -> void:
	if zone_root != null and not is_instance_valid(zone_root):
		_forget_zone()
		menu.visible = false
	elif zone_root != null:
		# The menu only over the zone's own tab.
		menu.visible = EditorInterface.get_edited_scene_root() == zone_root
	_check_left -= delta
	if _check_left <= 0.0 and layout and not dragging:
		_check_left = CHECK_EVERY
		# A new preview from the baker.
		var path := PREVIEW_DIR + layout_key + ".scn"
		var time := FileAccess.get_modified_time(path) if FileAccess.file_exists(path) else 0
		if time > _preview_time and time >= _bake_started:
			menu.text = "Zone"
			_load_preview()
		if _bake_pid > 0 and not _baker_running():
			_bake_pid = -1
			menu.text = "Zone"
		# Edits made anywhere (handles, the Inspector, undo) are saved here.
		if _snapshot() != _saved:
			_save()


func _snapshot() -> String:
	return var_to_str(layout.tables()) if layout else ""


func _save() -> void:
	_saved = _snapshot()
	ResourceSaver.save(layout, layout.resource_path)
	if zone_root:
		zone_root.update_gizmos()
	update_buildings()
	update_placed()
	update_creatures()
	update_labels()
	# The baker rebuilds it from the saved file (ContentWatch).
	if not _baker_running():
		bake()


## A value changed in the Inspector: if it's the layout's or one of its
## entries', its circles, names and creatures are drawn again at once (it's
## saved at the next check).
func _on_property_edited(_property: String) -> void:
	if layout == null:
		return
	var edited := EditorInterface.get_inspector().get_edited_object()
	if edited == layout:
		layout_changed()
		return
	for list: String in Gizmo.LISTS:
		if list != "stream" and edited in (layout.get(list) as Array):
			layout_changed()
			return


## Called when the layout changed (handles let go, undo and redo).
func layout_changed() -> void:
	if zone_root:
		zone_root.update_gizmos()
	update_buildings()
	update_placed()
	update_creatures()
	update_labels()


## The ground's height as the game builds it (the preview's grid), or 0.
func ground_y(x: float, z: float) -> float:
	if _count < 2:
		return 0.0
	var fx := clampf((x - _corner.x) / _step, 0.0, _count - 1.001)
	var fz := clampf((z - _corner.y) / _step, 0.0, _count - 1.001)
	var cx := int(fx)
	var cz := int(fz)
	var tx := fx - cx
	var tz := fz - cz
	var a := lerpf(_heights[cz * _count + cx], _heights[cz * _count + cx + 1], tx)
	var b := lerpf(_heights[(cz + 1) * _count + cx], _heights[(cz + 1) * _count + cx + 1], tx)
	return lerpf(a, b, tz)


## Where a ray from the camera through a point on screen meets the ground,
## or null.
func ray_to_ground(camera: Camera3D, screen: Vector2) -> Variant:
	var from := camera.project_ray_origin(screen)
	var dir := camera.project_ray_normal(screen)
	if _count < 2:
		if absf(dir.y) < 0.0001:
			return null
		var t := -from.y / dir.y
		return from + dir * t if t > 0.0 else null
	var step := 1.0
	var last := 0.0
	var t := 0.0
	while t < 4000.0:
		var p := from + dir * t
		if p.y <= ground_y(p.x, p.z):
			# Narrow it down between the last point above and this one.
			var low := last
			var high := t
			for i in 12:
				var mid := (low + high) / 2.0
				var q := from + dir * mid
				if q.y <= ground_y(q.x, q.z):
					high = mid
				else:
					low = mid
			var hit := from + dir * high
			return Vector3(hit.x, ground_y(hit.x, hit.z), hit.z)
		last = t
		t += step
		step = minf(step * 1.05, 8.0)
	return null


## The names of the layout's entries over the ground.
func update_labels() -> void:
	if labels == null or layout == null:
		return
	for child in labels.get_children():
		child.free()
	# Names already placed, to stack the next one near them above them.
	var placed: Array[Vector2] = []
	for list: String in Gizmo.LISTS:
		var entries: Array = gizmo_plugin.entries(list)
		for i in entries.size():
			var text: String = gizmo_plugin.label_of(list, entries[i])
			var at: Vector2 = gizmo_plugin.anchor(list, entries[i])
			if text == "" or is_nan(at.x):
				continue
			var label := Label3D.new()
			label.text = text
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			label.no_depth_test = true
			label.fixed_size = true
			label.pixel_size = 0.0012
			label.font_size = 28
			label.outline_size = 8
			label.modulate = Gizmo.COLORS[list].lightened(0.35)
			label.position = Vector3(at.x, ground_y(at.x, at.y) + LABEL_LIFT, at.y)
			var below := 0
			for other in placed:
				if other.distance_to(at) < LABEL_NEAR:
					below += 1
			label.offset.y = below * LABEL_STACK
			placed.append(at)
			labels.add_child(label)


## The preview's buildings and props that can be moved, with their nodes.
func _list_buildings() -> void:
	building_list = []
	var nodes := {}
	for node: Node in preview.find_children("*", "MeshInstance3D", true, false):
		if node.has_meta("building_id"):
			var id: String = node.get_meta("building_id")
			if not nodes.has(id):
				nodes[id] = []
			nodes[id].append([node, (node as Node3D).transform])
	# Added ones by their entry ("Placed/P3/..."), all moved as one.
	_placed_nodes = []
	var by_index := {}
	for building: Dictionary in preview.get_meta("buildings", []):
		var id: String = building.id
		if not id.begins_with(Zone.PLACED_NODE + "/P"):
			continue
		var index := id.trim_prefix(Zone.PLACED_NODE + "/P").get_slice("/", 0).to_int()
		if index >= layout.placed.size() or not nodes.has(id):
			continue
		if not by_index.has(index):
			by_index[index] = { "entry": layout.placed[index], "move": building.move, "nodes": [] }
			_placed_nodes.append(by_index[index])
		by_index[index].nodes.append_array(nodes[id])
	for building: Dictionary in preview.get_meta("buildings", []):
		if String(building.id).begins_with(Zone.PLACED_NODE + "/"):
			continue
		if building.movable and nodes.has(building.id):
			var entry := building.duplicate()
			entry.nodes = nodes[building.id]
			building_list.append(entry)
	update_buildings()


## A building's move in the layout, made (unsaved till let go) when `make`.
func building_move(id: String, make := false) -> ZoneBuilding:
	if layout == null:
		return null
	for moved: ZoneBuilding in layout.buildings:
		if moved.id == id:
			return moved
	if not make:
		return null
	for building: Dictionary in building_list:
		if building.id == id:
			var moved := ZoneBuilding.new()
			moved.id = id
			moved.pivot = building.pivot
			layout.buildings.append(moved)
			return moved
	return null


## Moves the preview's buildings to where their moves put them now (the
## preview was built with the moves of its time).
func update_buildings() -> void:
	var ground := Callable(self, "ground_y")
	for building: Dictionary in building_list:
		var moved := building_move(building.id)
		var now := moved.move(ground) if moved else Transform3D.IDENTITY
		var shift := now * (building.move as Transform3D).affine_inverse()
		for pair: Array in building.nodes:
			if is_instance_valid(pair[0]):
				(pair[0] as Node3D).transform = shift * (pair[1] as Transform3D)


## Moves the preview's added buildings to where their entries put them now,
## and hides those deleted since it was built.
func update_placed() -> void:
	var ground := Callable(self, "ground_y")
	for placed: Dictionary in _placed_nodes:
		var entry: ZonePlaced = placed.entry
		var gone := layout == null or not layout.placed.has(entry)
		var shift := Transform3D.IDENTITY if gone else entry.place(ground) * (placed.move as Transform3D).affine_inverse()
		for pair: Array in placed.nodes:
			if is_instance_valid(pair[0]):
				(pair[0] as Node3D).visible = not gone
				(pair[0] as Node3D).transform = shift * (pair[1] as Transform3D)


## Each spawn's creatures where the game puts them (Zone.spawn_creatures:
## one generator seeded with the zone's seed, drawn from group by group, a
## point in the circle tried until it's out of the water; groups moved into
## a cave stand on its spots), as copies of their looks from the preview.
func update_creatures() -> void:
	if _creature_root == null or layout == null or preview == null:
		return
	_creature_root.visible = not hidden.has("spawns")
	var looks := preview.get_node_or_null("CreatureLooks")
	var water: float = preview.get_meta("water_level", -1000.0)
	var caves: Dictionary = preview.get_meta("cave_spawns", {})
	var rng := RandomNumberGenerator.new()
	rng.seed = preview.get_meta("spawn_seed", 0)
	var seen := {}
	for group in layout.spawns.size():
		var spawn: ZoneSpawn = layout.spawns[group]
		var cave: Array = caves.get(group, [])
		# The cave's spots, while the group is where the cave took it from.
		var spots: PackedVector3Array = cave[1] if cave.size() == 2 and cave[0] == spawn.center else PackedVector3Array()
		for i in spawn.count:
			var point := spawn.center
			for attempt in 20:
				var angle := rng.randf() * TAU
				point = spawn.center + Vector2(cos(angle), sin(angle)) * sqrt(rng.randf()) * spawn.radius
				if ground_y(point.x, point.y) > water + 0.3:
					break
			var at := Vector3(point.x, ground_y(point.x, point.y), point.y)
			if not spots.is_empty():
				at = spots[i % spots.size()]
			var key := "%d_%d" % [group, i]
			seen[key] = true
			var shown: Array = _creatures.get(key, [])
			if shown.is_empty() or shown[0] != spawn.entry or not is_instance_valid(shown[1]):
				if shown.size() == 2 and is_instance_valid(shown[1]):
					shown[1].free()
				var look := looks.get_node_or_null(str(spawn.entry)) if looks else null
				var node: Node3D = look.duplicate() if look else _marker()
				node.visible = true
				_creature_root.add_child(node)
				shown = [spawn.entry, node]
				_creatures[key] = shown
			shown[1].position = at
	for key in _creatures.keys():
		if not seen.has(key):
			if is_instance_valid(_creatures[key][1]):
				_creatures[key][1].free()
			_creatures.erase(key)


## A creature whose look the preview hasn't got yet (a new kind in a spawn,
## till the baker's next preview).
func _marker() -> Node3D:
	var mesh := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	var material := StandardMaterial3D.new()
	material.albedo_color = Gizmo.COLORS["spawns"]
	capsule.material = material
	mesh.mesh = capsule
	var node := Node3D.new()
	node.add_child(mesh)
	mesh.position.y = 0.9
	return node


## An entry was picked by its handle: it's shown in the Inspector.
func select(list: String, index: int) -> void:
	var entries: Array = gizmo_plugin.entries(list)
	if index >= entries.size():
		return
	if selected != [list, index]:
		selected = [list, index]
		var entry = entries[index]
		if list in ["buildings", "placed"]:
			# Its turning (and sizing) handles show.
			zone_root.update_gizmos.call_deferred()
		if list == "buildings":
			entry = building_move(entry.id)
		if entry is Resource:
			EditorInterface.inspect_object(entry, "", true)


func _view_centre() -> Variant:
	var viewport := EditorInterface.get_editor_viewport_3d(0)
	var camera := viewport.get_camera_3d()
	if camera == null:
		return null
	return ray_to_ground(camera, viewport.get_visible_rect().size / 2.0)


func _on_menu(id: int) -> void:
	if layout == null:
		return
	var popup := menu.get_popup()
	match id:
		Menu.REFRESH:
			bake()
		Menu.SHOW_PREVIEW:
			_show_preview = not _show_preview
			popup.set_item_checked(popup.get_item_index(id), _show_preview)
			if preview:
				preview.visible = _show_preview
		Menu.SHOW_NAMES:
			_show_names = not _show_names
			popup.set_item_checked(popup.get_item_index(id), _show_names)
			if labels:
				labels.visible = _show_names
		Menu.SHOW_ALL:
			hidden.clear()
			_kinds_changed()
		Menu.ADD_POINT:
			_add_point()
		Menu.DELETE:
			clear_group()
			_delete_selected()
		Menu.SELECT_INSIDE:
			select_inside()
		Menu.CLEAR_GROUP:
			clear_group()
		Menu.DETACH:
			toggle_detached()
		_:
			if id >= Menu.SHOW and id < Menu.SHOW + Gizmo.LISTS.size():
				var list: String = Gizmo.LISTS[id - Menu.SHOW]
				if hidden.has(list):
					hidden.erase(list)
				else:
					hidden[list] = true
				_kinds_changed()
			elif id >= Menu.ADD_PLACED and id < Menu.ADD_PLACED + ZonePlaced.SIZES.size():
				_add("placed", ZonePlaced.SIZES.keys()[id - Menu.ADD_PLACED])
			elif id >= Menu.ADD and id < Menu.ADD + ADDABLE.size():
				_add(ADDABLE[id - Menu.ADD][1])


## The Show Kinds menu changed: redraw, and remember it for the project.
func _kinds_changed() -> void:
	for i in Gizmo.LISTS.size():
		_show_menu.set_item_checked(i, not hidden.has(Gizmo.LISTS[i]))
	EditorInterface.get_editor_settings().set_project_metadata("zone_editor", "hidden", hidden.keys())
	if selected.size() == 2 and hidden.has(selected[0]):
		selected = []
	layout_changed()


func _set_list(list: String, value: Variant, action: String) -> void:
	var undo := get_undo_redo()
	undo.create_action(action, UndoRedo.MERGE_DISABLE, layout)
	undo.add_do_property(layout, list, value)
	undo.add_undo_property(layout, list, layout.get(list))
	undo.add_do_method(self, "layout_changed")
	undo.add_undo_method(self, "layout_changed")
	undo.commit_action()


## A new entry at the middle of the 3D view, sized to be seen.
## The scene's NPCs (its own Npc nodes), listed again each redraw.
func npcs() -> Array:
	if zone_root == null:
		return []
	if not dragging:
		_npcs = zone_root.find_children("*", "Node3D", true, true).filter(
			func(node: Node) -> bool: return node is Npc and node.owner == zone_root)
	return _npcs


## An NPC's or walled place's name in the layout's `detached`.
func member_key(list: String, entry: Variant) -> String:
	if list == "npcs":
		return "npc:" + String(zone_root.get_path_to(entry))
	if list == "enclosures":
		return "enclosure:" + (entry.name if entry.name != "" else str(entry.least))
	return ""


## Whether an NPC or walled place stays put when the building it stands in
## moves.
func is_detached(list: String, entry: Variant) -> bool:
	return layout != null and layout.detached.has(member_key(list, entry))


## The picked NPC or walled place stops going with its building, or goes
## with it again.
func toggle_detached() -> void:
	if selected.size() != 2 or not selected[0] in ["npcs", "enclosures"]:
		push_warning("Zone Editor: pick an NPC or a walled place first (click its handle)")
		return
	var list_entries: Array = gizmo_plugin.entries(selected[0])
	if selected[1] >= list_entries.size():
		return
	var key := member_key(selected[0], list_entries[selected[1]])
	var now := layout.detached.duplicate()
	if now.has(key):
		now.remove_at(now.find(key))
		print("Zone Editor: %s goes with its building again" % key)
	else:
		now.append(key)
		print("Zone Editor: %s stays put when its building moves" % key)
	var undo := get_undo_redo()
	undo.create_action("Detach or attach zone NPC", UndoRedo.MERGE_DISABLE, layout)
	undo.add_do_property(layout, "detached", now)
	undo.add_undo_property(layout, "detached", layout.detached)
	undo.add_do_method(self, "layout_changed")
	undo.add_undo_method(self, "layout_changed")
	undo.commit_action()


## Shift-click: an entry joins the group, or leaves it.
func toggle_group(list: String, index: int) -> void:
	var key := [list, index]
	if group.has(key):
		group.erase(key)
	else:
		# The entry picked before joins too, so Shift-clicking a second one
		# groups the two.
		if group.is_empty() and selected.size() == 2 and selected != key:
			group.append(selected.duplicate())
		group.append(key)
	print("Zone Editor: %d in the group" % group.size())
	if zone_root:
		zone_root.update_gizmos.call_deferred()


func clear_group() -> void:
	if group.is_empty():
		return
	group = []
	if zone_root:
		zone_root.update_gizmos.call_deferred()


## The group becomes everything inside the circle or walled place last
## picked (and it): entries whose middle is in it, roads wholly in it, NPCs.
func select_inside() -> void:
	if selected.size() != 2 or layout == null:
		push_warning("Zone Editor: pick a circle (a place, flat, wood, hill or spawn) or a walled place first")
		return
	var outer = gizmo_plugin.entries(selected[0])[selected[1]] if selected[1] < gizmo_plugin.entries(selected[0]).size() else null
	var inside: Callable
	if outer is ZoneEnclosure:
		var box := Rect2(outer.least, outer.most - outer.least)
		inside = func(point: Vector2) -> bool: return box.has_point(point)
	elif outer is Object and "radius" in outer:
		var middle: Vector2 = outer.center
		var radius: float = outer.radius
		inside = func(point: Vector2) -> bool: return point.distance_to(middle) <= radius
	else:
		push_warning("Zone Editor: pick a circle (a place, flat, wood, hill or spawn) or a walled place first")
		return
	group = [selected.duplicate()]
	for list: String in Gizmo.LISTS:
		if list == "stream":
			continue
		var list_entries: Array = gizmo_plugin.entries(list)
		for i in list_entries.size():
			if [list, i] == selected:
				continue
			var entry = list_entries[i]
			var points: Array = []
			match list:
				"roads":
					points = Array(entry.points)
				"enclosures":
					points = [entry.least, entry.most]
				"buildings":
					var moved := building_move(entry.id)
					points = [entry.pivot + (moved.offset if moved else Vector2.ZERO)]
				_:
					points = [gizmo_plugin.anchor(list, entry)]
			if not points.is_empty() and points.all(func(point: Vector2) -> bool: return inside.call(point)):
				group.append([list, i])
	print("Zone Editor: %d in the group" % group.size())
	zone_root.update_gizmos()


func _add(list: String, placed_kind := "") -> void:
	var at = _view_centre()
	if at == null:
		push_warning("Zone Editor: point the 3D view at the ground first")
		return
	if hidden.has(list):
		hidden.erase(list)
		_kinds_changed()
	var point := Vector2(at.x, at.z)
	var entry: Resource
	var near: Array = layout.get(list)
	# Creature and chest entries come from the one picked, else the first.
	var like: Resource = null
	if not near.is_empty():
		like = near[selected[1]] if selected.size() == 2 and selected[0] == list and selected[1] < near.size() else near[0]
	match list:
		"places", "woods":
			entry = ZonePlace.new()
			entry.name = "New place" if list == "places" else "New wood"
			entry.center = point
			entry.radius = 30.0
		"flats", "hills":
			entry = ZoneArea.new()
			entry.name = "New " + list.trim_suffix("s")
			entry.center = point
			entry.radius = 20.0
			entry.height = at.y if list == "flats" else 8.0
		"spawns", "chests":
			if like == null:
				push_warning("Zone Editor: this zone has no %s to copy the creature or chest from; add one in the Inspector" % list)
				return
			entry = like.duplicate()
			entry.center = point
			entry.name = "New " + str(like.name)
		"spell_focuses":
			if like == null:
				push_warning("Zone Editor: this zone has no spell focus to copy; add one in the Inspector")
				return
			entry = like.duplicate()
			entry.at = point
		"roads":
			entry = ZoneRoad.new()
			entry.name = "New road"
			entry.points = PackedVector2Array([point - Vector2(20, 0), point + Vector2(20, 0)])
		"placed":
			var added := ZonePlaced.new()
			added.kind = placed_kind
			added.size = ZonePlaced.SIZES[placed_kind]
			added.at = point
			# The style of the one picked, else the first.
			if like != null:
				added.style = like.style
			entry = added
		"enclosures":
			entry = ZoneEnclosure.new()
			entry.name = "New walled place"
			entry.least = point - Vector2(10, 10)
			entry.most = point + Vector2(10, 10)
			entry.outside = point + Vector2(0, 12)
			entry.inside = point + Vector2(0, 8)
	clear_group()
	var value: Array = near.duplicate()
	value.append(entry)
	_set_list(list, value, "Add zone " + list.trim_suffix("s"))
	select(list, value.size() - 1)


## A point after the picked one of a road or the stream, halfway to the next.
func _add_point() -> void:
	if selected.size() != 2 or not selected[0] in ["roads", "stream"]:
		push_warning("Zone Editor: drag a road's or the stream's point first, then add after it")
		return
	var list: String = selected[0]
	var entry: Object = layout if list == "stream" else layout.roads[selected[1]]
	var prop := "stream" if list == "stream" else "points"
	var points: PackedVector2Array = entry.get(prop)
	var at: int = gizmo_plugin.last_point
	if at < 0 or at >= points.size():
		at = points.size() - 1
	var next := points[at + 1] if at + 1 < points.size() else points[at] + (points[at] - points[at - 1] if at > 0 else Vector2(10, 0))
	var grown := points.duplicate()
	grown.insert(at + 1, (points[at] + next) / 2.0)
	var undo := get_undo_redo()
	undo.create_action("Add zone road point", UndoRedo.MERGE_DISABLE, layout)
	undo.add_do_property(entry, prop, grown)
	undo.add_undo_property(entry, prop, points)
	undo.add_do_method(self, "layout_changed")
	undo.add_undo_method(self, "layout_changed")
	undo.commit_action()
	gizmo_plugin.last_point = at + 1


func _delete_selected() -> void:
	if selected.size() != 2 or selected[0] == "stream":
		push_warning("Zone Editor: drag an entry's handle to pick it first")
		return
	var list: String = selected[0]
	if list == "buildings":
		# Put back where the code puts it.
		if selected[1] < building_list.size():
			var moved := building_move(building_list[selected[1]].id)
			if moved:
				var without := layout.buildings.duplicate()
				without.erase(moved)
				_set_list("buildings", without, "Put zone building back")
		return
	var entries: Array = layout.get(list)
	if selected[1] >= entries.size():
		return
	var entry = entries[selected[1]]
	if list == "flats" and str(entry.key) != "":
		push_warning("Zone Editor: the flat %s is placed by the zone's code (key %s); move it rather than delete it" % [entry.name, entry.key])
		return
	if list == "spawns" and selected[1] < entries.size() - 1:
		print("Zone Editor: spawns after it move up a place, so their creatures' names change (saved corpses of them are let go)")
	var value: Array = entries.duplicate()
	value.remove_at(selected[1])
	_set_list(list, value, "Delete zone " + list.trim_suffix("s"))
	selected = []
