class_name BuildingKit
extends RefCounted
## Builds one place's buildings out of blocks, beams, wedges and cylinders,
## merged into one mesh per color (so a whole village is a few draw calls)
## with collision boxes on one body. Colors go through Props.material, so a
## color with a painted texture (Props.use_texture) is drawn with it.
## Shapes are placed in `frame`, which the Buildings helpers set to each
## building's base and facing; finish() adds it all to the parent.
## Each building is a piece of its own (begin() ... end(), which the Buildings
## helpers call), kept apart by colour, so the hand edits (ZoneEdits.buildings,
## made in Blender) can draw one from its saved mesh, or leave it out, and the
## zone can export each one. A piece's id is the kit's key (its parent's path
## in the zone and its name) and its place in the kit's order. What's drawn
## outside any building (furniture, fences) is loose: never edited.
## A building moved in the zone editor (Zone.building_move) is moved here, as
## it's finished, with its collision, lights, fires, dust, footprint and its
## rooms' furniture (loose, but drawn for it: loose(room.owner)).

var frame := Transform3D.IDENTITY:
	set(value):
		frame = value
		_drawn = Transform3D(value.basis, value.origin + lift)
## Added to everything drawn, after `frame`: a place built in its own yards
## standing on ground at another height (Aldgate's city, drawn as if its
## streets were at 0). `frame` reads back as it was set, without it.
var lift := Vector3.ZERO:
	set(value):
		lift = value
		_drawn = Transform3D(frame.basis, frame.origin + lift)
## `frame` with `lift`: where shapes are drawn.
var _drawn := Transform3D.IDENTITY
var _parent: Node3D
var _name: String
## The buildings: { kind, surfaces: { color: Surface }, shapes: [CollisionShape3D] }.
var _pieces: Array[Dictionary] = []
## What's drawn outside any building, as pieces by the building it goes with
## (a room's furniture; -1 for none), moving with it.
var _loose := {}
## Pieces being drawn, innermost last: [the piece (-1 loose), the building
## it goes with (-1 none)]. begin() inside a building stays in it; loose()
## puts what follows outside any.
var _stack: Array = []
## Set while the zone editor's preview is baked (tools/zones/zone_preview.gd):
## each building's pieces are kept for it (Zone.building_pieces).
static var keep_pieces := false
## The colours in the order first drawn (the merged mesh's surfaces).
var _colors := {}
## While a closed shape (box, wedge, cylinder, prism, cone shell) is drawn,
## its triangles, kept as a part of its piece, which the building bake
## (BuildingBake) joins with the piece's other parts into one solid.
## Triangles drawn outside one are a sheet of the piece, kept as they are.
var _part := PackedVector3Array()
var _in_part := false


## One color's triangles.
class Surface:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()

	func add(a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> void:
		points.append_array([a, b, c])
		normals.append_array([normal, normal, normal])
var _body := StaticBody3D.new()
## How thick a room's dust is (FogMaterial density).
static var DUST_DENSITY := 0.06
## Rooms' dust volumes are in this group (main.gd draws the shafts near them).
const DUST_GROUP := &"room_dust"
## Lights to add, each flickering as a fire's: [position, color, range, energy].
var _lights: Array = []
## Fires to light (Fire): [base, size, color, range, energy].
var _fires: Array = []
## Dusty air inside rooms: [transform, size]. With the world's volumetric
## fog on (the Light Shafts option), sunlight through the windows and doors
## shows in it as shafts.
var _dust: Array = []


## Panes of glass in rooms' windows: [transform, size, colour, the building
## they go with]. Solid to look at and to touch, but they cast no shadow, so
## the sun comes in through them as shafts. Kept out of the buildings' own
## meshes (and their bake), as the lights are.
var _panes: Array = []


## A window pane `size` big about `center`, turned by `turn` (in `frame`).
func pane(center: Vector3, size: Vector3, turn := Basis(), color := Props.GLASS) -> void:
	_panes.append([_drawn * Transform3D(turn, center), size, color, _owner()])


## Puts the panes in under `root`: one mesh, with a collision box each on the
## body. Those of buildings deleted in Blender are left out.
func _build_panes(root: Node3D, moves: Dictionary, gone: Dictionary) -> void:
	var tools := {}
	for made: Array in _panes:
		if gone.has(made[3]):
			continue
		var at: Transform3D = moves.get(made[3], Transform3D.IDENTITY) * (made[0] as Transform3D)
		var color: Color = made[2]
		if not tools.has(color):
			tools[color] = SurfaceTool.new()
			(tools[color] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
		var box := BoxMesh.new()
		box.size = made[1]
		(tools[color] as SurfaceTool).append_from(box, 0, at)
		var shape := BoxShape3D.new()
		shape.size = made[1]
		var touch := CollisionShape3D.new()
		touch.shape = shape
		touch.transform = at
		_body.add_child(touch)
	if tools.is_empty():
		return
	var mesh := ArrayMesh.new()
	for color: Color in tools:
		(tools[color] as SurfaceTool).set_material(Props.material(color))
		(tools[color] as SurfaceTool).commit(mesh)
	var view := MeshInstance3D.new()
	view.name = "Panes"
	view.mesh = mesh
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(view)
static var _dust_material: FogMaterial


## A room's dusty air: a box `size` round `center`, in `frame`. `top` is how
## high the dust itself reaches, for rooms open to a sloping roof: the room's
## box goes up into it, but its corners would stick out through the slopes.
func dust(center: Vector3, size: Vector3, round_one := false, top := INF) -> void:
	var floor_y := center.y - size.y / 2.0
	_dust.append([_drawn * Transform3D(Basis(), center), size, _owner(), round_one, minf(top - floor_y, size.y)])


## Ground the buildings stand on, where no grass grows: [corners (x, z), the
## building it goes with], made squares when finished.
var _footprints: Array = []


## Marks a building's footprint (`size` x by z round `base`, turned by
## `yaw`) as built on: the zone grows no grass or bushes there.
func footprint(base: Vector3, size: Vector3, yaw: float) -> void:
	var half := Vector2(size.x, size.z) / 2.0 + Vector2(0.6, 0.6)
	var corners: Array[Vector3] = []
	for corner in [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y)]:
		var at := Vector2(base.x, base.z) + (corner as Vector2).rotated(-yaw)
		corners.append(Vector3(at.x, base.y, at.y))
	_footprints.append([corners, _owner()])


## Rooms walked into: [place (its middle on the ground, +z out of the door),
## half its size (across, deep), how far along x its door is, round, owner].
var _rooms: Array = []


## Marks a room walked into, for bots to find its door (Zone.rooms): its
## middle on the ground and the way out of its door, in the frame, half its
## size outside (across the door, and in through it), the door's place along
## its wall, and whether it's round (a hut).
func room(center: Vector3, out: Vector3, half: Vector2, door_at := 0.0, round_one := false) -> void:
	var z := out.normalized()
	var place := _drawn * Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), center)
	_rooms.append([place, half, door_at, round_one, _owner()])


func _init(parent: Node3D, node_name: String) -> void:
	_parent = parent
	_name = node_name


## Starts a building of `kind` (house, chapel, tower...): what's drawn until
## its end() is its own piece. Inside another building (a tower's
## battlements) or loose() (a room's furniture), it stays in that one.
## `name` gives a piece drawn by a zone's own code (a forge, an anvil, a
## gate) an id by name ("Priory/Buildings:anvil") rather than by its place in
## the order, so naming one never changes the others' ids.
func begin(kind: String, name := "") -> void:
	if _stack.is_empty():
		_pieces.append({ "kind": kind, "surfaces": {}, "shapes": [], "name": name, "parts": [], "sheets": {} })
		_stack.append([_pieces.size() - 1, _pieces.size() - 1])
	else:
		_stack.append(_stack.back())


## What follows, to its end(), is loose: kept from code whatever the edits
## (a room's furniture), going with the building `owner` (a room's "owner",
## moving with it), else with the one being drawn.
func loose(owner := -2) -> void:
	_stack.append([-1, _owner() if owner == -2 else owner])


## The building being drawn (for its rooms' "owner"), or -1.
func building() -> int:
	return _stack.back()[0] if not _stack.is_empty() else -1


## The building what's drawn goes with, or -1.
func _owner() -> int:
	return _stack.back()[1] if not _stack.is_empty() else -1


## Ends the last begin() or loose().
func end() -> void:
	if not _stack.is_empty():
		_stack.pop_back()


## The piece being drawn.
func _piece() -> Dictionary:
	if not _stack.is_empty() and _stack.back()[0] >= 0:
		return _pieces[_stack.back()[0]]
	var owner := _owner()
	if not _loose.has(owner):
		_loose[owner] = { "kind": "", "surfaces": {}, "shapes": [], "parts": [], "sheets": {} }
	return _loose[owner]


## A collision shape, counted to the piece being drawn.
func _add_shape(collision: CollisionShape3D) -> void:
	_body.add_child(collision)
	(_piece().shapes as Array).append(collision)


## A box by its center, in `frame`, turned by `turn`; `solid` gives it a
## collision box too.
func box(center: Vector3, size: Vector3, color: Color, turn := Basis(), solid := false) -> void:
	var basis := _drawn.basis * turn
	var at := _drawn * center
	var half := size / 2.0
	_begin_part()
	var faces := [
		[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD],
		[Vector3.UP, Vector3.BACK, Vector3.RIGHT], [Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT],
	]
	for face: Array in faces:
		var n: Vector3 = face[0]
		var u: Vector3 = face[1]
		var v: Vector3 = face[2]
		var middle := n * half
		var du := u * half
		var dv := v * half
		var corners := [middle - du - dv, middle + du - dv, middle + du + dv, middle - du + dv]
		var world: Array[Vector3] = []
		for corner: Vector3 in corners:
			world.append(at + basis * corner)
		_quad(color, world, (basis * n).normalized())
	_end_part(color)
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.transform = Transform3D(basis.orthonormalized(), at)
		_add_shape(collision)


## Collision only: a box by its center, in `frame` (furniture drawn from
## thinner parts).
func collider(center: Vector3, size: Vector3, turn := Basis()) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.transform = Transform3D((_drawn.basis * turn).orthonormalized(), _drawn * center)
	_add_shape(collision)


## A box standing on `base` (the middle of its bottom), as Props.box.
func block(base: Vector3, size: Vector3, color: Color, yaw := 0.0, solid := false) -> void:
	box(base + Vector3(0, size.y / 2.0, 0), size, color, Basis(Vector3.UP, yaw), solid)


## A square beam from one point to another, `thickness` across.
func beam(from: Vector3, to: Vector3, thickness: float, color: Color) -> void:
	var along := to - from
	var length := along.length()
	if length < 0.001:
		return
	var y := along / length
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	box((from + to) / 2.0, Vector3(thickness, length, thickness), color, Basis(x, y, z))


## A wedge: a triangle `width` across and `height` tall (apex in the middle)
## standing on `base`, `depth` thick along z. Gable ends.
func wedge(base: Vector3, width: float, height: float, depth: float, color: Color, solid := false) -> void:
	var w := width / 2.0
	var d := depth / 2.0
	var a := [base + Vector3(-w, 0, d), base + Vector3(w, 0, d), base + Vector3(0, height, d)]
	var b := [base + Vector3(-w, 0, -d), base + Vector3(w, 0, -d), base + Vector3(0, height, -d)]
	var world_a: Array[Vector3] = []
	var world_b: Array[Vector3] = []
	for p: Vector3 in a:
		world_a.append(_drawn * p)
	for p: Vector3 in b:
		world_b.append(_drawn * p)
	var front := (_drawn.basis * Vector3.BACK).normalized()
	_begin_part()
	_tri(color, world_a[0], world_a[1], world_a[2], front)
	_tri(color, world_b[1], world_b[0], world_b[2], -front)
	# The two sloping sides and the bottom.
	for edge in [[0, 2], [2, 1], [1, 0]]:
		var p0 := world_a[edge[0]]
		var p1 := world_a[edge[1]]
		var q0 := world_b[edge[0]]
		var q1 := world_b[edge[1]]
		var normal := (p1 - p0).cross(q0 - p0).normalized()
		var center := (world_a[0] + world_a[1] + world_a[2]) / 3.0
		if normal.dot((p0 + p1) / 2.0 - center) < 0.0:
			normal = -normal
		_quad(color, [p0, p1, q1, q0], normal)
	_end_part(color)
	if solid:
		var shape := ConvexPolygonShape3D.new()
		var points := PackedVector3Array()
		points.append_array(world_a)
		points.append_array(world_b)
		shape.points = points
		var collision := CollisionShape3D.new()
		collision.shape = shape
		_add_shape(collision)


## A warm light (a lantern, candles, a room's glow), in `frame`, flickering
## as a flame's does.
func light(at: Vector3, color: Color, light_range: float, energy: float) -> void:
	_lights.append([_drawn * at, color, light_range, energy, _owner()])


## A street lamp's light: one that burns only from dusk to dawn (Fire.lamp).
func lamp(at: Vector3, color: Color, light_range: float, energy: float) -> void:
	_lights.append([_drawn * at, color, light_range, energy, _owner(), true])


## A fire burning at `at` (its base, in `frame`) `size` yards across, with its
## light (Fire: flames, embers, smoke over big ones, a flickering light).
func fire(at: Vector3, size: float, color: Color, light_range: float, energy: float) -> void:
	_fires.append([_drawn * at, size, color, light_range, energy, _owner()])


## A cylinder (or cone, or frustum) standing on `base`.
func cylinder(base: Vector3, radius: float, height: float, color: Color, sides := 10, top_radius := -1.0, solid := false) -> void:
	var top := radius if top_radius < 0.0 else top_radius
	_begin_part()
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * ((i + 1) % sides) / sides
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var p := [base + d0 * radius, base + d1 * radius, base + d1 * top + Vector3.UP * height, base + d0 * top + Vector3.UP * height]
		var world: Array[Vector3] = []
		for q: Vector3 in p:
			world.append(_drawn * q)
		var mid := (d0 + d1).normalized()
		var slope := Vector3(mid.x, (radius - top) / maxf(height, 0.001), mid.z).normalized()
		var side_normal := (_drawn.basis * slope).normalized()
		if top > 0.0:
			_quad(color, world, side_normal)
			_tri(color, _drawn * (base + Vector3.UP * height), _drawn * (base + d1 * top + Vector3.UP * height), _drawn * (base + d0 * top + Vector3.UP * height), (_drawn.basis * Vector3.UP).normalized())
		else:
			_tri(color, world[0], world[1], world[2], side_normal)
		# The bottom, so it's a closed solid.
		_tri(color, _drawn * base, _drawn * (base + d0 * radius), _drawn * (base + d1 * radius), (_drawn.basis * Vector3.DOWN).normalized())
	_end_part(color)
	if solid:
		var shape := CylinderShape3D.new()
		shape.radius = radius
		shape.height = height
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.position = _drawn * (base + Vector3.UP * height / 2.0)
		_add_shape(collision)


## An upright prism: the polygon `outline` (x, z, in `frame`) from `bottom`
## to `top` (a slab of paving or grass, a raised bed).
func prism(outline: PackedVector2Array, bottom: float, top: float, color: Color) -> void:
	if outline.size() < 3:
		return
	var tris := Geometry2D.triangulate_polygon(outline)
	if tris.is_empty():
		return
	_begin_part()
	var up := (_drawn.basis * Vector3.UP).normalized()
	for t in range(0, tris.size(), 3):
		var high: Array[Vector3] = []
		var low: Array[Vector3] = []
		for k in 3:
			var p := outline[tris[t + k]]
			high.append(_drawn * Vector3(p.x, top, p.y))
			low.append(_drawn * Vector3(p.x, bottom, p.y))
		_tri(color, high[0], high[1], high[2], up)
		_tri(color, low[0], low[1], low[2], -up)
	var middle := Vector2.ZERO
	for p in outline:
		middle += p
	middle /= outline.size()
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var out := Vector2(b.y - a.y, a.x - b.x).normalized()
		if out.dot((a + b) / 2.0 - middle) < 0.0:
			out = -out
		_quad(color, [_drawn * Vector3(a.x, bottom, a.y), _drawn * Vector3(b.x, bottom, b.y), _drawn * Vector3(b.x, top, b.y), _drawn * Vector3(a.x, top, a.y)],
			(_drawn.basis * Vector3(out.x, 0, out.y)).normalized())
	_end_part(color)


## A cone roof as a closed shell `thickness` thick: its outside from the eave
## (`radius` round `base`) up `height` to its point, its underside the same
## cone a little lower and narrower, and the rim between (a round hut's
## hides, seen from inside too).
func cone_shell(base: Vector3, radius: float, height: float, thickness: float, color: Color, sides := 10) -> void:
	var top := base + Vector3.UP * height
	var under := top - Vector3.UP * thickness * 1.5
	var inner := maxf(radius - thickness, 0.05)
	var low := base - Vector3.UP * thickness * 0.5
	_begin_part()
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * ((i + 1) % sides) / sides
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var mid := (d0 + d1).normalized()
		var out := Vector3(mid.x, radius / maxf(height, 0.001), mid.z).normalized()
		_tri(color, _drawn * (base + d0 * radius), _drawn * (base + d1 * radius), _drawn * top, (_drawn.basis * out).normalized())
		_tri(color, _drawn * (low + d0 * inner), _drawn * (low + d1 * inner), _drawn * under, (_drawn.basis * -out).normalized())
		_quad(color, [_drawn * (base + d0 * radius), _drawn * (base + d1 * radius), _drawn * (low + d1 * inner), _drawn * (low + d0 * inner)],
			(_drawn.basis * (mid - Vector3.UP)).normalized())
	_end_part(color)


func _begin_part() -> void:
	_part = PackedVector3Array()
	_in_part = true


## Keeps the triangles drawn since _begin_part as one closed part of the
## piece being drawn.
func _end_part(color: Color) -> void:
	_in_part = false
	if _part.size() >= 12:
		(_piece().parts as Array).append([color, _part])
	_part = PackedVector3Array()


func _quad(color: Color, corners: Array, normal: Vector3) -> void:
	_tri(color, corners[0], corners[1], corners[2], normal)
	_tri(color, corners[0], corners[2], corners[3], normal)


## A triangle facing `normal` (wound so its front faces that way).
func _tri(color: Color, a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> void:
	var surfaces: Dictionary = _piece().surfaces
	if not surfaces.has(color):
		surfaces[color] = Surface.new()
		_colors[color] = true
	# Godot's front faces are clockwise seen from the front: (c - a) x (b - a)
	# points out of them.
	if (c - a).cross(b - a).dot(normal) < 0.0:
		var swap := b
		b = c
		c = swap
	(surfaces[color] as Surface).add(a, b, c, normal)
	if _in_part:
		_part.append_array([a, b, c])
	else:
		var piece := _piece()
		if not piece.has("sheets"):
			piece.sheets = {}
		if not piece.sheets.has(color):
			piece.sheets[color] = Surface.new()
		(piece.sheets[color] as Surface).add(a, b, c, normal)


## Adds the merged meshes and the collision to the parent. Buildings the hand
## edits changed are drawn from their saved meshes (draw_saved) and deleted
## ones left out; their rooms' lights, fires, dust and footprints stay.
func finish() -> Node3D:
	var root := Node3D.new()
	root.name = _name
	var zone: Node = _parent
	while zone and not zone is Zone:
		zone = zone.get_parent()
	# Each building's id, its edit (if any), and the zone told of it for
	# exporting (the code's mesh, whatever the edits).
	var edits: ZoneEdits = null
	var key := _name
	if zone:
		edits = (zone as Zone)._edits
		key = (zone as Zone).kit_key(_parent, _name)
	# Each building drawn as one solid where it's been baked (BuildingBake).
	for piece in _pieces:
		BuildingBake.apply(piece)
	for owner: int in _loose:
		BuildingBake.apply(_loose[owner])
	# Each building's move (none for one edited in Blender, drawn as saved).
	var moves := {}
	var numbered := 0
	var names := {}
	for i in _pieces.size():
		var id := ""
		var name: String = _pieces[i].get("name", "")
		if name == "":
			id = "%s:%d" % [key, numbered]
			numbered += 1
		else:
			var count: int = names.get(name, 0) + 1
			names[name] = count
			id = "%s:%s" % [key, name if count == 1 else "%s#%d" % [name, count]]
		_pieces[i].id = id
		var edited: bool = edits != null and not (edits.buildings.get(id, {}) as Dictionary).is_empty()
		_pieces[i].edited = edited
		if keep_pieces:
			_pieces[i].pivot = _middle(_pieces[i])
			_pieces[i].hull = _hull(_pieces[i])
		var move := (zone as Zone).building_move(id) if zone and not edited else Transform3D.IDENTITY
		if move != Transform3D.IDENTITY:
			moves[i] = move
			if zone:
				_move_forges(zone as Zone, _pieces[i], move)
			_move_piece(_pieces[i], move)
			if _loose.has(i):
				_move_piece(_loose[i], move)
	var gone := {}
	var kept: Array[Dictionary] = []
	for owner: int in _loose:
		kept.append(_loose[owner])
	for i in _pieces.size():
		var piece := _pieces[i]
		var id: String = piece.id
		if zone:
			var surfaces := {}
			for color: Color in piece.surfaces:
				surfaces[color] = (piece.surfaces[color] as Surface).points
			(zone as Zone).buildings.append({ "id": id, "kind": piece.kind, "surfaces": surfaces })
			if keep_pieces:
				(zone as Zone).building_pieces.append(_preview_piece(piece, _loose.get(i, {}), moves.get(i, Transform3D.IDENTITY)))
		var edit: Dictionary = edits.buildings.get(id, {}) if edits != null else {}
		if edit.is_empty():
			kept.append(piece)
			continue
		# Edited or deleted: the code's collision goes, and an edited one is
		# drawn from its saved mesh with collision from its faces.
		for shape: CollisionShape3D in piece.shapes:
			_body.remove_child(shape)
			shape.free()
		if not edit.get("deleted", false):
			draw_saved(root, _body, "Edited " + id, edit.surfaces)
		else:
			gone[i] = true
	if zone and keep_pieces and _loose.has(-1):
		var lone := _preview_piece(_loose[-1], {}, Transform3D.IDENTITY)
		lone.id = key + ":loose"
		lone.movable = false
		(zone as Zone).building_pieces.append(lone)
	if keep_pieces:
		root.set_meta("kit_pieces", true)
	var mesh := ArrayMesh.new()
	for color: Color in _colors:
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		for piece in kept:
			var surface: Surface = piece.surfaces.get(color)
			if surface != null:
				points.append_array(surface.points)
				normals.append_array(surface.normals)
		if points.is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, Props.material(color))
	var view := MeshInstance3D.new()
	view.name = "Mesh"
	view.mesh = mesh
	root.add_child(view)
	_build_panes(root, moves, gone)
	# Shapes are in before the body joins the world (adding them after
	# rebuilds the body each time).
	if _body.get_child_count() > 0:
		root.add_child(_body)
	# The zone this is in keeps the ground under the buildings clear.
	if zone:
		for made: Array in _footprints:
			var move: Transform3D = moves.get(made[1], Transform3D.IDENTITY)
			var square := Rect2()
			for k in 4:
				var corner: Vector3 = move * (made[0][k] as Vector3)
				square = Rect2(Vector2(corner.x, corner.z), Vector2.ZERO) if k == 0 else square.expand(Vector2(corner.x, corner.z))
			(zone as Zone).clear_ground(square)
		for made: Array in _rooms:
			var move: Transform3D = moves.get(made[4], Transform3D.IDENTITY)
			(zone as Zone).rooms.append([move * (made[0] as Transform3D), made[1], made[2], made[3]])
	if _dust_material == null:
		_dust_material = FogMaterial.new()
		_dust_material.density = DUST_DENSITY
		_dust_material.albedo = Color(1.0, 0.95, 0.85)
		_dust_material.edge_fade = 0.05
	for made: Array in _dust:
		# The room, for what asks whether the camera is in one, and its dust.
		var size: Vector3 = made[1]
		var room_air := Node3D.new()
		room_air.name = "RoomAir"
		room_air.transform = moves.get(made[2], Transform3D.IDENTITY) * (made[0] as Transform3D)
		room_air.set_meta("size", size)
		room_air.set_meta("round", made[3])
		room_air.add_to_group(DUST_GROUP)
		root.add_child(room_air)
		var air := FogVolume.new()
		air.size = Vector3(size.x, made[4], size.z)
		air.position.y = (made[4] - size.y) / 2.0
		air.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
		air.material = _dust_material
		if made[3]:
			air.shape = RenderingServer.FOG_VOLUME_SHAPE_CYLINDER
		room_air.add_child(air)
	# The default falloff: pools of light under the lanterns, dimmer by the
	# walls; none in the room's dust (the sun's shafts are the show).
	for made: Array in _lights:
		var at: Vector3 = moves.get(made[4], Transform3D.IDENTITY) * (made[0] as Vector3)
		if made.size() > 5:
			Fire.lamp(root, at, made[2], made[3], made[1])
		else:
			Fire.make(root, at - Vector3(0, 0.18, 0), 0.0, made[2], made[3], made[1])
	for made: Array in _fires:
		Fire.make(root, moves.get(made[5], Transform3D.IDENTITY) * (made[0] as Vector3), made[1], made[3], made[4], made[2])
	_parent.add_child(root)
	return root


## The middle of a piece's points (x, z), which it turns about when moved.
static func _middle(piece: Dictionary) -> Vector2:
	var box := Rect2()
	var first := true
	for color: Color in piece.surfaces:
		for point in (piece.surfaces[color] as Surface).points:
			var flat := Vector2(point.x, point.z)
			box = Rect2(flat, Vector2.ZERO) if first else box.expand(flat)
			first = false
	return box.get_center()


## A piece's outline seen from above (x, z).
static func _hull(piece: Dictionary) -> PackedVector2Array:
	var points := PackedVector2Array()
	for color: Color in piece.surfaces:
		for point in (piece.surfaces[color] as Surface).points:
			points.append(Vector2(point.x, point.z))
	return Geometry2D.convex_hull(points) if points.size() >= 3 else points


## The zone's forges (Smelting's spell focus) standing in a piece about to
## move go with it.
static func _move_forges(zone: Zone, piece: Dictionary, move: Transform3D) -> void:
	var box := Rect2()
	var first := true
	for color: Color in piece.surfaces:
		for point in (piece.surfaces[color] as Surface).points:
			var flat := Vector2(point.x, point.z)
			box = Rect2(flat, Vector2.ZERO) if first else box.expand(flat)
			first = false
	box = box.grow(0.5)
	for i in zone.forges.size():
		if box.has_point(zone.forges[i]):
			var moved := move * Vector3(zone.forges[i].x, 0, zone.forges[i].y)
			zone.forges[i] = Vector2(moved.x, moved.z)


## Moves a piece's triangles and collision.
static func _move_piece(piece: Dictionary, move: Transform3D) -> void:
	for color: Color in piece.surfaces:
		var surface: Surface = piece.surfaces[color]
		for k in surface.points.size():
			surface.points[k] = move * surface.points[k]
			surface.normals[k] = move.basis * surface.normals[k]
	for shape: CollisionShape3D in piece.shapes:
		shape.transform = move * shape.transform


## A building as the zone editor's preview keeps it (Zone.building_pieces):
## its triangles with its rooms' furniture, as built.
static func _preview_piece(piece: Dictionary, furniture: Dictionary, move: Transform3D) -> Dictionary:
	var surfaces := {}
	for part: Dictionary in [piece, furniture]:
		for color: Color in part.get("surfaces", {}):
			var surface: Surface = part.surfaces[color]
			if not surfaces.has(color):
				surfaces[color] = [PackedVector3Array(), PackedVector3Array()]
			surfaces[color][0].append_array(surface.points)
			surfaces[color][1].append_array(surface.normals)
	return { "id": piece.get("id", ""), "kind": piece.kind, "movable": not piece.get("edited", false) and not piece.get("id", "").is_empty(),
		"move": move, "pivot": piece.get("pivot", Vector2.ZERO), "hull": piece.get("hull", PackedVector2Array()), "surfaces": surfaces }


## A building as saved by the hand edits (`surfaces`: [{ color, texture,
## faces }], world yards), drawn under `parent` as `node_name`, each colour
## with its material, and its faces' collision added to `body` (before the
## body joins the world, or it's rebuilt).
static func draw_saved(parent: Node3D, body: StaticBody3D, node_name: String, surfaces: Array) -> void:
	var mesh := ArrayMesh.new()
	var all := PackedVector3Array()
	for saved: Dictionary in surfaces:
		var faces: PackedVector3Array = saved.faces
		if faces.size() < 3:
			continue
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_smooth_group(-1)
		for point in faces:
			tool.add_vertex(point)
		tool.generate_normals()
		tool.set_material(saved_material(saved.color, str(saved.get("texture", ""))))
		tool.commit(mesh)
		all.append_array(faces)
	if all.is_empty():
		return
	var view := MeshInstance3D.new()
	view.name = node_name
	view.mesh = mesh
	parent.add_child(view)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(all)
	shape.backface_collision = true
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)


## The material of a saved colour: Props.material's, matched to a painted
## texture's colour within a hair (saved floats may lose a last bit), or
## given its saved texture where the colour's new.
static func saved_material(color: Color, texture: String) -> Material:
	if not Props._textured.has(color):
		for known: Color in Props._textured:
			if absf(known.r - color.r) + absf(known.g - color.g) + absf(known.b - color.b) + absf(known.a - color.a) < 0.0005:
				return Props.material(known)
		if texture != "":
			for known: Color in Props._textured:
				if Props._textured[known][0] == texture:
					Props.use_texture(color, texture, Props._textured[known][1])
					break
	return Props.material(color)


## The painted texture a colour is drawn with ("" for none).
static func texture_of(color: Color) -> String:
	return str(Props._textured[color][0]) if Props._textured.has(color) else ""
