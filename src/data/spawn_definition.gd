class_name SpawnDefinition
extends Resource
## One wild creature and its place in the world.

@export var id: StringName
## A CreatureDefinition ID. Its `behavior` decides how it treats the player.
@export var creature: StringName
@export var position: Vector2
## Where that is, in a few words that go on from the name of the creature: "just
## east of town". Needed for whoever is won over with a treat.
@export var whereabouts: String
## The first one here has the lowest level. Whenever one is defeated, the next is
## one level higher, up to the highest.
@export_range(1, 20) var lowest_level := 1
@export_range(1, 20) var highest_level := 1
## Its feet never leave this area. Keep it out of the settlement, the Hollow and
## the places of world features.
@export var home: Rect2
## False for a creature that a world feature moves, such as Brackenewt.
@export var roams := true
## How long it stays away after an encounter that did not befriend it.
@export var return_seconds := 60.0
## The spawn that has to be befriended before this one appears, or empty.
@export var after: StringName
## Another one moves in even when this one was befriended, so that there is always
## somebody to meet.
@export var always_another := false


## The WorldState key that is true once this one has joined the player.
func fact() -> StringName:
	return StringName("befriended_%s" % id)
