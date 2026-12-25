extends SceneTree
## The first battle of a new game, with a party of two: the first one faints, and the
## other one is chosen by keys, mouse, touch and gamepad, in a wide and an upright window,
## also when something else has taken the focus: a healthy one is always marked.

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
	for window: Vector2i in [Vector2i(1280, 720), Vector2i(390, 844)]:
		for way in ["key", "f", "mouse", "touch", "pad", "held f", "held mouse", "turned", "lost key", "lost pad"]:
			for early in [true, false]:
				await _replace(window, way, early)
	print("first battle: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _new_game() -> void:
	if _main != null:
		_main.free()
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	_screen = _main.battle
	await process_frame


## `early` presses as soon as the question is there, as somebody does who presses on.
func _replace(window: Vector2i, way: String, early: bool) -> void:
	root.size = window
	await _new_game()
	var label := "%s, %dx%d%s" % [way, window.x, window.y, ", at once" if early else ""]
	var first := _main.session.party[0]
	_main.session.party.append(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 5, "Button"))
	var opponent := CreatureInstance.new(ContentCatalog.creature(&"srmimilghel"), 5)
	var result := [&""]
	var battle := func() -> void: result[0] = await _main._run_battle([opponent], BattleState.Kind.WILD)
	battle.call()
	await _until_menu(true)
	first.current_hp = 1
	opponent.current_hp = opponent.max_hp()
	await _key(KEY_ENTER)
	if way == "held f":
		_send(KEY_F, true)
	elif way == "held mouse":
		_mouse(root.get_visible_rect().size / 2, true)
	await _key(KEY_ENTER)
	if way.begins_with("held"):
		while _screen.menu.get_child_count() > 0:
			if way == "held f":
				_send(KEY_F, true, true)
			await process_frame
		var frames := 0
		while _screen.menu.get_child_count() == 0 and frames < 6000:
			frames += 1
			if way == "held f" and frames % 3 == 0:
				_send(KEY_F, true, true)
			await process_frame
		for frame in 20:
			await process_frame
		if way == "held f":
			_send(KEY_F, false)
		else:
			_mouse(_at("Party1"), false)
		await process_frame
	await _until_menu(not early)
	if way == "mouse" and not early:
		var motion := InputEventMouseMotion.new()
		motion.position = _at("Party1")
		motion.global_position = motion.position
		Input.parse_input_event(motion)
		await process_frame
		await process_frame
		_expect(root.gui_get_hovered_control() == _button("Party1"), "%s: nothing lies over the second one: %s" % [label, root.gui_get_hovered_control()])
		_expect(_button("Party0").disabled and root.gui_get_focus_owner() == _button("Party1"), "%s: the healthy one is marked" % label)
	if way.begins_with("lost"):
		# Whatever else takes the focus, a healthy one is marked again.
		root.gui_release_focus()
		await process_frame
		_expect(root.gui_get_focus_owner() == _button("Party1"), "%s: the second one is marked again" % label)
		root.gui_release_focus()
	if way == "turned":
		root.size = Vector2i(window.y, window.x)
		for frame in 10:
			await process_frame
		root.size = window
		for frame in 10:
			await process_frame
	if not _screen.state.needs_replacement():
		_expect(false, "%s: the first one fainted" % label)
		return
	var seconds := 0.0
	while _screen.state.needs_replacement() and seconds < 3.0:
		match way:
			"key", "turned", "lost key":
				await _key(KEY_ENTER)
			"f", "held f":
				await _key(KEY_F)
			"held mouse":
				await _click("Party1")
			"pad", "lost pad":
				await _pad(JOY_BUTTON_A)
			"mouse":
				await _click("Party1")
			"touch":
				await _tap("Party1")
		seconds += 0.3
		for frame in 12:
			await process_frame
	_expect(_screen.state.active(0).nickname == "Button", "%s: the second one comes in" % label)


func _until_menu(settled: bool) -> void:
	var frames := 0
	while _screen.visible and (_screen.menu.get_child_count() == 0 or (settled and _screen._settling > 0.0)) and frames < 6000:
		frames += 1
		await process_frame


func _button(id: String) -> BattleButton:
	return _screen.menu.get_node_or_null(id)


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame


func _send(code: Key, pressed: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	event.echo = echo
	Input.parse_input_event(event)


func _mouse(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	event.global_position = at
	Input.parse_input_event(event)


func _pad(index: JoyButton) -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = index
		event.pressed = pressed
		event.pressure = 1.0 if pressed else 0.0
		Input.parse_input_event(event)
		await process_frame


func _at(id: String) -> Vector2:
	var button := _button(id)
	if button == null:
		return Vector2(-1, -1)
	return root.get_final_transform() * (button.get_global_transform_with_canvas() * (button.size / 2))


func _click(id: String) -> void:
	var at := _at(id)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		Input.parse_input_event(event)
		await process_frame


func _tap(id: String) -> void:
	var at := _at(id)
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.pressed = pressed
		event.position = at
		Input.parse_input_event(event)
		for frame in 3:
			await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
