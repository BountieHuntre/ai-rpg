extends SceneTree
## Films the harvest scarecrow and the dust devil going through their
## animations side by side, turning slowly, with each animation's name on
## screen. Record it with Godot's movie writer:
## godot --path C:/ai-rpg --write-movie <out.avi> --fixed-fps 60 -s res://docs/concepts/creatures/dunmarch/film_creatures.gd

const FPS := 60.0
## [caption, scarecrow animations, dust devil animations, seconds]
const SHOTS := [
	["Idle", ["idle"], ["idle"], 3.0],
	["Walk", ["walk"], ["walk"], 3.0],
	["Run", ["run"], ["run"], 3.0],
	["Ready (in a fight)", ["ready"], ["ready"], 2.5],
	["Attack", ["attack_1h", "attack_1h_b", "attack_1h"], ["attack", "attack", "attack"], 3.5],
	["Hit", ["hit", "hit"], ["hit", "hit"], 2.0],
	["Death", ["death"], ["death"], 4.5],
]

var _players: Array[AnimationPlayer] = []
var _models: Array[Node3D] = []


func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.62, 0.74, 0.86)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.8, 0.8)
	e.ambient_light_energy = 0.6
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -30, 0)
	sun.shadow_enabled = true
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40, 40)
	ground.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.74, 0.66, 0.36)
	ground.material_override = mat
	world.add_child(ground)
	var HM = load("res://scenes/characters/humanoid_model.gd")
	var scarecrow = HM.new()
	scarecrow.race = "scarecrow"
	scarecrow.set_appearance({ "body": 0, "skin": 0, "hair": 0, "hair_color": 0, "face": 0 })
	var sack := Color(0.78, 0.68, 0.48)
	scarecrow.skin_override = Color(0.92, 0.56, 0.16)
	scarecrow.outfit = { HM.CHEST: sack, HM.LEGS: sack.darkened(0.1), HM.WAIST: sack.darkened(0.2),
		HM.FEET: Color(0.42, 0.3, 0.2), HM.HANDS: Color(0.35, 0.3, 0.16), HM.TRIM: Color(0.3, 0.3, 0.32),
		"hair_slot": Color(0.86, 0.73, 0.38),
		"patterns": { HM.CHEST: HM.Pattern.WEAVE, HM.LEGS: HM.Pattern.WEAVE, HM.WAIST: HM.Pattern.WEAVE,
			HM.FEET: HM.Pattern.WOOD } }
	scarecrow.position = Vector3(-1.6, 0, 0)
	world.add_child(scarecrow)
	var BM = load("res://scenes/characters/beast_model.gd")
	var devil = BM.new()
	devil.species = "dust_devil"
	devil.colors = BM.coat_colors(Color(0.9, 0.8, 0.6), "dust_devil")
	devil.position = Vector3(1.8, 0, 0)
	world.add_child(devil)
	_models = [scarecrow, devil]
	var cam := Camera3D.new()
	cam.fov = 38
	world.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.7, 7.2), Vector3(0, 1.05, 0))
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var caption := Label.new()
	caption.add_theme_font_size_override("font_size", 40)
	caption.add_theme_color_override("font_color", Color(0.15, 0.1, 0.05))
	caption.position = Vector2(40, 24)
	layer.add_child(caption)
	for name in ["Harvest scarecrow", "Dust devil"]:
		var tag := Label.new()
		tag.text = name
		tag.add_theme_font_size_override("font_size", 26)
		tag.add_theme_color_override("font_color", Color(0.2, 0.14, 0.08))
		tag.position = Vector2(330 if name.begins_with("H") else 880, 660)
		layer.add_child(tag)
	await process_frame
	await process_frame
	# Driven by hand here: the models' own code reads a unit they don't have.
	for model in _models:
		model.set_process(false)
		model.set_physics_process(false)
		var tree := model.find_children("*", "AnimationTree", true, false)
		for t in tree:
			(t as AnimationTree).active = false
		_players.append(model.find_children("*", "AnimationPlayer", true, false)[0])
	print("scarecrow animations: ", _players[0].get_animation_list())
	print("dust devil animations: ", _players[1].get_animation_list())
	var dt := 1.0 / FPS
	for shot in SHOTS:
		caption.text = shot[0]
		var frames := int(shot[3] * FPS)
		var steps := [0, 0]
		var left := [0.0, 0.0]
		for f in frames:
			for i in 2:
				var list: Array = shot[i + 1]
				var player := _players[i]
				left[i] -= dt
				if f == 0 or (left[i] <= 0.0 and steps[i] < list.size()):
					var anim: String = list[mini(steps[i], list.size() - 1)]
					if player.has_animation(anim):
						player.play(anim, 0.12)
						left[i] = player.get_animation(anim).length + 0.15
					steps[i] += 1
				player.advance(dt)
				if _models[i].has_method("spin"):
					_models[i].spin(dt)
			for model in _models:
				model.rotation_degrees.y += 18.0 * dt
			await process_frame
	quit()
