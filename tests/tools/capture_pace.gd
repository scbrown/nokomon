extends SceneTree
## Pictures of the levels in the running game: a creature near the town, one near
## the Hollow and the guardian, each as its battle begins there, with a temporary save.
##
##     godot --path . --script res://tests/tools/capture_pace.gd -- <folder>

var _folder: String
var _main: Main


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1280, 720)
	Engine.time_scale = 4.0
	var temporary := DirAccess.create_temp("nokomon_pace_pictures")
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(temporary.get_current_dir().path_join("save.json"))
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	await process_frame
	_main.world.place_player(ContentCatalog.spawn(&"mossling").position)
	await _begin("near-the-town", func() -> void: _main.world.start_encounter(_main.world.creature_named("Mossling")))
	_main.world.place_player(ContentCatalog.spawn(&"gloamoth").position)
	await _begin("near-the-hollow", func() -> void: _main.world.start_encounter(_main.world.creature_named("Gloamoth")))
	_main.world.place_player(Vector2(2355, 516))
	var guardian := ContentCatalog.encounter(&"hollow_guardian")
	await _begin("guardian", func() -> void: _main.world.battle(guardian.create_party(), guardian.kind))
	temporary = null
	quit()


func _begin(picture: String, start: Callable) -> void:
	start.call()
	while _main.battle.menu.get_child_count() == 0:
		await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(picture + ".png"))
	for action in _main.battle.state.available_actions(BattleState.PLAYER):
		if action.kind == BattleAction.Kind.WITHDRAW:
			_main.battle._chosen.emit(action)
			await _main.battle.hidden
			await process_frame
