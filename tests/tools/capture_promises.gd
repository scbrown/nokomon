extends SceneTree
## Friends who tend each other, a rest in the sanctuary and the moth that comes to a
## player who stays still, saved step by step into an existing folder:
##
##     godot --path . --script res://tests/tools/capture_promises.gd -- <folder> 1280 720
##
## Main is not the current scene here, so no save file is touched.

var _folder: String
var _size: String
var _main: Main


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_folder = args[0]
	_size = args[1]
	root.size = Vector2i(int(args[1]), int(args[2]))
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", "Wick")  # No opening scene.
	root.add_child(_main)
	_main.world._camera.position_smoothing_enabled = false
	_fill_game()
	await _tending()
	await _resting()
	await _observing()
	quit()


func _fill_game() -> void:
	var session := _main.session
	for friend: Array in [
		[&"mossling", 6, "Button"], [&"brackenewt", 6, "Reed"], [&"kilnvole", 9, "Coal"], [&"mossbarrow", 9, "Old Hill"],
		[&"srmimilghel", 5, "Srmimilghel"], [&"mossling", 4, "Tuft"], [&"cindervole", 4, "Ember"],
	]:
		session.add_friend(CreatureInstance.new(ContentCatalog.creature(friend[0]), friend[1], friend[2]))
	session.dress(session.party[0], &"knitted_scarf")
	session.dress(session.party[5], &"straw_boater")
	session.dress(session.sanctuary[0], &"copper_goggles")
	session.party[0].current_hp = 9
	session.party[2].receive_damage(8)
	session.party[3].receive_damage(999)
	session.party[4].has_tended = true


func _tending() -> void:
	await _press(KEY_P)
	_main.party_screen._cards[1].grab_focus()
	await _press(KEY_F)
	for step in 4:
		await _press(KEY_D)
	await _save("tending-1-who")
	await _press(KEY_F)
	_main.party_screen._cards[0].grab_focus()
	await _save("tending-2-whom")
	await _press(KEY_F)
	await _save("tending-3-done")
	await _press(KEY_P)


func _resting() -> void:
	var clinic := _main.world.get_node("Clinic")
	clinic._put_player(ClinicInside.at(Vector2(168, 72)), "up")
	clinic.inside.guests[0].stand_at(ClinicInside.at(Vector2(270, 50)))
	clinic.inside.guests[1].stand_at(ClinicInside.at(Vector2(110, 60)))
	await create_timer(0.3).timeout
	await _press(KEY_F)
	await _press(KEY_S)
	await _save("resting-1-question")
	await _press(KEY_F)
	await create_timer(1.2).timeout
	await _save("resting-2-asleep")
	await _press(KEY_F)
	await _press(KEY_F)
	await create_timer(1.2).timeout
	await _save("resting-3-rested")
	await _press(KEY_F)


func _observing() -> void:
	while _main.session.party.size() > 2:
		_main.session.party.pop_back()
	_main.session.world_state.set_fact(&"adaptation_glow", true)
	_main.world.place_player(Vector2(1640, 485))
	Input.action_press("move_right")
	await create_timer(0.15).timeout
	Input.action_release("move_right")
	var watch := _main.world.get_node("MothWatch")
	for frame in 900:
		if watch._own_rules != null:
			break
		await process_frame
	print([watch._own_rules, watch._has_walked, watch._still, watch._moth.is_away, watch._moth.behavior_rules.state, _main.world.player.position, _main.world.player.input_enabled, _main.session.familiar.glows()])
	await create_timer(1.0).timeout
	await _save("observing-1-begins")
	await create_timer(6.0).timeout
	await _save("observing-2-near")
	while not _main.dialogue.visible:
		await process_frame
	await _press(KEY_F)
	await _save("observing-3-beside-you")
	while _main.session.party.size() < 3:
		await _press(KEY_ENTER)
	await create_timer(1.5).timeout
	await _save("observing-4-experience")


func _save(picture: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join("%s-%s.png" % [picture, _size]))


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame
	await process_frame
