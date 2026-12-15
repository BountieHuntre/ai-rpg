class_name Targeting
extends Node
## Tracks the player's current target (a creature, an NPC or a playerbot) and
## draws the ring under it: a decal projected down onto the ground, so all of
## it shows on slopes, steps and rocks. Units' meshes are on their own render
## layer (UNIT_RENDER_LAYER, `mark_unit`) that the decal leaves alone.

## A corpse or a game object (GameObject) to loot.
signal loot_requested(corpse: Node3D, take_all: bool)
## Right-click on a friendly NPC.
signal npc_clicked(npc: Node3D)
## Right-clicked a herb or ore node (GatherNode).
signal gather_requested(node: Node3D)
## Right-clicked a skinnable corpse (Skinning).
signal skin_requested(corpse: Node3D)
## A right-click on a corpse that can't be skinned, with why.
signal skin_refused(why: String)

static var UNIT_LAYER := 2
## Clicks and the hover pick what the mouse is on by the thing's own model:
## this far along the ray at most, testing what lies within PICK_WIDTH yards
## of it (up to PICK_MOST things).
static var PICK_REACH := 200.0
static var PICK_WIDTH := 3.0
static var PICK_MOST := 48
## Meshes' triangles kept at most, before the store is emptied.
static var PICK_CACHE_MOST := 2000
## Still meshes' triangles for picking, and skinned ones' sorted by the bone
## that carries each, [[bone, its box, TriangleMesh]...], as they lie before
## posing; shared by every unit that wears them.
static var _triangles: Dictionary = {}
static var _by_bone: Dictionary = {}
## Skinned meshes being sorted on a worker thread, for the hover.
static var _sorting: Dictionary = {}
## Whether this look is a click's, which waits for what it needs.
var _look_fresh := true
## Render layer bit for units' meshes (the player, bots, creatures, NPCs),
## which the ring isn't projected onto.
const UNIT_RENDER_LAYER := 1 << 1
## The ring: inner and outer radius at a target's normal size, and how far
## up and down it reaches to find the ground, in yards.
static var RING_INNER := 0.55
static var RING_OUTER := 0.9
## The dark edge on both sides of the band, so it shows on bright ground.
static var RING_EDGE := 0.05
## Far off, the ring grows: from FAR_START yards from the camera, up to
## FAR_GROWTH times its size at FAR_START + FAR_SPAN.
static var FAR_START := 8.0
static var FAR_SPAN := 32.0
static var FAR_GROWTH := 3.0
static var RING_REACH := 3.0
## How far above and below the ground under the target the ring paints on
## flat ground (it reaches further on slopes, as far as the slope rises across
## it), so counters, crates and roofs over the ground stay clean.
static var RING_GROUND_SLACK := 0.25
## Physics layer of the world (terrain, buildings, props), for finding the
## ground under the target.
static var WORLD_LAYER := 1
## Pixels across the ring's texture.
static var RING_TEXTURE_SIZE := 96
const HOSTILE_COLOR := Color(0.8, 0.2, 0.2)
const NEUTRAL_COLOR := Color(0.95, 0.8, 0.15)
const FRIENDLY_COLOR := Color(0.25, 1, 0.25)
## Other players' names, as classic shows friendly players.
const PLAYER_COLOR := Color(0.35, 0.6, 1)
## Creatures someone outside your group tapped.
const TAPPED_COLOR := Color(0.6, 0.6, 0.6)
## In combat with the target, the ring flashes red this many times a second.
static var COMBAT_FLASH_RATE := 2.0

@export var tab_range := 40.0

## An Enemy, a friendly Npc or a Bot.
var target: Node3D

@onready var _player: Player = get_parent()
var _ring := Decal.new()
static var _ring_texture: ImageTexture
var _flash_time := 0.0
## Ground targeting: the spell waiting for a place (SpellCaster.ground_target_requested),
## its area ring under the mouse, and the place it's over (Vector3.INF off the
## ground).
var _placing := 0
var _area := Decal.new()
var _area_point := Vector3.INF
var _area_turn := 0.0
## The game view's pixel scale (main.gd's _fit_game_view): window pixels to
## the game view's, for the mouse, as clicks are.
var view_shrink := 1.0
## The area ring's look: a thin outline (its width a share of the radius),
## spokes from the rim to near the middle, tapering to points, notches along
## the rim between them, arcs between the spokes partway in, a small ring round
## the middle and a faint fill; it
## turns slowly while it's being placed.
static var AREA_TEXTURE_SIZE := 160
static var AREA_OUTLINE := 0.035
static var AREA_SPOKES := 8
static var AREA_SPOKE_WIDTH := 0.12
static var AREA_SPOKE_INNER := 0.28
static var AREA_NOTCH_DEPTH := 0.14
## A broken ring of arcs between the spokes, this far out, each this long.
static var AREA_ARCS := 0.6
static var AREA_ARC_LENGTH := 0.16
static var AREA_HUB := 0.16
static var AREA_FILL := 0.14
static var AREA_TURN_SPEED := 18.0
static var _area_texture: ImageTexture
## How far from the camera the mouse finds the ground to put a spell on
## (beyond any spell's range).
static var GROUND_PICK_REACH := 200.0
## The area ring's colours: in the spell's range, and out of it.
const AREA_COLOR := Color(0.45, 0.75, 1.0)
const AREA_OUT_OF_RANGE_COLOR := Color(1.0, 0.3, 0.25)


## The target's Combatant if it's a creature, or null.
func target_combatant() -> Combatant:
	var enemy := target as Enemy
	return enemy.combatant if enemy else null


## The targeted playerbot's Combatant (alive or dead), or null.
func friendly_combatant() -> Combatant:
	var bot := target as Bot
	if bot:
		return bot.combatant
	var pet := target as Pet
	return pet.combatant if pet else null


## Reaction colors: red for creatures that attack on sight, yellow for
## passive ones that only fight back, green for friendly NPCs.
static func reaction_color(unit: Node) -> Color:
	if unit is Npc or unit is PlayerUnit or unit is Pet:
		return FRIENDLY_COLOR
	var enemy := unit as Enemy
	if enemy and not enemy.is_aggressive():
		return NEUTRAL_COLOR
	return HOSTILE_COLOR


## The same reactions as text colors, brighter so names read well: red for
## aggressive creatures, yellow for passive ones, green for friendly NPCs,
## blue for players, playerbots and their pets.
static func name_color(unit: Node) -> Color:
	if unit is Npc:
		return FRIENDLY_COLOR
	# Pets are players' (the player's and playerbots'): named as players are.
	if unit is PlayerUnit or unit is Pet:
		return PLAYER_COLOR
	var enemy := unit as Enemy
	if enemy and enemy.is_tapped_by_others():
		return TAPPED_COLOR
	if enemy and not enemy.is_aggressive():
		return Color(1, 0.85, 0.15)
	return Color(1, 0.25, 0.2)


func set_target(node: Node3D) -> void:
	if node and node != target:
		Sfx.play("target")
	target = node
	if target:
		_set_ring_color(reaction_color(target))
	# Auto-attack (swinging or shooting) follows target changes but never
	# starts from selecting alone.
	var me := _player.combatant
	if me.attack_target or me.shoot_target:
		var fighting := target_combatant()
		if fighting and fighting.is_alive():
			_player.spells.start_auto_attack(fighting, me.shoot_target != null)
		else:
			me.attack_target = null
			me.stop_shooting()


## Moves to the next enemy on screen, nearest first, as Tab does in WoW.
func cycle() -> void:
	var camera := _player.get_viewport().get_camera_3d()
	var candidates: Array[Enemy] = []
	for node in _player.get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		var in_range := _player.global_position.distance_to(enemy.global_position) <= tab_range
		if enemy.combatant.is_alive() and in_range and camera.is_position_in_frustum(enemy.global_position):
			candidates.append(enemy)
	if candidates.is_empty():
		return
	candidates.sort_custom(func(a: Enemy, b: Enemy) -> bool:
		return _player.global_position.distance_to(a.global_position) < _player.global_position.distance_to(b.global_position)
	)
	var next := candidates.find(target) + 1
	set_target(candidates[next % candidates.size()])


## The creature, corpse or NPC under a point of the game view, or null.
## Every corpse catches it, looted or not, so each can be hovered for its
## tooltip and clicked to target it.
## What's under the cursor: the unit, corpse or thing whose own model the
## mouse is on (its mesh as posed now, not its click shape), the nearest
## where several are, and nothing hidden behind the world. `fresh` works out
## any model's shape not met before at once; for the hover tooltip a worker does.
func unit_at(screen_position: Vector2, fresh := true) -> Node3D:
	var camera := _player.get_viewport().get_camera_3d()
	if camera == null:
		return null
	_look_fresh = fresh
	for store: Dictionary in [_triangles, _by_bone]:
		if store.size() > PICK_CACHE_MOST:
			store.clear()
	var from := camera.project_ray_origin(screen_position)
	var way := camera.project_ray_normal(screen_position)
	var space := _player.get_world_3d().direct_space_state
	# Nothing behind a wall, a roof or the ground.
	var reach := PICK_REACH
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * PICK_REACH, WORLD_LAYER))
	if not wall.is_empty():
		reach = from.distance_to(wall.position)
	# Everything whose click shape lies near the ray is tested by its model.
	var shape := CapsuleShape3D.new()
	shape.radius = PICK_WIDTH
	shape.height = reach + PICK_WIDTH * 2.0
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = UNIT_LAYER | Enemy.CORPSE_LAYER
	query.exclude = [_player.get_rid()]
	var up := Vector3.RIGHT if absf(way.y) > 0.99 else Vector3.UP
	# The capsule lies along the ray (its own axis is y).
	var side := up.cross(way).normalized()
	query.transform = Transform3D(Basis(side, way, side.cross(way).normalized()), from + way * reach / 2.0)
	var best: Node3D = null
	var nearest := reach
	var seen := {}
	for hit: Dictionary in space.intersect_shape(query, PICK_MOST):
		var body := hit.collider as Node3D
		if body == null or seen.has(body):
			continue
		seen[body] = true
		var at := _model_hit(body, from, way)
		if at < nearest:
			nearest = at
			best = body
	return best


## How far along the ray it meets the body's model (INF if it misses): its
## visible meshes, a unit's only those on the units' render layer (so no
## spell effect on it counts), skinned ones as posed now. A body with no
## meshes at all is met where its click shape is.
func _model_hit(body: Node3D, from: Vector3, way: Vector3) -> float:
	var meshes: Array[MeshInstance3D] = []
	var unit_meshes: Array[MeshInstance3D] = []
	for node in body.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh == null or not mesh.is_visible_in_tree():
			continue
		meshes.append(mesh)
		if mesh.layers & UNIT_RENDER_LAYER:
			unit_meshes.append(mesh)
	if not unit_meshes.is_empty():
		meshes = unit_meshes
	if meshes.is_empty():
		var query := PhysicsRayQueryParameters3D.create(from, from + way * PICK_REACH, UNIT_LAYER | Enemy.CORPSE_LAYER)
		query.exclude = [_player.get_rid()]
		var hit := _player.get_world_3d().direct_space_state.intersect_ray(query)
		return from.distance_to(hit.position) if hit.get("collider") == body else INF
	var nearest := INF
	for mesh in meshes:
		var inverse := mesh.global_transform.affine_inverse()
		var local_from := inverse * from
		var local_way := inverse.basis * way
		var skinned := mesh.skin != null and mesh.get_node_or_null(mesh.skeleton) is Skeleton3D
		# A still mesh's box first: most rays miss it.
		if not skinned and mesh.get_aabb().grow(0.05).intersects_ray(local_from, local_way) == null:
			continue
		if skinned:
			nearest = minf(nearest, _skinned_hit(mesh, from, local_from, local_way))
			continue
		var triangles := _still_triangles(mesh.mesh)
		var hit := triangles.intersect_ray(local_from, local_way) if triangles else {}
		if not hit.is_empty():
			nearest = minf(nearest, from.distance_to(mesh.global_transform * Vector3(hit.position)))
	return nearest


## How far along the ray it meets a skinned mesh as posed now: the ray is
## taken back through each bone to the triangles it carries, so the mesh is
## never worked out in its pose (baking every unit near the mouse ten times a
## second cost up to 25 ms a time in a party).
func _skinned_hit(mesh: MeshInstance3D, from: Vector3, local_from: Vector3, local_way: Vector3) -> float:
	var parts := _bone_triangles(mesh.mesh)
	var skin := mesh.get_skin_reference()
	if parts.is_empty() or skin == null:
		return INF
	var skeleton := skin.get_skeleton()
	var bones := RenderingServer.skeleton_get_bone_count(skeleton)
	var nearest := INF
	for part: Array in parts:
		if int(part[0]) >= bones:
			continue
		# Where the bone, as drawn, has taken its triangles (springs and all).
		var posed := RenderingServer.skeleton_bone_get_transform(skeleton, part[0])
		if is_zero_approx(posed.basis.determinant()):
			continue
		var back := posed.affine_inverse()
		var start := back * local_from
		var along := back.basis * local_way
		if (part[1] as AABB).intersects_ray(start, along) == null:
			continue
		var hit := (part[2] as TriangleMesh).intersect_ray(start, along)
		if not hit.is_empty():
			nearest = minf(nearest, from.distance_to(mesh.global_transform * (posed * Vector3(hit.position))))
	return nearest


func _still_triangles(mesh: Mesh) -> TriangleMesh:
	if not _triangles.has(mesh):
		_triangles[mesh] = mesh.generate_triangle_mesh()
	return _triangles[mesh]


## A skinned mesh's triangles by the bone that carries most of each, worked
## out once for each mesh: at once for a click, by a worker for the hover ([]
## until it's done), as a big one takes 10 ms.
func _bone_triangles(mesh: Mesh) -> Array:
	if _by_bone.has(mesh):
		return _by_bone[mesh]
	if not _look_fresh and _sorting.has(mesh):
		return []
	var surfaces := []
	for surface in mesh.get_surface_count():
		surfaces.append(mesh.surface_get_arrays(surface))
	if _look_fresh:
		_by_bone[mesh] = _sort_by_bone(surfaces)
		return _by_bone[mesh]
	_sorting[mesh] = WorkerThreadPool.add_task(func() -> void:
		var parts := _sort_by_bone(surfaces)
		_keep_sorted.call_deferred(mesh, parts))
	return []


static func _keep_sorted(mesh: Mesh, parts: Array) -> void:
	_by_bone[mesh] = parts
	WorkerThreadPool.wait_for_task_completion(_sorting[mesh])
	_sorting.erase(mesh)


static func _sort_by_bone(surfaces: Array) -> Array:
	var by_bone := {}
	for arrays: Array in surfaces:
		if arrays[Mesh.ARRAY_BONES] == null or arrays[Mesh.ARRAY_WEIGHTS] == null:
			continue
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones := PackedInt32Array(arrays[Mesh.ARRAY_BONES])
		var weights := PackedFloat32Array(arrays[Mesh.ARRAY_WEIGHTS])
		var each := bones.size() / maxi(points.size(), 1)
		# The bone each point hangs on most.
		var main := PackedInt32Array()
		main.resize(points.size())
		for i in points.size():
			var best := i * each
			for k in range(best + 1, (i + 1) * each):
				if weights[k] > weights[best]:
					best = k
			main[i] = bones[best]
		var index := PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] != null:
			index = arrays[Mesh.ARRAY_INDEX]
		else:
			index.resize(points.size())
			for i in points.size():
				index[i] = i
		for i in range(0, index.size() - 2, 3):
			var bone := main[index[i]]
			if main[index[i + 1]] == main[index[i + 2]]:
				bone = main[index[i + 1]]
			if not by_bone.has(bone):
				by_bone[bone] = PackedVector3Array()
			# Added to where it lies: taken out first, it would be copied.
			for k in 3:
				by_bone[bone].append(points[index[i + k]])
	var parts := []
	for bone: int in by_bone:
		var faces: PackedVector3Array = by_bone[bone]
		var box := AABB(faces[0], Vector3.ZERO)
		for point in faces:
			box = box.expand(point)
		var triangles := TriangleMesh.new()
		if triangles.create_from_faces(faces):
			parts.append([bone, box.grow(0.01), triangles])
	return parts


## As in classic: left click selects the creature or NPC under the cursor.
## Right click also acts on it: attacks a creature, talks to an NPC, loots a
## corpse.
func on_camera_clicked(screen_position: Vector2, button: MouseButton) -> void:
	# Placing a ground spell: left click casts it there, right click lets go.
	if _placing != 0:
		var id := _placing
		var point := _ground_at(screen_position)
		cancel_ground()
		if button == MOUSE_BUTTON_LEFT and point != Vector3.INF:
			_player.spells.cast_at(id, point)
		return
	var collider := unit_at(screen_position)
	if collider is Npc:
		set_target(collider)
		if button == MOUSE_BUTTON_RIGHT:
			npc_clicked.emit(collider)
		return
	# A herb or ore: right-click gathers it, or loots what's left in it.
	if collider is GatherNode:
		var node := collider as GatherNode
		if button == MOUSE_BUTTON_RIGHT:
			if node.has_loot():
				loot_requested.emit(node, Input.is_key_pressed(KEY_SHIFT) != Settings.get_value("auto_loot"))
			else:
				gather_requested.emit(node)
		return
	# Right-clicking a game object (a Bundle of Wood) opens it, when it holds
	# something a quest needs.
	if collider is GameObject:
		var thing := collider as GameObject
		if button == MOUSE_BUTTON_RIGHT and thing.open():
			if thing.is_box():
				Sfx.play_at("chest", thing.global_position)
			loot_requested.emit(thing, Input.is_key_pressed(KEY_SHIFT) != Settings.get_value("auto_loot"))
		return
	# Clicking a playerbot only targets it: its menu is on the target and
	# party frames.
	if collider is Bot:
		set_target(collider)
		return
	# A pet (the falcon, a bot's pet) is targeted like a playerbot.
	if collider is Pet:
		set_target(collider)
		return
	var enemy := collider as Enemy
	if not enemy:
		return
	if not enemy.combatant.is_alive():
		# Clicking a corpse targets it, as in classic.
		set_target(enemy)
		_picked_corpse = enemy
		# Right-clicking a corpse loots it. Shift loots everything at once.
		if button == MOUSE_BUTTON_RIGHT and enemy.has_loot():
			# Shift does the opposite of the Auto Loot option, as in classic.
			loot_requested.emit(enemy, Input.is_key_pressed(KEY_SHIFT) != Settings.get_value("auto_loot"))
		# Looted, it may be skinned.
		elif button == MOUSE_BUTTON_RIGHT and enemy.skinnable():
			skin_requested.emit(enemy)
		# A skinner told when there's nothing to skin, rather than nothing
		# happening (creatures without skinning loot, as classic's).
		elif button == MOUSE_BUTTON_RIGHT and not enemy.skinned and Professions.knows(GameState, "skinning"):
			skin_refused.emit("That can't be skinned.")
		return
	set_target(enemy)
	if button == MOUSE_BUTTON_RIGHT:
		# A Falconer shoots it, others swing (SpellCaster.start_auto_attack).
		_player.spells.start_auto_attack(enemy.combatant)


func _ready() -> void:
	if not _ring_texture:
		_ring_texture = _make_ring_texture()
	_ring.texture_albedo = _ring_texture
	# Lit by its own glow, as the unshaded torus was.
	_ring.texture_emission = _ring_texture
	_ring.emission_energy = 2.0
	_ring.size = Vector3(RING_OUTER * 2.0, RING_REACH * 2.0, RING_OUTER * 2.0)
	_ring.cull_mask = ~UNIT_RENDER_LAYER & 0xFFFFF
	_ring.upper_fade = 0.0
	_ring.lower_fade = 0.0
	# Steep faces (walls, the sides of crates and stalls) aren't painted.
	_ring.normal_fade = 0.5
	_ring.top_level = true
	# Placed every drawn frame where the target is drawn, so not interpolated
	# itself.
	_ring.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ring.visible = false
	add_child(_ring)
	for setting in ["texture_albedo", "texture_emission", "emission_energy", "cull_mask", "upper_fade", "lower_fade", "normal_fade",
			"top_level", "physics_interpolation_mode"]:
		_area.set(setting, _ring.get(setting))
	if not _area_texture:
		_area_texture = _make_area_texture()
	_area.texture_albedo = _area_texture
	_area.texture_emission = _area_texture
	_area.visible = false
	add_child(_area)
	(_player.get_node("SpellCaster") as SpellCaster).ground_target_requested.connect(begin_ground)


## Starts placing a ground-targeted spell: its area follows the mouse until a
## click puts it down (on_camera_clicked) or it's let go (cancel_ground).
func begin_ground(id: int) -> void:
	_placing = id
	_area_point = Vector3.INF


## Lets go of a spell being placed. Returns whether one was (Esc lets go of
## it before anything else).
func cancel_ground() -> bool:
	var was := _placing != 0
	_placing = 0
	_area.visible = false
	return was


func is_placing() -> bool:
	return _placing != 0


## The ground under a point of the game view (physics layer 1), or Vector3.INF.
func _ground_at(screen_position: Vector2) -> Vector3:
	var camera := _player.get_viewport().get_camera_3d()
	if camera == null:
		return Vector3.INF
	var from := camera.project_ray_origin(screen_position)
	var way := camera.project_ray_normal(screen_position) * GROUND_PICK_REACH
	# A ray running exactly along an edge between the ground's triangles can
	# slip through it, so a second one a hair aside: the nearer hit counts.
	var space := _player.get_world_3d().direct_space_state
	var best := Vector3.INF
	for nudge: Vector3 in [Vector3.ZERO, camera.global_basis.x * 0.01 + camera.global_basis.y * 0.01]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from + nudge, from + nudge + way, WORLD_LAYER))
		if not hit.is_empty() and (best == Vector3.INF or from.distance_to(hit.position) < from.distance_to(best)):
			best = hit.position
	return best


func _update_area() -> void:
	if not _player.combatant.is_alive():
		cancel_ground()
		return
	_area_point = _ground_at(get_tree().root.get_mouse_position() / view_shrink)
	_area.visible = _area_point != Vector3.INF
	if not _area.visible:
		return
	var spell := SpellDB.get_spell(_placing)
	var radius := 0.0
	for i in 3:
		radius = maxf(radius, SpellDB.effect_radius(spell, i, _player.combatant))
	radius = maxf(radius, 1.0)
	# The ring's band is the outer part of its texture: scaled so its outer
	# edge is the spell's radius.
	_place_ring(_area_point, radius, _area)
	_area_turn = fposmod(_area_turn + deg_to_rad(AREA_TURN_SPEED) * get_process_delta_time(), TAU)
	_area.global_rotation = Vector3(0.0, _area_turn, 0.0)
	var in_range := _player.global_position.distance_to(_area_point) <= SpellDB.spell_range(spell, _player.combatant)
	_area.modulate = AREA_COLOR if in_range else AREA_OUT_OF_RANGE_COLOR


## Puts every mesh under a unit on UNIT_RENDER_LAYER, out of the ring's way.
static func mark_unit(node: Node) -> void:
	if node is VisualInstance3D:
		(node as VisualInstance3D).layers = UNIT_RENDER_LAYER
	for child in node.get_children():
		mark_unit(child)


## A white ring on clear, its edges hard (pixel art), for the decal.
static func _make_ring_texture() -> ImageTexture:
	var size := RING_TEXTURE_SIZE
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := size / 2.0
	for y in size:
		for x in size:
			var r := Vector2(x + 0.5 - half, y + 0.5 - half).length() / half * RING_OUTER
			# Clear pixels black too: the glow (emission) ignores alpha. The
			# edges are dark, so the band shows on bright ground.
			var color := Color(0, 0, 0, 0)
			if r >= RING_INNER and r <= RING_OUTER:
				color = Color.WHITE if r >= RING_INNER + RING_EDGE and r <= RING_OUTER - RING_EDGE else Color(0, 0, 0, 0.85)
			image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)


## The area ring's texture: white on clear (tinted by the decal's modulate),
## its edges hard (pixel art). Each pixel's colour is scaled by its alpha, as
## the glow (emission) ignores alpha.
static func _make_area_texture() -> ImageTexture:
	var size := AREA_TEXTURE_SIZE
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := size / 2.0
	var sector := TAU / AREA_SPOKES
	for y in size:
		for x in size:
			var offset := Vector2(x + 0.5 - half, y + 0.5 - half) / half
			var r := offset.length()
			var alpha := 0.0
			if r <= 1.0:
				alpha = AREA_FILL
				# How far round from the nearest spoke, as a share of half a sector.
				var angle := fposmod(offset.angle(), sector)
				var from_spoke := minf(angle, sector - angle)
				var between := absf(from_spoke - sector / 2.0)
				# The outline, with a dark line inside it so it shows on bright ground.
				if r >= 1.0 - AREA_OUTLINE:
					alpha = 1.0
				elif r >= 1.0 - AREA_OUTLINE * 1.8:
					alpha = 0.0
				# Spokes: widest at the rim, narrowing to a point at AREA_SPOKE_INNER.
				elif r >= AREA_SPOKE_INNER:
					var t := (r - AREA_SPOKE_INNER) / (1.0 - AREA_SPOKE_INNER)
					if from_spoke * r <= AREA_SPOKE_WIDTH * 0.5 * t:
						alpha = 0.85
					# Notches between the spokes: small wedges pointing in from the rim.
					elif r >= 1.0 - AREA_OUTLINE * 1.8 - AREA_NOTCH_DEPTH and between * r <= (r - (1.0 - AREA_OUTLINE * 1.8 - AREA_NOTCH_DEPTH)) * 0.6:
						alpha = 0.85
					# Arcs between the spokes, partway in.
					elif absf(r - AREA_ARCS) <= AREA_OUTLINE * 0.6 and between * r <= AREA_ARC_LENGTH * 0.5:
						alpha = 0.75
				# The hub: a small ring round the middle.
				elif absf(r - AREA_HUB) <= AREA_OUTLINE * 0.8:
					alpha = 0.9
			image.set_pixel(x, y, Color(alpha, alpha, alpha, alpha))
	return ImageTexture.create_from_image(image)


func _set_ring_color(color: Color) -> void:
	_ring.modulate = color


## Whether the target is fighting the player: being auto-attacked, or chasing.
func in_combat_with_target() -> bool:
	var enemy := target as Enemy
	if enemy == null or not enemy.combatant.is_alive():
		return false
	return _player.combatant.attack_target == enemy.combatant or (enemy.state == Enemy.State.CHASE and enemy.threat.has(_player.combatant))


## The corpse the player clicked on (targeted while dead).
var _picked_corpse: Enemy


func _process(delta: float) -> void:
	if _placing != 0:
		_update_area()
	# A target removed from the world (a deleted bot, a spawned creature gone).
	if target != null and not is_instance_valid(target):
		target = null
	# A creature dying while targeted drops the target; a corpse clicked on
	# stays targeted until it's gone (skinned and emptied, or respawned).
	if target is Enemy and not (target as Enemy).combatant.is_alive() and (target != _picked_corpse or not target.visible):
		set_target(null)
	if _picked_corpse and (not is_instance_valid(_picked_corpse) or target != _picked_corpse):
		_picked_corpse = null
	_ring.visible = target != null
	if target:
		var feet := target.get_global_transform_interpolated().origin
		# As big as the target is drawn (big creatures, elites and bosses).
		var visual := target.get_node_or_null("Visual") as Node3D
		var size := clampf(visual.scale.x, 0.8, 2.0) if visual else 1.0
		var camera := _player.get_viewport().get_camera_3d()
		if camera:
			var far := clampf((camera.global_position.distance_to(target.global_position) - FAR_START) / FAR_SPAN, 0.0, 1.0)
			size *= lerpf(1.0, FAR_GROWTH, far)
		_place_ring(feet, RING_OUTER * size)
		if in_combat_with_target():
			# Flashes between bright and dark red.
			_flash_time += delta
			var pulse := 0.5 + 0.5 * cos(_flash_time * TAU * COMBAT_FLASH_RATE)
			_set_ring_color(HOSTILE_COLOR.darkened(0.7).lerp(Color(1, 0.25, 0.2), pulse))
		else:
			_flash_time = 0.0
			_set_ring_color(reaction_color(target))


## Puts the ring on the ground under the target: a thin box about the ground
## the target stands on (found straight down from its feet), only as deep as
## the ground's slope needs across the ring, so nothing above the ground (a
## counter it stands behind, a roof over it) is painted.
func _place_ring(feet: Vector3, radius: float, decal: Decal = null) -> void:
	if decal == null:
		decal = _ring
	var ground := feet
	var rise := 0.0
	var space := _player.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 0.5, feet + Vector3.DOWN * RING_REACH, WORLD_LAYER)
	var hit := space.intersect_ray(query)
	if not hit.is_empty():
		ground = hit.position
		# How much the ground rises or falls from the middle to the ring's edge.
		var normal: Vector3 = hit.normal
		rise = radius * tan(acos(clampf(normal.y, 0.05, 1.0)))
	var reach := RING_GROUND_SLACK + minf(rise, RING_REACH)
	decal.global_position = ground
	decal.size = Vector3(radius * 2.0, reach * 2.0, radius * 2.0)
