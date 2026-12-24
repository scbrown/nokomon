extends SceneTree
## Plays won battles up to an evolution and saves a picture of each step.
##
##     godot --path . --resolution 1280x720 --script res://tests/tools/capture_progress.gd -- <folder>

var _folder: String


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	var main: Main = load("res://src/main/main.tscn").instantiate()
	# The familiar is named already, so there is no opening scene.
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(main)
	main.world._camera.position_smoothing_enabled = false
	main.world.place_player(Vector2(1130, 460))
	var party := main.session.party

	var button := _creature("mossling", 5, "Button")
	button.experience = 1300
	button.wear(&"copper_goggles")
	button.wear(&"green_neckerchief")
	party.push_front(button)
	party[1].level = 6
	party[1].experience = 1869
	await _win(main)
	await create_timer(0.3).timeout
	await _save("1-summary-filling")
	await _press(KEY_F)
	await _save("2-summary")
	await _press(KEY_F)
	await _press(KEY_S)
	await _save("3-move-choice")
	await _press(KEY_F)
	# The new technique of Ampust has the longest description of all.
	await _save("4-move-choice-longest-text")
	await _press(KEY_F)

	# A full party. Button reaches level 7, which brings an Instinct.
	button.experience = 1600
	button.current_hp = 21
	party.append(_creature("cindervole", 6, "Ember"))
	var newt := _creature("brackenewt", 6)
	newt.current_hp = 0
	party.append(newt)
	party.append(_creature("srmimilghel", 5))
	var barrow := _creature("mossbarrow", 10, "Old Tom")
	barrow.experience = 2849
	barrow.wear(&"copper_goggles")
	party.append(barrow)
	await _win(main)
	await _press(KEY_F)
	await _save("5-summary-full-party")
	await _press(KEY_F)
	await _press(KEY_S)
	await _save("6-instinct-choice")
	await _press(KEY_F)
	await _press(KEY_F)

	button.experience = 1900
	button.current_hp = 30
	await _win(main)
	await _press(KEY_F)
	await _press(KEY_F)
	await _press(KEY_S)
	await _save("7-evolution-offer")
	await _press(KEY_F)
	await _save("8-evolved")
	await _press(KEY_F)
	await _press(KEY_F)
	await _save("9-back-in-the-world")
	quit()


func _creature(id: StringName, level: int, given_name := "") -> CreatureInstance:
	return CreatureInstance.new(ContentCatalog.creature(id), level, given_name)


func _win(main: Main) -> void:
	main.world.start_encounter(main.world.creature_named("Mossling"))
	main.battle.state.active(1).current_hp = 1
	while main.battle.visible:
		if main.battle.menu.get_child_count() > 0:
			main.battle._chosen.emit(main.battle.state.available_actions(0)[0])
		await process_frame


func _save(picture: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(picture + ".png"))


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame
	await process_frame
