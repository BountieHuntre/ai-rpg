extends SceneTree
## Renders the Dunmarch's dust devil (the `dust_devil` beast model) whirling,
## lashing at a target and fallen to a heap of sand, for approval:
## godot --path C:/ai-rpg -s res://docs/concepts/creatures/dunmarch/render_dust_devils.gd -- <out.png>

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
	var BM = load("res://scenes/characters/beast_model.gd")
	var shown := [["idle", 0.4], ["attack", 0.3], ["dead", 0.0], ]
	var models := []
	var x := -3.0
	for s in shown:
		var model = BM.new()
		model.species = "dust_devil"
		model.colors = BM.coat_colors(Color(0.9, 0.8, 0.6), "dust_devil")
		model.position = Vector3(x, 0, 0)
		model.rotation_degrees.y = -70.0
		world.add_child(model)
		models.append(model)
		x += 3.0
	for i in 5:
		await process_frame
	for i in shown.size():
		var player: AnimationPlayer = models[i].find_children("*", "AnimationPlayer", true, false)[0]
		player.play(shown[i][0])
		player.seek(shown[i][1], true)
		models[i].set_process(false)
	var cam := Camera3D.new()
	cam.fov = 38
	world.add_child(cam)
	cam.position = Vector3(0, 1.9, 8.5)
	cam.look_at(Vector3(0, 1.1, 0))
	for i in 30:
		await process_frame
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit()
