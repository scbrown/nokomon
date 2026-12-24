class_name FamiliarCard
extends Button
## The familiar at a glance, in what it wears. It stands apart from the cards of
## the party, because it takes no place there.

const PLAIN: SpriteFrames = preload("res://assets/gen/familiar/familiar_frames.tres")
const GLOWING: SpriteFrames = preload("res://assets/gen/familiar/familiar_glow_frames.tres")
const POSE := &"idle_down"

var _picture: TextureRect
var _outfit: CosmeticLayer
var _name: Label


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	PartyCard.style_card(self)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 18
	row.offset_right = -18
	# Its feet and a scarf reach lower than its ears reach up.
	row.offset_top = -3
	row.offset_bottom = -3
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 15)
	add_child(row)
	_picture = InventoryScreen.make_picture(PLAIN.get_frame_texture(POSE, 0))
	row.add_child(_picture)
	_outfit = CosmeticLayer.new()
	_outfit.creature_id = AttachmentPoints.FAMILIAR
	_outfit.animation = POSE
	_outfit.texture_size = _picture.texture.get_size()
	_picture.add_child(_outfit)
	_name = _add_label(row, 22, InventoryScreen.PARCHMENT)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_add_label(row, PartyCard.TEXT_SIZE, InventoryScreen.BRASS_LIGHT).text = "Your familiar"


func show_familiar(familiar: Familiar) -> void:
	_picture.texture = (GLOWING if familiar.glows() else PLAIN).get_frame_texture(POSE, 0)
	_outfit.cosmetics = familiar.cosmetics.duplicate()
	_outfit.queue_redraw()
	_name.text = familiar.called()


func _add_label(parent: Control, font_size: int, color: Color) -> Label:
	var label := InventoryScreen.make_label(font_size, color)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(label)
	return label
