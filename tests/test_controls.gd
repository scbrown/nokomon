extends SceneTree
## Plays from a new game to a finished talk with the doctor and a used satchel
## item three times: with keyboard and mouse, with a gamepad alone and by touch
## alone, all as raw events. Then the parts: every action on a gamepad, letting go
## of held keys, and the controls on the screen.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const COSMETICS := 3
const GAMEPAD_BUTTONS: Dictionary[StringName, JoyButton] = {
	&"interact": JOY_BUTTON_A, &"open_inventory": JOY_BUTTON_Y, &"open_party": JOY_BUTTON_X,
	&"page_previous": JOY_BUTTON_LEFT_SHOULDER, &"page_next": JOY_BUTTON_RIGHT_SHOULDER,
	&"sort_items": JOY_BUTTON_START, &"pause": JOY_BUTTON_START, &"ui_accept": JOY_BUTTON_A, &"ui_cancel": JOY_BUTTON_B,
	&"move_up": JOY_BUTTON_DPAD_UP, &"move_down": JOY_BUTTON_DPAD_DOWN,
	&"move_left": JOY_BUTTON_DPAD_LEFT, &"move_right": JOY_BUTTON_DPAD_RIGHT,
	&"ui_up": JOY_BUTTON_DPAD_UP, &"ui_down": JOY_BUTTON_DPAD_DOWN,
	&"ui_left": JOY_BUTTON_DPAD_LEFT, &"ui_right": JOY_BUTTON_DPAD_RIGHT,
	&"report": JOY_BUTTON_BACK,
}
## Around the clinic to its door, where the last step up leads in.
const TO_CLINIC: Array[Vector2] = [Vector2(470, 500), Vector2(470, 820), Vector2(634, 820), Vector2(634, 780)]
## From the mat to the doctor's desk, in the clinic's own source pixels.
const TO_DESK: Array[Vector2] = [Vector2(214, 304), Vector2(214, 288)]
const WALK_KEYS: Dictionary[Vector2, Key] = {
	Vector2.UP: KEY_W, Vector2.DOWN: KEY_S, Vector2.LEFT: KEY_A, Vector2.RIGHT: KEY_D,
}
const ARROWS: Dictionary[Key, Vector2] = {
	KEY_UP: Vector2.UP, KEY_DOWN: Vector2.DOWN, KEY_LEFT: Vector2.LEFT, KEY_RIGHT: Vector2.RIGHT,
}
const WAYS := {
	&"move_up": Vector2.UP, &"move_down": Vector2.DOWN, &"move_left": Vector2.LEFT, &"move_right": Vector2.RIGHT,
}

## So many lines has the opening scene before the familiar is named.
const OPENING := 4

var failures := 0
## The line after the name; what the doctor says at first.
const AFTER_NAME := 1
const FIRST_TALK := 3

var main: Main
var touch: TouchControls


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	root.size = Vector2i(640, 360)
	_test_safe_area()
	await _play_with_keys()
	await _play_with_gamepad()
	await _play_by_touch()
	await _test_battle_with_gamepad()
	await _test_start_menu()
	await _start()
	await _test_gamepad_actions()
	await _test_gamepad_names()
	await _test_arrows()
	await _test_letting_go()
	await _test_controls_on_screen()
	main.free()
	print("controls: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _play_with_keys() -> void:
	await _start(true)
	_expect_text(main.dialogue._hint, "F  CONTINUE")
	for line in OPENING:
		await _key(KEY_F)
	_expect(_naming() != null, "keys: the familiar is named")
	_expect_text(_naming()._hint, "TYPE, OR PICK LETTERS WITH THE ARROWS AND ENTER")
	await _settle_name()
	await _key(KEY_ENTER)
	for line in AFTER_NAME:
		await _key(KEY_F)
	_expect_text(main.prompt, "WASD  MOVE    F  INTERACT    TAB  SATCHEL    P  PARTY    ESC  PAUSE")
	await _walk_to_doctor(func(way: Vector2, held: bool) -> void: _send_key(WALK_KEYS[way], held))
	await _key(KEY_F)
	_expect(main.dialogue._speaker.text == "Doctor" and main.dialogue.visible, "keys: the doctor talks")
	for line in FIRST_TALK:
		await _key(KEY_F)
	_expect(not main.dialogue.visible, "keys: the talk is finished")
	await _key(KEY_TAB)
	_expect(main.inventory.visible, "keys: the satchel opens")
	_expect_text(main.inventory._sort_button, "S  SORT")
	_expect_text(main.inventory._back_button, "ESC  BACK")
	for page in COSMETICS:
		await _key(KEY_E)
	await _key(KEY_RIGHT)
	await _key(KEY_ENTER)
	_expect(main.party_screen.visible, "keys: the party is asked who wears it")
	await _key(KEY_D)
	await _key(KEY_F)
	_expect_item_used("keys")
	await _key(KEY_ESCAPE)
	_expect(not main.inventory.visible, "keys: Escape closes the satchel")
	await _key(KEY_TAB)
	await _click(_middle(main.inventory._back_button))
	_expect(not main.inventory.visible, "mouse: BACK closes the satchel")
	main.free()


func _play_with_gamepad() -> void:
	await _start(true)
	await _button(JOY_BUTTON_A)
	# The last line of the first talk.
	_expect_text(main.dialogue._hint, "A  CLOSE")
	for line in OPENING - 1:
		await _button(JOY_BUTTON_A)
	_expect_text(_naming()._hint, "LEFT STICK  MOVE    A  PICK    B  DELETE    START  DONE")
	await _settle_name()
	await _button(JOY_BUTTON_START)
	for line in AFTER_NAME:
		await _button(JOY_BUTTON_A)
	_expect_text(main.prompt, "LEFT STICK  MOVE    A  INTERACT    Y  SATCHEL    X  PARTY    START  PAUSE")
	# The stick to the sides, and the cross up and down.
	await _walk_to_doctor(func(way: Vector2, held: bool) -> void:
		if way.x != 0:
			_send_stick(JOY_AXIS_LEFT_X, way.x if held else 0.0)
		else:
			_send_button(JOY_BUTTON_DPAD_DOWN if way.y > 0 else JOY_BUTTON_DPAD_UP, held)
	)
	await _button(JOY_BUTTON_A)
	_expect(main.dialogue._speaker.text == "Doctor" and main.dialogue.visible, "gamepad: the doctor talks")
	for line in FIRST_TALK:
		await _button(JOY_BUTTON_A)
	_expect(not main.dialogue.visible, "gamepad: the talk is finished")
	await _button(JOY_BUTTON_Y)
	_expect_text(main.inventory._sort_button, "START  SORT")
	_expect_text(main.inventory._back_button, "B  BACK")
	await _button(JOY_BUTTON_START)
	_expect(main.inventory._status_label.text.begins_with("Sorted"), "gamepad: Start sorts")
	for page in COSMETICS:
		await _button(JOY_BUTTON_RIGHT_SHOULDER)
	for step in 2:
		await _button(JOY_BUTTON_DPAD_RIGHT)
		await _button(JOY_BUTTON_A)
	_expect_item_used("gamepad")
	await _button(JOY_BUTTON_B)
	_expect(not main.inventory.visible, "gamepad: B closes the satchel")
	_expect(not touch.visible, "gamepad: no controls on the screen")
	await _button(JOY_BUTTON_START)
	_expect(main.pause.visible, "gamepad: Start pauses")
	await _button(JOY_BUTTON_B)
	_expect(not main.pause.visible and main.world.player.input_enabled, "gamepad: B goes on")
	main.free()


func _play_by_touch() -> void:
	await _start(true)
	_expect(not touch.visible, "touch: nothing shows before the first touch")
	await _tap(Vector2(640, 200))
	_expect_text(main.dialogue._hint, "TAP  CLOSE")
	_expect(not touch.visible, "touch: no controls over a talk")
	for line in OPENING - 1:
		await _tap(Vector2(640, 200))
	_expect_text(_naming()._hint, "TAP THE LETTERS, THEN DONE")
	await _settle_name()
	for letter: int in [0, 1]:
		await _tap(_middle(_naming()._letters[letter]))
	await _tap(_middle(_naming()._done))
	_expect(main.session.world_state.get_fact(&"familiar_name") == "Ab", "touch: a name")
	_expect(main.dialogue._message.text.contains("press HAND"), "touch: the hand is named")
	for line in AFTER_NAME - 1:
		await _tap(Vector2(640, 200))
	# This tap ends the talk right over the hand, which must not press it, too.
	await _tap(_middle(touch._buttons[&"interact"]))
	_expect(not main.dialogue.visible and touch.visible, "touch: the controls show in the world")
	_expect_text(main.prompt, "RING  MOVE    HAND  INTERACT    BAG  SATCHEL    PAW  PARTY")
	await _walk_to_doctor(func(way: Vector2, held: bool) -> void: _send_touch(_middle(touch._ring) + way * 100, held))
	await _tap(_middle(touch._buttons[&"interact"]))
	_expect(main.dialogue._speaker.text == "Doctor" and main.dialogue.visible, "touch: the doctor talks")
	_expect(not touch.visible, "touch: and the controls are gone")
	for line in FIRST_TALK:
		await _tap(Vector2(640, 200))
	_expect(not main.dialogue.visible, "touch: the talk is finished")
	await _tap(_middle(touch._buttons[&"open_inventory"]))
	_expect(main.inventory.visible and not touch.visible, "touch: the satchel opens, without controls")
	_expect_text(main.inventory._back_button, "BACK")
	await _tap(_middle(main.inventory._sort_button))
	_expect(main.inventory._status_label.text.begins_with("Sorted"), "touch: SORT sorts")
	await _tap(_middle(main.inventory._category_buttons[COSMETICS]))
	await _tap(_middle(main.inventory._item_buttons[1]))
	await _tap(_middle(main.inventory._action_button))
	_expect(main.party_screen.visible and touch._back.visible, "touch: the party screen gets a BACK button")
	_expect(not touch._ring.visible, "touch: and nothing else")
	await _tap(_middle(touch._back))
	_expect(main.inventory.visible and not touch.visible, "touch: it leads back to the satchel")
	await _tap(_middle(main.inventory._action_button))
	await _tap(_middle(main.party_screen._cards[1]))
	_expect_item_used("touch")
	main.inventory.show_status("The longest name with twelve letters now wears something. ".repeat(3))
	await _settle()
	var footer: Control = main.inventory._back_button.get_parent().get_parent()
	_expect(footer.size.y == 54, "the footer keeps the height it is drawn in: %s" % footer.size)
	_expect(root.get_visible_rect().encloses(main.inventory._back_button.get_global_rect()), "BACK stays on the screen")
	await _tap(_middle(main.inventory._back_button))
	_expect(not main.inventory.visible and touch.visible, "touch: BACK closes the satchel")
	await _tap(_middle(touch._buttons[&"open_party"]))
	_expect(main.party_screen.visible, "touch: the paw opens the party")
	await _expect_back_is_free("touch")
	main.party_screen._cards[1].pressed.emit()
	main.party_screen._rows[2].pressed.emit()
	await _settle()
	_expect(main.dialogue.visible and not touch.visible, "touch: no BACK button over the naming")
	await _settle_name()
	await _tap(_middle(main.dialogue._board._rows[3][3]))
	_expect(not main.dialogue.visible and touch._back.visible, "touch: DONE ends it")
	await _tap(_middle(touch._back))
	await _tap(_middle(touch._back))
	_expect(not main.party_screen.visible and touch._ring.visible, "touch: BACK closes the party")
	await _tap(_middle(touch._buttons[&"pause"]))
	_expect(main.pause.visible and not touch.visible, "touch: the bars pause, and the controls are gone")
	await _tap(_middle(main.pause._list._buttons[PauseMenu.RESUME]))
	_expect(not main.pause.visible and touch.visible, "touch: Resume goes on")
	main.free()


func _test_battle_with_gamepad() -> void:
	await _start()
	main.world.battle([CreatureInstance.new(ContentCatalog.creature(&"mossling"), 4)], BattleState.Kind.WILD)
	while main.battle.menu.get_child_count() == 0 or main.battle._settling > 0.0:
		await process_frame
	await _button(JOY_BUTTON_A)
	_expect(main.battle.menu.has_node("Back"), "gamepad: A opens the techniques")
	await _button(JOY_BUTTON_B)
	_expect(main.battle.menu.has_node("Withdraw"), "gamepad: B goes back")
	await _tap(Vector2(640, 20))
	_expect(not touch.visible, "no controls over a battle")
	for step in 4:
		await _button(JOY_BUTTON_DPAD_RIGHT)
	await _button(JOY_BUTTON_A)
	while main.battle.visible:
		await process_frame
	await _settle()
	await _tap(Vector2(640, 100))
	_expect(touch.visible, "but after it")
	# The party is explained after the first friend.
	main._explain_party()
	_expect(main.dialogue._message.text.begins_with("Press PAW to look"), "touch: the paw is named: %s" % main.dialogue._message.text)
	main.free()


## The game begins with the prompts of the device that chose New Game.
func _test_start_menu() -> void:
	var folder := DirAccess.create_temp("nokomon_controls_test")
	for by_touch: bool in [true, false]:
		Prompts.device = Prompts.Device.KEYS
		var menu: StartMenu = load("res://src/ui/start/start_menu.tscn").instantiate()
		menu.store = SaveStore.new(folder.get_current_dir().path_join("save.json"))
		change_scene_to_node(menu)
		await _settle()
		if by_touch:
			await _tap(_middle(menu._list._buttons[StartMenu.NEW_GAME]))
		else:
			await _button(JOY_BUTTON_A)
		await _settle()
		_expect_text((current_scene as Main).dialogue._hint, "TAP  CONTINUE" if by_touch else "A  CONTINUE")
	current_scene.free()
	folder = null


## Also on a second gamepad, which has another device number.
func _test_gamepad_actions() -> void:
	for device in 2:
		for action in GAMEPAD_BUTTONS:
			_send_button(GAMEPAD_BUTTONS[action], true, device)
			Input.flush_buffered_events()
			_expect(Input.is_action_pressed(action), "gamepad %d: %s" % [device, action])
			_send_button(GAMEPAD_BUTTONS[action], false, device)
			Input.flush_buffered_events()
			_expect(not Input.is_action_pressed(action), "gamepad %d: %s let go" % [device, action])
			await _settle()
			if action == &"report":
				_expect(BugReporter.is_open(), "gamepad %d: Back opens the report" % device)
				await _button(JOY_BUTTON_B)
				_expect(not BugReporter.is_open(), "gamepad %d: B closes it" % device)
		for way: Vector2 in WAYS.values():
			_send_stick(JOY_AXIS_LEFT_X, way.x, device)
			_send_stick(JOY_AXIS_LEFT_Y, way.y, device)
			await _settle()
			_expect(_push().is_equal_approx(way), "gamepad %d: the stick to %s" % [device, way])
		_send_stick(JOY_AXIS_LEFT_X, 0.0, device)
		_send_stick(JOY_AXIS_LEFT_Y, 0.0, device)
		await _settle()
	main._close_party()
	main.inventory.hide()
	main.pause.hide()
	main._update_player_input()
	await _settle()
	# Every action of the game can be done with a gamepad.
	for action in InputMap.get_actions():
		if not String(action).begins_with("ui_") and not String(action).begins_with("spatial_editor"):
			_expect(GAMEPAD_BUTTONS.has(action), "%s is tested with a gamepad" % action)


## Named as printed on the gamepad that is used, wherever Godot can tell.
func _test_gamepad_names() -> void:
	for known: Array in [
		["PS4 Controller", {"vendor_id": "1356", "product_id": "2508"}, Prompts.Gamepad.PLAYSTATION],
		["PS5 Controller", {}, Prompts.Gamepad.PLAYSTATION],
		["DualSense Wireless Controller (STANDARD GAMEPAD Vendor: 054c Product: 0ce6)", {}, Prompts.Gamepad.PLAYSTATION],
		["054c-09cc-Wireless Controller", {}, Prompts.Gamepad.PLAYSTATION],
		["Nintendo Switch Pro Controller", {"vendor_id": "1406", "product_id": "8201"}, Prompts.Gamepad.NINTENDO],
		["Wireless Gamepad (STANDARD GAMEPAD Vendor: 057e Product: 2009)", {}, Prompts.Gamepad.NINTENDO],
		["Joy-Con (L/R)", {}, Prompts.Gamepad.NINTENDO],
		["Controller", {"vendor_id": "10462", "product_id": "4613"}, Prompts.Gamepad.HANDHELD],
		["Virtual Gamepad", {"vendor_id": "10462", "product_id": "4607"}, Prompts.Gamepad.LETTERS],
		["Xbox Series X Controller", {"vendor_id": "1118", "product_id": "2834"}, Prompts.Gamepad.LETTERS],
		["", {}, Prompts.Gamepad.LETTERS],
	]:
		_expect(Prompts.gamepad_kind(known[0], known[1]) == known[2], "what is printed on '%s' %s" % [known[0], known[1]])

	# Two gamepads side by side: the prompts follow the one in use.
	main.prompt.refresh_prompts()
	Input.joy_connection_changed.emit(0, false)
	var names := {
		Prompts.Gamepad.LETTERS: "LEFT STICK  MOVE    A  INTERACT    Y  SATCHEL    X  PARTY    START  PAUSE",
		Prompts.Gamepad.PLAYSTATION: "LEFT STICK  MOVE    CROSS  INTERACT    TRIANGLE  SATCHEL    SQUARE  PARTY    OPTIONS  PAUSE",
		Prompts.Gamepad.NINTENDO: "LEFT STICK  MOVE    B  INTERACT    X  SATCHEL    Y  PARTY    +  PAUSE",
		Prompts.Gamepad.HANDHELD: "LEFT STICK  MOVE    A  INTERACT    Y  SATCHEL    X  PARTY    MENU  PAUSE",
	}
	await _button(JOY_BUTTON_LEFT_STICK)
	await _name_all_keys()
	for printed: Prompts.Gamepad in names:
		Prompts.gamepad_used = printed
		call_group(Prompts.GROUP, &"refresh_prompts")
		_expect_text(main.prompt, names[printed])
		_expect(main.prompt.get_minimum_size().x <= 1280 - 48, "it fits: %s" % main.prompt.get_minimum_size())
		var font: Font = main.prompt.get_theme_font("font")
		for letter in main.prompt.text:
			_expect(font.has_char(letter.unicode_at(0)), "the font has %s" % letter)
		for button: JoyButton in GAMEPAD_BUTTONS.values():
			_expect(not Prompts.PRINTED[printed].get(button, Prompts.BUTTON_NAMES[button]).is_empty(), "button %d has a name" % button)
	# The next button comes from another gamepad, which prints the usual letters.
	Prompts.gamepad_used = Prompts.Gamepad.PLAYSTATION
	_send_button(JOY_BUTTON_LEFT_STICK, true, 1)
	_send_button(JOY_BUTTON_LEFT_STICK, false, 1)
	await _settle()
	_expect_text(main.prompt, names[Prompts.Gamepad.LETTERS])
	await _button(JOY_BUTTON_LEFT_STICK)


## Whoever tries the arrow keys first walks as well, and the prompts still name one set only.
func _test_arrows() -> void:
	for key: Key in ARROWS:
		_send_key(key, true)
		await _settle()
		_expect(_push() == ARROWS[key], "%s walks: %s" % [OS.get_keycode_string(key), _push()])
		_send_key(key, false)
		await _settle()
		_expect(_push() == Vector2.ZERO, "%s is let go" % OS.get_keycode_string(key))
	_expect(Prompts.fill("{move}").begins_with("W"), "the prompts name the letters: %s" % Prompts.fill("{move}"))


func _test_letting_go() -> void:
	# Unplugged with the stick and the cross held. A held key stays held.
	_send_stick(JOY_AXIS_LEFT_X, 1.0)
	_send_button(JOY_BUTTON_DPAD_DOWN, true)
	await _settle()
	_expect(_push().x > 0 and _push().y > 0, "the gamepad is held")
	Input.joy_connection_changed.emit(0, false)
	await _settle()
	_expect(_push() == Vector2.ZERO, "unplugged: nothing is held: %s" % _push())
	await _name_all_keys()
	_expect_text(main.prompt, "WASD  MOVE    F  INTERACT    TAB  SATCHEL    P  PARTY    ESC  PAUSE")
	_send_key(KEY_A, true)
	_send_stick(JOY_AXIS_LEFT_Y, 1.0)
	await _settle()
	Input.joy_connection_changed.emit(0, false)
	Input.joy_connection_changed.emit(0, true)
	await _settle()
	_expect(_push() == Vector2.LEFT, "unplugged: the key is still held: %s" % _push())
	_send_stick(JOY_AXIS_LEFT_X, 1.0)
	_send_key(KEY_A, false)
	await _settle()
	_expect(_push() == Vector2.RIGHT, "plugged in again: the stick works")
	_send_stick(JOY_AXIS_LEFT_X, 0.0)

	# The window or the browser tab loses the focus. That also opens the pause menu, see
	# tests/test_handheld.gd.
	for out: int in [Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		var back := (
			Node.NOTIFICATION_APPLICATION_FOCUS_IN if out == Node.NOTIFICATION_APPLICATION_FOCUS_OUT
			else Node.NOTIFICATION_WM_WINDOW_FOCUS_IN
		)
		_send_key(KEY_D, true)
		await _settle()
		_expect(_push() == Vector2.RIGHT, "a key is held")
		root.propagate_notification(out)
		await _settle()
		_expect(_push() == Vector2.ZERO, "without the focus it is let go")
		root.propagate_notification(back)
		_send_key(KEY_D, false)
		await _tap(_middle(main.pause._list._buttons[PauseMenu.RESUME]))
		await _tap(Vector2(640, 100))
		_send_touch(_middle(touch._ring) + Vector2(100, 0), true)
		await _settle()
		_expect(_push().x > 0.9, "the ring is held")
		root.propagate_notification(out)
		await _settle()
		_expect(_push() == Vector2.ZERO and touch._walking_finger == TouchControls.NO_FINGER, "and so is the ring")
		root.propagate_notification(back)
		_send_touch(_middle(touch._ring), false)
		await _tap(_middle(main.pause._list._buttons[PauseMenu.RESUME]))
	await _settle()


## As in a new game, in which no key has been used.
func _name_all_keys() -> void:
	main.session.world_state.set_fact(KeyLine.USED, 0)
	await _settle()


func _test_controls_on_screen() -> void:
	for size: Vector2i in [
		Vector2i(640, 360), Vector2i(1280, 720), Vector2i(800, 360), Vector2i(1366, 768), Vector2i(1920, 1080),
	]:
		root.size = size
		await _key(KEY_CTRL)
		_expect(not touch.visible, "a key hides the controls")
		await _tap(Vector2(640, 100))
		_expect(touch.visible, "a touch shows them")
		await _button(JOY_BUTTON_LEFT_STICK)
		_expect(not touch.visible, "a gamepad button hides them")
		await _tap(Vector2(640, 100))
		await _name_all_keys()
		var places: Array[Rect2] = [main.prompt.get_global_rect()]
		places.append(Rect2(main.notice.global_position, main.notice.get_minimum_size()))
		places.append(touch._ring.get_global_rect())
		for button: TextureRect in touch._buttons.values():
			places.append(button.get_global_rect())
			_expect(button.size.x / 2 >= 48, "a button is large enough on a phone")
		for index in places.size():
			_expect(root.get_visible_rect().encloses(places[index]), "%s: %s is on the screen" % [size, places[index]])
			for other in index:
				_expect(not places[index].intersects(places[other]), "%s: %d and %d are apart" % [size, index, other])
		await _tap(_middle(touch._buttons[&"open_party"]))
		await _expect_back_is_free(str(size))
		await _tap(_middle(touch._back))
		_expect(not main.party_screen.visible and touch._ring.visible, "%s: BACK works" % size)
	root.size = Vector2i(640, 360)
	await _settle()

	# Two thumbs: one walks, the other one presses. Nobody is near who would answer.
	main.world.place_player(Vector2(1100, 900))
	var ring := _middle(touch._ring)
	# An iPhone numbers its fingers on and on, with numbers of any size.
	for fingers: Vector2i in [Vector2i(0, 1), Vector2i(1738566069, 1738566070), Vector2i(-1738566069, -1738566068)]:
		_send_touch(ring, true, fingers.x)
		await _settle()
		_expect(_push() == Vector2.ZERO, "the middle of the ring is still")
		_send_drag(ring + Vector2(0, -400), fingers.x)
		await _settle()
		_expect(_push().is_equal_approx(Vector2.UP), "the thumb may leave the ring: %s" % _push())
		_send_drag(ring + Vector2(44, 0), fingers.x)  # Away from the familiar, which would talk.
		await _settle()
		_expect(_push().x > 0.2 and _push().x < 0.8, "a small push walks slowly: %s" % _push())
		_send_touch(_middle(touch._buttons[&"interact"]), true, fingers.y)
		await _settle()
		_expect(Input.is_action_pressed("interact") and _push().x > 0, "both at once")
		_send_touch(_middle(touch._buttons[&"interact"]), false, fingers.y)
		await _settle()
		_expect(not Input.is_action_pressed("interact") and _push().x > 0, "one is let go")
		_send_touch(ring, false, fingers.x)
		await _settle()
		_expect(_push() == Vector2.ZERO, "and so is the other")
	_send_touch(ring, true, 0)
	_send_drag(ring + Vector2(44, 0), 0)
	await _settle()

	# A talk begins under the thumb: the walk ends and does not come back.
	main.dialogue.say("", ["Stop."])
	await _settle()
	_expect(not touch.visible and _push() == Vector2.ZERO, "a talk lets go of the ring")
	_send_touch(ring, false, 0)
	await _tap(Vector2(640, 100))
	_expect(touch.visible and _push() == Vector2.ZERO, "and afterwards the player stands")


func _test_safe_area() -> void:
	var canvas := Rect2(0, 0, 1280, 720)
	var half := Transform2D(0, Vector2(0.5, 0.5), 0, Vector2.ZERO)
	for case: Array in [
		["no notch", half, Vector2i.ZERO, Rect2i(0, 0, 640, 360), canvas],
		["a notch and a home bar", half, Vector2i.ZERO, Rect2i(44, 0, 552, 340), Rect2(88, 0, 1104, 680)],
		["a notch beside the black bars", half.translated(Vector2(80, 0)), Vector2i.ZERO, Rect2i(44, 0, 712, 360), canvas],
		["a moved window", half, Vector2i(100, 50), Rect2i(0, 0, 1920, 1080), canvas],
		["another screen", half, Vector2i(3000, 50), Rect2i(0, 0, 1920, 1080), canvas],
		["a display that does not say", half, Vector2i.ZERO, Rect2i(), canvas],
	]:
		var area := TouchControls.safe_area(canvas, case[1], case[2], case[3])
		_expect(area.is_equal_approx(case[4]), "%s: %s" % [case[0], area])


## A new game with the opening scene, or without it.
func _start(opening := false) -> void:
	Prompts.device = Prompts.Device.KEYS
	main = load("res://src/main/main.tscn").instantiate()
	if not opening:
		main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(main)
	touch = main.get_node("TouchControls")
	main.world._camera.position_smoothing_enabled = false
	# Someone who can wear what is in the satchel.
	main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 4))
	await _settle()


func _walk_to_doctor(hold: Callable) -> void:
	for place in TO_CLINIC:
		await _walk_to(place, hold)
	for frame in 600:
		if ClinicInside.area_at(main.world.player.position) == ClinicInside.Area.ROOM:
			break
		await physics_frame
	for place in TO_DESK:
		await _walk_to(ClinicInside.at(place), hold)
	var stop := main.world.player.position
	_expect(ClinicInside.is_in(stop, ClinicInside.DOCTOR_REACH), "walked to the doctor: %s" % stop)
	for tick in 5:
		await physics_frame
	_expect(main.world.player.position == stop, "and stopped there")


## Straight on until the player is there or somewhere else, as through a door.
func _walk_to(place: Vector2, hold: Callable) -> void:
	var player := main.world.player
	var gap := place - player.position
	var way := Vector2(signf(gap.x), 0) if absf(gap.x) > absf(gap.y) else Vector2(0, signf(gap.y))
	var area := ClinicInside.area_at(player.position)
	hold.call(way, true)
	_deliver()
	for tick in 1200:
		if (place - player.position).dot(way) <= 0 or ClinicInside.area_at(player.position) != area:
			break
		await physics_frame
	hold.call(way, false)
	_deliver()
	await _settle()


## At once, not with the next frame: on a slow computer the player goes on for
## several steps until then. Twice, because the ring turns a touch into actions.
func _deliver() -> void:
	Input.flush_buffered_events()
	Input.flush_buffered_events()


## In the strap of the party screen, beside its words.
func _expect_back_is_free(label: String) -> void:
	var screen := main.party_screen
	var back := touch._back.get_global_rect()
	var strap: Control = screen._title.get_parent().get_parent()
	_expect(screen.visible and strap.get_global_rect().encloses(back), "%s: BACK lies in the strap" % label)
	for title: String in ["SANCTUARY", "PARTY"]:
		screen._title.text = title
		await _settle()
		for words: Label in [screen._title, screen._count]:
			var place := Rect2(words.global_position, Vector2(words.get_minimum_size().x, words.size.y))
			_expect(not place.intersects(back), "%s: BACK is beside '%s'" % [label, words.text])


func _expect_item_used(device: String) -> void:
	var friend: CreatureInstance = main.session.party.back()
	_expect(friend.cosmetics.size() == 1, "%s: Mossling wears an accessory" % device)
	_expect(main.inventory._status_label.text.contains("now wears"), "%s: %s" % [device, main.inventory._status_label.text])


func _naming() -> NamingBox:
	for child in main.dialogue.get_parent().get_children():
		if child is NamingBox and child.visible:
			return child
	return null


func _push() -> Vector2:
	return Input.get_vector("move_left", "move_right", "move_up", "move_down")


func _middle(control: Control) -> Vector2:
	return control.get_global_rect().get_center()


## A box for a name takes no confirming key at first.
func _settle_name() -> void:
	await create_timer(HeldKeys.SETTLE_SECONDS + 0.1).timeout


func _settle() -> void:
	await process_frame
	await process_frame
	await process_frame


func _key(code: Key) -> void:
	_send_key(code, true)
	_send_key(code, false)
	await _settle()


func _send_key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


func _button(button: JoyButton) -> void:
	_send_button(button, true)
	_send_button(button, false)
	await _settle()


func _send_button(button: JoyButton, pressed: bool, device := 0) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = pressed
	event.device = device
	Input.parse_input_event(event)


func _send_stick(axis: JoyAxis, value: float, device := 0) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	event.device = device
	Input.parse_input_event(event)


func _click(at: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = root.get_final_transform() * at
		event.global_position = event.position
		event.pressed = pressed
		Input.parse_input_event(event)
	await _settle()


func _tap(at: Vector2) -> void:
	_send_touch(at, true)
	await _settle()
	_send_touch(at, false)
	await _settle()


func _send_touch(at: Vector2, pressed: bool, finger := 0) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = root.get_final_transform() * at
	event.pressed = pressed
	Input.parse_input_event(event)


func _send_drag(at: Vector2, finger: int) -> void:
	var event := InputEventScreenDrag.new()
	event.index = finger
	event.position = root.get_final_transform() * at
	Input.parse_input_event(event)


func _expect_text(control: Control, wanted: String) -> void:
	_expect(control.text == wanted, "says '%s', not '%s'" % [control.text, wanted])


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
