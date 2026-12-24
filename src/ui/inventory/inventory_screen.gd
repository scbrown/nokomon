class_name InventoryScreen
extends Control

signal item_action_requested(item_id: StringName)
signal close_requested
signal contents_changed

## What a new satchel holds. Everything else is found or given on the way.
const STARTING_QUANTITIES: Dictionary[StringName, int] = {
	&"field_journal": 1,
	&"wayfinder_compass": 1,
	&"signal_whistle": 3,
	&"railway_pass": 1,
	&"clinic_letter": 1,
	&"moss_biscuit": 8,
	&"honeyed_seed": 12,
	&"copper_goggles": 1,
	&"green_neckerchief": 1,
	&"copper_scrap": 18,
	&"ghostcap_spores": 6,
}

const CATEGORIES: Array[InventoryItemDefinition.Category] = [
	InventoryItemDefinition.Category.TOOLS,
	InventoryItemDefinition.Category.KEY_ITEMS,
	InventoryItemDefinition.Category.TREATS,
	InventoryItemDefinition.Category.COSMETICS,
	InventoryItemDefinition.Category.MATERIALS,
]

const CATEGORY_ICONS: Array[Texture2D] = [
	preload("res://assets/gen/pocket_tools.png"),
	preload("res://assets/gen/pocket_key_items.png"),
	preload("res://assets/gen/pocket_treats.png"),
	preload("res://assets/gen/pocket_cosmetics.png"),
	preload("res://assets/gen/pocket_materials.png"),
]
const BADGE: Texture2D = preload("res://assets/gen/satchel_badge.png")
const CHART: Texture2D = preload("res://assets/gen/satchel_chart.png")
const RULE: Texture2D = preload("res://assets/gen/satchel_rule.png")

## Screen pixels to one source pixel, for every picture in the satchel. The
## nine-patch frames are built at this size already.
const PIXEL := 3
## Half as large in a 640 x 360 window, where smaller text cannot be read.
const FOOTER_TEXT := 20

const IRON := Color("#172422")
const BRASS_LIGHT := Color("#f0c86d")
const PARCHMENT := Color("#eadbb5")
const INK := Color("#2b211b")
const DULL_BRASS := Color("#b88b4d")

var _model := InventoryModel.new()
var _current_category: InventoryItemDefinition.Category = InventoryItemDefinition.Category.TOOLS
var _selected_index := 0
var _visible_entries: Array[InventoryEntry] = []
var _category_buttons: Array[Button] = []
var _category_counts: Array[Label] = []
var _item_buttons: Array[Button] = []

var _category_list: VBoxContainer
var _items_title: Label
var _item_list: VBoxContainer
var _detail_icon: TextureRect
var _detail_mark: Label
var _detail_name: Label
var _detail_category: Label
var _detail_description: Label
var _detail_quantity: Label
var _action_button: Button
var _status_label: Label
var _sort_button: Button
var _back_button: Button


func _ready() -> void:
	for definition in ContentCatalog.ITEMS:
		_model.add_item(definition, STARTING_QUANTITIES.get(definition.id, 0))
	_model.changed.connect(contents_changed.emit)
	_build_interface()
	_refresh_all()
	call_deferred("_focus_first_item")
	# A hidden button cannot keep the focus, and a gamepad needs one to start from.
	visibility_changed.connect(_focus_first_item)


func _unhandled_input(event: InputEvent) -> void:
	# S also walks: a closed satchel must not sort itself, which would save.
	if not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel"):
		close_requested.emit()
		_set_status("The satchel can be closed from the surrounding game.")
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("page_previous"):
		_step_category(-1)
	elif event.is_action_pressed("page_next"):
		_step_category(1)
	elif event.is_action_pressed("sort_items"):
		_sort_current_category()


func _build_interface() -> void:
	var background := ColorRect.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.color = IRON
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 14)
	margin.add_child(page)

	page.add_child(_build_header())

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	page.add_child(body)
	body.add_child(_build_category_panel())
	body.add_child(_build_item_panel())
	body.add_child(_build_detail_panel())
	page.add_child(_build_footer())


func _build_header() -> Control:
	var panel := PanelContainer.new()
	# The strap is drawn at its full height and only repeats across.
	panel.custom_minimum_size.y = 72
	panel.add_theme_stylebox_override("panel", make_frame("header", Vector2i(8, 12), Vector2i(30, 0)))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	panel.add_child(row)

	row.add_child(make_picture(BADGE))

	var title := Label.new()
	title.text = "FIELD SATCHEL"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", PARCHMENT)
	title.add_theme_font_size_override("font_size", 30)
	row.add_child(title)

	var hints := PromptLabel.new()
	hints.show_prompt("{page_previous} / {page_next}  POCKET    {ui_accept}  CHOOSE", "", "TAP  CHOOSE")
	hints.add_theme_color_override("font_color", BRASS_LIGHT)
	hints.add_theme_font_size_override("font_size", FOOTER_TEXT)
	hints.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(hints)
	return panel


func _build_category_panel() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 264
	panel.add_theme_stylebox_override("panel", make_frame("frame_pockets", Vector2i(8, 8), Vector2i(21, 21)))

	_category_list = VBoxContainer.new()
	_category_list.add_theme_constant_override("separation", 6)
	panel.add_child(_category_list)

	for index in CATEGORIES.size():
		var button := Button.new()
		button.custom_minimum_size = Vector2(222, 90)
		button.text = InventoryItemDefinition.category_name(CATEGORIES[index])
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_font_size_override("font_size", 16)
		button.add_child(make_button_picture(CATEGORY_ICONS[index], 15))
		var count := make_tag()
		button.add_child(count)
		_category_counts.append(count)
		button.pressed.connect(_on_category_pressed.bind(CATEGORIES[index]))
		_category_buttons.append(button)
		_category_list.add_child(button)
	return panel


func _build_item_panel() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 430
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", make_frame("frame_items", Vector2i(8, 8), Vector2i(24, 21)))

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)

	_items_title = Label.new()
	_items_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_items_title.add_theme_color_override("font_color", INK)
	_items_title.add_theme_font_size_override("font_size", 25)
	column.add_child(_items_title)

	var rule := NinePatchRect.new()
	rule.texture = RULE
	rule.custom_minimum_size.y = RULE.get_height()
	rule.patch_margin_left = 6 * PIXEL
	rule.patch_margin_right = 6 * PIXEL
	column.add_child(rule)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	style_scroll_bar(scroll.get_v_scroll_bar())

	_item_list = VBoxContainer.new()
	_item_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_item_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_item_list)
	return panel


func _build_detail_panel() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 400
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", make_frame("frame_detail", Vector2i(8, 8), Vector2i(24, 21)))

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)

	_detail_category = Label.new()
	_detail_category.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail_category.add_theme_color_override("font_color", BRASS_LIGHT)
	_detail_category.add_theme_font_size_override("font_size", 15)
	column.add_child(_detail_category)

	_detail_name = Label.new()
	_detail_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_name.add_theme_color_override("font_color", PARCHMENT)
	_detail_name.add_theme_font_size_override("font_size", 25)
	column.add_child(_detail_name)

	var display_frame := PanelContainer.new()
	display_frame.custom_minimum_size.y = 174
	display_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	display_frame.add_theme_stylebox_override("panel", make_frame("window", Vector2i(4, 4), Vector2i(12, 12)))
	column.add_child(display_frame)

	# The item lies on a chart, at the same pixel size as everything around it.
	display_frame.add_child(make_picture(CHART))
	_detail_icon = make_picture(null)
	display_frame.add_child(_detail_icon)

	_detail_mark = Label.new()
	_detail_mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail_mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_detail_mark.add_theme_color_override("font_color", INK)
	_detail_mark.add_theme_font_size_override("font_size", 72)
	display_frame.add_child(_detail_mark)

	var description_frame := PanelContainer.new()
	description_frame.custom_minimum_size.y = 102
	description_frame.add_theme_stylebox_override("panel", make_frame("note", Vector2i(5, 5), Vector2i(21, 9)))
	column.add_child(description_frame)

	_detail_description = Label.new()
	_detail_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_description.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_detail_description.add_theme_color_override("font_color", INK)
	_detail_description.add_theme_font_size_override("font_size", 17)
	description_frame.add_child(_detail_description)

	_detail_quantity = Label.new()
	_detail_quantity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail_quantity.add_theme_color_override("font_color", PARCHMENT)
	_detail_quantity.add_theme_font_size_override("font_size", 16)
	column.add_child(_detail_quantity)

	_action_button = Button.new()
	_action_button.custom_minimum_size.y = 54
	_action_button.text = "USE"
	style_button(_action_button)
	_action_button.pressed.connect(_on_action_pressed)
	column.add_child(_action_button)
	return panel


func _build_footer() -> Control:
	var panel := PanelContainer.new()
	# The strap is drawn at its full height and only repeats across.
	panel.custom_minimum_size.y = 54
	panel.add_theme_stylebox_override("panel", make_frame("footer", Vector2i(8, 9), Vector2i(30, 0)))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	panel.add_child(row)

	_status_label = make_label(FOOTER_TEXT, PARCHMENT)
	_status_label.text = "Choose a pocket or inspect an item."
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# A long message is shortened here instead of pushing the buttons off the screen.
	_status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(_status_label)

	# For the mouse and touch. Keys and gamepads have their own way to do both.
	_sort_button = _footer_button(_sort_current_category)
	row.add_child(_sort_button)
	_back_button = _footer_button(close_requested.emit)
	row.add_child(_back_button)
	add_to_group(Prompts.GROUP)
	refresh_prompts()
	return panel


func _footer_button(action: Callable) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(160, 48)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", FOOTER_TEXT)
	button.add_theme_color_override("font_color", PARCHMENT)
	button.add_theme_stylebox_override("normal", make_frame("button", Vector2i(5, 5)))
	for state: String in ["hover", "pressed"]:
		button.add_theme_stylebox_override(state, make_frame("button_hover", Vector2i(5, 5)))
	button.pressed.connect(action)
	return button


func refresh_prompts() -> void:
	_sort_button.text = Prompts.fill("{sort_items}  SORT", "", "SORT")
	_back_button.text = Prompts.fill("{ui_cancel}  BACK", "", "BACK")


func _refresh_all() -> void:
	_refresh_categories()
	_refresh_item_list()


func _refresh_categories() -> void:
	for index in _category_buttons.size():
		var button := _category_buttons[index]
		var is_current := CATEGORIES[index] == _current_category
		_category_counts[index].text = str(_model.item_count(CATEGORIES[index]))
		button.add_theme_color_override("font_color", PARCHMENT if is_current else BRASS_LIGHT)
		button.add_theme_stylebox_override("normal", make_tab_frame("tab_selected" if is_current else "tab"))
		button.add_theme_stylebox_override("hover", make_tab_frame("tab_selected" if is_current else "tab_hover"))
		button.add_theme_stylebox_override("pressed", make_tab_frame("tab_selected"))
		button.add_theme_stylebox_override("focus", make_tab_frame("tab_selected"))


func _refresh_item_list() -> void:
	for child in _item_list.get_children():
		child.queue_free()
	_item_buttons.clear()

	_visible_entries = _model.entries_for_category(_current_category)
	_selected_index = clampi(_selected_index, 0, maxi(_visible_entries.size() - 1, 0))
	_items_title.text = InventoryItemDefinition.category_name(_current_category)

	for index in _visible_entries.size():
		var entry := _visible_entries[index]
		var button := Button.new()
		button.custom_minimum_size.y = 84
		button.text = entry.definition.display_name
		var icon := item_icon(entry.definition.id)
		if icon != null:
			button.add_child(make_button_picture(icon, 9))
		else:
			button.text = "[%s]  %s" % [entry.definition.icon_label, entry.definition.display_name]
		var quantity := make_tag()
		quantity.text = "×%d" % entry.quantity
		button.add_child(quantity)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.clip_text = true
		button.add_theme_font_size_override("font_size", 18)
		button.add_theme_color_override("font_color", INK)
		button.add_theme_color_override("font_hover_color", PARCHMENT)
		button.add_theme_color_override("font_focus_color", PARCHMENT)
		var text_left := 93 if icon != null else 18
		button.add_theme_stylebox_override("normal", make_row_frame("row", text_left))
		button.add_theme_stylebox_override("hover", make_row_frame("row_hover", text_left))
		button.add_theme_stylebox_override("pressed", make_row_frame("row_selected", text_left))
		button.add_theme_stylebox_override("focus", make_row_frame("row_selected", text_left))
		button.pressed.connect(_select_entry.bind(index, false))
		button.focus_entered.connect(_select_entry.bind(index, false))
		_item_buttons.append(button)
		_item_list.add_child(button)

	_refresh_detail()


func _refresh_detail() -> void:
	if _visible_entries.is_empty():
		_detail_icon.hide()
		_detail_mark.text = "—"
		_detail_name.text = "POCKET EMPTY"
		_detail_category.text = InventoryItemDefinition.category_name(_current_category)
		_detail_description.text = "There are no items in this pocket."
		_detail_quantity.text = ""
		_action_button.disabled = true
		return

	var entry := _visible_entries[_selected_index]
	var icon := item_icon(entry.definition.id)
	_detail_icon.visible = icon != null
	set_picture(_detail_icon, icon)
	_detail_mark.text = "" if icon != null else entry.definition.icon_label
	_detail_name.text = entry.definition.display_name.to_upper()
	_detail_category.text = InventoryItemDefinition.category_name(entry.definition.category)
	_detail_description.text = entry.definition.description
	_detail_quantity.text = "IN SATCHEL: %d" % entry.quantity
	_action_button.disabled = not entry.definition.can_use
	_action_button.text = "USE" if entry.definition.can_use else "KEY ITEM"


func _select_entry(index: int, focus_button: bool = false) -> void:
	if index < 0 or index >= _visible_entries.size():
		return
	_selected_index = index
	_refresh_detail()
	if focus_button and index < _item_buttons.size():
		_item_buttons[index].grab_focus()


func _on_category_pressed(category: InventoryItemDefinition.Category) -> void:
	_current_category = category
	_selected_index = 0
	_refresh_all()
	call_deferred("_focus_first_item")


func _step_category(direction: int) -> void:
	var index := CATEGORIES.find(_current_category)
	index = wrapi(index + direction, 0, CATEGORIES.size())
	_on_category_pressed(CATEGORIES[index])


func _sort_current_category() -> void:
	_model.sort_category(_current_category)
	_selected_index = 0
	_refresh_item_list()
	_set_status("Sorted %s alphabetically." % InventoryItemDefinition.category_name(_current_category).to_lower())
	call_deferred("_focus_first_item")


func _on_action_pressed() -> void:
	if _visible_entries.is_empty():
		return
	var entry := _visible_entries[_selected_index]
	if not entry.definition.can_use:
		return
	# Placeholder first, so a handler of the signal can replace it with the result.
	_set_status("Selected %s. The surrounding game decides its effect." % entry.definition.display_name)
	item_action_requested.emit(entry.definition.id)


## Show the result of an item action in the satchel's status line.
func show_status(message: String) -> void:
	_set_status(message)


func _focus_first_item() -> void:
	if is_visible_in_tree() and not _item_buttons.is_empty():
		_item_buttons[_selected_index].grab_focus()


func _set_status(message: String) -> void:
	_status_label.text = message


func consume_item(item_id: StringName, amount := 1) -> bool:
	var entry := _model.find_entry(item_id)
	if entry == null or entry.quantity < amount:
		return false
	_model.remove_item(item_id, amount)
	_refresh_all()
	return true


func contents() -> Array[InventoryEntry]:
	return _model.entries()


## Replace everything in the satchel, as when continuing from a save.
func restore_contents(entries: Array[InventoryEntry]) -> void:
	_model.replace_entries(entries)
	_refresh_all()


func item_definition(item_id: StringName) -> InventoryItemDefinition:
	var entry := _model.find_entry(item_id)
	return entry.definition if entry != null else null


func item_quantity(item_id: StringName) -> int:
	var entry := _model.find_entry(item_id)
	return entry.quantity if entry != null else 0


## The item's drawn icon, or null: items without one show their icon label.
static func item_icon(item_id: StringName) -> Texture2D:
	var path := "res://assets/gen/item_%s.png" % item_id
	return load(path) if ResourceLoader.exists(path) else null


## A picture at the satchel's pixel size, centered in the container it is put in.
static func make_picture(texture: Texture2D) -> TextureRect:
	var picture := TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_picture(picture, texture)
	return picture


static func set_picture(picture: TextureRect, texture: Texture2D) -> void:
	picture.texture = texture
	if texture != null:
		picture.custom_minimum_size = texture.get_size() * PIXEL


## A picture at the left of a button, halfway down.
static func make_button_picture(texture: Texture2D, left: int) -> TextureRect:
	var picture := make_picture(texture)
	var drawn := picture.custom_minimum_size
	picture.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	picture.offset_left = left
	picture.offset_right = left + drawn.x
	picture.offset_top = -drawn.y / 2.0
	picture.offset_bottom = drawn.y / 2.0
	return picture


## A small tag at the right of a button, halfway down. It grows to the left.
static func make_tag() -> Label:
	var tag := Label.new()
	tag.add_theme_stylebox_override("normal", make_frame("tag", Vector2i(3, 3), Vector2i(9, 3)))
	tag.add_theme_color_override("font_color", INK)
	tag.add_theme_font_size_override("font_size", 16)
	tag.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	tag.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tag.grow_vertical = Control.GROW_DIRECTION_BOTH
	tag.offset_left = -15
	tag.offset_right = -15
	return tag


static func make_tab_frame(frame_name: String) -> StyleBoxTexture:
	var style := make_frame(frame_name, Vector2i(5, 5), Vector2i(15, 9))
	style.content_margin_left = 73
	return style


static func make_row_frame(frame_name: String, text_left: int) -> StyleBoxTexture:
	var style := make_frame(frame_name, Vector2i(4, 4), Vector2i(12, 6))
	style.content_margin_left = text_left
	return style


## Text on its own. In a small window it can lie between two screen pixels, where
## the nearest filter that the game uses would drop a row of every letter.
static func make_label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


static func style_button(button: Button) -> void:
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_stylebox_override("normal", make_frame("button", Vector2i(5, 5)))
	for state: String in ["hover", "pressed", "focus"]:
		button.add_theme_stylebox_override(state, make_frame("button_hover", Vector2i(5, 5)))
	button.add_theme_stylebox_override("disabled", make_frame("button_disabled", Vector2i(5, 5)))
	button.add_theme_color_override("font_disabled_color", DULL_BRASS)
	button.add_theme_color_override("font_color", PARCHMENT)


static func style_scroll_bar(bar: ScrollBar) -> void:
	for state: String in ["scroll", "scroll_focus"]:
		bar.add_theme_stylebox_override(state, make_frame("scroll_track", Vector2i(2, 3), Vector2i(9, 9)))
	for state: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(state, make_frame("scroll_grip", Vector2i(2, 4), Vector2i(9, 12)))


## A nine-patch frame from art/pxl/ui/satchel.pxl. `corner` is in source pixels,
## `padding` in screen pixels.
static func make_frame(frame_name: String, corner: Vector2i, padding := Vector2i(12, 9)) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = load("res://assets/gen/satchel_%s.png" % frame_name)
	style.texture_margin_left = corner.x * PIXEL
	style.texture_margin_right = corner.x * PIXEL
	style.texture_margin_top = corner.y * PIXEL
	style.texture_margin_bottom = corner.y * PIXEL
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	style.content_margin_left = padding.x
	style.content_margin_right = padding.x
	style.content_margin_top = padding.y
	style.content_margin_bottom = padding.y
	return style
