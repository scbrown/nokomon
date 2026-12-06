class_name CreaturePortrait
extends TextureRect

var _idle: SpriteFrames
var _elapsed := 0.0
var _frame := 0


func display(definition: CreatureDefinition) -> void:
	_idle = definition.battle_idle
	_elapsed = 0.0
	_frame = 0
	texture = definition.battle_texture
	set_process(_idle != null and _idle.has_animation(&"idle"))
	if is_processing():
		texture = _idle.get_frame_texture(&"idle", 0)


func _process(delta: float) -> void:
	if _idle == null or not _idle.has_animation(&"idle") or not is_visible_in_tree():
		return
	_elapsed += delta
	var duration := _idle.get_frame_duration(&"idle", _frame) / _idle.get_animation_speed(&"idle")
	while _elapsed >= duration:
		_elapsed -= duration
		_frame = (_frame + 1) % _idle.get_frame_count(&"idle")
		duration = _idle.get_frame_duration(&"idle", _frame) / _idle.get_animation_speed(&"idle")
	texture = _idle.get_frame_texture(&"idle", _frame)
