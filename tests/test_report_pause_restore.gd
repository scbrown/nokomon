extends SceneTree
## Cancelling a bug report gives back what was there before: a game that stood still still
## stands still, one that ran runs again, nothing is sent, and the window opens and closes a
## second time. A focus owner that was hidden or freed meanwhile is not grabbed, and one that
## took its place is.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")


## Counts frames only while the tree runs, so one frame of a resumed game shows.
class Ticker:
	extends Node
	var ticks := 0

	func _process(_delta: float) -> void:
		ticks += 1


var failures := 0
var _reporter: BugReporter
var _folder: DirAccess
var _ticker: Ticker
var _box: Control
## Every request that would leave, and every signal of the form that asks for one or for a file.
var _requests := []
var _asked := []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	await _settle()
	_reporter = BugReporter.current
	_expect(_reporter != null, "the reporter is there")
	if _reporter == null:
		quit(1)
		return
	var sending := _reporter.sending
	var before := {"address": sending.address, "waiting": sending.waiting, "folder": sending.folder, "post": sending.post}
	var was_paused := paused
	_folder = DirAccess.create_temp("nokomon_report_pause_test")
	# With an address Send shows, so a cancel could send if it went wrong.
	sending.address = "https://play.example.org/reports"
	sending.waiting = _folder.get_current_dir().path_join("waiting")
	sending.folder = _folder.get_current_dir().path_join("files")
	sending.post = func(url: String, text: String) -> Dictionary:
		_requests.append([url, text])
		return {"status": 0, "body": ""}
	var on_send := func(_words: String) -> void: _asked.append("send")
	var on_save := func(_words: String) -> void: _asked.append("save")
	var on_send_without_words := func() -> void: _asked.append("send without words")
	_reporter.form.send_requested.connect(on_send)
	_reporter.form.save_requested.connect(on_save)
	_reporter.form.send_without_words_requested.connect(on_send_without_words)
	_ticker = Ticker.new()
	root.add_child(_ticker)
	_box = Control.new()
	root.add_child(_box)

	for stands_still: bool in [true, false]:
		await _test_open_and_cancel_twice(stands_still)
		for is_freed: bool in [false, true]:
			await _test_stale_focus(stands_still, is_freed)

	_reporter.form.send_requested.disconnect(on_send)
	_reporter.form.save_requested.disconnect(on_save)
	_reporter.form.send_without_words_requested.disconnect(on_send_without_words)
	_ticker.free()
	_box.free()
	for key: String in before:
		sending.set(key, before[key])
		_expect(sending.get(key) == before[key], "%s is as before the test" % key)
	paused = was_paused
	await _settle()
	_expect(paused == was_paused and not BugReporter.is_open(), "the tree is as before the test")
	_expect(root.gui_get_focus_owner() == null, "and nothing has the focus")
	_folder = null
	print("report pause restore: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_open_and_cancel_twice(stands_still: bool) -> void:
	await _set_paused(stands_still)
	var owner := _add_button("Owner")
	owner.grab_focus()
	var pauses := _pause_steps()
	for way: Array in [["Escape", _press_escape], ["Back to the Game", _click_back]]:
		var label := "%s, %s" % [_name_of(stands_still), way[0]]
		await _open(label)
		_reporter.form.field.text = "These words are never sent."
		await _cancel(way[1], stands_still, label)
		_expect(root.gui_get_focus_owner() == owner, "%s: the focus goes back" % label)
	_expect(_pause_steps() == pauses, "%s: no pause or resume is remembered as the player's" % _name_of(stands_still))
	owner.free()


## The control that had the focus goes away while the window is open.
func _test_stale_focus(stands_still: bool, is_freed: bool) -> void:
	await _set_paused(stands_still)
	var label := "%s, owner %s" % [_name_of(stands_still), "freed" if is_freed else "hidden"]

	# Nothing takes its place: nothing has the focus afterwards.
	var stale := _add_button("Stale")
	var other := _add_button("Other")
	var grabs := [0]
	stale.grab_focus()
	stale.focus_entered.connect(func() -> void: grabs[0] += 1)
	await _open(label)
	_take_away(stale, is_freed)
	await _cancel(_press_escape, stands_still, label)
	_expect(root.gui_get_focus_owner() == null, "%s: nothing is grabbed" % label)
	_expect(grabs[0] == 0, "%s: least of all the stale owner" % label)

	# Another control takes the focus before the cancel, and keeps it.
	label += ", replaced"
	if is_instance_valid(stale):
		stale.free()
	stale = _add_button("StaleAgain")
	stale.grab_focus()
	stale.focus_entered.connect(func() -> void: grabs[0] += 1)
	await _open(label)
	_take_away(stale, is_freed)
	other.grab_focus()
	await _cancel(_press_escape, stands_still, label)
	_expect(root.gui_get_focus_owner() == other, "%s: the replacement keeps the focus" % label)
	_expect(grabs[0] == 0, "%s: the stale owner does not take it" % label)

	# From now on it is the owner: the next cancel gives the focus back to it.
	await _open(label + ", again")
	_expect(root.gui_get_focus_owner() != other, "%s: the window takes the focus" % label)
	await _cancel(_click_back, stands_still, label + ", again")
	_expect(root.gui_get_focus_owner() == other, "%s: and gives it to the replacement" % label)

	if is_instance_valid(stale):
		stale.free()
	other.free()


func _open(label: String) -> void:
	BugReporter.open_report()
	await _settle()
	_expect(BugReporter.is_open(), "%s: the window opens" % label)
	_expect(_reporter.form.send_button.is_visible_in_tree(), "%s: with Send" % label)
	_expect(paused, "%s: the game stands still below it" % label)


## Closes the window by `way`, a press on the form, and looks at the tree in every frame.
func _cancel(way: Callable, stands_still: bool, label: String) -> void:
	var closes := [0]
	var on_closed := func() -> void: closes[0] += 1
	_reporter.form.closed.connect(on_closed)
	var ticks := _ticker.ticks
	await process_frame
	_expect(_ticker.ticks == ticks, "%s: nothing moves while the window is open" % label)
	await way.call()
	_expect(not BugReporter.is_open(), "%s: the window is closed" % label)
	_expect(closes[0] == 1, "%s: once, not %d times" % [label, closes[0]])
	_expect(paused == stands_still, "%s: the tree is as it was before" % label)
	await _settle()
	_expect(paused == stands_still, "%s: and stays so" % label)
	if stands_still:
		_expect(_ticker.ticks == ticks, "%s: not one frame of the game went by" % label)
	else:
		_expect(_ticker.ticks > ticks, "%s: the game goes on" % label)
	_expect(_requests.is_empty() and _asked.is_empty(), "%s: nothing is sent or saved: %s" % [label, _asked])
	_expect(_folder.get_directories().is_empty() and _folder.get_files().is_empty(), "%s: and nothing is kept" % label)
	_reporter.form.closed.disconnect(on_closed)


func _set_paused(stands_still: bool) -> void:
	paused = stands_still
	await _settle()


func _name_of(stands_still: bool) -> String:
	return "already paused" if stands_still else "running"


func _pause_steps() -> int:
	return _reporter.ring.steps_since(0).filter(func(step: Array) -> bool: return step[1] == "pause").size()


func _add_button(id: String) -> Button:
	var button := Button.new()
	button.name = id
	_box.add_child(button)
	return button


func _take_away(control: Control, is_freed: bool) -> void:
	if is_freed:
		control.free()
	else:
		control.hide()


func _press_escape() -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_ESCAPE
		event.keycode = KEY_ESCAPE
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await _settle()


func _click_back() -> void:
	var at: Vector2 = root.get_final_transform() * _reporter.form.back_button.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.global_position = at
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await _settle()


func _settle() -> void:
	Input.flush_buffered_events()
	for frame in 4:
		await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
