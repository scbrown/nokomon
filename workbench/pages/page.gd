extends ScrollContainer
## One page of the workbench. Each fills itself in show_creature().

const Stand := preload("res://workbench/stand.gd")

var creature: CreatureDefinition
var content := VBoxContainer.new()


func _init() -> void:
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	content.size_flags_horizontal = SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 6)
	# Clear of the frame's stitches and of the scroll bar.
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = SIZE_EXPAND_FILL
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 9)
	margin.add_child(content)
	add_child(margin)


func show_creature(definition: CreatureDefinition) -> void:
	creature = definition
	scroll_vertical = 0
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	_fill()


## Each page has its own.
func _fill() -> void:
	pass


func add_words(words: String, look := &"Label", parent: Control = content) -> Label:
	var label := InventoryScreen.make_label(look)
	label.text = words
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func add_button(words: String, pressed: Callable, parent: Control = content) -> Button:
	var button := Button.new()
	button.text = words
	button.custom_minimum_size.y = 48
	button.size_flags_horizontal = SIZE_SHRINK_BEGIN
	button.pressed.connect(pressed)
	parent.add_child(button)
	return button


func add_line(parent: Control = content) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 9)
	parent.add_child(line)
	return line


## On the ground of a battle, side by side, in as many rows as they need.
func add_stands(stands: Array) -> void:
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"GreenFrame"
	content.add_child(frame)
	var row := HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	# Rest and the five poses of a small creature stand in one row.
	row.add_theme_constant_override("h_separation", 0)
	frame.add_child(row)
	var largest := Vector2.ZERO
	for stand: Stand in stands:
		row.add_child(stand)
		largest = largest.max(stand.room())
	for stand: Stand in stands:
		stand.custom_minimum_size = largest


func add_affinity(id: StringName, words: String, parent: Control) -> void:
	var line := add_line(parent)
	var icon := TextureRect.new()
	icon.texture = PartyCard.affinity_icon(id)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2.ONE * PartyCard.ICON_SIZE
	line.add_child(icon)
	add_words(words, &"Label", line).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
