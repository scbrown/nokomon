extends SceneTree
## After a faint the game asks who comes in next. The question must not look like a
## button: whoever taps it would think the game does not answer. So it has no frame, it
## lies over no card, and in an upright window it stands above the list, with nothing but
## the cards in reach of the thumb. A tap on the words chooses nothing, a tap on the card
## does at once.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")

var failures := 0
var _main: Main
var _screen: BattleScreen


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	root.min_size = Vector2i.ZERO
	for window: Vector2i in [Vector2i(390, 844), Vector2i(1280, 720)]:
		for party_size in [2, 6]:
			await _check(window, party_size)
	print("who comes in: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _check(window: Vector2i, party_size: int) -> void:
	root.size = window
	if _main != null:
		_main.free()
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	_screen = _main.battle
	await process_frame
	var label := "%dx%d, a party of %d" % [window.x, window.y, party_size]
	while _main.session.party.size() < party_size:
		_main.session.party.append(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 5, "Friend%d" % _main.session.party.size()))
	var first := _main.session.party[0]
	first.current_hp = 1
	var opponent := CreatureInstance.new(ContentCatalog.creature(&"srmimilghel"), 7)
	var foes: Array[CreatureInstance] = [opponent]
	(func() -> void: await _main._run_battle(foes, BattleState.Kind.WILD)).call()
	var frames := 0
	while not (_screen.state != null and _screen.state.needs_replacement() and _screen.menu.get_child_count() > 0) and frames < 20000:
		frames += 1
		if frames % 20 == 0:
			_key(KEY_ENTER)
		await process_frame
	if not _screen.state.needs_replacement():
		_expect(false, "%s: the first one fainted" % label)
		return
	for frame in 30:
		await process_frame

	var cards: Array[Rect2] = []
	var question: Control
	for child in _screen.menu.get_children():
		if child is BattleButton:
			cards.append(Rect2(child.position, child.size))
		elif child is Control:
			_expect(not child is NinePatchRect and not child is BaseButton, "%s: nothing but the cards has a frame: %s" % [label, child])
			if child is Label and (child as Label).text == "Who comes in next?":
				question = child
	_expect(cards.size() == party_size, "%s: every one of the party can be seen" % label)
	if question == null:
		_expect(false, "%s: the question is asked in words" % label)
		return
	var asked := Rect2(question.position, question.size)
	for card in cards:
		_expect(not asked.intersects(card), "%s: the question lies over no card" % label)
		_expect(card.end.y <= _screen._layout.view.y and card.position.y >= 0, "%s: every card is in the view" % label)
	if window.y > window.x:
		for card in cards:
			_expect(asked.end.y <= card.position.y, "%s: upright, the question stands above the cards" % label)

	# A tap on the words chooses nothing, a tap on the card at once.
	await _tap(question)
	_expect(_screen.state.needs_replacement(), "%s: a tap on the question chooses nothing" % label)
	await _tap(_screen.menu.get_node("Party1"))
	_expect(not _screen.state.needs_replacement(), "%s: the first tap on the second one chooses it" % label)
	_expect(_screen.state.active(0) == _main.session.party[1], "%s: the second one comes in" % label)


func _at(control: Control) -> Vector2:
	return root.get_final_transform() * (control.get_global_transform_with_canvas() * (control.size / 2))


func _tap(control: Control) -> void:
	var at := _at(control)
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.pressed = pressed
		event.position = at
		Input.parse_input_event(event)
		for frame in 3:
			await process_frame


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
