class_name SpawnDefinition
extends Resource
## One wild creature and its place in the world.

@export var id: StringName
## A CreatureDefinition ID. Its `behavior` decides how it treats the player.
@export var creature: StringName
@export var position: Vector2
## Its feet never leave this area. Keep it out of the settlement, the Hollow and
## the places of world features.
@export var home: Rect2
## False for a creature that a world feature moves, such as Brackenewt.
@export var roams := true
## How long it stays away after an encounter that did not befriend it.
@export var return_seconds := 60.0
## The spawn that has to be befriended before this one appears, or empty.
@export var after: StringName


## The WorldState key that is true once this one has joined the player.
func fact() -> StringName:
	return StringName("befriended_%s" % id)
