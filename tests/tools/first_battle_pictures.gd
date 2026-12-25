extends SceneTree
## Pictures of the first battle of a new game: at the first command, and when the second
## one is to be chosen. Usage, with a window:
##     godot --path . --resolution 1280x720 --script tests/tools/first_battle_pictures.gd -- FOLDER NAME [skip]

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	var arguments := Array(OS.get_cmdline_user_args())
	arguments.erase(SteadyClock.STEADY)
	var folder: String = arguments[0]
	var name: String = arguments[1]
	var skip: bool = "skip" in arguments
	for argument: String in arguments:
		if argument.contains("x") and argument.split("x")[0].is_valid_int():
			root.min_size = Vector2i.ZERO
			root.size = Vector2i(int(argument.split("x")[0]), int(argument.split("x")[1]))
			await process_frame
	var main: Main = load("res://src/main/main.tscn").instantiate()
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(main)
	await process_frame
	main.session.party.append(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 5, "Button"))
	var opponent := CreatureInstance.new(ContentCatalog.creature(&"srmimilghel"), 5)
	var screen := main.battle
	(func() -> void: await main._run_battle([opponent], BattleState.Kind.WILD)).call()
	while screen.menu.get_child_count() == 0:
		if skip:
			_key(KEY_ENTER)
		await process_frame
	for frame in 30:
		await process_frame
	await RenderingServer.frame_post_draw
	var actor := screen.actors[0]
	print("window %s player feet %s portrait %s size %s view %s" % [root.size, actor.position, actor.portrait.position, actor.portrait.size, screen._view.scale])
	root.get_texture().get_image().save_png("%s/%s_command.png" % [folder, name])
	main.session.party[0].current_hp = 1
	opponent.current_hp = opponent.max_hp()
	_key(KEY_ENTER)
	await process_frame
	await process_frame
	_key(KEY_ENTER)
	while screen.menu.get_child_count() > 0:
		await process_frame
	while screen.menu.get_child_count() == 0:
		await process_frame
	for frame in 30:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_choose.png" % [folder, name])
	quit(0)


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
