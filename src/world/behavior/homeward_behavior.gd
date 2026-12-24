class_name HomewardBehavior
extends CreatureBehavior
## Goes home at the end of its night, along the same way every time, and lets nobody
## hold it up. Whoever lends it to a creature sets `due` in every step.

const SPEED := 90.0

## Where it should be by now.
var due: Vector2


func _init(around: Rect2, start: Vector2) -> void:
	super(around, 0)
	due = start


func _act(delta: float, place: Vector2, _player: PlayerView) -> Vector2:
	return _toward(delta, place, due, SPEED)
