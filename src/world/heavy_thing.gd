class_name HeavyThing
extends RefCounted
## Something heavy in the way, as rules without nodes. Nobody moves it alone. It gives way
## once two have leaned on it from the same side for long enough. Whoever lets go loses a
## part of that, but not all.

## Seconds of leaning together until it gives.
const SECONDS := 2.4
## Alone it settles back, this much slower.
const SETTLES := 0.5
## Whoever is this near to its side leans on it when they walk against it.
const TOUCH := 12.0
## Whoever leans on it in vain for so long has felt that it does not move.
const HOLDS_AFTER := 0.5
## Source pixels from its lower edge up to the line by which the world sorts it. Whoever
## leans on it from the side is in front of it, and does not make it see-through.
const SORTS_AT := 12

## The middle of its lower edge, in the world. Its base is an ellipse around `middle`,
## counted from here.
var place: Vector2
var middle: Vector2
var radii: Vector2
## The way in which it can be pushed: left, right, up or down.
var way: Vector2
var leaned := 0.0
var _in_vain := 0.0


func _init(at: Vector2, base_middle: Vector2, base_radii: Vector2, pushed: Vector2) -> void:
	place = at
	middle = base_middle
	radii = base_radii
	way = pushed


## Nobody walks through it.
func blocks(position_value: Vector2) -> bool:
	return ((position_value - place - middle) / radii).length_squared() < 1.0


## The position of its picture, which has to hang SORTS_AT lower than its position.
func sorted_place() -> Vector2:
	return place - Vector2(0, SORTS_AT * ExplorationWorld.PIXEL)


func is_touched_from(position_value: Vector2) -> bool:
	return not blocks(position_value) and blocks(position_value + way * TOUCH)


## Whether somebody who stands here and walks this way leans on it.
func is_pushed(from: Vector2, velocity: Vector2) -> bool:
	return velocity.dot(way) > 0.0 and is_touched_from(from)


## Where somebody stands who leans on it, `aside` units away from its middle, and a little
## off it.
func beside(aside: float, off := 6.0) -> Vector2:
	var across := Vector2(absf(way.y), absf(way.x))
	var along := absf(way.dot(radii))
	var width := across.dot(radii)
	var edge := along * sqrt(maxf(0.0, 1.0 - pow(aside / width, 2.0)))
	return place + middle + across * aside - way * (edge + off)


## One step. True at the moment in which it gives way.
func lean(delta: float, together: bool) -> bool:
	leaned = leaned + delta if together else maxf(leaned - delta * SETTLES, 0.0)
	if leaned < SECONDS:
		return false
	leaned = 0.0
	return true


## The same step for whoever leans on it and moves nothing. True once each time, after a
## moment, and again only after they have let go.
func holds(delta: float, in_vain: bool) -> bool:
	var before := _in_vain
	_in_vain = _in_vain + delta if in_vain else 0.0
	return before < HOLDS_AFTER and _in_vain >= HOLDS_AFTER


## The pose in which the familiar leans on it.
func pose() -> String:
	return "push_" + PlayerController.WAYS.find_key(way)
