class_name BugReportWindow
extends Control
## Report a Bug (concept: docs/concepts/systems/bug_report.md): a category,
## a title, what happened, a screenshot taken just before the window opened
## and the game's log, sent by BugReports, or copied to the clipboard for
## pasting into Discord. What goes with it is listed under the boxes (hover
## for all of it). Opened from the game menu, character select, or the
## `report_bug` key. Sizes are in HUD units (1/270 of the window height),
## times ui_scale.

signal closed

static var WIDTH := 210.0
static var HEIGHT := 178.0
static var FONT_SIZE := 6
## The screenshot thumbnail's width, HUD units.
static var THUMB_WIDTH := 56.0

## What the caller knows of the character (race, class, level, zone,
## position...), asked for when a report is made; {} on character select.
var context := func() -> Dictionary: return {}
## The character's name, kept out of what's sent.
var character_name := func() -> String: return ""

var _ui_scale := 1.0
var _screenshot: Image
var _category: OptionButton
var _title: LineEdit
var _text: TextEdit
var _with_shot: CheckBox
var _with_log: CheckBox
var _status: Label
var _send: Button
var _sending := false


func _ready() -> void:
	visible = false


## Opens the window with a screenshot of the screen as it was.
func open(ui_scale: float, screenshot: Image) -> void:
	_ui_scale = ui_scale
	_screenshot = screenshot
	_build()
	visible = true
	_title.grab_focus.call_deferred()


func close() -> void:
	if not visible:
		return
	visible = false
	get_viewport().gui_release_focus()
	closed.emit()


func _build() -> void:
	for child in get_children():
		child.queue_free()
	size = Vector2(WIDTH, HEIGHT) * _ui_scale
	position = (get_viewport_rect().size - size) / 2.0
	UiStyle.panel(self, Vector2(WIDTH, HEIGHT), _ui_scale)
	UiStyle.title(self, Vector2(5, 1.5), "Report a Bug", _ui_scale)
	UiStyle.close_button(self, Vector2(WIDTH - 10, 2), _ui_scale, close)
	_label(Vector2(6, 17), "Category")
	_category = OptionButton.new()
	for category: String in BugReports.CATEGORIES:
		_category.add_item(category)
	_place(_category, Vector2(40, 15), Vector2(WIDTH - 46, 11))
	_label(Vector2(6, 30), "Title")
	_title = LineEdit.new()
	_title.placeholder_text = "Wolf pelts stop dropping after the first"
	_title.max_length = 120
	_place(_title, Vector2(40, 28), Vector2(WIDTH - 46, 11))
	_label(Vector2(6, 42), "What happened?")
	_text = TextEdit.new()
	_text.placeholder_text = "What you did, what you expected, and what happened instead."
	_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_place(_text, Vector2(6, 50), Vector2(WIDTH - 12, 56))
	# The screenshot as it'll be sent.
	var thumb := TextureRect.new()
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if _screenshot and not _screenshot.is_empty():
		thumb.texture = ImageTexture.create_from_image(_screenshot)
	_place(thumb, Vector2(6, 110), Vector2(THUMB_WIDTH, THUMB_WIDTH * 9.0 / 16.0))
	_with_shot = CheckBox.new()
	_with_shot.text = "Include the screenshot"
	_with_shot.button_pressed = thumb.texture != null
	_with_shot.disabled = thumb.texture == null
	_with_shot.toggled.connect(func(on: bool) -> void: thumb.modulate.a = 1.0 if on else 0.3)
	_place(_with_shot, Vector2(THUMB_WIDTH + 10, 109), Vector2(100, 10))
	_with_log = CheckBox.new()
	_with_log.text = "Include the game log"
	_with_log.button_pressed = true
	_place(_with_log, Vector2(THUMB_WIDTH + 10, 119), Vector2(100, 10))
	var sent := _label(Vector2(THUMB_WIDTH + 12, 130), "Also sent: version, zone, class and level, PC.\nNever your name or your save.", Color(0.58, 0.54, 0.45))
	sent.mouse_filter = Control.MOUSE_FILTER_STOP
	sent.tooltip_text = "Sent with every report: the game's version and mods, your operating system,\n" \
		+ "graphics card and driver, window size and graphics options; your character's race,\n" \
		+ "class, level, zone and position. The log has your Windows user name and your\n" \
		+ "character's name taken out. Not sent: your character's name, your save, chat."
	_status = _label(Vector2(6, HEIGHT - 27), "", UiStyle.TITLE)
	_status.size.x = (WIDTH - 12) * _ui_scale
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var cancel := _button("Cancel", Vector2(WIDTH - 152, HEIGHT - 15), 40, close)
	cancel.tooltip_text = "Close without sending."
	var copy := _button("Copy Report", Vector2(WIDTH - 110, HEIGHT - 15), 54, _copy)
	copy.tooltip_text = "Copy the report as text, to paste into the Discord server's #bug-talk."
	_send = _button("Send", Vector2(WIDTH - 54, HEIGHT - 15), 48, _send_report)


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()


func _report() -> Dictionary:
	return BugReports.make(_category.get_item_text(_category.selected), _title.text, _text.text,
		context.call(), _with_log.button_pressed, _screenshot if _with_shot.button_pressed else null,
		character_name.call())


func _missing() -> String:
	if _title.text.strip_edges() == "":
		return "Give the report a title."
	if _text.text.strip_edges().length() < 10:
		return "Say a little about what happened."
	return ""


func _copy() -> void:
	var missing := _missing()
	if missing != "":
		_say(missing, true)
		return
	DisplayServer.clipboard_set(BugReports.as_text(_report()))
	_say("Copied. Paste it into the Discord server's #bug-talk.", false)


func _send_report() -> void:
	if _sending:
		return
	var missing := _missing()
	if missing == "":
		missing = BugReports.wait_reason()
	if missing != "":
		_say(missing, true)
		return
	_sending = true
	_send.disabled = true
	_say("Sending...", false)
	var answer: Dictionary = await BugReports.send(_report())
	_sending = false
	if not is_instance_valid(_send):
		return
	_send.disabled = false
	_say(answer.message, not answer.ok and not answer.get("saved", false))
	if answer.ok:
		_title.text = ""
		_text.text = ""


func _say(text: String, is_error: bool) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", Color(1.0, 0.4, 0.35) if is_error else UiStyle.TITLE)


func _label(at: Vector2, text: String, color := Color(0.82, 0.76, 0.62)) -> Label:
	var label := Label.new()
	label.text = text
	label.position = at * _ui_scale
	label.add_theme_font_size_override("font_size", roundi(FONT_SIZE * _ui_scale))
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label


func _place(control: Control, at: Vector2, size_units: Vector2) -> void:
	control.position = at * _ui_scale
	control.size = size_units * _ui_scale
	control.add_theme_font_size_override("font_size", roundi(FONT_SIZE * _ui_scale))
	add_child(control)


func _button(text: String, at: Vector2, width: float, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	_place(button, at, Vector2(width, 12))
	button.pressed.connect(pressed)
	return button
