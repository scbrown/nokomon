class_name WorldFeature
extends Node2D
## One thing in the world that draws and runs itself: the clinic, a pool, a
## rival. Every script in src/world/features/ is one. ExplorationWorld finds it
## there, so adding a feature edits no other file.

## No place at all: here nobody would answer.
const NOBODY := Vector2.INF
const EVERYWHERE := Rect2(-1e6, -1e6, 2e6, 2e6)

var session: GameSession
var world: ExplorationWorld
var dialogue: DialogueBox
## mark_over() has an answer only for places in here. In every frame the world asks only those
## features for a mark that may have one, so set it in setup() where that is easily said.
var marks_in := EVERYWHERE


## Called once, in the tree, after the fields above are set and any save is
## loaded.
func setup() -> void:
	pass


## Battle somebody who waits in the world. A defeat is remembered, so that the
## guide does not send the same party there again.
func wins_against(encounter: EncounterDefinition, opponents: Array[CreatureInstance]) -> bool:
	var margin_before := Readiness.margin(session.party, opponents)
	var result := await world.battle(opponents, encounter.kind)
	if result == &"lost":
		Readiness.note_defeat(session.world_state, encounter, margin_before)
		session.save()
	return result == &"won"


## The player pressed the interact key. Return true if this feature took it.
## `_player_position` is where the player stands or, when nobody answers there, a place
## a little ahead of them.
## This must answer at once, so do anything that awaits in another function.
func interact(_player_position: Vector2) -> bool:
	return false


## Where the mark hangs over whoever would take the key from here, or NOBODY.
func mark_over(_player_position: Vector2) -> Vector2:
	return NOBODY


## Where whoever answers at `place`, under this mark, is measured from: features and wild
## creatures alike by where they stand, and the nearest to the player answers. By default
## that is below the mark, as below a person's.
func answers_from(_player_position: Vector2, _place: Vector2, mark: Vector2) -> Vector2:
	return mark - WorldArt.over_person(Vector2.ZERO)


## Which one of this feature answers at `place`, where one feature holds several who talk,
## such as the people of the farms. Whoever has just talked is known by it and keeps quiet for
## a moment, while a neighbour in the same feature still answers at once. Empty means the
## feature itself.
func answerer(_place: Vector2) -> StringName:
	return &""


## True while this feature is in the middle of something, such as a fade through a door, and
## takes every press that nobody with a mark takes. It has no mark meanwhile.
func is_busy() -> bool:
	return false


## True for somebody who may stand within reach of another feature, and is meant then.
func answers_first() -> bool:
	return false


## True for somebody who is always near, and is meant only when nobody else is.
func answers_last() -> bool:
	return false


## Where a saved game goes on that was closed at this place, if it cannot be there.
func wakes_at(place: Vector2) -> Vector2:
	return place


## True where the player may not walk now.
func blocks(_position_value: Vector2) -> bool:
	return false
