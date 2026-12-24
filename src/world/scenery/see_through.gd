class_name SeeThrough
extends Node
## Nobody is hidden behind something tall: it becomes see-through while the player or
## a creature stands behind it. WorldArt.stand() puts everything tall into TALL. Who
## must be seen is in SEEN. Whoever is not as large as a person has a `body()`, the area
## of its picture in the world.
##
## Whoever is drawn over the thing, in the air or on a line, is in front of it.
##
## Several parts that stand on the same place, like a tree of the Hollow, are one thing.

const TALL := &"tall_things"
const SEEN := &"always_seen"
## Whatever stands directly in a node of this group stays where it is for good, and so does
## the node. Its picture may change, but not the size of it.
const ROOTED := &"rooted"
## Source pixels. Whatever is lower hides nobody.
const LOWEST := 24
const OPACITY := 0.3
## Opacity that comes or goes in a second.
const FADE_SPEED := 5.0
## Points of a body that are looked at, and how many of them may be covered.
const POINTS := Vector2i(3, 4)
const COVERED_AT_MOST := 2
## Only what is near the player is looked at.
const SIGHT := Vector2(1100, 800)
## Trees made of tiles do not reach this far to the sides, in source pixels.
const TILE_INSET := 8
## The side of a square of the world in which the tall things are looked up, in world units.
const SQUARE := 192.0

var world: ExplorationWorld
var _images: Dictionary[Texture2D, Image] = {}
## All tall things, as they were when the lists below were made.
var _tall: Array[Node] = []
## The rooted ones, by the squares that their pictures touch, and by their places.
var _in_square: Dictionary[Vector2i, Array] = {}
var _at_place: Dictionary[Vector2, Array] = {}
## The others may move at any time, so each frame looks where they are.
var _loose: Array[Tall] = []
## Whatever is not quite opaque now.
var _faded: Dictionary[Node2D, bool] = {}


## A tall thing, where it stands, and the part of the world that its picture covers.
class Tall extends RefCounted:
	var thing: Node2D
	var place: Vector2
	var area: Rect2


func _physics_process(delta: float) -> void:
	var tall := get_tree().get_nodes_in_group(TALL)
	if tall != _tall:
		_sort(tall)
	var near := Rect2(world.player.global_position - SIGHT, SIGHT * 2)
	var loose: Array[Tall] = []
	for one in _loose:
		one.place = one.thing.global_position
		if near.has_point(one.place):
			one.area = _area(one.thing)
			loose.append(one)
	var hiding: Dictionary[Vector2, bool] = {}
	for who: Node2D in get_tree().get_nodes_in_group(SEEN):
		if near.has_point(who.global_position) and who.is_visible_in_tree() and who.self_modulate.a > 0.0:
			var feet := who.global_position.y
			var layer := who.z_index
			var body := _body_of(who)
			_find_hiding(loose, feet, layer, body, near, hiding)
			for square in _squares_of(body):
				if _in_square.has(square):
					_find_hiding(_in_square[square], feet, layer, body, near, hiding)
	for place in hiding:
		for one: Tall in _at_place.get(place, []) + loose:
			if one.place == place:
				_faded[one.thing] = true
	for thing: Node2D in _faded.keys():
		var wanted := OPACITY if hiding.has(thing.global_position) else 1.0
		if not is_equal_approx(thing.modulate.a, wanted):
			thing.modulate.a = move_toward(thing.modulate.a, wanted, FADE_SPEED * delta)
		elif wanted == 1.0:
			_faded.erase(thing)


## Something tall has come or gone.
func _sort(tall: Array[Node]) -> void:
	_tall = tall
	_in_square.clear()
	_at_place.clear()
	_loose.clear()
	_faded.clear()
	for thing: Node2D in tall:
		if thing.modulate.a != 1.0:
			_faded[thing] = true
		var one := Tall.new()
		one.thing = thing
		if not thing.get_parent().is_in_group(ROOTED):
			_loose.append(one)
			continue
		one.place = thing.global_position
		one.area = _area(thing)
		_at_place.get_or_add(one.place, []).append(one)
		for square in _squares_of(one.area):
			_in_square.get_or_add(square, []).append(one)


static func _squares_of(area: Rect2) -> Array[Vector2i]:
	var squares: Array[Vector2i] = []
	var first := Vector2i((area.position / SQUARE).floor())
	var last := Vector2i((area.end / SQUARE).floor())
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			squares.append(Vector2i(x, y))
	return squares


## Adds the places of all `near` things among these that hide this body, whose feet are at `feet`
## and which is drawn in `layer`.
func _find_hiding(things: Array, feet: float, layer: int, body: Rect2, near: Rect2, hiding: Dictionary[Vector2, bool]) -> void:
	for one: Tall in things:
		if feet < one.place.y and one.area.intersects(body) and near.has_point(one.place):
			if not hiding.has(one.place) and layer <= one.thing.z_index and hides(one.thing, body):
				hiding[one.place] = true


static func _body_of(who: Node2D) -> Rect2:
	if who.has_method(&"body"):
		return who.body()
	var body := PlayerController.BODY
	return Rect2(who.global_position + body.position * ExplorationWorld.PIXEL, body.size * ExplorationWorld.PIXEL)


## Whether too much of this body is under the picture of a thing in front of it.
func hides(thing: Node2D, body: Rect2) -> bool:
	# What lies flat on the ground is under everybody.
	if thing.z_index < 0 or not thing.is_visible_in_tree():
		return false
	var area := _area(thing)
	if not area.intersects(body):
		return false
	var image: Image = null if thing is TileMapLayer else _image(_texture(thing))
	var to_picture := thing.global_transform.affine_inverse()
	var covered := 0
	for y in POINTS.y:
		for x in POINTS.x:
			var place := body.position + body.size * (Vector2(x, y) + Vector2.ONE / 2) / Vector2(POINTS)
			if area.has_point(place) if image == null else _is_drawn(image, to_picture * place - Vector2(thing.offset)):
				covered += 1
				if covered > COVERED_AT_MOST:
					return true
	return false


func _area(thing: Node2D) -> Rect2:
	if thing is TileMapLayer:
		var cells := Rect2((thing as TileMapLayer).get_used_rect())
		var size := Vector2((thing as TileMapLayer).tile_set.tile_size)
		var area := Rect2(cells.position * size, cells.size * size).grow_individual(-TILE_INSET, 0, -TILE_INSET, 0)
		return thing.global_transform * area
	return thing.global_transform * Rect2(thing.offset, _texture(thing).get_size())


func _image(texture: Texture2D) -> Image:
	if not _images.has(texture):
		_images[texture] = texture.get_image()
	return _images[texture]


static func _is_drawn(image: Image, place: Vector2) -> bool:
	var pixel := Vector2i(place.floor())
	return Rect2i(Vector2i.ZERO, image.get_size()).has_point(pixel) and image.get_pixelv(pixel).a > 0.5


func _texture(thing: Node2D) -> Texture2D:
	if thing is AnimatedSprite2D:
		return thing.sprite_frames.get_frame_texture(thing.animation, thing.frame)
	return (thing as Sprite2D).texture
