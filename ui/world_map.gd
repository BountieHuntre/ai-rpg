class_name WorldMap
extends Control
## The world map (M), like classic's: a large framed map over a darkened
## screen. It opens on the zone the player is in, showing the zone's map (the
## same top-down picture the minimap uses, Minimap.map_texture), the player's
## arrow and the party's dots, with the name of the place under the mouse
## along the top. A zone with a painted map (assets/textures/zone_maps/<zone>.png
## and data/world_map/zones/<zone>.json, baked by tools/world/export_zone_maps.gd
## and paint_zone_maps.py) shows that in place of the render, in world yards,
## opening fitted to the window and zooming only in from there (panning
## as the continent's map does), its passes named in ink. The dropdown picks another zone, a continent or World: a
## continent's painted map (assets/textures/world_map/<continent>.png and
## data/world_map/<continent>.json, baked by tools/world/draw_game_map.py),
## every zone of the world plan on it, the ones the character hasn't been in
## (GameState.explored_zones) under fog with their names faded, the seas,
## capes and isles named, a compass, and the player and party placed by the
## baked table of where world points fall on it (the map bends the zones'
## squares). It shows at a whole number of pixels per map pixel once that
## fits; the wheel zooms by steps toward the mouse and dragging pans. Clicking
## a built zone on either continent opens its map, wherever the player is. Right-click goes back a step: from a zone to its
## continent, from a continent to the World view: one sheet of ocean with
## every continent on it (world.png, tools/world/draw_world_view.py), where
## clicking one opens it. Without a
## continent map the World view lays the zones' pictures side by side. Every quest giver's "!" or "?" shows, with
## the objectives of quests underway: the spawn areas of creatures they need
## (the minimap's), places to explore and chests holding what they need.
## Only quests have tooltips: the givers' markers and the objectives (hover
## one for what it is); the name of anything else under the mouse is along
## the map's top. The game carries on behind it. Sizes are in HUD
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
## Zones not built yet: drawn in grey (the picture's own greyscale, tinted by
## this) and named in this ink, edged in grey rather than paper.
const GREYED_TINT := Color(0.9, 0.9, 0.9)
const GREYED_INK := Color(0.2, 0.2, 0.2)
const GREYED_EDGE := Color(0.8, 0.8, 0.8)
const PLACE_GOLD := Color(1.0, 0.86, 0.45)
const PLACE_EDGE := Color(0.2, 0.12, 0.04)
const GLOW := Color(1.0, 0.9, 0.5)
## How thick the fog over unexplored zones lies on the continent map.
static var FOG_ALPHA := 0.55
## The most screen pixels a map pixel is drawn at, zoomed all the way in.
static var ZOOM_MOST := 4.0
## A zone's map opens filling the window and zooms in only, by this much of
## that each step, to this many times it.
static var ZONE_ZOOM_STEP := 0.5
static var ZONE_ZOOM_MOST := 4.0
## Seconds between redraws of the map's names and markers while nothing they
## show has changed (quests, chests); the player's arrow is drawn every frame.
static var REDRAW_EVERY := 0.5
## Zone names' size in map yards (a fifth of the zone across, kept between these).
static var NAME_YARDS_LEAST := 85.0
static var NAME_YARDS_MOST := 150.0
## Zone names never smaller or bigger than these, in HUD units.
static var NAME_LEAST := 4.5
static var NAME_MOST := 12.0
## The continents' names in the World view, in HUD units.
static var CONTINENT_NAME := 16.0
## Seas' and coasts' names, in map yards.
static var SEA_NAME_YARDS := 150.0
static var COAST_NAME_YARDS := 95.0
## The compass rose's size, in HUD units.
static var COMPASS_SIZE := 14.0
## Screen pixels the mouse moves before a press becomes a drag.
static var DRAG_START := 4.0
## A place's gold marker on a zone's painted map: this many times the yards it
## was drawn over, at least MARKER_LEAST and at most MARKER_MOST pixels wide
## (in HUD units, at the zoom the map opens at, growing with zooming).
static var MARKER_SIZE := 1.0
static var MARKER_LEAST := 14.0
static var MARKER_MOST := 34.0
## Place names under the markers, and the neighbouring zones' names, in HUD units.
static var PLACE_NAME := 5.0
static var NEIGHBOUR_NAME := 8.0
## The glow round a starting area's marker under the mouse: its reach in HUD
## units and its strength.
static var GLOW_REACH := 1.5
static var GLOW_ALPHA := 0.35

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
## The continents' painted maps by key: { data (data/world_map/<key>.json),
## picture, shapes (each zone's outlines as polygons, [outer loops, holes]),
## name }, all in the one map frame the continents share, so the World view
## lays them side by side as the world map concept has them.
var _charts: Dictionary = {}
## The World view's own picture, one sheet of ocean with every continent on it
## (assets/textures/world_map/world.png and data/world_map/world.json, baked
## by tools/world/draw_world_view.py): { picture, bounds }, or {} to lay the
## continents' own maps side by side.
var _world_sheet: Dictionary = {}
## The continent the character is on (a key of _charts).
var _home := ""
## The continent view's name in the dropdown: the home continent's, else WORLD.
var _world_view := WORLD
## The continent under the mouse in the World view (a key of _charts), or "".
var _hovered_key := ""
## The picture's own node (drawn crisp) and what's drawn over it.
var _picture := Control.new()
var _overlay := Control.new()
## What the mouse points at: the gold outline and the name along the top, on
## a layer of their own so pointing at something redraws only them.
var _hover := Control.new()
## The name along the top, and in the zones-side-by-side view the zone pointed at.
var _caption := ""
var _hovered_square := ""
## What the hover layer was last drawn for.
var _hover_drawn: Array = []
## The quest markers and objectives on a zone's map that show a tooltip:
## [[map position, radius, tooltip lines, or the quest giver's Npc], ...],
## made as they're drawn; and the tooltip showing.
var _hotspots: Array = []
var _hover_lines: Array = []
## The player's arrow and the party's dots, the only things redrawn every frame.
var _units := Control.new()
## What the map and overlay were last drawn for (_redraw_key), and how long
## since then, so they're drawn again only when something they show changes.
var _drawn_for: Array = []
var _since_drawn := 0.0
## What the hovered zone was last looked up for.
var _hover_asked: Array = []
## Screen pixels per map pixel, and the map yards at the view's top left.
var _zoom := 1.0
var _origin := Vector2.ZERO
var _press_at := Vector2.ZERO
var _pressed := false
var _dragging := false
var _hovered_zone: Dictionary = {}
# Zones' painted maps by zone name: { picture, data }, or {} for none.
var _sheets: Dictionary = {}
## The marker under the mouse that opens a map (a starting area's), as
## [screen rect, texture, view it opens], or [].
var _hovered_marker: Array = []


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
	if _charts.size() > 1 or _charts.is_empty():
		_picker.add_item(WORLD)
	if _charts.has(_home):
		_picker.add_item(_charts[_home].name)
	for key: String in _charts:
		if key != _home:
			_picker.add_item(_charts[key].name)
	for zone in _world.zones:
		_picker.add_item(zone.zone_name)
	# Then every other built zone with a painted map, wherever it is.
	for which: String in World.CONTINENTS:
		for zone_name: String in World.CONTINENTS[which]:
			if _world.zone_named(zone_name) == null and _has_map(zone_name):
				_picker.add_item(zone_name)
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
	for layer: Control in [_picture, _overlay, _hover, _units]:
		layer.size = _map.size
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_map.add_child(layer)
	_picture.draw.connect(_draw_picture)
	_overlay.draw.connect(_draw_overlay)
	_hover.draw.connect(_draw_hover)
	_units.draw.connect(_draw_units)


## Reads each continent's painted map, where it has one.
func _load_chart() -> void:
	_home = _world.continent
	for key: String in World.CONTINENTS:
		var data: Variant = Mods.read_json("res://data/world_map/%s.json" % key)
		var picture_path := "res://assets/textures/world_map/%s.png" % key
		if data is Dictionary and ResourceLoader.exists(picture_path):
			_charts[key] = { "data": data, "picture": load(picture_path), "shapes": _shapes_of(data), "name": str(data.continent) }
	if _charts.has(_home):
		_world_view = _charts[_home].name
	var world: Variant = Mods.read_json("res://data/world_map/world.json")
	if world is Dictionary and ResourceLoader.exists("res://assets/textures/world_map/world.png"):
		_world_sheet = { "picture": load("res://assets/textures/world_map/world.png"), "bounds": world.bounds, "yards": float(world.yards) }


## Each zone's outlines on a continent's map as polygons: { key: [outer loops, holes, bounding box] }.
func _shapes_of(chart: Dictionary) -> Dictionary:
	var shapes := {}
	for zone: Dictionary in chart.zones:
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
		# Its bounding box, so pointing tests skip zones far from the mouse.
		var box := Rect2()
		for i in outer.size():
			var around := Rect2(outer[i][0], Vector2.ZERO)
			for p in outer[i]:
				around = around.expand(p)
			box = around if i == 0 else box.merge(around)
		shapes[zone.key] = [outer, holes, box]
	return shapes


## A continent's coast: its zones' outlines merged into the land's outer loops,
## worked out the first time it's asked for and kept.
func _coast(key: String) -> Array:
	var chart: Dictionary = _charts[key]
	if chart.has("coast"):
		return chart.coast
	var land: Array[PackedVector2Array] = []
	for shapes: Array in chart.shapes.values():
		for loop: PackedVector2Array in shapes[0]:
			var piece := loop
			# Join it with every piece it touches, until it touches none.
			var joined := true
			while joined:
				joined = false
				for i in land.size():
					var outers: Array[PackedVector2Array] = []
					for each: PackedVector2Array in Geometry2D.merge_polygons(piece, land[i]):
						if not Geometry2D.is_polygon_clockwise(each):
							outers.append(each)
					if outers.size() == 1:
						piece = outers[0]
						land.remove_at(i)
						joined = true
						break
			land.append(piece)
	chart.coast = land
	return land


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
	var fit := _view != view
	_view = view
	if fit and (_on_chart() or not _sheet().is_empty()):
		_fit_chart()
	for i in _picker.item_count:
		if _picker.get_item_text(i) == view:
			_picker.select(i)
	var zone := _world.zone_named(view)
	if zone:
		_minimap.map_texture(zone)
	elif not _on_chart() and _sheet().is_empty():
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
		_units.queue_redraw()
		var mouse := _map.get_local_mouse_position()
		# What's pointed at, looked up again only when the mouse or the view moves.
		var asked := [mouse, _view, _zoom, _origin, _dragging]
		if asked != _hover_asked:
			_hover_asked = asked
			_look_under(mouse)
		var pointed := [_view, _zoom, _origin, _hovered_key, _hovered_zone.get("key", ""), _hovered_square, _caption, _hovered_marker.size()]
		if pointed != _hover_drawn:
			_hover_drawn = pointed
			_hover.queue_redraw()
		_since_drawn += _delta
		var key := [_view, _zoom, _origin, _map.size]
		if key != _drawn_for or _since_drawn >= REDRAW_EVERY:
			_drawn_for = key
			_since_drawn = 0.0
			_map.queue_redraw()
			_overlay.queue_redraw()


## Finds what the mouse points at: the zone (and continent) on the painted
## maps, the zone's square where the zones lie side by side, and the name
## along the top (on a zone's map the place under the mouse, as classic names
## the area you point at).
func _look_under(mouse: Vector2) -> void:
	var over := Rect2(Vector2.ZERO, _map.size).has_point(mouse) and not _dragging
	_hovered_zone = {}
	_hovered_key = ""
	_hovered_square = ""
	_hovered_marker = []
	_caption = ""
	_show_tooltip(_quest_lines_at(mouse) if over and not _on_chart() else [])
	if not over:
		return
	# A starting area's marker on its zone's map: it opens its own map.
	var sheet := _sheet() if not _on_chart() else {}
	for marker: Array in sheet.get("markers", []):
		if marker[4] != "" and _marker_rect(marker).has_point(mouse):
			_hovered_marker = [_marker_rect(marker), marker[3], marker[4]]
			_caption = marker[5]
			return
	if _on_chart():
		_hovered_zone = _chart_zone_at(_from_screen(mouse))
		if _view == WORLD and _hovered_key != "":
			_caption = str(_charts[_hovered_key].name)
		elif not _hovered_zone.is_empty():
			_caption = str(_hovered_zone.name)
		return
	var zone := _world.zone_named(_view)
	if zone == null and not _sheet().is_empty():
		# A zone away from here: its own name.
		_caption = _view
		return
	if zone == null:
		for each in _world.zones:
			if _square_of(each).has_point(mouse):
				_hovered_square = each.zone_name
				_caption = each.zone_name
		return
	_caption = zone.zone_name
	var point := _to_world(mouse)
	for place: Array in zone.places:
		if point.distance_to(place[1]) <= float(place[2]):
			_caption = str(place[0]).capitalize() if str(place[0]).begins_with("the ") else str(place[0])
			break


## The tooltip of the quest marker or objective under the mouse, or [].
## The last drawn is on top, so the givers' markers win over the areas.
func _quest_lines_at(mouse: Vector2) -> Array:
	for i in range(_hotspots.size() - 1, -1, -1):
		var spot: Array = _hotspots[i]
		if mouse.distance_to(spot[0]) <= spot[1]:
			if spot[2] is Array:
				return spot[2]
			return Minimap.npc_lines(spot[2]) if is_instance_valid(spot[2]) else []
	return []


func _show_tooltip(lines: Array) -> void:
	if lines != _hover_lines and _minimap.tooltip:
		_hover_lines = lines
		_minimap.tooltip.show_lines(lines)


## A zone's square on the map where the zones lie side by side.
func _square_of(each: Zone) -> Rect2:
	return Rect2(_to_map(each.center - Vector2.ONE * each.size / 2.0), Vector2.ONE * each.size / _bounds()[1] * _map.size.x)


## The gold outline of what's pointed at, and its name along the top.
func _draw_hover() -> void:
	if _on_chart() and _hovered_key != "":
		# In the World view the continent's coast, else the zone; drawn in
		# map yards through a transform rather than point by point.
		var loops: Array = _coast(_hovered_key) if _view == WORLD else \
			(_charts[_hovered_key].shapes.get(str(_hovered_zone.key), [[], []])[0] if not _hovered_zone.is_empty() else [])
		var per_yard := _per_yard()
		_hover.draw_set_transform(-_origin * per_yard, 0.0, Vector2.ONE * per_yard)
		var width := maxf(_ui_scale * 0.8, 1.5) / per_yard
		for loop: PackedVector2Array in loops:
			_hover.draw_polyline(loop + PackedVector2Array([loop[0]]), ZONE_EDGE, width)
		_hover.draw_set_transform(Vector2.ZERO)
	elif not _hovered_marker.is_empty():
		# The marker's own shape, offset all round in gold under a copy of it.
		var rect: Rect2 = _hovered_marker[0]
		var reach := GLOW_REACH * _ui_scale
		for i in 16:
			var step := Vector2.from_angle(TAU * i / 16.0) * reach
			_hover.draw_texture_rect(_hovered_marker[1], Rect2(rect.position + step, rect.size), false, Color(GLOW, GLOW_ALPHA))
		_hover.draw_texture_rect(_hovered_marker[1], rect, false, Color(1.25, 1.2, 1.05))
	elif _hovered_square != "":
		var each := _world.zone_named(_hovered_square)
		if each:
			_hover.draw_rect(_square_of(each), ZONE_EDGE, false, maxf(_ui_scale * 1.5, 1.0))
	if _caption == "":
		return
	var font := UiStyle.title_font() if _on_chart() else _hover.get_theme_default_font()
	var pixels := roundi(9 * _ui_scale)
	var spot := Vector2((_map.size.x - font.get_string_size(_caption, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x) / 2.0, 10 * _ui_scale + pixels / 3.0)
	_hover.draw_string_outline(font, spot, _caption, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, maxi(roundi(2 * _ui_scale), 2), Color.BLACK)
	_hover.draw_string(font, spot, _caption, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, GOLD)


# Where things are: world points (x, z) to pixels on the map and back.

## The world square the map shows: [top left (x, z), yards across].
func _bounds() -> Array:
	var zone := _world.zone_named(_view)
	if zone:
		return [zone.map_center() - Vector2.ONE * zone.map_size() / 2.0, zone.map_size()]
	var low := Vector2.INF
	var high := -Vector2.INF
	for each in _world.zones:
		low = low.min(each.map_center() - Vector2.ONE * each.map_size() / 2.0)
		high = high.max(each.map_center() + Vector2.ONE * each.map_size() / 2.0)
	var across := maxf(high.x - low.x, high.y - low.y)
	# Centered in the square.
	return [(low + high) / 2.0 - Vector2.ONE * across / 2.0, across]


func _to_map(point: Vector2) -> Vector2:
	if not _sheet().is_empty():
		return _to_screen(point)
	var bounds := _bounds()
	return (point - bounds[0]) / bounds[1] * _map.size


func _to_world(at: Vector2) -> Vector2:
	if not _sheet().is_empty():
		return _from_screen(at)
	var bounds := _bounds()
	return bounds[0] + at / _map.size * bounds[1]


func _draw_map() -> void:
	if _on_chart():
		_map.draw_rect(Rect2(Vector2.ZERO, _map.size), BACK)
		return
	_map.draw_rect(Rect2(Vector2.ZERO, _map.size), Minimap.OUTSIDE)
	var font := _map.get_theme_default_font()
	var shown: Array[Zone] = []
	var zone := _world.zone_named(_view)
	if zone:
		shown.append(zone)
	else:
		shown.assign(_world.zones)
	var sheet := _sheet()
	if not sheet.is_empty():
		_map.draw_rect(Rect2(Vector2.ZERO, _map.size), BACK)
		var extent := _extent()
		var whole := Rect2(_to_screen(extent[0]), extent[1] * _per_yard())
		_map.draw_texture_rect(sheet.picture, whole, false)
		for layer: Texture2D in sheet.layers:
			_map.draw_texture_rect(layer, whole, false)
		_draw_markers(sheet)
		shown.clear()
	for each in shown:
		# The picture covers the zone's whole land (Minimap's render); the
		# frame and name are its square.
		var picture := Rect2(_to_map(each.map_center() - Vector2.ONE * each.map_size() / 2.0), Vector2.ONE * each.map_size() / _bounds()[1] * _map.size.x)
		var rect := _square_of(each)
		var texture := _minimap.map_texture(each)
		if texture:
			_map.draw_texture_rect(texture, picture, false)
		else:
			_centered(font, rect.get_center(), "Drawing the map...", LOADING, 7)
		if zone == null:
			_map.draw_rect(rect, Color(0, 0, 0, 0.6), false, maxf(_ui_scale, 1.0))
			_centered(font, rect.get_center(), each.zone_name, GOLD, 9)
	_draw_quests(font)
	if not sheet.is_empty():
		_mark_passes(sheet.data)


## The places' gold markers with their names under them, and the
## neighbouring zones' names in ink over their land.
func _draw_markers(sheet: Dictionary) -> void:
	var title := UiStyle.title_font()
	for marker: Array in sheet.markers:
		var rect := _marker_rect(marker)
		# (A capital's city is drawn in the map itself.)
		if not marker[6]:
			_map.draw_texture_rect(marker[3], rect, false)
		var text: String = marker[0]
		if text.begins_with("the "):
			text = text.capitalize()
		var pixels := roundi(PLACE_NAME * _ui_scale * (1.25 if marker[4] != "" else 1.0))
		var width := title.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
		var spot := Vector2(rect.get_center().x - width / 2.0, rect.end.y + pixels * 0.7)
		_map.draw_string_outline(title, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, maxi(roundi(pixels / 3.0), 2), PLACE_EDGE)
		_map.draw_string(title, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, PLACE_GOLD)
	for neighbour: Array in sheet.data.get("neighbours", []):
		var pixels := roundi(NEIGHBOUR_NAME * _ui_scale)
		var text := str(neighbour[0])
		var width := title.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
		var at := _to_screen(Vector2(float(neighbour[1]), float(neighbour[2])))
		var spot := (at + Vector2(-width / 2.0, pixels / 3.0)).clamp(Vector2(4, pixels + 4), _map.size - Vector2(width + 4, 4))
		_map.draw_string_outline(title, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, maxi(roundi(pixels / 4.0), 2), PAPER_EDGE)
		_map.draw_string(title, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, INK)


## Where a marker is drawn on the screen: centred on its place, as wide as the
## yards it was drawn over (MARKER_SIZE), kept between MARKER_LEAST and
## MARKER_MOST at the zoom the map opens at.
func _marker_rect(marker: Array) -> Rect2:
	var texture: Texture2D = marker[3]
	# A capital's city, drawn in the map itself: just where it lies.
	if marker[6]:
		var drawn := Vector2(marker[2], float(marker[2]) * texture.get_height() / maxf(texture.get_width(), 1.0)) * _per_yard()
		return Rect2(_to_screen(marker[1]) - drawn / 2.0, drawn)
	var grown := _zoom / maxf(_zoom_steps()[0], 0.001)
	var width := clampf(float(marker[2]) * MARKER_SIZE * _per_yard() / grown, MARKER_LEAST * _ui_scale, MARKER_MOST * _ui_scale) * grown
	var size := Vector2(width, width * texture.get_height() / maxf(texture.get_width(), 1.0))
	return Rect2(_to_screen(marker[1]) - size / 2.0, size)


## Quest objectives, then quest givers' markers over them, each a hotspot.
func _draw_quests(font: Font) -> void:
	_hotspots = []
	# Looked up again under the mouse, as the markers may have moved.
	_hover_asked = []
	var per_yard := _per_yard() if not _sheet().is_empty() else _map.size.x / float(_bounds()[1])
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
		# Its lines are made only when it's pointed at.
		_hotspots.append([at, 5.0 * _ui_scale, npc])


## Each pass on the painted map named in ink beside its arrow.
func _mark_passes(data: Dictionary) -> void:
	var title := UiStyle.title_font()
	# Zones named on the map already (its neighbours, its starting area, its
	# capital and the zone it's part of) need no "To ..." beside their passes.
	var named := [str(data.get("start", "")), str(data.get("parent", ""))]
	for neighbour: Array in data.get("neighbours", []):
		named.append(str(neighbour[0]))
	# And the parts whose markers open their maps (its capital).
	for marker: Array in data.get("markers", []):
		if marker.size() > 5:
			named.append(str(marker[5]))
	for mark: Array in data.get("marks", []):
		if str(mark[0]) != "pass" or str(mark[4]) in named:
			continue
		var at := _to_map(Vector2(float(mark[1]), float(mark[2])))
		var facing := float(mark[3])
		var spot := at - Vector2(cos(facing), sin(facing)) * 8.0 * _ui_scale
		var pixels := roundi(6 * _ui_scale)
		var text := "To %s" % str(mark[4])
		var width := title.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
		var place := (spot + Vector2(-width / 2.0, pixels / 3.0)).clamp(Vector2(2, pixels), _map.size - Vector2(width + 2, 2))
		_map.draw_string_outline(title, place, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, maxi(roundi(pixels / 4.0), 2), PAPER_EDGE)
		_map.draw_string(title, place, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, Color(0.55, 0.15, 0.1))


## A shaded quest area, at least a few pixels across, as a hotspot.
func _area(point: Vector2, radius: float, lines: Array) -> Array:
	var at := _to_map(point)
	var r := maxf(radius, 3.0 * _ui_scale)
	_map.draw_circle(at, r, Minimap.AREA_COLOR)
	_map.draw_arc(at, r, 0.0, TAU, 32, Minimap.AREA_EDGE, maxf(_ui_scale, 1.0))
	return [at, r, lines]


## Whether a point is on the zone shown (anywhere, where the zones lie side
## by side; nowhere on the map of a zone away from here, as nothing of it is
## loaded and its yards may be another continent's).
func _on_view(point: Vector3) -> bool:
	var zone := _world.zone_named(_view)
	if zone == null:
		return _sheet().is_empty()
	return zone.contains(Vector2(point.x, point.z))


## The view a zone's map goes back to: a starting area's goes to the zone
## whose map holds it (its map group's), any other to its continent's.
func _parent_view_of(zone_name: String) -> String:
	var parent := str(_sheet().get("data", {}).get("parent", ""))
	if parent != "" and _has_map(parent):
		return parent
	return _continent_view_of(zone_name)


## The continent view a zone's map goes back to: its own continent's.
func _continent_view_of(zone_name: String) -> String:
	var which := World.continent_of(zone_name)
	return _charts[which].name if _charts.has(which) else _world_view


func _centered(font: Font, at: Vector2, text: String, color: Color, font_size: int) -> void:
	var pixels := roundi(font_size * _ui_scale)
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	var spot := at + Vector2(-width / 2.0, pixels / 3.0)
	_map.draw_string_outline(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, maxi(roundi(2 * _ui_scale), 2), Color.BLACK)
	_map.draw_string(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, color)


## Left-click a zone on the world map to open it; right-click goes back out:
## from a zone to its continent, from a continent to the World view of both.
## On the painted maps the wheel zooms and dragging pans.
func _on_map_input(event: InputEvent) -> void:
	if _zoomable():
		var right := event as InputEventMouseButton
		if right and right.pressed and right.button_index == MOUSE_BUTTON_LEFT and not _hovered_marker.is_empty():
			show_view(_hovered_marker[2])
			return
		if right and right.pressed and right.button_index == MOUSE_BUTTON_RIGHT:
			if not _on_chart():
				show_view(_parent_view_of(_view))
			elif _view != WORLD and _charts.size() > 1:
				show_view(WORLD)
			return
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


# The continent's painted map, and the zones' (both zoom and pan alike).

## Whether a continent's painted map is shown, or the World view of them all.
func _on_chart() -> bool:
	return (_view == WORLD and not _charts.is_empty()) or _key_of(_view) != ""


## The continent (a key of _charts) whose name a view is, or "".
func _key_of(view: String) -> String:
	for key: String in _charts:
		if _charts[key].name == view:
			return key
	return ""


## The continents' maps shown: every one in the World view, else the one named.
func _shown_charts() -> Array:
	if _view == WORLD:
		return _charts.values()
	var key := _key_of(_view)
	return [_charts[key]] if key != "" else []


## The painted map of the zone shown, { picture, data }, or {}.
func _sheet() -> Dictionary:
	if not _sheets.has(_view):
		var sheet := {}
		if _world.zone_named(_view) != null or _has_map(_view):
			var key := ZoneEdits.key_for(_view)
			var data: Variant = Mods.read_json("res://data/world_map/zones/%s.json" % key)
			var picture_path := "res://assets/textures/zone_maps/%s.png" % key
			if data is Dictionary and ResourceLoader.exists(picture_path):
				sheet = { "picture": load(picture_path), "data": data, "layers": [], "markers": [] }
				# The layers over the ground (ridges, mountains, roads, edge), in order.
				for layer in data.get("layers", []):
					var path := "res://assets/textures/zone_maps/%s_%s.png" % [key, layer]
					if ResourceLoader.exists(path):
						sheet.layers.append(load(path))
				# The places' markers: [name, x, z, yards wide, texture, view it
				# opens, what's shown under the mouse ("Ashford Vale (1-6)")].
				for marker: Array in data.get("markers", []):
					var path := "res://assets/textures/zone_maps/markers/%s" % marker[4]
					if ResourceLoader.exists(path):
						sheet.markers.append([str(marker[0]), Vector2(float(marker[1]), float(marker[2])), float(marker[3]), load(path), str(marker[5]) if marker.size() > 5 else "",
							str(marker[5]) + _marker_levels(marker[6] if marker.size() > 6 else null) if marker.size() > 5 else "", marker.size() > 7])
		_sheets[_view] = sheet
	return _sheets[_view]


## What follows a part's name under the mouse: its levels (" (1-6)"), or
## what it is (" (Capital)").
static func _marker_levels(levels: Variant) -> String:
	if levels is Array and (levels as Array).size() > 1:
		return " (%d-%d)" % [int(levels[0]), int(levels[1])]
	return " (%s)" % levels if levels is String and levels != "" else ""


## Whether a zone of the plan is built and has a painted map to open, from
## anywhere: nothing of it needs to be loaded.
func _has_map(zone_name: String) -> bool:
	return World.zone_exists(zone_name) and ResourceLoader.exists("res://assets/textures/zone_maps/%s.png" % ZoneEdits.key_for(zone_name))


## Whether the view zooms and pans: the continent's map or a painted zone.
func _zoomable() -> bool:
	return _on_chart() or not _sheet().is_empty()


## What's shown, in map yards: [top left, size, yards a picture pixel].
func _extent() -> Array:
	var sheet := _sheet()
	if not sheet.is_empty():
		var data: Dictionary = sheet.data
		var yards := float(data.yards)
		return [Vector2(float(data.origin[0]), float(data.origin[1])), Vector2(float(data.cols), float(data.rows)) * yards, yards]
	if _view == WORLD and not _world_sheet.is_empty():
		var whole: Array = _world_sheet.bounds
		return [Vector2(float(whole[0]), float(whole[1])), Vector2(float(whole[2]), float(whole[3])), _world_sheet.yards]
	var low := Vector2.INF
	var high := -Vector2.INF
	var yards := 10.0
	for chart: Dictionary in _shown_charts():
		var bounds: Array = chart.data.bounds
		low = low.min(Vector2(float(bounds[0]), float(bounds[1])))
		high = high.max(Vector2(float(bounds[0]) + float(bounds[2]), float(bounds[1]) + float(bounds[3])))
		yards = float(chart.data.yards)
	return [low, high - low, yards]


## Screen pixels per map yard.
func _per_yard() -> float:
	return _zoom / float(_extent()[2])


func _to_screen(point: Vector2) -> Vector2:
	return (point - _origin) * _per_yard()


func _from_screen(at: Vector2) -> Vector2:
	return _origin + at / _per_yard()


## The zoom steps: the whole picture in view, then each whole number up to
## ZOOM_MOST. A continent's fits at a whole number of pixels once that fits;
## a zone's fills the window exactly, its least zoom (ZONE_ZOOM_MOST times
## that at most, in ZONE_ZOOM_STEP steps).
func _zoom_steps() -> Array[float]:
	var extent := _extent()
	var pixels: Vector2 = extent[1] / float(extent[2])
	var fit := minf(_map.size.x / pixels.x, _map.size.y / pixels.y)
	var steps: Array[float] = []
	if not _sheet().is_empty():
		var times := 1.0
		while times <= ZONE_ZOOM_MOST + 0.001:
			steps.append(fit * times)
			times += ZONE_ZOOM_STEP
		return steps
	steps.append(floorf(fit) if fit >= 1.0 else fit)
	for n in range(int(steps[0]) + 1, int(ZOOM_MOST) + 1):
		steps.append(float(n))
	return steps


func _fit_chart() -> void:
	if not _zoomable():
		return
	_zoom = _zoom_steps()[0]
	var extent := _extent()
	var middle: Vector2 = extent[0] + extent[1] / 2.0
	_origin = middle - _map.size / 2.0 / _per_yard()
	_keep_in_view()


## Keeps the picture over the view, centred where it's smaller than it.
func _keep_in_view() -> void:
	var extent := _extent()
	var low: Vector2 = extent[0]
	var across: Vector2 = extent[1]
	var seen := _map.size / _per_yard()
	for axis in 2:
		if seen[axis] >= across[axis]:
			_origin[axis] = low[axis] + (across[axis] - seen[axis]) / 2.0
		else:
			_origin[axis] = clampf(_origin[axis], low[axis], low[axis] + across[axis] - seen[axis])
	# Whole screen pixels, so the picture's pixels stay square.
	_origin = (_origin * _per_yard()).round() / _per_yard()
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if _zoom >= 1.0 else CanvasItem.TEXTURE_FILTER_LINEAR
	_map.texture_filter = _picture.texture_filter
	_picture.queue_redraw()


func _chart_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button and button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var steps := _zoom_steps()
		# The step nearest the zoom (a zone's are fractions).
		var at := 0
		for i in steps.size():
			if absf(steps[i] - _zoom) < absf(steps[at] - _zoom):
				at = i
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
			if _pressed and not _dragging and _on_chart():
				var zone := _chart_zone_at(_from_screen(button.position))
				if _view == WORLD:
					if _hovered_key != "":
						show_view(_charts[_hovered_key].name)
				elif not zone.is_empty() and (_world.zone_named(str(zone.name)) or _has_map(str(zone.name))):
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


## The zone of the plan at a map point, or {}, on the continents shown; its
## continent becomes _hovered_key ("" for none).
func _chart_zone_at(point: Vector2) -> Dictionary:
	_hovered_key = ""
	for key: String in _charts:
		var chart: Dictionary = _charts[key]
		if _view != WORLD and _key_of(_view) != key:
			continue
		for zone: Dictionary in chart.data.zones:
			var shapes: Array = chart.shapes.get(zone.key, [[], [], Rect2()])
			if not (shapes[2] as Rect2).has_point(point):
				continue
			for loop: PackedVector2Array in shapes[0]:
				if Geometry2D.is_point_in_polygon(point, loop):
					for hole: PackedVector2Array in shapes[1]:
						if Geometry2D.is_point_in_polygon(point, hole):
							return {}
					_hovered_key = key
					return zone
	return {}


## Whether the character has been in a zone of the continent's map, or in any
## zone drawn as part of it (its starting area, its capital).
func _explored(zone: Dictionary) -> bool:
	if GameState.explored_zones.has(str(zone.name)):
		return true
	for part in zone.get("parts", []):
		if GameState.explored_zones.has(str(part)):
			return true
	return false


## Where a world point (x, z) is on the continent's map: the baked table's
## map points round it, mixed by how near each is.
func _chart_point(point: Vector2) -> Vector2:
	var place: Dictionary = _charts[_home].data.place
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
	var fog := Color(FOG, FOG_ALPHA)
	# The picture the zones' grey is cut from, and where it lies in map yards.
	var grey_of := {}
	if _view == WORLD and not _world_sheet.is_empty():
		var whole: Array = _world_sheet.bounds
		for chart: Dictionary in _shown_charts():
			grey_of[chart.name] = [_grey(_world_sheet), Rect2(float(whole[0]), float(whole[1]), float(whole[2]), float(whole[3]))]
	else:
		for chart: Dictionary in _shown_charts():
			var bounds: Array = chart.data.bounds
			grey_of[chart.name] = [_grey(chart), Rect2(float(bounds[0]), float(bounds[1]), float(bounds[2]), float(bounds[3]))]
	if _view == WORLD and not _world_sheet.is_empty():
		var whole: Array = _world_sheet.bounds
		_picture.draw_texture_rect(_world_sheet.picture, Rect2(_to_screen(Vector2(float(whole[0]), float(whole[1]))), Vector2(float(whole[2]), float(whole[3])) * _per_yard()), false)
	for chart: Dictionary in _shown_charts() if _view != WORLD or _world_sheet.is_empty() else []:
		var bounds: Array = chart.data.bounds
		var low := Vector2(float(bounds[0]), float(bounds[1]))
		var across := Vector2(float(bounds[2]), float(bounds[3]))
		_picture.draw_texture_rect(chart.picture, Rect2(_to_screen(low), across * _per_yard()), false)
	_picture.draw_set_transform(-_origin * _per_yard(), 0.0, Vector2.ONE * _per_yard())
	for chart: Dictionary in _shown_charts():
		var grey: Texture2D = grey_of[chart.name][0]
		var area: Rect2 = grey_of[chart.name][1]
		# Map yards to the grey picture's 0-1 texture coordinates.
		var to_uv := Transform2D(0.0, Vector2.ONE / area.size, 0.0, -area.position / area.size)
		for zone: Dictionary in chart.data.zones:
			var built := _is_built(zone)
			if built and _explored(zone):
				continue
			for loop: PackedVector2Array in chart.shapes.get(zone.key, [[], []])[0]:
				if built:
					_picture.draw_colored_polygon(loop, fog)
				else:
					_picture.draw_colored_polygon(loop, GREYED_TINT, to_uv * loop, grey)
	_picture.draw_set_transform(Vector2.ZERO)


## Whether a zone of the plan is built yet (its scene is in the game), so not greyed.
func _is_built(zone: Dictionary) -> bool:
	if not zone.has("_built"):
		zone["_built"] = World.zone_exists(str(zone.name))
	return zone["_built"]


## A painted map's picture in greyscale, made the first time it's needed and kept.
func _grey(sheet: Dictionary) -> Texture2D:
	if not sheet.has("grey"):
		var image: Image = (sheet.picture as Texture2D).get_image()
		if image.is_compressed():
			image.decompress()
		image.convert(Image.FORMAT_L8)
		image.convert(Image.FORMAT_RGB8)
		sheet["grey"] = ImageTexture.create_from_image(image)
	return sheet.grey


## The seas', zones' or continents' names and the compass.
func _draw_overlay() -> void:
	if not _on_chart():
		return
	var font := UiStyle.title_font()
	var plain := _overlay.get_theme_default_font()
	var per_yard := _per_yard()
	var view := Rect2(Vector2.ZERO, _map.size)
	var shown := _shown_charts()
	# Seas, capes and isles; in the World view a sea both continents name once,
	# between them.
	var waters: Array = []
	var seas := {}
	for chart: Dictionary in shown:
		for water: Dictionary in chart.data.waters:
			if _view == WORLD and water.sea and seas.has(water.name):
				var first: Dictionary = seas[water.name]
				first.x = (float(first.x) + float(water.x)) / 2.0
				first.z = (float(first.z) + float(water.z)) / 2.0
				continue
			water = water.duplicate()
			if water.sea:
				seas[water.name] = water
			waters.append(water)
	for water: Dictionary in waters:
		var yards := SEA_NAME_YARDS if water.sea else COAST_NAME_YARDS
		var pixels := roundi(yards * per_yard)
		if pixels < roundi(3 * _ui_scale):
			continue
		var at := _to_screen(Vector2(float(water.x), float(water.z)))
		_overlay.draw_set_transform(at, deg_to_rad(float(water.turn)), Vector2.ONE)
		var width := plain.get_string_size(str(water.name), HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
		_overlay.draw_string(font, Vector2(-width / 2.0, pixels / 3.0), str(water.name), HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, WATER_INK)
	_overlay.draw_set_transform(Vector2.ZERO)
	if _view == WORLD:
		# Each continent's name across its middle.
		for chart: Dictionary in shown:
			var bounds: Array = chart.data.bounds
			var at := _to_screen(Vector2(float(bounds[0]) + float(bounds[2]) / 2.0, float(bounds[1]) + float(bounds[3]) / 2.0))
			_ink_text(font, at, str(chart.name), INK, roundi(CONTINENT_NAME * _ui_scale))
	else:
		# Zone names and levels, in ink by faction; faded for the unexplored.
		for chart: Dictionary in shown:
			for zone: Dictionary in chart.data.zones:
				var at := _to_screen(Vector2(float(zone.middle[0]), float(zone.middle[1])))
				if not view.grow(60 * _ui_scale).has_point(at):
					continue
				var yards := clampf(float(zone.size) / 6.0, NAME_YARDS_LEAST, NAME_YARDS_MOST)
				var pixels := roundi(clampf(yards * per_yard, NAME_LEAST * _ui_scale, NAME_MOST * _ui_scale))
				var known := _explored(zone)
				var built := _is_built(zone)
				var ink: Color = GREYED_INK if not built else FACTION_INK.get(str(zone.faction), INK) if known else UNEXPLORED_INK
				var edge := PAPER_EDGE if built else GREYED_EDGE
				_ink_text(font, at, str(zone.name), ink, pixels, edge)
				var levels: Variant = zone.levels
				var line := ("%d-%d" % [levels[0], levels[1]]) if levels is Array and not levels.is_empty() else ("Capital" if str(zone.kind) == "city" else "")
				if line != "":
					_ink_text(plain, at + Vector2(0, pixels * 0.95), line, GREYED_INK if not built else INK if known else UNEXPLORED_INK, roundi(pixels * 0.72), edge)
	# The compass in the picture's bottom right corner, or the view's.
	var extent := _extent()
	var corner := _to_screen(extent[0] + extent[1]).min(_map.size)
	_draw_compass(corner - Vector2(1.2, 1.3) * COMPASS_SIZE * _ui_scale)


## The party's dots, then the player's arrow: on the zone maps where they
## stand, on the painted maps of their own continent.
func _draw_units() -> void:
	var points: Array[Vector2] = []
	var place := func(at: Vector3) -> Variant:
		if _on_chart():
			return _to_screen(_chart_point(Vector2(at.x, at.z))) if _shows_home() else null
		return _to_map(Vector2(at.x, at.z)) if _on_view(at) else null
	for bot in Party.members:
		if is_instance_valid(bot):
			var spot: Variant = place.call(bot.global_position)
			if spot != null:
				_units.draw_circle(spot, 2.6 * _ui_scale, Color.BLACK)
				_units.draw_circle(spot, 2.0 * _ui_scale, Targeting.PLAYER_COLOR)
	var at: Variant = place.call(_player.global_position)
	if at == null:
		return
	var center: Vector2 = at
	var forward := Vector2(-sin(_player.facing), -cos(_player.facing))
	var side := Vector2(-forward.y, forward.x)
	var tip := center + forward * 6.0 * _ui_scale
	var back := center - forward * 3.5 * _ui_scale
	var arrow := PackedVector2Array([tip, back + side * 4.0 * _ui_scale, center - forward * 1.5 * _ui_scale, back - side * 4.0 * _ui_scale])
	_units.draw_colored_polygon(arrow, PLAYER_ARROW)
	_units.draw_polyline(arrow + PackedVector2Array([tip]), Color.BLACK, maxf(_ui_scale * 0.7, 1.0))


## Whether the painted map shown includes the character's own continent.
func _shows_home() -> bool:
	return _charts.has(_home) and (_view == WORLD or _key_of(_view) == _home)


## Ink lettering edged with the paper's colour, centred on a point.
func _ink_text(font: Font, at: Vector2, text: String, color: Color, pixels: int, edge := PAPER_EDGE) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	var spot := at + Vector2(-width / 2.0, pixels / 3.0)
	_overlay.draw_string_outline(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, maxi(roundi(pixels / 4.0), 2), edge)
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
