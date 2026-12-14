class_name BotPaths
extends RefCounted
## Ways round obstacles for playerbots: houses, fences, walls, trees, rocks
## and steep ground, anything solid in the world (physics layer 1) that a
## straight walk runs into. A bot that stops getting anywhere asks for a
## detour (Bot._move): a grid search (AStarGrid2D) over the yards around it
## and its next waypoint, each cell found open or blocked by a physics test of
## a bot-sized box above the ground, kept so later detours cost little, then
## straightened into as few waypoints as can see each other. Far bots walk
## without collision and may stand in a wall when they come near the player:
## free_spot moves them out.

## Yards per cell, and the box tested at each: about a bot's width, from just
## above the ground (small steps and bumps are fine) to above its head.
static var CELL := 1.0
const BOX_HALF := Vector3(0.55, 0.65, 0.55)
static var BOX_LIFT := 1.0
## Yards searched round the bot and its goal, and the furthest goal a detour
## goes for (beyond, it heads for a point that far along the way).
static var MARGIN := 14
static var REACH := 56.0
## Microseconds a physics step spent on detours at most. One that needs more
## carries on the next step, its bot waiting; one bot's is worked out at a time.
static var BUDGET := 1000
## Cells of an obstacle found at once, before looking for a way round what's
## known of it.
static var FLOOD := 300
## Physics steps a bot may go without asking before its search is dropped.
static var GIVE_UP_AFTER := 3
var _frame := -1
var _spent := 0
var _waiting := false
## Cells known: true blocked, false open.
var _cells := {}

## The search under way: whose it is (0 for none), when it last asked, and
## how far it has got.
var _asker := 0
var _asked := 0
var _job_y := 0.0
var _grid: AStarGrid2D
var _low := Vector2i.ZERO
var _size := Vector2i.ZERO
var _start := Vector2i.ZERO
var _end := Vector2i.ZERO
## The search's cells: 0 not looked at, 1 open, 2 blocked.
var _known := PackedByteArray()
## Cells still to test beside a blocked one, and the next of them.
var _flood: Array[Vector2i] = []
var _flood_at := 0
var _path: Array[Vector2i] = []
var _path_at := 0
## The path's cells kept once straightened, and where that has got to.
var _kept: Array[Vector2i] = []
var _from_index := 0
var _to_index := 0


## Forgets every cell found (the ground or buildings changed).
func forget() -> void:
	_cells.clear()
	_asker = 0


## The height the search is about (where the bot walks), so a cave's floor
## is told from the hill over it (Zone.ground_height's near_y).
var _near_y := NAN
var _manager: BotManager
var _box := BoxShape3D.new()
var _query := PhysicsShapeQueryParameters3D.new()


func _init(manager: BotManager) -> void:
	_manager = manager
	_box.size = BOX_HALF * 2.0
	_query.shape = _box
	_query.collision_mask = 1


static func cell_of(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CELL), floori(point.z / CELL))


func _center(cell: Vector2i) -> Vector3:
	var x := (cell.x + 0.5) * CELL
	var z := (cell.y + 0.5) * CELL
	return Vector3(x, _manager.ground_height(x, z, _near_y), z)


func blocked(cell: Vector2i) -> bool:
	# Kept by cell and height: a cave's floor and the hill over it apart.
	var at := _center(cell)
	var key := Vector3i(cell.x, cell.y, roundi(at.y / 3.0))
	var known: Variant = _cells.get(key)
	if known != null:
		return known
	_query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * BOX_LIFT)
	var hit := not _manager.space_state().intersect_shape(_query, 1).is_empty()
	_cells[key] = hit
	return hit


## Whether the detour just asked for is still being worked out (or another
## bot's is): ask again next step.
func busy() -> bool:
	return _waiting


func blocked_at(point: Vector3) -> bool:
	_near_y = point.y
	return blocked(cell_of(point))


## Waypoints from `from` round whatever is in the way towards `to` (or a point
## REACH yards along the way), ending at `to`'s cell; empty when there's no
## way within the search, or (busy) while it's still being worked out: the same
## bot (`asker`, its instance id) asks again next step.
func detour(asker: int, from: Vector3, to: Vector3) -> Array[Vector3]:
	var none: Array[Vector3] = []
	var frame := Engine.get_physics_frames()
	if frame != _frame:
		_frame = frame
		_spent = 0
	var stale := frame - _asked > GIVE_UP_AFTER
	_waiting = true
	if (_asker != 0 and _asker != asker and not stale) or _spent >= BUDGET:
		return none
	var began := Time.get_ticks_usec()
	if _asker != asker or stale:
		_begin(asker, from, to)
	_asked = frame
	_near_y = _job_y
	var done := _search(began + BUDGET - _spent)
	_spent += Time.get_ticks_usec() - began
	if not done:
		return none
	_waiting = false
	_asker = 0
	var points: Array[Vector3] = []
	for cell in _kept.slice(1):
		points.append(_center(cell))
	return points


func _begin(asker: int, from: Vector3, to: Vector3) -> void:
	_asker = asker
	_job_y = from.y
	var goal := to
	var flat := Vector2(to.x - from.x, to.z - from.z)
	if flat.length() > REACH:
		flat = flat.normalized() * REACH
		goal = Vector3(from.x + flat.x, to.y, from.z + flat.y)
	_start = cell_of(from)
	_end = cell_of(goal)
	_low = Vector2i(mini(_start.x, _end.x), mini(_start.y, _end.y)) - Vector2i.ONE * MARGIN
	_size = Vector2i(maxi(_start.x, _end.x), maxi(_start.y, _end.y)) + Vector2i.ONE * (MARGIN + 1) - _low
	_grid = AStarGrid2D.new()
	_grid.region = Rect2i(_low, _size)
	_grid.cell_size = Vector2.ONE
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	_known = PackedByteArray()
	_known.resize(_size.x * _size.y)
	_known[(_start.x - _low.x) + (_start.y - _low.y) * _size.x] = 1
	_flood.clear()
	_flood_at = 0
	_path.clear()
	_kept.clear()


## Whether a cell of the search is blocked, marked on its grid.
func _test(cell: Vector2i) -> bool:
	var at := cell - _low
	if at.x < 0 or at.y < 0 or at.x >= _size.x or at.y >= _size.y:
		return blocked(cell)
	var index := at.x + at.y * _size.x
	if _known[index] == 0:
		_known[index] = 1
		if blocked(cell):
			_known[index] = 2
			_grid.set_point_solid(cell)
	return _known[index] == 2


## Carries the search on until `deadline` (microseconds); whether it's done,
## with its way in _kept (empty for none). Cells are only tested where the way
## goes: the shortest way through what isn't known to be blocked is tried,
## whatever blocks it found out, and the next shortest tried, until one is clear.
func _search(deadline: int) -> bool:
	while _kept.is_empty():
		# What's round a blocked cell, so a wall is found as a whole.
		while _flood_at < _flood.size():
			if Time.get_ticks_usec() > deadline:
				return false
			var cell := _flood[_flood_at]
			_flood_at += 1
			if _test(cell) and _flood.size() < FLOOD:
				_spread(cell)
		if _path.is_empty():
			if Time.get_ticks_usec() > deadline:
				return false
			_path = _grid.get_id_path(_start, _end, true)
			_path_at = 1
			if _path.size() < 2:
				return true
		var hit := false
		while _path_at < _path.size() and not hit:
			if Time.get_ticks_usec() > deadline:
				return false
			var cell := _path[_path_at]
			var before := _path[_path_at - 1]
			# A step cutting a corner needs the cells either side open too.
			for beside: Vector2i in [cell, Vector2i(cell.x, before.y), Vector2i(before.x, cell.y)]:
				if _test(beside):
					hit = true
					_flood.clear()
					_flood_at = 0
					_spread(beside)
					break
			_path_at += 1
		if hit:
			_path.clear()
		else:
			_kept = [_path[0]]
			_from_index = 0
			_to_index = _path.size() - 1
	# Straighten: from each kept cell, on to the furthest one in plain sight.
	while _from_index < _path.size() - 1:
		if Time.get_ticks_usec() > deadline:
			return false
		if _to_index > _from_index + 1 and not _clear(_path[_from_index], _path[_to_index]):
			_to_index -= 1
			continue
		_kept.append(_path[_to_index])
		_from_index = _to_index
		_to_index = _path.size() - 1
	return true


## The unknown cells round a blocked one are to be tested.
func _spread(cell: Vector2i) -> void:
	for x in range(-1, 2):
		for y in range(-1, 2):
			var at := cell + Vector2i(x, y) - _low
			if at.x >= 0 and at.y >= 0 and at.x < _size.x and at.y < _size.y and _known[at.x + at.y * _size.x] == 0:
				_flood.append(at + _low)


## Whether a bot can walk straight from one cell to another: no blocked cell
## on the line between them, nor beside it where it cuts a corner.
func _clear(a: Vector2i, b: Vector2i) -> bool:
	var steps := maxi(absi(b.x - a.x), absi(b.y - a.y)) * 2
	for s in range(1, steps):
		var t := float(s) / steps
		var x := lerpf(a.x, b.x, t)
		var y := lerpf(a.y, b.y, t)
		if _test(Vector2i(floori(x + 0.5), floori(y + 0.5))) or _test(Vector2i(floori(x + 0.2), floori(y + 0.2))) or _test(Vector2i(floori(x + 0.8), floori(y + 0.8))):
			return false
	return true


## The nearest open place to a point (itself when it's open), within a few
## yards; the point when there's none.
func free_spot(point: Vector3) -> Vector3:
	_near_y = point.y
	var here := cell_of(point)
	if not blocked(here):
		return point
	for ring in range(1, 8):
		var best := Vector2i.ZERO
		var best_distance := INF
		for x in range(-ring, ring + 1):
			for y in range(-ring, ring + 1):
				if maxi(absi(x), absi(y)) != ring:
					continue
				var cell := here + Vector2i(x, y)
				if not blocked(cell):
					var distance := _center(cell).distance_to(point)
					if distance < best_distance:
						best_distance = distance
						best = cell
		if best_distance < INF:
			return _center(best) + Vector3.UP * 0.2
	return point
