class_name Nameplates
extends SubViewportContainer
## Names over bots, creatures and NPCs (and NPCs' quest "!" and "?"), as
## Label3Ds at full window resolution: a 3D world of their own, drawn over the
## game view by a camera that copies the game camera each frame, so they
## aren't pixelated as the game view is. A RemoteTransform3D on each unit moves
## its label (the engine's own work, with physics interpolation), the engine
## culls them past NAMEPLATE_RANGE and off screen, and only colours, quest
## markers and whether each is shown are looked at, every CHECK_EVERY seconds.
## They have the game view's depth (NameDepthEffect), so the world covers them
## where it's in front, a wall's edge cutting through them.

## Yards above a unit's feet that its name sits.
static var NAMEPLATE_HEIGHT := 2.2
## A quest object's (a body's) "!" or "?", yards above it.
static var OBJECT_MARKER_HEIGHT := 0.9
## Yards from the camera past which names aren't shown.
static var NAMEPLATE_RANGE := 40.0
## Seconds between looks at the names' colours, markers and showing.
static var CHECK_EVERY := 0.2
## Whether walls, hills, trees and units cover the names behind them, 1 or 0.
static var BLOCKED_BY_WALLS := 1.0
## Yards nearer than its unit a name counts as, so its own head and what it
## stands against don't cut into it.
static var NAME_FORWARD := 0.4
## Names' text size, in HUD units (1/270 of the window height).
static var NAME_SIZE := 7.0
## Quest markers' size, in HUD units.
static var MARKER_SIZE := 14.0
## The outline round names, in HUD units.
static var OUTLINE := 2.0

var _viewport: SubViewport
var _camera: Camera3D
var _game_camera: Camera3D
var _font: Font
var _ui_scale := 1.0
## [{ unit, combatant, label, mover, color }] and for NPCs [{ npc, label, marker, mover, marker_color }].
var _units: Array[Dictionary] = []
var _npcs: Array[Dictionary] = []
var _check_left := 0.0
## The game view's depth, noted by its camera and put under the names by theirs.
var _depth_source := NameDepthEffect.new()
var _depth := NameDepthEffect.new()


func setup(game_camera: Camera3D, font: Font, ui_scale: float) -> void:
	_game_camera = game_camera
	_font = font
	_ui_scale = ui_scale
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_viewport = SubViewport.new()
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.world_3d = World3D.new()
	_viewport.gui_disable_input = true
	_viewport.handle_input_locally = false
	_viewport.positional_shadow_atlas_size = 0
	add_child(_viewport)
	_camera = Camera3D.new()
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_viewport.add_child(_camera)
	_camera.current = true
	_depth.source = _depth_source
	_camera.compositor = Compositor.new()
	_camera.compositor.compositor_effects = [_depth]
	if _game_camera.compositor == null:
		_game_camera.compositor = Compositor.new()
	# Last, so units' own pixels are in the depth.
	_game_camera.compositor.compositor_effects = _game_camera.compositor.compositor_effects + [_depth_source]


## Every creature, bot and pet but the player, and every NPC.
func build(player_combatant: Node) -> void:
	for node in get_tree().get_nodes_in_group("combatants"):
		if node == player_combatant or node.is_queued_for_deletion() or node.get_parent().is_queued_for_deletion():
			continue
		var combatant := node as Combatant
		var color := Targeting.name_color(combatant.body)
		var label := _label(combatant.display_name, NAME_SIZE, color)
		var mover := _follow(combatant.body, label, NAMEPLATE_HEIGHT)
		_units.append({ "combatant": combatant, "label": label, "mover": mover, "color": color })
	for npc: Node in get_tree().get_nodes_in_group("npcs"):
		# Quest objects (a body) have no nameplate, only their quest marker.
		var is_object := npc is QuestObject
		var title := "" if is_object else "%s\n<%s>" % [npc.npc_name, npc.subname]
		var label := _label(title, NAME_SIZE, Targeting.FRIENDLY_COLOR)
		var mover := _follow(npc, label, OBJECT_MARKER_HEIGHT if is_object else NAMEPLATE_HEIGHT)
		var marker := _label("", MARKER_SIZE, QuestLog.YELLOW)
		# Above the name's lines.
		var lines := 0 if title.is_empty() else title.count("\n") + 1
		marker.offset.y = lines * label.font_size * 1.25
		label.add_child(marker)
		_npcs.append({ "npc": npc, "label": label, "marker": marker, "mover": mover, "marker_color": Color.TRANSPARENT })
	_check()


## Takes every label and mover away (the HUD rebuilding, a zone rebuilt).
func clear() -> void:
	for entry in _units + _npcs:
		if is_instance_valid(entry.mover):
			entry.mover.queue_free()
		entry.label.queue_free()
	_units.clear()
	_npcs.clear()


func _exit_tree() -> void:
	clear()
	if is_instance_valid(_game_camera) and _game_camera.compositor:
		var effects := _game_camera.compositor.compositor_effects
		effects.erase(_depth_source)
		_game_camera.compositor.compositor_effects = effects


func _label(text: String, size_units: float, color: Color) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = _font
	label.font_size = maxi(roundi(size_units * _ui_scale), 6)
	label.outline_size = maxi(roundi(OUTLINE * _ui_scale), 1)
	label.outline_modulate = Color.BLACK
	label.modulate = color
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.fixed_size = true
	label.shaded = false
	label.double_sided = true
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.visibility_range_end = NAMEPLATE_RANGE
	return label


## A holder for the label in this world, moved by a RemoteTransform3D on the unit.
func _follow(unit: Node3D, label: Label3D, height: float) -> RemoteTransform3D:
	var holder := Node3D.new()
	_viewport.add_child(holder)
	holder.add_child(label)
	holder.global_position = unit.global_position + Vector3.UP * height
	var mover := RemoteTransform3D.new()
	mover.update_rotation = false
	mover.update_scale = false
	mover.position = Vector3.UP * height
	unit.add_child(mover)
	mover.remote_path = mover.get_path_to(holder)
	return mover


func _process(delta: float) -> void:
	if not is_instance_valid(_game_camera):
		return
	# Sized so a label's font_size is its height in window pixels.
	_camera.global_transform = _game_camera.get_global_transform_interpolated()
	_camera.fov = _game_camera.fov
	_camera.near = _game_camera.near
	_camera.far = _game_camera.far
	_depth.enabled = BLOCKED_BY_WALLS > 0.5
	_depth_source.enabled = _depth.enabled
	_depth.params = PackedFloat32Array([_camera.near, _camera.far, NAME_FORWARD, 0.0])
	var pixel := 2.0 * tan(deg_to_rad(_camera.fov) / 2.0) / maxf(_viewport.size.y, 1.0)
	if not is_equal_approx(pixel, get_meta("pixel", 0.0)):
		set_meta("pixel", pixel)
		for entry in _units + _npcs:
			entry.label.pixel_size = pixel
			if entry.has("marker"):
				entry.marker.pixel_size = pixel
	_check_left -= delta
	if _check_left <= 0.0:
		_check_left = CHECK_EVERY
		_check()


## Colours (a creature tapped by others greys), who's shown (alive, drawn,
## within the Draw Distance) and NPCs' quest markers.
func _check() -> void:
	var names_on: bool = Settings.get_value("enemy_names")
	var eye := _game_camera.global_position if is_instance_valid(_game_camera) else Vector3.ZERO
	var reach := NAMEPLATE_RANGE * NAMEPLATE_RANGE
	for entry in _units:
		var label: Label3D = entry.label
		if not is_instance_valid(entry.combatant):
			label.visible = false
			continue
		var combatant: Combatant = entry.combatant
		var body: Node3D = combatant.body
		if eye.distance_squared_to(body.global_position) > reach:
			label.visible = false
			continue
		# A tamed creature has left the world; units past the Draw Distance aren't drawn.
		label.visible = names_on and combatant.is_alive() and body.visible and not body.get("hidden")
		if label.visible:
			var color := Targeting.name_color(body)
			if color != entry.color:
				entry.color = color
				label.modulate = color
	var npc_names_on: bool = Settings.get_value("npc_names")
	for entry in _npcs:
		var label: Label3D = entry.label
		if not is_instance_valid(entry.npc):
			label.visible = false
			continue
		var npc: Node3D = entry.npc
		label.visible = npc.is_visible_in_tree() and eye.distance_squared_to(npc.global_position) <= reach
		if not label.visible:
			continue
		# With names hidden, quest markers still show, as in classic.
		label.modulate.a = 1.0 if npc_names_on else 0.0
		label.outline_modulate.a = label.modulate.a
		var shown: Array = QuestLog.marker(npc.npc_id())
		var marker: Label3D = entry.marker
		marker.text = shown[0]
		marker.visible = not str(shown[0]).is_empty()
		if marker.visible and shown[1] != entry.marker_color:
			entry.marker_color = shown[1]
			marker.modulate = shown[1]
