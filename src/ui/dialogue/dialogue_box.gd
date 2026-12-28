class_name DialogueBox
extends Control
## The one box for talking and choosing.
##
##     await dialogue.say("Doctor", ["First line.", "Second line."])
##     var index: int = await dialogue.choose("Which way?", ["Town", "Pool"])
##     var name: String = await dialogue.ask("What is its name?", "Wick")
##
## A call made while the box is open waits for its turn.
##
## It stands at the lower edge of the window, or at the upper one where it would cover those
## who talk: in the south, where the world ends and the view goes no further down.

signal opened
signal closed
## The player moved on from a line (-1) or picked an option.
signal _answered(index: int)

const STICK_THRESHOLD := 0.5
const NAME_LENGTH := 12
const OPTION_HEIGHT := 56
const OPTION_GAP := 8
const ENTRY_HEIGHT := 56
## The words take at least so many lines.
const MESSAGE_HEIGHT := 84
## What the frame, the question and the hint need of the window.
const AROUND_OPTIONS := 300.0
## The box is in this group while it is open.
const TALKING := &"talks"
## And in this one while it stands at the upper edge of the window.
const ABOVE := &"talks_above"
## Between the box and the edge of the window at which it stands.
const FROM_EDGE := 24.0
## Of a window that is higher than wide, it takes so much at most while drawn larger.
const UPRIGHT_SHARE := 2.0 / 3.0
## So many frames after it was opened it has the size that its words need.
const SIZED_AFTER := 2
## Left and right of the box.
const MARGIN := 120
const MARGIN_UPRIGHT := 24
## Who has a portrait, by the name above the words. The familiar has one too.
const PORTRAITS: Dictionary[String, Texture2D] = {
	"Doctor": preload("res://assets/gen/doctor_portrait.png"),
	"Mill keeper": preload("res://assets/gen/mill_keeper_portrait.png"),
	"Milliner": preload("res://assets/gen/milliner_portrait.png"),
	"Corin Vale": preload("res://assets/gen/corin_portrait.png"),
}

## Knows how the player calls the familiar. Without it the familiar has no portrait.
var session: GameSession
## Returns the places on the screen, as an Array[Rect2], that it should not cover. Main sets it.
var who_talks: Callable

## What it says now is told beside the main story, and lets a hint be spoken to its end.
var tells_beside := false

var _panel: PanelContainer
var _is_above := false
## Where it stood when it was opened, and in which frame that was.
var _began_above := false
var _opened_at := 0
## On the way from one edge to the other its size says nothing.
var _is_moving := false
## The frame in which it was last closed.
var _closed_at := -1
## Larger letters in a shallow window leave less room for the frame and portrait.
var _compact := false
var _column: VBoxContainer
## The portrait beside the words, or above them in an upright window.
var _row: BoxContainer
var _portrait: TextureRect
var _portrait_frame: PanelContainer
var _speaker: Label
var _message: Label
## One answer under the other, or two side by side where the box is drawn larger in a wide window.
var _options: GridContainer
var _entry: LineEdit
var _board: NamingBoard
var _hint: PromptLabel
## Which way the stick was last pushed: -1, 0 or 1.
var _stick := 0
## Seconds until it takes a confirming key, and since it opened, see HeldKeys.
var _settling := 0.0
var _open_for := 0.0
## What does not fit into the window drawn larger, such as the letters for a name on a phone,
## is drawn as large as the rest of the interface until the box closes.
var _fits_larger := true


func _ready() -> void:
	get_viewport().size_changed.connect(_fill_window)
	_fill_window()
	_build_interface()
	Upright.follow(self, _arrange)
	hide()


func say(speaker: String, lines: PackedStringArray) -> void:
	await _open()
	_speaker.text = speaker
	_speaker.show()
	_fit_words()
	_show_portrait(portrait_of(speaker))
	for index in lines.size():
		var line := lines[index]
		_message.text = line
		# After the last line the next press is for the world again: whoever just spoke
		# would begin anew.
		if index < lines.size() - 1:
			_hint.show_prompt("{interact}  CONTINUE", "", "TAP  CONTINUE")
		else:
			_hint.show_prompt("{interact}  CLOSE", "", "TAP  CLOSE")
		Sound.play(&"menu/talk")
		var spoken := Narration.name_of(line)
		tells_beside = Narration.is_beside(spoken)
		Sound.speak(spoken)
		await _answered
		Sound.stop_speaking()
	_show_portrait(null)
	_close()


## Null for things, and for people and creatures without a finished portrait.
func portrait_of(speaker: String) -> Texture2D:
	if PORTRAITS.has(speaker):
		return PORTRAITS[speaker]
	if session == null or speaker.is_empty() or speaker != session.world_state.get_fact(&"familiar_name", ""):
		return null
	return session.familiar.portrait()


## On a phone held upright, with large words, there is no room for it above them.
func _show_portrait(portrait: Texture2D) -> void:
	InventoryScreen.set_picture(_portrait, portrait)
	if _compact and portrait != null:
		_portrait.custom_minimum_size = portrait.get_size() * 2
	_portrait_frame.visible = portrait != null and not (scale.y > 1.0 and Upright.is_upright(size))


## Returns the index of the option the player picked. There is no way to cancel,
## so offer one as an option where the player may change their mind.
func choose(question: String, options: PackedStringArray, settles := false) -> int:
	assert(not options.is_empty())
	await _open()
	if settles:
		_settling = HeldKeys.SETTLE_SECONDS
	_speaker.hide()
	_fit_words()
	_message.text = question
	Sound.speak(Narration.name_of(question))
	_hint.show_prompt(
		"{move_up} / {move_down}  SELECT    {interact}  CHOOSE", "{move}  SELECT    {interact}  CHOOSE", "TAP  CHOOSE"
	)
	_options.columns = 2 if _compact and options.size() > 2 else 1
	for index in options.size():
		_add_option(options[index], index, options.size())
	(_options.get_child(0) as Button).grab_focus()
	var picked: int = await _answered
	Sound.play(&"menu/confirm")
	for button in _options.get_children():
		_options.remove_child(button)
		button.queue_free()
	_close()
	return picked


## Returns the name the player wrote with the keyboard or the letters below, or `suggestion` when they left it empty.
func ask(question: String, suggestion: String) -> String:
	await _open()
	_speaker.hide()
	_message.text = question
	Sound.speak(&"")
	_entry.text = suggestion
	_settling = HeldKeys.SETTLE_SECONDS
	_entry.show()
	_board.open()
	_fit_words()
	_board.suggest(_hint)
	await _answered
	var answer := _entry.text.strip_edges()
	_entry.hide()
	_board.hide()
	_close()
	return answer if not answer.is_empty() else suggestion


func _open() -> void:
	while visible:
		await closed
	_stick = _stick_direction(Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	HeldKeys.let_go_first()
	_settling = 0.0
	_open_for = 0.0
	show()
	add_to_group(TALKING)
	# In the middle of a talk it stays where it is.
	_opened_at = Engine.get_process_frames()
	_began_above = _is_above and _opened_at - _closed_at <= 1
	_stand_above(_began_above)
	_clear_the_way()
	opened.emit()


func _close() -> void:
	hide()
	if not _fits_larger:
		_fits_larger = true
		_fill_window()
	tells_beside = false
	remove_from_group(TALKING)
	if is_in_group(ABOVE):
		remove_from_group(ABOVE)
	_closed_at = Engine.get_process_frames()
	Sound.stop_speaking()
	closed.emit()


func _process(delta: float) -> void:
	_settling = maxf(0.0, _settling - delta)
	_open_for += delta
	if visible:
		_fit_or_shrink()
		# The view may still be on its way.
		_clear_the_way()


## Words that wrap know how high they are only once they have their width.
func _fit_or_shrink() -> void:
	if scale.y <= 1.0 or Engine.get_process_frames() - _opened_at < SIZED_AFTER:
		return
	var is_cut := _board.visible and not _board.shows_all_letters()
	# On a phone held upright a third of the world stays above it.
	is_cut = is_cut or Upright.is_upright(size) and _panel.size.y + _from_edge() > size.y * UPRIGHT_SHARE
	if is_cut or _panel.size.x + 2.0 * _panel.offset_left > size.x + 0.5 or _panel.size.y + 2.0 * _from_edge() > size.y + 0.5:
		_fits_larger = false
		_fill_window()


## Goes up, if less of those who talk is covered there. As soon as it has the size for its
## words it does not come down again before the talk is over.
func _clear_the_way() -> void:
	var is_new := Engine.get_process_frames() - _opened_at <= SIZED_AFTER
	if _is_moving or not visible or not who_talks.is_valid() or (_is_above and not is_new):
		return
	# Those who talk are in places of the window, the box in its own, which may be drawn larger.
	var to_window := get_global_transform()
	var box := Rect2(_panel.position, _panel.size)
	var above := to_window * Rect2(Vector2(box.position.x, _from_edge()), box.size)
	var below := to_window * Rect2(Vector2(box.position.x, size.y - _from_edge() - box.size.y), box.size)
	var covered_below := 0.0
	var covered_above := 0.0
	for body: Rect2 in who_talks.call():
		covered_below += below.intersection(body).get_area()
		covered_above += above.intersection(body).get_area()
	var goes_up := covered_above < covered_below
	if is_new and covered_above == covered_below:
		goes_up = _began_above
	if goes_up != _is_above:
		_stand_above(goes_up)


func _stand_above(is_above: bool) -> void:
	_is_moving = true
	_is_above = is_above
	_panel.anchor_top = 0.0 if is_above else 1.0
	_panel.anchor_bottom = _panel.anchor_top
	_panel.grow_vertical = Control.GROW_DIRECTION_END if is_above else Control.GROW_DIRECTION_BEGIN
	_panel.offset_top = _from_edge() if is_above else -_from_edge()
	_panel.offset_bottom = _panel.offset_top
	_is_moving = false
	if is_above:
		add_to_group(ABOVE)
	elif is_in_group(ABOVE):
		remove_from_group(ABOVE)


## Keys and gamepad. Handled before the focused button sees them, so that every
## key works the same way for lines and for options.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if HeldKeys.is_too_early(event, _settling, _open_for):
		# Only a press after a pause is meant for what is shown now: pressing on waits longer.
		_settling = HeldKeys.SETTLE_SECONDS
		HeldKeys.let_go_first()
		get_viewport().set_input_as_handled()
		return
	if _entry.visible:
		_input_while_typing(event)
		return
	var step := 0
	if event is InputEventJoypadMotion:
		if event.axis != JOY_AXIS_LEFT_Y:
			return
		var direction := _stick_direction(event.axis_value)
		if direction != _stick:
			step = direction
		_stick = direction
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_answered.emit(_selected_option())
		return
	elif event.is_action_pressed("move_up", true) or event.is_action_pressed("ui_up", true):
		step = -1
	elif event.is_action_pressed("move_down", true) or event.is_action_pressed("ui_down", true):
		step = 1
	else:
		return
	get_viewport().set_input_as_handled()
	if step != 0 and _options.get_child_count() > 0:
		var index := wrapi(_selected_option() + step, 0, _options.get_child_count())
		(_options.get_child(index) as Button).grab_focus()


## The board handles the suggestion and gamepad. Once editing, the line takes text.
func _input_while_typing(event: InputEvent) -> void:
	if _board.handle(event):
		if _entry.editable:
			_settling = 0.0
		get_viewport().set_input_as_handled()
		return
	var is_done := event.is_action_pressed("ui_text_submit")
	if is_done:
		_answered.emit(-1)
	if is_done or event.is_action("ui_cancel") or event.is_action("ui_focus_next") or event.is_action("ui_focus_prev"):
		get_viewport().set_input_as_handled()


## A click or tap anywhere moves on from a line. Options are buttons.
func _gui_input(event: InputEvent) -> void:
	var clicked: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if clicked and _options.get_child_count() == 0 and not _entry.visible:
		accept_event()
		_answered.emit(-1)


## The option with the focus, or -1 while a line is shown.
func _selected_option() -> int:
	for button: Button in _options.get_children():
		if button.has_focus():
			return button.get_index()
	return mini(_options.get_child_count(), 1) - 1


func _stick_direction(value: float) -> int:
	return int(signf(value)) if absf(value) > STICK_THRESHOLD else 0


func _build_interface() -> void:
	var panel := PanelContainer.new()
	_panel = panel
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_stand_above(false)
	panel.resized.connect(_clear_the_way)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.theme_type_variation = &"MenuFrame"
	panel.add_to_group(NoticeLine.BOXES)
	add_child(panel)

	var row := BoxContainer.new()
	_row = row
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 21)
	panel.add_child(row)
	_portrait_frame = PanelContainer.new()
	_portrait_frame.theme_type_variation = &"WindowFrame"
	_portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_frame.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_portrait_frame.hide()
	row.add_child(_portrait_frame)
	_portrait = InventoryScreen.make_picture(null)
	_portrait_frame.add_child(_portrait)

	var column := VBoxContainer.new()
	_column = column
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)
	row.add_child(column)
	_speaker = _add_label(column, &"BrassLabel")
	_message = _add_label(column, &"LargeLabel")
	_message.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.custom_minimum_size.y = MESSAGE_HEIGHT
	_options = GridContainer.new()
	_options.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_options.add_theme_constant_override("h_separation", OPTION_GAP)
	_options.add_theme_constant_override("v_separation", OPTION_GAP)
	column.add_child(_options)
	_entry = LineEdit.new()
	_entry.max_length = NAME_LENGTH
	_entry.context_menu_enabled = false
	# On a touch screen the letters below are enough.
	_entry.virtual_keyboard_enabled = false
	_entry.custom_minimum_size.y = ENTRY_HEIGHT
	_entry.hide()
	column.add_child(_entry)
	_board = NamingBoard.new()
	_board.entry = _entry
	_board.done.connect(_answered.emit.bind(-1))
	_board.hide()
	column.add_child(_board)
	_hint = _add_label(column, &"BrassLabel")
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fill_window()


## Between the box and the edge, in units of the rest of the interface.
func _from_edge() -> float:
	return 1.0 if _compact else FROM_EDGE / scale.y


## Heights that are not of words are kept in units of the rest of the interface.
func _fill_window() -> void:
	LargeLetters.fill_window(self, LargeLetters.LARGER if _fits_larger else 1.0)
	if _message != null:
		_compact = scale.y > 1.0 and not Upright.is_upright(size)
		_panel.theme_type_variation = &"LeatherFrame" if _compact else &"MenuFrame"
		_column.add_theme_constant_override("separation", 3 if _compact else 10)
		_row.add_theme_constant_override("separation", 6 if _compact else 21)
		_message.custom_minimum_size.y = 0.0 if _compact else MESSAGE_HEIGHT / scale.y
		_fit_words()
		_options.columns = 2 if _compact and _options.get_child_count() > 2 else 1
		_board.compact = _compact
		_show_portrait(_portrait.texture)
		_entry.custom_minimum_size.y = ENTRY_HEIGHT / scale.y
		_arrange(Upright.is_upright(size))
		_stand_above(_is_above)
		for button: Button in _options.get_children():
			_size_option(button, _options.get_child_count())
		if _board.visible:
			_board.fit_keys()


func _fit_words() -> void:
	var small := _compact and (_board.visible or _speaker.visible)
	_message.theme_type_variation = &"SmallLabel" if small else &"LargeLabel"
	_hint.theme_type_variation = &"SmallLabel" if _compact and _board.visible else &"BrassLabel"


func _arrange(upright: bool) -> void:
	_row.vertical = upright
	# Drawn larger, it has the whole width of a phone.
	_panel.offset_left = 3.0 if _compact else (MARGIN_UPRIGHT if upright else MARGIN) / scale.x
	_panel.offset_right = -_panel.offset_left


func _add_label(parent: Control, look: StringName) -> PromptLabel:
	var label := PromptLabel.new()
	label.theme_type_variation = look
	parent.add_child(label)
	return label


## Large enough for a finger, unless there are so many that they would not fit.
func _size_option(button: Button, count: int) -> void:
	button.theme_type_variation = &"CompactChoice" if _compact else &"ChoiceButton"
	if _compact:
		button.custom_minimum_size.y = 48
		return
	var rows := ceili(float(count) / _options.columns)
	var room := floorf((size.y - AROUND_OPTIONS / scale.y) / rows) - OPTION_GAP
	var usual := OPTION_HEIGHT / scale.y
	button.custom_minimum_size.y = maxf(usual, minf(FingerSize.least(self, OPTION_HEIGHT), room))


func _add_option(text: String, index: int, count: int) -> void:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	# Drawn larger in a narrow window, a long answer takes two lines.
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(_answered.emit.bind(index))
	_options.add_child(button)
	_size_option(button, count)
