class_name BuildingBake
extends RefCounted
## Buildings in one piece. Each building a BuildingKit draws is made of
## closed parts (boxes, wedges, cylinders, prisms, cone shells); the bake
## (tools/models/buildings/bake_buildings.tscn) joins a building's parts into
## one solid by a CSG union, as the trees are, and saves it as
## `<DIR><key>.res`, its surfaces named by their colours. The key is a hash of
## the parts in the building's own yards (from the corner of its box), so the
## same building anywhere shares one file. BuildingKit.finish draws a baked
## building's joined mesh in place of its parts, with its sheets (any
## triangles drawn outside a closed part); a building not baked yet, or whose
## code has changed since, is drawn from its parts as before. Rerun the bake
## after changing a building's code.

const DIR := "res://assets/models/buildings/"

## Set by the bake: every building finished is kept in `collected`
## ({ key: parts in its own yards }) for it to join.
## Points closer than this are welded into one before joining (yards).
static var WELD := Vector3.ONE * 0.0005
static var collecting := false
static var collected := {}
## Joined meshes loaded so far, by key (null where there's no file).
static var _loaded := {}


## The building's key and the corner its parts are measured from.
static func key_of(parts: Array) -> Array:
	var low := Vector3(INF, INF, INF)
	for part: Array in parts:
		for p: Vector3 in (part[1] as PackedVector3Array):
			low = low.min(p)
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_MD5)
	var to_local := Transform3D(Basis(), -low)
	for part: Array in parts:
		var color: Color = part[0]
		hash.update(color.to_html(true).to_utf8_buffer())
		# Each point less `low` (moved as a whole array: the same sums), its
		# x, y and z in thousandths.
		var local: PackedFloat32Array = (to_local * (part[1] as PackedVector3Array)).to_byte_array().to_float32_array()
		var rounded := PackedInt32Array()
		rounded.resize(local.size())
		for k in local.size():
			rounded[k] = roundi(local[k] * 1000.0)
		hash.update(rounded.to_byte_array())
	return [hash.finish().hex_encode(), low]


## Puts a building's joined mesh in place of its parts, if it's been baked.
## While baking, keeps its parts for joining.
static func apply(piece: Dictionary) -> void:
	var parts: Array = piece.get("parts", [])
	if parts.is_empty():
		return
	var made := key_of(parts)
	var key: String = made[0]
	var low: Vector3 = made[1]
	if collecting:
		if not collected.has(key):
			var local := []
			for part: Array in parts:
				var points := PackedVector3Array()
				for p: Vector3 in (part[1] as PackedVector3Array):
					points.append(p - low)
				local.append([part[0], points])
			collected[key] = local
		return
	if not _loaded.has(key):
		var path := DIR + key + ".res"
		_loaded[key] = load(path) if ResourceLoader.exists(path) else null
	var mesh: ArrayMesh = _loaded[key]
	if mesh == null:
		return
	var surfaces := {}
	for color: Color in piece.get("sheets", {}):
		var sheet: BuildingKit.Surface = piece.sheets[color]
		var copy := BuildingKit.Surface.new()
		copy.points = sheet.points.duplicate()
		copy.normals = sheet.normals.duplicate()
		surfaces[color] = copy
	# The surfaces are named by their colours in hex, which rounds them: each
	# name back to the exact colour the building is drawn with.
	var exact := {}
	for part: Array in parts:
		var color: Color = part[0]
		exact[color.to_html(true)] = color
	for i in mesh.get_surface_count():
		var name := mesh.surface_get_name(i)
		var color: Color = exact.get(name, Color.from_string(name, Color.MAGENTA))
		var arrays := mesh.surface_get_arrays(i)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		if not surfaces.has(color):
			surfaces[color] = BuildingKit.Surface.new()
		var surface: BuildingKit.Surface = surfaces[color]
		# Moved by `low` as a whole array (the same sums as point by point).
		surface.points.append_array(Transform3D(Basis(), low) * points)
		surface.normals.append_array(normals)
	piece.surfaces = surfaces


## A building's parts set up for joining by a CSG union under `holder`
## (which must be in the tree); Godot works the union out on the next frame,
## after which joined() reads it.
static func union_of(parts: Array, holder: Node) -> CSGCombiner3D:
	var union := CSGCombiner3D.new()
	holder.add_child(union)
	var materials := {}
	for part: Array in parts:
		var points: PackedVector3Array = part[1]
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var added := 0
		for t in range(0, points.size(), 3):
			# Snapped, so points meant to be one weld into one (a ring's
			# last side ending where its first began) and the part is
			# closed, as the union needs.
			var a := points[t].snapped(WELD)
			var b := points[t + 1].snapped(WELD)
			var c := points[t + 2].snapped(WELD)
			# Points (a cone's tip) and slivers aren't faces.
			if a == b or b == c or a == c or (b - a).cross(c - a).length() < 0.000001:
				continue
			tool.add_vertex(a)
			tool.add_vertex(b)
			tool.add_vertex(c)
			added += 1
		if added < 4:
			continue
		tool.index()
		var color: Color = part[0]
		if not materials.has(color):
			var material := StandardMaterial3D.new()
			material.albedo_color = color
			material.resource_name = color.to_html(true)
			materials[color] = material
		var shape := CSGMesh3D.new()
		shape.mesh = tool.commit()
		shape.material = materials[color]
		union.add_child(shape)
	return union


## The union's solid (freeing the union): its surfaces by colour, flat
## shaded, without an index; null if it came out empty.
static func joined(union: CSGCombiner3D) -> ArrayMesh:
	var made := union.bake_static_mesh()
	union.queue_free()
	if made == null or made.get_surface_count() == 0:
		return null
	var out := ArrayMesh.new()
	for i in made.get_surface_count():
		var material := made.surface_get_material(i)
		if material == null:
			continue
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_smooth_group(-1)
		var arrays := made.surface_get_arrays(i)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var index = arrays[Mesh.ARRAY_INDEX]
		if index == null or (index as PackedInt32Array).is_empty():
			for p in points:
				tool.add_vertex(p)
		else:
			for k in (index as PackedInt32Array):
				tool.add_vertex(points[k])
		tool.generate_normals()
		tool.commit(out)
		out.surface_set_name(out.get_surface_count() - 1, material.resource_name)
	return out if out.get_surface_count() > 0 else null
