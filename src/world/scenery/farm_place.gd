class_name FarmPlace
extends RefCounted
## What stands where on a place of the farms. Only data: FarmScenery draws it.

## The ground, one letter for every place where four tiles meet, 96 units apart:
## E earth, F forest floor, P path, M meadow, S ploughed soil, T stubble, B barley.
## The field across the old path has small letters, see FIELD_SOWN and FIELD_LEFT.
var ground: Array[String] = []
## Tiles with a ditch.
var ditches: Array[Vector2i] = []
## Picture, and where its lower middle stands, in source pixels.
var always: Array[Array] = []
var when_sown: Array[Array] = []
var when_left: Array[Array] = []
var when_closed: Array[Array] = []
var when_open: Array[Array] = []

const FIELD_SOWN := {"b": "B", "m": "B", "p": "B"}
const FIELD_LEFT := {"b": "T", "m": "M", "p": "P"}


func corners(sown: bool) -> Array[String]:
	var letters := FIELD_SOWN if sown else FIELD_LEFT
	var result: Array[String] = []
	for row in ground:
		for letter: String in letters:
			row = row.replace(letter, letters[letter])
		result.append(row)
	return result


func things(sown: bool, underpass: bool) -> Array[Array]:
	return always + (when_sown if sown else when_left) + (when_open if underpass else when_closed)


## In world units.
func size() -> Vector2i:
	return Vector2i(ground[0].length() - 1, ground.size() - 1) * FarmGround.TILE
