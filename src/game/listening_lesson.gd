class_name ListeningLesson
extends RefCounted
## How the familiar learns to listen: by taking turns with Antlermoth, once that is calm.
## It lowers its crown, and that is its turn, in which everybody stands still. It lifts the
## crown, and then it is the player's: a step, and still again. Only rules: no nodes, no
## input. Nothing can be lost. Whoever moves in its turn only makes it begin that turn anew.

enum Turn { NOBODYS, ITS, YOURS }

const ROUNDS := 3
## Whoever stands beside it for so long has begun.
const BEGINS_AFTER := 1.0
const ITS_SECONDS := 2.5
## After their step the player stands still again for so long.
const SETTLED := 0.6

var turn := Turn.NOBODYS
## Finished rounds. The familiar looks on in the first, tries in the second, and does it
## along in the third.
var rounds := 0
## The player has moved in its turn, and it has begun again.
var was_broken := false
## Of this turn, or before the first one.
var seconds := 0.0
var _has_stepped := false


## True once, when the last round is over.
func advance(delta: float, is_near: bool, is_moving: bool) -> bool:
	if not is_near:
		_enter(Turn.NOBODYS)
		was_broken = false
		return false
	match turn:
		Turn.NOBODYS:
			seconds = 0.0 if is_moving else seconds + delta
			if seconds >= BEGINS_AFTER:
				_enter(Turn.ITS)
		Turn.ITS:
			if is_moving:
				was_broken = true
				seconds = 0.0
			else:
				seconds += delta
				if seconds >= ITS_SECONDS:
					was_broken = false
					_enter(Turn.YOURS)
		Turn.YOURS:
			if is_moving:
				_has_stepped = true
				seconds = 0.0
			elif _has_stepped:
				seconds += delta
				if seconds >= SETTLED:
					rounds += 1
					_enter(Turn.ITS if rounds < ROUNDS else Turn.NOBODYS)
					return rounds == ROUNDS
	return false


func _enter(next: Turn) -> void:
	turn = next
	seconds = 0.0
	_has_stepped = false
