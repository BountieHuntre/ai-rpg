class_name ZoneLand
extends RefCounted
## A zone's land as the world map has it (data/world/zone_land, written by
## tools/world/export_zone_land.py from the map's own rules): which cells of
## world yards round the zone are its land, its sea, another zone's or
## highland. The zone takes all of it (Zone.owns): its square, the coastal
## land the map gives it past its square, and the sea nearest that land.
## Read once, before the ground's worker threads, which then only read it.

const DIR := "res://data/world/zone_land/"
## The zone's own cells: these low bits are 1 (land or sea).
const OWN := 1
const SEA_BIT := 0x80

var square := Rect2()
var bounds := Rect2()
var origin := Vector2.ZERO
var step := 10.0
var cols := 0
var rows := 0
var cells := PackedByteArray()
## The zone names by code (1 the zone itself).
var zones: Array = []
## Yards from each cell's middle to the nearest land not the zone's (another
## zone's or highland): where its edge mountains stand.
var border := PackedFloat32Array()
## Yards from each cell's middle to the shore: positive on land, negative
## at sea.
var shore := PackedFloat32Array()


## The land of a zone by name, or null when it has none exported.
static func load_for(zone_name: String) -> ZoneLand:
	var key := ZoneEdits.key_for(zone_name)
	if not FileAccess.file_exists(DIR + key + ".json"):
		return null
	var header: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + key + ".json"))
	if not header is Dictionary:
		return null
	var land := ZoneLand.new()
	land.step = float(header.step)
	land.cols = int(header.cols)
	land.rows = int(header.rows)
	land.origin = Vector2(header.origin[0], header.origin[1])
	land.bounds = Rect2(land.origin, Vector2(land.cols, land.rows) * land.step)
	var s: Array = header.square
	land.square = Rect2(s[0], s[1], s[2] - s[0], s[3] - s[1])
	land.zones = header.zones
	land.cells = FileAccess.get_file_as_bytes(DIR + key + ".bin")
	if land.cells.size() != land.cols * land.rows:
		push_error("ZoneLand: %s.bin is the wrong size" % key)
		return null
	land._make_fields()
	land._make_near_mask()
	return land


## Cells of foreign land within this many cells (NEAR_REACH) of each cell:
## 1 where there are any, so `border_near` answers at once for the rest
## (most of a zone), with the same answer it works out.
const NEAR_REACH := 3
var _near := PackedByteArray()


func _make_near_mask() -> void:
	var across := PackedByteArray()
	across.resize(cols * rows)
	for row in rows:
		for column in cols:
			if _foreign_land(column, row):
				for c in range(maxi(column - NEAR_REACH, 0), mini(column + NEAR_REACH, cols - 1) + 1):
					across[row * cols + c] = 1
	_near.resize(cols * rows)
	for row in rows:
		for column in cols:
			if across[row * cols + column] == 1:
				for r in range(maxi(row - NEAR_REACH, 0), mini(row + NEAR_REACH, rows - 1) + 1):
					_near[r * cols + column] = 1


## The cell's byte at (column, row), or -1 off the grid.
func code(column: int, row: int) -> int:
	if column < 0 or row < 0 or column >= cols or row >= rows:
		return -1
	return cells[row * cols + column]


func cell_of(point: Vector2) -> Vector2i:
	return Vector2i(floori((point.x - origin.x) / step), floori((point.y - origin.y) / step))


## Whether a point is the zone's: its land or its sea.
func owns(point: Vector2) -> bool:
	var at := cell_of(point)
	var c := code(at.x, at.y)
	return c >= 0 and (c & 0x7F) == OWN


func is_sea(point: Vector2) -> bool:
	var at := cell_of(point)
	var c := code(at.x, at.y)
	return c < 0 or c & SEA_BIT != 0


## Whether a cell is land the zone doesn't own: its edge mountains stand
## against it. Off the grid counts as open sea.
func _foreign_land(column: int, row: int) -> bool:
	var c := code(column, row)
	return c >= 0 and c & SEA_BIT == 0 and (c & 0x7F) != OWN


## Yards to the nearest land not the zone's, exactly (to the cells' edges),
## up to `limit`; `limit` or more when none is that near.
func border_near(point: Vector2, limit: float) -> float:
	var at := cell_of(point)
	var reach := ceili(limit / step)
	# None within reach of this cell: the search below would find none.
	if reach <= NEAR_REACH and at.x >= 0 and at.y >= 0 and at.x < cols and at.y < rows and _near[at.y * cols + at.x] == 0:
		return limit
	var best := limit
	for row in range(at.y - reach, at.y + reach + 1):
		for column in range(at.x - reach, at.x + reach + 1):
			if not _foreign_land(column, row):
				continue
			var low := origin + Vector2(column, row) * step
			var dx := maxf(maxf(low.x - point.x, point.x - low.x - step), 0.0)
			var dz := maxf(maxf(low.y - point.y, point.y - low.y - step), 0.0)
			best = minf(best, sqrt(dx * dx + dz * dz))
	return best


## Yards to the nearest land not the zone's, smoothly (between cells).
func border_distance(point: Vector2) -> float:
	return _sample(border, point)


## Yards to the shore, smoothly: positive on land, negative at sea.
func shore_distance(point: Vector2) -> float:
	return _sample(shore, point)


## A field's value at a point, bilinear between the cells' middles.
func _sample(field: PackedFloat32Array, point: Vector2) -> float:
	var g := (point - origin) / step - Vector2(0.5, 0.5)
	var c := clampi(floori(g.x), 0, cols - 2)
	var r := clampi(floori(g.y), 0, rows - 2)
	var fx := clampf(g.x - c, 0.0, 1.0)
	var fz := clampf(g.y - r, 0.0, 1.0)
	var i := r * cols + c
	var top := lerpf(field[i], field[i + 1], fx)
	var bottom := lerpf(field[i + cols], field[i + cols + 1], fx)
	return lerpf(top, bottom, fz)


## Works out the border and shore fields (distances between cells' middles,
## two passes of a chamfer).
func _make_fields() -> void:
	var far := 1e6
	border = _distance_to(func(c: int, r: int) -> bool: return _foreign_land(c, r))
	var to_sea := _distance_to(func(c: int, r: int) -> bool: return code(c, r) & SEA_BIT != 0)
	var to_land := _distance_to(func(c: int, r: int) -> bool: return code(c, r) & SEA_BIT == 0)
	shore = PackedFloat32Array()
	shore.resize(cols * rows)
	for i in cols * rows:
		# Half a cell either side of the line between land and sea.
		if cells[i] & SEA_BIT != 0:
			shore[i] = -(to_land[i] - step * 0.5) if to_land[i] < far else -far
		else:
			shore[i] = to_sea[i] - step * 0.5 if to_sea[i] < far else far


## Yards from each cell's middle to the nearest cell where `is_target` holds.
func _distance_to(is_target: Callable) -> PackedFloat32Array:
	var d := PackedFloat32Array()
	d.resize(cols * rows)
	var far := 1e6
	for r in rows:
		for c in cols:
			d[r * cols + c] = 0.0 if is_target.call(c, r) else far
	var straight := step
	var diagonal := step * sqrt(2.0)
	for r in rows:
		for c in cols:
			var i := r * cols + c
			var v := d[i]
			if c > 0:
				v = minf(v, d[i - 1] + straight)
			if r > 0:
				v = minf(v, d[i - cols] + straight)
				if c > 0:
					v = minf(v, d[i - cols - 1] + diagonal)
				if c < cols - 1:
					v = minf(v, d[i - cols + 1] + diagonal)
			d[i] = v
	for r in range(rows - 1, -1, -1):
		for c in range(cols - 1, -1, -1):
			var i := r * cols + c
			var v := d[i]
			if c < cols - 1:
				v = minf(v, d[i + 1] + straight)
			if r < rows - 1:
				v = minf(v, d[i + cols] + straight)
				if c < cols - 1:
					v = minf(v, d[i + cols + 1] + diagonal)
				if c > 0:
					v = minf(v, d[i + cols - 1] + diagonal)
			d[i] = v
	return d


## The zone's land area in square yards.
func land_area() -> float:
	var count := 0
	for i in cells.size():
		if cells[i] == OWN:
			count += 1
	return count * step * step
