extends SceneTree
## Capture the controls and the prompts in the running game, on a phone and in a
## window, into an existing folder:
## godot --path . --script tests/tools/capture_controls.gd -- /tmp/pictures
##
## Main is not the current scene here, so no save file is touched.

const SIZES: Array[Vector2i] = [Vector2i(640, 360), Vector2i(1280, 720)]

var _folder := ""
var _result := OK
var _size := ""


func _initialize() -> void:
	call_deferred("capture")


func capture() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	for size in SIZES:
		root.size = size
		_size = "%dx%d" % [size.x, size.y]
		var main: Main = load("res://src/main/main.tscn").instantiate()
		main.session.world_state.set_fact(&"familiar_name", "Wick")
		root.add_child(main)
		main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 4))
		main.world.place_player(ExplorationWorld.CLINIC_DOOR + Vector2(0, 40))
		await _save("keys-world")
		_press(JOY_BUTTON_BACK)
		await _save("gamepad-world")
		await _open_satchel(main, "gamepad")
		var touch: TouchControls = main.get_node("TouchControls")
		var ring := touch._ring.get_global_rect().get_center()
		_touch(ring, true)
		_touch(ring, false)
		await _save("touch-world")
		_touch(ring, true)
		_touch(ring + Vector2(-60, 30), true, true)
		await _save("touch-walking")
		_touch(ring, false)
		main.dialogue.say("Doctor", ["Bright eyes, all of them. Nothing for me to do here."])
		await _save("touch-talk")
		main.dialogue._answered.emit(-1)
		await process_frame
		main.dialogue.choose("Which way does the water go?", ["To the town", "To the pool", "Think about it"])
		await _save("touch-choice")
		main.dialogue._answered.emit(2)
		await process_frame
		main.dialogue.ask("What will you call it?", "Brackenewt")
		await _save("touch-naming")
		main.dialogue._answered.emit(-1)
		await process_frame
		await _open_satchel(main, "touch")
		main.party_screen.open_party()
		main._update_player_input()
		await _save("touch-party")
		main._close_party()
		main.pause.open()
		await _save("touch-pause")
		main.pause._resume()
		main.world.battle([CreatureInstance.new(ContentCatalog.creature(&"mossling"), 4)], BattleState.Kind.WILD)
		while main.battle.menu.get_child_count() == 0:
			await process_frame
		await _save("touch-battle")
		main.free()
	quit(_result)


func _open_satchel(main: Main, device: String) -> void:
	main._open_inventory()
	main.inventory.show_status("No companion can wear Madder Neckerchief yet. Befriend a Nokomon first.")
	main.inventory._on_category_pressed(InventoryItemDefinition.Category.COSMETICS)
	await _save(device + "-satchel")
	main._close_inventory()


func _press(button: JoyButton) -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)


func _touch(at: Vector2, pressed: bool, drag := false) -> void:
	var event: InputEvent = InputEventScreenDrag.new() if drag else InputEventScreenTouch.new()
	event.position = root.get_final_transform() * at
	if not drag:
		event.pressed = pressed
	Input.parse_input_event(event)


func _save(picture: String) -> void:
	for _i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := _folder.path_join("%s-%s.png" % [picture, _size])
	var saved := root.get_texture().get_image().save_png(path)
	if saved != OK:
		_result = saved
