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

const PREVIEW_DIR := "res://build/zone_preview/"
const BAKE_SCENE := "res://tools/zones/zone_preview.tscn"
const LEVELS_DIR := "res://scenes/levels/"
## Seconds after the last change before the preview is baked again.
static var BAKE_WAIT := 3.0
## Seconds between checks for layout edits made in the Inspector.
static var CHECK_EVERY := 0.5
## Yards the names float over the ground.
static var LABEL_LIFT := 4.0

enum Menu { REFRESH, SHOW_PREVIEW, SHOW_NAMES, ADD_POINT = 10, DELETE, ADD = 100 }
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
## A handle is being dragged: no saving until it's let go.
var dragging := false
var _saved := ""
var _check_left := 0.0
var _bake_pid := -1
var _bake_at := -1.0
var _show_preview := true
var _show_names := true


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
	popup.add_separator()
	var add := PopupMenu.new()
	add.name = "Add"
	for i in ADDABLE.size():
		add.add_item(ADDABLE[i][0], Menu.ADD + i)
	add.id_pressed.connect(_on_menu)
	popup.add_child(add)
	popup.add_submenu_node_item("Add at View Centre", add)
	popup.add_item("Add Point After Selected (road, stream)", Menu.ADD_POINT)
	popup.add_item("Delete Selected", Menu.DELETE)
	popup.id_pressed.connect(_on_menu)
	add_control_to_container(CONTAINER_SPATIAL_EDITOR_MENU, menu)
	scene_changed.connect(_on_scene_changed)
	_on_scene_changed(EditorInterface.get_edited_scene_root())


func _exit_tree() -> void:
	_forget_zone()
	remove_node_3d_gizmo_plugin(gizmo_plugin)
	remove_control_from_container(CONTAINER_SPATIAL_EDITOR_MENU, menu)
	menu.queue_free()


func _forget_zone() -> void:
	if is_instance_valid(preview):
		preview.queue_free()
	preview = null
	labels = null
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
	if preview == null or _preview_stale():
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
	update_labels()
	zone_root.update_gizmos()


## Bakes the zone's preview again in a headless run of the game (about a
## minute for a big zone); the new one shows when it's done.
func bake() -> void:
	if layout_key == "" or _bake_pid > 0 and OS.is_process_running(_bake_pid):
		_bake_at = Time.get_ticks_msec() / 1000.0 + BAKE_WAIT
		return
	var args := PackedStringArray([
		"--headless", "--path", ProjectSettings.globalize_path("res://"), BAKE_SCENE, "--",
		"--zone=" + layout_key, "--save=" + ProjectSettings.globalize_path(PREVIEW_DIR + "bake_save.json"),
	])
	_bake_pid = OS.create_process(OS.get_executable_path(), args)
	_bake_at = -1.0
	menu.text = "Zone (building preview...)"
	print("Zone Editor: building %s's preview" % layout_key)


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
	if _bake_pid > 0 and not OS.is_process_running(_bake_pid):
		_bake_pid = -1
		menu.text = "Zone"
		_load_preview()
	if _bake_at > 0.0 and Time.get_ticks_msec() / 1000.0 >= _bake_at:
		bake()
	_check_left -= delta
	if _check_left <= 0.0 and layout and not dragging:
		_check_left = CHECK_EVERY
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
	update_labels()
	_bake_at = Time.get_ticks_msec() / 1000.0 + BAKE_WAIT


## Called when the layout changed (handles let go, undo and redo).
func layout_changed() -> void:
	if zone_root:
		zone_root.update_gizmos()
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
			labels.add_child(label)


## An entry was picked by its handle: it's shown in the Inspector.
func select(list: String, index: int) -> void:
	var entries: Array = gizmo_plugin.entries(list)
	if index >= entries.size():
		return
	if selected != [list, index]:
		selected = [list, index]
		var entry = entries[index]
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
		Menu.ADD_POINT:
			_add_point()
		Menu.DELETE:
			_delete_selected()
		_:
			if id >= Menu.ADD and id < Menu.ADD + ADDABLE.size():
				_add(ADDABLE[id - Menu.ADD][1])


func _set_list(list: String, value: Variant, action: String) -> void:
	var undo := get_undo_redo()
	undo.create_action(action, UndoRedo.MERGE_DISABLE, layout)
	undo.add_do_property(layout, list, value)
	undo.add_undo_property(layout, list, layout.get(list))
	undo.add_do_method(self, "layout_changed")
	undo.add_undo_method(self, "layout_changed")
	undo.commit_action()


## A new entry at the middle of the 3D view, sized to be seen.
func _add(list: String) -> void:
	var at = _view_centre()
	if at == null:
		push_warning("Zone Editor: point the 3D view at the ground first")
		return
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
		"enclosures":
			entry = ZoneEnclosure.new()
			entry.name = "New walled place"
			entry.least = point - Vector2(10, 10)
			entry.most = point + Vector2(10, 10)
			entry.outside = point + Vector2(0, 12)
			entry.inside = point + Vector2(0, 8)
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
