class_name WorldArt
extends RefCounted
## Puts pictures into the world at its one pixel size.

const GENERATED := "res://assets/gen/%s.png"
const PEOPLE := "res://assets/people/%s_frames.tres"
## Everybody's shadow is in this group.
const SHADOWS := &"ground_shadows"
## Between a person or a thing and the mark over it.
const MARK_GAP := 6
## Half the size of the shadow of a person or the familiar, in source pixels.
const SHADOW_RADII := Vector2i(7, 3)
const SIGN_LETTERS: LabelSettings = preload("res://src/ui/theme/sign_letters.tres")
const EARTH: Array[Color] = [Color("#926741"), Color("#bd8b57"), Color("#5a4534")]
## A clod of earth is in the air for so long.
const CLOD_SECONDS := 0.45
const CLODS := 14


## Something that stands. `feet` is the middle of its lower edge, and the world
## sorts by it, so the parent needs `y_sort_enabled`.
static func stand(parent: Node2D, texture: Texture2D, feet: Vector2) -> Sprite2D:
	var sprite := lay(parent, texture, feet)
	sprite.offset = Vector2(-texture.get_width() / 2.0, -texture.get_height())
	if texture.get_height() >= SeeThrough.LOWEST:
		sprite.add_to_group(SeeThrough.TALL)
	return sprite


## The place for a mark over something that stands, and over somebody whose feet are here.
static func over(sprite: Sprite2D) -> Vector2:
	return sprite.global_position + Vector2(0, sprite.offset.y * sprite.global_scale.y - MARK_GAP)


static func over_person(feet: Vector2) -> Vector2:
	return feet + Vector2(0, (PlayerController.FEET - 12) * ExplorationWorld.PIXEL - MARK_GAP)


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


## Words that stand on the world itself, with the middle of their line at `at`.
static func draw_words(canvas: CanvasItem, at: Vector2, text: String) -> void:
	var corner := at - Vector2(450, 0)
	for index in SIGN_LETTERS.stacked_shadow_count:
		_draw_line(canvas, corner + SIGN_LETTERS.get_stacked_shadow_offset(index), text, SIGN_LETTERS.get_stacked_shadow_color(index))
	_draw_line(canvas, corner, text, SIGN_LETTERS.font_color)


static func _draw_line(canvas: CanvasItem, at: Vector2, text: String, color: Color) -> void:
	canvas.draw_string(SIGN_LETTERS.font, at, text, HORIZONTAL_ALIGNMENT_CENTER, 900, SIGN_LETTERS.font_size, color)


## Earth that flies while somebody digs at `from`, after so many seconds of it.
## `side` is -1 or 1, the way it is thrown.
static func draw_clods(canvas: CanvasItem, from: Vector2, side: float, seconds: float) -> void:
	var pixel := float(ExplorationWorld.PIXEL)
	for index in CLODS:
		var since := seconds - index * CLOD_SECONDS / CLODS
		if since < 0.0:
			continue
		var way := fmod(since, CLOD_SECONDS) / CLOD_SECONDS
		var far := 30.0 + 13.0 * (index % 4)
		var high := 42.0 + 15.0 * (index % 3)
		var at := from + Vector2(side * far * way, -4.0 * high * way * (1.0 - way))
		var size := Vector2.ONE * pixel * (1 if index % 3 == 0 else 2)
		canvas.draw_rect(Rect2(at.snappedf(pixel), size), EARTH[index % EARTH.size()])


static func generated(asset: String) -> Texture2D:
	return load(GENERATED % asset)


static func _add(parent: Node2D, sprite: Node2D) -> void:
	sprite.scale = Vector2.ONE * ExplorationWorld.PIXEL
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(sprite)
