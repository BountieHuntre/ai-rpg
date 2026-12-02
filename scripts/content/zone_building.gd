@tool
class_name ZoneBuilding
extends Resource
## A building moved from where the zone's code puts it (a BuildingKit piece
## by its id, "Priory/Buildings:3", or a baked solid, "Camp/tipi_light:0"):
## turned about its middle and slid along the ground, rising and falling with
## it. Made by dragging a building in the editor (addons/zone_editor); delete
## it to put the building back.

## The building's id (BuildingKit and Zone.place_baked give them).
@export var id := "":
	set(value):
		id = value
		resource_name = value
## Its middle where the code puts it (x, z), which it turns about.
@export var pivot := Vector2.ZERO
## How far it's moved (x, z yards).
@export var offset := Vector2.ZERO
## Degrees turned about its middle (counterclockwise seen from above).
@export_range(-360.0, 360.0, 0.5) var turn := 0.0
## Yards raised over the ground's rise or fall between its two places.
@export var lift := 0.0


## Its move in the world, the ground's height given by `ground` (f(x, z)).
func move(ground: Callable) -> Transform3D:
	var to := pivot + offset
	var rise: float = lift
	if ground.is_valid() and offset != Vector2.ZERO:
		rise += float(ground.call(to.x, to.y)) - float(ground.call(pivot.x, pivot.y))
	return Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Vector3(to.x, rise, to.y)) \
		* Transform3D(Basis(), Vector3(-pivot.x, 0, -pivot.y))
