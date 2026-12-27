extends SceneTree
## Battles go at the reader's pace: a press goes on at once and a sign shows the key, what
## a move does goes on in its line, a refusal waits, and no key does something that was
## meant for what was open before.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")

var failures := 0
var _main: Main
var _screen: BattleScreen
## Every line of the present battle and how many seconds it was there.
var _shown: Dictionary[String, float] = {}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_main = load("res://src/main/main.tscn").instantiate()
	# The familiar is named already, so there is no opening scene.
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	_screen = _main.battle
	process_frame.connect(_watch)
	await process_frame
	await _test_first_battle()
	await _test_lines()
	await _test_refusal()
	await _test_one_press_too_many()
	await _test_guardian()
	await _test_switch_menu()
	await _test_held_keys()
	await _test_names()
	await _test_lost_battle()
	await _test_new_moves()
	Sound.fall_silent()
	_main.free()
	print("reader's pace: %d failure(s)" % failures)
	quit(1 if failures else 0)


## The key is explained in the first battle and never again; the sign is always there.
func _test_first_battle() -> void:
	_begin([_creature(&"mossling", 6)], [_creature(&"cindervole", 5)])
	await process_frame
	_expect(_screen._lesson.visible and _lesson().contains("F"), "the first battle says how to go on: %s" % _lesson())
	_expect(_screen._sign.is_visible_in_tree() and _screen._sign.text.begins_with("F"), "with a sign: %s" % _screen._sign.text)
	_expect(_screen._message.get_global_rect().encloses(_screen._sign.get_global_rect()), "which lies in the box")
	await _until_menu()
	_expect(not _screen._lesson.visible, "not over the commands")
	await _withdraw()
	_begin([_creature(&"mossling", 6)], [_creature(&"cindervole", 5)])
	await process_frame
	_expect(not _screen._lesson.visible and _screen._sign.is_visible_in_tree(), "the second battle only has the sign")
	# One press, one line, at once.
	var before := _line()
	await _key(KEY_F)
	await process_frame
	_expect(_line() != before, "a press goes on at once: %s" % _line())
	await _until_menu()
	await _withdraw()


## Nothing is said twice, and whoever presses nothing can read it all.
func _test_lines() -> void:
	_begin([_creature(&"brackenewt", 8)], [_creature(&"cindervole", 8)])
	await _until_menu()
	_shown.clear()
	var strike := BattleEvent.new(&"move", 0, {"move": &"brook_spout", "kind": OpponentChoice.STRIKE})
	var crown := BattleEvent.new(&"move", 1, {"move": &"lowered_crown", "kind": OpponentChoice.GUARD})
	var events: Array[BattleEvent] = [
		strike,
		BattleEvent.new(&"damage", 1, {"amount": 9, "hp": 12, "cause": &"brook_spout", "effectiveness": 2.0}),
		BattleEvent.new(&"status", 1, {"status": &"soaked"}),
		crown,
		BattleEvent.new(&"counter_ready", 1, {"factor": 3.0}),
		BattleEvent.new(&"guarded", 1, {"factor": 0.5}),
		BattleEvent.new(&"damage", 0, {"amount": 2, "hp": 20, "cause": &"scorched", "effectiveness": 1.0}),
	]
	_screen._close_menu()
	await _screen._play(events, "")
	var lines := _shown.keys()
	_expect(lines == [
		"Brackenewt uses Brook Spout.",
		"Brackenewt uses Brook Spout. It works very well and takes 9 HP!",
		"Brackenewt uses Brook Spout. It works very well and takes 9 HP! The wild Cindervole is now Soaked.",
		"The wild Cindervole uses Lowered Crown.",
		"The wild Cindervole uses Lowered Crown. It waits for a blow.",
		"The wild Cindervole uses Lowered Crown. It waits for a blow. It takes less damage.",
		"Brackenewt loses 2 HP from being Scorched.",
	], "what a move does goes on in its line: %s" % "\n".join(lines))
	# A line that goes on was there from its first word.
	for last: int in [2, 5]:
		var seconds: float = _shown[lines[last]] + _shown[lines[last - 1]] + _shown[lines[last - 2]]
		_expect(seconds >= lines[last].length() / 32.0, "%.1f seconds for '%s'" % [seconds, lines[last]])
	# Healing at the end of the turn belongs to whoever heals, not to the last blow.
	var healing := BattleEvent.new(&"heal", 1, {"amount": 3, "hp": 9, "cause": &"moss_poultice"})
	_expect(not BattleText.is_result(healing, strike), "healing by an earlier move is no result of this one")
	var recovered := BattleEvent.new(&"status_ended", 1, {"status": &"soaked"})
	_expect(not BattleText.is_result(recovered, strike), "nor is a status that ends")
	await _reopen()
	await _withdraw()


func _test_refusal() -> void:
	var vole := _creature(&"cindervole", 5)
	_begin([_creature(&"mossling", 6)], [vole])
	await _until_menu()
	_screen.menu.get_node("Offer Food").pressed.emit()
	await _wait(4.0)
	_expect(_line() == vole.definition.recruitment.hint, "a refusal stays and says why: %s" % _line())
	_expect(_screen._sign.text.contains("GO ON"), "and waits for a key: %s" % _screen._sign.text)
	_expect(_screen._message.get_global_rect().encloses(_screen._sign.get_global_rect()), "with its sign in the box")
	await _key(KEY_F)
	await process_frame
	_expect(_line() != vole.definition.recruitment.hint, "until one is pressed: %s" % _line())
	await _until_menu()
	await _withdraw()
	var refusal := BattleEvent.new(&"offered", 1, {"accepted": false, "hint": ""})
	var words := BattleText.sentence(refusal, "The wild Mirewarden", "The wild Mirewarden", "Moss Biscuit")
	_expect(words.contains("stay here"), "also whoever joins nobody has a reason: %s" % words)


## Someone who taps through the text does not choose by accident.
func _test_one_press_too_many() -> void:
	_begin([_creature(&"mossling", 6)], [_creature(&"cindervole", 5)])
	await _until_menu()
	await _key(KEY_F)
	_expect(_screen.menu.has_node("Techniques"), "a press right after the text chooses nothing")
	await _wait(0.4)
	await _key(KEY_F)
	_expect(not _screen.menu.has_node("Techniques"), "a moment later it does")
	await _key(KEY_ESCAPE)
	await _withdraw()


func _test_guardian() -> void:
	var guardian := _creature(&"antlermoth", 13)
	_begin([_creature(&"brackenewt", 9), _creature(&"mossling", 9)], [guardian], BattleState.Kind.GUARDIAN)
	await _until_menu()
	_expect(_focused() == "Techniques", "while it strikes, the techniques are marked: %s" % _focused())
	guardian.current_hp = int(guardian.max_hp() * 0.45)
	_screen._open_commands()
	_expect(_screen.state.enemy_intent() == &"guard", "now it holds still")
	_expect(_focused() == "Instinct", "and something else is marked: %s" % _focused())
	_screen.menu.get_node("Techniques").grab_focus()
	var hint := _screen._label_of(_screen._hint).text
	_expect(hint.contains("Choose one of") and not hint.contains("Strike"), "nobody is told to strike: %s" % hint)
	_screen.state._finish(&"withdrawn")
	_screen._chosen.emit(BattleAction.withdraw())
	await _until_over()


## The mark begins at the creature that is in, which cannot be chosen itself.
func _test_switch_menu() -> void:
	var party: Array[CreatureInstance] = [_creature(&"mossling", 6), _creature(&"brackenewt", 6), _creature(&"ampust", 6)]
	_begin(party, [_creature(&"cindervole", 3)])
	await _until_menu()
	for present: int in [0, 1]:
		await _wait(0.4)
		_screen._open_party()
		_expect(_focused() == "Party%d" % present, "it starts at the one that is in: %s" % _focused())
		await _key(KEY_ENTER)
		_expect(_screen.menu.has_node("Party0"), "who is in already and cannot come in")
		if present == 0:
			await _key(KEY_RIGHT)
			_expect(_focused() == "Party1", "the next one is beside it: %s" % _focused())
			await _key(KEY_ENTER)
			await _until_menu()
			_expect(_screen.state.active(0) == party[1], "and comes in")
	await _key(KEY_ESCAPE)
	await _withdraw()


## Keys that were down when something opened wait until they were let go.
func _test_held_keys() -> void:
	_send(KEY_D, true)
	_send(KEY_F, true)
	await process_frame
	_begin([_creature(&"mossling", 6)], [_creature(&"cindervole", 5)])
	await process_frame
	_expect(not _screen._is_hurried(), "the key that began the battle does not hurry it")
	await _until_menu()
	await _wait(0.4)
	for repeat in 3:
		_send(KEY_D, true, true)
		_send(KEY_F, true, true)
		await process_frame
	_expect(_focused() == "Techniques", "a held walking key does not move along the commands: %s" % _focused())
	_send(KEY_D, false)
	_send(KEY_F, false)
	await _key(KEY_D)
	_expect(_focused() == "Instinct", "a new press does: %s" % _focused())
	_send(KEY_D, true)
	_send(KEY_D, true, true)
	await process_frame
	await process_frame
	_expect(_focused() == "Withdraw", "and so does holding that one: %s" % _focused())
	_send(KEY_D, false)
	await process_frame
	await _withdraw()

	# The same in a question and in the satchel.
	_send(KEY_S, true)
	await process_frame
	_main.dialogue.choose("Which way?", ["Town", "Pool", "Hollow"])
	_send(KEY_S, true, true)
	await process_frame
	_expect(_main.dialogue._selected_option() == 0, "nor along the options of a question")
	_send(KEY_S, false)
	await _key(KEY_S)
	_expect(_main.dialogue._selected_option() == 1, "until it is pressed again")
	await _key(KEY_F)
	_send(KEY_P, true)
	await process_frame
	await process_frame
	_expect(_main.party_screen.visible and not HeldKeys.is_held(&"open_party"), "a page that opens lets go of its key, too")
	_send(KEY_P, false)
	await _key(KEY_P)


## Both boxes for a name.
func _test_names() -> void:
	_send(KEY_F, true, false, "f")
	await process_frame
	_main.dialogue.ask("What is its name?", "Moss")
	await process_frame
	_send(KEY_F, true, true, "f")
	await process_frame
	_expect(_main.dialogue._entry.text == "Moss", "a held key writes nothing: %s" % _main.dialogue._entry.text)
	_send(KEY_F, false)
	await _key(KEY_F, "f")
	await _key(KEY_ENTER)
	_expect(_main.dialogue._entry.text == "Moss" and _main.dialogue.visible, "nor does one press too many: %s" % _main.dialogue._entry.text)
	await _wait(0.5)
	await _key(KEY_BACKSPACE)
	await _key(KEY_F, "f")
	_expect(_main.dialogue._entry.text == "f", "after editing starts F is a letter: %s" % _main.dialogue._entry.text)
	await _key(KEY_ENTER)
	_expect(not _main.dialogue.visible, "and Enter is done")

	var naming := NamingBox.new()
	_main.dialogue.get_parent().add_child(naming)
	naming.ask("What will you call it?", "Wick")
	await _key(KEY_F, "f")
	await _key(KEY_ENTER)
	_expect(naming.visible and naming._name == "Wick", "the same for the familiar: %s" % naming._name)
	await _wait(0.5)
	await _key(KEY_BACKSPACE)
	await _key(KEY_F, "f")
	_expect(naming._name.to_lower() == "f", "after editing starts F is a letter there, too: %s" % naming._name)
	await _key(KEY_ENTER)
	naming.queue_free()


## Everybody has fainted, so nobody gets EXP, and the doctor says so.
func _test_lost_battle() -> void:
	for beats_one: bool in [true, false]:
		var weak := _creature(&"mossling", 1)
		var lantern := CreatureInstance.new(ContentCatalog.creature(&"gloamoth"), 9, "Lantern")
		var clinker := CreatureInstance.new(ContentCatalog.creature(&"cindervole"), 9, "Clinker")
		_begin([weak], [lantern, clinker], BattleState.Kind.RIVAL)
		await _until_menu()
		if beats_one:
			lantern.current_hp = 0
		weak.current_hp = 0
		_screen.state._finish(&"lost")
		_screen._chosen.emit(BattleAction.withdraw())
		await _until_over()
		var said: PackedStringArray = []
		while _main.dialogue.visible:
			said.append(_main.dialogue._message.text)
			await _key(KEY_F)
		_expect(weak.experience == 0, "no EXP for a lost battle")
		var reason := "\n".join(said)
		_expect(reason.contains("beat Lantern") == beats_one and reason.contains("no EXP") == beats_one, "beaten %s: %s" % [beats_one, reason])


## The name of a new move is whole, also beside five others.
func _test_new_moves() -> void:
	var party: Array[CreatureInstance] = []
	for creature in ContentCatalog.creatures().slice(0, 6):
		party.append(CreatureInstance.new(creature, 5))
	_main.session.party.assign(party)
	var strong: Array[CreatureInstance] = [_creature(&"antlermoth", 13)]
	_main.progress.after_battle(party, strong, BattleState.Kind.GUARDIAN)
	_main.progress._advance()
	for frame in 3:
		await process_frame
	var learned := 0
	for row in _main.progress._rows:
		for move_id in row.gain.new_moves:
			learned += 1
			var name := ContentCatalog.move(move_id).display_name
			_expect(row.news.text.replace("\u00a0", " ").contains(name), "%s is named: %s" % [name, row.news.text])
		_expect(row.news.get_visible_line_count() == row.news.get_line_count(), "'%s' is whole" % row.news.text)
		_expect(root.get_visible_rect().encloses(row.news.get_global_rect()), "in the window: %s" % row.news.get_global_rect())
	_expect(learned > 0, "somebody has learned something")
	while _main.progress.visible or _main.dialogue.visible:
		# The choice of a move takes a key only after a pause, see HeldKeys.
		if _main.dialogue._options.get_child_count() > 0:
			await _wait(HeldKeys.SETTLE_SECONDS + 0.05)
		await _key(KEY_ENTER)


# --- Playing ---


func _begin(party: Array[CreatureInstance], opponents: Array[CreatureInstance], kind := BattleState.Kind.WILD) -> void:
	_shown.clear()
	_main.session.party.assign(party)
	_main.world.battle(opponents, kind)


func _withdraw() -> void:
	await _reopen()
	_screen.menu.get_node("Withdraw").pressed.emit()
	await _until_over()


func _reopen() -> void:
	if not _screen.menu.has_node("Withdraw"):
		_screen._open_commands()
	await process_frame


func _until_menu() -> void:
	while _screen.visible and _screen.menu.get_child_count() == 0:
		await process_frame


func _until_over() -> void:
	while _screen.visible:
		await process_frame
	await process_frame


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _watch() -> void:
	if _screen._message.is_visible_in_tree():
		_shown[_line()] = _shown.get(_line(), 0.0) + root.get_process_delta_time()


func _line() -> String:
	return _screen._label_of(_screen._message).text


func _lesson() -> String:
	return (_screen._lesson.get_child(0) as Label).text


func _focused() -> String:
	var owner := root.gui_get_focus_owner()
	return String(owner.name) if owner != null else ""


func _creature(id: StringName, level: int) -> CreatureInstance:
	return CreatureInstance.new(ContentCatalog.creature(id), level)


func _key(code: Key, letter := "") -> void:
	_send(code, true, false, letter)
	await process_frame
	_send(code, false)
	await process_frame
	await process_frame


func _send(code: Key, pressed: bool, echo := false, letter := "") -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.unicode = letter.unicode_at(0) if not letter.is_empty() else 0
	event.pressed = pressed
	event.echo = echo
	Input.parse_input_event(event)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
