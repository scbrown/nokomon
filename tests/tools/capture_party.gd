extends SceneTree
## Plays through the party screen, the sanctuary and the gifts, and saves a
## picture of each step, into an existing folder:
##
##     godot --path . --script res://tests/tools/capture_party.gd -- <folder> 640 360
##
## Main is not the current scene here, so no save file is touched.

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")

var _folder: String
var _main: Main


func _initialize() -> void:
	DrawSeldom.start(self)
	call_deferred("_run")


func _run() -> void:
	var args := DrawSeldom.words()
	_folder = args[0]
	root.size = Vector2i(int(args[1]), int(args[2]))
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", "Wick")  # No opening scene.
	root.add_child(_main)
	_main.world._camera.position_smoothing_enabled = false
	_fill_game()

	await _press(KEY_P)
	await _press(KEY_D)
	await _save("1-party")
	await _press(KEY_F)
	await _press(KEY_D)
	await _press(KEY_F)
	await _save("2-moves")
	await _press(KEY_F)
	await _save("3-other-moves")
	await _press(KEY_ESCAPE)
	await _press(KEY_ESCAPE)
	await _press(KEY_D)
	await _press(KEY_F)
	# A box for a name takes no confirming key at first.
	await create_timer(HeldKeys.SETTLE_SECONDS + 0.1).timeout
	for letter in "Clove":
		await _press(OS.find_keycode_from_string(letter.to_upper()), letter)
	for step: JoyButton in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT]:
		await _pad(step)
	await _pad(JOY_BUTTON_A)
	await _save("4-name")
	await _press(KEY_ENTER)
	await _press(KEY_D)
	await _press(KEY_F)
	await _press(KEY_F)
	await _save("5-outfit")
	await _press(KEY_S)
	await _press(KEY_F)
	await _press(KEY_ESCAPE)
	await _press(KEY_A)
	await _press(KEY_A)
	await _press(KEY_A)
	await _press(KEY_F)
	await _press(KEY_S)
	await _save("6-order")
	await _press(KEY_P)

	await _press(KEY_TAB)
	_main.inventory._on_category_pressed(InventoryItemDefinition.Category.COSMETICS)
	await _save("7-satchel")
	_main.inventory._action_button.pressed.emit()
	await _press(KEY_D)
	await _save("8-who-wears-it")
	await _press(KEY_P)

	var clinic := _main.world.get_node("Clinic")
	clinic._put_player(ClinicInside.at(Vector2(70, 24)), "up")
	for guest: ClinicGuest in clinic.inside.guests:
		guest.stand_at(guest.feet().max(ClinicInside.at(Vector2(150, 40))))
	await create_timer(0.3).timeout
	await _save("9-sanctuary-outside")
	await _press(KEY_F)
	await _press(KEY_F)
	await _press(KEY_D)
	await _press(KEY_D)
	await _save("10-sanctuary")
	await _press(KEY_P)

	_main.world.place_player(Vector2(1020, 480))
	await _save("11-finds")
	_main.world.place_player(Vector2(1190, 1010))
	await _save("13-collar")
	_main.session.inventory.remove_item(&"bowler_hat")
	_main.world.place_player(Vector2(800, 543))
	await _press(KEY_F)
	await _save("12-gift")
	quit()


func _fill_game() -> void:
	var session := _main.session
	for friend: Array in [
		[&"mossling", 7, "Button"], [&"brackenewt", 5, "Reed"], [&"kilnvole", 10, "Coal"],
		[&"gloamoth", 6, "Dusk"], [&"mossbarrow", 9, "Old Hill"],
		[&"cindervole", 3, "Ember"], [&"mirewarden", 9, "Marsh"], [&"srmimilghel", 4, "Srmimilghel"],
	]:
		session.add_friend(CreatureInstance.new(ContentCatalog.creature(friend[0]), friend[1], friend[2]))
	for id: StringName in [&"bowler_hat", &"knitted_scarf"]:
		session.inventory.add_item(ContentCatalog.item(id))
	session.party[1].experience = 1100
	session.party[1].receive_damage(12)
	session.party[2].receive_damage(30)
	session.party[2].status = &"scorched"
	session.party[4].receive_damage(999)
	session.party[4].experience = 300
	session.dress(session.party[1], &"bowler_hat")
	session.dress(session.party[3], &"copper_goggles")
	session.dress(session.sanctuary[0], &"green_neckerchief")


func _press(code: Key, letter := "") -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.unicode = letter.unicode_at(0) if pressed and not letter.is_empty() else 0
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame
	await process_frame


func _pad(button: JoyButton) -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame


func _save(picture: String) -> void:
	for frame in 3:
		await process_frame
	await DrawSeldom.save(self, _folder.path_join(picture + ".png"))
