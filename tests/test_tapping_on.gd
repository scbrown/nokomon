extends SceneTree
## Whoever taps on through the text of a battle chooses nothing with it, however fast or
## slowly, and wherever the finger lies: on the arrow, or where a command will appear. Who
## means a command still gets it. With a finger in both shapes of a phone, and with a mouse.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const PHONE := Vector2i(844, 390)
const PHONE_UPRIGHT := Vector2i(390, 844)
const DESK := Vector2i(1280, 720)
## Seconds from one tap to the next.
const PACES: Array[float] = [0.1, 0.2, 0.3, 0.4, 0.5, 0.7, 1.0, 1.5]
const SOME_PACES: Array[float] = [0.1, 0.5, 1.5]
## Where the arrow was on a phone held sideways when its taps withdrew.
const OLD_ARROW := Vector2(663, 345)
## The tapping goes on over the open commands for so long, and at least so many times.
const GOES_ON_SECONDS := 3.0
const GOES_ON_TAPS := 4
## No text of these battles lasts longer.
const LONGEST_FRAMES := 3000

var failures := 0
var _main: Main
var _screen: BattleScreen
var _window := Vector2i.ZERO
var _chosen := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	root.min_size = Vector2i.ZERO
	for window: Vector2i in [PHONE, PHONE_UPRIGHT, DESK]:
		_window = window
		root.size = window
		await _new_game()
		await _test_arrow()
		await _test_commands()
		await _test_two_thumbs()
		await _test_replacement()
		await _test_refusal()
		await _test_meant()
	_main.free()
	print("tapping on: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _new_game() -> void:
	if _main != null:
		_main.free()
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	_screen = _main.battle
	_screen._chosen.connect(func(_action: BattleAction) -> void: _chosen += 1)
	await process_frame


# --- Tapping on ---


func _test_arrow() -> void:
	# In the first battle the words about the pace take some of the room.
	for teaches: bool in [true, false]:
		for pace in PACES:
			await _begin(teaches)
			await _tap_on([_arrow()], pace, "the arrow%s" % (" of the first battle" if teaches else ""))
			await _leave()
	if _window == PHONE:
		for pace in PACES:
			await _begin()
			await _tap_on([OLD_ARROW], pace, "where the arrow was")
			await _leave()


func _test_commands() -> void:
	for index in 5:
		for pace in SOME_PACES:
			await _begin()
			await _tap_on([_command(index)], pace, "command %d" % index)
			await _leave()


## One after the other, each where a command of its own appears.
func _test_two_thumbs() -> void:
	for pace: float in [0.1, 0.5, 0.7]:
		await _begin()
		await _tap_on([_command(0), _command(4)], pace, "two thumbs")
		await _leave()


## After a faint somebody has to come in, and that is not chosen in passing either.
func _test_replacement() -> void:
	for pace in SOME_PACES:
		await _begin()
		await _until_menu()
		_main.session.party[0].current_hp = 1
		_press_key(KEY_ENTER)
		await _seconds(0.1)
		_press_key(KEY_ENTER)
		await process_frame
		var layout := _screen._layout
		var second := Rect2(layout.friend.position + Vector2(layout.friend_step.x, layout.asked_step), layout.friend.size)
		await _tap_on([_on_glass(second.get_center())], pace, "who comes in")
		_expect(_screen.state.needs_replacement() and _ids() == ["Party0", "Party1"], "%s: somebody has to come in: %s" % [_window, _ids()])
		await _seconds(BattleScreen.READ_SECONDS + 0.1)
		await _tap(_center("Party1"))
		_expect(_screen.state.active(0) == _main.session.party[1], "%s: who is meant comes in" % _window)
		await _leave()


## Refused food waits for a tap on its own sign, which stands lower than the arrow.
func _test_refusal() -> void:
	for pace in SOME_PACES:
		await _begin()
		await _until_menu()
		_screen.menu.get_node("Offer Food").pressed.emit()
		for frame in LONGEST_FRAMES:
			if _screen._sign.text.contains("GO ON"):
				break
			await process_frame
		await _tap_on([_arrow()], pace, "refused food")
		await _leave()


# --- Choosing ---


## Every command is there for somebody who means it.
func _test_meant() -> void:
	# Tapped on at the arrow, then another place: nobody waits for that.
	if _window != DESK:
		await _begin()
		await _tap_through(_arrow())
		await _tap(_center("Withdraw"))
		await _expect_withdrawn("a tap withdraws at once after taps at the arrow")
	await _begin()
	await _tap_through(_command(4))
	await _tap(_center("Techniques"))
	_expect(_ids().has("Back"), "%s: another command opens at once" % _window)
	await _leave()
	# The very place that was tapped, once the commands have been there to read.
	await _begin()
	await _tap_through(_command(4))
	await _tap(_center("Withdraw"))
	_expect(_chosen == 0, "%s: not yet" % _window)
	_expect(root.gui_get_focus_owner() == _screen.menu.get_node("Withdraw"), "%s: but it is marked, and says what it does" % _window)
	await _seconds(BattleScreen.READ_SECONDS + 0.1)
	await _tap(_center("Withdraw"))
	await _expect_withdrawn("a tap after reading withdraws")
	# Without a tap in the text only the short rest counts.
	await _begin()
	await _until_menu()
	await _tap(_center("Withdraw"))
	await _expect_withdrawn("a first tap withdraws")
	# Nor do keys wait.
	await _begin()
	await _tap_through(_command(0))
	_press_key(KEY_ENTER)
	await process_frame
	_expect(_ids().has("Back"), "%s: a key chooses what is marked" % _window)
	await _leave()
	if _window == DESK:
		# The mouse has gone somewhere else and come back.
		await _begin()
		await _tap_through(_command(4))
		for at: Vector2 in [_command(0), _command(4)]:
			_move_mouse(at)
			await process_frame
		await _tap(_command(4))
		await _expect_withdrawn("a mouse that comes back withdraws")


func _expect_withdrawn(label: String) -> void:
	_expect(_chosen == 1, "%s: %s" % [_window, label])
	await _leave()
	_expect(_screen.state.result() == &"withdrawn", "%s: %s, and the battle is over: %s" % [_window, label, _screen.state.result()])


# --- Playing ---


func _begin(teaches := false) -> void:
	var party: Array[CreatureInstance] = [_creature(&"ampust", 5), _creature(&"mossling", 5)]
	_main.session.party.assign(party)
	_chosen = 0
	_main.session.inventory.add_item(ContentCatalog.item(&"moss_biscuit"), 1)
	_main.session.world_state.set_fact(Main.PACE_EXPLAINED, not teaches)
	var opponents: Array[CreatureInstance] = [_creature(&"srmimilghel", 5)]
	_main.world.battle(opponents, BattleState.Kind.WILD)
	await process_frame
	await process_frame


func _leave() -> void:
	var frames := 0
	while _screen.visible and frames < LONGEST_FRAMES:
		frames += 1
		if _screen.menu.get_child_count() > 0:
			_screen._chosen.emit(BattleAction.withdraw() if not _screen.state.needs_replacement() else BattleAction.switch_to(1))
		await process_frame
	await _until_outside()


func _until_outside() -> void:
	for frame in 600:
		if not _screen.visible and _main.world.player.input_enabled:
			break
		await process_frame


func _until_menu() -> void:
	var frames := 0
	while (_screen.menu.get_child_count() == 0 or _screen._settling > 0.0) and frames < LONGEST_FRAMES:
		frames += 1
		await process_frame


## Taps at these places in turn, from the first line on, until the commands have been open
## for a while. The finger is on the glass for 0.05 seconds.
func _tap_on(places: Array[Vector2], pace: float, label: String) -> void:
	_chosen = 0
	var taps := 0
	var taps_over := 0
	var open_for := 0.0
	var before := []
	while (open_for < GOES_ON_SECONDS or taps_over < GOES_ON_TAPS) and taps < LONGEST_FRAMES / 6:
		var at := places[taps % places.size()]
		_press(at, true)
		await _seconds(0.05)
		_press(at, false)
		await _seconds(pace - 0.05)
		taps += 1
		if not before.is_empty():
			taps_over += 1
			open_for += pace
		elif _screen.menu.get_child_count() > 0:
			before = _ids()
		if _chosen > 0 or not _screen.visible or (not before.is_empty() and _ids() != before):
			break
	_expect(
		_chosen == 0 and _screen.visible and _ids() == before and not before.has("Back"),
		"%s: %s, tapped every %.1f s, chose after %d taps: %s, then %s" % [_window, label, pace, taps_over, before, _ids()]
	)


## Until the commands take a tap, if it is not one of these.
func _tap_through(at: Vector2) -> void:
	for tap in LONGEST_FRAMES / 12:
		if _screen.menu.get_child_count() > 0:
			break
		await _tap(at)
		await _seconds(0.2)
	await _until_menu()


func _tap(at: Vector2) -> void:
	if _window == DESK:
		_move_mouse(at)
		await process_frame
	for pressed: bool in [true, false]:
		_press(at, pressed)
		await process_frame
	await process_frame


func _press(at: Vector2, pressed: bool) -> void:
	if _window == DESK:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = at
		click.global_position = at
		Input.parse_input_event(click)
		return
	var touch := InputEventScreenTouch.new()
	touch.pressed = pressed
	touch.position = at
	Input.parse_input_event(touch)


func _move_mouse(at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	Input.parse_input_event(motion)


func _press_key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)


func _seconds(seconds: float) -> void:
	for frame in roundi(seconds * 60):
		await process_frame


# --- What is where, in pixels of the window ---


func _on_glass(place: Vector2) -> Vector2:
	return root.get_final_transform() * _screen._view.get_global_transform_with_canvas() * place


func _arrow() -> Vector2:
	var arrow := _screen._sign
	return root.get_final_transform() * arrow.get_global_transform_with_canvas() * (arrow.size / 2)


func _command(index: int) -> Vector2:
	return _on_glass(_screen._layout.wild_commands[index].get_center())


func _center(id: String) -> Vector2:
	var button: Control = _screen.menu.get_node(id)
	return root.get_final_transform() * button.get_global_transform_with_canvas() * (button.size / 2)


func _ids() -> Array:
	return _screen.menu.get_children().filter(func(child: Node) -> bool: return child is BattleButton).map(
		func(button: BattleButton) -> String: return button.name
	)


func _creature(id: StringName, level: int) -> CreatureInstance:
	return CreatureInstance.new(ContentCatalog.creature(id), level)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
