extends CanvasLayer
## The talk with the workshop inside the game: two small buttons at the left edge, one to
## hold while speaking and one that opens the chat. On a keyboard V is held to speak and Enter opens
## the chat, while the player may walk.
##
## It lies above every screen of the game, but never over the ring to walk with. While
## somebody types or speaks, no key reaches the game. Everything here is touched and clicked
## through _input(), before the game hears of it; only the letters go the way of the engine.

enum Who { YOU, WORKSHOP, NOTE }

const LAYER := 120
const TALK_KEY := KEY_V
const CHAT_KEYS: Array[Key] = [KEY_ENTER, KEY_KP_ENTER]
const SWITCH_KEY := KEY_C
const TAKE_KEY := KEY_T
const MOST_LINES := 60
const EDGE := 12.0
const GAP := 6.0
## Above the ring: its height, its distance from the edge, and some room.
const RING_ROOM := 294.0
## A finger needs more than a mouse.
const BUTTON_BY_TOUCH := 84.0
const BUTTON_BY_KEYS := 54.0
const WIDTH := 560.0
const HEIGHT_UPRIGHT := 600.0
const LEAST_HEIGHT := 240.0
const TOAST_WIDTH := 480.0
## So that a button of the strip stays under the finger when its words change.
const FIRST_WIDTH := 150.0
const SECOND_WIDTH := 120.0
## A line beside the closed chat stays so long, and longer for each letter.
const TOAST_SECONDS := 3.0
const SECONDS_A_LETTER := 0.06
const NO_FINGER := -1
const MOUSE := 1000
const V_KEY := 1001

const YOU := "You: "
const PIXEL := 3.0
const DARK := Color("#172422")
const BRASS := Color("#d9b46a")
const PAPER := Color("#f3e6bd")
const RED := Color("#d3543c")
const LOOKS: Dictionary[Who, StringName] = {Who.YOU: &"LargeBrassLabel", Who.WORKSHOP: &"LargeLabel", Who.NOTE: &"MintLabel"}
const MICROPHONE: Array[String] = [
	"...###...", "...###...", "...###...", ".#.###.#.", ".#.###.#.", ".#.....#.", "..#####..", "....#....", "....#....", "..#####..",
]
const BUBBLE: Array[String] = [
	".#########.", "###########", "##.##.##.##", "##.##.##.##", "###########", ".#########.", "..###......", "..##.......", "..#........",
]
const CROSS: Array[String] = ["##...##", ".##.##.", "..###..", ".##.##.", "##...##"]
const ARROW: Array[String] = ["..#....", "..###..", "..#####", "..###..", "..#...."]


## A square with a picture of pixels in it.
class Knob extends Control:
	var picture: Array[String] = []
	var is_down := false
	var has_news := false

	func _init(pixels: Array[String]) -> void:
		picture = pixels
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func press(down: bool) -> void:
		if down != is_down:
			is_down = down
			queue_redraw()

	func note_news(news: bool) -> void:
		if news != has_news:
			has_news = news
			queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(DARK, 0.85))
		draw_rect(Rect2(Vector2.ZERO, size).grow(-PIXEL / 2.0), RED if is_down else BRASS, false, PIXEL)
		var corner := ((size - Vector2(picture[0].length(), picture.size()) * PIXEL) / 2.0).snappedf(PIXEL)
		for row in picture.size():
			for column in picture[row].length():
				if picture[row][column] == "#":
					draw_rect(Rect2(corner + Vector2(column, row) * PIXEL, Vector2.ONE * PIXEL), RED if is_down else PAPER)
		if has_news:
			draw_rect(Rect2(size.x - 5 * PIXEL, 2 * PIXEL, 3 * PIXEL, 3 * PIXEL), RED)


var link: Node
var is_open := false

var _all := Control.new()
var _speak_tab := Knob.new(MICROPHONE)
var _chat_tab := Knob.new(BUBBLE)
var _panel := PanelContainer.new()
var _title := Label.new()
var _close := Knob.new(CROSS)
var _line := LineEdit.new()
var _speak := Knob.new(MICROPHONE)
var _send := Knob.new(ARROW)
var _scroll := ScrollContainer.new()
var _lines := VBoxContainer.new()
var _toast := PanelContainer.new()
var _toast_words := Label.new()
var _toast_seconds := 0.0
## On a page: the text field over the line.
var _field: RefCounted
var _change := Button.new()
## A strip with words and two buttons: old and new in turn, or a question.
var _strip := PanelContainer.new()
var _strip_words := Label.new()
var _first := Button.new()
var _second := Button.new()
var _on_first: Callable
var _on_second: Callable
## Shows one side of what is compared: "before" or "after".
var _show_side: Callable
var _side := "after"
var _is_switching := false
## Several versions to leaf through: their names, which one is seen, and what shows and takes one.
var _versions: PackedStringArray = []
var _version := 0
var _show_version: Callable
var _take_version: Callable

var _wants_code := false
## The finger, the mouse or the key that holds the button to speak.
var _speaker := NO_FINGER
var _dragging := NO_FINGER
## What was on the screen when the person began to speak.
var _moment := {}
## Who had the keys before, and whoever hears nothing now: [node, its four switches].
var _focus_before: Control
var _deaf: Array[Array] = []
## The player who stands still meanwhile.
var _held: WeakRef
var _field_has_keys := false
## The words that the browser has understood last.
var _heard_line: Label


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	if OS.has_feature("web"):
		_field = load(link.here("live_field.gd")).new()
		_field.submitted.connect(_on_enter)
		_field.wanted.connect(_on_field_wanted)
		_field.left.connect(_stop_typing)
		_field.closed.connect(close)
	link.sounds.recorded.connect(_on_recorded)
	link.speech.heard.connect(_on_words)
	link.speech.failed.connect(_on_not_heard)
	link.speech.hearing.connect(_show_toast)
	link.speech.listening.connect(func() -> void: _show_toast("Listening. Let go when you have said it."))


func _process(delta: float) -> void:
	# After a change of the scene that one is the last.
	if get_index() != get_parent().get_child_count() - 1:
		get_parent().move_child(self, -1)
	_place()
	if _toast.visible and _speaker == NO_FINGER:
		_toast_seconds -= delta
		_toast.visible = _toast_seconds > 0.0 and not is_open


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		# Nobody goes on listening behind the back of the person.
		if _speaker != NO_FINGER:
			_end_speaking(false)


# What the link calls.


## A line of the game itself about the workshop.
func note(words: String) -> void:
	_add_line(Who.NOTE, words)


## What the agent says.
func show_answer(words: String) -> void:
	if words.is_empty():
		return
	_add_line(Who.WORKSHOP, words)
	if not is_open:
		_chat_tab.note_news(true)
		_show_toast(words)


## What was understood of what the person said. The workshop may put it right once more.
func show_heard(words: String) -> void:
	if is_instance_valid(_heard_line):
		_heard_line.text = YOU + words
		_heard_line = null
	else:
		_add_line(Who.YOU, words)
	if not is_open:
		_show_toast("\"%s\"" % words)


func ask_for_code() -> void:
	_wants_code = true
	_set_hint("Code")
	note("Which code does the workshop show? Type it here.")
	if not is_open:
		_chat_tab.note_news(true)
		_show_toast("The workshop asks for its code. Open the chat to type it.")


## Let the person see both sides in turn. `show_side` gets "before" or "after".
func compare(show_side: Callable) -> void:
	_show_side = show_side
	_side = "before"
	_name_side()


## Let the person leaf through versions. The first is how it is now, and the second is seen already.
func leaf(names: PackedStringArray, show_version: Callable, take: Callable) -> void:
	_show_side = Callable()
	_versions = names
	_show_version = show_version
	_take_version = take
	_version = 1
	_name_version()


## Let the person choose between two. What they choose is said to the workshop.
func choose(words: String, choices: Array) -> void:
	var say := func(said: String) -> void:
		link.tell({"words": said}, await link.looks.moment())
	_ask(words, choices[0][0], choices[1][0], say.bind(choices[0][1]), say.bind(choices[1][1]))


## Out of the picture for a moment. It stays where it is, because a hidden line loses the keys.
func step_aside(is_aside: bool) -> void:
	_all.modulate.a = 0.0 if is_aside else 1.0


func redraw() -> void:
	_all.queue_redraw()


# Keys, fingers and the mouse.


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		_on_key(event)
	elif event is InputEventScreenTouch:
		_on_pointer(event.index, event.position, event.pressed)
	elif event is InputEventScreenDrag:
		_on_drag(event.index, event.position, event.relative)
	elif event is InputEventMouseButton:
		_on_mouse_button(event)
	elif event is InputEventMouseMotion:
		_on_drag(MOUSE, event.position, event.relative)
	elif is_busy():
		# A gamepad would go on playing.
		get_viewport().set_input_as_handled()


## Whether somebody types or speaks.
func is_busy() -> bool:
	return _speaker != NO_FINGER or is_typing()


func is_typing() -> bool:
	return is_open and (_field_has_keys if _field != null else _line.has_focus())


func _on_key(event: InputEventKey) -> void:
	var code := event.keycode if event.keycode != KEY_NONE else event.physical_keycode
	if _speaker != NO_FINGER:
		get_viewport().set_input_as_handled()
		if _speaker == V_KEY and code == TALK_KEY and not event.pressed:
			_end_speaking(true)
		elif code == KEY_ESCAPE and event.pressed:
			_end_speaking(false)
		_let_go_of_keys()
	elif is_typing():
		# The letters go on to the line, and to nobody else.
		_deafen()
		if code == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			if event.pressed:
				close()
		elif code in [KEY_TAB, KEY_UP, KEY_DOWN]:
			get_viewport().set_input_as_handled()
		_let_go_of_keys()
	elif event.pressed and not event.echo:
		if code in CHAT_KEYS and _may_walk():
			get_viewport().set_input_as_handled()
			open(true)
		elif code == TALK_KEY and not _somebody_types():
			get_viewport().set_input_as_handled()
			_begin_speaking(V_KEY)
		elif code == SWITCH_KEY and _strip.visible and _is_comparing() and not _somebody_types():
			get_viewport().set_input_as_handled()
			_switch_side()
		elif code in [SWITCH_KEY, TAKE_KEY] and _strip.visible and _is_leafing() and not _somebody_types():
			get_viewport().set_input_as_handled()
			if code == SWITCH_KEY:
				_turn_over()
			else:
				_end_leafing()


## In a menu or a talk, Enter means something else.
func _may_walk() -> bool:
	var main := get_tree().current_scene as Main
	return main != null and main.is_node_ready() and main.world.player.input_enabled


## A name, somewhere in the game.
func _somebody_types() -> bool:
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return true
	return get_tree().root.find_children("*", "Control", true, false).any(func(control: Control) -> bool:
		return (control is NamingBox or control is NamingBoard) and control.is_visible_in_tree()
	)


func _on_mouse_button(event: InputEventMouseButton) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		# The engine makes it out of a touch that was here already.
		if _is_mine(event.position):
			get_viewport().set_input_as_handled()
	elif event.button_index == MOUSE_BUTTON_LEFT:
		_on_pointer(MOUSE, event.position, event.pressed)
	elif event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and _is_mine(event.position):
		get_viewport().set_input_as_handled()
		_scroll.scroll_vertical += 40 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -40


func _on_pointer(finger: int, at: Vector2, is_down: bool) -> void:
	if not is_down:
		if finger == _speaker:
			_end_speaking(true)
			get_viewport().set_input_as_handled()
		elif finger == _dragging:
			_dragging = NO_FINGER
			get_viewport().set_input_as_handled()
		return
	if not _is_mine(at):
		if is_typing():
			_stop_typing()
		return
	get_viewport().set_input_as_handled()
	if _hits(_speak_tab, at) or _hits(_speak, at):
		if _speaker == NO_FINGER:
			_begin_speaking(finger)
	elif _hits(_chat_tab, at):
		if is_open:
			close()
		else:
			# On a phone the keyboard of the device would cover half of the game at once.
			open(finger == MOUSE)
	elif _hits(_close, at):
		close()
	elif _hits(_send, at):
		_on_submitted(_field.text() if _field != null else _line.text)
	elif _hits(_line, at):
		_begin_typing()
	elif _hits(_change, at):
		_change_way()
	elif _hits(_first, at):
		_on_first.call()
	elif _hits(_second, at):
		_on_second.call()
	else:
		_dragging = finger


func _on_drag(finger: int, at: Vector2, relative: Vector2) -> void:
	if finger == _dragging:
		_scroll.scroll_vertical -= roundi(relative.y)
		get_viewport().set_input_as_handled()
	elif finger == _speaker or finger == MOUSE and _is_mine(at):
		get_viewport().set_input_as_handled()


func _hits(control: Control, at: Vector2) -> bool:
	return control.is_visible_in_tree() and control.get_global_rect().has_point(at)


func _is_mine(at: Vector2) -> bool:
	return [_speak_tab, _chat_tab, _panel, _strip].any(func(control: Control) -> bool: return _hits(control, at))


## Nobody else hears of a key from now on. Whatever has come into the tree since the last time
## is among them. This comes first, see _process(), so it is in time for this very key.
func _deafen() -> void:
	_hold_player()
	for node: Node in link.scripts.all_nodes():
		if node == self or node == link or is_ancestor_of(node):
			continue
		var hears := [node.is_processing_input(), node.is_processing_shortcut_input(), node.is_processing_unhandled_input(), node.is_processing_unhandled_key_input()]
		if true in hears:
			_deaf.append([weakref(node), hears])
			node.set_process_input(false)
			node.set_process_shortcut_input(false)
			node.set_process_unhandled_input(false)
			node.set_process_unhandled_key_input(false)


## As in a menu: nobody walks, nothing begins, and the game does not pause when the keyboard of a
## phone takes the focus of the page.
func _hold_player() -> void:
	if _may_walk():
		var player: PlayerController = (get_tree().current_scene as Main).world.player
		player.input_enabled = false
		_held = weakref(player)


func _let_hear() -> void:
	var player: PlayerController = _held.get_ref() if _held != null else null
	if player != null:
		player.input_enabled = true
	_held = null
	for entry in _deaf:
		var node: Node = entry[0].get_ref()
		if node == null:
			continue
		if entry[1][0]:
			node.set_process_input(true)
		if entry[1][1]:
			node.set_process_shortcut_input(true)
		if entry[1][2]:
			node.set_process_unhandled_input(true)
		if entry[1][3]:
			node.set_process_unhandled_key_input(true)
	_deaf.clear()


## Walking asks which keys are down, whoever got the event.
func _let_go_of_keys() -> void:
	for action in InputMap.get_actions():
		if Input.is_action_pressed(action):
			Input.action_release(action)


# The chat.


func open(to_type: bool) -> void:
	is_open = true
	_panel.show()
	_toast.hide()
	_chat_tab.note_news(false)
	_place()
	if to_type:
		_begin_typing()


func close() -> void:
	_stop_typing()
	is_open = false
	_panel.hide()
	if _field != null:
		_field.hide()


func _begin_typing() -> void:
	if is_typing():
		return
	_focus_before = get_viewport().gui_get_focus_owner()
	# First of all, because the game pauses when the page takes the keys away from it.
	_deafen()
	_let_go_of_keys()
	if _field != null:
		_field_has_keys = true
		_field.focus()
		return
	_line.focus_mode = Control.FOCUS_ALL
	_line.grab_focus()
	_line.edit()


## A finger is on the field, or it has the keys.
func _on_field_wanted() -> void:
	if not _field_has_keys:
		_deafen()
		_let_go_of_keys()
		_field_has_keys = true


func _stop_typing() -> void:
	if not is_typing():
		return
	if _field != null:
		_field_has_keys = false
		_field.leave()
	else:
		_line.release_focus()
		# So that no arrow key of the game ever leads here.
		_line.focus_mode = Control.FOCUS_NONE
		if is_instance_valid(_focus_before) and _focus_before.is_visible_in_tree():
			_focus_before.grab_focus()
	_focus_before = null
	if _speaker == NO_FINGER:
		_let_hear()


func _set_hint(words: String) -> void:
	_line.placeholder_text = words
	if _field != null:
		_field.hint(words)


## Enter on an empty line leads back to the game. In the start menu the next one begins it.
func _on_enter(words: String) -> void:
	if words.strip_edges().is_empty():
		close()
	else:
		_on_submitted(words)


func _on_submitted(words: String) -> void:
	words = words.strip_edges()
	_line.clear()
	if _field != null:
		_field.write("")
	if Prompts.device == Prompts.Device.TOUCH:
		# The keyboard covers what is about to change.
		_stop_typing()
	if words.is_empty():
		return
	if _wants_code:
		_wants_code = false
		_set_hint("")
		link.use_code(words)
		# Nobody has anything to say yet, and Enter shall begin the game.
		_stop_typing()
		return
	_add_line(Who.YOU, words)
	if not link.tell({"words": words}, await link.looks.moment()):
		note("There is no workshop at the moment.")


func _add_line(who: Who, words: String) -> void:
	var line := Label.new()
	line.theme_type_variation = LOOKS[who]
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.text = (YOU if who == Who.YOU else "") + words
	_lines.add_child(line)
	# The newest stands under the line to type in, where no keyboard on the screen covers it.
	_lines.move_child(line, 0)
	_scroll.scroll_vertical = 0
	if _lines.get_child_count() > MOST_LINES:
		_lines.get_child(-1).queue_free()


func _show_toast(words: String) -> void:
	_toast_words.text = words
	_toast_seconds = TOAST_SECONDS + words.length() * SECONDS_A_LETTER
	_toast.visible = not is_open


# Speaking.


func _begin_speaking(finger: int) -> void:
	_speaker = finger
	_moment = {}
	for knob: Knob in [_speak, _speak_tab]:
		knob.press(true)
	_deafen()
	_let_go_of_keys()
	_heard_line = null
	link.speech.listen()
	_catch_moment()


## "That one" is what was there when the button was pressed.
func _catch_moment() -> void:
	_moment = await link.looks.moment()


func _end_speaking(keeps: bool) -> void:
	_speaker = NO_FINGER
	for knob: Knob in [_speak, _speak_tab]:
		knob.press(false)
	_toast_seconds = 0.0
	link.speech.stop(keeps)
	if not is_typing():
		_let_hear()


func _on_recorded(sound: PackedByteArray, kind: String) -> void:
	link.speech.expect_words()
	await _send_spoken({"sound": Marshalls.raw_to_base64(sound), "kind": kind})


## The browser has written them down. The workshop puts the names right.
func _on_words(words: String, way: String) -> void:
	_heard_line = null
	show_heard(words)
	_heard_line = _lines.get_child(0)
	await _send_spoken({"words": words, "way": way})


func _send_spoken(said: Dictionary) -> void:
	while _moment.is_empty():
		await get_tree().process_frame
	if not link.tell(said, _moment):
		link.speech.got_words()
		_tell_here("There is no workshop at the moment.")


## Something about the talk itself.
func _tell_here(words: String) -> void:
	if is_open:
		note(words)
	else:
		_show_toast(words)


func _on_not_heard(why: String) -> void:
	_tell_here(why)
	if why == link.sounds.TOO_SHORT:
		return
	# Never by itself to a service outside: that is only for whoever turns it on.
	var other: String = link.speech.other_at_home()
	if other != link.speech.way:
		_ask("Shall the %s write your words down?" % link.speech.NAMES[other], "YES", "NO", link.speech.use.bind(other))


func _change_way() -> void:
	var other: String = link.speech.next()
	if other == link.speech.SERVICE:
		_ask("The maker of the browser would write your words down. Your voice leaves the house then.", "TURN ON", "NO", func() -> void:
			link.speech.use(other)
		, link.speech.use.bind(link.speech.WORKSHOP))
	else:
		link.speech.use(other)


# The strip.


func _ask(words: String, yes: String, no: String, on_yes: Callable, on_no := Callable()) -> void:
	if _is_comparing() or _is_leafing():
		return
	_show_strip(words, yes, no, func() -> void:
		_strip.hide()
		on_yes.call()
	, func() -> void:
		_strip.hide()
		if on_no.is_valid():
			on_no.call()
	)


func _show_strip(words: String, first: String, second: String, on_first: Callable, on_second: Callable) -> void:
	_strip_words.text = words
	_first.text = first
	_second.text = second
	_on_first = on_first
	_on_second = on_second
	_strip.show()


func _is_comparing() -> bool:
	return _strip.visible and _show_side.is_valid()


func _switch_side() -> void:
	if _is_switching:
		return
	_is_switching = true
	_side = "after" if _side == "before" else "before"
	await _show_side.call(_side)
	_name_side()
	_is_switching = false


func _name_side() -> void:
	var is_old := _side == "before"
	_show_strip(
		"This is how it was." if is_old else "This is how it is now.",
		"SHOW THE NEW" if is_old else "SHOW THE OLD", "DONE", _switch_side, _end_compare
	)


func _end_compare() -> void:
	if _is_switching:
		return
	if _side == "before":
		await _switch_side()
	_strip.hide()
	_show_side = Callable()


func _is_leafing() -> bool:
	return _strip.visible and not _versions.is_empty()


func _turn_over() -> void:
	if _is_switching:
		return
	_is_switching = true
	_version = (_version + 1) % _versions.size()
	await _show_version.call(_version)
	_is_switching = false
	_name_version()


func _name_version() -> void:
	var is_now := _version == 0
	_show_strip(
		"This is how it is now." if is_now else "Version %d of %d." % [_version, _versions.size() - 1],
		"NEXT", "LEAVE IT SO" if is_now else "TAKE THIS", _turn_over, _end_leafing
	)


## Whatever is taken comes from the workshop, so the game first goes back to how it is now.
func _end_leafing() -> void:
	if _is_switching:
		return
	var taken := _versions[_version] if _version > 0 else ""
	_strip.hide()
	_versions = []
	if not taken.is_empty():
		await _show_version.call(0)
		_take_version.call(taken)


# How it looks.


func _build() -> void:
	_all.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_all.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_all.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_all)
	for tab: Knob in [_speak_tab, _chat_tab]:
		_all.add_child(tab)
	_panel.theme_type_variation = &"MenuFrame"
	_all.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", int(EDGE))
	_panel.add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	_title.theme_type_variation = &"LargeBrassLabel"
	_title.text = "Workshop"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_change.text = "CHANGE"
	_set_up_button(_change)
	head.add_child(_change)
	head.add_child(_close)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(GAP))
	column.add_child(row)
	_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line.focus_mode = Control.FOCUS_NONE
	_line.keep_editing_on_text_submit = true
	_line.context_menu_enabled = false
	_line.text_submitted.connect(_on_enter)
	row.add_child(_line)
	row.add_child(_speak)
	row.add_child(_send)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_scroll)
	_lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lines.add_theme_constant_override("separation", int(GAP))
	_scroll.add_child(_lines)
	_panel.hide()

	_toast.theme_type_variation = &"MenuFrame"
	_toast_words.theme_type_variation = &"LargeLabel"
	_toast_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.add_child(_toast_words)
	_toast.hide()
	_all.add_child(_toast)

	_strip.theme_type_variation = &"MenuFrame"
	var parts := HBoxContainer.new()
	parts.add_theme_constant_override("separation", int(EDGE))
	_strip_words.theme_type_variation = &"LargeLabel"
	_strip_words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_strip_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parts.add_child(_strip_words)
	for button: Button in [_first, _second]:
		_set_up_button(button)
		parts.add_child(button)
	_first.custom_minimum_size.x = FIRST_WIDTH
	_second.custom_minimum_size.x = SECOND_WIDTH
	_strip.add_child(parts)
	_strip.hide()
	_all.add_child(_strip)
	for box: PanelContainer in [_panel, _toast, _strip]:
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE


## It is pressed through _input() and never has the keys.
static func _set_up_button(button: Button) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.theme_type_variation = &"ChoiceButton"
	button.custom_minimum_size.y = BUTTON_BY_KEYS


## The buttons stand above the ring, whether it is there or not, so they never jump. The chat
## stands at the top and ends above it.
func _place() -> void:
	var area := _all.get_viewport_rect().size
	var is_upright := Upright.is_upright(area)
	var by_touch := Prompts.device == Prompts.Device.TOUCH or is_upright
	var button := Vector2.ONE * (BUTTON_BY_TOUCH if by_touch else BUTTON_BY_KEYS)
	var bottom := area.y - RING_ROOM
	for knob: Knob in [_speak, _send, _close]:
		knob.custom_minimum_size = button if knob != _close else Vector2.ONE * BUTTON_BY_KEYS
	_speak_tab.size = button
	_chat_tab.size = button
	_speak_tab.position = Vector2(0, bottom - button.y)
	_chat_tab.position = _speak_tab.position - Vector2(0, button.y + GAP)
	var beside := button.x + EDGE
	_panel.position = Vector2(EDGE if is_upright else beside, EDGE)
	_panel.size = Vector2(
		area.x - 2 * EDGE if is_upright else minf(WIDTH, area.x - beside - EDGE),
		clampf(HEIGHT_UPRIGHT if is_upright else bottom - EDGE, LEAST_HEIGHT, _chat_tab.position.y - 2 * EDGE if is_upright else bottom - EDGE),
	)
	if _toast.visible:
		var width := minf(TOAST_WIDTH, area.x - beside - EDGE)
		_toast.custom_minimum_size.x = width
		_toast.size = Vector2(width, 0)
		_toast.position = Vector2(beside, maxf(EDGE, bottom - _toast.get_combined_minimum_size().y))
	if _strip.visible:
		# Beside the chat, or between it and the buttons.
		var width := area.x - 2 * EDGE if is_upright else area.x - beside - WIDTH - 2 * EDGE
		_strip.size = Vector2(width, 0)
		_strip.position = Vector2(area.x - width - EDGE, _chat_tab.position.y - _strip.size.y - GAP if is_upright else EDGE)
	_title.text = "Ears: " + link.speech.NAMES[link.speech.way] if link.speech.ways.size() > 1 else "Workshop"
	_change.visible = link.speech.ways.size() > 1
	if _field != null and is_open:
		# The frame of the line stays around it.
		var inside := get_viewport().get_final_transform() * _line.get_global_rect().grow(-2 * PIXEL)
		var window := Vector2(get_window().size)
		_field.place(Rect2(inside.position / window, inside.size / window))
