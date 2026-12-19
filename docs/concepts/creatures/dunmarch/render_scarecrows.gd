extends SceneTree
## Renders the Dunmarch's harvest scarecrows (the `scarecrow` humanoid model)
## in their three colours, for approval:
## godot --path C:/ai-rpg -s res://docs/concepts/creatures/dunmarch/render_scarecrows.gd -- <out.png>

func _initialize() -> void:
	for i in 5:
		await process_frame
	var world := Node3D.new()
	root.add_child(world)
	root.size = Vector2i(1200, 560)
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
	# Harvest Watcher (pale sacking), Harvest Reaper (dark), and the Harvest
	# Golem's sack in rust.
	var sacks := [Color(0.78, 0.68, 0.48), Color(0.45, 0.38, 0.3), Color(0.66, 0.42, 0.28)]
	var turns := [200.0, 250.0, 160.0]
	var x := -2.6
	for i in sacks.size():
		var model = HM.new()
		model.race = "scarecrow"
		model.set_appearance({ "body": 0, "skin": 0, "hair": 0, "hair_color": 0, "face": 0 })
		var sack: Color = sacks[i]
		var wood := Color(0.42, 0.3, 0.2)
		model.skin_override = Color(0.92, 0.56, 0.16)
		model.outfit = { HM.CHEST: sack, HM.LEGS: sack.darkened(0.1), HM.WAIST: sack.darkened(0.2),
			HM.FEET: wood, HM.HANDS: Color(0.35, 0.3, 0.16), HM.TRIM: Color(0.3, 0.3, 0.32),
			"hair_slot": Color(0.86, 0.73, 0.38),
			"patterns": { HM.CHEST: HM.Pattern.WEAVE, HM.LEGS: HM.Pattern.WEAVE, HM.WAIST: HM.Pattern.WEAVE,
				HM.FEET: HM.Pattern.WOOD, HM.TRIM: HM.Pattern.HAMMERED } }
		model.position = Vector3(x, 0, 0)
		model.rotation_degrees.y = turns[i]
		world.add_child(model)
		x += 2.6
	var cam := Camera3D.new()
	cam.fov = 38
	world.add_child(cam)
	cam.position = Vector3(0, 1.7, 7.5)
	cam.look_at(Vector3(0, 1.0, 0))
	for i in 40:
		await process_frame
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit()
