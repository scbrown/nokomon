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

const IRON := Color("#172422")
## The pockets stand in one column, or in rows above the items.
const POCKET := Vector2(222, 90)
const POCKET_UPRIGHT := Vector2(196, 90)
const POCKETS_IN_A_ROW := 3
const ROW_HEIGHT := 84
const ROW_GAP := 8
## Upright the list is as high as its rows, but no less than two of them and no more than
## these, so that half of one tells that it goes on. The item below gets the rest.
const FEWEST_ROWS := 2.0
const MOST_ROWS := 3.5

var _model := InventoryModel.new()
var _current_category: InventoryItemDefinition.Category = InventoryItemDefinition.Category.TOOLS
var _selected_index := 0
var _visible_entries: Array[InventoryEntry] = []
var _category_buttons: Array[Button] = []
var _category_counts: Array[Label] = []
var _item_buttons: Array[Button] = []

var _page: Control
var _body: BoxContainer
var _category_list: GridContainer
var _category_panel: Control
var _footer: BoxContainer
var _second_footer: Control
var _badge: Control
var _items_title: Label
var _item_list: VBoxContainer
var _items_panel: Control
var _items_scroll: ScrollContainer
var _display: PictureRoom
var _detail_panel: Control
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
	Upright.follow(self, _arrange)
	resized.connect(_give_room_to_item)
	# The words about an item get their height only once they have their width.
	_page.minimum_size_changed.connect(_give_room_to_item)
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
	_page = margin

	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 14)
	margin.add_child(page)

	page.add_child(_build_header())

	var body := BoxContainer.new()
	_body = body
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	page.add_child(body)
	_category_panel = _build_category_panel()
	body.add_child(_category_panel)
	_items_panel = _build_item_panel()
	body.add_child(_items_panel)
	_detail_panel = _build_detail_panel()
	body.add_child(_detail_panel)
	page.add_child(_build_footer())
	_second_footer = PanelContainer.new()
	_second_footer.custom_minimum_size.y = 54
	_second_footer.theme_type_variation = &"FooterStrap"
	page.add_child(_second_footer)


## Upright, what happened needs a line of its own, below the buttons.
func _arrange(upright: bool) -> void:
	_body.vertical = upright
	_category_panel.custom_minimum_size.x = 0 if upright else 264
	_category_list.columns = POCKETS_IN_A_ROW if upright else 1
	for button in _category_buttons:
		button.custom_minimum_size = POCKET_UPRIGHT if upright else POCKET
	_status_label.reparent(_second_footer if upright else _footer, false)
	_status_label.theme_type_variation = &"SmallLabel" if upright else &"Label"
	_second_footer.visible = upright
	if not upright:
		_footer.move_child(_status_label, 0)
	_badge.visible = not upright
	for button: Button in [_sort_button, _back_button]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL if upright else Control.SIZE_FILL
	_give_room_to_item()


func _give_room_to_item() -> void:
	var is_upright := _body.vertical
	var rows := clampf(_visible_entries.size(), FEWEST_ROWS, MOST_ROWS)
	_items_panel.size_flags_vertical = Control.SIZE_FILL if is_upright else Control.SIZE_EXPAND_FILL
	_items_scroll.custom_minimum_size.y = 0.0
	if is_upright:
		# In the lowest window everything else comes first.
		var spare := size.y - _page.get_combined_minimum_size().y
		_items_scroll.custom_minimum_size.y = maxf(minf(rows * ROW_HEIGHT + (ceilf(rows) - 1.0) * ROW_GAP, spare), 0.0)


func _build_header() -> Control:
	var panel := PanelContainer.new()
	# The strap is drawn at its full height and only repeats across.
	panel.custom_minimum_size.y = 72
	panel.theme_type_variation = &"HeaderStrap"

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	panel.add_child(row)

	_badge = make_picture(BADGE)
	row.add_child(_badge)

	var title := make_label(&"TitleLabel")
	title.text = "FIELD SATCHEL"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(title)

	var hints := PromptLabel.new()
	hints.theme_type_variation = &"BrassLabel"
	hints.show_prompt("{page_previous} / {page_next}  POCKET    {ui_accept}  CHOOSE", "", "TAP  CHOOSE")
	hints.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(hints)
	return panel


func _build_category_panel() -> Control:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"LeatherFrame"

	_category_list = GridContainer.new()
	_category_list.add_theme_constant_override("h_separation", 6)
	_category_list.add_theme_constant_override("v_separation", 6)
	panel.add_child(_category_list)

	for index in CATEGORIES.size():
		var button := Button.new()
		button.text = InventoryItemDefinition.category_name(CATEGORIES[index])
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.theme_type_variation = &"PocketButton"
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
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.theme_type_variation = &"PaperFrame"

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)

	_items_title = make_label(&"LargeInkLabel")
	_items_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_items_title)

	var rule := NinePatchRect.new()
	rule.texture = RULE
	rule.custom_minimum_size.y = RULE.get_height()
	rule.patch_margin_left = 6 * PIXEL
	rule.patch_margin_right = 6 * PIXEL
	column.add_child(rule)

	var scroll := ScrollContainer.new()
	_items_scroll = scroll
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)

	_item_list = VBoxContainer.new()
	_item_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_item_list.add_theme_constant_override("separation", ROW_GAP)
	scroll.add_child(_item_list)
	return panel


func _build_detail_panel() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 400
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.theme_type_variation = &"GreenFrame"

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)

	_detail_category = make_label(&"SmallBrassLabel")
	_detail_category.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_detail_category)

	_detail_name = make_label(&"LargeLabel")
	_detail_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_detail_name)

	var display_frame := PanelContainer.new()
	display_frame.custom_minimum_size.y = 174
	display_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	display_frame.theme_type_variation = &"WindowFrame"
	column.add_child(display_frame)

	# The item lies on a chart.
	_display = PictureRoom.new()
	display_frame.add_child(_display)
	_display.add_child(make_picture(CHART))
	_detail_icon = make_picture(null)
	_display.add_child(_detail_icon)

	_detail_mark = make_label(&"HugeInkLabel")
	_detail_mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail_mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	display_frame.add_child(_detail_mark)

	var description_frame := PanelContainer.new()
	description_frame.custom_minimum_size.y = 102
	description_frame.theme_type_variation = &"NoteFrame"
	column.add_child(description_frame)

	_detail_description = make_label(&"InkLabel")
	_detail_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_description.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	description_frame.add_child(_detail_description)

	_detail_quantity = make_label(&"SmallLabel")
	_detail_quantity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_detail_quantity)

	_action_button = Button.new()
	_action_button.custom_minimum_size.y = 54
	_action_button.text = "USE"
	_action_button.pressed.connect(_on_action_pressed)
	# The place stays free for an item without a use, so that nothing moves.
	var action_place := MarginContainer.new()
	action_place.custom_minimum_size.y = _action_button.custom_minimum_size.y
	action_place.add_child(_action_button)
	column.add_child(action_place)
	return panel


func _build_footer() -> Control:
	var panel := PanelContainer.new()
	# The strap is drawn at its full height and only repeats across.
	panel.custom_minimum_size.y = 54
	panel.theme_type_variation = &"FooterStrap"

	var row := HBoxContainer.new()
	_footer = row
	row.add_theme_constant_override("separation", 20)
	panel.add_child(row)

	_status_label = make_label(&"Label")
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
	var button := FingerButton.new()
	button.custom_minimum_size = Vector2(160, 48)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_NONE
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
		mark(button, is_current)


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
		button.custom_minimum_size.y = ROW_HEIGHT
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
		button.theme_type_variation = &"RowButton"
		button.pressed.connect(_select_entry.bind(index, false))
		button.focus_entered.connect(_select_entry.bind(index, false))
		_item_buttons.append(button)
		_item_list.add_child(button)
		if icon != null:
			move_text(button, 93)

	_refresh_detail()
	_give_room_to_item()


func _refresh_detail() -> void:
	if _visible_entries.is_empty():
		_detail_icon.hide()
		_detail_mark.text = "—"
		_detail_name.text = "POCKET EMPTY"
		_detail_category.text = InventoryItemDefinition.category_name(_current_category)
		_detail_description.text = "There are no items in this pocket."
		_detail_quantity.text = ""
		_action_button.hide()
		return

	var entry := _visible_entries[_selected_index]
	var icon := item_icon(entry.definition.id)
	_detail_icon.visible = icon != null
	set_picture(_detail_icon, icon)
	_display.fit()
	_detail_mark.text = "" if icon != null else entry.definition.icon_label
	_detail_name.text = entry.definition.display_name.to_upper()
	_detail_category.text = InventoryItemDefinition.category_name(entry.definition.category)
	_detail_description.text = entry.definition.description
	_detail_quantity.text = "IN SATCHEL: %d" % entry.quantity
	_action_button.visible = entry.definition.can_use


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
	# First, because the change is saved at once and a failure is told in the same place.
	_set_status("Sorted %s alphabetically." % InventoryItemDefinition.category_name(_current_category).to_lower())
	_model.sort_category(_current_category)
	_selected_index = 0
	_refresh_item_list()
	call_deferred("_focus_first_item")


func _on_action_pressed() -> void:
	if _visible_entries.is_empty():
		return
	var entry := _visible_entries[_selected_index]
	if not entry.definition.can_use:
		return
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
	var tag := make_label(&"TagLabel")
	tag.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	tag.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tag.grow_vertical = Control.GROW_DIRECTION_BOTH
	tag.offset_left = -15
	tag.offset_right = -15
	return tag


## A label in one of the looks of src/ui/theme/game_theme.tres.
static func make_label(look: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = look
	return label


## The chosen button keeps its light frame and letters while the focus is elsewhere.
## It has to be in the tree, where it knows its look.
static func mark(button: Button, marked: bool) -> void:
	for state: String in ["normal", "hover"]:
		button.remove_theme_stylebox_override(state)
		if marked:
			button.add_theme_stylebox_override(state, button.get_theme_stylebox("focus"))
	button.remove_theme_color_override("font_color")
	if marked:
		button.add_theme_color_override("font_color", button.get_theme_color("font_focus_color"))


## Room at the left of a button for a picture; the words start after it. The
## button has to be in the tree, where it knows its look.
static func move_text(button: Button, left: int) -> void:
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var style: StyleBox = button.get_theme_stylebox(state).duplicate()
		style.content_margin_left = left
		button.add_theme_stylebox_override(state, style)
