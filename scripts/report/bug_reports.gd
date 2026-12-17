class_name BugReports
extends RefCounted
## Bug reports from the game (concept: docs/concepts/systems/bug_report.md).
## A report is the player's words with what's needed to act on it (version,
## mods, PC, character, zone and position, the log's tail, a screenshot),
## sent as JSON to the relay (tools/bug_relay/), which files it as a GitHub
## issue and posts it to the Discord server's #bug-reports. Nothing personal
## goes: not the character's name, the save, chat, or the Windows user name
## (taken out of the log). Playing never needs a connection: a report that
## can't go is kept in <profile>/bug_reports/pending/ and tried again on the
## next start (`send_pending`). Developer runs send nothing unless started
## with `--send-bug-reports` (or `--bug-relay=<url>`), writing the report
## to the pending folder's neighbour `dev/` instead.

## Where reports go: the relay's address, set for release builds. Overridden
## by `--bug-relay=<url>` or the AI_RPG_BUG_RELAY environment variable.
static var RELAY_URL := "https://ai-rpg-bug-relay.ai-rpg-bug-relay.workers.dev"
## Lines of the game's log sent with a report.
static var LOG_LINES := 200
## The widest screenshot sent, in pixels (wider ones are scaled down).
static var SCREENSHOT_WIDTH := 1280
## Seconds between two reports.
static var SECONDS_BETWEEN := 60.0
## Reports a day at most.
static var MOST_A_DAY := 10
## Days a report waits to be sent before it's dropped.
static var KEEP_PENDING_DAYS := 7.0
## Seconds a send may take before it counts as failed.
static var SEND_TIMEOUT := 20.0

const CATEGORIES := ["Gameplay", "Quests", "Classes and Spells", "Graphics",
	"Performance", "Interface", "Crash or Freeze", "Other"]

static var _pending_tried := false


## The relay's address, "" when there's none.
static func relay_url() -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--bug-relay="):
			return arg.trim_prefix("--bug-relay=")
	var env := OS.get_environment("AI_RPG_BUG_RELAY")
	return env if env != "" else RELAY_URL


## Whether this run sends reports: release builds do; developer runs only
## when asked to, so testing never fills the channel.
static func sends() -> bool:
	if relay_url() == "":
		return false
	if not Settings.developer_tools():
		return true
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--send-bug-reports" or arg.begins_with("--bug-relay="):
			return true
	return false


## What a report says about the game and the PC (never the player).
## `context` is what the caller knows of the character (race, class, level,
## zone, position...), from main.gd's `report_context`.
static func details(context: Dictionary) -> Dictionary:
	var out := {
		"version": str(ProjectSettings.get_setting("application/config/version", "")),
		"build": "development" if Settings.developer_tools() else "release",
		"mods": Mods.mods.map(func(mod: Dictionary) -> String: return "%s %s" % [mod.name, mod.version]),
		"os": "%s %s" % [OS.get_name(), OS.get_version()],
		"cpu": OS.get_processor_name(),
		"gpu": "%s (%s)" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor()],
		"driver": " ".join(OS.get_video_adapter_driver_info()),
		"renderer": RenderingServer.get_current_rendering_method(),
		"window": "%dx%d" % [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y],
		"fps": Engine.get_frames_per_second(),
	}
	var options := {}
	for key: String in Settings.WORLD_OPTIONS:
		options[key] = Settings.get_value(key)
	out["options"] = options
	out.merge(context)
	return out


## The last LOG_LINES lines of the game's log, with the Windows user name
## and the character's name taken out.
static func log_tail(character_name := "") -> String:
	var path := str(ProjectSettings.get_setting("debug/file_logging/log_path", "user://logs/godot.log"))
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var lines := file.get_as_text().split("\n")
	var tail := "\n".join(lines.slice(maxi(lines.size() - LOG_LINES, 0)))
	return scrub(tail, character_name)


## What a character's name is shown as in the screenshot.
static var NAME_MASK := "***"


## Swaps the characters' names for NAME_MASK in every label, button,
## nameplate and chat line under root, for the frame the screenshot is taken;
## the callable it returns puts them back.
static func hide_names(root: Node, names: Array) -> Callable:
	var hidden: Array[String] = []
	for one in names:
		if str(one).length() >= 2 and not str(one) in hidden:
			hidden.append(str(one))
	if hidden.is_empty():
		return func() -> void: pass
	var masked: Array = []
	var chats: Array[Node] = []
	_mask_under(root, hidden, masked, chats)
	var chat := root.get_node_or_null("/root/Chat")
	if chat:
		chat.hidden_names = hidden
	for frame in chats:
		frame.redraw()
	return func() -> void:
		for pair in masked:
			if is_instance_valid(pair[0]):
				pair[0].text = pair[1]
		if chat:
			chat.hidden_names.clear()
		for frame in chats:
			if is_instance_valid(frame):
				frame.redraw()


static func _mask_under(node: Node, names: Array[String], masked: Array, chats: Array[Node]) -> void:
	if node is ChatFrame:
		chats.append(node)
	elif node is Label or node is Label3D or node is Button:
		var text: String = node.text
		var changed := text
		for one in names:
			changed = changed.replace(one, NAME_MASK)
		if changed != text:
			masked.append([node, text])
			node.text = changed
	for child in node.get_children():
		_mask_under(child, names, masked, chats)


## Text with the Windows user name and the character's name replaced.
static func scrub(text: String, character_name := "") -> String:
	var user := OS.get_environment("USERNAME")
	if user.length() >= 2:
		text = text.replace(user, "<user>")
	var home := OS.get_environment("USERPROFILE")
	if home != "":
		text = text.replace(home, "<home>").replace(home.replace("\\", "/"), "<home>")
	if character_name.length() >= 2:
		text = text.replace(character_name, "<character>")
	return text


## A screenshot as PNG bytes, scaled to at most SCREENSHOT_WIDTH.
static func png_of(picture: Image) -> PackedByteArray:
	if picture == null or picture.is_empty():
		return PackedByteArray()
	var copy := picture.duplicate() as Image
	copy.convert(Image.FORMAT_RGB8)
	if copy.get_width() > SCREENSHOT_WIDTH:
		copy.resize(SCREENSHOT_WIDTH, roundi(copy.get_height() * float(SCREENSHOT_WIDTH) / copy.get_width()), Image.INTERPOLATE_BILINEAR)
	return copy.save_png_to_buffer()


## A report to send: the player's words and what goes with them.
static func make(category: String, title: String, text: String, context: Dictionary,
		with_log: bool, screenshot: Image, character_name := "") -> Dictionary:
	var png := png_of(screenshot)
	return {
		"game": "ai-rpg",
		"category": category,
		"title": scrub(title.strip_edges(), character_name).left(120),
		"text": scrub(text.strip_edges(), character_name).left(8000),
		"details": details(context),
		"log": log_tail(character_name) if with_log else "",
		"screenshot": Marshalls.raw_to_base64(png) if not png.is_empty() else "",
		"made": Time.get_unix_time_from_system(),
	}


## A report as plain text, for Copy Report (pasting into Discord by hand):
## everything but the screenshot, and only the log's last 30 lines.
static func as_text(report: Dictionary) -> String:
	var lines := ["**%s** [%s]" % [report.title, report.category], report.text, ""]
	var info: Dictionary = report.details
	for key: String in info:
		if key != "options":
			lines.append("%s: %s" % [key, info[key]])
	if str(report.log) != "":
		var log_lines := str(report.log).split("\n")
		lines.append("```")
		lines.append("\n".join(log_lines.slice(maxi(log_lines.size() - 30, 0))))
		lines.append("```")
	return "\n".join(lines)


## Why a report can't go now ("" if it can): the rate limits.
static func wait_reason() -> String:
	var times := _sent_times()
	var now := Time.get_unix_time_from_system()
	if not times.is_empty() and now - float(times[-1]) < SECONDS_BETWEEN:
		return "Please wait a minute before sending another report."
	if times.filter(func(t: float) -> bool: return now - t < 86400.0).size() >= MOST_A_DAY:
		return "That's the most reports for today. Thank you for all of them!"
	return ""


## Sends a report; awaits and returns { ok, number, url, saved, message }.
## A report that can't go is kept in the pending folder (saved true).
static func send(report: Dictionary) -> Dictionary:
	_note_sent()
	if not sends():
		var where := _save(report, "dev" if Settings.developer_tools() else "pending")
		if Settings.developer_tools():
			return { "ok": false, "saved": true, "message": "Development run: not sent. Written to %s" % ProjectSettings.globalize_path(where) }
		return { "ok": false, "saved": true, "message": "Reports can't be sent yet. Yours is saved and will be sent once they can." }
	var answer := await _post(report)
	if answer.ok:
		return answer
	_save(report, "pending")
	answer.saved = true
	answer.message = "Couldn't reach the server. Your report is saved and will be sent next time you play."
	return answer


## Sends the reports waiting in the pending folder, once a run, quietly;
## those older than KEEP_PENDING_DAYS are dropped.
static func send_pending() -> void:
	if _pending_tried or not sends():
		return
	_pending_tried = true
	var folder := _folder("pending")
	for file: String in DirAccess.get_files_at(folder):
		if not file.ends_with(".json"):
			continue
		var path := folder.path_join(file)
		var report: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not report is Dictionary or Time.get_unix_time_from_system() - float(report.get("made", 0)) > KEEP_PENDING_DAYS * 86400.0:
			DirAccess.remove_absolute(path)
			continue
		var answer := await _post(report)
		if not answer.ok:
			return
		DirAccess.remove_absolute(path)


static func _post(report: Dictionary) -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	var http := HTTPRequest.new()
	http.use_threads = true
	http.timeout = SEND_TIMEOUT
	tree.root.add_child(http)
	var headers := ["Content-Type: application/json", "X-Game: ai-rpg"]
	var error := http.request(relay_url(), headers, HTTPClient.METHOD_POST, JSON.stringify(report))
	if error != OK:
		http.queue_free()
		return { "ok": false }
	var result: Array = await http.request_completed
	http.queue_free()
	var code: int = result[1]
	if result[0] != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
		var said := (result[3] as PackedByteArray).get_string_from_utf8()
		return { "ok": false, "code": code, "said": said }
	var body: Variant = JSON.parse_string((result[3] as PackedByteArray).get_string_from_utf8())
	var number := int(body.get("number", 0)) if body is Dictionary else 0
	var message := "Report sent. Thank you!"
	if number > 0:
		message = "Report #%d sent. Thank you!" % number
	return { "ok": true, "number": number, "url": str(body.get("url", "")) if body is Dictionary else "", "message": message }


static func _folder(kind: String) -> String:
	var folder := GameState.profile_dir.path_join("bug_reports").path_join(kind)
	DirAccess.make_dir_recursive_absolute(folder)
	return folder


static func _save(report: Dictionary, kind: String) -> String:
	var path := _folder(kind).path_join("%d.json" % int(float(report.get("made", Time.get_unix_time_from_system())) * 1000.0))
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(report, "\t"))
	return path


static func _sent_times() -> Array:
	var path := GameState.profile_dir.path_join("bug_reports/sent.json")
	var times: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return times if times is Array else []


static func _note_sent() -> void:
	var now := Time.get_unix_time_from_system()
	var times := _sent_times().filter(func(t: float) -> bool: return now - t < 86400.0)
	times.append(now)
	_folder("")
	var file := FileAccess.open(GameState.profile_dir.path_join("bug_reports/sent.json"), FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(times))
