class_name WorldArt
extends RefCounted
## Puts pictures into the world at its one pixel size.

const GENERATED := "res://assets/gen/%s.png"
const PEOPLE := "res://assets/people/%s_frames.tres"


## Something that stands. `feet` is the middle of its lower edge, and the world
## sorts by it, so the parent needs `y_sort_enabled`.
static func stand(parent: Node2D, texture: Texture2D, feet: Vector2) -> Sprite2D:
	var sprite := lay(parent, texture, feet)
	sprite.offset = Vector2(-texture.get_width() / 2.0, -texture.get_height())
	return sprite


## Something flat, by its upper left corner.
static func lay(parent: Node2D, texture: Texture2D, corner: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.position = corner
	_add(parent, sprite)
	return sprite


static func person(parent: Node2D, id: String, feet: Vector2, animation := &"idle_down") -> AnimatedSprite2D:
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = load(PEOPLE % id)
	sprite.position = feet
	sprite.offset = Vector2(0, PlayerController.FEET)
	_add(parent, sprite)
	sprite.play(animation)
	return sprite


static func generated(asset: String) -> Texture2D:
	return load(GENERATED % asset)


static func _add(parent: Node2D, sprite: Node2D) -> void:
	sprite.scale = Vector2.ONE * ExplorationWorld.PIXEL
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(sprite)
