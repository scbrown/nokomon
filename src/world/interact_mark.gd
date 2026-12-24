class_name InteractMark
extends Node2D
## A small mark over whoever would answer if the player pressed the interact key now.
## It points down and nods, so that nobody takes it for the sign of a creature.

## One letter for each source pixel; # is drawn.
const PICTURE: Array[String] = ["#######", ".#####.", "..###..", "...#..."]
const NOD_SECONDS := 0.8

var world: ExplorationWorld
var _seconds := 0.0


func _ready() -> void:
	# Over the dark of the Hollow and the signs of creatures.
	z_index = 5
	hide()


func _process(delta: float) -> void:
	var place := world.mark_place() if world.player.input_enabled else WorldFeature.NOBODY
	visible = place != WorldFeature.NOBODY
	if not visible:
		_seconds = 0.0
		return
	_seconds += delta
	var nod := ExplorationWorld.PIXEL if fmod(_seconds, NOD_SECONDS) > NOD_SECONDS / 2 else 0
	place = place.snappedf(ExplorationWorld.PIXEL) + Vector2(0, nod)
	if place != position:
		position = place


func _draw() -> void:
	var corner := Vector2(-floorf(PICTURE[0].length() / 2.0), -PICTURE.size() - 1)
	for color: Color in [CreatureSign.OUTLINE, CreatureSign.GOLD]:
		for y in PICTURE.size():
			for x in PICTURE[y].length():
				if PICTURE[y][x] == "#":
					var pixel := Rect2(corner + Vector2(x, y), Vector2.ONE).grow(1 if color == CreatureSign.OUTLINE else 0)
					draw_rect(Rect2(pixel.position * ExplorationWorld.PIXEL, pixel.size * ExplorationWorld.PIXEL), color)
