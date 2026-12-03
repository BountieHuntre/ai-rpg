class_name WorldMap
extends Control
## The world map (M), like classic's: a large framed map over a darkened
## screen. It opens on the zone the player is in, showing the zone's map (the
## same top-down picture the minimap uses, Minimap.map_texture), the player's
## arrow and the party's dots, with the name of the place under the mouse
## along the top. The dropdown picks another zone or the continent: the
## continent's painted map (assets/textures/world_map/<continent>.png and
## data/world_map/<continent>.json, baked by tools/world/draw_game_map.py),
## every zone of the world plan on it, the ones the character hasn't been in
## (GameState.explored_zones) under fog with their names faded, the seas,
## capes and isles named, a compass, and the player and party placed by the
## baked table of where world points fall on it (the map bends the zones'
## squares). It shows at a whole number of pixels per map pixel once that
## fits; the wheel zooms by steps toward the mouse and dragging pans. Clicking
## a built zone opens it; right-click goes back to the continent. Without a
## continent map the World view lays the zones' pictures side by side. Every quest giver's "!" or "?" shows, with
## the objectives of quests underway: the spawn areas of creatures they need
## (the minimap's), places to explore and chests holding what they need;
## hover one for what it is. The game carries on behind it. Sizes are in HUD
## units, times ui_scale.

const WORLD := "World"
static var TITLE_BAR := 13.0
static var BORDER := 4.0
const BACK := Color(0.08, 0.07, 0.06, 0.97)
const FRAME := Color(0.55, 0.45, 0.25)
const DIM := Color(0, 0, 0, 0.55)
const GOLD := Color("ffd100")
const ZONE_EDGE := Color(1, 0.82, 0.2, 0.9)
const PLAYER_ARROW := Color(1, 0.85, 0.2)
const LOADING := Color(0.7, 0.7, 0.7)
const FOG := Color(0.86, 0.79, 0.63)
const PAPER_EDGE := Color(0.93, 0.86, 0.7)
const INK := Color(0.23, 0.16, 0.09)
const WATER_INK := Color(0.18, 0.3, 0.39, 0.85)
const FACTION_INK := {
	"alliance": Color(0.11, 0.24, 0.43), "horde": Color(0.48, 0.12, 0.08),
	"contested": Color(0.29, 0.2, 0.07), "neutral": Color(0.17, 0.29, 0.16),
}
const UNEXPLORED_INK := Color(0.44, 0.37, 0.27)
## How thick the fog over unexplored zones lies on the continent map.
static var FOG_ALPHA := 0.55
## The most screen pixels a map pixel is drawn at, zoomed all the way in.
static var ZOOM_MOST := 4.0
## Zone names' size in map yards (a fifth of the zone across, kept between these).
static var NAME_YARDS_LEAST := 85.0
static var NAME_YARDS_MOST := 150.0
## Zone names never smaller or bigger than these, in HUD units.
static var NAME_LEAST := 4.5
static var NAME_MOST := 12.0
## Seas' and coasts' names, in map yards.
static var SEA_NAME_YARDS := 150.0
static var COAST_NAME_YARDS := 95.0
## The compass rose's size, in HUD units.
static var COMPASS_SIZE := 14.0
## Screen pixels the mouse moves before a press becomes a drag.
static var DRAG_START := 4.0

var _player: Player
var _world: World
var _minimap: Minimap
var _ui_scale := 1.0
## The zone shown, or WORLD.
var _view := ""
var _map := Control.new()
var _picker := OptionButton.new()
## Map side in HUD units.
var _side := 200.0
## What the mouse can point at: [[map position, radius, tooltip lines], ...].
var _hotspots: Array = []
var _hover_lines: Array = []
## The continent's painted map: its data (data/world_map/<continent>.json),
## picture, and each zone's outlines as polygons ([outer loops, holes]).
var _chart: Dictionary = {}
var _chart_picture: Texture2D
var _chart_shapes: Dictionary = {}
## The continent view's name in the dropdown: the continent's, else WORLD.
var _world_view := WORLD
## The picture's own node (drawn crisp) and what's drawn over it.
var _picture := Control.new()
var _overlay := Control.new()
## Screen pixels per map pixel, and the map yards at the view's top left.
var _zoom := 1.0
var _origin := Vector2.ZERO
var _press_at := Vector2.ZERO
var _pressed := false
var _dragging := false
var _hovered_zone: Dictionary = {}


func setup(player: Player, world: World, minimap: Minimap, ui_scale: float, screen: Vector2) -> void:
	_player = player
	_world = world
	_minimap = minimap
	_ui_scale = ui_scale
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = screen * ui_scale
	_minimap.map_ready.connect(func(_zone_name: String) -> void: _map.queue_redraw())
	var dim := ColorRect.new()
	dim.color = DIM
	dim.size = size
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	_side = floorf(minf(screen.y - TITLE_BAR - BORDER * 2 - 16, screen.x - BORDER * 2 - 16))
	var panel_size := Vector2(_side + BORDER * 2, _side + TITLE_BAR + BORDER)
	var at := ((screen - panel_size) / 2.0).floor()
	var panel := UiStyle.panel(self, panel_size, ui_scale)
	panel.position = at * ui_scale
	move_child(panel, -1)
	UiStyle.title(panel, Vector2(BORDER + 1, 1.5), "World Map", ui_scale, 8)
	_picker.position = Vector2(panel_size.x / 2 - 40, 1.5) * ui_scale
	_picker.size = Vector2(80, 9) * ui_scale
	_picker.add_theme_font_size_override("font_size", roundi(6 * ui_scale))
	_picker.get_popup().add_theme_font_size_override("font_size", roundi(6 * ui_scale))
	_picker.focus_mode = Control.FOCUS_NONE
	_load_chart()
	_picker.add_item(_world_view)
	for zone in _world.zones:
		_picker.add_item(zone.zone_name)
	_picker.item_selected.connect(func(index: int) -> void: show_view(_picker.get_item_text(index)))
	panel.add_child(_picker)
	UiStyle.close_button(panel, Vector2(panel_size.x - 11, 2), ui_scale, close)
	_map.position = Vector2(BORDER, TITLE_BAR) * ui_scale
	_map.size = Vector2.ONE * _side * ui_scale
	_map.clip_contents = true
	_map.mouse_filter = Control.MOUSE_FILTER_STOP
	_map.draw.connect(_draw_map)
	_map.gui_input.connect(_on_map_input)
	panel.add_child(_map)
	for layer: Control in [_picture, _overlay]:
		layer.size = _map.size
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_map.add_child(layer)
	_picture.draw.connect(_draw_picture)
	_overlay.draw.connect(_draw_overlay)


## Reads the continent's painted map, if it has one.
func _load_chart() -> void:
	var key := _world.continent
	var data: Variant = Mods.read_json("res://data/world_map/%s.json" % key)
	var picture_path := "res://assets/textures/world_map/%s.png" % key
	if not data is Dictionary or not ResourceLoader.exists(picture_path):
		return
	_chart = data
	_chart_picture = load(picture_path)
	_world_view = str(_chart.continent)
	for zone: Dictionary in _chart.zones:
		var outer: Array[PackedVector2Array] = []
		var holes: Array[PackedVector2Array] = []
		for i in zone.loops.size():
			var flat: Array = zone.loops[i]
			var loop := PackedVector2Array()
			for n in range(0, flat.size(), 2):
				loop.append(Vector2(flat[n], flat[n + 1]))
			if loop.size() < 3:
				continue
			if zone.holes[i]:
				holes.append(loop)
			elif not Geometry2D.triangulate_polygon(loop).is_empty():
				outer.append(loop)
		_chart_shapes[zone.key] = [outer, holes]


func toggle() -> void:
	if visible:
		close()
	else:
		open()


## Opens on the zone the player is in.
func open() -> void:
	visible = true
	_minimap.hover_blocked = true
	show_view(_world.zone_at(_player.global_position).zone_name)


func close() -> bool:
	if not visible:
		return false
	visible = false
	_minimap.hover_blocked = false
	_show_tooltip([])
	return true


func is_open() -> bool:
	return visible


func show_view(view: String) -> void:
	if view == _world_view and _view != view:
		_fit_chart()
	_view = view
	for i in _picker.item_count:
		if _picker.get_item_text(i) == view:
			_picker.select(i)
	var zone := _world.zone_named(view)
	if zone:
		_minimap.map_texture(zone)
	elif not _on_chart():
		for each in _world.zones:
			_minimap.map_texture(each)
	_hovered_zone = {}
	_map.queue_redraw()
	_picture.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if Settings.pressed(event, "world_map"):
		toggle()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if visible:
		_map.queue_redraw()
		_overlay.queue_redraw()
		var lines := []
		var mouse := _map.get_local_mouse_position()
		if _on_chart():
			var over := Rect2(Vector2.ZERO, _map.size).has_point(mouse)
			_hovered_zone = _chart_zone_at(_from_screen(mouse)) if over and not _dragging else {}
			if not _hovered_zone.is_empty():
				lines = _chart_zone_lines(_hovered_zone)
		elif Rect2(Vector2.ZERO, _map.size).has_point(mouse):
			for i in range(_hotspots.size() - 1, -1, -1):
				if mouse.distance_to(_hotspots[i][0]) <= _hotspots[i][1]:
					lines = _hotspots[i][2]
					break
		_show_tooltip(lines)


func _show_tooltip(lines: Array) -> void:
	if lines != _hover_lines and _minimap.tooltip:
		_hover_lines = lines
		_minimap.tooltip.show_lines(lines)


# Where things are: world points (x, z) to pixels on the map and back.

## The world square the map shows: [top left (x, z), yards across].
func _bounds() -> Array:
	var zone := _world.zone_named(_view)
	if zone:
		return [zone.center - Vector2.ONE * zone.size / 2.0, zone.size]
	var low := Vector2.INF
	var high := -Vector2.INF
	for each in _world.zones:
		low = low.min(each.center - Vector2.ONE * each.size / 2.0)
		high = high.max(each.center + Vector2.ONE * each.size / 2.0)
	var across := maxf(high.x - low.x, high.y - low.y)
	# Centered in the square.
	return [(low + high) / 2.0 - Vector2.ONE * across / 2.0, across]


func _to_map(point: Vector2) -> Vector2:
	var bounds := _bounds()
	return (point - bounds[0]) / bounds[1] * _map.size


func _to_world(at: Vector2) -> Vector2:
	var bounds := _bounds()
	return bounds[0] + at / _map.size * bounds[1]


func _draw_map() -> void:
	if _on_chart():
		_map.draw_rect(Rect2(Vector2.ZERO, _map.size), BACK)
		return
	_map.draw_rect(Rect2(Vector2.ZERO, _map.size), Minimap.OUTSIDE)
	var font := _map.get_theme_default_font()
	var mouse := _map.get_local_mouse_position()
	var hovered := Rect2(Vector2.ZERO, _map.size).has_point(mouse)
	var shown: Array[Zone] = []
	var zone := _world.zone_named(_view)
	if zone:
		shown.append(zone)
	else:
		shown.assign(_world.zones)
	var caption := ""
	for each in shown:
		var rect := Rect2(_to_map(each.center - Vector2.ONE * each.size / 2.0), Vector2.ONE * each.size / _bounds()[1] * _map.size.x)
		var texture := _minimap.map_texture(each)
		if texture:
			_map.draw_texture_rect(texture, rect, false)
		else:
			_centered(font, rect.get_center(), "Drawing the map...", LOADING, 7)
		if zone == null:
			var over := hovered and rect.has_point(mouse)
			_map.draw_rect(rect, ZONE_EDGE if over else Color(0, 0, 0, 0.6), false, maxf(_ui_scale * (1.5 if over else 1.0), 1.0))
			_centered(font, rect.get_center(), each.zone_name, GOLD, 9)
			if over:
				caption = each.zone_name
	# The place under the mouse, as classic names the area you point at.
	if zone and hovered:
		caption = zone.zone_name
		var point := _to_world(mouse)
		for place: Array in zone.places:
			if point.distance_to(place[1]) <= float(place[2]):
				caption = str(place[0]).capitalize() if str(place[0]).begins_with("the ") else str(place[0])
				break
	if caption != "":
		_centered(font, Vector2(_map.size.x / 2.0, 10 * _ui_scale), caption, GOLD, 9)
	_draw_quests(font)
	# The party's dots, then the player's arrow on top.
	for bot in Party.members:
		if is_instance_valid(bot) and _on_view(bot.global_position):
			var at := _to_map(Vector2(bot.global_position.x, bot.global_position.z))
			_map.draw_circle(at, 2.6 * _ui_scale, Color.BLACK)
			_map.draw_circle(at, 2.0 * _ui_scale, Targeting.PLAYER_COLOR)
	if _on_view(_player.global_position):
		var center := _to_map(Vector2(_player.global_position.x, _player.global_position.z))
		var forward := Vector2(-sin(_player.facing), -cos(_player.facing))
		var side := Vector2(-forward.y, forward.x)
		var tip := center + forward * 6.0 * _ui_scale
		var back := center - forward * 3.5 * _ui_scale
		var arrow := PackedVector2Array([tip, back + side * 4.0 * _ui_scale, center - forward * 1.5 * _ui_scale, back - side * 4.0 * _ui_scale])
		_map.draw_colored_polygon(arrow, PLAYER_ARROW)
		_map.draw_polyline(arrow + PackedVector2Array([tip]), Color.BLACK, maxf(_ui_scale * 0.7, 1.0))


## Quest objectives, then quest givers' markers over them, each a hotspot.
func _draw_quests(font: Font) -> void:
	_hotspots = []
	var per_yard := _map.size.x / float(_bounds()[1])
	# Spawn areas of creatures quests underway need.
	for area: Array in _minimap.quest_areas():
		var point: Vector2 = area[0]
		if _on_view(Vector3(point.x, 0, point.y)):
			_hotspots.append(_area(point, float(area[1]) * per_yard, area[2]))
	# Places to explore.
	for id: int in GameState.quests:
		var place_name := QuestLog.explore_place(id)
		if place_name.is_empty() or GameState.quests[id].get("explored", false):
			continue
		for place: Array in _world.places():
			var point: Vector2 = place[1]
			if place[0] == place_name and _on_view(Vector3(point.x, 0, point.y)):
				_hotspots.append(_area(point, float(place[2]) * per_yard, [[QuestLog.place_title(place_name), "", Color.WHITE],
					[QuestDB.get_quest(id).title, "", QuestLog.YELLOW], [" - %s explored" % QuestLog.place_title(place_name), "", Minimap.GREY]]))
	# Chests holding what quests need: small gold diamonds.
	for object: GameObject in get_tree().get_nodes_in_group("game_objects"):
		if not object.is_spawned() or not object.is_usable() or not _on_view(object.global_position):
			continue
		var at := _to_map(Vector2(object.global_position.x, object.global_position.z))
		var r := 2.5 * _ui_scale
		var diamond := PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)])
		_map.draw_colored_polygon(diamond, Minimap.AREA_EDGE)
		_map.draw_polyline(diamond + PackedVector2Array([diamond[0]]), Color.BLACK, maxf(_ui_scale * 0.6, 1.0))
		_hotspots.append([at, r + 2.0 * _ui_scale, [[object.object_name(), "", Color.WHITE], ["Holds what a quest needs", "", QuestLog.YELLOW]]])
	# Every quest giver with something for the player.
	var font_size := roundi(10 * _ui_scale)
	for npc: Npc in get_tree().get_nodes_in_group("npcs"):
		var marker := QuestLog.marker(npc.npc_id())
		if str(marker[0]).is_empty() or not _on_view(npc.global_position):
			continue
		var at := _to_map(Vector2(npc.global_position.x, npc.global_position.z))
		var spot := at + Vector2(-2.5, 3.5) * _ui_scale
		_map.draw_string_outline(font, spot, marker[0], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, maxi(roundi(2 * _ui_scale), 2), Color.BLACK)
		_map.draw_string(font, spot, marker[0], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, marker[1])
		_hotspots.append([at, 5.0 * _ui_scale, Minimap.npc_lines(npc)])


## A shaded quest area (at least a few pixels across), as a hotspot.
func _area(point: Vector2, radius: float, lines: Array) -> Array:
	var at := _to_map(point)
	var r := maxf(radius, 3.0 * _ui_scale)
	_map.draw_circle(at, r, Minimap.AREA_COLOR)
	_map.draw_arc(at, r, 0.0, TAU, 32, Minimap.AREA_EDGE, maxf(_ui_scale, 1.0))
	return [at, r, lines]


## Whether a point is on the zone shown (anywhere, on the world map).
func _on_view(point: Vector3) -> bool:
	var zone := _world.zone_named(_view)
	return zone == null or zone.contains(Vector2(point.x, point.z))


func _centered(font: Font, at: Vector2, text: String, color: Color, font_size: int) -> void:
	var pixels := roundi(font_size * _ui_scale)
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	var spot := at + Vector2(-width / 2.0, pixels / 3.0)
	_map.draw_string_outline(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, maxi(roundi(2 * _ui_scale), 2), Color.BLACK)
	_map.draw_string(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, color)


## Left-click a zone on the world map to open it; right-click zooms out. On
## the continent's map the wheel zooms and dragging pans.
func _on_map_input(event: InputEvent) -> void:
	if _on_chart():
		_chart_input(event)
		return
	var button := event as InputEventMouseButton
	if button == null or not button.pressed:
		return
	if button.button_index == MOUSE_BUTTON_RIGHT and _view != _world_view:
		show_view(_world_view)
	elif button.button_index == MOUSE_BUTTON_LEFT and _view == _world_view:
		var point := _to_world(button.position)
		for zone in _world.zones:
			if zone.contains(point):
				show_view(zone.zone_name)
				break


func _text(parent: Control, at: Vector2, text: String, color: Color, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.position = at * _ui_scale
	label.add_theme_font_size_override("font_size", roundi(font_size * _ui_scale))
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


# The continent's painted map.

func _on_chart() -> bool:
	return not _chart.is_empty() and _view == _world_view


## Screen pixels per map yard.
func _per_yard() -> float:
	return _zoom / float(_chart.yards)


func _to_screen(point: Vector2) -> Vector2:
	return (point - _origin) * _per_yard()


func _from_screen(at: Vector2) -> Vector2:
	return _origin + at / _per_yard()


## The zoom steps: the whole picture in view (at a whole number of pixels
## once that fits), then each whole number up to ZOOM_MOST.
func _zoom_steps() -> Array[float]:
	var bounds: Array = _chart.bounds
	var pixels := Vector2(float(bounds[2]), float(bounds[3])) / float(_chart.yards)
	var fit := minf(_map.size.x / pixels.x, _map.size.y / pixels.y)
	var steps: Array[float] = [floorf(fit) if fit >= 1.0 else fit]
	for n in range(int(steps[0]) + 1, int(ZOOM_MOST) + 1):
		steps.append(float(n))
	return steps


func _fit_chart() -> void:
	if _chart.is_empty():
		return
	_zoom = _zoom_steps()[0]
	var bounds: Array = _chart.bounds
	var middle := Vector2(float(bounds[0]) + float(bounds[2]) / 2.0, float(bounds[1]) + float(bounds[3]) / 2.0)
	_origin = middle - _map.size / 2.0 / _per_yard()
	_keep_in_view()


## Keeps the picture over the view, centred where it's smaller than it.
func _keep_in_view() -> void:
	var bounds: Array = _chart.bounds
	var low := Vector2(float(bounds[0]), float(bounds[1]))
	var across := Vector2(float(bounds[2]), float(bounds[3]))
	var seen := _map.size / _per_yard()
	for axis in 2:
		if seen[axis] >= across[axis]:
			_origin[axis] = low[axis] + (across[axis] - seen[axis]) / 2.0
		else:
			_origin[axis] = clampf(_origin[axis], low[axis], low[axis] + across[axis] - seen[axis])
	# Whole screen pixels, so the picture's pixels stay square.
	_origin = (_origin * _per_yard()).round() / _per_yard()
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if _zoom >= 1.0 else CanvasItem.TEXTURE_FILTER_LINEAR
	_picture.queue_redraw()


func _chart_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button and button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var steps := _zoom_steps()
		var at := steps.find(_zoom)
		if at < 0:
			at = 0
		at = clampi(at + (1 if button.button_index == MOUSE_BUTTON_WHEEL_UP else -1), 0, steps.size() - 1)
		var under := _from_screen(button.position)
		_zoom = steps[at]
		_origin = under - button.position / _per_yard()
		_keep_in_view()
	elif button and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			_pressed = true
			_dragging = false
			_press_at = button.position
		else:
			if _pressed and not _dragging:
				var zone := _chart_zone_at(_from_screen(button.position))
				if not zone.is_empty() and _world.zone_named(str(zone.name)):
					show_view(str(zone.name))
			_pressed = false
			_dragging = false
	var motion := event as InputEventMouseMotion
	if motion and _pressed:
		if not _dragging and motion.position.distance_to(_press_at) >= DRAG_START * _ui_scale / 3.0:
			_dragging = true
		if _dragging:
			_origin -= motion.relative / _per_yard()
			_keep_in_view()


## The zone of the plan at a map point, or {}.
func _chart_zone_at(point: Vector2) -> Dictionary:
	for zone: Dictionary in _chart.zones:
		var shapes: Array = _chart_shapes.get(zone.key, [[], []])
		for loop: PackedVector2Array in shapes[0]:
			if Geometry2D.is_point_in_polygon(point, loop):
				for hole: PackedVector2Array in shapes[1]:
					if Geometry2D.is_point_in_polygon(point, hole):
						return {}
				return zone
	return {}


func _explored(zone: Dictionary) -> bool:
	return GameState.explored_zones.has(str(zone.name))


func _chart_zone_lines(zone: Dictionary) -> Array:
	var lines := [[str(zone.name), "", Color.WHITE]]
	var levels: Variant = zone.levels
	if levels is Array and not levels.is_empty():
		lines.append(["Levels %d-%d" % [levels[0], levels[1]], "", QuestLog.YELLOW])
	elif str(zone.kind) == "city":
		lines.append(["Capital", "", QuestLog.YELLOW])
	if not _explored(zone):
		lines.append(["Unexplored", "", Minimap.GREY])
	return lines


## Where a world point (x, z) is on the continent's map: the baked table's
## map points round it, mixed by how near each is.
func _chart_point(point: Vector2) -> Vector2:
	var place: Dictionary = _chart.place
	var step := float(place.step)
	var cols := int(place.cols)
	var rows := int(place.rows)
	var points: Array = place.points
	var cell := (point - Vector2(float(place.x0), float(place.z0))) / step
	var c := clampi(floori(cell.x), 0, cols - 2)
	var r := clampi(floori(cell.y), 0, rows - 2)
	var t := (cell - Vector2(c, r)).clamp(Vector2.ZERO, Vector2.ONE)
	var corner := func(cc: int, rr: int) -> Vector2:
		var i := (rr * cols + cc) * 2
		return Vector2(float(points[i]), float(points[i + 1]))
	var top: Vector2 = (corner.call(c, r) as Vector2).lerp(corner.call(c + 1, r), t.x)
	var bottom: Vector2 = (corner.call(c, r + 1) as Vector2).lerp(corner.call(c + 1, r + 1), t.x)
	return top.lerp(bottom, t.y)


## The picture, with fog over the zones not yet explored.
func _draw_picture() -> void:
	if not _on_chart():
		return
	var bounds: Array = _chart.bounds
	var low := Vector2(float(bounds[0]), float(bounds[1]))
	var across := Vector2(float(bounds[2]), float(bounds[3]))
	_picture.draw_texture_rect(_chart_picture, Rect2(_to_screen(low), across * _per_yard()), false)
	_picture.draw_set_transform(-_origin * _per_yard(), 0.0, Vector2.ONE * _per_yard())
	var fog := Color(FOG, FOG_ALPHA)
	for zone: Dictionary in _chart.zones:
		if _explored(zone):
			continue
		for loop: PackedVector2Array in _chart_shapes.get(zone.key, [[], []])[0]:
			_picture.draw_colored_polygon(loop, fog)
	_picture.draw_set_transform(Vector2.ZERO)


## Names, the hovered zone's outline, the compass, the party and the player.
func _draw_overlay() -> void:
	if not _on_chart():
		return
	var font := UiStyle.title_font()
	var plain := _overlay.get_theme_default_font()
	var per_yard := _per_yard()
	var view := Rect2(Vector2.ZERO, _map.size)
	# The hovered zone's outline in gold.
	if not _hovered_zone.is_empty():
		for loop: PackedVector2Array in _chart_shapes.get(_hovered_zone.key, [[], []])[0]:
			var screen := PackedVector2Array()
			for p in loop:
				screen.append(_to_screen(p))
			screen.append(screen[0])
			_overlay.draw_polyline(screen, ZONE_EDGE, maxf(_ui_scale * 0.8, 1.5))
	# Seas, capes and isles.
	for water: Dictionary in _chart.waters:
		var yards := SEA_NAME_YARDS if water.sea else COAST_NAME_YARDS
		var pixels := roundi(yards * per_yard)
		if pixels < roundi(3 * _ui_scale):
			continue
		var at := _to_screen(Vector2(float(water.x), float(water.z)))
		_overlay.draw_set_transform(at, deg_to_rad(float(water.turn)), Vector2.ONE)
		var width := plain.get_string_size(str(water.name), HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
		_overlay.draw_string(font, Vector2(-width / 2.0, pixels / 3.0), str(water.name), HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, WATER_INK)
	_overlay.draw_set_transform(Vector2.ZERO)
	# Zone names and levels, in ink by faction; faded for the unexplored.
	for zone: Dictionary in _chart.zones:
		var at := _to_screen(Vector2(float(zone.middle[0]), float(zone.middle[1])))
		if not view.grow(60 * _ui_scale).has_point(at):
			continue
		var yards := clampf(float(zone.size) / 6.0, NAME_YARDS_LEAST, NAME_YARDS_MOST)
		var pixels := roundi(clampf(yards * per_yard, NAME_LEAST * _ui_scale, NAME_MOST * _ui_scale))
		var known := _explored(zone)
		var ink: Color = FACTION_INK.get(str(zone.faction), INK) if known else UNEXPLORED_INK
		_ink_text(font, at, str(zone.name), ink, pixels)
		var levels: Variant = zone.levels
		var line := ("%d-%d" % [levels[0], levels[1]]) if levels is Array and not levels.is_empty() else ("Capital" if str(zone.kind) == "city" else "")
		if line != "":
			_ink_text(plain, at + Vector2(0, pixels * 0.95), line, INK if known else UNEXPLORED_INK, roundi(pixels * 0.72))
	# The compass in the picture's bottom right corner, or the view's.
	var bounds: Array = _chart.bounds
	var corner := _to_screen(Vector2(float(bounds[0]) + float(bounds[2]), float(bounds[1]) + float(bounds[3]))).min(_map.size)
	_draw_compass(corner - Vector2(1.2, 1.3) * COMPASS_SIZE * _ui_scale)
	# The zone under the mouse, along the top.
	if not _hovered_zone.is_empty():
		var pixels := roundi(9 * _ui_scale)
		var text := str(_hovered_zone.name)
		var spot := Vector2((_map.size.x - font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x) / 2.0, 10 * _ui_scale + pixels / 3.0)
		_overlay.draw_string_outline(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, maxi(roundi(2 * _ui_scale), 2), Color.BLACK)
		_overlay.draw_string(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, GOLD)
	# The party's dots, then the player's arrow.
	for bot in Party.members:
		if is_instance_valid(bot):
			var spot := _to_screen(_chart_point(Vector2(bot.global_position.x, bot.global_position.z)))
			_overlay.draw_circle(spot, 2.6 * _ui_scale, Color.BLACK)
			_overlay.draw_circle(spot, 2.0 * _ui_scale, Targeting.PLAYER_COLOR)
	var center := _to_screen(_chart_point(Vector2(_player.global_position.x, _player.global_position.z)))
	var forward := Vector2(-sin(_player.facing), -cos(_player.facing))
	var side := Vector2(-forward.y, forward.x)
	var tip := center + forward * 6.0 * _ui_scale
	var back := center - forward * 3.5 * _ui_scale
	var arrow := PackedVector2Array([tip, back + side * 4.0 * _ui_scale, center - forward * 1.5 * _ui_scale, back - side * 4.0 * _ui_scale])
	_overlay.draw_colored_polygon(arrow, PLAYER_ARROW)
	_overlay.draw_polyline(arrow + PackedVector2Array([tip]), Color.BLACK, maxf(_ui_scale * 0.7, 1.0))


## Ink lettering edged with the paper's colour, centred on a point.
func _ink_text(font: Font, at: Vector2, text: String, color: Color, pixels: int) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	var spot := at + Vector2(-width / 2.0, pixels / 3.0)
	_overlay.draw_string_outline(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, maxi(roundi(pixels / 4.0), 2), PAPER_EDGE)
	_overlay.draw_string(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, color)


## A compass rose: eight points, north in red.
func _draw_compass(at: Vector2) -> void:
	var r := COMPASS_SIZE * _ui_scale
	_overlay.draw_arc(at, r * 0.55, 0.0, TAU, 32, INK, maxf(_ui_scale * 0.6, 1.0))
	for n in 8:
		var angle := n * PI / 4.0
		var length := r if n % 2 == 0 else r * 0.55
		var dir := Vector2(sin(angle), -cos(angle))
		var across := Vector2(-dir.y, dir.x) * r * 0.13
		var point := at + dir * length
		_overlay.draw_colored_polygon(PackedVector2Array([point, at + across, at]), INK)
		_overlay.draw_colored_polygon(PackedVector2Array([point, at - across, at]), Color(0.6, 0.19, 0.12) if n == 0 else PAPER_EDGE)
		_overlay.draw_polyline(PackedVector2Array([point, at - across, at, at + across, point]), INK, maxf(_ui_scale * 0.4, 1.0))
	var font := UiStyle.title_font()
	_ink_text(font, at + Vector2(0, -r * 1.25), "N", INK, roundi(5 * _ui_scale))
