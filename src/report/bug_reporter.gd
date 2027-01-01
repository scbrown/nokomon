class_name BugReporter
extends CanvasLayer
## "Something is wrong": a bug report that can be made at any moment, also when the game
## is stuck. An autoload, a layer above everything else, and the last node under the
## root, so that it is the first to hear every press: nothing below can keep the report
## key from it. While its window is open the game stands still and hears nothing.
##
## It remembers what was pressed since the last start point (a new game, a load, the
## begin of a battle), and at least the last two minutes, see ReportRing. The state and
## the picture are taken at the moment of the press, before the window is drawn.
## Letters typed into a text field are never kept. The form of a report is in
## docs/book/src/making/bug-reports.md; ReportFormat holds the game to it.

const ACTION := &"report"
## Two fingers held still so long, a second and a half, open the report on any screen, where the small button
## would lie on something.
const HOLD_TICKS := 90
## A finger that moves further is not holding still.
const HOLD_SLACK := 40.0
## So many ticks before the start point are kept as well: two minutes.
const KEPT_SECONDS := 120
const LAYER := 120
## The word on the small button. A lone "!" beside the goal looks like the mark of a quest.
const BUTTON_WORD := "REPORT"
const BUTTON_LETTERS: Font = preload("res://assets/fonts/galmuri11-bold.fnt")
## Two units to a pixel of a letter, so the word stays whole on a phone, at half the size.
const BUTTON_LETTER_SIZE := 24
const BUTTON_SIZE := Vector2(120, 70)
const BUTTON_MARGIN := 6.0
## However small the window, the button stays beside the pause button and not over the world.
const HIGHEST_BUTTON := 96.0
## The picture is made smaller until its PNG fits.
const SHRINKS := 4

static var current: BugReporter
## Returns what the game knows of this moment: {"place", "now", "screen"}, see Main.
static var describe := Callable()
## Main knows whether the player has the world to themselves.
static var can_show_answer := Callable()
## Returns the place of the touch pause button, which the small button stands below, or an
## empty Rect2 where there is none.
static var touch_pause := Callable()
## Returns whether a point lies on a control of touch, the ring or a button: (Vector2) -> bool.
## A finger there walks or presses, and is not one of two held still.
static var on_touch_control := Callable()
## Set by the replay tool: no window opens and nothing is recorded twice.
static var is_replaying := false

var ring := ReportRing.new()
var engine_log := ReportLog.new()
## An enclosing application can take the same JSON directly, without the page outbox.
var deliver: Callable
var sending: ReportSending
var form: ReportForm
var touch_button: Button
## The state the steps begin from: {"kind", "save", "tick", "battle"}.
var start := {}
## What was taken at the press that opened the window.
var _taken := {}
var _was_paused := false
## Whoever had the focus before the window took it, and gets it back.
var _focus_before: Control
var _seen_paused := false
## Actions as the ring knows them, so that a stick's many motions are one press.
var _held: Dictionary[StringName, bool] = {}
var _last_input := "keys"
## The last tick at which each finger's drag was kept: one a tick is enough.
var _dragged: Dictionary[int, int] = {}
var _typing_noted := false
## The fingers on the glass and where they came down, and since when two have been there.
var _fingers: Dictionary[int, Vector2] = {}
var _two_since := -1
## The report text last sent or shown, which Send without the Words and Save use.
var _last_text := ""
## Answers of the page to reports that waited, for the player to see one after another.
var _answers := []
var _form_generation := 0


func _ready() -> void:
	current = self
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	OS.add_logger(engine_log)
	sending = ReportSending.new()
	add_child(sending)
	sending.answer_ready.connect(_queue_answer)
	form = ReportForm.new()
	form.send_requested.connect(_on_send)
	form.save_requested.connect(_on_save)
	form.send_without_words_requested.connect(_on_send_without_words)
	form.closed.connect(_on_closed)
	add_child(form)
	_add_touch_button()
	get_tree().node_added.connect(_on_node_added)
	get_viewport().size_changed.connect(_on_size_changed)
	if not is_replaying and not deliver.is_valid():
		send_waiting.call_deferred()


func _exit_tree() -> void:
	OS.remove_logger(engine_log)
	if current == self:
		current = null


static func is_open() -> bool:
	return current != null and current.form.visible


## A start point: the state that the following steps begin from. `battle` is what a
## battle began with, or null.
static func begin(kind: String, save: Dictionary, battle: Variant = null) -> void:
	if current == null:
		return
	current.start = {"kind": kind, "save": save, "tick": Engine.get_physics_frames(), "battle": battle}
	current._keep("begin", [kind])


## What the player chose in a battle, as BattleState takes it.
static func note_battle(action: BattleAction) -> void:
	if current == null:
		return
	match action.kind:
		BattleAction.Kind.MOVE:
			current._keep("battle", ["move", action.move_id])
		BattleAction.Kind.SWITCH:
			current._keep("battle", ["switch", action.party_index])
		BattleAction.Kind.OFFER:
			current._keep("battle", ["offer", ""])
		BattleAction.Kind.WITHDRAW:
			current._keep("battle", ["withdraw", ""])


## Opens the report, as the key does. The pause menu has this.
static func open_report() -> void:
	if current != null and not is_open():
		current._open()


func _input(event: InputEvent) -> void:
	if form.visible or is_replaying:
		return
	if event.is_action_pressed(ACTION) and not event.is_echo():
		get_viewport().set_input_as_handled()
		_open()
		return
	if _is_on_button(event):
		return
	_record(event)


func _process(_delta: float) -> void:
	var pause: Rect2 = touch_pause.call() if touch_pause.is_valid() else Rect2()
	touch_button.visible = not form.visible and not is_replaying and Prompts.device == Prompts.Device.TOUCH and pause.has_area()
	if touch_button.visible:
		_place_touch_button(pause)
	if _two_since >= 0 and Engine.get_physics_frames() - _two_since >= HOLD_TICKS and not form.visible:
		_two_since = -1
		_open()
	var focus := get_viewport().gui_get_focus_owner()
	if not (focus is LineEdit or focus is TextEdit):
		_typing_noted = false
		if not _answers.is_empty():
			_show_next_answer()
	if form.visible:
		return
	var is_paused := get_tree().paused
	if is_paused != _seen_paused:
		_seen_paused = is_paused
		_keep("pause", [is_paused])


func _notification(what: int) -> void:
	if form == null or form.visible:
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_keep("focus", [false])
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		_keep("focus", [true])


# --- Remembering ---


func _record(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_note_finger(event.index, event.position, event.pressed)
		_last_input = "touch"
		_keep("touch" if event.pressed else "lift", [event.index, roundi(event.position.x), roundi(event.position.y)])
		return
	if event is InputEventScreenDrag:
		if _fingers.has(event.index) and _fingers[event.index].distance_to(event.position) > HOLD_SLACK:
			_two_since = -1
		var tick := Engine.get_physics_frames()
		if _dragged.get(event.index, -1) != tick:
			_dragged[event.index] = tick
			_keep("drag", [event.index, roundi(event.position.x), roundi(event.position.y)])
		return
	if event is InputEventMouseButton:
		# A touch comes once more as a mouse click.
		if event.device != InputEvent.DEVICE_ID_EMULATION:
			_last_input = "mouse"
			_keep("click" if event.pressed else "unclick", [event.button_index, roundi(event.position.x), roundi(event.position.y)])
		return
	if event is InputEventKey:
		var focus := get_viewport().gui_get_focus_owner()
		if focus is LineEdit or focus is TextEdit:
			# Only that something was typed: never the letters.
			if not _typing_noted:
				_typing_noted = true
				_keep("typing")
			return
		_last_input = "keys"
	elif event is InputEventJoypadButton or event is InputEventJoypadMotion:
		if event is InputEventJoypadButton or absf(event.axis_value) > 0.5:
			_last_input = "pad"
	else:
		return
	for action in InputMap.get_actions():
		if action == ACTION:
			continue
		if not event.is_action(action):
			continue
		var is_down := event.is_action_pressed(action, true)
		if is_down != _held.get(action, false):
			_held[action] = is_down
			_keep("press" if is_down else "release", [action])


func _note_finger(index: int, at: Vector2, is_down: bool) -> void:
	if is_down and on_touch_control.is_valid() and on_touch_control.call(at):
		return
	if is_down:
		_fingers[index] = at
	else:
		_fingers.erase(index)
	if _fingers.size() == 2 and is_down:
		_two_since = Engine.get_physics_frames()
	elif _fingers.size() < 2:
		_two_since = -1


func _keep(kind: String, parts: Array = []) -> void:
	if not is_replaying:
		ring.add(Engine.get_physics_frames(), kind, parts)


func _on_size_changed() -> void:
	if form.visible:
		return
	var size := get_window().size
	_keep("size", [size.x, size.y])


## Stays the last child of the root, and so the first to hear a press.
func _on_node_added(node: Node) -> void:
	if node.get_parent() == get_tree().root and node != self:
		get_tree().root.move_child.call_deferred(self, -1)


# --- The report ---


func _open() -> void:
	_taken = _take()
	_stand_still()
	form.open(deliver.is_valid() or not sending.address.is_empty(), not _taken.picture.is_empty())


## The tree stands still, and no finger holds anything down: a thumb on the ring would
## otherwise walk on after the window closes, as its lift goes to the window.
func _stand_still() -> void:
	_fingers.clear()
	_two_since = -1
	get_tree().call_group(TouchControls.GROUP, &"let_go")
	_focus_before = get_viewport().gui_get_focus_owner()
	_was_paused = get_tree().paused
	get_tree().paused = true


## Everything a report holds but the player's words, at this moment.
func _take() -> Dictionary:
	var size := get_window().size
	var known: Dictionary = describe.call() if describe.is_valid() else {}
	var now_save: Dictionary = known.get("now", {}).get("save", start.get("save", _new_game()))
	var since: int = Engine.get_physics_frames() - KEPT_SECONDS * Engine.physics_ticks_per_second
	var begun: Dictionary = start if not start.is_empty() else {"kind": "load", "save": now_save, "tick": 0, "battle": null}
	since = mini(since, begun.tick)
	var steps := ring.steps_since(since)
	var kept_start := begun.duplicate()
	if ring.dropped > 0 and ring.oldest_tick() > begun.tick:
		kept_start["steps_lost"] = true
	return {
		"commit": commit(),
		"window": {
			"width": size.x, "height": size.y,
			"touch": DisplayServer.is_touchscreen_available(), "last_input": _last_input,
		},
		"place": known.get("place", {"region": "", "position": [0, 0], "screen": known.get("screen", "start")}),
		"start": kept_start,
		"steps": steps.slice(maxi(0, steps.size() - ReportFormat.MOST_STEPS)),
		"now": {"save": now_save, "battle": known.get("now", {}).get("battle")},
		"log": engine_log.lines(),
		"picture": _picture(),
	}


## The report with the player's words, as one JSON text.
func report_text(words: String) -> String:
	_taken_id()
	var parts := _taken.duplicate()
	parts["words"] = words
	return JSON.stringify(ReportFormat.make(parts))


func _picture() -> String:
	if DisplayServer.get_name() == "headless":
		return ""
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		return ""
	for shrink in SHRINKS:
		var png := image.save_png_to_buffer()
		if png.size() <= ReportFormat.MOST_PICTURE_BYTES:
			return Marshalls.raw_to_base64(png)
		image.resize(image.get_width() / 2, image.get_height() / 2, Image.INTERPOLATE_BILINEAR)
	return ""


## The full hash of the commit this game was made from, or empty. A build carries it in
## res://commit.txt; a game run from a checkout asks git.
static func commit() -> String:
	if FileAccess.file_exists("res://commit.txt"):
		return _hash_or_empty(FileAccess.get_file_as_string("res://commit.txt"))
	if OS.has_feature("template") or not OS.has_feature("pc"):
		return ""
	var output := []
	if OS.execute("git", ["-C", ProjectSettings.globalize_path("res://"), "rev-parse", "HEAD"], output) != 0:
		return ""
	return _hash_or_empty(output[0] if not output.is_empty() else "")


## The hash in `text` as ReportFormat.check() takes it, or empty: a commit that cannot be read
## must not make the whole report refused.
static func _hash_or_empty(text: String) -> String:
	text = text.strip_edges().to_lower()
	return text if ReportFormat._is_hex(text, 40) else ""


## The save of a game that has just begun, for a report from the start menu.
static func _new_game() -> Dictionary:
	var session := GameSession.new()
	session.party.append(CreatureInstance.new(ContentCatalog.creature(&"ampust"), 5))
	return session.snapshot(Vector2.ZERO)


func _on_send(words: String) -> void:
	await _send(report_text(words), _taken_id())


## The same report again, with no words and a new id: the page blocked the words.
func _on_send_without_words() -> void:
	var report: Variant = JSON.parse_string(_last_text)
	if not report is Dictionary:
		form.tell(ReportSending.NOT_KEPT)
		return
	report["words"] = ""
	report["id"] = ReportFormat.new_id()
	await _send(JSON.stringify(report), report.id)


func _send(text: String, id: String) -> void:
	_last_text = text
	form.send_button.disabled = true
	form.without_words_button.disabled = true
	form.tell("Sending...")
	var generation := _form_generation
	var told: Dictionary
	if deliver.is_valid():
		var received: bool = await deliver.call(text)
		told = {"outcome": ReportSending.Outcome.KEPT if received else ReportSending.Outcome.UNKNOWN,
			"text": text, "reply": "", "path": ""}
	else:
		told = await sending.send(text, id)
	var needs_answer: bool = told.get("outcome") in [
		ReportSending.Outcome.BLOCKED, ReportSending.Outcome.REFUSED,
		ReportSending.Outcome.UNKNOWN, ReportSending.Outcome.UNSENT,
	]
	if generation != _form_generation or not form.visible:
		if needs_answer:
			_queue_answer(told)
		return
	form.send_button.disabled = false
	form.without_words_button.disabled = false
	if needs_answer:
		_taken = {}
		form.show_answer(told.outcome, told.reply)
		sending.shown(told)
	elif told.get("outcome") == ReportSending.Outcome.KEPT:
		form.show_kept()
	else:
		form.tell(told.get("tell", ""))


## In the answer to a report, Save keeps that report; otherwise the one of this moment.
func _on_save(words: String) -> void:
	if _taken.is_empty() and not _last_text.is_empty():
		form.tell(sending.save_file(_last_text, _id_of(_last_text)))
		return
	form.tell(sending.save_file(report_text(words), _taken_id()))


static func _id_of(text: String) -> String:
	var report: Variant = JSON.parse_string(text)
	var id: Variant = report.get("id") if report is Dictionary else null
	return id if id is String and id.is_valid_hex_number() else "report"


## Sends the reports that wait from before. Those the page blocked or will never take open the
## window with its answer, one after another.
func send_waiting() -> void:
	_answers = sending.saved_answers()
	await sending.send_waiting()


func _queue_answer(answered: Dictionary) -> void:
	_answers.append(answered)


func _show_next_answer() -> void:
	if form.visible or is_replaying or get_tree().paused:
		return
	if not can_show_answer.is_valid() or not can_show_answer.call():
		return
	var answered: Dictionary = _answers.pop_front()
	_taken = {}
	_last_text = answered.text
	_stand_still()
	form.open_answer(answered.outcome, answered.reply)
	form.without_words_button.visible = answered.outcome == ReportSending.Outcome.BLOCKED and not sending.address.is_empty()
	sending.shown(answered)


func _taken_id() -> String:
	if not _taken.has("id"):
		_taken["id"] = ReportFormat.new_id()
	return _taken.id


func _on_closed() -> void:
	_form_generation += 1
	_taken = {}
	_last_text = ""
	get_tree().paused = _was_paused
	if is_instance_valid(_focus_before) and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()
	_focus_before = null
	# The key that closed the window does nothing in the game.
	HeldKeys.let_go_first()


# --- By touch ---


## Beside the pause button of touch, which shows only while the player may walk: there no
## control and no line of the HUD is to its left in a wide window, or below it in an upright
## one, where the guide's line reaches further.
func _place_touch_button(pause: Rect2) -> void:
	# Large enough for a finger, on every screen.
	var size := Vector2(BUTTON_SIZE.x, minf(FingerSize.least(touch_button, BUTTON_SIZE.y), HIGHEST_BUTTON))
	touch_button.size = size
	if Upright.is_upright(get_viewport().get_visible_rect().size):
		touch_button.position = Vector2(pause.get_center().x - size.x / 2.0, pause.end.y + BUTTON_MARGIN).round()
	else:
		touch_button.position = Vector2(pause.position.x - size.x - BUTTON_MARGIN, pause.get_center().y - size.y / 2.0).round()


## Small, and only after a touch.
func _add_touch_button() -> void:
	touch_button = Button.new()
	touch_button.name = "SomethingIsWrong"
	touch_button.text = BUTTON_WORD
	touch_button.add_theme_font_override("font", BUTTON_LETTERS)
	touch_button.add_theme_font_size_override("font_size", BUTTON_LETTER_SIZE)
	touch_button.tooltip_text = ReportForm.TITLE
	touch_button.accessibility_name = ReportForm.TITLE
	touch_button.focus_mode = Control.FOCUS_NONE
	touch_button.modulate.a = 0.85
	touch_button.size = BUTTON_SIZE
	touch_button.position = Vector2.ONE * BUTTON_MARGIN
	touch_button.pressed.connect(open_report)
	touch_button.hide()
	add_child(touch_button)


## The press that opens the report is not one of the game's.
func _is_on_button(event: InputEvent) -> bool:
	if not touch_button.visible:
		return false
	if event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventScreenDrag:
		return touch_button.get_global_rect().grow(4).has_point(event.position)
	return false
