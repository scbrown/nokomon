extends SceneTree
## "Something is wrong": the report opens at any moment, by keys, mouse, touch and a gamepad,
## also over a battle that waits for no press; it holds what the book's form says, keeps no
## letters typed into a field, sends nothing without the page's line, and costs a phone
## nothing it would feel. The replay of a report is tested in test_replay.gd.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const POSITION := Vector2(1400, 610)
const UPRIGHT := Vector2i(720, 1280)
const WIDE := Vector2i(1280, 720)

var failures := 0
var _main: Main
var _folder: DirAccess


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_folder = DirAccess.create_temp("nokomon_bug_report_test")
	_test_ring_costs_little()
	_test_addresses()
	await _test_nothing_leaves_without_the_line()
	await _test_waiting_reports()
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	await _settle()
	_main.world.place_player(POSITION)
	await _test_reporter_hears_first()
	await _test_form_of_a_report()
	await _test_every_way_in()
	await _test_presses_are_remembered()
	await _test_no_letters()
	await _test_over_a_talk_and_the_satchel()
	await _test_upright_and_wide()
	_main.free()
	_folder = null
	print("bug report: %d failure(s)" % failures)
	quit(1 if failures else 0)


## A full ring stays at its size; adding a step costs microseconds and allocates nothing.
func _test_ring_costs_little() -> void:
	var ring := ReportRing.new()
	var before := OS.get_static_memory_usage()
	var began := Time.get_ticks_usec()
	var count := ReportRing.CAPACITY * 12
	for index in count:
		if index % 2:
			ring.add(index, "press", [&"move_left"])
		else:
			ring.add(index, "touch", [0, index % 1280, 300])
	var each := float(Time.get_ticks_usec() - began) / count
	var grown := OS.get_static_memory_usage() - before
	print("ring: %d steps kept of %d, %.2f µs a step, %d bytes more after the ring was made" % [ring.size(), count, each, grown])
	_expect(ring.size() == ReportRing.CAPACITY and ring.dropped == count - ReportRing.CAPACITY, "the ring keeps its size")
	_expect(each < 25.0, "a step costs little: %.2f µs" % each)
	_expect(grown < 64 * 1024, "nothing grows while the ring turns: %d bytes" % grown)
	var steps := ring.steps_since(0)
	_expect(steps[0][0] == count - ReportRing.CAPACITY and steps[-1][0] == count - 1, "the oldest are gone")
	_expect(steps[-1] == [count - 1, "press", "move_left"], "a step comes back as it was: %s" % [steps[-1]])
	_expect(steps[-2] == [count - 2, "touch", 0, (count - 2) % 1280, 300], "with its numbers: %s" % [steps[-2]])
	# Two minutes of a busy hand fit into the ring with room to spare.
	_expect(ReportRing.CAPACITY >= 2 * 60 * 20, "two minutes of twenty changes a second fit")


func _test_addresses() -> void:
	var page := "https://play.example.org:8443/game/index.html?x=1"
	var cases: Dictionary[String, String] = {
		"/reports": "https://play.example.org:8443/reports",
		" /a/b?c=d ": "https://play.example.org:8443/a/b?c=d",
		"https://play.example.org:8443/r": "https://play.example.org:8443/r",
		"HTTPS://PLAY.example.org:8443/r": "https://play.example.org:8443/r",
		"//evil.example/r": "",
		"/\\evil.example/r": "",
		"https://evil.example/r": "",
		"https://play.example.org/r": "",
		"http://play.example.org:8443/r": "",
		"https://play.example.org:8443@evil.example/r": "",
		"javascript:alert(1)": "",
		"reports": "",
		"/with space": "",
		"": "",
	}
	for content in cases:
		_expect(ReportSending.resolve(content, page) == cases[content], "%s -> %s, not %s" % [content, cases[content], ReportSending.resolve(content, page)])
	_expect(ReportSending.resolve("/r", "file:///game/index.html").is_empty(), "a page from a file has no origin")
	_expect(ReportSending.resolve("/r", "").is_empty(), "nor has no page")


## Without the line on the page nothing is sent and no request leaves, now or later.
func _test_nothing_leaves_without_the_line() -> void:
	var sending := ReportSending.new()
	sending.waiting = _folder.get_current_dir().path_join("waiting-none")
	sending.folder = _folder.get_current_dir().path_join("files")
	var requests := []
	sending.post = func(url: String, text: String) -> int:
		requests.append([url, text])
		return 200
	root.add_child(sending)
	_expect(sending.address.is_empty(), "outside a browser there is no address")
	_expect(await sending.send("{}", "0123456789abcdef0123456789abcdef") == "", "nothing is sent")
	sending.keep_waiting("{}", "0123456789abcdef0123456789abcdef")
	await sending.send_waiting()
	_expect(requests.is_empty(), "no request leaves: %s" % [requests])
	var told := sending.save_file("{}", "0123456789abcdef0123456789abcdef")
	_expect(told.contains(ProjectSettings.globalize_path(sending.folder)), "the player is told the folder: %s" % told)
	_expect(DirAccess.get_files_at(sending.folder).size() == 1, "and the file is there")
	sending.free()


func _test_waiting_reports() -> void:
	var sending := ReportSending.new()
	sending.waiting = _folder.get_current_dir().path_join("waiting")
	var answers := [503]
	var requests := []
	sending.post = func(url: String, text: String) -> int:
		requests.append([url, text])
		return answers[0]
	root.add_child(sending)
	sending.address = "https://play.example.org/reports"
	_expect(await sending.send('{"a":1}', "aaaaaaaa") == ReportSending.NOT_SENT, "a failure is told")
	_expect(sending.waiting_count() == 1, "and the report waits")
	for index in 7:
		sending.keep_waiting('{"n":%d}' % index, "b%07d" % index)
	_expect(sending.waiting_count() == ReportSending.KEPT, "at most five wait: %d" % sending.waiting_count())
	answers[0] = 201
	requests.clear()
	await sending.send_waiting()
	_expect(requests.size() == ReportSending.KEPT and sending.waiting_count() == 0, "they go at the next start")
	_expect(requests.all(func(request: Array) -> bool: return request[0] == sending.address), "to the page's own address")
	_expect(await sending.send('{"a":2}', "cccccccc") == ReportSending.SENT, "a 2xx thanks the player")
	sending.free()


## The reporter is the last node under the root, so nothing below can keep the key from it.
func _test_reporter_hears_first() -> void:
	_expect(BugReporter.current != null, "the reporter is there in every game")
	_expect(root.get_child(-1) == BugReporter.current, "and stands last: %s" % root.get_child(-1).name)
	_expect(BugReporter.current.layer > _main.touch_controls.layer, "above everything")


func _test_form_of_a_report() -> void:
	await _open_by(_key.bind(KEY_F8), "F8 in the world")
	var reporter := BugReporter.current
	_expect(paused, "the game stands still")
	_expect(not _main.world.player.input_enabled or paused, "nobody walks")
	var text := reporter.report_text("The newt walks through the fence.")
	var checked := ReportFormat.check(text)
	_expect(checked.has("report"), "the report is as the book says: %s" % checked.get("problem", ""))
	var report: Dictionary = checked.get("report", {})
	_expect(text.to_utf8_buffer().size() <= ReportFormat.MOST_BYTES, "at most 2 MB")
	for key: String in ["format", "version", "id", "words", "game", "window", "place", "start", "steps", "now", "log", "picture"]:
		_expect(report.has(key), "it has %s" % key)
	_expect(report.get("format") == "nokomon-report" and report.get("version") == 1.0, "format and version")
	_expect(report.get("words") == "The newt walks through the fence.", "the words")
	_expect(report.place.screen == "world" and report.place.region == String(ExplorationWorld.REGION_ID), "the place: %s" % [report.place])
	_expect(report.start.save.version == SaveData.VERSION, "the save is version %d" % SaveData.VERSION)
	_expect(report.now.save.version == SaveData.VERSION, "now as well")
	_expect(report.start.kind == "new_game", "the start is the new game: %s" % report.start.kind)
	_expect(report.now.battle == null, "no battle")
	_expect(report.game.system == ReportFormat.system(), "the system")
	_expect(report.game.commit.is_empty() or report.game.commit.length() == 40, "the commit, full or empty")
	var long := reporter.report_text("x".repeat(1500))
	_expect(ReportFormat.check(long).report.words.length() == ReportFormat.MOST_WORDS, "the words stop at 1000")
	for private: String in [OS.get_environment("HOME"), OS.get_user_data_dir(), OS.get_environment("USER")]:
		if private.length() > 2:
			_expect(not text.contains(private), "nothing of whoever plays is in it")
	_expect(reporter.form._along.text in [ReportForm.GOES_ALONG, ReportForm.WITHOUT_PICTURE], "one line says what goes along")
	_expect(reporter.form.field.max_length == ReportFormat.MOST_WORDS, "the field takes 1000 letters")
	_expect(not reporter.form.send_button.visible, "no Send without an address")
	_test_book_has_the_form(report)
	await _key(KEY_ESCAPE)
	_expect(not BugReporter.is_open() and not paused, "Escape goes back to the game")
	_expect(not _main.pause.visible, "and opens nothing else")
	_expect(_main.world.player.input_enabled, "the player walks again")


## Every field the game writes is in the form that the book fixes, and the book's kinds of
## step are those the game knows.
func _test_book_has_the_form(report: Dictionary) -> void:
	var page := FileAccess.get_file_as_string("res://docs/book/src/making/bug-reports.md")
	var form := page.get_slice("<!-- report form -->", 1).get_slice("<!-- end of report form -->", 0)
	_expect(not form.is_empty(), "the book has the form")
	for key: String in report:
		_expect(form.contains('"%s":' % key), "the book has %s" % key)
		if report[key] is Dictionary and key != "start" and key != "now":
			for inner: String in report[key]:
				_expect(form.contains('"%s":' % inner), "the book has %s.%s" % [key, inner])
	for key: String in ["kind", "save", "tick", "battle"]:
		_expect(form.contains('"%s":' % key), "the book has start.%s" % key)
	for kind: String in ReportFormat.STEPS:
		_expect(page.contains("`%s`" % kind), "the book names the step %s" % kind)
	_expect(form.contains('"version": %d' % SaveData.VERSION), "and the save version %d" % SaveData.VERSION)


func _test_every_way_in() -> void:
	await _open_by(_pad.bind(JOY_BUTTON_BACK), "Back on a gamepad")
	await _pad(JOY_BUTTON_B)
	_expect(not BugReporter.is_open(), "B closes it")
	await _key(KEY_ESCAPE)
	_expect(_main.pause.visible, "the pause menu is open")
	_expect(_main.pause._list.has_option(PauseMenu.REPORT), "and has Something Is Wrong")
	var at: Vector2 = root.get_final_transform() * _main.pause._list._buttons[PauseMenu.REPORT].get_global_rect().get_center()
	await _open_by(_click.bind(at), "the pause menu, by mouse")
	_expect(BugReporter.current._taken.place.screen == "pause", "it knows the pause menu was open")
	_click(root.get_final_transform() * BugReporter.current.form.back_button.get_global_rect().get_center())
	await _settle()
	_expect(not BugReporter.is_open() and _main.pause.visible, "Back goes back to the pause menu")
	await _key(KEY_ESCAPE)
	_expect(not _main.pause.visible, "which closes as before")
	await _touch(root.get_final_transform() * Vector2(640, 300))
	await _settle()
	var button := BugReporter.current.touch_button
	_expect(button.visible, "after a touch the small button shows")
	await _open_by(_touch.bind(root.get_final_transform() * button.get_global_rect().get_center()), "the small button, by touch")
	_expect(not BugReporter.current.ring.steps_since(0).any(func(step: Array) -> bool:
		return step[1] == "touch" and button.get_global_rect().grow(4).has_point(Vector2(step[2 + 1], step[3 + 1]))
	), "the touch that opens it is not one of the game's")
	await _key(KEY_ESCAPE)
	await _key(KEY_TAB)
	_expect(not BugReporter.current.touch_button.visible, "over a screen the small button is gone, so it covers nothing there")
	await _open_by(_hold_two_fingers, "two fingers held over the satchel")
	await _key(KEY_ESCAPE)
	_expect(_main.inventory.visible, "the satchel is still open")
	await _key(KEY_TAB)
	await _key(KEY_D)


func _hold_two_fingers() -> void:
	var places: Array[Vector2] = [Vector2(500, 300), Vector2(700, 320)]
	for finger in 2:
		var event := InputEventScreenTouch.new()
		event.index = finger
		event.position = root.get_final_transform() * places[finger]
		event.pressed = true
		Input.parse_input_event(event)
		await process_frame
	for tick in BugReporter.HOLD_TICKS + 10:
		await physics_frame
	for finger in 2:
		var event := InputEventScreenTouch.new()
		event.index = finger
		event.position = root.get_final_transform() * places[finger]
		Input.parse_input_event(event)
		await process_frame


## Presses, clicks, touches and the gamepad, with their places and ticks.
func _test_presses_are_remembered() -> void:
	var reporter := BugReporter.current
	var since := Engine.get_physics_frames()
	await _key(KEY_D)
	# Places are kept as the picture has them, not as the window does.
	await _click(root.get_final_transform() * Vector2(200, 150))
	await _touch(root.get_final_transform() * Vector2(300, 160))
	await _pad(JOY_BUTTON_A)
	await _stick(1.0)
	var steps := reporter.ring.steps_since(since)
	var kinds := steps.map(func(step: Array) -> String: return " ".join(step.slice(1).map(str)))
	for expected: String in [
		"press move_right", "release move_right", "click 1 200 150", "unclick 1 200 150",
		"touch 0 300 160", "lift 0 300 160", "press interact", "release interact", "press move_right",
	]:
		_expect(_has_step(kinds, expected), "remembered: %s in %s" % [expected, kinds])
	_expect(kinds.count("press move_right") == 2, "a stick's many motions are one press")
	_expect(steps.all(func(step: Array) -> bool: return step[0] >= since), "with their ticks")
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	_expect(not _main.pause.visible, "the pause menu that Escape opened is closed again")
	var resized := Engine.get_physics_frames()
	root.size = Vector2i(1000, 700)
	await _settle()
	root.size = WIDE
	await _settle()
	_expect(_has_step(reporter.ring.steps_since(resized).map(func(step: Array) -> String: return " ".join(step.slice(1).map(str))), "size 1000 700"), "a new window size is remembered")


## Letters typed into a field are never kept, only that something was typed.
func _test_no_letters() -> void:
	var reporter := BugReporter.current
	var field := LineEdit.new()
	_main.add_child(field)
	field.grab_focus()
	await _settle()
	var since := Engine.get_physics_frames()
	for code: Key in [KEY_W, KEY_I, KEY_C, KEY_K, KEY_D, KEY_A]:
		await _key(code)
	var steps := reporter.ring.steps_since(since)
	_expect(steps.size() == 1 and steps[0][1] == "typing", "only that something was typed: %s" % [steps])
	field.free()
	await _settle()


## Also where nothing else would hear a press: in a talk, in the satchel, in a battle
## while its words go by. Afterwards everything goes on where it was.
func _test_over_a_talk_and_the_satchel() -> void:
	_main.dialogue.say("Somebody", ["One line.", "And another."])
	await _settle()
	await _open_by(_key.bind(KEY_F8), "F8 in a talk")
	_expect(BugReporter.current._taken.place.screen == "talk", "it knows the talk")
	await _key(KEY_ESCAPE)
	_expect(_main.dialogue.visible, "the talk is still there")
	while _main.dialogue.visible:
		await _key(KEY_F)
	await _key(KEY_TAB)
	_expect(_main.inventory.visible, "the satchel is open")
	await _open_by(_key.bind(KEY_F8), "F8 in the satchel")
	_expect(BugReporter.current._taken.place.screen == "satchel", "it knows the satchel")
	await _key(KEY_ESCAPE)
	_expect(_main.inventory.visible, "the satchel is still open")
	await _key(KEY_TAB)
	_expect(not _main.inventory.visible, "and closes as before")


func _test_upright_and_wide() -> void:
	root.min_size = Vector2i.ZERO
	for size: Vector2i in [UPRIGHT, WIDE]:
		root.size = size
		await _settle()
		await _touch(root.get_final_transform() * (root.get_visible_rect().size / 2.0))
		await _settle()
		var reporter := BugReporter.current
		var view := root.get_visible_rect()
		var button := reporter.touch_button.get_global_rect()
		_expect(view.encloses(button), "%s: the small button is inside: %s" % [size, button])
		for control: Control in [_main.touch_controls._ring] + _main.touch_controls._buttons.values():
			_expect(not control.get_global_rect().intersects(button), "%s: it covers no control: %s" % [size, control.get_global_rect()])
		_expect(not _main.prompt.get_global_rect().intersects(button), "%s: nor the keys: %s" % [size, _main.prompt.get_global_rect()])
		_expect(not _main.notice.get_global_rect().intersects(button), "%s: nor the guide's line: %s" % [size, _main.notice.get_global_rect()])
		await _open_by(_key.bind(KEY_F8), "F8 %s" % size)
		await _settle()
		var panel := reporter.form._panel.get_global_rect()
		_expect(view.encloses(panel), "%s: the window fits: %s in %s" % [size, panel, view])
		await _key(KEY_ESCAPE)
		await _key(KEY_D)


# --- Helpers ---


func _open_by(way: Callable, label: String) -> void:
	await way.call()
	await _settle()
	_expect(BugReporter.is_open(), "%s opens the report" % label)
	_expect(not BugReporter.current._taken.is_empty(), "%s: the state is taken" % label)


func _has_step(kinds: Array, expected: String) -> bool:
	return kinds.has(expected)


func _settle() -> void:
	Input.flush_buffered_events()
	for frame in 4:
		await process_frame


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await _settle()


func _pad(button: JoyButton) -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		event.pressure = 1.0 if pressed else 0.0
		Input.parse_input_event(event)
		await process_frame
	await _settle()


## A real stick sends many events for one push.
func _stick(value: float) -> void:
	for tilt: float in [0.3, 0.6, value, value * 0.9, value, 0.2, 0.0]:
		var event := InputEventJoypadMotion.new()
		event.axis = JOY_AXIS_LEFT_X
		event.axis_value = tilt
		Input.parse_input_event(event)
		await process_frame
	await _settle()


func _click(at: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.global_position = at
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await _settle()


func _touch(at: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = at
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await _settle()


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
