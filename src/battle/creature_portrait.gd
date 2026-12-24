class_name CreaturePortrait
extends TextureRect

var cosmetic_layer: CosmeticLayer
## The pose it holds instead of its idle frames, or empty.
var pose := &""
## How fast it moves while it stands, see TemperDefinition.
var pace := 1.0

var _definition: CreatureDefinition
var _idle: SpriteFrames
var _elapsed := 0.0
var _frame := 0


## The owner of the game drew two creatures by hand, in finer and many more pixels.
static func is_hand_drawn(definition: CreatureDefinition) -> bool:
	return definition.battle_texture.get_height() > VisibleCreature.LARGEST_PIXEL_ART


func display(definition: CreatureDefinition, worn: Dictionary = {}) -> void:
	_definition = definition
	_idle = definition.battle_idle
	_elapsed = 0.0
	_frame = 0
	pose = &""
	if cosmetic_layer == null:
		cosmetic_layer = CosmeticLayer.new()
		add_child(cosmetic_layer)
	cosmetic_layer.creature_id = definition.id
	cosmetic_layer.cosmetics = worn.duplicate()
	cosmetic_layer.shown = Rect2()
	cosmetic_layer.pixel = 0.0
	set_process(_has_idle())
	_show_frame()


## For a hand-drawn creature, after display(): a pixel of what it wears is `pixel` large,
## as in the creatures beside it. `trimmed` leaves out the wide empty edges of its picture.
func fit_hand_drawn(pixel: float, trimmed := false) -> void:
	cosmetic_layer.pixel = pixel
	if trimmed:
		var drawn := AtlasTexture.new()
		drawn.atlas = texture
		drawn.region = texture.get_image().get_used_rect()
		texture = drawn
		cosmetic_layer.shown = drawn.region


## Another way to stand, with its own "idle" animation.
func take_stance(frames: SpriteFrames) -> void:
	_idle = frames
	_elapsed = 0.0
	_frame = 0
	set_process(true)
	_show_frame()


## Hold one of the poses, or go back to the idle frames with "".
func hold(new_pose: StringName) -> void:
	pose = new_pose
	_show_frame()


func _process(delta: float) -> void:
	if not _has_idle() or not is_visible_in_tree() or not pose.is_empty():
		return
	_elapsed += delta * pace
	var before := _frame
	var duration := _idle.get_frame_duration(&"idle", _frame) / _idle.get_animation_speed(&"idle")
	while _elapsed >= duration:
		_elapsed -= duration
		_frame = (_frame + 1) % _idle.get_frame_count(&"idle")
		duration = _idle.get_frame_duration(&"idle", _frame) / _idle.get_animation_speed(&"idle")
	if _frame != before:
		_show_frame()


func _has_idle() -> bool:
	return _idle != null and _idle.has_animation(&"idle")


## A creature has a picture of its own for each pose, or its one picture is moved.
func _show_frame() -> void:
	var moved: MovedPicture = null
	if not pose.is_empty() and _definition.battle_poses.has(pose):
		texture = _definition.battle_poses[pose]
	elif not pose.is_empty() and _definition.battle_texture != null:
		moved = MovedPicture.of(_definition.battle_texture, pose)
		texture = moved.texture
	elif _has_idle():
		texture = _idle.get_frame_texture(&"idle", _frame)
	else:
		texture = _definition.battle_texture
	cosmetic_layer.moved_picture = moved
	cosmetic_layer.texture_size = texture.get_size() if texture != null else Vector2.ZERO
	cosmetic_layer.animation = pose if not pose.is_empty() and moved == null else &"idle"
	cosmetic_layer.frame = _frame if pose.is_empty() else 0
	cosmetic_layer.queue_redraw()
