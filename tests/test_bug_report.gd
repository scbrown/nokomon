extends SceneTree
## "Something is wrong": the report opens at any moment, by keys, mouse, touch and a gamepad,
## also over a battle that waits for no press; it holds what the book's form says, keeps no
## letters typed into a field, sends nothing without the page's line, and costs a phone
## nothing it would feel. The replay of a report is tested in test_replay.gd.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const POSITION := Vector2(1400, 610)
const UPRIGHT := Vector2i(720, 1280)
const WIDE := Vector2i(1280, 720)
## A phone held upright.
const PHONE := Vector2i(390, 844)
## The same phone held sideways.
const PHONE_WIDE := Vector2i(844, 390)
const LONG_LINE := "Somebody at the far end of the long road past the clinic has asked for help with the herd before the evening comes."
## What a step of the ring may cost, here and in the book.
const MOST_MICROSECONDS := 25
## What the page answers when it stored a report, also for a repeat of an id it has stored.
const KEPT_ANSWER := '{"status": "received"}'
const REPLY := "These words cannot be kept: they name a person. Nothing was written down. You can send the report again without your words, and it will help all the same."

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
	_test_log_hides_homes()
	await _test_nothing_leaves_without_the_line()
	await _test_waiting_reports()
	await _test_capacity()
	await _test_terminal_storage_failures()
	await _test_legacy_reports()
	await _test_unavailable_storage()
	_test_answers()
	await _test_answers_when_sent()
	await _test_a_repeat_lets_the_report_go()
	await _test_no_redirect()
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
	await _test_hint_is_whole()
	await _test_blocked_in_the_window()
	await _test_blocked_at_the_next_start()
	await _test_refused_at_the_next_start()
	await _test_reload_during_send()
	await _test_overlapping_retries()
	await _test_stale_claim()
	await _test_late_answers()
	await _test_send_outcomes()
	await _test_unsent_report()
	await _test_ring_let_go_on_open()
	await _test_two_thumbs_do_not_open()
	_main.free()
	await _settle()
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
	_expect(each < MOST_MICROSECONDS, "a step costs little: %.2f µs" % each)
	var book := FileAccess.get_file_as_string("res://docs/book/src/making/bug-reports.md")
	_expect(book.contains("at most %d µs" % MOST_MICROSECONDS), "the book says what this test allows")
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


## A line of the engine names no home folder, on no system.
func _test_log_hides_homes() -> void:
	for line: String in [
		"ERROR: at C:/Users/someone/AppData/Roaming/Godot/app_userdata/Nokomon/x.json",
		"ERROR: at C:\\Users\\someone\\Documents\\x.json",
		"ERROR: at d:/users/someone/x.json",
		"ERROR: at /home/someone/x.json",
		"ERROR: at /Users/someone/Library/x.json",
	]:
		var hidden := ReportLog._without_folders(line)
		_expect(not hidden.contains("someone") and hidden.contains("x.json"), "no name of a home: %s" % hidden)


## Without the line on the page nothing is sent and no request leaves, now or later.
func _test_nothing_leaves_without_the_line() -> void:
	var sending := ReportSending.new()
	sending.waiting = _folder.get_current_dir().path_join("waiting-none")
	sending.folder = _folder.get_current_dir().path_join("files")
	var requests := []
	sending.post = func(url: String, text: String) -> Dictionary:
		requests.append([url, text])
		return {"status": 201, "body": KEPT_ANSWER}
	root.add_child(sending)
	_expect(sending.address.is_empty(), "outside a browser there is no address")
	_expect((await sending.send("{}", "0123456789abcdef0123456789abcdef")).is_empty(), "nothing is sent")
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
	sending.post = func(url: String, text: String) -> Dictionary:
		requests.append([url, text])
		return {"status": answers[0], "body": KEPT_ANSWER}
	root.add_child(sending)
	sending.address = "https://play.example.org/reports"
	_expect((await sending.send('{"a":1}', "aaaaaaaa")).tell == ReportSending.NOT_SENT, "a failure is told")
	_expect(sending.waiting_count() == 1, "and the report waits")
	for index in 7:
		sending.keep_waiting('{"n":%d}' % index, "b%07d" % index)
	_expect(sending.waiting_count() == ReportSending.KEPT, "at most five wait: %d" % sending.waiting_count())
	answers[0] = 201
	requests.clear()
	await sending.send_waiting()
	_expect(requests.size() == ReportSending.KEPT and sending.waiting_count() == 0, "they go at the next start")
	_expect(requests.all(func(request: Array) -> bool: return request[0] == sending.address), "to the page's own address")
	_expect((await sending.send('{"a":2}', "cccccccc")).tell == ReportSending.SENT, "a 201 that says received thanks the player")
	sending.free()


func _test_capacity() -> void:
	var requests := []
	var sending := _sending_with([], requests, "capacity")
	sending.post = func(_url: String, text: String) -> Dictionary:
		requests.append(text)
		await process_frame
		return {"status": 503}
	sending.send("first", "first")
	for id in ["second", "third", "fourth", "fifth"]:
		sending.keep_waiting(id, id)
	sending.post = func(_url: String, text: String) -> Dictionary:
		requests.append(text)
		return {"status": 201, "body": KEPT_ANSWER}
	var result := await sending.send("sixth", "sixth")
	_expect(result.tell == ReportSending.NO_SPACE and requests == ["first"], "no sixth POST at capacity")
	await _settle()
	requests.clear()
	await sending.send_waiting()
	requests.sort()
	_expect(requests == ["fifth", "first", "fourth", "second", "third"], "all five survive, including the in-flight report")
	_expect((await sending.send("sixth", "sixth")).tell == ReportSending.SENT, "send again once there is room")
	sending.free()


class FaultyStorage extends ReportSending:
	var fault := ""

	func _write(path: String, text: String) -> bool:
		if fault == "all" or (fault == "answer" and path.ends_with(".answer")):
			return false
		if fault == "replace" and path.ends_with(".json"):
			return false
		return super(path, text)

	func _remove(_path: String) -> bool:
		return false


func _test_terminal_storage_failures() -> void:
	for status in [200, 413]:
		for fault in ["answer", "replace", "all"]:
			var name := "fault-%d-%s" % [status, fault]
			var sending := FaultyStorage.new()
			root.add_child(sending)
			sending.waiting = _folder.get_current_dir().path_join(name)
			sending.address = "https://play.example.org/reports"
			sending.post = func(_url: String, _text: String) -> Dictionary:
				sending.fault = fault
				return {"status": status, "body": JSON.stringify({"status": "blocked", "reply": REPLY})}
			var result := await sending.send("synthetic words", "first")
			_expect(result.text == "synthetic words", "answer still available in memory")
			if fault == "all":
				_expect(not await sending.shown(result), "failed dismissal is observable")
				_expect(result.get("persisted") == false, "a session-only answer is observable")
			sending.post = Callable()
			sending.free()
			var requests := []
			var next := _sending_with([], requests, name)
			await next.send_waiting()
			_expect(requests.is_empty(), "%s never retries terminal words after restart" % name)
			var restored := next.saved_answers()
			_expect(restored.size() == 1, "recover exactly one record after " + name)
			if restored.size() == 1:
				var record: Dictionary = restored[0]
				_expect(record.text == result.text, "recover the original for saving")
				if fault != "all":
					_expect(record.outcome == result.outcome and record.reply == result.reply, "recover the exact answer")
				_expect(await next.shown(record), "dismiss after storage returns")
				await next.send_waiting()
				_expect(next.saved_answers().is_empty() and requests.is_empty(), "dismissed once without replay")
			next.free()


func _test_legacy_reports() -> void:
	var requests := []
	var sending := _sending_with([], requests, "legacy")
	DirAccess.make_dir_recursive_absolute(sending.waiting)
	var text := '{"words":"synthetic"}'
	var path := sending.waiting.path_join("old")
	sending._write(path + ".json", text)
	await sending.send_waiting()
	var held := sending.saved_answers()
	_expect(requests.is_empty() and held.size() == 1 and held[0].text == text, "old reports are ambiguous")
	var reply := {"outcome": ReportSending.Outcome.BLOCKED, "text": text, "reply": REPLY}
	sending._write(path + ".answer", JSON.stringify(reply))
	await sending.send_waiting()
	var answers := sending.saved_answers()
	_expect(requests.is_empty() and answers.size() == 1 and answers[0].reply == REPLY, "the answer wins")
	if answers.size() == 1:
		sending.shown(answers[0])
		_expect(sending.saved_answers().is_empty(), "both old records retired together")
	sending.free()


func _test_unavailable_storage() -> void:
	var requests := []
	var sending := _sending_with([], requests, "unavailable")
	var file := FileAccess.open(sending.waiting, FileAccess.WRITE)
	file.close()
	var result := await sending.send("synthetic", "first")
	_expect(requests.is_empty() and result.tell == ReportSending.NO_SPACE, "no POST when storage is unavailable")
	sending.free()


## A temporary refusal permits a repeat with the same ID.
func _test_a_repeat_lets_the_report_go() -> void:
	var requests := []
	var answers := [{"status": 503, "body": ""}, {"status": 201, "body": KEPT_ANSWER}]
	var sending := _sending_with(answers, requests, "repeat")
	var told: Dictionary = await sending.send('{"a":1}', "eeeeeeee")
	_expect(told.outcome == ReportSending.Outcome.WAITS and told.tell == ReportSending.NOT_SENT, "a temporary refusal may retry: %s" % [told])
	_expect(sending.waiting_count() == 1, "and the report waits")
	await sending.send_waiting()
	_expect(requests.size() == 2 and requests[1][1] == requests[0][1], "the same report goes again: %d" % requests.size())
	_expect(sending.waiting_count() == 0, "the repeat is answered 201 received, and it waits no more: %d" % sending.waiting_count())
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
	for size: Vector2i in [PHONE, PHONE_WIDE]:
		await _test_top_buttons_by_finger(size)
	root.size = WIDE
	await _settle()


## The report button and the pause button, side by side on a phone: each does its own thing
## under a finger, says what it is, and Back out of the report leaves nothing behind.
func _test_top_buttons_by_finger(size: Vector2i) -> void:
	var reporter := BugReporter.current
	var sending := reporter.sending
	var name := "%dx%d" % [size.x, size.y]
	var old_folder := sending.folder
	var old_waiting := sending.waiting
	var old_address := sending.address
	var old_post := sending.post
	var requests := []
	sending.folder = _folder.get_current_dir().path_join("finger-files-" + name)
	sending.waiting = _folder.get_current_dir().path_join("finger-waiting-" + name)
	sending.address = "https://play.example.org/reports"
	sending.post = func(url: String, text: String) -> Dictionary:
		requests.append([url, text])
		return {"status": 0, "body": ""}
	root.size = size
	await _settle()
	await _touch(root.get_final_transform() * (root.get_visible_rect().size / 2.0))

	var button := reporter.touch_button
	var pause: TextureRect = _main.touch_controls._buttons[&"pause"]
	_expect(button.is_visible_in_tree() and pause.is_visible_in_tree(), "%s: both buttons show" % name)
	_expect(button.accessibility_name == ReportForm.TITLE, "%s: the report button has a name for a screen reader: '%s'" % [name, button.accessibility_name])
	_expect(pause.accessibility_name == "Pause", "%s: and so has the pause button: '%s'" % [name, pause.accessibility_name])
	# The word that the line at the bottom has for the same button.
	for key: Array in KeyLine.KEYS:
		if key[0] != Prompts.MOVE:
			var spoken: String = _main.touch_controls._buttons[key[0]].accessibility_name
			_expect(spoken == key[1].capitalize(), "%s: a screen reader says %s: '%s'" % [name, key[1], spoken])
	_expect(not button.text.contains("!"), "%s: the report button is no quest mark: '%s'" % [name, button.text])
	var area := button.get_global_rect()
	var drawn := (root.get_final_transform() * area).size
	_expect(minf(drawn.x, drawn.y) >= FingerSize.POINTS, "%s: a finger finds it: %s" % [name, drawn])
	var letters := button.get_theme_font(&"font").get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size(&"font_size"))
	_expect(letters.x <= area.size.x and letters.y <= area.size.y, "%s: its word is whole: %s in %s" % [name, letters, area.size])
	_expect(root.get_visible_rect().encloses(area), "%s: it is inside: %s" % [name, area])
	_expect(not area.intersects(pause.get_global_rect()), "%s: it does not lie on the pause button" % name)
	var guide := _main.notice.text
	_main.notice.text = LONG_LINE
	await _settle()
	_expect(_main.notice.visible and _main.notice.get_line_count() > 1, "%s: a long line takes its whole room" % name)
	_expect(not area.intersects(_main.notice.get_global_rect()), "%s: nor on the longest line of the guide: %s on %s" % [name, area, _main.notice.get_global_rect()])
	_main.notice.text = guide
	await _settle()

	# The walk saves by itself every few seconds. It has just done so, and any save is the report's.
	var store := SaveStore.new(_folder.get_current_dir().path_join("finger-save-%s.json" % name))
	var old_store := _main.session.store
	_main.session.store = store
	_main._walked = 0.0
	await _open_by(_touch.bind(root.get_final_transform() * area.get_center()), "%s: a finger on the report button" % name)
	_expect(not _main.pause.visible, "%s: and not the pause menu" % name)
	await _touch(root.get_final_transform() * reporter.form.back_button.get_global_rect().get_center())
	_expect(not BugReporter.is_open(), "%s: a finger on Back closes it" % name)
	_expect(not _main.pause.visible and not paused, "%s: and the game goes on" % name)
	_expect(not FileAccess.file_exists(store.path), "%s: nothing is saved" % name)
	_expect(not DirAccess.dir_exists_absolute(sending.folder), "%s: no file is written" % name)
	_expect(sending.waiting_count() == 0 and requests.is_empty(), "%s: nothing waits and nothing is sent" % name)

	await _touch(root.get_final_transform() * pause.get_global_rect().get_center())
	_expect(_main.pause.visible, "%s: a finger on Pause opens the pause menu" % name)
	_expect(not BugReporter.is_open(), "%s: and no report" % name)
	await _key(KEY_ESCAPE)
	_expect(not _main.pause.visible, "%s: which closes as before" % name)

	_main.session.store = old_store
	sending.folder = old_folder
	sending.waiting = old_waiting
	sending.address = old_address
	sending.post = old_post


# --- The answer of the page ---


## The answer is read, not only its number: a 2xx is a thank-you only when the page says
## that it kept the report. "blocked" kept nothing and has a reply for the player.
func _test_answers() -> void:
	var blocked := ReportSending.answer(200, JSON.stringify({"status": "blocked", "reply": REPLY}))
	_expect(blocked.outcome == ReportSending.Outcome.BLOCKED, "200 with blocked is blocked: %s" % [blocked])
	_expect(blocked.reply == REPLY, "and has its reply in full: %s" % blocked.get("reply"))
	var markup := ReportSending.answer(200, JSON.stringify({"status": "blocked", "reply": "[b]No[/b] <i>names</i>\u001b[2J\u0007."}))
	_expect(markup.reply == "[b]No[/b] <i>names</i>[2J.", "a reply is plain text, without the signs a terminal or a page obeys: %s" % markup.get("reply"))
	_expect(ReportSending.answer(201, KEPT_ANSWER).outcome == ReportSending.Outcome.KEPT, "201 that says received is kept")
	for status: int in [200, 202, 204]:
		_expect(ReportSending.answer(status, KEPT_ANSWER).outcome == ReportSending.Outcome.WAITS, "%d that says received is not confirmed, and the report waits" % status)
	for body: String in ["", '{"status": "kept"}', '{"status": "Received"}', '{"status": "blocked", "reply": "x"}']:
		_expect(ReportSending.answer(201, body).outcome == ReportSending.Outcome.WAITS, "201 without received is not confirmed: %s" % body)
	for body: String in ["", "kept", "[1]", "<html>ok</html>", '{"status": 1}', '{"status": "blocked"}', '{"status": "kept"}', " ".repeat(ReportSending.MOST_ANSWER_BYTES) + KEPT_ANSWER]:
		_expect(ReportSending.answer(200, body).outcome == ReportSending.Outcome.WAITS, "an answer that cannot be understood is no thank-you, and the report waits: %s" % body.left(40))
	for status: int in [400, 411, 413, 415]:
		_expect(ReportSending.answer(status, "").outcome == ReportSending.Outcome.REFUSED, "%d never takes it" % status)
	for status: int in [0, 300, 301, 302, 303, 307, 308, 409, 429, 500, 503]:
		_expect(ReportSending.answer(status, KEPT_ANSWER).outcome == ReportSending.Outcome.WAITS, "%d: the report waits for the next start" % status)


func _sending_with(answers: Array, requests: Array, name: String) -> ReportSending:
	var sending := ReportSending.new()
	sending.waiting = _folder.get_current_dir().path_join(name)
	sending.folder = _folder.get_current_dir().path_join(name + "-files")
	sending.post = func(url: String, text: String) -> Dictionary:
		requests.append([url, text])
		return answers.pop_front() if not answers.is_empty() else {"status": 0, "body": ""}
	root.add_child(sending)
	sending.address = "https://play.example.org/reports"
	return sending


## What the player is told and what waits, for every kind of answer, now and at the next start.
func _test_answers_when_sent() -> void:
	var requests := []
	var answers := []
	var sending := _sending_with(answers, requests, "answered")
	answers.append({"status": 200, "body": JSON.stringify({"status": "blocked", "reply": REPLY})})
	var told: Dictionary = await sending.send('{"a":1}', "aaaaaaaa")
	_expect(told.outcome == ReportSending.Outcome.BLOCKED and told.reply == REPLY, "blocked: the reply comes back: %s" % [told])
	_expect(told.tell != ReportSending.SENT, "and no thank-you")
	_expect(sending.waiting_count() == 0, "nothing waits: the same words would be blocked again")
	sending.shown(told)
	for status: int in [400, 411, 413, 415]:
		answers.append({"status": status, "body": ""})
		told = await sending.send('{"a":1}', "bbbbbbbb")
		_expect(told.outcome == ReportSending.Outcome.REFUSED and told.tell == ReportSending.REFUSED_TELL, "%d: the player is offered the file: %s" % [status, told.tell])
		_expect(sending.waiting_count() == 0, "%d: it does not wait" % status)
		sending.shown(told)
	for status: int in [409, 429, 503, 503]:
		answers.append({"status": status, "body": ""})
		told = await sending.send('{"a":1}', "c%07d" % requests.size())
		_expect(told.outcome == ReportSending.Outcome.WAITS and told.tell == ReportSending.NOT_SENT, "%d: it waits" % status)
	_expect(sending.waiting_count() == 4, "temporary responses wait: %d" % sending.waiting_count())
	# At the next start: one is kept, one blocked, one never taken, one waits on.
	requests.clear()
	answers.append_array([
		{"status": 201, "body": KEPT_ANSWER},
		{"status": 200, "body": JSON.stringify({"status": "blocked", "reply": REPLY})},
		{"status": 413, "body": ""},
		{"status": 429, "body": ""},
	])
	var to_see := []
	sending.answer_ready.connect(to_see.append)
	await sending.send_waiting()
	_expect(requests.size() == 4, "every waiting report is tried: %d" % requests.size())
	_expect(sending.waiting_count() == 1, "only the one that may still go waits: %d" % sending.waiting_count())
	_expect(to_see.size() == 2, "the player sees two answers: %s" % [to_see])
	if to_see.size() == 2:
		_expect(to_see[0].outcome == ReportSending.Outcome.BLOCKED and to_see[0].reply == REPLY, "the reply of the blocked one")
		_expect(to_see[1].outcome == ReportSending.Outcome.REFUSED and to_see[1].text == requests[2][1], "and the one never taken, with its report for the file")
	sending.free()


## The report goes to the page's own address and nowhere else: an answer that sends it on is
## not followed, and is no thank-you.
func _test_no_redirect() -> void:
	var server := TCPServer.new()
	_expect(server.listen(0, "127.0.0.1") == OK, "a server for the test")
	var port := server.get_local_port()
	var sending := ReportSending.new()
	root.add_child(sending)
	var result := []
	var go := func() -> void: result.append(await sending._post("http://127.0.0.1:%d/reports" % port, "{}"))
	go.call()
	var asked := PackedStringArray()
	var peers := []
	var waited := 0
	while result.is_empty() and waited < 600:
		waited += 1
		await process_frame
		while server.is_connection_available():
			peers.append(server.take_connection())
		for peer: StreamPeerTCP in peers:
			peer.poll()
			if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED or peer.get_available_bytes() == 0:
				continue
			var request := peer.get_utf8_string(peer.get_available_bytes())
			asked.append(request.get_slice("\r\n", 0))
			peer.put_data(("HTTP/1.1 302 Found\r\nLocation: http://127.0.0.1:%d/elsewhere\r\nContent-Length: 0\r\nConnection: close\r\n\r\n" % port).to_utf8_buffer())
			peer.disconnect_from_host()
	server.stop()
	_expect(not result.is_empty(), "the request ends")
	_expect(asked.size() == 1 and asked[0].begins_with("POST /reports"), "only the page's address is asked: %s" % [asked])
	if not result.is_empty():
		var outcome := ReportSending.answer(result[0].status, result[0].body)
		_expect(outcome.outcome == ReportSending.Outcome.WAITS, "a redirect is no thank-you: %s" % [result[0]])
	sending.free()


# --- The window, upright and wide ---


## The hint of the field can be read whole, also on a phone held upright.
func _test_hint_is_whole() -> void:
	root.min_size = Vector2i.ZERO
	for size: Vector2i in [PHONE, WIDE]:
		root.size = size
		await _settle()
		await _open_by(BugReporter.open_report, "the pause menu's entry %s" % size)
		var form := BugReporter.current.form
		var field := form.field
		var font := field.get_theme_font("font")
		var room := field.size.x - field.get_theme_stylebox("normal").get_minimum_size().x
		var wide := font.get_string_size(field.placeholder_text, HORIZONTAL_ALIGNMENT_LEFT, -1, field.get_theme_font_size("font_size")).x
		_expect(wide <= room, "%s: the field's hint fits: %d of %d" % [size, wide, room])
		var hint: Variant = form.get("hint")
		_expect(hint is Label and hint.visible and hint.text.contains("leave") and hint.autowrap_mode != TextServer.AUTOWRAP_OFF, "%s: that it may stay empty is said whole" % size)
		if hint is Label:
			_expect(form._panel.get_global_rect().encloses(hint.get_global_rect()), "%s: inside the window" % size)
		await _key(KEY_ESCAPE)
	root.size = WIDE
	await _settle()


func _with_address(answers: Array, requests: Array) -> void:
	var sending := BugReporter.current.sending
	sending.address = "https://play.example.org/reports"
	sending.waiting = _folder.get_current_dir().path_join("reporter-waiting")
	sending.folder = _folder.get_current_dir().path_join("reporter-files")
	sending.post = func(url: String, text: String) -> Dictionary:
		requests.append([url, text])
		return answers.pop_front() if not answers.is_empty() else {"status": 0, "body": ""}


func _without_address() -> void:
	BugReporter.current.sending.address = ""


func _press(button: Button) -> void:
	button.pressed.emit()
	for frame in 6:
		await process_frame


## A blocked report: the reply is shown whole, upright too, with Send without the Words beside
## Back to the Game; that sends the report again with a new id and no words.
func _test_blocked_in_the_window() -> void:
	var answers := [{"status": 200, "body": JSON.stringify({"status": "blocked", "reply": REPLY})}, {"status": 201, "body": KEPT_ANSWER}]
	var requests := []
	_with_address(answers, requests)
	root.size = PHONE
	await _settle()
	await _open_by(BugReporter.open_report, "the entry, with an address")
	var form := BugReporter.current.form
	form.field.text = "My friend at school said the newt is stuck."
	await _press(form.send_button)
	_expect(requests.size() == 1, "it is sent")
	_expect(form.status.text != ReportSending.SENT, "no thank-you for a blocked report: %s" % form.status.text)
	var reply: Variant = form.get("reply")
	_expect(reply is Label and reply.is_visible_in_tree() and reply.text == REPLY, "the reply is shown whole: %s" % (reply.text if reply is Label else "no reply"))
	var again: Variant = form.get("without_words_button")
	_expect(again is Button and again.is_visible_in_tree(), "Send without the Words is offered")
	_expect(form.back_button.is_visible_in_tree(), "beside Back to the Game")
	var view := root.get_visible_rect()
	_expect(view.encloses(form._panel.get_global_rect()), "the window fits upright: %s in %s" % [form._panel.get_global_rect(), view])
	if reply is Label:
		_expect(reply.get_line_count() > 1 and reply.get_visible_line_count() >= reply.get_line_count(), "every line of the reply can be read: %d of %d" % [reply.get_visible_line_count(), reply.get_line_count()])
	if again is Button and requests.size() == 1:
		await _press(again)
		_expect(requests.size() == 2, "it is sent again")
		if requests.size() == 2:
			var first: Dictionary = JSON.parse_string(requests[0][1])
			var second: Dictionary = JSON.parse_string(requests[1][1])
			_expect(first.words.contains("friend") and second.words == "", "without the words: %s" % second.get("words"))
			_expect(second.id != first.id and ReportFormat.check(requests[1][1]).has("report"), "with a new id, and still a report")
		_expect(form.status.text == ReportSending.SENT, "and now it is thanked for: %s" % form.status.text)
	await _key(KEY_ESCAPE)
	_expect(not BugReporter.is_open() and not paused, "Back to the game")
	_without_address()
	root.size = WIDE
	await _settle()


## A report that waited and is blocked at the next start: the player sees the reply then.
func _test_blocked_at_the_next_start() -> void:
	var answers := [{"status": 200, "body": JSON.stringify({"status": "blocked", "reply": REPLY})}, {"status": 201, "body": KEPT_ANSWER}]
	var requests := []
	_with_address(answers, requests)
	var reporter := BugReporter.current
	reporter.sending.keep_waiting(reporter.report_text("My friend said so."), "dddddddd")
	await reporter.send_waiting()
	await _settle()
	_expect(requests.size() == 1, "the waiting report is tried")
	_expect(BugReporter.is_open(), "the window opens with the answer")
	var reply: Variant = reporter.form.get("reply")
	_expect(reply is Label and reply.is_visible_in_tree() and reply.text == REPLY, "with the reply")
	var again: Variant = reporter.form.get("without_words_button")
	_expect(again is Button and again.is_visible_in_tree(), "and Send without the Words")
	_expect(reporter.sending.waiting_count() == 0, "it waits no more")
	if again is Button:
		await _press(again)
		_expect(requests.size() == 2 and JSON.parse_string(requests[1][1]).words == "", "it goes without the words")
		_expect(reporter.form.status.text == ReportSending.SENT, "and is thanked for")
	await _key(KEY_ESCAPE)
	_expect(not BugReporter.is_open() and not paused, "and the game goes on")
	_without_address()


## One the page will never take, at the next start: it is offered as a file, and waits no more.
func _test_refused_at_the_next_start() -> void:
	var answers := [{"status": 413, "body": ""}]
	var requests := []
	_with_address(answers, requests)
	var reporter := BugReporter.current
	reporter.sending.keep_waiting(reporter.report_text("too large"), "eeeeeeee")
	await reporter.send_waiting()
	await _settle()
	_expect(BugReporter.is_open(), "the window opens")
	_expect(reporter.form.save_button.is_visible_in_tree() and not reporter.form.send_button.is_visible_in_tree(), "with Save as a File, not Send")
	_expect(reporter.sending.waiting_count() == 0, "it waits no more")
	var files := reporter.sending.folder
	await _press(reporter.form.save_button)
	var saved := DirAccess.get_files_at(files) if DirAccess.dir_exists_absolute(files) else PackedStringArray()
	_expect(saved.size() == 1 and FileAccess.get_file_as_string(files.path_join(saved[0])) == requests[0][1], "the file is that report")
	await _key(KEY_ESCAPE)
	_without_address()


## Read the files with a fresh sender while the first request is still in flight.
func _test_reload_during_send() -> void:
	var requests := []
	var first := _sending_with([], [], "reload")
	var next := _sending_with([{"status": 201, "body": KEPT_ANSWER}], requests, "reload")
	first.post = func(_url: String, _text: String) -> Dictionary:
		await process_frame
		return {"status": 200, "body": JSON.stringify({"status": "blocked", "reply": REPLY})}
	var text := '{"id":"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}'
	first.send(text, "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa")
	await next.send_waiting()
	_expect(requests.is_empty(), "a restart during POST cannot safely resend")
	var held := next.saved_answers()
	_expect(held.size() == 1 and held[0].text == text, "interrupted report available for saving")
	await _settle()
	if held.size() == 1:
		_expect(not await next.shown(held[0]), "an old file offer cannot dismiss a later reply")
	var restart := _sending_with([], requests, "reload")
	await restart.send_waiting()
	var restored := restart.saved_answers()
	_expect(requests.is_empty() and restored.size() == 1 and restored[0].reply == REPLY, "exact delayed reply survives without another POST")
	restart.free()

	first.free()
	next.free()


class DelayedClaim extends ReportSending:
	func _lock(key: String) -> Callable:
		await get_tree().process_frame
		return await super(key)


func _test_stale_claim() -> void:
	var requests := []
	var first := _sending_with([{"status": 503}], requests, "stale")
	await first.keep_waiting("synthetic", "same")
	var delayed := DelayedClaim.new()
	root.add_child(delayed)
	delayed.address = first.address
	delayed.waiting = first.waiting
	delayed.post = first.post
	delayed.send_waiting()
	await first.send_waiting()
	await _settle()
	_expect(requests.size() == 1 and first.waiting_count() == 1, "a stale claim cannot retry a newer 503")
	delayed.free()
	first.free()


func _test_overlapping_retries() -> void:
	var requests := []
	var first := _sending_with([], [], "overlap")
	var other := _sending_with([{"status": 503}], requests, "overlap")
	var path := await first.keep_waiting("synthetic", "same")
	first.post = func(_url: String, text: String) -> Dictionary:
		requests.append(text)
		await process_frame
		return {"status": 503}
	first.send_waiting()
	await other.send_waiting()
	var held := other.saved_answers()
	if held.size() == 1:
		_expect(not await other.shown(held[0]), "a live delivery owns its record")
	await other.send("synthetic", "same")
	_expect(requests == ["synthetic"], "only one sender claims the report")
	# Simulate a terminal completion arriving before an older temporary failure.
	other._write(path, JSON.stringify({"outcome": ReportSending.Outcome.BLOCKED, "text": "synthetic", "reply": REPLY}))
	await _settle()
	var restart := _sending_with([{"status": 201, "body": KEPT_ANSWER}], requests, "overlap")
	await restart.send_waiting()
	var restored := restart.saved_answers()
	_expect(requests == ["synthetic"] and restored.size() == 1 and restored[0].reply == REPLY, "late 503 cannot rearm a blocked report")
	restart.free()
	first.free()
	other.free()


## Close before the page answers. Forget the in-memory queue as a reload would.
func _test_late_answers() -> void:
	var reporter := BugReporter.current
	var form := reporter.form
	for status in [200, 413, 201, 0]:
		var requests := []
		_with_address([], requests)
		var sending := reporter.sending
		sending.waiting = _folder.get_current_dir().path_join("late-%d" % status)
		sending.post = func(_url: String, text: String) -> Dictionary:
			requests.append(text)
			await process_frame
			var body := JSON.stringify({"status": "blocked", "reply": REPLY}) if status == 200 else KEPT_ANSWER
			return {"status": status, "body": body}
		BugReporter.open_report()
		form.send_button.pressed.emit()
		form.close()
		_expect(sending.waiting_count() == 1, "%d waits before the page answers" % status)
		_main.dialogue.say("Somebody", ["One line."])
		await _settle()
		_expect(not form.visible, "a late answer leaves a talk alone")
		_expect(sending.waiting_count() == int(status == 0), "only an unanswered report waits")
		_expect(reporter._answers.size() == int(status != 201), "only a thank-you needs no window")
		reporter._answers.clear()
		sending.post = func(_url: String, text: String) -> Dictionary:
			requests.append(text)
			return {"status": 201, "body": KEPT_ANSWER}
		await reporter.send_waiting()
		_expect(requests.size() == 1, "no automatic replay after a lost or terminal answer")
		_expect(not form.visible, "a restored reply leaves a talk alone")
		_main.dialogue._close()
		_main.battle.show()
		await _settle()
		_expect(not form.visible, "no answer over a battle")
		var name_field := LineEdit.new()
		root.add_child(name_field)
		name_field.grab_focus()
		_main.battle.hide()
		await _settle()
		_expect(not form.visible, "no answer over a name")
		name_field.free()
		await _settle()
		_expect(form.visible == (status != 201), "a reply or file offer opens in the world")
		if form.visible:
			_expect(reporter._last_text == requests[0], "the original report is offered")
			if status == 200:
				_expect(form.reply.text == REPLY and form.without_words_button.visible, "the reply survives a restart")
			else:
				_expect(form.save_button.visible and not form.send_button.visible, "a refused report can be saved")
			form.close()
		await reporter.send_waiting()
		await _settle()
		_expect(not form.visible, "a shown answer never opens again")
		_without_address()


func _test_send_outcomes() -> void:
	var reporter := BugReporter.current
	var form := reporter.form
	var messages := {
		200: ReportSending.BLOCKED_TELL, 413: ReportSending.REFUSED_TELL,
		201: ReportSending.SENT, 0: ReportSending.UNCERTAIN, 503: ReportSending.NOT_SENT,
	}
	for status: int in messages:
		for state in ["open", "closed", "reopened"]:
			var label := "%d-%s" % [status, state]
			var requests := []
			_with_address([], requests)
			var sending := reporter.sending
			sending.waiting = _folder.get_current_dir().path_join(label)
			sending.post = func(_url: String, text: String) -> Dictionary:
				requests.append(text)
				await process_frame
				var body := JSON.stringify({"status": "blocked", "reply": REPLY}) if status == 200 else KEPT_ANSWER
				return {"status": status, "body": body}
			BugReporter.open_report()
			form.send_button.pressed.emit()
			if state != "open":
				form.close()
			if state == "reopened":
				BugReporter.open_report()
				form.field.text = "A different report"
			await _settle()
			if state == "reopened":
				_expect(form.field.visible and form.field.text == "A different report" and form.status.text.is_empty(), label + " leaves the new form alone")
				form.close()
				await _settle()
			var expected: bool = state == "open" or status in [200, 413, 0]
			_expect(form.visible == expected and (not expected or form.status.text == messages[status]), label + " shows the expected response")
			if form.visible:
				form.close()
			await _settle()
			_expect(requests.size() == 1 and not form.visible and sending.waiting_count() == int(status == 503), label + " only a temporary failure stays queued")
			_without_address()


class DelayedReservation extends DelayedClaim:
	var deny_write := false

	func _write(path: String, text: String) -> bool:
		return false if deny_write else super(path, text)


func _test_unsent_report() -> void:
	var reporter := BugReporter.current
	var form := reporter.form
	var original := reporter.sending
	var sending := DelayedReservation.new()
	root.add_child(sending)
	reporter.sending = sending
	for fault in ["full", "locked", "write"]:
		for state in ["open", "closed", "reopened"]:
			var label := "%s-%s" % [fault, state]
			var requests := []
			_with_address([], requests)
			sending.waiting = _folder.get_current_dir().path_join(label)
			sending.folder = sending.waiting.path_join("saved")
			var release := Callable()
			if fault == "full":
				for index in ReportSending.KEPT:
					await sending.keep_waiting("pending", str(index))
			elif fault == "locked":
				release = await sending._lock("slots")
			sending.deny_write = fault == "write"
			BugReporter.open_report()
			form.field.text = "Original words — 雨"
			form.send_button.pressed.emit()
			var text := reporter._last_text
			var id := BugReporter._id_of(text)
			_expect(id != "report" and text.contains("Original words"), label + " captures the submitted draft")
			if state != "open":
				form.close()
			if state == "reopened":
				BugReporter.open_report()
				form.field.text = "New draft"
			await _settle()
			if release.is_valid():
				release.call()
			if state == "reopened":
				_expect(form.field.visible and form.field.text == "New draft", label + " preserves the new draft")
				form.close()
				await _settle()
			_expect(form.visible and form.status.text == ReportSending.NO_SPACE and form.save_button.visible, label + " offers a file")
			if form.visible:
				form.save_button.pressed.emit()
				var files := DirAccess.get_files_at(sending.folder)
				_expect(files.size() == 1 and files[0].ends_with(id.left(8) + ".json") and FileAccess.get_file_as_bytes(sending.folder.path_join(files[0])) == text.to_utf8_buffer(), label + " saves the exact report and ID")
				form.close()
			await _settle()
			_expect(not form.visible and reporter._answers.is_empty() and reporter._last_text.is_empty(), label + " dismisses once")
			_expect(requests.is_empty() and sending.waiting_count() == (ReportSending.KEPT if fault == "full" else 0), label + " neither posts nor queues")
	reporter.sending = original
	sending.free()


# --- By touch ---


func _finger(finger: int, at: Vector2, is_down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = root.get_final_transform() * at
	event.pressed = is_down
	Input.parse_input_event(event)
	await process_frame


func _drag(finger: int, at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = finger
	event.position = root.get_final_transform() * at
	Input.parse_input_event(event)
	await process_frame


## A thumb on the ring when the report opens: nobody walks on after it closes.
func _test_ring_let_go_on_open() -> void:
	await _touch(root.get_final_transform() * Vector2(640, 300))
	await _settle()
	var ring := _main.touch_controls._ring.get_global_rect()
	_expect(_main.touch_controls._ring.is_visible_in_tree(), "the ring shows")
	await _finger(0, ring.get_center(), true)
	await _drag(0, ring.get_center() + Vector2(TouchControls.REACH, 0))
	await _settle()
	_expect(Input.is_action_pressed(&"move_right"), "the thumb walks")
	BugReporter.open_report()
	await _settle()
	_expect(BugReporter.is_open(), "the report opens")
	_expect(not Input.is_action_pressed(&"move_right"), "and lets go of the ring")
	await _key(KEY_ESCAPE)
	_expect(not BugReporter.is_open(), "closed")
	var at := _main.world.player.position
	for tick in 30:
		await physics_frame
	_expect(_main.world.player.position.distance_to(at) < 1.0, "the player does not walk on: %s to %s" % [at, _main.world.player.position])
	await _finger(0, ring.get_center() + Vector2(TouchControls.REACH, 0), false)
	await _settle()


## A thumb that walks with the ring and another that presses or rests: that is how a phone is
## played, and it opens nothing however long it lasts.
func _test_two_thumbs_do_not_open() -> void:
	await _touch(root.get_final_transform() * Vector2(640, 300))
	await _settle()
	var ring := _main.touch_controls._ring.get_global_rect().get_center()
	for other: Vector2 in [_main.touch_controls.button_rect(&"interact").get_center(), Vector2(900, 200)]:
		await _touch(root.get_final_transform() * Vector2(640, 300))
		await _settle()
		_expect(_main.touch_controls._ring.is_visible_in_tree(), "the ring shows")
		await _finger(0, ring, true)
		await _finger(1, other, true)
		for tick in BugReporter.HOLD_TICKS + 20:
			await physics_frame
		_expect(not BugReporter.is_open(), "a ring thumb and another at %s open nothing" % other)
		await _finger(1, other, false)
		await _finger(0, ring, false)
		await _settle()
		if BugReporter.is_open():
			await _key(KEY_ESCAPE)
		while _main.dialogue.visible:
			await _key(KEY_F)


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
