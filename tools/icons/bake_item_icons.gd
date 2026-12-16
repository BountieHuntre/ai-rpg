extends SceneTree
## Draws every piece of equipment's icon from its own 3D model, so each item's
## icon is what it looks like worn or held (its shape and colours, from
## HumanoidModel): weapons, shields, held off-hand items and ranged weapons as
## their prop, laid corner to corner with the tip at the top right; armour as
## the piece alone on the body (the character shader's `only_slots`), helms,
## shoulders and cloaks as their own parts. Each is drawn at ICON pixels with
## a dark outline, as the world is, on a plate of its quality's colour, and
## saved twice as big (nearest) to assets/icons/items/<id>.png, which
## Icons.for_item shows before the painted icons. Run with a window:
##   <console exe> --path C:/ai-rpg -s res://tools/icons/bake_item_icons.gd
## then re-import. "-- --only=id,id" bakes a few, "-- --sheet=<png>" writes a
## contact sheet of what it baked.

const ICON := 64
const OUT_DIR := "res://assets/icons/items/"
## Pixels of the first, wide look used to find where the piece is.
const FIND := 256
## Every weapon runs corner to corner, its ends this share of the way in
## from them, a dagger as far as a greataxe.
const WEAPON_INSET := 0.16

## Inventory.Slot (by the item's InventoryType) it's worn in.
const WORN := {
	1: 0, 3: 2, 4: 5, 5: 4, 20: 4, 6: 9, 7: 10, 8: 11, 9: 7, 10: 8, 16: 3, 19: 6,
	13: 16, 21: 16, 17: 16, 22: 17, 14: 17, 23: 17, 15: 18, 25: 18, 26: 18,
}
## HumanoidModel colour slots each body piece shows (its enum's numbers).
const SKIN := 0
## Only the piece's own colours: trim and straps are other things' too (a
## belt's line, a buckle), so they'd show where the piece isn't.
const BODY_SLOTS := {
	4: [3, 9], 5: [3, 9], 6: [3], 9: [7], 10: [4], 11: [5], 7: [9], 8: [6],
}
## Body pieces shown one side only (one glove, one boot), by Inventory.Slot.
const ONE_SIDE := [2, 7, 8, 11]
## Plate colours by quality, poor to legendary.
const QUALITY := [Color(0.3, 0.3, 0.3), Color(0.42, 0.4, 0.37), Color(0.16, 0.45, 0.16), Color(0.15, 0.3, 0.62), Color(0.45, 0.2, 0.62), Color(0.7, 0.4, 0.1)]

var _view: SubViewport
var _camera: Camera3D
var _holder: Node3D
var _prop: MeshInstance3D
var _current := 0


func _initialize() -> void:
	await process_frame
	var item_db: GDScript = load("res://scripts/items/item_db.gd")
	var model_script: GDScript = load("res://scenes/characters/humanoid_model.gd")
	var only: Array[int] = []
	var sheet_path := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			for id in arg.trim_prefix("--only=").split(","):
				only.append(int(id))
		elif arg.begins_with("--sheet="):
			sheet_path = arg.trim_prefix("--sheet=")
	_build_view()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var ids: Array[int] = only
	if ids.is_empty():
		for id in item_db.all_ids():
			var item: Dictionary = item_db.get_item(id)
			if int(item.get("class", 0)) in [2, 4] and WORN.has(int(item.get("InventoryType", 0))):
				ids.append(id)
	ids.sort()
	var done: Array[Image] = []
	for id in ids:
		var item: Dictionary = item_db.get_item(id)
		if item.is_empty() or not WORN.has(int(item.get("InventoryType", 0))):
			continue
		var picture := await _draw(model_script, item, id)
		if picture == null:
			print("bake_item_icons: nothing drawn for %d %s" % [id, item.get("name", "")])
			continue
		picture.save_png(ProjectSettings.globalize_path(OUT_DIR + "%d.png" % id))
		done.append(picture)
	print("bake_item_icons: %d icons" % done.size())
	if sheet_path != "" and not done.is_empty():
		var columns := 16
		var sheet := Image.create(columns * 132 + 4, ceili(done.size() / float(columns)) * 132 + 4, false, Image.FORMAT_RGBA8)
		sheet.fill(Color(0.1, 0.09, 0.08))
		for i in done.size():
			sheet.blit_rect(done[i], Rect2i(0, 0, 128, 128), Vector2i(4 + (i % columns) * 132, 4 + (i / columns) * 132))
		sheet.save_png(sheet_path)
	quit()


func _build_view() -> void:
	_view = SubViewport.new()
	_view.transparent_bg = true
	_view.own_world_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	# Moved between frames, so drawn where they are rather than on their way.
	_view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	root.add_child(_view)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.6
	sun.rotation_degrees = Vector3(-35, 30, 0)
	_view.add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.8, 0.85)
	env.ambient_light_energy = 1.2
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.environment = env
	_view.add_child(_camera)
	_camera.current = true
	_holder = Node3D.new()
	_view.add_child(_holder)
	_prop = MeshInstance3D.new()
	_view.add_child(_prop)


func _draw(model_script: GDScript, item: Dictionary, id: int) -> Image:
	var slot: int = WORN[int(item.InventoryType)]
	_current = id
	var model: Node3D = model_script.new()
	model.appearance = { "body": 0, "skin": 0, "hair": 0, "hair_color": 0, "face": 0 }
	_holder.add_child(model)
	model.show_equipment({ slot: { "id": id, "count": 1 } })
	var picture: Image = null
	if slot >= 16:
		picture = await _draw_prop(model, slot)
	elif slot == 8 or slot == 7:
		picture = await _draw_shaped(model, slot)
	else:
		picture = await _draw_worn(model, slot)
	model.queue_free()
	_prop.mesh = null
	await process_frame
	if picture == null:
		return null
	return _finish(picture, clampi(int(item.get("Quality", 1)), 0, QUALITY.size() - 1))


## Gloves and bracers: the character's hands and forearms are plain blocks,
## so these are shaped for the icon (a glove with fingers and a thumb, a
## flared bracer with raised bands), in the piece's own colour and pattern
## from the model's material.
func _draw_shaped(model: Node3D, slot: int) -> Image:
	await process_frame
	model.visible = false
	var colour := 6 if slot == 8 else 9
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	if slot == 8:
		_glove(tool, colour)
	else:
		_bracer(tool, colour)
	tool.generate_normals()
	_prop.mesh = tool.commit()
	_prop.material_override = model._material
	_prop.transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-12), deg_to_rad(-30), deg_to_rad(-28 if slot == 8 else -45))), Vector3.ZERO)
	_camera.look_at_from_position(Vector3(0, 0, 10), Vector3.ZERO, Vector3.UP)
	return await _fit(func() -> void: pass)


## A glove standing fingers up: cuff, back of the hand, four fingers and a
## thumb, in yards as worn.
func _glove(tool: SurfaceTool, colour: int) -> void:
	_box(tool, colour, Vector3(0, -0.07, 0), Vector3(0.12, 0.08, 0.07), 0.9, 1.15)
	_box(tool, colour, Vector3(0, 0.03, 0), Vector3(0.1, 0.11, 0.045), 1.0, 1.0)
	var fingers := [[-0.036, 0.075], [-0.012, 0.088], [0.012, 0.085], [0.035, 0.068]]
	for finger: Array in fingers:
		var x: float = finger[0]
		var long: float = finger[1]
		_box(tool, colour, Vector3(x, 0.085 + long * 0.5, 0.004), Vector3(0.021, long, 0.03), 1.05, 0.85)
		# The knuckle: a darker crease across each.
		_box(tool, colour, Vector3(x, 0.088 + long * 0.45, 0.02), Vector3(0.022, 0.006, 0.004), 0.7, 1.0)
	var thumb := Transform3D(Basis(Vector3.BACK, deg_to_rad(40)), Vector3(-0.062, 0.035, 0.008))
	_box(tool, colour, Vector3.ZERO, Vector3(0.024, 0.07, 0.03), 1.0, 0.85, thumb)
	# A seam round the cuff's top.
	_box(tool, colour, Vector3(0, -0.028, 0), Vector3(0.124, 0.008, 0.074), 0.72, 1.0)


## A bracer: a tube widening toward the elbow, with a band at each end and
## one across its middle.
func _bracer(tool: SurfaceTool, colour: int) -> void:
	_tube(tool, colour, -0.11, 0.11, 0.045, 0.058, 1.0)
	for band: Array in [[-0.1, 0.048], [0.0, 0.054], [0.1, 0.061]]:
		_tube(tool, colour, band[0] - 0.012, band[0] + 0.012, band[1] + 0.006, band[1] + 0.006, 1.2)


## A closed box: `shade` is the colour's lightness (the shader's UV.y; 1 plain),
## `taper` narrows its top.
func _box(tool: SurfaceTool, colour: int, middle: Vector3, size: Vector3, shade: float, taper: float, place := Transform3D.IDENTITY) -> void:
	var h := size * 0.5
	var points: Array[Vector3] = []
	for i in 8:
		var top := i & 2 != 0
		var x := (h.x if i & 1 else -h.x) * (taper if top else 1.0)
		var z := (h.z if i & 4 else -h.z) * (taper if top else 1.0)
		points.append(place * (middle + Vector3(x, h.y if top else -h.y, z)))
	var faces := [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]
	for face: Array in faces:
		_quad(tool, colour, shade, points[face[0]], points[face[1]], points[face[2]], points[face[3]])


## A closed tube along Y, `bottom` to `top` radii, with its ends capped.
func _tube(tool: SurfaceTool, colour: int, low: float, high: float, bottom: float, top: float, shade: float) -> void:
	var sides := 10
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var ra := Vector3(cos(a), 0, sin(a))
		var rb := Vector3(cos(b), 0, sin(b))
		_quad(tool, colour, shade, ra * bottom + Vector3.UP * low, ra * top + Vector3.UP * high, rb * top + Vector3.UP * high, rb * bottom + Vector3.UP * low)
		_quad(tool, colour, shade, Vector3.UP * high, Vector3.UP * high, rb * top + Vector3.UP * high, ra * top + Vector3.UP * high)
		_quad(tool, colour, shade, Vector3.UP * low, Vector3.UP * low, ra * bottom + Vector3.UP * low, rb * bottom + Vector3.UP * low)


## Two triangles in a colour slot (UV.x) at a shade (UV.y), its pattern laid
## in yards (UV2) as on the character.
func _quad(tool: SurfaceTool, colour: int, shade: float, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var uv := Vector2((colour + 0.5) / 32.0, 0.5 * shade)
	var normal := (b - a).cross(d - a)
	var flat := normal.abs().max_axis_index()
	for p: Vector3 in [a, b, c, a, c, d]:
		tool.set_uv(uv)
		var across := Vector2(p.x, p.y) if flat == 2 else Vector2(p.z, p.y) if flat == 0 else Vector2(p.x, p.z)
		tool.set_uv2(across * 4.0)
		tool.add_vertex(p)


## A weapon, shield or held thing on its own, its grip at the bottom left and
## its tip at the top right (a shield face on).
func _draw_prop(model: Node3D, slot: int) -> Image:
	model._show_sheath(2 if slot == 18 else 1)
	var names: Array = model._prop_names()
	var part: String = names[2] if slot == 18 else names[1] if slot == 17 else names[0]
	if part == "" or not model._parts.has(part):
		return null
	model.visible = false
	var bits: Array = model._parts[part]
	var mesh: Mesh = bits[0]
	var skin: Skin = bits[1]
	_prop.mesh = mesh
	_prop.material_override = model._material
	var box := mesh.get_aabb()
	var middle := box.get_center()
	# Where the hand holds it: the bone it hangs on.
	var grip := middle
	if skin and skin.get_bind_count() > 0:
		grip = skin.get_bind_pose(0).affine_inverse().origin
	var sizes := box.size
	var long := sizes.max_axis_index()
	var thin := sizes.min_axis_index()
	var along := Vector3.ZERO
	along[long] = 1.0 if (middle - grip)[long] >= 0.0 else -1.0
	var facing := Vector3.ZERO
	facing[thin] = 1.0 if (middle - grip)[thin] >= 0.0 else -1.0
	# Shields, orbs, books and steins face on; anything long (a rod too) corner to corner.
	var shield := part.begins_with("Shield") or (part.begins_with("Off_orb") and part != "Off_orb_rod")
	var basis: Basis
	if shield:
		# Face on, its top up (a lantern's top is its bail, at the grip: it
		# hangs from the hand).
		var up := Vector3.ZERO
		up[long] = -along[long] if part.begins_with("Off_orb_lantern") else along[long]
		basis = Basis.looking_at(-facing, up).inverse()
	else:
		var side := along.cross(facing)
		var from := Basis(along, facing.cross(along).normalized(), facing)
		var to := Basis(Vector3(1, 1, 0).normalized(), Vector3(-1, 1, 0).normalized(), Vector3(0, 0, 1))
		basis = to * from.inverse()
		if side == Vector3.ZERO:
			basis = Basis()
	_prop.transform = Transform3D(basis, -(basis * middle))
	_camera.look_at_from_position(Vector3(0, 0, 10), Vector3.ZERO, Vector3.UP)
	if shield:
		return await _fit(func() -> void: pass)
	# Its two ends always at the same two points of the icon.
	var length: float = sizes[long]
	_camera.size = length / sqrt(2.0) / (1.0 - 2.0 * WEAPON_INSET)
	_view.size = Vector2i(ICON, ICON)
	for i in 3:
		await RenderingServer.frame_post_draw
	var picture := _view.get_texture().get_image()
	picture.convert(Image.FORMAT_RGBA8)
	return picture


## A piece of armour as it's worn, alone.
func _draw_worn(model: Node3D, slot: int) -> Image:
	model._show_sheath(0)
	await process_frame
	var part := ""
	if slot == 0:
		for name: String in model._shown.keys():
			if name.begins_with("Helm_"):
				part = name
	elif slot == 2:
		for name: String in model._shown.keys():
			if name.begins_with("Shoulders_"):
				part = name
	elif slot == 3:
		part = "Cloak" if model._shown.has("Cloak") else ""
	else:
		for name: String in model._shown.keys():
			if name.begins_with("Body"):
				part = name
	if part == "":
		return null
	for name: String in model._shown.keys():
		(model._shown[name] as Node3D).visible = name == part
	var mask := 0
	if BODY_SLOTS.has(slot):
		for colour: int in BODY_SLOTS[slot]:
			mask |= 1 << colour
	model._material.set_shader_parameter("only_slots", mask)
	# Seen from the front, a little to one side; a cloak from behind.
	var behind := slot == 3
	var turn := deg_to_rad(200.0 if behind else 20.0)
	var middle := Vector3(0, 1.1, 0)
	_camera.look_at_from_position(middle + Vector3(sin(turn), 0.15, cos(turn)) * 10.0, middle, Vector3.UP)
	return await _fit(func() -> void: pass, slot in ONE_SIDE)


## Looks wide to find where what's shown lies, then draws it filling the icon.
func _fit(_unused: Callable, one_side := false) -> Image:
	_view.size = Vector2i(FIND, FIND)
	_camera.size = 3.0
	var start := _camera.global_transform
	for i in 3:
		await RenderingServer.frame_post_draw
	var wide := _view.get_texture().get_image()
	var used := _largest(wide) if one_side else _shown_rect(wide)
	if used.size == Vector2i.ZERO:
		return null
	# That rectangle in yards, square and with a margin.
	var yards := _camera.size / FIND
	var middle := Vector2(used.get_center()) - Vector2(FIND, FIND) * 0.5
	var side := maxf(used.size.x, used.size.y) * yards * 1.12
	_camera.global_transform = start.translated_local(Vector3(middle.x * yards, -middle.y * yards, 0.0))
	_camera.size = side
	_view.size = Vector2i(ICON, ICON)
	for i in 3:
		await RenderingServer.frame_post_draw
	var picture := _view.get_texture().get_image()
	picture.convert(Image.FORMAT_RGBA8)
	_camera.global_transform = start
	return picture


## Where anything is drawn.
func _shown_rect(wide: Image) -> Rect2i:
	var used := Rect2i()
	var first := true
	for y in FIND:
		for x in FIND:
			if wide.get_pixel(x, y).a > 0.3:
				if first:
					used = Rect2i(x, y, 1, 1)
					first = false
				else:
					used = used.expand(Vector2i(x, y)).expand(Vector2i(x + 1, y + 1))
	return used


## Where the biggest piece drawn is (one glove of the two).
func _largest(wide: Image) -> Rect2i:
	var seen := PackedByteArray()
	seen.resize(FIND * FIND)
	var best := Rect2i()
	var best_count := 0
	for start in FIND * FIND:
		if seen[start] or wide.get_pixel(start % FIND, start / FIND).a <= 0.3:
			continue
		var rect := Rect2i(start % FIND, start / FIND, 1, 1)
		var count := 0
		var todo: Array[int] = [start]
		seen[start] = 1
		while not todo.is_empty():
			var at: int = todo.pop_back()
			var x := at % FIND
			var y := at / FIND
			count += 1
			rect = rect.expand(Vector2i(x, y)).expand(Vector2i(x + 1, y + 1))
			for next in [at - 1 if x > 0 else -1, at + 1 if x < FIND - 1 else -1, at - FIND, at + FIND]:
				if next >= 0 and next < FIND * FIND and not seen[next] and wide.get_pixel(next % FIND, next / FIND).a > 0.3:
					seen[next] = 1
					todo.append(next)
		if count > best_count:
			best_count = count
			best = rect
	return best


## On its plate, with a dark line round it, twice as big.
func _finish(drawn: Image, quality: int) -> Image:
	var tint: Color = QUALITY[quality]
	var out := Image.create(ICON, ICON, false, Image.FORMAT_RGBA8)
	var dark := Color(0.07, 0.05, 0.04)
	for y in ICON:
		for x in ICON:
			var c := tint.lerp(Color(0.05, 0.05, 0.06), clampf(Vector2(x - ICON * 0.4, y - ICON * 0.38).length() / (ICON * 0.72), 0.0, 1.0))
			var edge := mini(mini(x, y), mini(ICON - 1 - x, ICON - 1 - y))
			if edge < 2:
				c = dark
			var here := drawn.get_pixel(x, y)
			if here.a > 0.5:
				c = Color(here, 1.0)
			else:
				for offset in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var q: Vector2i = Vector2i(x, y) + offset
					if q.x >= 0 and q.y >= 0 and q.x < ICON and q.y < ICON and drawn.get_pixel(q.x, q.y).a > 0.5:
						c = dark
						break
			out.set_pixel(x, y, c)
	out.resize(ICON * 2, ICON * 2, Image.INTERPOLATE_NEAREST)
	return out
