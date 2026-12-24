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
## Words in the world are no wider than this, nor than the view without its edges.
const WIDEST_WORDS := 900.0
const WORDS_MARGIN := 24.0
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


## Over something that has its feet here and is so many source pixels high.
static func over_height(feet: Vector2, height: int) -> Vector2:
	return feet - Vector2(0, height * ExplorationWorld.PIXEL + MARK_GAP)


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


## Words that stand on the world itself, with the middle of their first line at `at`.
static func draw_words(canvas: CanvasItem, at: Vector2, text: String) -> void:
	var place := words_place(text, at, canvas.get_global_transform_with_canvas().affine_inverse() * canvas.get_viewport_rect())
	for index in SIGN_LETTERS.stacked_shadow_count:
		_draw_lines(canvas, place, SIGN_LETTERS.get_stacked_shadow_offset(index), text, SIGN_LETTERS.get_stacked_shadow_color(index))
	_draw_lines(canvas, place, Vector2.ZERO, text, SIGN_LETTERS.font_color)


static func _draw_lines(canvas: CanvasItem, place: Rect2, offset: Vector2, text: String, color: Color) -> void:
	canvas.draw_multiline_string(
		SIGN_LETTERS.font, place.position + offset, text, HORIZONTAL_ALIGNMENT_CENTER, place.size.x, SIGN_LETTERS.font_size, -1, color
	)


## Where these words go: around `at`, but never over an edge of the view, in more lines
## if they have to be. The size is that of all their lines.
static func words_place(text: String, at: Vector2, view: Rect2) -> Rect2:
	var room := minf(WIDEST_WORDS, view.size.x - 2 * WORDS_MARGIN)
	var size := SIGN_LETTERS.font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, room, SIGN_LETTERS.font_size).ceil()
	var side := maxf(0.0, (view.size.x - size.x) / 2 - WORDS_MARGIN)
	var middle := clampf(at.x, view.get_center().x - side, view.get_center().x + side)
	return Rect2(Vector2(roundf(middle - size.x / 2), at.y), size)


## The same for a label with SIGN_LETTERS. `at` is a place in the world, over its middle.
static func place_words(label: Label, at: Vector2) -> void:
	var place := words_place(label.text, at, view_of(label))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	if label.size != place.size:
		label.size = place.size
		# Only with the new width does it know how many lines there are.
		label.size = place.size
	if label.global_position != place.position:
		label.global_position = place.position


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
