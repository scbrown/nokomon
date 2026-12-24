class_name LargePortrait
extends Control
## The chosen friend, or the familiar, as large as the free room allows. Every pixel of
## the picture gets the same whole number of screen pixels.

## Units of the interface for a source pixel come in steps of this, because at half the
## size, as on a phone, two units are one screen pixel.
const STEP := 2
## The square, in source pixels, that a creature the owner drew by hand is fitted into,
## as large as an evolved creature.
const HAND_DRAWN_SIDE := 48

var _portrait: CreaturePortrait
var _creature: CreatureDefinition
var _worn := {}
var _outfit: CosmeticLayer
## In source pixels.
var _drawn := Vector2.ZERO


func _init() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait = CreaturePortrait.new()
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_portrait)
	resized.connect(_fit)


## `worn` is what it has on in the picture, by attachment point.
func show_creature(creature: CreatureDefinition, worn: Dictionary) -> void:
	_creature = creature
	_worn = worn.duplicate()
	_portrait.display(creature, worn)
	_drawn = _portrait.texture.get_size()
	if CreaturePortrait.is_hand_drawn(creature):
		_drawn = Vector2.ONE * HAND_DRAWN_SIDE
	_fit()


func show_familiar(familiar: Familiar, worn: Dictionary) -> void:
	_portrait.texture = familiar.frames().get_frame_texture(FamiliarCard.POSE, 0)
	_drawn = _portrait.texture.get_size()
	if _outfit == null:
		_outfit = CosmeticLayer.new()
		_portrait.add_child(_outfit)
	_outfit.creature_id = AttachmentPoints.FAMILIAR
	_outfit.animation = FamiliarCard.POSE
	_outfit.texture_size = _drawn
	_outfit.cosmetics = worn.duplicate()
	_outfit.queue_redraw()
	_fit()


## Units of the interface for one source pixel, or 0 when there is no room.
func grain() -> int:
	return grain_in(size)


func grain_in(room: Vector2) -> int:
	if _drawn == Vector2.ZERO:
		return 0
	return maxi(floori(minf(room.x / _drawn.x, room.y / _drawn.y) / STEP) * STEP, 0)


func _fit() -> void:
	_portrait.visible = grain() > 0
	_portrait.size = _drawn * grain()
	_portrait.position = ((size - _portrait.size) / 2.0 / STEP).floor() * STEP
	if _creature != null and grain() > 0 and CreaturePortrait.is_hand_drawn(_creature):
		# From the whole picture again, because the edges can be cut away only once.
		_portrait.display(_creature, _worn)
		_portrait.fit_hand_drawn(grain(), true)
