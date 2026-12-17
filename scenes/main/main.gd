extends Node
## Root scene: wires the camera, player and HUD together, keeps the low-res game
## view fitted to the window, and handles global input.

static var RESTART_DELAY := 3.0
## Saves this often, as well as on loot, level-up, quitting and death.
static var AUTOSAVE_INTERVAL := 30.0
## Shift+F12 deletes the save and starts a new character.
const RESET_KEY := KEY_F12

@onready var _game_view: SubViewportContainer = $GameView
@onready var _world: World = $GameView/GameViewport/World
@onready var _player: Player = $GameView/GameViewport/Player
## Characters drawn in pixels of their own.
@onready var _camera: Camera3D = $GameView/GameViewport/GameCamera
@onready var _hud: CombatHud = $CombatHud

var _save_queued := false
## Covers the screen while a camera drag button is held. A captured mouse reads
## as the screen centre, and Godot updates hover from it every frame, so
## without this a window there would highlight rows and show tooltips.
var _drag_shield := Control.new()
var _menu := GameMenu.new()
var _console := DevConsole.new()
var _bots := BotManager.new()
## The hour, with its light, sun, moon and stars.
var day := DayCycle.new()
## The clouds, their shadows and how cloudy it is.
var clouds := Clouds.new()
## Rain, snow, storms and their fog, by land.
var weather := Weather.new()


## Runs before the player and HUD are ready. Started straight from the editor,
## with no character picked, it plays the first one (or makes one).
func _enter_tree() -> void:
	if GameState.has_character():
		return
	var characters := GameState.list_characters().filter(func(c: Dictionary) -> bool: return c.needs == "")
	if characters.is_empty():
		GameState.create_character("Hero", ClassicData.Race.HUMAN, ClassicData.CharClass.SPELLSWORD)
	else:
		GameState.select_character(characters[0].path)


func _ready() -> void:
	# What the mods' data turned up once the world has read it.
	Mods.write_log.call_deferred(GameState.profile_dir)
	if not GameState.mod_items.is_empty():
		var count := GameState.mod_items.size()
		Chat.system.call_deferred("%d item%s from mods wait%s in Mod Items (the button in your bags)." % [count, "" if count == 1 else "s", "s" if count == 1 else ""])
	_camera.target = _player
	_camera.snap_to_target()
	# Steered from outside for tests (`-- --control=<folder>`, RemoteControl).
	var control := RemoteControl.folder_asked()
	if control != "":
		add_child(RemoteControl.new(self, control))
	if _camera is OrbitCamera:
		_camera.clicked.connect(_on_camera_clicked)
	get_viewport().size_changed.connect(_fit_game_view)
	_fit_game_view()
	day.name = "DayCycle"
	_world.add_child(day)
	day.setup(_world)
	day.restore(GameState.player_state.get("day", {}))
	clouds.name = "Clouds"
	_world.add_child(clouds)
	clouds.setup(_camera, _world, day)
	Settings.changed.connect(_apply_setting)
	for key in Settings.WORLD_OPTIONS:
		_apply_setting(key)
	_restore_player()
	_restore_corpses()
	_camera.snap_to_target()
	weather.name = "Weather"
	_world.add_child(weather)
	weather.setup(_camera, _player, _world, clouds)
	# Bots first, so the HUD finds them.
	_bots.name = "BotManager"
	add_child(_bots)
	_bots.setup(_player, _world)
	# Buffs the bots put on the player and each other find their casters.
	Combatant.relink_auras(get_tree())
	_hud.menu_open = func() -> bool: return _menu.visible
	_hud.main_menu_requested.connect(func() -> void: _menu.toggle())
	_hud.setup(_player, _camera, _game_view)
	_bots.bots_changed.connect(_hud.refresh_units)
	_player.targeting.loot_requested.connect(_hud.open_loot)
	_player.targeting.npc_clicked.connect(_hud.open_npc)
	_player.targeting.gather_requested.connect(_hud.gather)
	_player.targeting.skin_requested.connect(_hud.skin)
	_player.targeting.skin_refused.connect(_hud.show_error)
	_player.combatant.died.connect(_on_player_died)
	_player.progression.leveled_up.connect(func(_level: int) -> void: save_game(false))
	GameState.inventory_changed.connect(_queue_save)
	GameState.money_changed.connect(_queue_save)
	GameState.friends_changed.connect(_queue_save)
	GameState.professions_changed.connect(_queue_save)
	var menu_layer := CanvasLayer.new()
	menu_layer.layer = 50
	add_child(menu_layer)
	menu_layer.add_child(_menu)
	var console_layer := CanvasLayer.new()
	console_layer.layer = 40
	add_child(console_layer)
	console_layer.add_child(_console)
	_console.setup(_player, _world, save_game, _bots)
	_console.clouds = clouds
	_console.weather = weather
	_console.day = day
	_menu.set_console(_console)
	_menu.bug_report.context = _report_context
	_menu.bug_report.character_name = func() -> String: return GameState.char_name
	_menu.log_out_requested.connect(_log_out)
	_menu.exit_requested.connect(func() -> void:
		save_game()
		get_tree().quit()
	)
	var shield_layer := CanvasLayer.new()
	shield_layer.layer = 100
	add_child(shield_layer)
	_drag_shield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_drag_shield.mouse_filter = Control.MOUSE_FILTER_STOP
	_drag_shield.visible = false
	shield_layer.add_child(_drag_shield)
	var autosave := Timer.new()
	autosave.wait_time = AUTOSAVE_INTERVAL
	autosave.timeout.connect(save_game.bind(false))
	add_child(autosave)
	autosave.start()


## Saves the character and the bots: the bots at once, or, for the saves
## during play, over the next moments (`at_once` false, BotManager.save_roster_soon).
func save_game(at_once := true) -> void:
	var c := _player.combatant
	if c.is_alive():
		var p := _player.global_position
		GameState.player_state = {
			"continent": _world.continent, "zone": _world.zone_at(p).zone_name, "position": [p.x, p.y, p.z], "facing": _player.facing, "health": c.health, "mana": c.mana,
			"auras": c.saved_auras(),
			"item_cooldowns": _player.spells.saved_item_cooldowns(),
		}
	# The sky is saved dead or alive, so the world is entered again under it.
	GameState.player_state.merge(_saved_sky(), true)
	_store_corpses()
	if at_once:
		_bots.save_roster()
	else:
		_bots.save_roster_soon()
	GameState.save_to_disk()


## The time of day, each land's weather and the clouds, as saved.
func _saved_sky() -> Dictionary:
	return { "weather": weather.saved(), "day": day.saved(), "clouds": clouds.saved() }


## Dead enemies keep their corpse, loot and respawn time across restarts,
## keyed by node name, and corpses with loot whose creature is back stay.
func _store_corpses() -> void:
	GameState.world_state = Enemy.saved_corpses(get_tree().get_nodes_in_group("enemies"))


func _restore_corpses() -> void:
	Enemy.restore_corpses(get_tree().get_nodes_in_group("enemies"), GameState.world_state, _world)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()


## Puts the player back where the save left them. The dead come back at the
## graveyard of the zone they died in; new characters and saves from a zone
## that isn't there start at their race's starting zone (World.START_ZONES).
func _restore_player() -> void:
	var state := GameState.player_state
	var zone := _world.zone_named(str(state.get("zone", "")))
	if zone == null or not state.has("position"):
		var graveyard := _world.zone_named(str(state.get("graveyard", "")))
		if graveyard == null:
			graveyard = _world.start_zone_here(GameState.race)
		_player.global_position = graveyard.graveyard
		_player.facing = graveyard.graveyard_facing
	else:
		var at: Array = state.position
		# On the ground nearest where it was saved (a cave's floor, not the
		# hill over it).
		_player.global_position = Vector3(at[0], maxf(at[1], _world.height_at(at[0], at[2], at[1])), at[2])
		_player.facing = float(state.facing)
	_zone_name = _world.zone_at(_player.global_position).zone_name
	if zone == null:
		_hud.show_banner.call_deferred(_zone_name)
	var c := _player.combatant
	_player.spells.restore_item_cooldowns(state.get("item_cooldowns", {}))
	# Buffs come back with the time they had left, as WoW saves auras on logout.
	c.restore_saved_auras(state.get("auras", []))
	# New characters and the freshly resurrected start full.
	if state.has("health"):
		c.health = clampi(int(state.health), 1, c.max_health)
		c.mana = clampf(float(state.mana), 0.0, c.max_mana)


## The player's own buffs, by spell id. Debuffs from enemies aren't kept.
## Several inventory changes in a row (looting everything) save once.
func _queue_save() -> void:
	if not _save_queued:
		_save_queued = true
		get_tree().create_timer(1.0).timeout.connect(func() -> void:
			_save_queued = false
			save_game(false)
		)


## Shadow Quality: [shadow distance in yards, shadow map size].
const SHADOW_QUALITY := { "Low": [45.0, 1024], "Medium": [90.0, 2048], "High": [150.0, 4096] }
## View Distance: [camera far in yards, fog density], the fog thick enough to
## hide where drawing stops.
const VIEW_DISTANCE := { "Near": [120.0, 0.0045], "Normal": [200.0, 0.0025], "Far": [300.0, 0.0016], "Very Far": [420.0, 0.0011], "Unlimited": [5000.0, 0.0005] }


## Light Shafts: the volumetric fog's grid, [cells across the screen, slices
## deep]. Narrow windows' beams blur into haze on a coarser grid; High costs
## about twice Low, and only while the camera is near a room.
const SHAFT_GRID := { "Low": [128, 64], "High": [192, 96] }
## How near a room's dust the camera must be for its shafts to be drawn.
static var SHAFT_REACH := 8.0
## How far into a room's walls the camera may be, as when backed into a window,
## and still count as in the room while you're in it.
static var WALL_DEPTH := 1.2
var _shaft_grid: Array = []
var _shafts_left := 0.0


## The volumetric fog costs its whole grid wherever it's on, even with nothing
## to show, so it's on only while the camera is in or near a room's dust. And
## the sky's ambient light, which walls and roofs don't block, fades down while
## the camera is inside a room (INDOOR_AMBIENT), so rooms are lit by their
## windows, door and lanterns.
func _update_shafts(delta: float) -> void:
	if _sky_holder == null:
		_sky_holder = _world.find_child("WorldEnvironment", true, false)
	var environment := _sky_holder.environment
	_sky_light = move_toward(_sky_light, INDOOR_AMBIENT if _indoors else 1.0, delta / maxf(AMBIENT_FADE, 0.01))
	# All the ambient light comes from the sky, whatever its energy says, so it's
	# dimmed by the sky's share of it; the rest is the plain light of eyes used
	# to a cloud's shade (Clouds.ease), none of it in the sun or indoors.
	# At night much of it is plain too, the hour's own colour, as bright as the
	# Night Brightness option says. Caves are as dark at noon as at midnight.
	var plain: float = day.look.plain
	_cave_share = move_toward(_cave_share, 1.0 if _in_cave else 0.0, delta / maxf(AMBIENT_FADE, 0.01))
	var sky_share := clampf(_sky_light * (1.0 - clouds.ease) * (1.0 - plain), 0.0, 1.0)
	var night: Color = (day.look.ambient as Color).srgb_to_linear() * (float(day.look.strength) * lerpf(1.0, day.brightness, float(day.look.lamps)) * lerpf(_sky_light, maxf(_sky_light, NIGHT_INDOORS), 1.0 - _outdoors()))
	night = night.lerp(CAVE_AMBIENT.srgb_to_linear() * INDOOR_AMBIENT, _cave_share) * plain
	var eased: Color = Clouds.EASED_LIGHT.srgb_to_linear() * (EASED_ENERGY * _sky_light * clouds.ease * (1.0 - plain))
	var rest := Color(night.r + eased.r, night.g + eased.g, night.b + eased.b)
	var most := maxf(rest.r, maxf(rest.g, maxf(rest.b, 0.0001)))
	var wanted := [sky_share, rest]
	if _ambient_shown != wanted:
		_ambient_shown = wanted
		environment.ambient_light_sky_contribution = sky_share
		environment.ambient_light_color = Color(rest.r / most, rest.g / most, rest.b / most).linear_to_srgb()
		environment.ambient_light_energy = most / maxf(1.0 - sky_share, 0.001)
	Props.lamps = snappedf(float(day.look.lamps), 0.02)
	Props.inside = snappedf(1.0 - _outdoors(), 0.1)
	Fire.night = day.look.lamps
	_shafts_left -= delta
	if _shafts_left > 0.0:
		return
	_shafts_left = 0.1
	Props.update_windows()
	var near := false
	_indoors = false
	_in_cave = false
	var eye := _camera.global_position
	for air: Node3D in get_tree().get_nodes_in_group(BuildingKit.DUST_GROUP):
		var local := air.global_transform.affine_inverse() * eye
		var half: Vector3 = (air.get_meta("size") as Vector3) / 2.0
		var round_one: bool = air.get_meta("round")
		if _in_room(local, half, round_one):
			_indoors = true
		elif _in_room(local, half + Vector3.ONE * WALL_DEPTH, round_one) \
				and _in_room(air.global_transform.affine_inverse() * (_player.global_position + Vector3.UP), half, round_one):
			_indoors = true
		var reach := half + Vector3.ONE * SHAFT_REACH
		if absf(local.x) < reach.x and absf(local.y) < reach.y and absf(local.z) < reach.z:
			near = true
			if _indoors:
				break
	# In a cave (or a longhouse): indoors for the dark, with no light shafts' fog.
	if not _indoors:
		for air: Node3D in get_tree().get_nodes_in_group(Zone.CAVE_AIR_GROUP):
			var local := air.global_transform.affine_inverse() * eye
			var half: Vector3 = (air.get_meta("size") as Vector3) / 2.0
			if absf(local.x) < half.x and absf(local.y) < half.y and absf(local.z) < half.z:
				_indoors = true
				_in_cave = true
				break
	clouds.indoors = _indoors
	weather.indoors = _indoors
	near = near and not _shaft_grid.is_empty()
	if environment.volumetric_fog_enabled != near:
		environment.volumetric_fog_enabled = near


## Whether a point, in a room's own space, is in it: a box of half size `half`,
## or a round room.
static func _in_room(local: Vector3, half: Vector3, round_one: bool) -> bool:
	if absf(local.y) >= half.y:
		return false
	if round_one:
		return Vector2(local.x, local.z).length() < half.x
	return absf(local.x) < half.x and absf(local.z) < half.z


## How far the camera is outdoors, 0 to 1, as the light fades between.
func _outdoors() -> float:
	return clampf((_sky_light - INDOOR_AMBIENT) / maxf(1.0 - INDOOR_AMBIENT, 0.01), 0.0, 1.0)


## The sky's ambient light inside a room, as a share of outdoors'.
static var INDOOR_AMBIENT := 0.25
## The same for the night's light: a little more, as it's faint to begin with.
static var NIGHT_INDOORS := 0.4
## The light from all round in caves at night: what day's sky gives them.
const CAVE_AMBIENT := Color(0.62, 0.7, 0.78)
var _in_cave := false
var _cave_share := 0.0
var _ambient_shown := []
## Seconds the ambient light takes to fade between outdoors and in.
static var AMBIENT_FADE := 0.6
## How bright the plain light is that comes up in a cloud's shade.
static var EASED_ENERGY := 0.8
## The sky's ambient light now, as a share of outdoors'.
var _sky_light := 1.0
var _indoors := false
## The world's environment node, looked up once (the world's tree is big).
var _sky_holder: WorldEnvironment


## Video options that live in the world: shadows, view distance, field of
## view, ground clutter, ambient occlusion, bloom and the picture's brightness,
## gamma, contrast and saturation.
func _apply_setting(key: String) -> void:
	var environment := (_world.find_child("WorldEnvironment", true, false) as WorldEnvironment).environment
	match key:
		"shadow_quality":
			var quality: String = Settings.get_value(key)
			var values: Array = SHADOW_QUALITY.get(quality, SHADOW_QUALITY.Medium)
			for light in _world.find_children("*", "DirectionalLight3D", true, false):
				(light as DirectionalLight3D).shadow_enabled = quality != "Off"
				(light as DirectionalLight3D).directional_shadow_max_distance = values[0]
			RenderingServer.directional_shadow_atlas_set_size(values[1], true)
		"view_distance":
			var values: Array = VIEW_DISTANCE.get(Settings.get_value(key), VIEW_DISTANCE.Unlimited)
			_camera.far = values[0]
			environment.fog_density = values[1]
		"field_of_view":
			_camera.fov = float(Settings.get_value(key))
		"environment_detail":
			_world.set_clutter(Settings.get_value(key))
		# Performance.
		"character_shadows", "cloak_physics":
			HumanoidModel.set_graphics(Settings.get_value("character_shadows"), Settings.get_value("cloak_physics"))
		"spell_effects":
			Vfx.quality = Settings.get_value(key)
		"light_shafts":
			# Volumetric fog, thin nowhere but in rooms' dust (BuildingKit.dust),
			# on only near a room (_update_shafts).
			var shafts: Variant = Settings.get_value(key)
			if shafts is bool:  # older options files
				shafts = "High" if shafts else "Off"
			_shaft_grid = SHAFT_GRID.get(shafts, [])
			if not _shaft_grid.is_empty():
				RenderingServer.environment_set_volumetric_fog_volume_size(_shaft_grid[0], _shaft_grid[1])
			_shafts_left = 0.0
		"clouds":
			clouds.quality = Settings.get_value(key)
		"weather":
			weather.quality = Settings.get_value(key)
		"day_night":
			day.on = Settings.get_value(key)
		"night_brightness":
			day.brightness = Settings.get_value(key)
		"bot_draw_distance":
			BotManager.DRAW_DISTANCE = BOT_DRAW.get(Settings.get_value(key), 70.0)
		"distant_unit_updates":
			BotManager.FAR_BUDGET = DISTANT_UPDATES.get(Settings.get_value(key), 3000)
		"ambient_occlusion":
			environment.ssao_enabled = Settings.get_value(key)
		"bloom":
			environment.glow_enabled = Settings.get_value(key)
			environment.glow_intensity = 0.6
			environment.glow_bloom = 0.1
		"brightness", "contrast", "saturation":
			environment.adjustment_enabled = true
			environment.adjustment_brightness = Settings.get_value("brightness")
			environment.adjustment_contrast = Settings.get_value("contrast")
			environment.adjustment_saturation = Settings.get_value("saturation")
		"gamma":
			environment.adjustment_enabled = true
			environment.adjustment_color_correction = gamma_curve(Settings.get_value(key))


## Gamma as a color-correction curve: each level raised to 1 / gamma, so
## above 1 lifts the shadows and below darkens them. None at 1.
static func gamma_curve(gamma: float) -> GradientTexture1D:
	if is_equal_approx(gamma, 1.0):
		return null
	var gradient := Gradient.new()
	gradient.remove_point(1)
	gradient.remove_point(0)
	for i in 33:
		var level := i / 32.0
		var value := pow(level, 1.0 / gamma)
		gradient.add_point(level, Color(value, value, value))
	var texture := GradientTexture1D.new()
	texture.gradient = gradient
	texture.width = 256
	return texture


## Draw Distance: yards from the player within which bots, creatures and NPCs
## are drawn, animated and updated in full; past it they aren't drawn, and
## bots and creatures are ticked only every few seconds
## (BotManager.DRAW_DISTANCE).
const BOT_DRAW := { "Near": 45.0, "Normal": 70.0, "Far": 100.0 }
## Distant Unit Updates: microseconds a frame the BotManager gives far units
## (BotManager.FAR_BUDGET): more is livelier far off and costs frame time.
const DISTANT_UPDATES := { "Low": 1500, "Normal": 3000, "High": 6000 }


## Draws the 3D view in about 360 rows (Settings.view_pixel) and enlarges each
## of its pixels to the same whole number of the window's, so its lines are
## sharp at any window size. Rows and columns are rounded up, so it always
## covers the window, a part of a pixel going past the bottom and right edges.
func _fit_game_view() -> void:
	var window := get_viewport().get_visible_rect().size
	var pixel_scale := Settings.view_pixel(window.y)
	_game_view.size = (window / pixel_scale).ceil()
	_game_view.scale = Vector2.ONE * pixel_scale
	if _player:
		_player.targeting.view_shrink = pixel_scale


func _on_camera_clicked(window_position: Vector2, button: MouseButton) -> void:
	if button == MOUSE_BUTTON_LEFT and _hud.drop_held_item():
		return
	_player.targeting.on_camera_clicked(window_position / _game_view.scale.x, button)


## Saves and goes back to character select.
func _log_out() -> void:
	save_game()
	get_tree().change_scene_to_file("res://scenes/front_end/front_end.tscn")


## Back to the start point at full health, as when resurrecting at a graveyard.
func _on_player_died() -> void:
	# Only the auras that outlast death come back with you, and cooldowns keep running.
	GameState.player_state = {
		"auras": _player.combatant.saved_auras(), "item_cooldowns": _player.spells.saved_item_cooldowns(),
		"continent": _world.continent, "graveyard": _world.zone_at(_player.global_position).zone_name,
	}
	GameState.player_state.merge(_saved_sky(), true)
	_store_corpses()
	_bots.save_roster()
	GameState.save_to_disk()
	get_tree().create_timer(RESTART_DELAY).timeout.connect(get_tree().reload_current_scene)


## During a camera drag the mouse is captured, and Godot reports a captured
## mouse at the screen centre, where windows like the vendor's would swallow
## the motion. So drags go straight to the camera, before the UI, including the
## button release that ends them.
func _process(delta: float) -> void:
	_update_drag_shield()
	_check_zone()
	_update_shafts(delta)
	# Exploration quests: walking into the place they send you to.
	QuestLog.tick(delta)
	_explore_left -= delta
	if _explore_left <= 0.0:
		_explore_left = 0.25
		QuestLog.check_exploration(_player.global_position, _world.places())


var _explore_left := 0.0


## The zone the player was last in.
var _zone_name := ""


## Crossing into another zone shows its name, as in classic.
## What a bug report says about the character and where it is (never its
## name): race, class, level, continent, zone, position, party, dead or not.
func _report_context() -> Dictionary:
	var at := _player.global_position
	return {
		"race": ClassicData.RACE_NAMES.get(GameState.race, str(GameState.race)),
		"class": ClassicData.CLASS_NAMES.get(GameState.char_class, str(GameState.char_class)),
		"level": GameState.level,
		"continent": _world.continent,
		"zone": _zone_name,
		"position": "%.1f, %.1f, %.1f" % [at.x, at.y, at.z],
		"party": Party.members.size(),
		"dead": not _player.combatant.is_alive(),
	}


func _check_zone() -> void:
	var zone := _world.zone_at(_player.global_position)
	if zone and zone.zone_name != _zone_name:
		_zone_name = zone.zone_name
		_hud.show_banner(_zone_name)
	if zone and not GameState.explored_zones.has(zone.zone_name):
		GameState.explored_zones.append(zone.zone_name)


static func _is_wheel(event: InputEvent) -> bool:
	var button := event as InputEventMouseButton
	return button != null and button.button_index in [
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT,
	]


func _update_drag_shield() -> void:
	_drag_shield.visible = _camera is OrbitCamera and _camera.is_dragging()


func _input(event: InputEvent) -> void:
	# The game view ignores the mouse, so mouse buttons bound to actions
	# (autorun on mouse button 5, say) go to the player from here, before any
	# window under the pointer can take them. The Options window waiting for a
	# binding takes them first.
	var mouse := event as InputEventMouseButton
	if mouse and mouse.button_index in Settings.BINDABLE_MOUSE and not _menu.visible:
		_player.handle_action(event)
	if _camera is OrbitCamera and _camera.is_dragging():
		var ends_drag: bool = event is InputEventMouseButton and not event.pressed
		if event is InputEventMouseMotion or ends_drag:
			_camera.handle_mouse(event)
			get_viewport().set_input_as_handled()
			_update_drag_shield()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouse and _camera is OrbitCamera:
		# The wheel zooms only over the world itself: never while the mouse is
		# over any interface (HUD windows, menus, the console, anything added
		# later), even where a scroll list at its end lets the wheel through.
		var hovered := get_viewport().gui_get_hovered_control()
		if _is_wheel(event) and hovered != null and hovered != _drag_shield:
			return
		_camera.handle_mouse(event)
		# Up from the moment a drag button goes down, before any hover can happen.
		_update_drag_shield()

	elif event is InputEventKey and event.pressed and event.keycode == RESET_KEY and event.shift_pressed and Settings.developer_tools():
		GameState.reset_character()
		get_tree().reload_current_scene()
	elif Settings.pressed(event, "pause"):
		# Esc closes the menu, the loot window and other windows, then clears
		# the target, and only then opens the game menu.
		if _menu.visible:
			_menu.toggle()
		elif _player.targeting.cancel_ground():
			pass
		elif _hud.is_looting():
			_hud.close_loot()
		elif _hud.close_world_map() or _hud.close_trade() or _hud.close_bot_bag() or _hud.close_quests() or _hud.close_social() or _hud.close_vendor() or _hud.close_trainer() or _hud.close_party_window():
			pass
		elif _hud.close_inventory_window():
			pass
		elif _player.targeting.target:
			_player.targeting.set_target(null)
		else:
			_menu.toggle()
