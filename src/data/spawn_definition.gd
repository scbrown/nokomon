class_name SpawnDefinition
extends Resource
## One wild creature and its place in the world.

## When it is there at all. Whoever does not come always is optional: no hint and no
## step of the story needs them.
enum Comes { ALWAYS, AT_NIGHT, IN_THE_RAIN }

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


@export_group("Time and weather")
@export var comes := Comes.ALWAYS
## The parts of the day in which it sleeps. It can be met then, too.
@export_flags("Morning", "Evening", "Night") var sleeps := 0
## The places its feet go by to where it sleeps, that one last. Empty for whoever sleeps where
## it is. They may lie outside its home, and it walks home the same way.
@export var way_to_bed: Array[Vector2] = []
## The parts of the day in which an aggressive one hunts nobody, but comes and looks.
@export_flags("Morning", "Evening", "Night") var gentle := 0
## Its feet go here when it rains, and it sits there and runs from nobody. Zero for a
## creature that does not mind the rain. It may lie outside its home, and on top of something
## solid: then this creature climbs it.
@export var rain_shelter := Vector2.ZERO

## Asked for in every frame, so it is put together once.
var _fact := &""


func is_about(clock: WorldClock) -> bool:
	match comes:
		Comes.AT_NIGHT:
			return clock.is_night()
		Comes.IN_THE_RAIN:
			return clock.is_raining()
	return true


func is_asleep(clock: WorldClock) -> bool:
	return sleeps & (1 << clock.part()) != 0


func is_gentle(clock: WorldClock) -> bool:
	return gentle & (1 << clock.part()) != 0


func takes_shelter(clock: WorldClock) -> bool:
	return rain_shelter != Vector2.ZERO and clock.is_raining()


## The WorldState key that is true once this one has joined the player.
func fact() -> StringName:
	if _fact.is_empty():
		_fact = StringName("befriended_%s" % id)
	return _fact
