class_name SeeThrough
extends Node
## Nobody is hidden behind something tall: it becomes see-through while the player or
## a creature stands behind it, and so does everything else in front of them there. WorldArt.stand() puts everything tall into TALL. Who
## must be seen is in SEEN. Whoever is not as large as a person has a `body()`, the area
## of its picture in the world.
##
## A creature in front of the player becomes see-through in the same way, but only for the
## player: creatures that stand in front of one another stay as they are.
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
## The same of the creatures, by their instance ids, since any of them may be gone at any time.
var _faded_creatures: Dictionary[int, bool] = {}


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
	# By the places of what hides somebody: how much of it may still be drawn.
	var hiding: Dictionary[Vector2, float] = {}
	var seen := get_tree().get_nodes_in_group(SEEN)
	var creatures: Array[Tall] = []
	for who: Node2D in seen:
		if near.has_point(who.global_position) and who.is_visible_in_tree() and who.self_modulate.a > 0.0:
			var feet := who.global_position.y
			var layer := who.z_index
			var body := _body_of(who)
			var over: Dictionary[Node2D, PackedInt32Array] = {}
			_find_over(loose, feet, layer, body, near, over)
			if who == world.player:
				creatures = _creatures_at(body, seen)
				_find_over(creatures, feet, layer, body, near, over)
			for square in _squares_of(body):
				if _in_square.has(square):
					_find_over(_in_square[square], feet, layer, body, near, over)
			_fade_over(over, hiding)
	for place in hiding:
		for one: Tall in _at_place.get(place, []) + loose:
			if one.place == place:
				_faded[one.thing] = true
	for one in creatures:
		if hiding.has(one.place):
			_faded_creatures[one.thing.get_instance_id()] = true
	for thing: Node2D in _faded.keys():
		if _fade(thing, hiding.get(thing.global_position, 1.0), delta):
			_faded.erase(thing)
	for id: int in _faded_creatures.keys():
		var creature := instance_from_id(id) as VisibleCreature
		if creature == null or _fade(creature, _wanted_of(creature, hiding), delta):
			_faded_creatures.erase(id)


## One step towards this opacity. True once the thing is whole again.
static func _fade(thing: Node2D, wanted: float, delta: float) -> bool:
	if is_equal_approx(thing.modulate.a, wanted):
		return wanted == 1.0
	thing.modulate.a = move_toward(thing.modulate.a, wanted, FADE_SPEED * delta)
	return false


## Whoever is faint by itself, such as one that stalks the player, needs to fade less.
static func _wanted_of(creature: VisibleCreature, hiding: Dictionary[Vector2, float]) -> float:
	var opacity: float = hiding.get(creature.global_position, 1.0)
	return minf(1.0, opacity / maxf(creature.self_modulate.a, 0.01))


## The creatures whose picture touches this body.
func _creatures_at(body: Rect2, seen: Array[Node]) -> Array[Tall]:
	var creatures: Array[Tall] = []
	for who in seen:
		var creature := who as VisibleCreature
		if creature == null or not creature.is_visible_in_tree() or creature.self_modulate.a == 0.0:
			continue
		var one := Tall.new()
		one.area = _area(creature)
		if one.area.intersects(body):
			one.thing = creature
			one.place = creature.global_position
			creatures.append(one)
	return creatures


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


## Adds all `near` things among these that are drawn over a part of this body, whose feet are
## at `feet` and which is drawn in `layer`: each with the points of the body that it covers.
func _find_over(things: Array, feet: float, layer: int, body: Rect2, near: Rect2, over: Dictionary[Node2D, PackedInt32Array]) -> void:
	for one: Tall in things:
		if feet < one.place.y and one.area.intersects(body) and near.has_point(one.place):
			if not over.has(one.thing) and layer <= one.thing.z_index:
				var points := covered_points(one.thing, body)
				if not points.is_empty():
					over[one.thing] = points


## Things in front of one another add up: where several cover the same point, each lets
## more through, so that all of them together let through as much as one alone. Only a
## body that too much is covered of, by whatever, makes them see-through.
func _fade_over(over: Dictionary[Node2D, PackedInt32Array], hiding: Dictionary[Vector2, float]) -> void:
	var depth := PackedInt32Array()
	depth.resize(POINTS.x * POINTS.y)
	for thing in over:
		for point in over[thing]:
			depth[point] += layers(thing)
	if depth.count(0) >= depth.size() - COVERED_AT_MOST:
		return
	for thing in over:
		var deepest := 1
		for point in over[thing]:
			deepest = maxi(deepest, depth[point])
		var opacity := 1.0 - pow(1.0 - OPACITY, 1.0 / deepest)
		hiding[thing.global_position] = minf(hiding.get(thing.global_position, 1.0), opacity)


## A thing with pictures of its own inside, such as the lit trees over the dark ones of the
## Hollow, draws each of them over whoever stands behind. So does a creature with its hat.
static func layers(thing: Node2D) -> int:
	if thing is VisibleCreature:
		return 1 if thing.cosmetics.is_empty() else 2
	var count := 1
	for child in thing.get_children():
		if (child is TileMapLayer or child is Sprite2D) and child.visible:
			count += 1
	return count


static func _body_of(who: Node2D) -> Rect2:
	if who.has_method(&"body"):
		return who.body()
	var body := PlayerController.BODY
	return Rect2(who.global_position + body.position * ExplorationWorld.PIXEL, body.size * ExplorationWorld.PIXEL)


## Whether too much of this body is under the picture of a thing in front of it.
func hides(thing: Node2D, body: Rect2) -> bool:
	return covered_points(thing, body).size() > COVERED_AT_MOST


## Which of the points of this body the picture of a thing covers, by their numbers.
func covered_points(thing: Node2D, body: Rect2) -> PackedInt32Array:
	var points := PackedInt32Array()
	# What lies flat on the ground is under everybody.
	if thing.z_index < 0 or not thing.is_visible_in_tree():
		return points
	var area := _area(thing)
	if not area.intersects(body):
		return points
	var image: Image = null if thing is TileMapLayer else _image(_texture(thing))
	var to_picture := _to_picture(thing)
	for y in POINTS.y:
		for x in POINTS.x:
			var place := body.position + body.size * (Vector2(x, y) + Vector2.ONE / 2) / Vector2(POINTS)
			if area.has_point(place) if image == null else _is_drawn(image, to_picture * place):
				points.append(y * POINTS.x + x)
	return points


## From the world to the pixels of the picture of a thing.
static func _to_picture(thing: Node2D) -> Transform2D:
	var to_thing := thing.global_transform.affine_inverse()
	if thing is TileMapLayer:
		return to_thing
	if thing is VisibleCreature:
		return thing.to_picture() * to_thing
	return to_thing.translated(-thing.offset)


func _area(thing: Node2D) -> Rect2:
	if thing is VisibleCreature:
		# All of its picture, which is the same whichever way it looks.
		return thing.global_transform * thing.texture_rect()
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
	if thing is VisibleCreature:
		return thing.creature_texture
	if thing is AnimatedSprite2D:
		return thing.sprite_frames.get_frame_texture(thing.animation, thing.frame)
	return (thing as Sprite2D).texture
