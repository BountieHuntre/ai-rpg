class_name RemoteControl
extends Node
## A game kept open and steered from outside, for testing (developer runs
## only): started with `-- --control=<folder>`, it reads commands written to
## `<folder>/in.txt` (a line each, appended; each run once, in order) and
## writes what they did to `<folder>/out.txt` and pictures beside them. Any
## line it doesn't know goes to the dev console (`DevConsole.run`).
##
## Test games start with no bots (`BotManager.test_bot_count`, `test_party`);
## `testbots <count> [party]` brings some in.
##
## Commands: `wait <frames>`; `sleep <seconds>` (game time); `hold <key> <frames>` (W, A, S, D, Q, E,
## Space... held down, as the player's own keys); `key <key>` (pressed once);
## `face <degrees>`; `target [name]` (the nearest living enemy, or the one of that node
## name); `close [yards]`
## (beside the target, facing it); `immortal` (the target is healed before it can die);
## `status`; `at <x> <y> <z>`; `to <x> <z>` (on the ground there);
## `pos`; `cam <yaw> <pitch> [back] [up]` (a fixed camera behind the player),
## `cam free` (the game's own again); `shot <name> [ui]` (`<name>.png`, the
## game view, or the whole window with `ui`); `hear <frames>` (the sounds
## played meanwhile); `size <width> <height>`; `castall` (every spell known
## cast in turn, `_cast_all`); `expr <expression>`; `reloadscripts` (scripts changed
## on disk reloaded in place, `_reload_scripts`); `quit`.

## How often the command file is looked at, in seconds.
static var CHECK_EVERY := 0.2

var _main: Node
var _folder := ""
var _read := 0
var _busy := false
var _check_left := 0.0
var _reload_self := false
## What landed on the `immortal` target: hits, their damage, and misses.
var _fight := {"hits": 0, "damage": 0, "missed": 0}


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
	# No bots, the party's either, until a test asks for them (`testbots`).
	BotManager.test_bot_count = 0
	BotManager.test_party = false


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
	if _reload_self:
		_reload_self = false
		# By the engine on the next frame, so none of this script's code is
		# running then.
		var script := get_script() as GDScript
		script.source_code = FileAccess.get_file_as_string(script.resource_path)
		get_tree().process_frame.connect(Callable(script, "reload").bind(true), CONNECT_ONE_SHOT)


func _run(line: String) -> void:
	var words := line.split(" ", false)
	var player: Node3D = _main.get("_player")
	match words[0]:
		"wait":
			await _frames(int(words[1]))
			_say("> %s" % line)
		"sleep":
			# Seconds of game time, the same with or without a window (headless
			# games run many more frames a second).
			await get_tree().create_timer(float(words[1]), false).timeout
			_say("> %s" % line)
		"hold":
			var key := _key(words[1])
			_press(key, true)
			# "<n>s" holds it n seconds of game time (frames fly by headless).
			if words.size() > 2 and words[2].ends_with("s"):
				await get_tree().create_timer(float(words[2].trim_suffix("s")), false).timeout
			else:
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
		"reloadscripts":
			var result := _reload_scripts()
			_say("> reloadscripts: %s" % result)
			Chat.system("Scripts reloaded: %s." % result if result != "nothing changed" else "Scripts reloaded: nothing changed.")
		"testbots":
			# `testbots <count> [party]`: random bots, and the saved party.
			BotManager.test_bot_count = int(words[1]) if words.size() > 1 else 0
			BotManager.test_party = words.size() > 2 and words[2] == "party"
			(_main.get("_bots") as BotManager).sync()
			await _frames(5)
			_say("> %s: %d bots" % [line, get_tree().get_nodes_in_group("bots").size()])
		"target":
			var nearest: Node3D = null
			for enemy: Node3D in get_tree().get_nodes_in_group("enemies"):
				var alive: bool = enemy.get("combatant") != null and enemy.combatant.is_alive()
				if words.size() > 1 and enemy.name != words[1]:
					continue
				if alive and (nearest == null or enemy.global_position.distance_to(player.global_position) < nearest.global_position.distance_to(player.global_position)):
					nearest = enemy
			if nearest:
				player.targeting.set_target(nearest)
			_say("> %s: %s" % [line, nearest.name if nearest else "none"])
		"immortal":
			# It takes damage as ever, and is healed to full before it can die,
			# so a fight goes on as long as a test needs; `status` counts it.
			var foe: Combatant = player.enemy_target()
			if foe:
				foe.took_damage.connect(func(amount: int, _source: Combatant, _crit: bool) -> void:
					_fight["hits"] += 1
					_fight["damage"] += amount
					if foe.health < foe.max_health * 0.3:
						foe.health = foe.max_health)
				foe.avoided.connect(func(_text: String, _source: Combatant) -> void: _fight["missed"] += 1)
			_say("> immortal: %s" % (foe.get_parent().name if foe else "no target"))
		"status":
			var you: Combatant = player.combatant
			var foe: Combatant = player.enemy_target()
			var foe_text := "no target"
			if foe:
				foe_text = "target %s (%s) %d/%d" % [foe.display_name, foe.get_parent().name, foe.health, foe.max_health]
			_say("> status: you %d/%d at %s, %s; on it %d hits for %d, %d missed" % [you.health, you.max_health, _where(player), foe_text, _fight["hits"], _fight["damage"], _fight["missed"]])
		"expr":
			_say("> %s: %s" % [line, _evaluate(line.substr(5))])
		"close":
			# Beside the target (`close [yards]`, 2 by default), facing it.
			var foe: Combatant = player.call("enemy_target")
			if foe == null:
				player.call("friendly_target")
			var other: Node3D = foe.body if foe else null
			if other == null:
				_say("> %s: no target" % line)
				return
			var gap := float(words[1]) if words.size() > 1 else 2.0
			var away := player.global_position - other.global_position
			away.y = 0.0
			away = away.normalized() if away.length() > 0.01 else Vector3.BACK
			var spot := other.global_position + away * gap
			spot.y = (_main.get("_world") as World).height_at(spot.x, spot.z) + 0.2
			player.global_position = spot
			player.reset_physics_interpolation()
			var to_it := other.global_position - spot
			player.set("facing", atan2(-to_it.x, -to_it.z))
			await _frames(10)
			_say("> %s: %.1f yards from %s" % [line, player.global_position.distance_to(other.global_position), foe.display_name])
		"castall":
			_say("> castall: %s" % await _cast_all(player))
		"quit":
			_say("> quit")
			get_tree().quit()
		_:
			var console: DevConsole = _main.get("_console")
			_say("> %s: %s" % [line, console.run(line).strip_edges()])


## When each script was last changed, as of the last look (`_reload_scripts`).
var _script_times: Dictionary[String, int] = {}


## Reloads every script changed on disk since the last look (or since the
## game began), keeping the state of what runs them: functions change at once;
## new member variables start at their defaults; `_ready` doesn't run again,
## and scenes and data files aren't read again. Returns what was reloaded.
func _reload_scripts() -> String:
	var began := Time.get_ticks_usec()
	var done: PackedStringArray = []
	var failed: PackedStringArray = []
	for path in _scripts_in("res://"):
		var changed := FileAccess.get_modified_time(path)
		var known: int = _script_times.get(path, -1)
		_script_times[path] = changed
		if known == changed or (known == -1 and changed <= _started):
			continue
		if not ResourceLoader.has_cached(path):
			continue
		var source := FileAccess.get_file_as_string(path)
		# This script is running the command, and reloading it under itself
		# crashes the game: it's reloaded once its commands are done
		# (`_reload_self`).
		if path == (get_script() as Script).resource_path:
			_reload_self = true
			done.append(path.get_file())
			continue
		var script := load(path) as GDScript
		var before := script.source_code
		script.source_code = source
		if script.reload(true) == OK:
			done.append(path.get_file())
			continue
		# A script that doesn't compile is left empty in the running game, so
		# the code it had is put back.
		script.source_code = before
		script.reload(true)
		failed.append(path.get_file() + " (doesn't compile)")
	var text := ", ".join(done) if not done.is_empty() else "nothing changed"
	if done.size() > 8:
		text = "%d scripts" % done.size()
	text += " (%.0f ms)" % ((Time.get_ticks_usec() - began) / 1000.0)
	if not failed.is_empty():
		text += "; not reloaded: " + ", ".join(failed)
	return text


## When the game began, by the clock files are dated with.
var _started := int(Time.get_unix_time_from_system())


func _scripts_in(folder: String) -> PackedStringArray:
	var found: PackedStringArray = []
	for sub in DirAccess.get_directories_at(folder):
		if sub.begins_with(".") or sub in ["addons", "build", "art", "tools", "mods_examples", "launcher"]:
			continue
		found.append_array(_scripts_in(folder.path_join(sub)))
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			found.append(folder.path_join(file))
	return found


## An expression worked out in the game (Godot's `Expression`), with `main`,
## `player` and `world` to start from, `cls(name)` for a class or autoload and
## `load_script(path)` for a script.
func _evaluate(text: String) -> String:
	var expression := Expression.new()
	if expression.parse(text, ["main", "player", "world"]) != OK:
		return "error: " + expression.get_error_text()
	var value: Variant = expression.execute([_main, _main.get("_player"), _main.get("_world")], self)
	if expression.has_execute_failed():
		return "error: " + expression.get_error_text()
	# Objects by name only: writing one out in full walks everything it holds.
	if value is Node:
		return "%s (%s)" % [value.name, (value as Node).get_path()] if (value as Node).is_inside_tree() else str(value)
	if value is Object:
		return str(value)
	if value is Array or value is Dictionary:
		return str(value).left(2000)
	return var_to_str(value)


## A script by path for `expr` (`load_script("C:/probe.gd").run(world)`), for
## probes whose loops an expression can't hold.
func load_script(path: String) -> Object:
	return load(path)


## A class by name for `expr` (`cls("Sfx").VOLUME_DB`): an autoload's node,
## else the named class's script, whose static variables it reads.
func cls(class_name_wanted: String) -> Object:
	var node := get_tree().root.get_node_or_null(class_name_wanted)
	if node:
		return node
	for entry in ProjectSettings.get_global_class_list():
		if entry["class"] == class_name_wanted:
			return load(entry["path"])
	return null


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


## Most seconds `castall` waits for one spell's cast or channel to end.
static var CAST_ALL_WAIT := 15.0


## Casts each spell the player knows (its highest rank; not passives, hidden
## spells, professions, weapon skills or Attack and Shoot), with full health
## and mana and no cooldowns before each, at the target for harmful ones and
## where the target stands for ground-targeted ones, facing it, waiting for
## each to finish. Says how many were cast and which were refused, with why.
func _cast_all(player: Node3D) -> String:
	var caster: SpellCaster = player.get_node("SpellCaster")
	var profile: CharacterProfile = player.get("profile")
	var me: Combatant = player.get("combatant")
	var refused: Array[String] = []
	var reason := [""]
	var on_failed := func(message: String) -> void: reason[0] = message
	caster.failed.connect(on_failed)
	var done := {}
	var cast := 0
	for id: int in profile.known_spells.duplicate():
		var spell := SpellDB.get_spell(id)
		if spell.is_empty() or SpellDB.is_passive(spell) or SpellDB.is_hidden(spell) or SpellDB.is_weapon_skill(id):
			continue
		if id in [SpellDB.ATTACK, SpellDB.SHOOT, RangedAbilities.AUTO_SHOT] or Professions.profession_of_spell(id) != "":
			continue
		var spell_name := str(spell.get("SpellName", spell.get("name", id)))
		var best := profile.best_rank(spell_name)
		if (best != 0 and best != id) or done.has(spell_name):
			continue
		done[spell_name] = true
		me.health = me.max_health
		if me.has_mana():
			me.mana = me.max_mana
		caster._cooldowns.clear()
		caster._gcd_left = 0.0
		reason[0] = ""
		var foe: Combatant = player.call("enemy_target")
		if foe:
			var to_it := foe.body.global_position - player.global_position
			player.set("facing", atan2(-to_it.x, -to_it.z))
			await _frames(1)
		if SpellDB.is_ground_targeted(spell) and foe:
			caster.cast_at(id, foe.body.global_position)
		else:
			caster.cast(id)
		await _frames(2)
		var waited := 0.0
		while (not caster.casting.is_empty() or caster.channeling) and waited < CAST_ALL_WAIT:
			await get_tree().process_frame
			waited += get_process_delta_time()
		if reason[0] != "":
			refused.append("%s (%s)" % [spell_name, reason[0]])
		else:
			cast += 1
	caster.failed.disconnect(on_failed)
	return "%d cast, %d refused%s" % [cast, refused.size(), (": " + "; ".join(refused)) if not refused.is_empty() else ""]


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
