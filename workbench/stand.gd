extends Control
## One creature as a battle shows it: on one side, in one pose, in what it wears. The
## battle's own BattleActor draws it. On request the attachment points are marked.

## Screen pixels for a pixel of the battle's view at 1280 x 720, and in the smallest window.
const BATTLE_SIZE := 2
const SMALL := 1
const EDGE := 6.0
const LABEL_HEIGHT := 24.0
const MARK_COLORS: Dictionary[StringName, Color] = {&"head": Color("#ffd16a"), &"neck": Color("#a4d6ad")}
const INK := Color("#172422")

var actor: BattleActor

var _label: Label
var _marks: Control


func _init(
	creature: CreatureInstance, side: int, pose: StringName, words := "", zoom := BATTLE_SIZE, marked := false
) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	actor = BattleActor.new(side, Vector2.ZERO)
	actor.scale = Vector2.ONE * zoom
	actor.view_pixel = zoom
	add_child(actor)
	actor.stand(creature, false)
	# The key frame, which a pose passes through and is told by.
	actor.hold(pose, true)
	if marked:
		_marks = Control.new()
		_marks.mouse_filter = MOUSE_FILTER_IGNORE
		_marks.draw.connect(_draw_marks)
		add_child(_marks)
	if not words.is_empty():
		_label = InventoryScreen.make_label(&"SmallLabel")
		_label.text = words
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(_label)


func _ready() -> void:
	custom_minimum_size = room()


## The marks go with the idle frames.
func _process(_delta: float) -> void:
	if _marks != null and is_visible_in_tree():
		_marks.queue_redraw()


## The room that the creature and what it wears need, with its feet in the middle. What it
## wears has a place only in the tree.
func room() -> Vector2:
	var drawn := _drawn_rect()
	var half := maxf(-drawn.position.x, drawn.end.x) + EDGE
	var words := 0.0 if _label == null else _label.get_minimum_size().x
	return Vector2(maxf(half * 2, words), -drawn.position.y + EDGE * 2 + (LABEL_HEIGHT if _label != null else 0.0)).ceil()


## All cells of a row have one size, so that everybody stands on one line.
func _notification(what: int) -> void:
	if what != NOTIFICATION_RESIZED:
		return
	var ground := size.y - EDGE - (LABEL_HEIGHT if _label != null else 0.0)
	actor.position = Vector2(size.x / 2, ground).round()
	if _label != null:
		_label.position = Vector2(0, size.y - LABEL_HEIGHT)
		_label.size = Vector2(size.x, LABEL_HEIGHT)


## In screen pixels from the feet.
func _drawn_rect() -> Rect2:
	var used := Rect2(actor.portrait.texture.get_image().get_used_rect())
	var rect := _from_feet(used)
	for placed: Array in actor.portrait.cosmetic_layer.rects():
		rect = rect.merge(_on_portrait(placed[1]))
	return rect


## A part of the present picture, from the feet.
func _from_feet(part: Rect2) -> Rect2:
	var grain := actor.portrait.size / actor.portrait.texture.get_size()
	return _on_portrait(Rect2(part.position * grain, part.size * grain))


## The portrait of the player's creature is mirrored.
func _on_portrait(part: Rect2) -> Rect2:
	var placed := actor.portrait.get_transform() * part
	return Rect2(placed.position * actor.scale, placed.size * actor.scale)


## Where a point is now, from the feet, or null.
func place_of(point: StringName) -> Variant:
	var layer := actor.portrait.cosmetic_layer
	var at: Variant = AttachmentPoints.point(layer.creature_id, layer.animation, layer.frame, point)
	if at == null:
		return null
	var pixel := Vector2(at)
	if layer.moved_picture != null:
		pixel = layer.moved_picture.moved(pixel) + Vector2.ONE * layer.moved_picture.margin
	return _from_feet(Rect2(pixel, Vector2.ONE)).get_center()


func _draw_marks() -> void:
	for point in MARK_COLORS:
		var at: Variant = place_of(point)
		if at != null:
			draw_mark(_marks, actor.position + at, MARK_COLORS[point])


static func draw_mark(canvas: CanvasItem, at: Vector2, color: Color) -> void:
	at = at.round()
	for look: Array in [[INK, 3.0, 10.0], [color, 1.0, 8.0]]:
		var half := Vector2(look[2], look[1])
		canvas.draw_rect(Rect2(at - half, half * 2), look[0])
		half = Vector2(half.y, half.x)
		canvas.draw_rect(Rect2(at - half, half * 2), look[0])
