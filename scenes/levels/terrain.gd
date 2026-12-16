class_name Terrain
extends StaticBody3D
## Ground built from a height function: a grid mesh with vertex colors and a
## matching trimesh collision shape on the world layer.

## Builds the ground over a square `size` yards across, centered on `center`
## (x, z), with a vertex every `step` yards. `height` is f(x, z) -> float and
## `color` is f(x, z, height, normal) -> Color; both are called from worker
## threads, a row at a time on each, so they must only read. `weights`, if
## given, is f(x, z, height, normal) -> Color of a textured ground's layers
## (shaders/terrain.gdshader: r dirt, g cobbles, b rock, a forest floor),
## stored in UV and UV2.
## `across`, if given, is f(x, z) -> float of the ground on both sides of
## the edges (this zone's inside, a neighbour's beyond): the edge points'
## normals are taken from it, so zones side by side shade their shared edge
## alike and no outline is drawn along the border.
## With `hole` (f(x, z, y) -> bool) a cell whose middle is in a hole is left
## out, mesh and collision (a cave's mouth, Zone.cave_hole).
## `area`, if given, is the rectangle the grid covers in place of the square
## (on the same world grid of `step`), and `keep` (f(point) -> bool) which
## cells it builds, by their middles: a zone's own land and sea (ZoneLand).
## Wherever a built cell meets one not built, its side takes the points of
## every zone's grid (`_edge_points`), so a neighbour's ground meets it in one
## piece.
## `own` (f(point) -> bool), if given, says where `across` reads only this
## ground: edge slopes wholly there are worked out on the worker threads,
## the rest (which reach into a neighbour's code) on the calling thread.
func build(size: float, step: float, height: Callable, color: Callable, material: Material, center := Vector2.ZERO, weights := Callable(), across := Callable(), hole := Callable(), area := Rect2(), keep := Callable(), own := Callable()) -> void:
	if area.size == Vector2.ZERO:
		area = Rect2(center - Vector2.ONE * size / 2.0, Vector2.ONE * size)
	var cells_x := roundi(area.size.x / step)
	var cells_z := roundi(area.size.y / step)
	var width := cells_x + 1
	var depth := cells_z + 1
	var origin := area.position
	# Which cells are built, and so which points are needed.
	var built := PackedByteArray()
	built.resize(cells_x * cells_z)
	built.fill(1)
	if keep.is_valid():
		for row in cells_z:
			for column in cells_x:
				if not keep.call(origin + Vector2(column + 0.5, row + 0.5) * step):
					built[row * cells_x + column] = 0
	var needed := PackedByteArray()
	needed.resize(width * depth)
	for row in cells_z:
		for column in cells_x:
			if built[row * cells_x + column]:
				var a := row * width + column
				needed[a] = 1
				needed[a + 1] = 1
				needed[a + width] = 1
				needed[a + width + 1] = 1
	# Heights, a row per task. Each task fills its own row: packed arrays are
	# copied into lambdas, so the rows are kept in an Array.
	var height_rows := []
	height_rows.resize(depth)
	parallel(depth, func(row: int) -> void:
		var line := PackedFloat32Array()
		line.resize(width)
		var z := origin.y + row * step
		for column in width:
			if needed[row * width + column]:
				line[column] = height.call(origin.x + column * step, z)
		height_rows[row] = line
	)
	_cells_x = cells_x
	_cells_z = cells_z
	_step = step
	_origin = origin
	_heights = PackedFloat32Array()
	for line: PackedFloat32Array in height_rows:
		_heights.append_array(line)
	# Points, normals and colors, a row per task.
	var rows := []
	rows.resize(depth)
	var heights := _heights
	parallel(depth, func(row: int) -> void:
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		var colors := PackedColorArray()
		var uvs := PackedVector2Array()
		var uv2s := PackedVector2Array()
		points.resize(width)
		normals.resize(width)
		colors.resize(width)
		if weights.is_valid():
			uvs.resize(width)
			uv2s.resize(width)
		var z := origin.y + row * step
		for column in width:
			var y := heights[row * width + column]
			var x := origin.x + column * step
			points[column] = Vector3(x, y, z)
			if not needed[row * width + column]:
				continue
			var left := heights[row * width + maxi(column - 1, 0)]
			var right := heights[row * width + mini(column + 1, cells_x)]
			var up := heights[maxi(row - 1, 0) * width + column]
			var down := heights[mini(row + 1, cells_z) * width + column]
			var normal := Vector3(left - right, 2.0 * step, up - down).normalized()
			normals[column] = normal
			colors[column] = color.call(x, z, y, normal)
			if weights.is_valid():
				var layers: Color = weights.call(x, z, y, normal)
				uvs[column] = Vector2(layers.r, layers.g)
				uv2s[column] = Vector2(layers.b, layers.a)
		rows[row] = [points, normals, colors, uvs, uv2s]
	)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	for row: Array in rows:
		points.append_array(row[0])
		normals.append_array(row[1])
		colors.append_array(row[2])
		uvs.append_array(row[3])
		uv2s.append_array(row[4])
	# Two triangles a quad: a b c and b d c. Cells on the edge of what's built
	# also take the points where a neighbouring zone's grid meets that side
	# (`_edge_points`), so both zones' ground shares the same points along
	# their border and joins in one piece, with no cracks between grids of
	# different steps.
	var indices := PackedInt32Array()
	indices.resize(cells_x * cells_z * 6)
	var i := 0
	# Packed arrays are copied into lambdas, so the extra points are listed
	# in an Array and filled in after.
	var extra: Array[Vector2] = []
	var extra_indices := PackedInt32Array()
	var edge: Array[int] = []
	var add_point := func(x: float, z: float) -> int:
		extra.append(Vector2(x, z))
		return width * depth + extra.size() - 1
	for row in cells_z:
		for column in cells_x:
			if not built[row * cells_x + column]:
				continue
			var a := row * width + column
			var c := a + width
			var x0 := origin.x + column * step
			var z0 := origin.y + row * step
			# Whether each side's neighbouring cell isn't built (off the grid
			# counts as not built).
			var at_cell := row * cells_x + column
			var top_open := row == 0 or built[at_cell - cells_x] == 0
			var right_open := column == cells_x - 1 or built[at_cell + 1] == 0
			var bottom_open := row == cells_z - 1 or built[at_cell + cells_x] == 0
			var left_open := column == 0 or built[at_cell - 1] == 0
			if top_open:
				edge.append_array([a, a + 1])
			if right_open:
				edge.append_array([a + 1, c + 1])
			if bottom_open:
				edge.append_array([c, c + 1])
			if left_open:
				edge.append_array([a, c])
			var top := _edge_points(x0, x0 + step) if top_open else []
			var right := _edge_points(z0, z0 + step) if right_open else []
			var bottom := _edge_points(x0, x0 + step) if bottom_open else []
			var left := _edge_points(z0, z0 + step) if left_open else []
			if top.is_empty() and right.is_empty() and bottom.is_empty() and left.is_empty():
				if hole.is_valid() and hole.call(x0 + step / 2.0, z0 + step / 2.0, (_heights[a] + _heights[a + 1] + _heights[c] + _heights[c + 1]) / 4.0):
					continue
				indices[i] = a
				indices[i + 1] = a + 1
				indices[i + 2] = c
				indices[i + 3] = a + 1
				indices[i + 4] = c + 1
				indices[i + 5] = c
				i += 6
				continue
			# The cell's outline, round from a: a, along the top, b, down the
			# right, d, back along the bottom, c, up the left.
			var outline: Array[int] = [a]
			for x: float in top:
				outline.append(add_point.call(x, z0))
			var corner_b := outline.size()
			outline.append(a + 1)
			for z: float in right:
				outline.append(add_point.call(x0 + step, z))
			var corner_d := outline.size()
			outline.append(c + 1)
			bottom.reverse()
			for x: float in bottom:
				outline.append(add_point.call(x, z0 + step))
			var corner_c := outline.size()
			outline.append(c)
			left.reverse()
			for z: float in left:
				outline.append(add_point.call(x0, z))
			# A fan from the corner whose sides have no extra points (the
			# outline is convex, so any such corner will do; with extra points
			# on every side, from the cell's middle).
			var count := outline.size()
			var start := -1
			if top.is_empty() and left.is_empty():
				start = 0
			elif top.is_empty() and right.is_empty():
				start = corner_b
			elif right.is_empty() and bottom.is_empty():
				start = corner_d
			elif bottom.is_empty() and left.is_empty():
				start = corner_c
			if start >= 0:
				for k in range(1, count - 1):
					extra_indices.append_array([outline[start], outline[(start + k) % count], outline[(start + k + 1) % count]])
			else:
				var middle: int = add_point.call(x0 + step / 2.0, z0 + step / 2.0)
				for k in count:
					extra_indices.append_array([middle, outline[k], outline[(k + 1) % count]])
	indices.resize(i)
	indices.append_array(extra_indices)
	var slope_of := across if across.is_valid() else height
	# The extra points' heights, on the worker threads a batch at a time.
	var extra_heights := []
	extra_heights.resize(ceili(extra.size() / float(EDGE_BATCH)))
	parallel(extra_heights.size(), func(batch: int) -> void:
		var found := PackedFloat32Array()
		for k in range(batch * EDGE_BATCH, mini((batch + 1) * EDGE_BATCH, extra.size())):
			found.append(height.call(extra[k].x, extra[k].y))
		extra_heights[batch] = found
	)
	for batch in extra_heights.size():
		var found: PackedFloat32Array = extra_heights[batch]
		for k in found.size():
			var at := extra[batch * EDGE_BATCH + k]
			points.append(Vector3(at.x, found[k], at.y))
	normals.resize(points.size())
	colors.resize(points.size())
	if weights.is_valid():
		uvs.resize(points.size())
		uv2s.resize(points.size())
	for k in range(width * depth, points.size()):
		normals[k] = Vector3.UP
	# Every point on the edges: its normal from the ground on both sides,
	# and its color and layers again for it, on the worker threads a batch
	# at a time.
	for k in extra.size():
		edge.append(width * depth + k)
	var done := {}
	var unique := PackedInt32Array()
	for index in edge:
		if not done.has(index):
			done[index] = true
			unique.append(index)
	var edge_points := PackedVector3Array()
	edge_points.resize(unique.size())
	for k in unique.size():
		edge_points[k] = points[unique[k]]
	# The slopes that reach across into a neighbour's ground (`across`
	# outside what `own` holds) are taken here, in order, on this thread,
	# as a neighbour's code isn't made to run on the worker threads; the
	# rest there with the colours and layers.
	var edge_normals := PackedVector3Array()
	edge_normals.resize(unique.size())
	var to_find := PackedByteArray()
	to_find.resize(unique.size())
	var d := EDGE_SLOPE_SPAN
	for k in unique.size():
		var at := edge_points[k]
		if across.is_valid() and (not own.is_valid() or not (own.call(Vector2(at.x - d, at.z)) and own.call(Vector2(at.x + d, at.z))
				and own.call(Vector2(at.x, at.z - d)) and own.call(Vector2(at.x, at.z + d)))):
			edge_normals[k] = _edge_normal(slope_of, at.x, at.z)
		else:
			to_find[k] = 1
	var shaded := []
	shaded.resize(ceili(unique.size() / float(EDGE_BATCH)))
	parallel(shaded.size(), func(batch: int) -> void:
		var batch_normals := PackedVector3Array()
		var batch_colors := PackedColorArray()
		var batch_layers := PackedColorArray()
		for k in range(batch * EDGE_BATCH, mini((batch + 1) * EDGE_BATCH, edge_points.size())):
			var at := edge_points[k]
			var normal := _edge_normal(slope_of, at.x, at.z) if to_find[k] == 1 else edge_normals[k]
			batch_normals.append(normal)
			batch_colors.append(color.call(at.x, at.z, at.y, normal))
			if weights.is_valid():
				batch_layers.append(weights.call(at.x, at.z, at.y, normal))
		shaded[batch] = [batch_normals, batch_colors, batch_layers]
	)
	for batch in shaded.size():
		var batch_normals: PackedVector3Array = shaded[batch][0]
		var batch_colors: PackedColorArray = shaded[batch][1]
		var batch_layers: PackedColorArray = shaded[batch][2]
		for k in batch_normals.size():
			var index := unique[batch * EDGE_BATCH + k]
			normals[index] = batch_normals[k]
			colors[index] = batch_colors[k]
			if weights.is_valid():
				var layers := batch_layers[k]
				uvs[index] = Vector2(layers.r, layers.g)
				uv2s[index] = Vector2(layers.b, layers.a)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	if weights.is_valid():
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	var view := MeshInstance3D.new()
	view.mesh = mesh
	add_child(view)
	var shape := CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	add_child(shape)


## Runs work(i) for i in 0 to count - 1 on the worker threads and waits for
## them all.
static func parallel(count: int, work: Callable) -> void:
	if OS.has_environment("AI_RPG_SERIAL"):
		for i in count:
			work.call(i)
		return
	var task := WorkerThreadPool.add_group_task(work, count)
	WorkerThreadPool.wait_for_group_task_completion(task)


## How many edge points each worker task takes at once.
static var EDGE_BATCH := 256


## How far either side of an edge point its slope is measured, the same for
## every zone so neighbours agree.
static var EDGE_SLOPE_SPAN := 1.0


static func _edge_normal(ground: Callable, x: float, z: float) -> Vector3:
	var d := EDGE_SLOPE_SPAN
	return Vector3(ground.call(x - d, z) - ground.call(x + d, z), 2.0 * d,
		ground.call(x, z - d) - ground.call(x, z + d)).normalized()


## The steps zones' grids use. Every zone's corners are at whole hundreds of
## yards, so each grid's points lie on world multiples of its step.
const ZONE_STEPS: Array[float] = [2.0, 2.5]


## The points strictly between two coordinates along an edge where any
## zone's grid has one, in order.
static func _edge_points(from: float, to: float) -> Array:
	var found: Array = []
	for each in ZONE_STEPS:
		for k in range(ceili(from / each), floori(to / each) + 1):
			var at: float = k * each
			if at > from + 0.001 and at < to - 0.001 and not found.has(at):
				found.append(at)
	found.sort()
	return found


var _heights := PackedFloat32Array()
var _cells_x := 0
var _cells_z := 0
var _step := 1.0
var _origin := Vector2.ZERO


## The height of the built ground at a point, from its own grid and on its
## triangles, so it is exactly the collision surface (and much cheaper than
## the height function). Points off the ground take its nearest edge.
func sample(x: float, z: float) -> float:
	var fx := clampf((x - _origin.x) / _step, 0.0, _cells_x - 0.0001)
	var fz := clampf((z - _origin.y) / _step, 0.0, _cells_z - 0.0001)
	var column := int(fx)
	var row := int(fz)
	fx -= column
	fz -= row
	var width := _cells_x + 1
	var a := _heights[row * width + column]
	var b := _heights[row * width + column + 1]
	var c := _heights[(row + 1) * width + column]
	var d := _heights[(row + 1) * width + column + 1]
	# The quad's two triangles: a b c, and b d c.
	if fx + fz <= 1.0:
		return a + (b - a) * fx + (c - a) * fz
	return d + (c - d) * (1.0 - fx) + (b - d) * (1.0 - fz)


func is_built() -> bool:
	return _cells_x > 0
