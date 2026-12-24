class_name PartyCard
extends Button
## One friend at a glance, or a free place.

const PORTRAIT_SIZE := 96
const ICON_SIZE := 32
## A cosmetic on a hand-drawn creature has the pixels of an evolved one on its card.
const HAND_DRAWN_PIXEL := PORTRAIT_SIZE / 48.0
const TEXT := InventoryScreen.PARCHMENT
const TEXT_SIZE := 18
## Dark enough for the light numbers that are written across the bars.
const HP_HIGH := Color("#396858")
const HP_HALF := Color("#926741")
const HP_LOW := Color("#8d4b31")
const EXPERIENCE := Color("#5a4534")

## Null for a free place.
var creature: CreatureInstance
## Index in the party or the sanctuary.
var place := 0
var in_sanctuary := false

var _portrait: CreaturePortrait
var _name: Label
var _species: Label
var _icons: HBoxContainer
var _hp: ProgressBar
var _experience: ProgressBar
var _tag: Label
var _content: Control


func _init(place_value: int, is_in_sanctuary := false) -> void:
	place = place_value
	in_sanctuary = is_in_sanctuary
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	custom_minimum_size.y = 154
	add_theme_font_size_override("font_size", TEXT_SIZE)
	style_card(self)
	_build_content()


## `tag_text` stands in the corner: the place, or what is happening to it.
func show_creature(value: CreatureInstance, tag_text := "") -> void:
	creature = value
	_content.visible = creature != null
	_tag.text = tag_text
	_tag.visible = not tag_text.is_empty()
	text = "" if creature != null else "Free place"
	if creature == null:
		return
	_portrait.display(creature.definition, creature.cosmetics)
	if CreaturePortrait.is_hand_drawn(creature.definition):
		_portrait.fit_hand_drawn(HAND_DRAWN_PIXEL, true)
	_name.text = creature.nickname
	_species.text = "%s  Lv %d" % [creature.definition.species_name, creature.level]
	_fill_icons()
	var part := float(creature.current_hp) / creature.max_hp()
	var color := HP_HIGH if part > 0.5 else (HP_HALF if part > 0.2 else HP_LOW)
	_set_bar(_hp, "HP", creature.current_hp, creature.max_hp(), color)
	_set_bar(_experience, "EXP", creature.experience, creature.experience_to_next_level(), EXPERIENCE)


## The look of a card, the familiar's too.
static func style_card(card: Button) -> void:
	for state: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		card.add_theme_color_override(state, TEXT)
	card.add_theme_color_override("font_disabled_color", InventoryScreen.DULL_BRASS)
	for state: String in ["focus", "pressed"]:
		card.add_theme_stylebox_override(state, _card_frame("tab_selected"))
	card.add_theme_stylebox_override("hover", _card_frame("tab_hover"))
	card.add_theme_stylebox_override("disabled", _card_frame("tab"))
	mark(card, false)


## The chosen card keeps its light frame while the focus is elsewhere.
static func mark(card: Button, marked: bool) -> void:
	card.add_theme_stylebox_override("normal", _card_frame("tab_selected" if marked else "tab"))


func set_marked(marked: bool) -> void:
	mark(self, marked)


static func affinity_icon(affinity_id: StringName) -> Texture2D:
	return load("res://assets/gen/battle/affinity_%s.png" % String(affinity_id).to_lower())


func _build_content() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 9 if side in ["top", "bottom"] else 12)
	add_child(margin)
	_content = margin
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	margin.add_child(row)

	_portrait = CreaturePortrait.new()
	_portrait.custom_minimum_size = Vector2.ONE * PORTRAIT_SIZE
	_portrait.size_flags_vertical = Control.SIZE_SHRINK_END
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(_portrait)

	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 1)
	row.add_child(column)
	_name = _add_label(column, 22, TEXT)
	_name.clip_text = true
	_species = _add_label(column, TEXT_SIZE, InventoryScreen.BRASS_LIGHT)
	_icons = HBoxContainer.new()
	_icons.custom_minimum_size.y = ICON_SIZE
	column.add_child(_icons)
	_hp = _add_bar(column)
	_experience = _add_bar(column)

	_tag = InventoryScreen.make_tag()
	_tag.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_tag.grow_horizontal = Control.GROW_DIRECTION_END
	_tag.position = Vector2(9, 9)
	add_child(_tag)
	_ignore_mouse(margin)


func _fill_icons() -> void:
	for child in _icons.get_children():
		_icons.remove_child(child)
		child.queue_free()
	for affinity_id in creature.definition.affinities():
		_add_icon(affinity_icon(affinity_id))
	if creature.is_fainted():
		_add_label(_icons, TEXT_SIZE, InventoryScreen.BRASS_LIGHT).text = "Fainted"
	elif not creature.status.is_empty():
		_add_icon(load("res://assets/gen/battle/status_%s.png" % creature.status))
	# Who can heal a friend between battles, and who has done so since the last rest.
	if not creature.is_fainted() and Tending.move_of(creature) != null:
		var color := InventoryScreen.DULL_BRASS if creature.has_tended else TEXT
		_add_label(_icons, TEXT_SIZE, color).text = "Has tended" if creature.has_tended else "Can tend"


func _add_icon(texture: Texture2D) -> void:
	var icon := TextureRect.new()
	icon.texture = texture
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.custom_minimum_size = Vector2.ONE * ICON_SIZE
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icons.add_child(icon)


func _add_label(parent: Control, font_size: int, color: Color) -> Label:
	var label := InventoryScreen.make_label(font_size, color)
	parent.add_child(label)
	return label


## A bar with its numbers written across it.
func _add_bar(parent: Control) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 22
	bar.add_theme_stylebox_override("background", _flat(InventoryScreen.IRON))
	parent.add_child(bar)
	var numbers := _add_label(bar, 16, TEXT)
	numbers.name = "Numbers"
	numbers.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	numbers.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	numbers.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return bar


func _set_bar(bar: ProgressBar, label: String, value: int, most: int, color: Color) -> void:
	bar.max_value = most
	bar.value = value
	bar.add_theme_stylebox_override("fill", _flat(color))
	(bar.get_node("Numbers") as Label).text = "%s %d / %d" % [label, value, most]


func _flat(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	return style


static func _card_frame(frame_name: String) -> StyleBoxTexture:
	return InventoryScreen.make_frame(frame_name, Vector2i(5, 5))


func _ignore_mouse(control: Control) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in control.get_children():
		if child is Control:
			_ignore_mouse(child)
