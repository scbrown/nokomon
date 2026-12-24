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

var world: ExplorationWorld
var _images: Dictionary[Texture2D, Image] = {}


func _physics_process(delta: float) -> void:
	var near := Rect2(world.player.global_position - SIGHT, SIGHT * 2)
	var bodies: Array[Array] = []
	for who: Node2D in get_tree().get_nodes_in_group(SEEN):
		if near.has_point(who.global_position) and who.is_visible_in_tree() and who.self_modulate.a > 0.0:
			bodies.append([who.global_position.y, _body_of(who), who.z_index])
	var tall := get_tree().get_nodes_in_group(TALL)
	var hiding := {}
	for thing: Node2D in tall:
		if near.has_point(thing.global_position) and bodies.any(func(body: Array) -> bool: return body[2] <= thing.z_index and body[0] < thing.global_position.y and hides(thing, body[1])):
			hiding[thing.global_position] = true
	for thing: Node2D in tall:
		var wanted := OPACITY if hiding.has(thing.global_position) else 1.0
		if not is_equal_approx(thing.modulate.a, wanted):
			thing.modulate.a = move_toward(thing.modulate.a, wanted, FADE_SPEED * delta)


static func _body_of(who: Node2D) -> Rect2:
	if who.has_method(&"body"):
		return who.body()
	var body := PlayerController.BODY
	return Rect2(who.global_position + body.position * ExplorationWorld.PIXEL, body.size * ExplorationWorld.PIXEL)


## Whether too much of this body is under the picture of a thing in front of it.
func hides(thing: Node2D, body: Rect2) -> bool:
	# What lies flat on the ground is under everybody.
	if thing.z_index < 0 or not thing.is_visible_in_tree() or not _area(thing).intersects(body):
		return false
	var covered := 0
	for y in POINTS.y:
		for x in POINTS.x:
			if _is_drawn_at(thing, body.position + body.size * (Vector2(x, y) + Vector2.ONE / 2) / Vector2(POINTS)):
				covered += 1
	return covered > COVERED_AT_MOST


func _area(thing: Node2D) -> Rect2:
	if thing is TileMapLayer:
		var cells := Rect2((thing as TileMapLayer).get_used_rect())
		var size := Vector2((thing as TileMapLayer).tile_set.tile_size)
		var area := Rect2(cells.position * size, cells.size * size).grow_individual(-TILE_INSET, 0, -TILE_INSET, 0)
		return thing.global_transform * area
	return thing.global_transform * Rect2(thing.offset, _texture(thing).get_size())


func _is_drawn_at(thing: Node2D, place: Vector2) -> bool:
	if thing is TileMapLayer:
		return _area(thing).has_point(place)
	var texture := _texture(thing)
	if not _images.has(texture):
		_images[texture] = texture.get_image()
	var pixel := Vector2i((thing.global_transform.affine_inverse() * place - Vector2(thing.offset)).floor())
	var image := _images[texture]
	return Rect2i(Vector2i.ZERO, image.get_size()).has_point(pixel) and image.get_pixelv(pixel).a > 0.5


func _texture(thing: Node2D) -> Texture2D:
	if thing is AnimatedSprite2D:
		return thing.sprite_frames.get_frame_texture(thing.animation, thing.frame)
	return (thing as Sprite2D).texture
