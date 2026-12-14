class_name VendorWindow
extends Control
## Classic vendor window: the vendor's stock with prices, and a Buyback tab
## with the last items sold. Click an item to buy one lot (shown as the stack
## count on its icon). More than PER_PAGE items are on pages. While it's open, right-clicking an item in the bags
## sells it. Closes when the player walks away.
## Sizes are in HUD units (1/270 of the window height), times ui_scale.

signal message(text: String, is_error: bool)
signal hovered(item: Dictionary)

const VENDORS_PATH := "res://data/classic/vendors.json"
## Classic INTERACTION_DISTANCE, in yards.
const RANGE := 5.0
static var WIDTH := 150.0
static var ROW := 16.0
## The most items shown at once: a vendor with more has pages, turned with the
## arrows right of the tabs or the mouse wheel.
static var PER_PAGE := 10
static var ICON := 13.0
static var FONT_SIZE := 6
const BACK := Color(0.08, 0.08, 0.1, 0.94)
const PRICE := Color(1, 0.85, 0.4)
const TOO_EXPENSIVE := Color(1, 0.3, 0.3)

static var _vendors: Dictionary

var npc: Node3D

var _player: Player
var _ui_scale := 1.0
var _showing_buyback := false
## The page shown, from 0, and the node holding its rows and page line.
var _page := 0
var _page_box: Control
var _rebuild_queued := false


static func vendor_data(entry: int) -> Dictionary:
	if _vendors.is_empty():
		_vendors = Mods.read_json(VENDORS_PATH)
		# The game's own items some vendors sell too (data/items.json).
		var own: Dictionary = ItemDB.own_items().get("vendors", {})
		for key: String in own:
			if _vendors.has(key):
				_vendors[key].items = _vendors[key].items + own[key]
	return _vendors.get(str(entry), {})


func open(vendor_npc: Node3D, player: Player, ui_scale: float) -> void:
	npc = vendor_npc
	_player = player
	_ui_scale = ui_scale
	_showing_buyback = false
	_page = 0
	visible = true
	if not GameState.money_changed.is_connected(_queue_refresh):
		GameState.money_changed.connect(_queue_refresh)
		GameState.inventory_changed.connect(_queue_refresh)
	_build()


func close() -> void:
	npc = null
	visible = false
	hovered.emit({})


func _process(_delta: float) -> void:
	if npc == null:
		return
	if not is_instance_valid(npc) or _player.global_position.distance_to(npc.global_position) > RANGE:
		close()


func _queue_rebuild() -> void:
	if visible and not _rebuild_queued:
		_rebuild_queued = true
		_build.call_deferred()


## Money or bags changed (a buy, a sale): only what shows them, in place:
## the money, the prices' colours (red past your money), Sell Junk and
## Repair All. The buyback list is made again only when it changed.
func _queue_refresh() -> void:
	if visible and not _refresh_queued and not _rebuild_queued:
		_refresh_queued = true
		_refresh.call_deferred()


func _refresh() -> void:
	_refresh_queued = false
	if npc == null or not visible:
		return
	if _showing_buyback and _buyback_key() != _shown_buyback:
		_build()
		return
	if _money_label and is_instance_valid(_money_label):
		_money_label.text = "Money: %s" % ItemDB.money_text(GameState.money)
	for entry: Array in _price_labels:
		var label: Label = entry[0]
		if is_instance_valid(label):
			label.add_theme_color_override("font_color", PRICE if GameState.money >= int(entry[1]) else TOO_EXPENSIVE)
	_update_junk_button()
	_update_repair_button()


func _buyback_key() -> String:
	return str(GameState.buyback.map(func(e: Dictionary) -> Array: return [e.id, e.count]))


var _refresh_queued := false
var _money_label: Label
var _price_labels: Array = []
var _junk_button: Button
var _repair_button: Button
var _shown_buyback := ""


## Rows are only freed through queue_free, never while handling their own click.
func _build() -> void:
	_rebuild_queued = false
	if npc == null:
		return
	for child in get_children():
		child.queue_free()
	_price_labels.clear()
	_junk_button = null
	_repair_button = null
	_shown_buyback = _buyback_key()
	var vendor := vendor_data(npc.vendor)
	var rows := _rows()
	# As tall on every page. Room under the list for the money line and the
	# Sell Junk button.
	var bottom := 26 + clampi(rows.size(), 1, PER_PAGE) * ROW
	size = Vector2(WIDTH, bottom + 28) * _ui_scale
	UiStyle.panel(self, size / _ui_scale, _ui_scale)
	UiStyle.title(self, Vector2(5, 1.5), "%s - %s" % [npc.npc_name, npc.subname], _ui_scale)
	UiStyle.close_button(self, Vector2(WIDTH - 10, 2), _ui_scale, close)
	_tab(Vector2(4, 12), "Merchant", not _showing_buyback, false)
	_tab(Vector2(50, 12), "Buyback", _showing_buyback, true)
	_page_box = Control.new()
	_page_box.size = size
	_page_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_page_box)
	_fill_page()
	_money_label = _text(self, Vector2(4, bottom), "Money: %s" % ItemDB.money_text(GameState.money), PRICE, FONT_SIZE)
	if vendor.get("repair", false):
		_add_repair_button(bottom)
	_add_sell_junk_button(bottom + 14)


func _rows() -> Array:
	return GameState.buyback if _showing_buyback else vendor_data(npc.vendor).get("items", [])


func _pages() -> int:
	return maxi(ceili(_rows().size() / float(maxi(PER_PAGE, 1))), 1)


## The shown page's rows, and the page line when there's more than one.
func _fill_page() -> void:
	for child in _page_box.get_children():
		child.queue_free()
	_price_labels.clear()
	hovered.emit({})
	var rows := _rows()
	var pages := _pages()
	_page = clampi(_page, 0, pages - 1)
	if rows.is_empty():
		_text(_page_box, Vector2(6, 26), "Nothing to buy back." if _showing_buyback else "", Color(0.6, 0.6, 0.6), FONT_SIZE)
	var first := _page * PER_PAGE
	for i in range(first, mini(first + PER_PAGE, rows.size())):
		var y := 26.0 + (i - first) * ROW
		if _showing_buyback:
			var entry: Dictionary = rows[i]
			_add_row(y, int(entry.id), int(entry.count), int(entry.price), i)
		else:
			var item := ItemDB.get_item(int(rows[i]))
			_add_row(y, int(rows[i]), maxi(int(item.BuyCount), 1), int(item.BuyPrice), i)
	if pages < 2:
		return
	# Right of the tabs.
	var label := _text(_page_box, Vector2(WIDTH - 56, 13), "Page %d/%d" % [_page + 1, pages], Color(0.75, 0.75, 0.75), FONT_SIZE)
	label.size.x = 42 * _ui_scale
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for step: int in [-1, 1]:
		var enabled := _page + step >= 0 and _page + step < pages
		var arrow := _text(_page_box, Vector2(WIDTH - (15 if step > 0 else 67), 11.5), ">" if step > 0 else "<", UiStyle.GOLD_BRIGHT if enabled else Color(0.4, 0.4, 0.4), FONT_SIZE + 2)
		arrow.size.x = 12 * _ui_scale
		arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if enabled:
			arrow.mouse_filter = Control.MOUSE_FILTER_STOP
			arrow.gui_input.connect(func(event: InputEvent) -> void:
				var button := event as InputEventMouseButton
				if button and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
					_turn_page(step))


func _turn_page(step: int) -> void:
	if _page + step < 0 or _page + step >= _pages():
		return
	_page += step
	_fill_page.call_deferred()


## The mouse wheel over the window turns its pages.
func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button and button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_turn_page(1 if button.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
		accept_event()


## Sells every poor (grey) item in the bags at once. Each stack goes to
## buyback as if sold by hand.
func _add_sell_junk_button(at_y: float) -> void:
	var button := Button.new()
	_junk_button = button
	_update_junk_button()
	button.add_theme_font_size_override("font_size", roundi(FONT_SIZE * _ui_scale))
	button.position = Vector2(4, at_y - 2) * _ui_scale
	button.size = Vector2(WIDTH - 8, 12) * _ui_scale
	button.pressed.connect(func() -> void:
		var value := _junk_value()
		var sold := 0
		for ref: Dictionary in Inventory.junk_refs():
			if Inventory.sell(ref).is_empty():
				sold += 1
		if sold > 0:
			Sfx.play("sell")
			message.emit("Sold %d junk item%s for %s." % [sold, "" if sold == 1 else "s", ItemDB.money_text(value)], false)
		_queue_refresh()
	)
	add_child(button)


func _junk_value() -> int:
	var value := 0
	for ref: Dictionary in Inventory.junk_refs():
		var stack := Inventory.stack_at(ref)
		value += int(ItemDB.get_item(stack.id).SellPrice) * int(stack.count)
	return value


func _update_junk_button() -> void:
	if _junk_button == null or not is_instance_valid(_junk_button):
		return
	var junk := Inventory.junk_refs()
	var value := _junk_value()
	_junk_button.text = "Sell Junk (%s)" % ItemDB.money_text(value) if value > 0 else "Sell Junk"
	_junk_button.disabled = junk.is_empty()
	_junk_button.tooltip_text = "" if junk.is_empty() else "Sell all %d grey items in your bags" % junk.size()


func _update_repair_button() -> void:
	if _repair_button == null or not is_instance_valid(_repair_button):
		return
	var cost := Inventory.repair_all_cost()
	_repair_button.text = "Repair All (%s)" % ItemDB.money_text(cost) if cost > 0 else "Repair All"
	_repair_button.disabled = cost <= 0


## Armorers repair everything at once, for the classic cost.
func _add_repair_button(bottom: float) -> void:
	var button := Button.new()
	_repair_button = button
	_update_repair_button()
	button.add_theme_font_size_override("font_size", roundi(FONT_SIZE * _ui_scale))
	button.position = Vector2(WIDTH - 66, bottom - 2) * _ui_scale
	button.size = Vector2(62, 12) * _ui_scale
	button.pressed.connect(func() -> void:
		var error := Inventory.repair_all()
		if error.is_empty():
			Sfx.play("coins")
		else:
			message.emit(error, true)
		_queue_refresh()
	)
	add_child(button)


func _tab(at: Vector2, label: String, active: bool, buyback: bool) -> void:
	UiStyle.tab(self, at, Vector2(label.length() * 3.4 + 7, 9), label, active, _ui_scale, func() -> void:
		if _showing_buyback != buyback:
			_showing_buyback = buyback
			_page = 0
			_queue_rebuild()
	, FONT_SIZE)


func _add_row(y: float, id: int, count: int, price: int, index: int) -> void:
	var item := ItemDB.get_item(id)
	var quality := ItemDB.quality_color(item)
	var row := ColorRect.new()
	row.color = Color.TRANSPARENT
	row.position = Vector2(2, y) * _ui_scale
	row.size = Vector2(WIDTH - 4, ROW - 1) * _ui_scale
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	_page_box.add_child(row)
	var icon := ColorRect.new()
	icon.color = quality.darkened(0.6)
	icon.position = Vector2(1, 1) * _ui_scale
	icon.size = Vector2.ONE * ICON * _ui_scale
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	UiStyle.item_icon(icon, item, _ui_scale)
	if count > 1:
		var count_label := _text(icon, Vector2(0, ICON - 9), str(count), Color.WHITE, 5)
		count_label.size.x = (ICON - 1) * _ui_scale
		count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var name_label := _text(row, Vector2(ICON + 4, 0), item.name, quality, FONT_SIZE)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.size.x = (WIDTH - ICON - 9) * _ui_scale
	var price_label := _text(row, Vector2(ICON + 4, 7), ItemDB.money_text(price), PRICE if GameState.money >= price else TOO_EXPENSIVE, 5)
	_price_labels.append([price_label, price])
	row.mouse_entered.connect(func() -> void:
		row.color = Color(1, 1, 1, 0.08)
		hovered.emit(item)
	)
	row.mouse_exited.connect(func() -> void:
		row.color = Color.TRANSPARENT
		hovered.emit({})
	)
	row.gui_input.connect(func(event: InputEvent) -> void:
		var button := event as InputEventMouseButton
		if button and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_gui_input(event)
			return
		if button == null or not button.pressed or not button.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			return
		var error := Inventory.buy_back(index) if _showing_buyback else Inventory.buy(id)
		if error.is_empty():
			Sfx.play("coins")
		else:
			message.emit(error, true)
		_queue_refresh()
	)


func _text(parent: Node, at: Vector2, text: String, color: Color, font_size: int) -> Label:
	var label := Label.new()
	label.position = at * _ui_scale
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", roundi(font_size * _ui_scale))
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color.BLACK)
	label.add_theme_constant_override("shadow_offset_x", maxi(roundi(_ui_scale), 1))
	label.add_theme_constant_override("shadow_offset_y", maxi(roundi(_ui_scale), 1))
	parent.add_child(label)
	return label
