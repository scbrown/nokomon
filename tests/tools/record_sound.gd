extends SceneTree
## Plays a short walk, a battle and the end of the story in real time, writes down
## everything that is heard and records what comes out of the game.
##
##     godot --headless --path . --script res://tests/tools/record_sound.gd -- <folder>
##
## Writes heard.md and heard.wav there. Takes about 70 seconds and uses a temporary
## save only.

var _main: Main
var _record := AudioEffectRecord.new()
var _began := 0
var _lines: PackedStringArray = []
var _doing := ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var temporary := DirAccess.create_temp("nokomon_record_sound")
	AudioServer.add_bus_effect(0, _record)
	Sound._node.began.connect(_note)
	_record.set_recording_active(true)
	_began = Time.get_ticks_msec()

	_doing = "start menu"
	var menu: StartMenu = load("res://src/ui/start/start_menu.tscn").instantiate()
	menu.store = SaveStore.new(temporary.get_current_dir().path_join("save.json"))
	root.add_child(menu)
	await create_timer(6.0).timeout
	await _press(KEY_S)
	await _press(KEY_W)
	menu.free()

	_doing = "Brassleaf"
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	var player := _main.world.player
	_main.session.party[0].current_hp = 9
	_main.world.place_player(Vector2(760, 822))
	await create_timer(1.0).timeout
	await _walk("move_left", func() -> bool: return player.position.x < 636)
	await _walk("move_up", func() -> bool: return ClinicInside.area_at(player.position) == ClinicInside.Area.ROOM)
	_doing = "clinic"
	await create_timer(1.5).timeout
	await _walk("move_right", func() -> bool: return player.position.x > ClinicInside.at(Vector2(212, 0)).x)
	await _walk("move_up", func() -> bool: return player.position.y < ClinicInside.at(Vector2(0, 276)).y)
	await _press(KEY_F)
	await _talk()
	await _walk("move_down", func() -> bool: return player.position.y > ClinicInside.at(Vector2(0, 303)).y)
	await _walk("move_left", func() -> bool: return player.position.x < ClinicInside.at(Vector2(176, 0)).x)
	await _walk("move_down", func() -> bool: return ClinicInside.area_at(player.position) == ClinicInside.Area.OUTSIDE)

	_doing = "Fernwood"
	_main.world.place_player(Vector2(1050, 480))
	await _press(KEY_TAB)
	await _press(KEY_TAB)
	var mossling := _main.world.creature_named("Mossling")
	await _walk("move_right", func() -> bool: return player.position.x > 1130)
	while not _main.battle.visible:
		await _press(KEY_F)
		if mossling.feet().distance_to(player.position) > 70:
			await create_timer(0.3).timeout
	_doing = "battle"
	while not _main.progress.visible:
		if _main.battle.menu.get_child_count() > 0:
			await create_timer(0.3).timeout
			await _press(KEY_F)
		else:
			await process_frame
	_doing = "after the battle"
	await create_timer(1.6).timeout
	while not player.input_enabled:
		await _press(KEY_F)
		await create_timer(0.4).timeout

	var facts := _main.session.world_state
	_doing = "pool, facts set by hand"
	_main.world.place_player(Vector2(1662, 860))
	await create_timer(2.5).timeout
	for cleared in [1, 3]:
		facts.set_fact(&"pool_snags_cleared", cleared)
		await create_timer(2.0).timeout
	facts.set_fact(&"adaptation_glow", true)
	await create_timer(2.0).timeout
	_doing = "Hollow, facts set by hand"
	facts.set_fact(&"guardian_calmed", true)
	_main.world.place_player(Vector2(2660, 512))
	await create_timer(2.5).timeout
	_doing = "water to the town"
	facts.set_fact(WaterDecision.FACT, WaterDecision.TOWN)
	while not _main.dialogue.visible:
		await process_frame
	await create_timer(4.0).timeout
	await _press(KEY_F)
	while not _main.dialogue.visible:
		await process_frame
	await create_timer(4.0).timeout
	await _press(KEY_F)

	_record.set_recording_active(false)
	_record.get_recording().save_to_wav(folder.path_join("heard.wav"))
	var file := FileAccess.open(folder.path_join("heard.md"), FileAccess.WRITE)
	file.store_string(
		"# What was heard\n\nWritten by `tests/tools/record_sound.gd` during a scripted walk, a battle and the end of the story.\n\n"
		+ "| Second | Where | Sound |\n| --- | --- | --- |\n" + "\n".join(_lines) + "\n"
	)
	file.close()
	for player_node: AudioStreamPlayer in Sound._node.get_children():
		player_node.stop()
	await create_timer(0.2).timeout
	quit()


func _note(sound: String) -> void:
	_lines.append("| %.1f | %s | %s |" % [(Time.get_ticks_msec() - _began) / 1000.0, _doing, sound])


func _walk(action: StringName, is_there: Callable) -> void:
	Input.action_press(action)
	var end := Time.get_ticks_msec() + 6000
	while not is_there.call() and Time.get_ticks_msec() < end:
		await physics_frame
	Input.action_release(action)
	if not is_there.call():
		push_error("the walk %s did not arrive" % action)
	await create_timer(0.2).timeout


func _talk() -> void:
	while _main.dialogue.visible:
		await create_timer(0.7).timeout
		await _press(KEY_F)


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await create_timer(0.05).timeout
	await create_timer(0.15).timeout
