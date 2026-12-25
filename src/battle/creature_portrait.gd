class_name CreaturePortrait
extends TextureRect

var cosmetic_layer: CosmeticLayer
## The pose it holds instead of its idle frames, or empty.
var pose := &""
## How fast its idle frames go, see TemperDefinition. A stance or a pose that is drawn for
## a battle keeps its own time: its sparks must not come faster.
var pace := 1.0

## Only in battle: "stance", "calm" or "waiting" while it holds no pose, otherwise empty.
var _stance := &""
## What it plays now instead of its idle frames: its stance, or the frames of its pose.
var _motion := &""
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
	_stance = &""
	_motion = &""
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


## Stand ready for a battle instead of quietly as in the world, until display() is called
## again. A player who wants less motion sees it breathe slowly and no more.
func stand_ready() -> void:
	if _definition.battle_motion == null and not MovedPicture.STANCES.has(_definition.id):
		return
	_stance = &"stance" if Settings.shaking_and_flashes else &"calm"
	_begin(_stance)
	set_process(true)
	_show_frame()


## Wait for what the other one does, or stand ready again. Only some have frames for it:
## "lower" once, so that nobody misses it, and then "waiting" again and again. A player who
## wants less motion sees it wait at once.
func wait(waits: bool) -> void:
	if not has_motion(&"waiting"):
		return
	_stance = &"waiting" if waits else (&"stance" if Settings.shaking_and_flashes else &"calm")
	if pose.is_empty():
		_begin(&"lower" if waits and Settings.shaking_and_flashes else _stance)
		_show_frame()


## Go into one of the poses and stay in it, or stand as before with "". A `still` pose is
## its key frame alone. The frames of a pose keep their own time: whoever hurries through a
## battle leaves them sooner, and they never flicker.
func hold(new_pose: StringName, still := false) -> void:
	pose = new_pose
	# An Instinct goes on for as long as its results are told, and sparks may run over it.
	var is_calm := pose == &"instinct" and not Settings.shaking_and_flashes
	_begin(_stance if pose.is_empty() else (&"" if still or is_calm else pose))
	_show_frame()


## Whether it has frames for this pose, and not only a key frame.
func has_motion(id: StringName) -> bool:
	return _definition != null and _definition.battle_motion != null and _definition.battle_motion.has_animation(id)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var frames := _frames_playing()
	if frames == 0:
		return
	_elapsed += delta * (pace if _motion.is_empty() else 1.0)
	var before := _frame
	if _motion == &"lower" and _frame == frames - 1 and _elapsed >= _seconds_of(_frame):
		_begin(_stance)
		_show_frame()
		return
	var goes_on := (pose.is_empty() and _motion != &"lower") or _definition.battle_motion.get_animation_loop(_motion)
	while _elapsed >= _seconds_of(_frame) and (goes_on or _frame < frames - 1):
		_elapsed -= _seconds_of(_frame)
		_frame = (_frame + 1) % frames
	if _frame != before:
		_show_frame()


## An animation of battle_motion, or of MovedPicture.STANCES, from its first frame. The
## idle frames go on where they were.
func _begin(motion: StringName) -> void:
	if motion.is_empty() and _motion.is_empty():
		return
	_motion = motion if has_motion(motion) or motion == _stance else &""
	_elapsed = 0.0
	_frame = 0


## How many frames take turns now.
func _frames_playing() -> int:
	if has_motion(_motion):
		return _definition.battle_motion.get_frame_count(_motion)
	if not pose.is_empty():
		return 0
	if not _motion.is_empty():
		return MovedPicture.stance_of(_definition.id, _motion).size()
	return _idle.get_frame_count(&"idle") if _has_idle() else 0


func _seconds_of(frame: int) -> float:
	if has_motion(_motion):
		return _definition.battle_motion.get_frame_duration(_motion, frame) / _definition.battle_motion.get_animation_speed(_motion)
	if not _motion.is_empty():
		return MovedPicture.stance_of(_definition.id, _motion)[frame][3]
	return _idle.get_frame_duration(&"idle", frame) / _idle.get_animation_speed(&"idle")


func _has_idle() -> bool:
	return _idle != null and _idle.has_animation(&"idle")


## A creature has a picture of its own for each pose, or its one picture is moved.
func _show_frame() -> void:
	var moved: MovedPicture = null
	if has_motion(_motion):
		texture = _definition.battle_motion.get_frame_texture(_motion, _frame)
	elif pose.is_empty() and not _motion.is_empty():
		moved = MovedPicture.standing(_definition.battle_texture, _definition.id, _motion, _frame)
		texture = moved.texture
	elif not pose.is_empty() and _definition.battle_poses.has(pose):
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
	cosmetic_layer.animation = &"idle"
	if has_motion(_motion):
		cosmetic_layer.animation = StringName(_motion + "_motion")
	elif not pose.is_empty() and moved == null:
		cosmetic_layer.animation = pose
	cosmetic_layer.frame = _frame if pose.is_empty() or has_motion(_motion) else 0
	cosmetic_layer.queue_redraw()
