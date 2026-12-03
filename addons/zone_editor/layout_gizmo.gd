@tool
extends EditorNode3DGizmoPlugin
## Draws a zone's layout over its ground (addons/zone_editor/plugin.gd) and
## gives each entry handles: a circle's middle moves it and a point on its
## rim sizes it, a road's or the stream's points move one by one, and a
## walled place has its two corners and its gate's outside and inside.
## Buildings and props (the preview's list of them) are drawn by their
## outline, with a handle in the middle to move one and, once it's picked,
## one beside it to turn it; dragging one makes or changes its ZoneBuilding (the layout's
## `buildings`), and its preview moves with it. Buildings added in the
## editor (the layout's `placed`) are outlined too, with a handle to move
## them and, once picked, ones to turn and size them. The scene's NPCs get a
## handle each. Shift-clicking handles gathers a group (plugin.group, drawn
## yellow): dragging any of them moves them all, and a building's turning
## handle turns them all about it (layout_group.gd). NPCs and walled places
## standing in a building (the smallest whose outline holds them) go with it
## when it's moved or turned, shown by a line to its middle, unless detached
## (the layout's `detached`, the Zone menu's Detach / Attach).

const Group := preload("res://addons/zone_editor/layout_group.gd")

## The layout's lists drawn, in drawing order.
const LISTS := ["places", "woods", "hills", "flats", "roads", "stream", "buildings", "placed", "enclosures", "spawns", "chests", "quest_objects", "spell_focuses", "npcs"]
const COLORS := {
	"places": Color(0.95, 0.95, 0.95), "woods": Color(0.3, 0.8, 0.3), "hills": Color(0.7, 0.5, 0.3),
	"flats": Color(1.0, 0.85, 0.2), "roads": Color(0.85, 0.7, 0.5), "stream": Color(0.4, 0.7, 1.0),
	"enclosures": Color(0.4, 0.5, 1.0), "spawns": Color(1.0, 0.3, 0.25), "chests": Color(1.0, 0.6, 0.1),
	"quest_objects": Color(0.2, 0.95, 0.95), "spell_focuses": Color(0.8, 0.4, 1.0),
	"buildings": Color(1.0, 0.55, 0.85), "placed": Color(0.55, 1.0, 0.7), "npcs": Color(0.75, 0.9, 1.0),
}
## Handles of the group's members.
const GROUP_COLOR := Color(1.0, 1.0, 0.1)
## Yards the lines are drawn over the ground.
static var LINE_LIFT := 0.5
## Segments of a circle.
static var CIRCLE_SEGMENTS := 48
## The radius drawn round a point entry (quest object, spell focus).
static var POINT_RADIUS := 2.0
## Handles nearer each other than this (yards) are fanned out round their
## shared spot, so each can be grabbed.
static var SHARED_SPOT := 2.0
## Yards from their shared spot that fanned-out handles sit, at least.
static var FAN_RADIUS := 4.0
## Yards a fanned handle's line is drawn from its spot.
static var FAN_LINE_LIFT := 0.5
## Yards past a building's outline its turning handle sits.
static var TURN_HANDLE_OUT := 1.5

var plugin: EditorPlugin
## The point of a road or the stream last dragged.
var last_point := -1
## Where each fanned handle is drawn from its real spot, by handle id.
var offsets := {}
## What goes with which building, as last worked out: "list:index" (an NPC
## or walled place) to [list, index] (a building or added building).
var _attached := {}
## The handle being dragged and its offset, kept while it's dragged.
var _drag_id := -1
var _drag_offset := Vector2.ZERO
## A Shift-click: it only joins or leaves the group, nothing moves.
var _shift_click := false
## The group (or one NPC) being dragged.
var _group: RefCounted = null


func _init(owner_plugin: EditorPlugin) -> void:
	plugin = owner_plugin
	for list: String in COLORS:
		create_material(list, COLORS[list], false, true)
	for list: String in COLORS:
		create_handle_material("handles_" + list)
	create_material("fan", Color(1, 1, 1, 0.6), false, true)
	create_handle_material("handles_group")
	create_material("attach", Color(1.0, 0.55, 0.85, 0.7), false, true)


func _get_gizmo_name() -> String:
	return "Zone Layout"


func _has_gizmo(node: Node3D) -> bool:
	return node.scene_file_path.begins_with("res://scenes/levels/")


## A list's entries (the stream is one entry, the layout itself).
func entries(list: String) -> Array:
	if plugin.layout == null or plugin.hidden.has(list):
		return []
	if list == "buildings":
		return plugin.building_list
	if list == "npcs":
		return plugin.npcs()
	if list == "stream":
		return [plugin.layout] if plugin.layout.stream.size() > 0 else []
	return plugin.layout.get(list)


func label_of(list: String, entry: Variant) -> String:
	match list:
		"stream", "buildings":
			return ""
		"spawns":
			return "%s x%d" % [entry.creature if entry.creature != "" else str(entry.entry), entry.count]
		"quest_objects":
			return str(entry.node_name)
		"placed":
			return entry.name if entry.name != "" else entry.kind
		"npcs":
			return str(entry.name)
		"flats":
			return str(entry.name) + (" [%s]" % entry.key if str(entry.key) != "" else "")
	return str(entry.name)


## Where an entry's name goes.
func anchor(list: String, entry: Variant) -> Vector2:
	match list:
		"roads":
			return entry.points[entry.points.size() / 2] if entry.points.size() > 0 else Vector2(NAN, NAN)
		"stream", "buildings":
			return Vector2(NAN, NAN)
		"enclosures":
			return (entry.least + entry.most) / 2.0
		"quest_objects", "spell_focuses", "placed":
			return entry.at
		"npcs":
			return Vector2(entry.global_position.x, entry.global_position.z)
	return entry.center


func _point(at: Vector2) -> Vector3:
	return Vector3(at.x, plugin.ground_y(at.x, at.y) + LINE_LIFT, at.y)


func _circle(lines: PackedVector3Array, center: Vector2, radius: float) -> void:
	var segments := 16 if radius <= 10.0 else clampi(int(radius), CIRCLE_SEGMENTS, CIRCLE_SEGMENTS * 2)
	for i in segments:
		var a := TAU * i / segments
		var b := TAU * (i + 1) / segments
		lines.append(_point(center + Vector2(cos(a), sin(a)) * radius))
		lines.append(_point(center + Vector2(cos(b), sin(b)) * radius))


func _path(lines: PackedVector3Array, points: PackedVector2Array) -> void:
	for i in points.size() - 1:
		var length := points[i].distance_to(points[i + 1])
		var pieces := maxi(1, int(length / 4.0))
		for j in pieces:
			lines.append(_point(points[i].lerp(points[i + 1], float(j) / pieces)))
			lines.append(_point(points[i].lerp(points[i + 1], float(j + 1) / pieces)))


## A handle's id: the list, the entry and which of its handles.
static func handle_id(list: int, index: int, part: int) -> int:
	return list * 10000000 + index * 10 + part


## A building's middle and turn now ([x z, radians]).
static func building_place(building: Dictionary, moved: ZoneBuilding) -> Array:
	var pivot: Vector2 = building.pivot
	if moved == null:
		return [pivot, 0.0]
	return [pivot + moved.offset, deg_to_rad(moved.turn)]


## A point of a building as the code puts it, where its move puts it.
static func turned(point: Vector2, pivot: Vector2, place: Array) -> Vector2:
	# As Basis(Vector3.UP, turn) turns x and z.
	var d := point - pivot
	var t: float = place[1]
	return place[0] + Vector2(d.x * cos(t) + d.y * sin(t), -d.x * sin(t) + d.y * cos(t))


func _redraw(gizmo: EditorNode3DGizmo) -> void:
	gizmo.clear()
	if gizmo.get_node_3d() != plugin.zone_root or plugin.layout == null:
		return
	if not plugin.dragging:
		_attached = attachments()
	# Every handle's real spot: [list number, id, spot].
	var spots_all: Array = []
	for l in LISTS.size():
		var list: String = LISTS[l]
		var lines := PackedVector3Array()
		var list_entries := entries(list)
		for i in list_entries.size():
			var entry = list_entries[i]
			var spots: Array = []
			match list:
				"roads", "stream":
					var points: PackedVector2Array = entry.points if list == "roads" else entry.stream
					_path(lines, points)
					for p in points.size():
						spots.append([points[p], p])
				"buildings":
					var building: Dictionary = entry
					var place := building_place(building, plugin.building_move(building.id))
					var hull: PackedVector2Array = building.hull
					var outline := PackedVector2Array()
					var reach := 0.0
					for point in hull:
						outline.append(turned(point, building.pivot, place))
						reach = maxf(reach, point.distance_to(building.pivot))
					if outline.size() > 1:
						outline.append(outline[0])
						_path(lines, outline)
					spots = [[place[0], 0]]
					# The turning handle on the one picked only (props are many).
					if plugin.selected == ["buildings", i]:
						var handle: Vector2 = place[0] + Vector2(cos(place[1]), -sin(place[1])) * (reach + TURN_HANDLE_OUT)
						lines.append(_point(place[0]))
						lines.append(_point(handle))
						spots.append([handle, 1])
				"placed":
					var added: ZonePlaced = entry
					var place := [added.at, deg_to_rad(added.turn)]
					var outline := PackedVector2Array()
					var corners := added.corners()
					var reach: float = corners[2].length()
					if added.kind in ZonePlaced.ROUND_KINDS:
						_circle(lines, added.at, corners[2].x)
						reach = corners[2].x
					else:
						for corner in corners:
							outline.append(turned(corner, Vector2.ZERO, place))
						outline.append(outline[0])
						_path(lines, outline)
					spots = [[added.at, 0]]
					if plugin.selected == ["placed", i]:
						var handle: Vector2 = added.at + Vector2(cos(place[1]), -sin(place[1])) * (reach + TURN_HANDLE_OUT)
						lines.append(_point(added.at))
						lines.append(_point(handle))
						spots.append([handle, 1])
						var corner: Vector2 = Vector2(corners[2].x, 0) if added.kind in ZonePlaced.ROUND_KINDS else corners[2]
						spots.append([turned(corner, Vector2.ZERO, place), 2])
				"enclosures":
					var corners := [entry.least, Vector2(entry.most.x, entry.least.y), entry.most, Vector2(entry.least.x, entry.most.y)]
					_path(lines, PackedVector2Array(corners + [entry.least]))
					_path(lines, PackedVector2Array([entry.outside, entry.inside]))
					spots = [[entry.least, 0], [entry.most, 1], [entry.outside, 2], [entry.inside, 3]]
				"npcs":
					var node: Node3D = entry
					var at := Vector2(node.global_position.x, node.global_position.z)
					_circle(lines, at, 0.8)
					# Its facing (-z ahead).
					var ahead: Vector3 = -node.global_basis.z
					lines.append(_point(at))
					lines.append(_point(at + Vector2(ahead.x, ahead.z).normalized() * 1.6))
					spots = [[at, 0]]
				"quest_objects", "spell_focuses":
					_circle(lines, entry.at, POINT_RADIUS)
					spots = [[entry.at, 0]]
					if list == "quest_objects":
						# Its facing (radians about the up axis, as rotation.y).
						var ahead: Vector2 = entry.at + Vector2(-sin(entry.facing), -cos(entry.facing)) * POINT_RADIUS * 2.0
						lines.append(_point(entry.at))
						lines.append(_point(ahead))
				_:
					_circle(lines, entry.center, entry.radius)
					var c: Vector2 = entry.center
					lines.append(_point(c - Vector2(1.5, 0)))
					lines.append(_point(c + Vector2(1.5, 0)))
					lines.append(_point(c - Vector2(0, 1.5)))
					lines.append(_point(c + Vector2(0, 1.5)))
					spots = [[c, 0], [c + Vector2(entry.radius, 0), 1]]
			for spot: Array in spots:
				spots_all.append([l, handle_id(l, i, spot[1]), spot[0]])
		if not lines.is_empty():
			gizmo.add_lines(lines, get_material(list, gizmo))
	_fan_out(spots_all)
	var fan_lines := PackedVector3Array()
	var handles: Array = []
	var ids: Array = []
	for l in LISTS.size() + 1:
		handles.append(PackedVector3Array())
		ids.append(PackedInt32Array())
	# The group's middle handles are drawn together, in its colour.
	var grouped := {}
	for key: Array in plugin.group:
		grouped[handle_id(LISTS.find(key[0]), key[1], 0)] = true
	for spot: Array in spots_all:
		var at: Vector2 = spot[2]
		var offset: Vector2 = offsets.get(spot[1], Vector2.ZERO)
		var lift := Vector3.UP * 0.5
		if offset != Vector2.ZERO:
			# A thin line from the real spot to the handle.
			fan_lines.append(_point(at) + Vector3.UP * FAN_LINE_LIFT)
			fan_lines.append(_point(at + offset) + lift)
		var bucket: int = LISTS.size() if grouped.has(spot[1]) else spot[0]
		handles[bucket].append(_point(at + offset) + lift)
		ids[bucket].append(spot[1])
	if not fan_lines.is_empty():
		gizmo.add_lines(fan_lines, get_material("fan", gizmo))
	# Each NPC's and walled place's line to the building it goes with.
	var links := PackedVector3Array()
	for key: String in _attached:
		var owner: Array = _attached[key]
		var member: Array = key.split(":")
		var member_entries := entries(member[0])
		var owner_entries := entries(owner[0])
		if int(member[1]) >= member_entries.size() or owner[1] >= owner_entries.size():
			continue
		links.append(_point(anchor(member[0], member_entries[int(member[1])])) + Vector3.UP * 0.3)
		links.append(_point(_middle(owner[0], owner_entries[owner[1]])) + Vector3.UP * 0.3)
	if not links.is_empty():
		gizmo.add_lines(links, get_material("attach", gizmo))
	for l in LISTS.size() + 1:
		if handles[l].is_empty():
			continue
		var material := get_material("handles_group" if l == LISTS.size() else "handles_" + LISTS[l], gizmo)
		material.albedo_color = GROUP_COLOR if l == LISTS.size() else COLORS[LISTS[l]]
		gizmo.add_handles(handles[l], material, ids[l])


## Handles sharing a spot are spread round it, each kind's colour, so none
## hides another. The one being dragged keeps its offset.
func _fan_out(spots: Array) -> void:
	offsets.clear()
	var used := {}
	for i in spots.size():
		if used.has(i):
			continue
		var group := [i]
		for j in range(i + 1, spots.size()):
			if not used.has(j) and spots[i][2].distance_to(spots[j][2]) < SHARED_SPOT:
				group.append(j)
				used[j] = true
		if group.size() < 2:
			continue
		var radius := FAN_RADIUS * maxf(1.0, group.size() / 6.0)
		for k in group.size():
			var a := TAU * k / group.size() - PI / 2.0
			offsets[spots[group[k]][1]] = Vector2(cos(a), sin(a)) * radius
	if _drag_id >= 0 and plugin.dragging:
		offsets[_drag_id] = _drag_offset


## The entry, the property a handle changes and its list, from its id.
func _target(id: int) -> Array:
	var list: String = LISTS[id / 10000000]
	var index := (id / 10) % 1000000
	var part := id % 10
	var list_entries := entries(list)
	if index >= list_entries.size():
		return []
	if list == "buildings":
		return [list_entries[index], "turn" if part == 1 else "offset", list, index, part]
	if list == "npcs":
		return [list_entries[index], "global_position", list, index, part]
	var entry: Object = list_entries[index]
	var prop := ""
	match list:
		"roads":
			prop = "points"
		"stream":
			prop = "stream"
		"enclosures":
			prop = ["least", "most", "outside", "inside"][part]
		"quest_objects", "spell_focuses":
			prop = "at"
		"placed":
			prop = ["at", "turn", "size"][part]
			if part == 2 and not (entry.kind in ZonePlaced.KIT_KINDS or entry.kind in ZonePlaced.PROP_KINDS):
				prop = "scale"
		_:
			prop = "center" if part == 0 else "radius"
	return [entry, prop, list, index, part]


func _get_handle_name(gizmo: EditorNode3DGizmo, id: int, _secondary: bool) -> String:
	var target := _target(id)
	if target.is_empty():
		return ""
	if target[2] == "buildings":
		return "%s %s: %s" % [target[0].kind, target[0].id, "turn" if target[4] == 1 else "move"]
	if target[2] in ["npcs", "enclosures"]:
		var where := ""
		if _attached.has("%s:%d" % [target[2], target[3]]):
			where = " (goes with its building)"
		elif plugin.is_detached(target[2], target[0]):
			where = " (detached from buildings)"
		if target[2] == "npcs":
			return "NPC %s%s" % [target[0].name, where]
		return "walled place %s: %s%s" % [label_of(target[2], target[0]), target[1], where]
	var text := label_of(target[2], target[0])
	return "%s %s: %s" % [target[2].trim_suffix("s"), text, target[1]]


func _get_handle_value(gizmo: EditorNode3DGizmo, id: int, _secondary: bool) -> Variant:
	var target := _target(id)
	if target.is_empty():
		return null
	_drag_id = id
	_drag_offset = offsets.get(id, Vector2.ZERO)
	# Shift: the entry joins or leaves the group.
	_shift_click = Input.is_key_pressed(KEY_SHIFT)
	if _shift_click:
		plugin.toggle_group(target[2], target[3])
		return null
	var key := [target[2], target[3]]
	var in_group: bool = plugin.group.has(key) and plugin.group.size() > 1
	if not in_group and not plugin.group.is_empty():
		plugin.clear_group()
	# The whole group moved by any member's handle (a circle's rim still
	# sizes just it), or turned by a building's turning handle; an NPC alone
	# is a group of one.
	var part: int = target[4]
	var turning: bool = part == 1 and target[2] in ["buildings", "placed"]
	var moving: bool = part == 0 or target[2] in ["roads", "stream", "enclosures"]
	var building: bool = target[2] in ["buildings", "placed"] and (moving or turning)
	if (in_group and (moving or turning)) or target[2] == "npcs" or building:
		_group = Group.new()
		# The members, and what stands in the buildings among them.
		var keys: Array = (plugin.group if in_group else [key]).duplicate()
		_attached = attachments()
		for member: Array in keys.duplicate():
			if member[0] in ["buildings", "placed"]:
				for inside: String in _attached:
					if _attached[inside] == member:
						var parts := inside.split(":")
						var joined := [parts[0], int(parts[1])]
						if not keys.has(joined):
							keys.append(joined)
		for member: Array in keys:
			var member_entries := entries(member[0])
			if member[1] < member_entries.size():
				_group.add(plugin, member[0], member_entries[member[1]])
		_group.start_at = _spot(target)
		var moved: ZoneBuilding = plugin.building_move(target[0].id) if target[2] == "buildings" else null
		_group.start_turn = moved.turn if moved else (target[0].turn if target[2] == "placed" else 0.0)
		_group.center = _spot([target[0], "", target[2], target[3], 0])
		_group.set_meta("turning", turning)
		plugin.select(target[2], target[3])
		return null
	plugin.select(target[2], target[3])
	if target[2] == "buildings":
		var moved: ZoneBuilding = plugin.building_move(target[0].id)
		return [moved != null, moved.offset if moved else Vector2.ZERO, moved.turn if moved else 0.0]
	if target[2] in ["roads", "stream"]:
		last_point = target[4]
	return target[0].get(target[1])


func _set_handle(gizmo: EditorNode3DGizmo, id: int, _secondary: bool, camera: Camera3D, screen: Vector2) -> void:
	var target := _target(id)
	if target.is_empty():
		return
	if _shift_click:
		return
	# No saving till it's let go (set here, not on a click that never moves).
	plugin.dragging = true
	var hit = plugin.ray_to_ground(camera, screen)
	if hit == null:
		return
	# The handle may sit off its spot (fanned out): the spot follows it.
	var at := (Vector2(hit.x, hit.z) - _drag_offset).snappedf(0.5)
	if _group != null:
		if _group.get_meta("turning"):
			var aim: Vector2 = Vector2(hit.x, hit.z) - _group.center
			if aim.length() > 0.5:
				var turn := snappedf(rad_to_deg(atan2(-aim.y, aim.x)), 5.0)
				_group.apply(Vector2.ZERO, deg_to_rad(turn - _group.start_turn), Callable(plugin, "ground_y"))
		else:
			# Moved in whole half yards, wherever its middle is.
			var shift: Vector2 = (Vector2(hit.x, hit.z) - _drag_offset - _group.start_at).snappedf(0.5)
			_group.apply(shift, 0.0, Callable(plugin, "ground_y"))
		gizmo.get_node_3d().update_gizmos()
		plugin.update_buildings()
		plugin.update_placed()
		plugin.update_creatures()
		plugin.update_labels()
		return
	if target[2] == "buildings":
		var building: Dictionary = target[0]
		var moved: ZoneBuilding = plugin.building_move(building.id, true)
		if target[4] == 0:
			moved.offset = at - building.pivot
		else:
			var aim: Vector2 = Vector2(hit.x, hit.z) - (building.pivot + moved.offset)
			if aim.length() > 0.5:
				moved.turn = snappedf(rad_to_deg(atan2(-aim.y, aim.x)), 5.0)
		gizmo.get_node_3d().update_gizmos()
		plugin.update_buildings()
		return
	var entry: Object = target[0]
	var prop: String = target[1]
	if target[2] == "placed":
		_set_placed(entry, prop, at, Vector2(hit.x, hit.z) - _drag_offset)
		gizmo.get_node_3d().update_gizmos()
		plugin.update_placed()
		plugin.update_labels()
		return
	match prop:
		"points", "stream":
			var points: PackedVector2Array = entry.get(prop)
			points[target[4]] = at
			entry.set(prop, points)
		"radius":
			entry.radius = maxf(1.0, snappedf(entry.center.distance_to(at), 0.5))
		"center":
			entry.center = at
		_:
			entry.set(prop, at)
	gizmo.get_node_3d().update_gizmos()
	# Its name, and a spawn's creatures, follow it as it's dragged.
	plugin.update_labels()
	if target[2] == "spawns":
		plugin.update_creatures()


func _commit_handle(gizmo: EditorNode3DGizmo, id: int, _secondary: bool, restore: Variant, cancel: bool) -> void:
	plugin.dragging = false
	_drag_id = -1
	_drag_offset = Vector2.ZERO
	if _shift_click:
		_shift_click = false
		return
	if _group != null:
		var group := _group
		_group = null
		if cancel:
			group.restore(plugin.layout)
		else:
			group.commit(plugin, "Move zone group" if group.members.size() > 1 else "Move zone " + str(group.members[0].list).trim_suffix("s") if not group.members.is_empty() else "Move zone group")
		plugin.layout_changed()
		return
	var target := _target(id)
	if target.is_empty():
		return
	if target[2] == "buildings":
		_commit_building(target[0], restore, cancel)
		return
	var entry: Object = target[0]
	var prop: String = target[1]
	if cancel:
		entry.set(prop, restore)
		plugin.layout_changed()
		return
	# A walled place's corners stay least and most.
	var corners: bool = target[2] == "enclosures" and prop in ["least", "most"]
	var other := "most" if prop == "least" else "least"
	var other_before: Variant = entry.get(other) if corners else null
	if corners:
		var least: Vector2 = entry.least
		var most: Vector2 = entry.most
		entry.least = Vector2(minf(least.x, most.x), minf(least.y, most.y))
		entry.most = Vector2(maxf(least.x, most.x), maxf(least.y, most.y))
	var undo: EditorUndoRedoManager = plugin.get_undo_redo()
	undo.create_action("Move zone " + target[2].trim_suffix("s"), UndoRedo.MERGE_DISABLE, plugin.layout)
	undo.add_do_property(entry, prop, entry.get(prop))
	undo.add_undo_property(entry, prop, restore)
	if corners:
		undo.add_do_property(entry, other, entry.get(other))
		undo.add_undo_property(entry, other, other_before)
	undo.add_do_method(plugin, "layout_changed")
	undo.add_undo_method(plugin, "layout_changed")
	undo.commit_action(false)
	plugin.layout_changed()


## A building let go: its move kept with undo, or put back. A move made by
## this drag goes on undo; one there already gets its old place back.
func _commit_building(building: Dictionary, restore: Array, cancel: bool) -> void:
	var moved: ZoneBuilding = plugin.building_move(building.id)
	if moved == null:
		return
	var had: bool = restore[0]
	var layout: ZoneLayout = plugin.layout
	if cancel:
		if had:
			moved.offset = restore[1]
			moved.turn = restore[2]
		else:
			layout.buildings.erase(moved)
		plugin.layout_changed()
		return
	var undo: EditorUndoRedoManager = plugin.get_undo_redo()
	undo.create_action("Move zone building", UndoRedo.MERGE_DISABLE, layout)
	if not had:
		var without := layout.buildings.duplicate()
		without.erase(moved)
		undo.add_do_property(layout, "buildings", layout.buildings.duplicate())
		undo.add_undo_property(layout, "buildings", without)
	undo.add_do_property(moved, "offset", moved.offset)
	undo.add_undo_property(moved, "offset", restore[1])
	undo.add_do_property(moved, "turn", moved.turn)
	undo.add_undo_property(moved, "turn", restore[2])
	undo.add_do_method(plugin, "layout_changed")
	undo.add_undo_method(plugin, "layout_changed")
	undo.commit_action(false)
	plugin.layout_changed()


## An added building's handle dragged to `at` (snapped) or `aim` (as is).
func _set_placed(added: ZonePlaced, prop: String, at: Vector2, aim: Vector2) -> void:
	var t := deg_to_rad(added.turn)
	var d := aim - added.at
	# The point in its own unturned yards.
	var local := Vector2(d.x * cos(t) - d.y * sin(t), d.x * sin(t) + d.y * cos(t))
	match prop:
		"at":
			added.at = at
		"turn":
			if d.length() > 0.5:
				added.turn = snappedf(rad_to_deg(atan2(-d.y, d.x)), 5.0)
		"size":
			if added.kind in ZonePlaced.ROUND_KINDS:
				var across := maxf(0.5, snappedf(local.length() * 2.0, 0.5))
				added.size = Vector3(across, added.size.y, across)
			else:
				added.size = Vector3(maxf(0.5, snappedf(absf(local.x) * 2.0, 0.5)), added.size.y, maxf(0.5, snappedf(absf(local.y) * 2.0, 0.5)))
		"scale":
			var base: float = Vector2(added.size.x, added.size.z).length() / 2.0
			added.scale = clampf(snappedf(local.length() / maxf(base, 0.1), 0.05), 0.1, 20.0)


## Where a handle sits when its drag begins (x, z).
func _spot(target: Array) -> Vector2:
	var entry = target[0]
	match target[2]:
		"roads":
			return entry.points[target[4]]
		"stream":
			return entry.stream[target[4]]
		"enclosures":
			return entry.get(["least", "most", "outside", "inside"][target[4]])
		"buildings":
			var moved: ZoneBuilding = plugin.building_move(entry.id)
			return entry.pivot + (moved.offset if moved else Vector2.ZERO)
		"npcs":
			return Vector2(entry.global_position.x, entry.global_position.z)
		"placed", "quest_objects", "spell_focuses":
			return entry.at
	return entry.center


## A building's or added building's outline where it stands now (x, z).
func outline_of(list: String, entry: Variant) -> PackedVector2Array:
	var outline := PackedVector2Array()
	if list == "buildings":
		var place := building_place(entry, plugin.building_move(entry.id))
		for point in (entry.hull as PackedVector2Array):
			outline.append(turned(point, entry.pivot, place))
	elif list == "placed":
		var added: ZonePlaced = entry
		var place := [added.at, deg_to_rad(added.turn)]
		var corners := added.corners()
		if added.kind in ZonePlaced.ROUND_KINDS:
			for k in 16:
				outline.append(added.at + Vector2(cos(TAU * k / 16.0), sin(TAU * k / 16.0)) * corners[2].x)
		else:
			for corner in corners:
				outline.append(turned(corner, Vector2.ZERO, place))
	return outline


## A building's or added building's middle now (x, z).
func _middle(list: String, entry: Variant) -> Vector2:
	if list == "buildings":
		return building_place(entry, plugin.building_move(entry.id))[0]
	return entry.at


## What goes with which building: each NPC and walled place (its middle)
## standing in a building's outline goes with the smallest such, unless it's
## detached. "list:index" to [list, index].
func attachments() -> Dictionary:
	var found := {}
	var shapes: Array = []
	for list: String in ["buildings", "placed"]:
		var list_entries := entries(list)
		for i in list_entries.size():
			var outline := outline_of(list, list_entries[i])
			if outline.size() < 3:
				continue
			var box := Rect2(outline[0], Vector2.ZERO)
			for point in outline:
				box = box.expand(point)
			shapes.append([list, i, outline, box, box.get_area()])
	for list: String in ["npcs", "enclosures"]:
		var list_entries := entries(list)
		for i in list_entries.size():
			if plugin.is_detached(list, list_entries[i]):
				continue
			var at := anchor(list, list_entries[i])
			var best: Array = []
			var best_area := INF
			for shape: Array in shapes:
				if shape[4] < best_area and (shape[3] as Rect2).has_point(at) \
						and Geometry2D.is_point_in_polygon(at, shape[2]):
					best = [shape[0], shape[1]]
					best_area = shape[4]
			if not best.is_empty():
				found["%s:%d" % [list, i]] = best
	return found
