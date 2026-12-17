class_name GameMenu
extends Control
## The Esc menu: Options, Report a Bug, log out to character select, exit
## the game, or go back. With `in_game` off it is just the Options window and
## Report a Bug, for the login screens.

signal log_out_requested
signal exit_requested

static var WIDTH := 90.0
static var FONT_SIZE := 8

## Set before adding to the tree.
var in_game := true

var _panel := PanelContainer.new()
var _options := OptionsWindow.new()
## Report a Bug (BugReportWindow), its context set by whoever owns the menu.
var bug_report := BugReportWindow.new()
var _bug_from_menu := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# In game only the menu and Options panels take the mouse: around them the
	# world can still be clicked, turned and zoomed. On the login screens the
	# whole screen is covered, so nothing behind the window can be clicked.
	mouse_filter = Control.MOUSE_FILTER_IGNORE if in_game else Control.MOUSE_FILTER_STOP
	visible = false
	add_child(_panel)
	_options.visible = false
	add_child(_options)
	_options.closed.connect(func() -> void:
		# Back to the menu in game; on the login screens, closed altogether.
		_panel.visible = in_game
		visible = in_game
	)
	add_child(bug_report)
	bug_report.closed.connect(func() -> void:
		_panel.visible = in_game and _bug_from_menu
		visible = _panel.visible
	)
	# Reports written offline go now, quietly.
	BugReports.send_pending.call_deferred()
	get_viewport().size_changed.connect(_build)
	Settings.changed.connect(func(key: String) -> void:
		if key == "ui_scale":
			_build()
	)
	_build()


## Esc: cancels an open Options window, else opens or closes the menu. On the
## login screens, opens or cancels the Options window.
func toggle() -> void:
	if bug_report.visible:
		bug_report.close()
		return
	if _options.visible:
		_options.cancel()
		return
	if not in_game:
		open_options()
		return
	visible = not visible


## Lets the Options window's Developer tab run console commands (in game).
func set_console(console: DevConsole) -> void:
	_options.console = console


func open_options() -> void:
	visible = true
	_panel.visible = false
	_options.open()


## Opens Report a Bug, with a screenshot of the screen as it was before the
## menu (or the window) showed.
func open_bug_report() -> void:
	if bug_report.visible:
		return
	_bug_from_menu = visible and _panel.visible
	_panel.visible = false
	_options.visible = false
	visible = false
	var show_names := BugReports.hide_names(get_tree().root, _names_on_screen())
	await RenderingServer.frame_post_draw
	var picture := get_viewport().get_texture().get_image()
	show_names.call()
	visible = true
	bug_report.open(Settings.hud_scale(get_viewport_rect().size.y), picture)


## The player's characters' names, kept out of a bug report's screenshot.
func _names_on_screen() -> Array:
	var names: Array = [bug_report.character_name.call()]
	for character in GameState.list_characters():
		names.append(character.name)
	return names


func _unhandled_input(event: InputEvent) -> void:
	if Settings.pressed(event, "report_bug") and not bug_report.visible:
		open_bug_report()
		get_viewport().set_input_as_handled()


func _build() -> void:
	var ui_scale := Settings.hud_scale(get_viewport_rect().size.y)
	for child in _panel.get_children():
		child.queue_free()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.082, 0.1, 0.95)
	style.border_color = UiStyle.GOLD
	style.set_border_width_all(maxi(roundi(ui_scale / 2), 1))
	style.set_corner_radius_all(roundi(UiStyle.ROUNDING * ui_scale / 2.0))
	style.set_content_margin_all(5 * ui_scale)
	_panel.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", roundi(3 * ui_scale))
	_panel.add_child(box)
	var title := Label.new()
	title.text = "Game Menu"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", UiStyle.title_font())
	title.add_theme_color_override("font_color", UiStyle.TITLE)
	title.add_theme_font_size_override("font_size", roundi(FONT_SIZE * ui_scale))
	box.add_child(title)
	var entries := [
		["Options", open_options], ["Report a Bug", open_bug_report], ["Log Out", log_out_requested.emit],
		["Exit Game", exit_requested.emit], ["Return to Game", toggle],
	]
	for entry: Array in entries:
		var button := Button.new()
		button.text = entry[0]
		button.custom_minimum_size = Vector2(WIDTH, 13) * ui_scale
		button.add_theme_font_size_override("font_size", roundi(FONT_SIZE * ui_scale))
		button.pressed.connect(entry[1])
		box.add_child(button)
	_panel.reset_size()
	var center := func() -> void: _panel.position = (get_viewport_rect().size - _panel.size) / 2
	center.call_deferred()
