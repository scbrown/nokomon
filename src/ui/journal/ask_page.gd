class_name AskPage
extends Control
## The last pages of the Field Journal: questions that fit the place and the moment, a line
## for words of one's own, and the answer from the book. A hint comes first, and the rest only
## for whoever wants more. Asking decides what may be told; this only shows it.
##
## While it is visible nothing else gets a key, a button of the gamepad or the stick.

signal closed

const BOOK_WIDTH := 1224.0
const MARGIN := 12.0
const GAP := 9
const ROW_HEIGHT := 48.0
const STICK_THRESHOLD := 0.5
const SCROLL_STEP := 72
const MOST_LETTERS := 60
## Questions made ready for a search in one frame.
const AT_ONCE := 6
const WELCOME := "Choose a question, or write your own. The answer comes from the book of the game, and it only tells what your journal knows."

var _asking: Asking
var _fitting: Array[int] = []
var _stick := 0
var _is_writing := false

var _desk: MarginContainer
var _sides: BoxContainer
var _line: LineEdit
var _board: NamingBoard
var _list_room: ScrollContainer
var _list: VBoxContainer
var _answer_page: Control
var _answer_room: ScrollContainer
var _answer: VBoxContainer
var _more: Button
var _rest: VBoxContainer
var _hints: PromptLabel
var _back: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	_build_interface()


func open(asking: Asking, place: Vector2, near: Array[StringName]) -> void:
	_asking = asking
	_asking.standing_at = place
	_fitting = asking.fitting(place, near)
	_line.text = ""
	show()
	_stop_writing()
	_show_welcome()
	_show_questions(_fitting)
	_stick = _stick_direction(Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	refresh_prompts()
	_focus_first()


func _close() -> void:
	_stop_writing()
	hide()
	closed.emit()


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		Asking.prepare(AT_ONCE)


# --- Input ----------------------------------------------------------------------


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if _is_writing:
		_input_while_writing(event)
		return
	var step := 0
	if event is InputEventJoypadMotion:
		if event.axis != JOY_AXIS_LEFT_Y:
			return
		var direction := _stick_direction(event.axis_value)
		if direction != _stick:
			step = direction
		_stick = direction
	elif event.is_action_pressed("ui_cancel"):
		_close()
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		_press()
	elif event.is_action_pressed("move_up", true) or event.is_action_pressed("ui_up", true):
		step = -1
	elif event.is_action_pressed("move_down", true) or event.is_action_pressed("ui_down", true):
		step = 1
	elif event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag or event.is_action("open_inventory"):
		return
	get_viewport().set_input_as_handled()
	if step != 0:
		_move(step)


## Every key writes, apart from these. A gamepad moves on the board of letters.
func _input_while_writing(event: InputEvent) -> void:
	var leaves: bool = event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B and _line.text.is_empty()
	if not leaves and _board.visible and _board.handle(event):
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_text_submit"):
		get_viewport().set_input_as_handled()
		_ask_words()
	elif leaves or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_stop_writing()
		_focus_first()
	elif event is InputEventKey and event.is_action_pressed("ui_down"):
		get_viewport().set_input_as_handled()
		_stop_writing()
		_move(1)
	elif event.is_action("ui_focus_next") or event.is_action("ui_focus_prev"):
		get_viewport().set_input_as_handled()


func _stick_direction(value: float) -> int:
	return 0 if absf(value) < STICK_THRESHOLD else int(signf(value))


## Everything that can have the focus, from the top.
func _ring() -> Array[Control]:
	var ring: Array[Control] = [_line]
	for button: Button in _list.get_children():
		ring.append(button)
	if _more.is_visible_in_tree():
		ring.append(_more)
	elif _answer.get_combined_minimum_size().y > _answer_room.size.y:
		ring.append(_answer_room)
	return ring


func _move(step: int) -> void:
	if _answer_room.has_focus():
		var before := _answer_room.scroll_vertical
		_answer_room.scroll_vertical += step * SCROLL_STEP
		if _answer_room.scroll_vertical != before or step > 0:
			return
	var ring := _ring()
	var index := ring.find(get_viewport().gui_get_focus_owner())
	ring[wrapi(index + step, 0, ring.size())].grab_focus()


func _press() -> void:
	var focused := get_viewport().gui_get_focus_owner()
	if focused == _line:
		_write()
	elif focused is Button:
		(focused as Button).pressed.emit()


func _focus_first() -> void:
	(_list.get_child(0) as Control if _list.get_child_count() > 0 else _line).grab_focus()


# --- Writing --------------------------------------------------------------------


func _write() -> void:
	if _is_writing:
		return
	_is_writing = true
	_line.grab_focus()
	_line.edit()
	_line.caret_column = _line.text.length()
	refresh_prompts()


func _stop_writing() -> void:
	_is_writing = false
	_line.unedit()
	_line.release_focus()
	refresh_prompts()


func _on_line_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_write()


func _ask_words() -> void:
	var words := _line.text.strip_edges()
	_stop_writing()
	if words.is_empty():
		_show_welcome()
		_show_questions(_fitting)
		_focus_first()
		return
	var answer := _asking.answer(words)
	var next := answer.others.duplicate()
	for number in _fitting:
		if not next.has(number) and Asking.question(number) != answer.question:
			next.append(number)
	_show_questions(next.slice(0, Asking.OFFERED))
	_show_answer(answer)


# --- What is shown --------------------------------------------------------------


func _show_questions(numbers: Array[int]) -> void:
	for button in _list.get_children():
		_list.remove_child(button)
		button.queue_free()
	for number in numbers:
		var button := Button.new()
		button.theme_type_variation = &"ChoiceButton"
		button.text = Asking.question(number)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = FingerSize.least(self, ROW_HEIGHT)
		# So that a finger on it can move the list.
		button.mouse_filter = Control.MOUSE_FILTER_PASS
		button.pressed.connect(func() -> void: _show_answer(_asking.of(number)))
		_list.add_child(button)
	_list_room.scroll_vertical = 0


func _show_welcome() -> void:
	_clear_answer()
	_add(_answer, &"PencilLabel", WELCOME)


func _show_answer(answer: Asking.Answer) -> void:
	Sound.play(&"menu/confirm")
	_clear_answer()
	_add(_answer, &"LargeInkLabel", answer.question if answer.known == Asking.Known.YES else answer.says)
	if not answer.hint.is_empty():
		_add(_answer, &"InkLabel", answer.hint)
	_answer.add_child(_more)
	_rest = VBoxContainer.new()
	_rest.add_theme_constant_override("separation", GAP)
	_rest.hide()
	_answer.add_child(_rest)
	for text in answer.more:
		_add(_rest, &"InkLabel", text)
	if not answer.page.is_empty():
		_add(_answer, &"PencilLabel", "In the book: %s." % answer.page)
	_more.visible = not answer.more.is_empty()
	_answer_room.scroll_vertical = 0
	if _more.visible:
		_more.grab_focus()
	elif get_viewport().gui_get_focus_owner() == null:
		_focus_first()


func _show_more() -> void:
	Sound.play(&"menu/confirm")
	_more.hide()
	_rest.show()
	_answer_room.grab_focus()


func _clear_answer() -> void:
	if _more.get_parent() != null:
		_more.get_parent().remove_child(_more)
	for part in _answer.get_children():
		_answer.remove_child(part)
		part.queue_free()


func _add(parent: Control, look: StringName, text: String) -> void:
	var label := InventoryScreen.make_label(look)
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)


# --- Building -------------------------------------------------------------------


func _exit_tree() -> void:
	if _more != null and _more.get_parent() == null:
		_more.queue_free()


func _build_interface() -> void:
	var background := ColorRect.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.color = InventoryScreen.IRON
	add_child(background)
	_desk = MarginContainer.new()
	_desk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_desk)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	_desk.add_child(column)
	var book := PanelContainer.new()
	book.theme_type_variation = &"JournalCover"
	book.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(book)
	_sides = BoxContainer.new()
	_sides.add_theme_constant_override("separation", 0)
	book.add_child(_sides)
	_build_questions(_build_page(&"JournalPageLeft"))
	var right := _build_page(&"JournalPageRight")
	_answer_page = right.get_parent()
	_answer_room = _build_room(right)
	_answer_room.focus_mode = Control.FOCUS_ALL
	_answer = _build_column(_answer_room)
	_more = FingerButton.new()
	_more.theme_type_variation = &"ChoiceButton"
	_more.text = "TELL ME MORE"
	_more.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_more.pressed.connect(_show_more)
	_build_footer(column)
	Upright.follow(self, func(upright: bool) -> void:
		_sides.vertical = upright
		refresh_prompts()
	)
	resized.connect(_fit)
	_fit()
	add_to_group(Prompts.GROUP)
	refresh_prompts()


func _build_page(look: StringName) -> VBoxContainer:
	var page := PanelContainer.new()
	page.theme_type_variation = look
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sides.add_child(page)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", GAP)
	page.add_child(column)
	return column


func _build_room(parent: Control) -> ScrollContainer:
	var room := ScrollContainer.new()
	room.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	room.size_flags_vertical = Control.SIZE_EXPAND_FILL
	room.follow_focus = true
	parent.add_child(room)
	return room


func _build_column(room: ScrollContainer) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", GAP)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room.add_child(column)
	return column


func _build_questions(page: VBoxContainer) -> void:
	var title := InventoryScreen.make_label(&"HugeInkLabel")
	title.text = "Ask"
	page.add_child(title)
	_line = LineEdit.new()
	_line.max_length = MOST_LETTERS
	_line.context_menu_enabled = false
	# The letters below work the same on every device.
	_line.virtual_keyboard_enabled = false
	_line.placeholder_text = "Write a question"
	_line.add_theme_color_override("font_placeholder_color", get_theme_color("font_color", &"PencilLabel"))
	_line.gui_input.connect(_on_line_input)
	page.add_child(_line)
	_board = NamingBoard.new()
	_board.entry = _line
	_board.done.connect(_ask_words)
	_board.hide()
	page.add_child(_board)
	_list_room = _build_room(page)
	_list = _build_column(_list_room)


func _build_footer(column: VBoxContainer) -> void:
	var footer := PanelContainer.new()
	footer.theme_type_variation = &"FooterStrap"
	column.add_child(footer)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	footer.add_child(row)
	_hints = PromptLabel.new()
	_hints.theme_type_variation = &"BrassLabel"
	_hints.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hints.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hints.clip_text = true
	row.add_child(_hints)
	_back = FingerButton.new()
	_back.custom_minimum_size = Vector2(160, 48)
	_back.focus_mode = Control.FOCUS_NONE
	_back.pressed.connect(_close)
	row.add_child(_back)


## In a wide window the book stays in the middle.
func _fit() -> void:
	var beside := maxf(MARGIN, floorf((size.x - BOOK_WIDTH) / 2.0))
	for side: String in ["margin_left", "margin_right"]:
		_desk.add_theme_constant_override(side, int(beside))
	for side: String in ["margin_top", "margin_bottom"]:
		_desk.add_theme_constant_override(side, int(MARGIN))


## Whoever takes up another device in the middle of a word goes on with that one.
func refresh_prompts() -> void:
	if _back == null:
		return
	var needs_board := _is_writing and Prompts.device != Prompts.Device.KEYS
	if needs_board and not _board.visible:
		_board.open()
	_board.visible = needs_board
	_list_room.visible = not needs_board
	# Side by side the letters need the whole width.
	_answer_page.visible = _sides.vertical or not needs_board
	_line.custom_minimum_size.y = FingerSize.least(self, ROW_HEIGHT)
	_more.custom_minimum_size.y = FingerSize.least(self, ROW_HEIGHT)
	_back.text = Prompts.fill("{ui_cancel}  BACK", "", "BACK")
	if _is_writing:
		_hints.show_prompt("TYPE    {ui_accept}  ASK", "{move}  MOVE    {interact}  PICK    {ui_cancel}  DELETE    {pause}  ASK", "TAP THE LETTERS, THEN DONE")
	else:
		_hints.show_prompt("{move}  MOVE    {interact}  CHOOSE", "", "TAP A QUESTION, OR THE LINE TO WRITE")
