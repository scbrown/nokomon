extends SceneTree
## Asking the Field Journal: the same answers as tools/knowledge gives for tests/asked.json,
## nothing before its time, and the page itself with keys, a gamepad, the mouse and a finger,
## in windows of every form. Uses no save.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Finger := preload("res://tests/fixtures/finger.gd")
const WIDE := Vector2i(1280, 720)
## A phone sideways and upright, and a small window.
const FORMS: Array[Vector2i] = [WIDE, Vector2i(844, 390), Vector2i(390, 844), Vector2i(640, 360)]
const KNOWN: Dictionary[String, Asking.Known] = {"yes": Asking.Known.YES, "later": Asking.Known.LATER, "no": Asking.Known.NO}

var failures := 0
var main: Main
var asked: Dictionary


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	asked = JSON.parse_string(FileAccess.get_file_as_string("res://tests/asked.json"))
	_test_answers()
	_test_no_secrets()
	_test_moments()
	_test_what_fits()
	_test_where_next()
	await _test_keys()
	await _test_gamepad()
	await _test_mouse()
	await _test_touch()
	await _test_room()
	print("asking: %d failure(s)" % failures)
	quit(1 if failures else 0)


# --- Rules ---


func _test_answers() -> void:
	var began := Time.get_ticks_msec()
	Asking.new(_session("new")).answer("warm up")
	print("asking: the first search took %d ms" % (Time.get_ticks_msec() - began))
	began = Time.get_ticks_msec()
	for save: String in asked.saves:
		var asking := Asking.new(_session(save))
		for entry: Array in asked.beginner:
			var answer := asking.answer(entry[0])
			_expect(answer.known == Asking.Known.YES and answer.address == entry[1], "%s: %s: %s" % [save, entry[0], answer.address])
			_expect(not answer.hint.is_empty() and not answer.page.is_empty(), "%s: there is a hint and a page" % entry[0])
		for words: String in asked.unknown:
			var answer := asking.answer(words)
			_expect(answer.known == Asking.Known.NO and answer.hint.is_empty(), "%s: nobody knows: %s %s" % [save, words, answer.question])
			_expect(answer.says.begins_with("I do not know that."), "and it says so: " + answer.says)
		for entry: Array in asked.later:
			var wanted: Asking.Known = KNOWN[entry[2][asked.saves.keys().find(save)]]
			var answer := asking.answer(entry[0])
			_expect(answer.known == wanted, "%s: %s: %d" % [save, entry[0], answer.known])
			if wanted == Asking.Known.LATER:
				_expect((answer.question + answer.page + "".join(answer.more)).is_empty(), "nothing is given away: " + entry[0])
			elif not answer.page.is_empty():
				_expect(answer.address == entry[1], "%s: %s" % [entry[0], answer.address])
	print("asking: %d searches took %d ms" % [3 * (asked.beginner.size() + asked.unknown.size() + asked.later.size()), Time.get_ticks_msec() - began])


## By the names of the content itself, and by whether the journal has them.
func _test_no_secrets() -> void:
	for save: String in asked.saves:
		var session := _session(save)
		var text := _everything(Asking.new(session))
		for species in ContentCatalog.creatures():
			var is_known := session.journal.has_seen(species.id)
			_expect(is_known or not text.contains(species.species_name), "%s: not a word about %s" % [save, species.species_name])
			_expect(is_known == (save == "end") or save == "middle" or species.id == &"ampust", "%s and %s" % [save, species.id])
		for spirit in ContentCatalog.spirits():
			_expect(session.journal.has_seen_spirit(spirit.id) or not text.contains(spirit.title), "%s: not a word about %s" % [save, spirit.title])
		if save == "end":
			_expect(text.contains("The mill turns and the garden lives.") and not text.contains("had to leave"), "only what was decided")
			continue
		for word: String in ["Hollow", "sluice", "icehouse", "herd", "farmhand", "den ", "glade", "seventh"]:
			_expect(not text.contains(word), "%s: not a word about the %s" % [save, word])


func _everything(asking: Asking) -> String:
	var lines: PackedStringArray = []
	for number in Asking._made.asks.size():
		var answer := asking.of(number)
		lines.append_array([answer.question, answer.says, answer.hint, answer.page] + Array(answer.more))
	return "\n".join(lines)


func _test_moments() -> void:
	var asking := Asking.new(_session("new"))
	for fact: Array in [[&"yes", true], [&"steps", 180], [&"path", "lane"]]:
		asking.session.world_state.set_fact(fact[0], fact[1])
	var moments := {
		"": true, "yes": true, "yes=true": true, "gone": false, "gone|yes": true, "yes&gone": false, "gone|yes&path=lane": true,
		"steps>=180": true, "steps>=181": false, "path>=1": false, "path=open": false, "item:field_journal": true, "item:bowler_hat": false,
		"move:loam_shove": false, "journal_friend_ampust": true, "journal_friend_mossling": false,
	}
	for moment: String in moments:
		_expect(asking.has_come(moment) == moments[moment], "the moment '%s'" % moment)


func _test_what_fits() -> void:
	var session := _session("new")
	var asking := Asking.new(session)
	var town := Vector2(430, 560)
	var usual := _fitting(asking, town)
	_expect(usual.has("How do I begin?") and usual.has("What is there in Brassleaf?"), "a new player in the town: %s" % [usual])
	_expect(usual.size() <= Asking.OFFERED, "no more than fit: %d" % usual.size())
	session.party[0].current_hp = 1
	_expect(_fitting(asking, town)[0] == "How do I heal my friends?", "whoever is hurt comes first: %s" % [_fitting(asking, town)])
	session.party[0].current_hp = session.party[0].max_hp()
	session.clock.seconds = WorldClock.start_of(WorldClock.Part.NIGHT)
	_expect(_fitting(asking, town).has("How do I sleep until the morning?"), "at night: %s" % [_fitting(asking, town)])
	var near: Array[StringName] = [&"brackenewt"]
	_expect(not "".join(_fitting(asking, town, near)).contains("Brackenewt"), "nobody is named who was not seen")
	session.journal.note_seen(&"brackenewt", "pool")
	_expect(_fitting(asking, town, near)[0] == "Where does Brackenewt live?", "who is near: %s" % [_fitting(asking, town, near)])
	_expect(not _fitting(asking, Vector2(1300, 500)).has("What is there in Fernwood?"), "nothing is offered that is not told yet")
	session.world_state.set_fact(&"adaptation_glow", true)
	_expect(_fitting(asking, Vector2(1300, 500)).has("What is there in Fernwood?"), "and then it is")


## Whoever asks where to go hears the goal itself, the same as at the top and in the pause menu.
func _test_where_next() -> void:
	for save: String in asked.saves:
		var session := _session(save)
		var asking := Asking.new(session)
		var place := Vector2(1300, 500)
		asking.standing_at = place
		var answer := asking.answer("Where do I go next?")
		var goal := StoryGuide.line(session.party, session.world_state, place)
		_expect(answer.question == "Where do I go next?", "%s: the question is known: %s" % [save, answer.question])
		_expect(answer.hint == goal, "%s: the answer is the goal: '%s', not '%s'" % [save, goal, answer.hint])
		_expect(not answer.more.is_empty() and answer.more[0].contains("line at the top"), "%s: and where it stands: %s" % [save, answer.more])
	var session := _session("new")
	var asking := Asking.new(session)
	asking.standing_at = FarmsLayout.at(Vector2(600, 600))
	_expect(asking.answer("where should i go now").hint == StoryGuide.line(session.party, session.world_state, FarmsLayout.at(Vector2(600, 600))), "at the farms too")


func _fitting(asking: Asking, place: Vector2, near: Array[StringName] = []) -> Array:
	return asking.fitting(place, near).map(Asking.question)


func _session(save: String) -> GameSession:
	var data: Dictionary = asked.saves[save]
	var session := GameSession.new()
	for fact: String in data.world.facts:
		var value: Variant = data.world.facts[fact]
		session.world_state.set_fact(fact, int(value) if value is float else value)
	session.party.clear()
	for entry: Dictionary in data.party:
		var friend := CreatureInstance.new(ContentCatalog.creature(entry.species), 5)
		friend.known_moves.assign(entry.known_moves.map(func(id: String) -> StringName: return StringName(id)))
		session.party.append(friend)
	for entry: Dictionary in data.inventory:
		session.inventory.add_item(ContentCatalog.item(entry.item), int(entry.quantity))
	session.note_friends()
	return session


# --- The page ---


func _page() -> AskPage:
	return main.journal._ask


func _open(form := WIDE) -> void:
	root.min_size = Vector2i.ZERO
	root.size = form
	main = load("res://src/main/main.tscn").instantiate()
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(main)
	await _settle()
	main._open_inventory()
	main._on_item_action_requested(FieldJournal.ITEM)
	await _settle()


func _test_keys() -> void:
	Prompts.use_device(Prompts.Device.KEYS, self)
	await _open()
	var journal := main.journal
	var page := _page()
	_expect(journal._ask_button.text == "F  ASK", "the button says how: " + journal._ask_button.text)
	await _key(KEY_F)
	_expect(page.visible, "F opens it")
	_expect(_first().has_focus() and page._list.get_child_count() >= 5, "the first question has the focus")
	await _key(KEY_S)
	_expect(_question(1).has_focus(), "S goes down")
	await _key(KEY_DOWN)
	await _key(KEY_UP)
	await _key(KEY_W)
	_expect(_first().has_focus(), "and up again")
	await _key(KEY_F)
	_expect(_says(_first().text), "F shows the answer")
	_expect(page._more.has_focus(), "a hint first, and the rest one key away")
	var shown := _words().size()
	await _key(KEY_ENTER)
	_expect(not page._more.visible and _words().size() > shown, "ENTER shows the rest: %d, %d" % [shown, _words().size()])
	await _key(KEY_E)
	_expect(page.visible and journal._page == 0, "no page turns below")

	page._line.grab_focus()
	await _key(KEY_ENTER)
	_expect(page._is_writing and not page._board.visible, "the line is written with the keyboard")
	await _type("how do i swim west")
	_expect(page._line.text == "how do i swim west", "every letter writes: " + page._line.text)
	page._line.text = ""
	await _type("my friend is hurt")
	await _key(KEY_ENTER)
	_expect(_says("How do I heal my friends?") and _says("In the book: Party, clinic and sanctuary: Who is hurt."), "the answer: %s" % [_words()])
	_expect(not page._is_writing, "and nothing is written any more")
	page._write()
	page._line.text = "how tall is the moon"
	await _key(KEY_ENTER)
	_expect(_says("I do not know that. The book has no answer to it."), "what nobody knows: %s" % [_words()])
	_expect(not page._more.is_visible_in_tree() and page.get_viewport().gui_get_focus_owner() != null, "the focus is somewhere")
	page._write()
	page._line.text = "where is Antlermoth"
	await _key(KEY_ENTER)
	_expect(_says("Your journal does not know that yet."), "what comes later: %s" % [_words()])
	page._write()
	await _key(KEY_ESCAPE)
	_expect(page.visible and not page._is_writing, "Escape leaves the line")
	await _key(KEY_ESCAPE)
	_expect(not page.visible and journal.visible and journal._tabs[0].has_focus(), "then the page, and the journal is there")
	await _key(KEY_RIGHT)
	_expect(journal._page == 1, "its pages turn again")
	await _key(KEY_F)
	await _key(KEY_TAB)
	_expect(not journal.visible, "TAB closes everything")
	main.free()


func _test_gamepad() -> void:
	await _open()
	await _button(JOY_BUTTON_DPAD_RIGHT)
	await _button(JOY_BUTTON_A)
	var page := _page()
	_expect(page.visible and _first().has_focus(), "gamepad: A opens it")
	await _button(JOY_BUTTON_DPAD_DOWN)
	_expect(_question(1).has_focus(), "the cross goes down")
	for value: float in [0.7, 0.8, 1.0, 0.9]:
		_send_stick(value)
		await _settle()
	_expect(_question(2).has_focus(), "the stick goes one down, however it moves")
	_send_stick(0.0)
	await _settle()
	for step in 3:
		await _button(JOY_BUTTON_DPAD_UP)
	_expect(page._line.has_focus() and not page._is_writing, "the line is above the first")
	await _button(JOY_BUTTON_A)
	_expect(page._board.visible and not page._list_room.visible, "A shows the letters")
	await _button(JOY_BUTTON_DPAD_UP)
	await _button(JOY_BUTTON_A)
	_expect(page._line.text.length() == 1, "A writes one: " + page._line.text)
	await _button(JOY_BUTTON_B)
	_expect(page._line.text.is_empty() and page._is_writing, "B takes it away")
	await _button(JOY_BUTTON_B)
	_expect(not page._is_writing and page.visible and page._list_room.visible, "and then leaves the line")
	page._write()
	page._line.text = "How Do I Save"
	await _button(JOY_BUTTON_START)
	_expect(_says("How do I save?"), "START asks: %s" % [_words()])
	await _button(JOY_BUTTON_A)
	_expect(not page._more.visible, "A shows the rest")
	await _button(JOY_BUTTON_B)
	_expect(not page.visible and main.journal.visible, "B leads back")
	main.free()


func _test_mouse() -> void:
	Prompts.use_device(Prompts.Device.KEYS, self)
	await _open()
	await _click(main.journal._ask_button)
	var page := _page()
	_expect(page.visible, "mouse: ASK opens it")
	await _click(_question(1))
	_expect(_says(_question(1).text), "mouse: a question")
	await _click(page._line)
	_expect(page._is_writing, "mouse: the line")
	await _click(page._back)
	_expect(not page.visible and main.journal.visible, "mouse: BACK")
	main.free()


func _test_touch() -> void:
	var finger := Finger.new(self)
	# Lists move under a finger only where there is a touchscreen, and this says that there is one.
	Input.emulate_touch_from_mouse = true
	for form: Vector2i in [Vector2i(390, 844), Vector2i(844, 390)]:
		await _open(form)
		finger.main = main
		await finger.tap_on(main.journal._tabs[1])
		_expect(await finger.tap_on(main.journal._ask_button), "touch: ASK is there")
		var page := _page()
		_expect(page.visible and page._sides.vertical == (form.y > form.x), "touch: it is open, %s" % form)
		_expect_targets([page._line, page._back] + page._list.get_children(), form)
		var last := _question(page._list.get_child_count() - 1)
		var title := last.text
		_expect(await finger.tap_on(last), "touch: the last question is there")
		_expect(page._list_room.scroll_vertical > 0, "touch: and the list has moved to it")
		_expect(_says(title), "touch: and is answered: %s" % [_words()])
		if page._more.is_visible_in_tree():
			_expect_targets([page._more], form)
			await finger.tap_on(page._more)
			_expect(not page._more.visible, "touch: the rest")
		await finger.tap_on(page._line)
		_expect(page._board.visible, "touch: the letters")
		for row in page._board._rows:
			for key: Control in row:
				_expect(Finger.place_of(page).encloses(Finger.place_of(key)), "touch: %s is in the window of %s" % [key.text, form])
		await finger.tap_on(page._board._rows[0][7])
		await finger.tap_on(page._board._rows[0][8])
		_expect(page._line.text == "Hi", "touch: they write: " + page._line.text)
		page._line.text = "Where Is The Clinic"
		await finger.tap_on(page._board._rows[3][3])
		_expect(_says("Where is the clinic?") and not page._board.visible, "touch: DONE asks: %s" % [_words()])
		await finger.tap_on(page._back)
		_expect(not page.visible, "touch: BACK")
		main.free()
	Input.emulate_touch_from_mouse = false
	Prompts.use_device(Prompts.Device.KEYS, self)


func _expect_targets(controls: Array, form: Vector2i) -> void:
	for control: Control in controls:
		var place := Finger.place_of(control)
		var height := maxf(place.size.y, FingerSize.area_of(control).size.y * place.size.y / control.size.y)
		_expect(height >= Finger.TARGET - 0.5, "large enough in %s: %s is %s high" % [form, control.get("text"), height])


## The longest answer there is, in every form: no word is cut off at the side, and whatever is
## lower than the page can be scrolled to.
func _test_room() -> void:
	for form in FORMS:
		await _open(form)
		main.journal._open_ask()
		var page := _page()
		page._asking = Asking.new(_session("end"))
		var longest := 0
		for number in Asking._made.asks.size():
			if "".join(page._asking.of(number).more).length() > "".join(page._asking.of(longest).more).length():
				longest = number
		page._show_answer(page._asking.of(longest))
		await _settle()
		page._show_more()
		await _settle()
		var room := page._answer_room.get_global_rect()
		_expect(page.get_global_rect().encloses(room) and room.size.y >= 90, "%s: there is room for the answer: %s" % [form, room])
		_expect(page._list_room.size.y >= 90, "%s: and for the questions: %s" % [form, page._list_room.size])
		for label: Label in page._answer.find_children("*", "Label", true, false):
			var place := label.get_global_rect()
			_expect(place.position.x >= room.position.x - 1 and place.end.x <= room.end.x + 1, "%s: %s" % [form, label.text.left(30)])
		_expect(page._answer.size.y > room.size.y and page._answer_room.has_focus(), "%s: the longest answer is longer than the page" % form)
		for step in 60:
			page._move(1)
		_expect(page._answer_room.scroll_vertical + room.size.y >= page._answer.size.y - 1, "%s: down to its end" % form)
		main.free()
	root.size = WIDE


func _question(index: int) -> Button:
	return _page()._list.get_child(index)


func _first() -> Button:
	return _question(0)


func _words() -> Array:
	return _page()._answer.find_children("*", "Label", true, false).filter(
		func(label: Label) -> bool: return label.is_visible_in_tree()
	).map(func(label: Label) -> String: return label.text)


func _says(words: String) -> bool:
	return _words().has(words)


# --- Helpers ---


func _settle() -> void:
	for frame in 4:
		await process_frame


func _key(code: Key, letter := 0) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.unicode = letter if pressed else 0
		event.pressed = pressed
		Input.parse_input_event(event)
	await _settle()


func _type(words: String) -> void:
	for letter in words:
		await _key(OS.find_keycode_from_string(letter.to_upper()) if letter != " " else KEY_SPACE, letter.unicode_at(0))


func _button(button: JoyButton) -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
	await _settle()


func _send_stick(value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_LEFT_Y
	event.axis_value = value
	Input.parse_input_event(event)


func _click(control: Control) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = root.get_final_transform() * control.get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = pressed
		Input.parse_input_event(event)
	await _settle()


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
