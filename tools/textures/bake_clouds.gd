extends SceneTree
## Bakes the noise the clouds are made of (Clouds, shaders/clouds.gdshader)
## into assets/textures/clouds/:
##   <console exe> --headless --path C:/ai-rpg -s res://tools/textures/bake_clouds.gd
## puffs.res, a repeating block of round puffs in three sizes, and map.res, the
## broad rolling noise that says where clouds gather.

const DIR := "res://assets/textures/clouds/"
const SIZE := 64
## The puffs' cells across the block, and how much each size counts.
const CELLS := [4, 8, 16]
const WEIGHTS := [0.58, 0.28, 0.14]

var _points: Array[PackedVector3Array] = []
var _slices: Array[Image] = []


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for cells: int in CELLS:
		var points := PackedVector3Array()
		for i in cells * cells * cells:
			points.append(Vector3(rng.randf(), rng.randf(), rng.randf()))
		_points.append(points)
	_slices.resize(SIZE)
	var task := WorkerThreadPool.add_group_task(_slice, SIZE)
	WorkerThreadPool.wait_for_group_task_completion(task)
	# Kept as one tall picture, the layers under each other (Clouds.puffs_texture
	# makes the block of it), as a headless run can't save 3D textures.
	var puffs := Image.create_empty(SIZE, SIZE * SIZE, false, Image.FORMAT_R8)
	for z in SIZE:
		puffs.blit_rect(_slices[z], Rect2i(0, 0, SIZE, SIZE), Vector2i(0, z * SIZE))
	var errors := [ResourceSaver.save(puffs, DIR + "puffs.res", ResourceSaver.FLAG_COMPRESS)]
	var noise := FastNoiseLite.new()
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	var map := noise.get_seamless_image(512, 512)
	map.convert(Image.FORMAT_R8)
	errors.append(ResourceSaver.save(ImageTexture.create_from_image(map), DIR + "map.res", ResourceSaver.FLAG_COMPRESS))
	print("Baked the clouds' noise into %s %s" % [DIR, errors])
	quit()


## One layer: each size's nearest puff, bright at its middle and falling off.
func _slice(z: int) -> void:
	var bytes := PackedByteArray()
	bytes.resize(SIZE * SIZE)
	for y in SIZE:
		for x in SIZE:
			var sum := 0.0
			for k in CELLS.size():
				var cells: int = CELLS[k]
				var at := Vector3(x, y, z) / SIZE * cells
				var cell := Vector3i(at)
				var nearest := 9.0
				for dz in [-1, 0, 1]:
					for dy in [-1, 0, 1]:
						for dx in [-1, 0, 1]:
							var o := cell + Vector3i(dx, dy, dz)
							var i := posmod(o.x, cells) + posmod(o.y, cells) * cells + posmod(o.z, cells) * cells * cells
							nearest = minf(nearest, at.distance_squared_to(Vector3(o) + _points[k][i]))
				sum += clampf(1.0 - sqrt(nearest), 0.0, 1.0) * WEIGHTS[k]
			bytes[y * SIZE + x] = int(clampf(sum * 1.25, 0.0, 1.0) * 255.0)
	_slices[z] = Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_R8, bytes)
