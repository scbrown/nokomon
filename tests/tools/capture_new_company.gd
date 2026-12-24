extends SceneTree
## Pictures of what three new players missed, in the running game with a temporary save: the
## friend who has just joined, the ram that has come over, the woods after a lost battle, and
## the goal at the top at the farms. It runs in the game as it was before, too.
##
##     godot --path . --fixed-fps 60 --script res://tests/tools/capture_new_company.gd -- <folder>

const CLEARING := Vector2(1180, 470)
const IN_THE_WOODS := Vector2(1170, 520)

var _folder: String
var _main: Main


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1280, 720)
	var temporary := DirAccess.create_temp("nokomon_company_pictures")
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(temporary.get_current_dir().path_join("save.json"))
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	for fact in FarmsLayout.LANDMARKS:
		_main.session.world_state.set_fact(fact, true)
	root.add_child(_main)
	await process_frame

	_main.world.place_player(FarmsLayout.at(Vector2(1120, 560)))
	await _wait(1.6)
	await _save("4-goal")

	var ram := _main.world.creature_named("Ringram")
	_main.world.place_player(ram.feet() + Vector2(0, 90))
	while not (ram.waits_for_player() and ram.is_in_reach()):
		await process_frame
	await _wait(0.5)
	await _save("2-ram")
	await _key(KEY_F)
	await _wait(1.2)
	await _save("2-ram-pressed")
	if _main.battle.visible:
		await _withdraw()
	else:
		await _key(KEY_F)
	await _wait(0.5)

	# Two battles, one after the other. The second is lost.
	_main.world.creature_named("Mossling").start_encounter()
	await _withdraw()
	_main.world.creature_named("Srmimilghel").start_encounter()
	while _main.battle.visible:
		if _main.battle.menu.get_child_count() > 0:
			_main.battle.state.active(0).current_hp = 1
			_main.battle._chosen.emit(_main.battle.state.available_actions(0)[0])
		await process_frame
	while _main.dialogue.visible:
		await _key(KEY_F)
	_main.world.place_player(ExplorationWorld.CLINIC_DOOR)
	await _wait(0.5)
	_main.world.place_player(IN_THE_WOODS)
	_main.world.player.face("right")
	_main.world.get_node("Familiar")._join_player()
	await _wait(1.0)
	await _save("3-after-a-defeat")

	# Rested again, the Mossling eats out of the hand.
	var moss := _main.world.creature_named("Mossling")
	moss.leave(0.0)
	moss.come_back()
	_main.world.place_player(CLEARING)
	while not (moss.waits_for_player() and moss.is_in_reach()):
		await process_frame
	await _wait(0.8)
	await _key(KEY_F)
	await _wait(0.8)
	await _key(KEY_F)
	await _wait(1.0)
	for press in 80:
		await _wait(0.3)
		if _main.session.party.size() > 1 and _main.world.player.input_enabled and not _main.dialogue.visible:
			break
		await _key(KEY_ENTER if _main.dialogue._entry.visible else KEY_F)
	await _wait(1.0)
	await _save("1-new-friend")
	temporary = null
	quit()


func _withdraw() -> void:
	while _main.battle.menu.get_child_count() == 0:
		await process_frame
	(_main.battle.menu.get_node("Withdraw") as BattleButton).pressed.emit()
	while _main.battle.visible:
		await process_frame


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await process_frame


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _save(picture: String) -> void:
	for frame in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(picture + ".png"))
