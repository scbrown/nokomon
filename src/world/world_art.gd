class_name WorldArt
extends RefCounted
## Puts pictures into the world at its one pixel size.

const GENERATED := "res://assets/gen/%s.png"
const PEOPLE := "res://assets/people/%s_frames.tres"
## Everybody's shadow is in this group.
const SHADOWS := &"ground_shadows"
## Half the size of the shadow of a person or the familiar, in source pixels.
const SHADOW_RADII := Vector2i(7, 3)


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
	cast_shadow(sprite, PlayerController.GROUND)
	play(sprite, animation)
	return sprite


## Show this animation. Unlike AnimatedSprite2D.play() this may be called in every
## step: nothing is drawn anew while the picture stays the same.
static func play(sprite: AnimatedSprite2D, animation: StringName) -> void:
	var moves := sprite.sprite_frames.get_frame_count(animation) > 1
	if sprite.animation == animation and sprite.is_playing() == moves:
		return
	sprite.play(animation)
	if not moves:
		sprite.pause()


## Whether a place in the world is in the window, or not further than this from it.
## What nobody can see need not move, for that would draw the whole window anew.
static func is_near_view(canvas: CanvasItem, place: Vector2, distance: float) -> bool:
	return view_of(canvas).grow(distance).has_point(place)


## The part of the world that is in the window.
static func view_of(canvas: CanvasItem) -> Rect2:
	return canvas.get_canvas_transform().affine_inverse() * canvas.get_viewport_rect()


## A small shadow behind somebody who is 24 pixels tall. `ground` is the lower edge
## of their feet, counted from their position in source pixels.
static func cast_shadow(sprite: AnimatedSprite2D, ground: int) -> Node2D:
	var shadow := Node2D.new()
	shadow.name = "Shadow"
	shadow.show_behind_parent = true
	shadow.add_to_group(SHADOWS)
	shadow.draw.connect(func() -> void:
		for row in VisibleCreature.shadow_rows(Vector2(0, ground - 1), SHADOW_RADII, 1):
			shadow.draw_rect(row, VisibleCreature.SHADOW)
	)
	sprite.add_child(shadow)
	return shadow


static func generated(asset: String) -> Texture2D:
	return load(GENERATED % asset)


static func _add(parent: Node2D, sprite: Node2D) -> void:
	sprite.scale = Vector2.ONE * ExplorationWorld.PIXEL
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(sprite)
