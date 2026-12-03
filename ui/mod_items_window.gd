class_name ModItemsWindow
extends Control
## Mod Items: the items of mods that aren't on, held apart from the bags and
## gear (GameState.mod_items) so nothing the game can't read sits in a slot.
## Each shows its saved name and count under its mod; while the mod is off
## it's greyed ("Needs Ember Knights"), and once it's on again a right-click,
## or Take All, puts it back in the bags. Opened from the bags' Mod Items
## button. Sizes are in HUD units (1/270 of the window height), times
## ui_scale.

signal message(text: String, is_error: bool)
signal hovered(item: Dictionary)

static var WIDTH := 170.0
static var ROW := 14.0
static var FONT_SIZE := 6
## Rows shown before the list scrolls.
static var MAX_ROWS := 10

var _ui_scale := 1.0
var _list: VBoxContainer
var _take_all: Button
## The stacks the rows were made for, to make them again only when that
## changes.
var _shown: Array = []
var _built_rows := 0


func open(ui_scale: float) -> void:
	_ui_scale = ui_scale
	visible = true
	_build()


func close() -> void:
	visible = false
	hovered.emit({})


func toggle(ui_scale: float) -> void:
	if visible:
		close()
	else:
		open(ui_scale)


func _ready() -> void:
	GameState.mod_items_changed.connect(func() -> void:
		if visible:
			_fill())


func _build() -> void:
	for child in get_children():
		child.queue_free()
	var rows := clampi(GameState.mod_items.size(), 1, MAX_ROWS)
	_built_rows = rows
	var height := 16.0 + rows * ROW + 20.0
	size = Vector2(WIDTH, height) * _ui_scale
	UiStyle.panel(self, size / _ui_scale, _ui_scale)
	UiStyle.title(self, Vector2(5, 1.5), "Mod Items", _ui_scale)
	UiStyle.close_button(self, Vector2(WIDTH - 10, 2), _ui_scale, close)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(4, 15) * _ui_scale
	scroll.size = Vector2(WIDTH - 8, rows * ROW) * _ui_scale
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_list = VBoxContainer.new()
	_list.custom_minimum_size.x = (WIDTH - 12) * _ui_scale
	_list.add_theme_constant_override("separation", 0)
	scroll.add_child(_list)
	_take_all = Button.new()
	_take_all.text = "Take All"
	_take_all.position = Vector2(WIDTH - 50, height - 17) * _ui_scale
	_take_all.size = Vector2(46, 12) * _ui_scale
	_take_all.add_theme_font_size_override("font_size", roundi(FONT_SIZE * _ui_scale))
	_take_all.pressed.connect(_take_everything)
	add_child(_take_all)
	var hint := _text(self, Vector2(5, height - 16), "Right-click an item to take it.", Color(0.6, 0.6, 0.6))
	hint.size.x = (WIDTH - 60) * _ui_scale
	_shown = [null]
	_fill()


## The rows, made again only when the items change.
func _fill() -> void:
	if not is_instance_valid(_list):
		return
	# The window is as tall as its rows (up to MAX_ROWS): built again when
	# that changes.
	if clampi(GameState.mod_items.size(), 1, MAX_ROWS) != _built_rows:
		_build.call_deferred()
		return
	if _shown == GameState.mod_items:
		return
	_shown = GameState.mod_items.duplicate(true)
	for child in _list.get_children():
		child.queue_free()
	if GameState.mod_items.is_empty():
		_list.add_child(_text(null, Vector2.ZERO, "Nothing is waiting here.", Color(0.7, 0.7, 0.7)))
	for i in GameState.mod_items.size():
		_list.add_child(_row(i, GameState.mod_items[i]))
	_take_all.disabled = not GameState.mod_items.any(_can_take)


func _row(index: int, stack: Dictionary) -> Control:
	var row := Control.new()
	row.custom_minimum_size = Vector2(WIDTH - 12, ROW) * _ui_scale
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	var item := _item_of(stack)
	var ready := _can_take(stack)
	var box := Control.new()
	box.size = Vector2(ROW - 2, ROW - 2) * _ui_scale
	box.position = Vector2(0, 1) * _ui_scale
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(box)
	if not item.is_empty():
		UiStyle.item_icon(box, item, _ui_scale)
	else:
		UiStyle.frame_box(box, _ui_scale)
		UiStyle.icon(box, Icons.texture("unknown"), maxf(roundf(_ui_scale * 1.2), 2.0))
	var count := int(stack.get("count", 1))
	var title := str(item.get("name", stack.get("name", "Unknown item")))
	var name_label := _text(row, Vector2(ROW + 1, 0), title + (" x%d" % count if count > 1 else ""), ItemDB.quality_color(item) if ready else Color(0.55, 0.55, 0.55))
	name_label.size.x = (WIDTH - ROW - 16) * _ui_scale
	var mod := _mod_of(stack)
	var note := "" if ready else ("Needs %s" % Mods.title_of(mod) if not Mods.is_on(mod) else "No longer in %s" % Mods.title_of(mod))
	if note != "":
		var needs := _text(row, Vector2(ROW + 1, 6.5), note, Color(0.85, 0.45, 0.35))
		needs.add_theme_font_size_override("font_size", roundi(5 * _ui_scale))
	elif mod != "":
		var from := _text(row, Vector2(ROW + 1, 6.5), Mods.title_of(mod), Color(0.6, 0.6, 0.6))
		from.add_theme_font_size_override("font_size", roundi(5 * _ui_scale))
	if ready:
		row.mouse_entered.connect(func() -> void: hovered.emit(item))
		row.mouse_exited.connect(func() -> void: hovered.emit({}))
	row.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			_take(index))
	return row


## The item a held stack is, when its mod is on ({} when it isn't).
static func _item_of(stack: Dictionary) -> Dictionary:
	if Mods.is_name(stack.get("id")):
		return {}
	return ItemDB.get_item(int(stack.get("id", 0)))


static func _can_take(stack: Dictionary) -> bool:
	return not _item_of(stack).is_empty()


## The mod a held stack comes from: its saved name's, else its number's.
static func _mod_of(stack: Dictionary) -> String:
	var id: Variant = stack.get("id")
	if Mods.is_name(id):
		return Mods.mod_of_name(id)
	return Mods.mod_of(Mods.name_of(int(id))) if Mods.is_mod_number(int(id)) else ""


func _take(index: int) -> void:
	if index >= GameState.mod_items.size():
		return
	var stack: Dictionary = GameState.mod_items[index]
	if not _can_take(stack):
		message.emit("Turn on %s to take this." % Mods.title_of(_mod_of(stack)), true)
		return
	var given := stack.duplicate()
	given.erase("name")
	if Mods.is_name(given.get("enchant")):
		given.erase("enchant")
	var left := Inventory.add_stack(given)
	if left >= int(stack.get("count", 1)):
		message.emit("Inventory is full.", true)
		return
	if left > 0:
		stack.count = left
	else:
		GameState.mod_items.remove_at(index)
	hovered.emit({})
	GameState.mod_items_changed.emit()


func _take_everything() -> void:
	for i in range(GameState.mod_items.size() - 1, -1, -1):
		if _can_take(GameState.mod_items[i]):
			_take(i)


func _text(parent: Control, at: Vector2, text: String, color: Color) -> Label:
	var label := Label.new()
	label.position = at * _ui_scale
	label.text = text
	label.add_theme_font_size_override("font_size", roundi(FONT_SIZE * _ui_scale))
	label.add_theme_color_override("font_color", color)
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if parent:
		parent.add_child(label)
	return label
