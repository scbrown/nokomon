extends SceneTree
## Plays a lost battle and a clinic visit, and saves a picture of each step.
##
##     godot --path . --resolution 640x360 --script res://tests/tools/capture_clinic.gd -- <folder>

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")

var _folder: String


func _initialize() -> void:
	DrawSeldom.start(self)
	call_deferred("_run")


func _run() -> void:
	_folder = DrawSeldom.words()[0]
	var main: Main = load("res://src/main/main.tscn").instantiate()
	# The familiar is named already, so there is no opening scene.
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	main.session.world_state.set_fact(&"doctor_met", true)  # The letter was spoken of.
	root.add_child(main)
	main.world._camera.position_smoothing_enabled = false
	var lead: CreatureInstance = main.session.party[0]

	lead.current_hp = 1
	main.world.start_encounter(main.world.creature_named("Gloamoth"))
	while main.battle.menu.get_child_count() == 0:
		await process_frame
	while main.battle.actors[0].visible:
		if main.battle.menu.get_child_count() > 0:
			(main.battle.menu.get_node("Instinct") as Button).pressed.emit()
		await process_frame
	await _save("1-fainted")
	await main.battle.hidden
	await create_timer(1.0).timeout
	await _save("2-wake-at-clinic")
	await _press(KEY_F)
	await _press(KEY_F)

	lead.receive_damage(9)
	main.world.get_node("Clinic")._put_player(ClinicInside.at(Vector2(218, 276)), "up")
	await create_timer(0.3).timeout
	await _press(KEY_F)
	await create_timer(0.5).timeout
	await _save("3-clinic-heals")
	await _press(KEY_F)
	await _press(KEY_F)
	await create_timer(0.5).timeout
	await _press(KEY_F)
	await _save("4-clinic-healthy")
	await _press(KEY_F)

	main.dialogue.choose("Where should the water go?", ["To the town", "Back to the pool", "I need to think about it"])
	await _press(KEY_S)
	await _save("5-choose")
	await _press(KEY_F)

	main.world.place_player(Vector2(1900, 510))
	await _save("6-hollow-entrance")
	quit()


func _save(picture: String) -> void:
	await process_frame
	await process_frame
	await DrawSeldom.save(self, _folder.path_join(picture + ".png"))


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame
	await process_frame
