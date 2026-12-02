@tool
extends RefCounted
## A group of layout entries and NPCs moved or turned together in the zone
## editor (addons/zone_editor/layout_gizmo.gd): what each member was when
## the drag began, each moved or turned from that, and the undo for all.

## Each member as it was: { list, target (the Object changed: a layout
## entry, a building's ZoneBuilding, an NPC node), values: { prop: value },
## made (a building's move made by this drag) }.
var members: Array = []
## The middle the group turns about, and the dragged one's place and turn
## (degrees) when it began.
var center := Vector2.ZERO
var start_at := Vector2.ZERO
var start_turn := 0.0

## What each kind of entry keeps of where it is.
const PROPS := {
	"places": ["center"], "woods": ["center"], "hills": ["center"], "flats": ["center"], "spawns": ["center"],
	"chests": ["center"], "roads": ["points"], "stream": ["stream"], "enclosures": ["least", "most", "outside", "inside"],
	"quest_objects": ["at", "facing"], "spell_focuses": ["at"], "buildings": ["offset", "turn"], "placed": ["at", "turn"],
	"npcs": ["global_position", "rotation"],
}


## Remembers a member (a building's entry is its preview record; its move is
## made if it has none, and dropped again if the drag is let go unchanged).
func add(plugin: EditorPlugin, list: String, entry: Variant) -> void:
	var made := false
	if list == "buildings":
		made = plugin.building_move(entry.id) == null
	var target: Object = plugin.building_move(entry.id, true) if list == "buildings" else entry
	var values := {}
	for prop: String in PROPS.get(list, []):
		var value = target.get(prop)
		values[prop] = value.duplicate() if value is PackedVector2Array else value
	members.append({ "list": list, "target": target, "values": values, "made": made })


## A member's middle as it was (x, z).
static func middle_of(member: Dictionary) -> Vector2:
	var values: Dictionary = member.values
	match member.list:
		"roads", "stream":
			var points: PackedVector2Array = values.values()[0]
			var sum := Vector2.ZERO
			for point in points:
				sum += point
			return sum / maxf(points.size(), 1)
		"enclosures":
			return (values.least + values.most) / 2.0
		"buildings":
			return (member.target as ZoneBuilding).pivot + values.offset
		"npcs":
			return Vector2(values.global_position.x, values.global_position.z)
	return values.get("center", values.get("at", Vector2.ZERO))


## Turns a point about `about` by `turn` radians, as Basis(Vector3.UP, turn).
static func turn_point(point: Vector2, about: Vector2, turn: float) -> Vector2:
	var d := point - about
	return about + Vector2(d.x * cos(turn) + d.y * sin(turn), -d.x * sin(turn) + d.y * cos(turn))


## Every member moved by `shift` and turned by `turn` radians about `center`
## from where it was. `ground` (f(x, z)) keeps NPCs on the ground.
func apply(shift: Vector2, turn: float, ground: Callable) -> void:
	for member: Dictionary in members:
		var target: Object = member.target
		var values: Dictionary = member.values
		var place := func(point: Vector2) -> Vector2: return turn_point(point, center, turn) + shift
		match member.list:
			"roads", "stream":
				var points: PackedVector2Array = (values.values()[0] as PackedVector2Array).duplicate()
				for i in points.size():
					points[i] = place.call(points[i])
				target.set(values.keys()[0], points)
			"enclosures":
				var half: Vector2 = (values.most - values.least) / 2.0
				# A quarter turn swaps its sides (it stays square to the world).
				if absf(sin(turn)) > 0.7:
					half = Vector2(half.y, half.x)
				var middle: Vector2 = place.call((values.least + values.most) / 2.0)
				target.set("least", middle - half)
				target.set("most", middle + half)
				target.set("outside", place.call(values.outside))
				target.set("inside", place.call(values.inside))
			"buildings":
				var moved := target as ZoneBuilding
				moved.offset = place.call(moved.pivot + values.offset) - moved.pivot
				moved.turn = values.turn + rad_to_deg(turn)
			"placed":
				target.set("at", place.call(values.at))
				target.set("turn", values.turn + rad_to_deg(turn))
			"quest_objects":
				target.set("at", place.call(values.at))
				target.set("facing", values.facing + turn)
			"npcs":
				var node := target as Node3D
				var from: Vector3 = values.global_position
				var to: Vector2 = place.call(Vector2(from.x, from.z))
				var rise := 0.0
				if ground.is_valid():
					rise = float(ground.call(to.x, to.y)) - float(ground.call(from.x, from.z))
				node.global_position = Vector3(to.x, from.y + rise, to.y)
				node.rotation = values.rotation + Vector3(0, turn, 0)
			_:
				var prop: String = values.keys()[0]
				target.set(prop, place.call(values[prop]))


## Puts every member back as it was.
func restore(layout: ZoneLayout) -> void:
	for member: Dictionary in members:
		for prop: String in member.values:
			member.target.set(prop, member.values[prop])
		if member.made:
			layout.buildings.erase(member.target)


## One undo step for the whole group's change (in the scene's history when
## NPCs moved, so saving the scene keeps them).
func commit(plugin: EditorPlugin, name: String) -> void:
	var layout: ZoneLayout = plugin.layout
	# A building's move made for a drag that went nowhere isn't kept.
	for member: Dictionary in members.duplicate():
		var moved := member.target as ZoneBuilding
		if member.made and moved.offset == Vector2.ZERO and is_zero_approx(moved.turn):
			layout.buildings.erase(moved)
			members.erase(member)
	var with_npcs := members.any(func(member: Dictionary) -> bool: return member.list == "npcs")
	var undo: EditorUndoRedoManager = plugin.get_undo_redo()
	undo.create_action(name, UndoRedo.MERGE_DISABLE, plugin.zone_root if with_npcs else layout)
	var made: Array = members.filter(func(member: Dictionary) -> bool: return member.made).map(
		func(member: Dictionary) -> Object: return member.target)
	if not made.is_empty():
		var without := layout.buildings.duplicate()
		for moved in made:
			without.erase(moved)
		undo.add_do_property(layout, "buildings", layout.buildings.duplicate())
		undo.add_undo_property(layout, "buildings", without)
	for member: Dictionary in members:
		for prop: String in member.values:
			var now = member.target.get(prop)
			undo.add_do_property(member.target, prop, now.duplicate() if now is PackedVector2Array else now)
			undo.add_undo_property(member.target, prop, member.values[prop])
	undo.add_do_method(plugin, "layout_changed")
	undo.add_undo_method(plugin, "layout_changed")
	undo.commit_action(false)
