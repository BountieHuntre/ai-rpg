class_name RemoteControl
extends Node
## A game kept open and steered from outside, for testing (developer runs
## only): started with `-- --control=<folder>`, it reads commands written to
## `<folder>/in.txt` (a line each, appended; each run once, in order) and
## writes what they did to `<folder>/out.txt` and pictures beside them. Any
## line it doesn't know goes to the dev console (`DevConsole.run`).
##
## Commands: `wait <frames>`; `hold <key> <frames>` (W, A, S, D, Q, E,
## Space... held down, as the player's own keys); `key <key>` (pressed once);
## `face <degrees>`; `at <x> <y> <z>`; `to <x> <z>` (on the ground there);
## `pos`; `cam <yaw> <pitch> [back] [up]` (a fixed camera behind the player),
## `cam free` (the game's own again); `shot <name> [ui]` (`<name>.png`, the
## game view, or the whole window with `ui`); `hear <frames>` (the sounds
## played meanwhile); `size <width> <height>`; `quit`.

## How often the command file is looked at, in seconds.
static var CHECK_EVERY := 0.2

var _main: Node
var _folder := ""
var _read := 0
var _busy := false
var _check_left := 0.0


## The folder from `--control=`, or "" when there's none (and always in
## release builds).
static func folder_asked() -> String:
	if not Settings.developer_tools():
		return ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--control="):
			return arg.trim_prefix("--control=")
	return ""


func _init(main: Node, folder: String) -> void:
	_main = main
	_folder = folder
	name = "RemoteControl"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(_folder)
	# Commands written before the game began are run too; a fresh file is
	# started so old ones aren't run again.
	var input := _folder.path_join("in.txt")
	if not FileAccess.file_exists(input):
		FileAccess.open(input, FileAccess.WRITE).close()
	_say("ready (pid %d)" % OS.get_process_id())


func _process(delta: float) -> void:
	_check_left -= delta
	if _busy or _check_left > 0.0:
		return
	_check_left = CHECK_EVERY
	var file := FileAccess.open(_folder.path_join("in.txt"), FileAccess.READ)
	if file == null or file.get_length() <= _read:
		return
	file.seek(_read)
	var text := file.get_buffer(file.get_length() - _read).get_string_from_utf8()
	# Only whole lines: the last may still be being written.
	var end := text.rfind("\n")
	if end < 0:
		return
	_read += text.substr(0, end + 1).to_utf8_buffer().size()
	_run_all(text.substr(0, end).split("\n", false))


func _run_all(lines: PackedStringArray) -> void:
	_busy = true
	for line in lines:
		line = line.strip_edges()
		if line != "":
			await _run(line)
	_busy = false


func _run(line: String) -> void:
	var words := line.split(" ", false)
	var player: Node3D = _main.get("_player")
	match words[0]:
		"wait":
			await _frames(int(words[1]))
			_say("> %s" % line)
		"hold":
			var key := _key(words[1])
			_press(key, true)
			await _frames(int(words[2]) if words.size() > 2 else 30)
			_press(key, false)
			_say("> %s: at %s" % [line, _where(player)])
		"key":
			var key := _key(words[1])
			_press(key, true)
			await _frames(2)
			_press(key, false)
			_say("> %s" % line)
		"face":
			player.set("facing", deg_to_rad(float(words[1])))
			await _frames(2)
			_say("> %s" % line)
		"at":
			player.global_position = Vector3(float(words[1]), float(words[2]), float(words[3]))
			player.reset_physics_interpolation()
			await _frames(30)
			_say("> %s: at %s" % [line, _where(player)])
		"to":
			var x := float(words[1])
			var z := float(words[2])
			player.global_position = Vector3(x, (_main.get("_world") as World).height_at(x, z) + 0.2, z)
			player.reset_physics_interpolation()
			await _frames(30)
			_say("> %s: at %s" % [line, _where(player)])
		"pos":
			_say("> pos %s facing %.0f" % [_where(player), rad_to_deg(float(player.get("facing")))])
		"cam":
			_camera(words)
			await _frames(5)
			_say("> %s" % line)
		"shot":
			await RenderingServer.frame_post_draw
			var whole := words.size() > 2 and words[2] == "ui"
			var view: Viewport = get_viewport() if whole else (_main.get("_camera") as Camera3D).get_viewport()
			var path := _folder.path_join(words[1] + ".png")
			view.get_texture().get_image().save_png(path)
			_say("> %s: %s" % [line, ProjectSettings.globalize_path(path)])
		"hear":
			var heard: Dictionary = {}
			for i in int(words[1]):
				await get_tree().process_frame
				for sound: Node in Sfx.get_children() + Sfx._players_3d:
					if (sound is AudioStreamPlayer or sound is AudioStreamPlayer3D) and sound.get("playing") and sound.get("stream"):
						heard[(sound.get("stream") as AudioStream).resource_path.get_file()] = true
			_say("> %s: %s" % [line, ", ".join(PackedStringArray(heard.keys()))])
		"size":
			get_window().size = Vector2i(int(words[1]), int(words[2]))
			await _frames(5)
			_say("> %s" % line)
		"quit":
			_say("> quit")
			get_tree().quit()
		_:
			var console: DevConsole = _main.get("_console")
			_say("> %s: %s" % [line, console.run(line).strip_edges()])


func _camera(words: PackedStringArray) -> void:
	var camera: Camera3D = _main.get("_camera")
	var free := words.size() > 1 and words[1] == "free"
	camera.set_process(free)
	camera.set_physics_process(free)
	if free:
		return
	var player: Node3D = _main.get("_player")
	var yaw := deg_to_rad(float(words[1]))
	var back := float(words[3]) if words.size() > 3 else 7.0
	var up := float(words[4]) if words.size() > 4 else 2.6
	camera.global_position = player.global_position + Basis(Vector3.UP, yaw) * Vector3(0, up, back)
	camera.global_rotation = Vector3(deg_to_rad(float(words[2])), yaw, 0)
	camera.reset_physics_interpolation()


## A key by name: a letter, a digit, or Godot's name for it (Space, Escape,
## Tab, F1...).
func _key(text: String) -> Key:
	var key := OS.find_keycode_from_string(text)
	return key if key != KEY_NONE else KEY_W


## Pressed or let go as the keyboard would, so the game's own bindings
## (`Settings.held`, which reads physical keys) take it.
func _press(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = down
	Input.parse_input_event(event)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _where(node: Node3D) -> String:
	var at := node.global_position
	return "(%.1f, %.1f, %.1f)" % [at.x, at.y, at.z]


func _say(text: String) -> void:
	var path := _folder.path_join("out.txt")
	var file := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	file.seek_end()
	file.store_line(text)
	file.close()
