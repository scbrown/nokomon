class_name CreaturePortrait
extends TextureRect

var _idle: SpriteFrames
var _elapsed := 0.0
var _frame := 0
var cosmetic_layer: CosmeticLayer


func display(definition: CreatureDefinition, worn: Dictionary = {}) -> void:
	_idle = definition.battle_idle
	_elapsed = 0.0
	_frame = 0
	texture = definition.battle_texture
	if cosmetic_layer == null:
		cosmetic_layer = CosmeticLayer.new()
		add_child(cosmetic_layer)
	cosmetic_layer.creature_id = definition.id
	cosmetic_layer.cosmetics = worn.duplicate()
	cosmetic_layer.texture_size = (
		definition.battle_texture.get_size() if definition.battle_texture != null else Vector2.ZERO
	)
	_show_frame()
	set_process(_idle != null and _idle.has_animation(&"idle"))
	if is_processing():
		texture = _idle.get_frame_texture(&"idle", 0)


## Another way to stand, with its own "idle" animation.
func take_stance(frames: SpriteFrames) -> void:
	_idle = frames
	_elapsed = 0.0
	_frame = 0
	texture = _idle.get_frame_texture(&"idle", 0)
	_show_frame()
	set_process(true)


func _process(delta: float) -> void:
	if _idle == null or not _idle.has_animation(&"idle") or not is_visible_in_tree():
		return
	_elapsed += delta
	var before := _frame
	var duration := _idle.get_frame_duration(&"idle", _frame) / _idle.get_animation_speed(&"idle")
	while _elapsed >= duration:
		_elapsed -= duration
		_frame = (_frame + 1) % _idle.get_frame_count(&"idle")
		duration = _idle.get_frame_duration(&"idle", _frame) / _idle.get_animation_speed(&"idle")
	if _frame != before:
		texture = _idle.get_frame_texture(&"idle", _frame)
		_show_frame()


func _show_frame() -> void:
	if cosmetic_layer != null:
		cosmetic_layer.frame = _frame
		cosmetic_layer.queue_redraw()
