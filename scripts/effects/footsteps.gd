class_name Footsteps
extends Node
## Footstep sounds for a walking character (the player and playerbots): one
## every stride it covers on the ground, grass on grass, dirt on paths,
## stone on cobbles, rock and cave floors, and wood on floors. Only near the
## player: further ones aren't heard.

## Yards between steps, running and walking (a stride's half: each foot).
static var RUN_STRIDE := 2.2
static var WALK_STRIDE := 1.1
## Below this speed (yards a second) it's standing.
static var MOVING_SPEED := 0.5

## How often a far one looks whether it's come near.
static var CHECK_EVERY := 0.5
## A ground layer (dirt, cobbles, rock, forest floor) at least this strong
## under the feet decides the sound, else it's the ground's grass.
static var DIRT_FROM := 0.5
## Higher than the ground by this much it's on a floor or bridge.
static var FLOOR_ABOVE := 0.3
## Footsteps' share of the sounds' volume: your own, and everyone else's
## (louder, as they're further off and fade with it).
static var LOUDNESS := 1.75
static var OTHERS_LOUDNESS := 2.4
## Each ground's steps' volume, as their recordings differ.
static var GRASS_VOLUME := 0.59
static var DIRT_VOLUME := 0.59
static var STONE_VOLUME := 0.59
static var WOOD_VOLUME := 1.0

## What each ground texture sounds like underfoot (tools/textures); any
## other is grass.
const SURFACES := {
	"dirt": "dirt", "forest_floor": "dirt", "cobbles": "stone", "rock": "stone",
	"frozen_dirt": "dirt", "snow_rock": "stone", "red_dirt": "dirt", "sand": "dirt", "red_rock": "stone",
	"mud": "dirt", "dead_leaves": "dirt", "elf_path": "dirt", "moss_floor": "dirt", "blue_rock": "stone",
	"ochre_dirt": "dirt", "tan_rock": "stone",
}

var _unit: CharacterBody3D
var _walked := 0.0
var _last := Vector3.INF
var _near := false
var _own := false
var _check_left := 0.0


func _ready() -> void:
	_unit = get_parent() as CharacterBody3D


func _physics_process(delta: float) -> void:
	_check_left -= delta
	if _check_left <= 0.0:
		_check_left = CHECK_EVERY
		var player := get_tree().get_first_node_in_group("player") as Node3D
		_near = player != null and player.global_position.distance_to(_unit.global_position) < Sfx.STEP_RANGE
		_own = _unit == player
	if not _near or not _unit.is_on_floor():
		_last = Vector3.INF
		return
	var at := _unit.global_position
	var speed := Vector2(_unit.velocity.x, _unit.velocity.z).length()
	if speed < MOVING_SPEED or _last == Vector3.INF:
		_last = at
		return
	var moved := Vector2(at.x - _last.x, at.z - _last.z).length()
	_last = at
	# Moved further than it walks in a step: put there (a teleport, a summon).
	if moved > speed * delta * 2.0 + 0.5:
		_walked = 0.0
		return
	_walked += moved
	var stride := WALK_STRIDE if speed < 4.0 else RUN_STRIDE
	if _walked >= stride:
		_walked = fmod(_walked, stride)
		var surface := _surface(at)
		var volume: float = {"grass": GRASS_VOLUME, "dirt": DIRT_VOLUME, "stone": STONE_VOLUME, "wood": WOOD_VOLUME}.get(surface, 1.0)
		Sfx.play_at("step_" + surface, at, (LOUDNESS if _own else OTHERS_LOUDNESS) * volume)


## grass, dirt, stone or wood: a room's floor (not a round hut's earth) or a
## floor or bridge over the ground is wood, a cave's floor under it stone,
## else the ground's texture there (SURFACES).
func _surface(at: Vector3) -> String:
	for air: Node3D in get_tree().get_nodes_in_group(BuildingKit.DUST_GROUP):
		var size: Vector3 = air.get_meta("size")
		var local := air.global_transform.affine_inverse() * at
		if absf(local.x) <= size.x / 2.0 and absf(local.z) <= size.z / 2.0 and absf(local.y) <= size.y / 2.0 + 0.5:
			return "dirt" if air.get_meta("round", false) else "wood"
	var world := World.current
	var zone: Zone = world.zone_at(at) if world else null
	if zone == null:
		return "dirt"
	var ground := zone.ground_height(at.x, at.z)
	if at.y > ground + FLOOR_ABOVE:
		return "wood"
	if at.y < ground - FLOOR_ABOVE:
		return "stone"
	return SURFACES.get(zone.ground_texture_at(at, DIRT_FROM), "grass")
