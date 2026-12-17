class_name FrontEnd
extends Control
## The screens before the game: character select and character creation (no
## login: the launcher's profile is the account). Characters are the save files
## in the profile's characters/ folder.
## Layout is in units of 1/270 of the window height, like the HUD.

const GAME_SCENE := "res://scenes/main/main.tscn"
## Classic allows 10 characters per realm.
static var MAX_CHARACTERS := 10
const REALM := "Greywater"
static var FONT_SIZE := 8
static var TITLE_SIZE := 28
## The Credits window's list, in screen units (1/270 of the window's height).
static var CREDITS_WIDTH := 200.0
static var CREDITS_HEIGHT := 170.0
const GOLD := Color("ffd100")
const PANEL_COLOR := UiStyle.BACK
const BORDER_COLOR := UiStyle.GOLD

const RACE_TEXT := {
	ClassicData.Race.HUMAN: "Adaptable folk of the river kingdoms, at home in field and keep.",
	ClassicData.Race.ORC: "Hardy fighters from the badlands, proud and fierce in battle.",
	ClassicData.Race.DWARF: "Stout miners and smiths from the deep mountain halls.",
	ClassicData.Race.NIGHT_ELF: "Long-lived forest dwellers, quick and quiet.",
	ClassicData.Race.UNDEAD: "The risen dead who kept their wills, and walk on.",
	ClassicData.Race.TAUREN: "Tall, horned folk of the plains, strong and patient.",
	ClassicData.Race.GNOME: "Small tinkerers with sharp minds and quick hands.",
	ClassicData.Race.TROLL: "Lanky jungle hunters who heal fast and strike faster.",
}
const CLASS_TEXT := {
	ClassicData.CharClass.SPELLSWORD: "Writes spells into the blade: holds the line with wards, or cuts with fire, frost and storm.",
	ClassicData.CharClass.FALCONER: "Hunts with a bow and a falcon on the glove: shots, traps and a bird that dives on what the arrows haven't brought down.",
	ClassicData.CharClass.GRAVECALLER: "Calls on the dead: a skeletal thrall at its side, curses that rot, and Grave Dust gathered from every fallen foe.",
	ClassicData.CharClass.LANTERNBEARER: "Carries a lantern of hallowed flame: heals and wards the party, or burns what crawls out of the dark.",
}
const NAME_STARTS := ["Al", "Bran", "Cor", "Dun", "El", "Fen", "Gar", "Hal", "Is", "Jor", "Kel", "Lor",
	"Mar", "Nor", "Os", "Per", "Quen", "Ros", "Sel", "Tor", "Ul", "Vor", "Wen", "Yr",
	"Ash", "Bel", "Cal", "Dar", "Ed", "Gil", "Har", "Ing", "Lyn", "Mer", "Od", "Rand", "Sten", "Tam", "Ward", "Ald"]
const NAME_ENDS := ["ric", "wyn", "dor", "mar", "eth", "ia", "on", "ald", "ra", "ith", "us", "en", "a", "os", "ell",
	"win", "ard", "da", "ford", "mund", "rid", "ana", "ley", "ton", "ise", "aric", "elm", "una"]

enum Screen { SELECT, CREATE }

var _screen := Screen.SELECT
var _ui_scale := 1.0

enum Anchor { TOP, BOTTOM, CENTER, STRETCH }
var _layer := Control.new()
var _modal: Control
var _settings := ConfigFile.new()
var _characters: Array[Dictionary] = []
var _selected := 0
var _race := ClassicData.Race.HUMAN
var _class := ClassicData.CharClass.SPELLSWORD
## The new character's look (HumanoidModel), for races with a model.
var _look: Dictionary = {}
var _new_name := ""
## Set once Enter World starts loading, so it can't start twice.
var _entering := false
## The Options menu, over every screen.
var _options_menu := GameMenu.new()
## Looks for a newer release (released builds only), and installs it.
var _updater: Updater
## Shows the update's dialog again when the screen is rebuilt (resizing
## frees the old one); empty when there's none.
var _update_dialog := Callable()


func _ready() -> void:
	# Tests and `--save=` runs play one save file directly.
	if GameState.single_save:
		_enter_game.call_deferred()
		return
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings.load(_settings_path())
	_build_background()
	_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_layer)
	_options_menu.in_game = false
	add_child(_options_menu)
	get_viewport().size_changed.connect(_rebuild)
	Settings.changed.connect(func(key: String) -> void:
		if key == "ui_scale":
			_rebuild()
	)
	# Straight to character select, or creation when there are none yet.
	_load_characters(_settings.get_value("characters", "last", ""))
	if _characters.is_empty():
		_start_create()
	else:
		_rebuild()
	# Restarted by the reload command: straight back into the world.
	if not GameState.resume_name.is_empty():
		var resume := GameState.resume_name
		GameState.resume_name = ""
		_load_characters(resume)
		if _selected < _characters.size() and _characters[_selected].name == resume:
			_enter_world.call_deferred()
			return
	if Updater.should_check():
		_start_update_check()


func _build_background() -> void:
	var sky := TextureRect.new()
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.05, 0.06, 0.14))
	gradient.set_color(1, Color(0.18, 0.1, 0.12))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0, 0)
	texture.fill_to = Vector2(0, 1)
	sky.texture = texture
	sky.stretch_mode = TextureRect.STRETCH_SCALE
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(sky)
	# Embers drifting up from the bottom of the screen.
	var embers := CPUParticles2D.new()
	embers.amount = 60
	embers.lifetime = 9.0
	embers.preprocess = 9.0
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.direction = Vector2.UP
	embers.spread = 15.0
	embers.gravity = Vector2.ZERO
	embers.color = Color(1.0, 0.55, 0.2, 0.7)
	add_child(embers)
	var place_embers := func() -> void:
		var window := get_viewport_rect().size
		embers.position = Vector2(window.x / 2, window.y + 10)
		embers.emission_rect_extents = Vector2(window.x / 2, 4)
		embers.initial_velocity_min = window.y / 18.0
		embers.initial_velocity_max = window.y / 10.0
		embers.scale_amount_min = maxf(window.y / 400.0, 1.0)
		embers.scale_amount_max = maxf(window.y / 200.0, 2.0)
	get_viewport().size_changed.connect(place_embers)
	place_embers.call()


func _rebuild() -> void:
	_ui_scale = Settings.hud_scale(get_viewport_rect().size.y)
	theme = _make_theme()
	for child in _layer.get_children():
		# Renamed so the new screen's nodes get their names while these wait to be freed.
		child.name = "Old%d" % child.get_instance_id()
		child.queue_free()
	_modal = null
	match _screen:
		Screen.SELECT:
			_build_select()
		Screen.CREATE:
			_build_create()
	if _update_dialog.is_valid():
		_update_dialog.call()


func _show_screen(screen: Screen) -> void:
	_screen = screen
	_rebuild()


# Character select.

func _load_characters(select_name := "") -> void:
	_characters = GameState.list_characters()
	_selected = 0
	for i in _characters.size():
		if _characters[i].name == select_name:
			_selected = i


func _build_select() -> void:
	var realm := _label(REALM, GOLD, 12)
	realm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(realm, Vector2(0, 8), Vector2(_width(), 16))
	var list_panel := _panel()
	_place(list_panel, Vector2(_width() - 130, 30), Vector2(124, 200), Anchor.STRETCH)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", roundi(2 * _ui_scale))
	list_panel.add_child(list)
	var group := ButtonGroup.new()
	for i in _characters.size():
		var character := _characters[i]
		var entry := Button.new()
		entry.toggle_mode = true
		entry.button_group = group
		entry.button_pressed = i == _selected
		entry.alignment = HORIZONTAL_ALIGNMENT_LEFT
		entry.text = "%s\n%s" % [character.name, _summary(character)]
		if character.get("needs", "") != "":
			entry.modulate = Color(1, 1, 1, 0.5)
		entry.pressed.connect(func() -> void:
			_selected = i
			_update_select_preview()
		)
		entry.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.double_click:
				_enter_world()
		)
		list.add_child(entry)
	var create := Button.new()
	create.text = "Create New Character"
	create.disabled = _characters.size() >= MAX_CHARACTERS
	create.pressed.connect(_start_create)
	_place(create, Vector2(_width() - 130, 234), Vector2(124, 14), Anchor.BOTTOM)
	# Down to just above Enter World.
	_add_preview(233)
	var name_label := _label("", GOLD, 12)
	name_label.name = "SelectedName"
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(name_label, Vector2(_width() / 2 - 80, 30), Vector2(160, 16))
	var enter := Button.new()
	enter.text = "Enter World"
	enter.name = "EnterWorld"
	enter.add_theme_font_size_override("font_size", roundi(11 * _ui_scale))
	enter.pressed.connect(_enter_world)
	_place(enter, Vector2(_width() / 2 - 45, 236), Vector2(90, 20), Anchor.BOTTOM)
	var delete := Button.new()
	delete.text = "Delete Character"
	delete.name = "Delete"
	delete.pressed.connect(_confirm_delete)
	_place(delete, Vector2(_width() - 130, 252), Vector2(74, 14), Anchor.BOTTOM)
	var quit := Button.new()
	quit.text = "Quit"
	quit.pressed.connect(get_tree().quit)
	_place(quit, Vector2(_width() - 52, 252), Vector2(46, 14), Anchor.BOTTOM)
	var report := Button.new()
	report.text = "Report a Bug"
	report.pressed.connect(func() -> void:
		get_viewport().gui_release_focus()
		_options_menu.open_bug_report()
	)
	_place(report, Vector2(_width() - 120, 252), Vector2(64, 14), Anchor.BOTTOM)
	_add_options_button(Vector2(6, 252))
	var credits := Button.new()
	credits.text = "Credits"
	credits.pressed.connect(_show_credits)
	_place(credits, Vector2(58, 252), Vector2(50, 14), Anchor.BOTTOM)
	# The game's version (x.y.z) is application/config/version in project.godot;
	# Windows exports take it too.
	var version := _label("Version %s" % ProjectSettings.get_setting("application/config/version", ""), Color(0.7, 0.7, 0.75))
	_place(version, Vector2(112, 256), Vector2(100, 10), Anchor.BOTTOM)
	# Mods that didn't load cleanly (Mods.warnings) are named in mods.log.
	if not Mods.warnings.is_empty():
		var problems := _label("%d mod problem%s: see mods.log" % [Mods.warnings.size(), "" if Mods.warnings.size() == 1 else "s"], Color(1, 0.55, 0.4), 9)
		problems.tooltip_text = Mods.report()
		problems.mouse_filter = Control.MOUSE_FILTER_STOP
		_place(problems, Vector2(6, 236), Vector2(150, 12), Anchor.BOTTOM)
	_update_select_preview()


## "Level 12 Human Templar", or the mod it needs when that isn't on.
static func _summary(character: Dictionary) -> String:
	if character.get("needs", "") != "":
		return "Needs the %s mod" % Mods.title_of(character.needs)
	return "Level %d %s %s" % [character.level, ClassicData.RACE_NAMES.get(character.race, "?"), ClassicData.CLASS_NAMES.get(character["class"], "?")]


func _update_select_preview() -> void:
	var has_character := _selected < _characters.size()
	var name_label: Label = _layer.get_node("SelectedName")
	name_label.text = _characters[_selected].name if has_character else ""
	var playable: bool = has_character and _characters[_selected].get("needs", "") == ""
	_layer.get_node("EnterWorld").disabled = not playable
	_layer.get_node("Delete").disabled = not has_character
	var preview: CharacterPreview = _layer.get_node("Preview")
	preview.visible = playable
	if playable:
		var character := _characters[_selected]
		preview.show_race(character.race, character.get("appearance", {}), character.get("equipment", {}))


func _enter_world() -> void:
	if _selected >= _characters.size() or _modal or _entering:
		return
	var character := _characters[_selected]
	if character.get("needs", "") != "":
		_show_modal("%s needs the %s mod. Turn it on in the launcher's Mods." % [character.name, Mods.title_of(character.needs)], ["OK"])
		return
	if not GameState.select_character(character.path):
		_show_modal("Couldn't load %s." % character.name, ["OK"])
		return
	_settings.set_value("characters", "last", character.name)
	_settings.save(_settings_path())
	_entering = true
	LoadingScreen.enter(get_tree(), GAME_SCENE)


## A single save's run: into the world through the loading screen, which
## fetches the character's continent if its pack isn't here.
func _enter_game() -> void:
	LoadingScreen.enter(get_tree(), GAME_SCENE)


## Classic makes you type DELETE to delete a character; here any case does.
func _confirm_delete() -> void:
	if _selected >= _characters.size():
		return
	var character := _characters[_selected]
	_show_modal("Do you want to permanently delete %s, %s?\nType \"DELETE\" to confirm." % [
		character.name, _summary(character).to_lower()], ["Accept", "Cancel"])
	var confirm := LineEdit.new()
	confirm.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_modal.get_meta("box").add_child(confirm)
	_modal.get_meta("box").move_child(confirm, 1)
	confirm.grab_focus.call_deferred()
	var accept: Button = _modal.get_meta("buttons")[0]
	accept.disabled = true
	# Any case will do (classic wants capitals).
	confirm.text_changed.connect(func(text: String) -> void: accept.disabled = text.strip_edges().to_upper() != "DELETE")
	# Enter accepts, once the word is typed.
	confirm.text_submitted.connect(func(_text: String) -> void:
		if not accept.disabled:
			accept.pressed.emit()
	)
	accept.pressed.connect(func() -> void:
		GameState.delete_character(character.path)
		_load_characters()
		_rebuild()
	)


# Character creation.

func _start_create() -> void:
	_race = ClassicData.Race.HUMAN
	_class = ClassicData.CharClass.SPELLSWORD
	_new_name = ""
	_look = HumanoidModel.random_appearance(randi())
	_show_screen(Screen.CREATE)


func _build_create() -> void:
	var races_panel := _panel()
	_place(races_panel, Vector2(6, 20), Vector2(110, 0))
	var races := VBoxContainer.new()
	races_panel.add_child(races)
	races.add_child(_label("Race", GOLD, 10))
	var race_group := ButtonGroup.new()
	# The Alliance's races, then the Horde's, each under its name.
	for faction: Array in [["Alliance", ClassicData.ALLIANCE, Color(0.45, 0.62, 0.95)], ["Horde", ClassicData.HORDE, Color(0.9, 0.35, 0.28)]]:
		var heading := _label(faction[0], faction[2], 9)
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		races.add_child(heading)
		for race: ClassicData.Race in faction[1]:
			_race_button(races, race, race_group)
	var race_text := _label(RACE_TEXT.get(_race, ClassicData.race_description(_race)), Color.WHITE)
	race_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	races.add_child(race_text)
	_build_classes()


func _race_button(races: VBoxContainer, race: ClassicData.Race, race_group: ButtonGroup) -> void:
	var button := Button.new()
	button.text = ClassicData.RACE_NAMES[race]
	button.toggle_mode = true
	button.button_group = race_group
	button.button_pressed = race == _race
	# Races without a model yet can't be made (ClassicData.PLAYABLE_RACES).
	button.disabled = not race in ClassicData.PLAYABLE_RACES
	button.tooltip_text = "Coming in a later update." if button.disabled else ""
	button.pressed.connect(func() -> void:
		_race = race
		if not ClassicData.is_playable(_race, _class):
			_class = _first_allowed_class()
		_rebuild()
	)
	races.add_child(button)


func _build_classes() -> void:
	var classes_panel := _panel()
	_place(classes_panel, Vector2(_width() - 116, 20), Vector2(110, 0))
	var classes := VBoxContainer.new()
	classes_panel.add_child(classes)
	classes.add_child(_label("Class", GOLD, 10))
	var class_group := ButtonGroup.new()
	for char_class: ClassicData.CharClass in ClassicData.CLASS_NAMES:
		var button := Button.new()
		button.text = ClassicData.CLASS_NAMES[char_class]
		button.toggle_mode = true
		button.button_group = class_group
		button.button_pressed = char_class == _class
		button.disabled = not ClassicData.is_playable(_race, char_class)
		if not char_class in SpellDB.classes_with_spells():
			button.tooltip_text = "Coming in a later update."
		elif button.disabled:
			button.tooltip_text = "Not available to %s characters." % ClassicData.RACE_NAMES[_race]
		button.pressed.connect(func() -> void:
			_class = char_class
			_rebuild()
		)
		classes.add_child(button)
	var class_text := str(CLASS_TEXT.get(_class, ClassicData.class_description(_class)))
	var class_label := _label(class_text, Color.WHITE)
	class_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	classes.add_child(class_label)
	# Down to just above the name box.
	_add_preview(211)
	_layer.get_node("Preview").show_race(_race, _look, CharacterPreview.kit_equipment(_race, _class))
	if HumanoidModel.model_race(_race) != "":
		_build_appearance()
	var title := _label("%s %s" % [ClassicData.RACE_NAMES[_race], ClassicData.CLASS_NAMES[_class]], GOLD, 12)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(title, Vector2(_width() / 2 - 80, 20), Vector2(160, 16))
	var name_row := HBoxContainer.new()
	_place(name_row, Vector2(_width() / 2 - 70, 214), Vector2(140, 14), Anchor.BOTTOM)
	var name_edit := LineEdit.new()
	name_edit.placeholder_text = "Name"
	name_edit.max_length = GameState.NAME_MAX
	name_edit.text = _new_name
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.text_changed.connect(func(text: String) -> void: _new_name = text)
	name_edit.text_submitted.connect(func(_text: String) -> void: _accept_create())
	name_row.add_child(name_edit)
	var random := Button.new()
	random.text = "Random"
	random.pressed.connect(func() -> void:
		_new_name = _random_name()
		name_edit.text = _new_name
	)
	name_row.add_child(random)
	var accept := Button.new()
	accept.text = "Accept"
	accept.add_theme_font_size_override("font_size", roundi(11 * _ui_scale))
	accept.pressed.connect(_accept_create)
	_place(accept, Vector2(_width() / 2 - 45, 236), Vector2(90, 20), Anchor.BOTTOM)
	var back := Button.new()
	back.text = "Back"
	back.pressed.connect(func() -> void:
		_load_characters()
		_show_screen(Screen.SELECT)
	)
	_place(back, Vector2(6, 252), Vector2(46, 14), Anchor.BOTTOM)
	name_edit.grab_focus.call_deferred()


## Body and look choices for the model, at the preview's lower left:
## Male and Female, then a dropdown for each choice the race's model offers
## (HumanoidModel.appearance_choices: skin, hair, hair colour, beard, and the
## new races' feature and markings). Hovering an option shows it on the
## preview; picking it keeps it.
func _build_appearance() -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", roundi(2 * _ui_scale))
	var bodies := HBoxContainer.new()
	var body_group := ButtonGroup.new()
	for i in 2:
		var button := Button.new()
		button.text = ["Male", "Female"][i]
		button.toggle_mode = true
		button.button_group = body_group
		button.button_pressed = int(_look.body) == i
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(func() -> void:
			_look.body = i
			_look = HumanoidModel.clean_appearance(_look)
			_rebuild()
		)
		bodies.add_child(button)
	box.add_child(bodies)
	_look = HumanoidModel.clean_appearance(_look)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", roundi(4 * _ui_scale))
	grid.add_theme_constant_override("v_separation", roundi(2 * _ui_scale))
	for choice: Array in HumanoidModel.appearance_choices(HumanoidModel.model_race(_race), int(_look.body), HumanoidModel.look_race(_race)):
		grid.add_child(_label(choice[1], Color.WHITE))
		grid.add_child(_look_menu(choice[0], choice[2]))
	box.add_child(grid)
	var random := Button.new()
	random.text = "Randomize"
	random.pressed.connect(func() -> void:
		_look = HumanoidModel.random_appearance(randi())
		_rebuild()
	)
	box.add_child(random)
	_place(box, Vector2(_width() / 2 - 236, 128), Vector2(100, 80), Anchor.BOTTOM)


## A dropdown for one look choice (appearance key, [[name, swatch], ...]).
func _look_menu(key: String, options: Array) -> OptionButton:
	var menu := OptionButton.new()
	menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.fit_to_longest_item = false
	var swatch_size := maxi(roundi(8 * _ui_scale), 8)
	for option: Array in options:
		if option[1] is Color:
			var image := Image.create(swatch_size, swatch_size, false, Image.FORMAT_RGBA8)
			image.fill(option[1])
			menu.add_icon_item(ImageTexture.create_from_image(image), option[0])
		else:
			menu.add_item(option[0])
	menu.select(clampi(int(_look.get(key, 0)), 0, options.size() - 1))
	menu.item_selected.connect(func(index: int) -> void:
		_look[key] = index
		_preview_look(_look)
	)
	# While the list is open, the option under the mouse is shown on the
	# preview; closing it shows what's picked again.
	var popup := menu.get_popup()
	var shown := [-1]
	var follow := func() -> void:
		var hovered := popup.get_focused_item()
		if hovered >= 0 and hovered != shown[0]:
			shown[0] = hovered
			var look := _look.duplicate()
			look[key] = hovered
			_preview_look(look)
	popup.about_to_popup.connect(func() -> void:
		shown[0] = -1
		if not get_tree().process_frame.is_connected(follow):
			get_tree().process_frame.connect(follow)
	)
	popup.popup_hide.connect(func() -> void:
		if get_tree().process_frame.is_connected(follow):
			get_tree().process_frame.disconnect(follow)
		_preview_look(_look)
	)
	menu.tree_exiting.connect(func() -> void:
		if get_tree().process_frame.is_connected(follow):
			get_tree().process_frame.disconnect(follow)
	)
	return menu


func _preview_look(look: Dictionary) -> void:
	_layer.get_node("Preview").show_race(_race, look, CharacterPreview.kit_equipment(_race, _class))


func _first_allowed_class() -> ClassicData.CharClass:
	for char_class: ClassicData.CharClass in ClassicData.CLASS_NAMES:
		if ClassicData.is_playable(_race, char_class):
			return char_class
	return ClassicData.CharClass.SPELLSWORD


func _random_name() -> String:
	for attempt in 20:
		var name: String = NAME_STARTS.pick_random() + NAME_ENDS.pick_random()
		if GameState.check_name(name).is_empty():
			return name
	return ""


func _accept_create() -> void:
	if _modal:
		return
	var look := _look if HumanoidModel.model_race(_race) != "" else {}
	var error := GameState.create_character(_new_name, _race, _class, look)
	if not error.is_empty():
		_show_modal(error, ["OK"])
		return
	_load_characters(GameState.char_name)
	_show_screen(Screen.SELECT)


# Building blocks.

func _settings_path() -> String:
	return GameState.profile_dir.path_join("settings.cfg")


func _width() -> float:
	return get_viewport_rect().size.x / _ui_scale


## Screens are laid out 270 units tall. At a smaller UI Scale there's more
## height than that: this much more.
func _extra_height() -> float:
	return maxf(get_viewport_rect().size.y / _ui_scale - 270.0, 0.0)


## Places a control at a position and size in layout units. `anchor` says
## where it goes when the screen is taller than 270 units: TOP stays put,
## BOTTOM keeps its distance from the bottom, CENTER moves halfway, and
## STRETCH stays at the top and grows to take the extra height.
func _place(control: Control, at: Vector2, size_units: Vector2, anchor := Anchor.TOP) -> void:
	var extra := _extra_height()
	match anchor:
		Anchor.BOTTOM:
			at.y += extra
		Anchor.CENTER:
			at.y += extra / 2.0
		Anchor.STRETCH:
			size_units.y += extra
	control.position = at * _ui_scale
	control.size = size_units * _ui_scale
	_layer.add_child(control)


## The character model, from under the name at the top down to `bottom` (in
## layout units, kept at that distance from the bottom of the screen), so the
## feet stand just above the buttons there.
func _add_preview(bottom: float) -> void:
	var preview := CharacterPreview.new()
	preview.name = "Preview"
	var top := 48.0
	var height := bottom + _extra_height() - top
	_place(preview, Vector2(_width() / 2 - height * 0.45, top), Vector2(height * 0.9, height))


func _label(text: String, color: Color, font_size := FONT_SIZE) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", roundi(font_size * _ui_scale))
	return label


func _panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(PANEL_COLOR, BORDER_COLOR, 4))
	return panel


func _box(fill: Color, border: Color, margin: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(maxi(roundi(_ui_scale / 2), 1))
	style.set_content_margin_all(margin * _ui_scale)
	style.set_corner_radius_all(roundi(_ui_scale))
	return style


func _make_theme() -> Theme:
	var made := Theme.new()
	made.default_font_size = roundi(FONT_SIZE * _ui_scale)
	made.set_stylebox("normal", "Button", _box(UiStyle.BUTTON, UiStyle.GOLD, 2))
	made.set_stylebox("hover", "Button", _box(UiStyle.BUTTON_HOVER, UiStyle.GOLD_BRIGHT, 2))
	made.set_stylebox("pressed", "Button", _box(UiStyle.BUTTON_PRESSED, UiStyle.GOLD, 2))
	made.set_stylebox("disabled", "Button", _box(Color(0.15, 0.13, 0.13), Color(0.35, 0.35, 0.35), 2))
	made.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	made.set_color("font_color", "Button", GOLD)
	made.set_color("font_hover_color", "Button", Color.WHITE)
	made.set_color("font_pressed_color", "Button", Color.WHITE)
	made.set_color("font_hover_pressed_color", "Button", Color.WHITE)
	made.set_color("font_disabled_color", "Button", Color(0.45, 0.45, 0.45))
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		made.set_stylebox(state, "CheckBox", StyleBoxEmpty.new())
	made.set_stylebox("normal", "LineEdit", _box(Color(0, 0, 0, 0.75), BORDER_COLOR, 3))
	made.set_stylebox("focus", "LineEdit", _box(Color(0, 0, 0, 0.75), GOLD, 3))
	return made


## A centered message box with buttons; every button closes it.
## Its "box" meta is the VBox to add to, "buttons" the buttons in order.
func _show_modal(text: String, buttons: Array) -> void:
	_close_modal()
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.5)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(shade)
	var panel := _panel()
	panel.custom_minimum_size = Vector2(160, 0) * _ui_scale
	shade.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", roundi(4 * _ui_scale))
	panel.add_child(box)
	var message := _label(text, Color.WHITE)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.custom_minimum_size.x = 150 * _ui_scale
	box.add_child(message)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(row)
	var made: Array[Button] = []
	for text_on_button: String in buttons:
		var button := Button.new()
		button.text = text_on_button
		button.custom_minimum_size.x = 50 * _ui_scale
		button.pressed.connect(_close_modal)
		row.add_child(button)
		made.append(button)
	if not made.is_empty():
		made[0].grab_focus.call_deferred()
	shade.set_meta("box", box)
	shade.set_meta("buttons", made)
	_modal = shade
	# Center once the panel knows its size.
	var center := func() -> void:
		panel.position = (get_viewport_rect().size - panel.size) / 2
	panel.resized.connect(center)
	center.call_deferred()


## The Credits window: everything made by others that the game uses, from
## `data/credits.json`, then Godot's own licence, which it must show.
func _show_credits() -> void:
	_show_modal("Credits", ["Close"])
	var box: VBoxContainer = _modal.get_meta("box")
	var heading: Label = box.get_child(0)
	heading.add_theme_color_override("font_color", GOLD)
	heading.add_theme_font_override("font", UiStyle.title_font())
	heading.add_theme_font_size_override("font_size", roundi(14 * _ui_scale))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(CREDITS_WIDTH, CREDITS_HEIGHT) * _ui_scale
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	box.move_child(scroll, 1)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", roundi(2 * _ui_scale))
	scroll.add_child(list)
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/credits.json"))
	var sections: Array = data.get("sections", []) if data is Dictionary else []
	for section: Dictionary in sections:
		var title := _label(section.get("title", ""), GOLD, 10)
		title.add_theme_font_override("font", UiStyle.title_font())
		list.add_child(title)
		for entry: Dictionary in section.get("entries", []):
			var lines: Array[String] = [entry.get("what", "")]
			var by: String = entry.get("who", "")
			if by != "":
				lines.append("by " + by)
			var small := ", ".join(PackedStringArray([entry.get("licence", ""), entry.get("where", "")].filter(func(part: String) -> bool: return part != "")))
			_credit_line(list, lines[0], Color.WHITE, FONT_SIZE)
			if lines.size() > 1:
				_credit_line(list, lines[1], Color(0.8, 0.8, 0.82), FONT_SIZE - 1)
			if small != "":
				_credit_line(list, small, Color(0.6, 0.6, 0.65), FONT_SIZE - 1)
		list.add_child(Control.new())
	var licence := _label("Godot Engine licence", GOLD, 10)
	licence.add_theme_font_override("font", UiStyle.title_font())
	list.add_child(licence)
	# Its paragraphs, not its fixed line breaks.
	var text := Engine.get_license_text().strip_edges().replace("\n\n", "\u2029").replace("\n", " ").replace("\u2029", "\n\n")
	_credit_line(list, text, Color(0.6, 0.6, 0.65), FONT_SIZE - 1)


func _credit_line(list: Control, text: String, color: Color, font_size: int) -> void:
	var line := _label(text, color, font_size)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size.x = (CREDITS_WIDTH - 10) * _ui_scale
	list.add_child(line)


# Updates.

func _start_update_check() -> void:
	_updater = Updater.new()
	add_child(_updater)
	_updater.found.connect(_on_update_found)
	_updater.progress.connect(_on_update_progress)
	_updater.failed.connect(_on_update_failed)
	_updater.ready_to_restart.connect(_on_update_ready)
	_updater.check()


## A newer release: asks, once the screen is free of other dialogs, unless the player skipped this version.
func _on_update_found(version: String, size: int) -> void:
	if _settings.get_value("update", "skipped", "") == version:
		return
	while _modal != null or _entering:
		if _entering:
			return
		await get_tree().create_timer(0.5).timeout
	_update_dialog = _show_update_prompt.bind(version, size)
	_update_dialog.call()
	if Updater.auto_accept():
		_accept_update.call_deferred(version)


func _show_update_prompt(version: String, size: int) -> void:
	var installs := _updater.can_install()
	var text := "Version %s is available (you have %s)." % [version, Updater.current_version()]
	if installs:
		text += "
Download and install it now?" + (" (%d MB)" % roundi(size / 1048576.0) if size > 0 else "")
	else:
		text += "
Open the download page?"
	_show_modal(text, ["Update" if installs else "Download Page", "Later", "Skip This Version"])
	var buttons: Array = _modal.get_meta("buttons")
	buttons[0].pressed.connect(_accept_update.bind(version))
	buttons[1].pressed.connect(func() -> void: _update_dialog = Callable())
	buttons[2].pressed.connect(func() -> void:
		_update_dialog = Callable()
		_settings.set_value("update", "skipped", version)
		_settings.save(_settings_path())
	)
	buttons[2].custom_minimum_size.x = 70 * _ui_scale


func _accept_update(version: String) -> void:
	if not _updater.can_install():
		_update_dialog = Callable()
		_updater.open_page()
		return
	_update_dialog = _show_update_download.bind(version)
	_update_dialog.call()
	_updater.download()


func _show_update_download(version: String) -> void:
	_show_modal("Downloading version %s..." % version, ["Cancel"])
	_modal.set_meta("version", version)
	_modal.get_meta("buttons")[0].pressed.connect(func() -> void:
		_update_dialog = Callable()
		_updater.cancel()
	)


func _on_update_progress(fraction: float) -> void:
	if _modal and _modal.has_meta("version"):
		var message: Label = _modal.get_meta("box").get_child(0)
		message.text = "Downloading version %s... %d%%" % [_modal.get_meta("version"), roundi(fraction * 100.0)]


func _on_update_failed(message: String) -> void:
	_update_dialog = Callable()
	_show_modal(message + "
Open the download page instead?", ["Download Page", "Close"])
	_modal.get_meta("buttons")[0].pressed.connect(_updater.open_page)


## The new files wait for the game to close: the install script copies them
## in and starts the game again.
func _on_update_ready() -> void:
	_update_dialog = Callable()
	_show_modal("Installing the update. The game will start again in a moment.", [])
	await get_tree().create_timer(1.0).timeout
	get_tree().quit()


func _close_modal() -> void:
	if _modal:
		_modal.queue_free()
		_modal = null


func _add_options_button(at: Vector2) -> void:
	var options := Button.new()
	options.text = "Options"
	options.pressed.connect(func() -> void:
		# Out of the text fields, so typing doesn't go into them behind the menu.
		get_viewport().gui_release_focus()
		_options_menu.toggle()
	)
	_place(options, at, Vector2(50, 14), Anchor.BOTTOM)


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed:
		return
	if _options_menu.visible:
		# Esc backs out of the options; other keys wait until it's closed.
		if event.keycode == KEY_ESCAPE:
			_options_menu.toggle()
		get_viewport().set_input_as_handled()
		return
	if _modal:
		if event.keycode == KEY_ESCAPE:
			_close_modal()
		return
	match _screen:
		Screen.SELECT:
			if event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
				_enter_world()
			elif event.keycode in [KEY_UP, KEY_DOWN] and not _characters.is_empty():
				_selected = wrapi(_selected + (1 if event.keycode == KEY_DOWN else -1), 0, _characters.size())
				_rebuild()
		Screen.CREATE:
			if event.keycode == KEY_ESCAPE:
				_load_characters()
				_show_screen(Screen.SELECT)
