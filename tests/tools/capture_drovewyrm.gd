extends SceneTree
## Pictures of Drovewyrm from the running game, with a temporary save, into an existing
## folder: the place, the signs, the meeting and the battle.
##
##     godot --path . --resolution 1280x720 --script res://tests/tools/capture_drovewyrm.gd -- <folder>

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")
const Drove := preload("res://src/world/features/drove.gd")
const Tunnel := preload("res://src/world/features/tunnel.gd")

var _main: Main
var _folder: String
var _saves: DirAccess
var _drove: WorldFeature


func _initialize() -> void:
	DrawSeldom.start(self)
	call_deferred("_run")


func _run() -> void:
	_folder = DrawSeldom.words()[0]
	_saves = DirAccess.create_temp("nokomon_capture_drovewyrm")
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(_saves.get_current_dir().path_join("save.json"))
	# No opening scene.
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	# The burrow is done, as it is for everybody who has been in the den.
	_main.session.world_state.set_fact(&"burrow_stones_cleared", 2)
	_main.session.world_state.set_fact(Familiar.BURROW_FACT, true)
	root.add_child(_main)
	await _seconds(0.3)
	_main.world._camera.position_smoothing_enabled = false
	_drove = _main.world.get_node("Drove")
	# Its neighbors would stand in the pictures.
	for creature in _main.world._wild.creatures:
		if creature != _drove._wyrm:
			creature.leave(INF)

	_stand(Drove.STONE + Vector2(0, 48), "up")
	await _save("1-stone")
	await _press(KEY_F)
	await _save("2-stone-read")
	await _talk()
	_stand(Vector2(1590, 912), "right")
	await _save("3-four-stones")
	_main.session.clock.seconds = _main.session.clock.shower().y + 1.0
	_stand(Drove.SKIN + Vector2(-30, 21), "up")
	await _seconds(0.3)
	await _save("4-skin-after-rain")
	_main.world.player.position = DenInside.at(DenInside.MURAL_REACH.get_center())
	_main.world.player.face("up")
	await _seconds(0.6)
	await _talk()
	await _press(KEY_F)
	while _main.dialogue._message.text != Tunnel.MURAL[-1]:
		await _press(KEY_F)
	await _save("5-den-wall")
	await _talk()

	_main.session.clock.seconds = 60.0
	for fact in Drove.SIGNS:
		_main.session.world_state.set_fact(fact, true)
	_stand(Vector2(1482, 906), "right")
	await _until(func() -> bool: return _drove._is_shown)
	await _seconds(0.6)
	await _save("6-it-gets-up")
	await _until(func() -> bool: return _drove._up > 4.0)
	await _save("7-it-looks-past-you")
	await _walk_to(Vector2(1300, 906))
	await _seconds(1.5)
	await _save("8-it-comes-along")
	await _seconds(3.0)
	await _walk_to(Vector2(1020, 906))
	await _until(func() -> bool: return _drove._rules.calm > 0.5)
	await _save("9-at-the-stone")
	await _until(func() -> bool: return _drove._busy)
	await _seconds(0.5)
	await _save("10-it-stays")
	await _until(func() -> bool: return _main.dialogue.visible)
	while _main.dialogue.visible or not _main.world.player.input_enabled:
		await _press(KEY_ENTER if _main.dialogue._entry.visible else KEY_F)
	_main.session.journal.note_battle([], [_main.session.party[-1]], BattleState.Kind.WILD, "forest")
	_main.journal.open()
	_main.journal.turn_to(FieldJournal.pages().find(ContentCatalog.creature(Drove.SPAWN)))
	await _seconds(0.4)
	await _save("11-journal")
	_main.journal.hide()
	quit()


func _stand(place: Vector2, facing: String) -> void:
	_main.world.place_player(place)
	_main.world.player.face(facing)


func _walk_to(place: Vector2) -> void:
	Input.action_press("move_left")
	await _until(func() -> bool: return _main.world.player.position.x <= place.x)
	Input.action_release("move_left")


func _talk() -> void:
	while _main.dialogue.visible:
		await _press(KEY_F)


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame
	await process_frame


func _until(check: Callable) -> void:
	for step in 2000:
		if check.call():
			return
		await physics_frame
	push_error("It did not come to this.")


func _seconds(seconds: float) -> void:
	await create_timer(seconds).timeout


func _save(picture: String) -> void:
	for frame in 4:
		await process_frame
	await DrawSeldom.save(self, _folder.path_join(picture + ".png"))
