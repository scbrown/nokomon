extends SceneTree
## Pictures of the slag heap, its two waters and Hodmadross from the running game, with a
## temporary save, into an existing folder.
##
##     godot --path . --resolution 1280x720 --script res://tests/tools/capture_slag.gd -- <folder>

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")
const Slag := preload("res://src/world/features/slag.gd")
const VIEW := Vector2(704, 642)

var _main: Main
var _folder: String
var _saves: DirAccess
var _slag: WorldFeature


func _initialize() -> void:
	DrawSeldom.start(self)
	call_deferred("_run")


func _run() -> void:
	_folder = DrawSeldom.words()[0]
	_saves = DirAccess.create_temp("nokomon_capture_slag")
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(_saves.get_current_dir().path_join("save.json"))
	# No opening scene, and no words about the farms.
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	_main.session.world_state.set_fact(FarmsLayout.FOUND, true)
	root.add_child(_main)
	await _seconds(0.3)
	_main.world._camera.position_smoothing_enabled = false
	_slag = _main.world.get_node("Slag")
	for creature in _main.world._wild.creatures:
		if creature != _slag._snail:
			creature.leave(INF)

	_main.session.clock.seconds = 60.0
	_stand(VIEW, "up")
	await _seconds(0.5)
	await _save("1-by-day")
	_stand(Slag.BOARD + Vector2(0, 14), "up")
	await _press(KEY_F)
	await _save("2-the-board")
	await _talk()
	_main.session.clock.seconds = 400.0
	_stand(VIEW, "up")
	await _seconds(0.5)
	await _save("3-in-the-evening-rain")
	_main.session.clock.seconds = 365.0
	_stand(Slag.GAP + Vector2(12, 0), "left")
	await _press(KEY_F)
	await _save("4-the-lime")
	_main.session.world_state.set_fact(SlagWater.LIME_OPEN, true)
	await _talk()
	_stand(VIEW, "up")
	await _until(func() -> bool: return _slag._snail.feet().x > FarmsLayout.at(Vector2(718, 0)).x)
	await _save("5-over-the-boards")
	await _until(func() -> bool: return _slag._rules.drunk == 1)
	await _seconds(0.3)
	await _save("6-it-drinks")
	await _until(func() -> bool: return _slag._rules.drunk == 2)
	await _seconds(0.3)
	await _save("7-clear")
	_stand(Vector2(752, 594), "right")
	await _seconds(1.5)
	_main.dialogue.choose(Slag.QUESTION, Slag.ANSWERS)
	await _seconds(0.3)
	await _save("8-it-asks")
	await _press(KEY_ESCAPE)
	await _talk()

	# It has gone along, and two days have passed.
	var friend := CreatureInstance.new(ContentCatalog.creature(Slag.SPAWN), 4, "Dross")
	_main.session.journal.note_met(Slag.SPAWN, "helped")
	_main.session.add_friend(friend)
	_main.session.world_state.set_fact(SlagWater.BEFRIENDED, true)
	_main.session.world_state.set_fact(SlagWater.LAST_DRINK, 1)
	_slag._snail.leave(0.0)
	_slag._words.be_quiet()
	_slag._trail.clear()
	_slag._wet_ground.queue_redraw()
	_main.session.clock.day = 2
	_main.session.clock.seconds = 20.0
	_stand(VIEW, "up")
	await _seconds(0.3)
	await _save("9-a-day-without-it")
	_main.session.clock.day = 3
	_stand(Vector2(766, 642), "up")
	await _press(KEY_F)
	await _seconds(0.2)
	await _save("10-two-days-without-it")
	await _talk()
	_main.session.journal.note_hour(Slag.SPAWN, "asleep")
	_main.session.journal.note_hour(Slag.SPAWN, "roused")
	_main.session.journal.note_battle([], [friend], BattleState.Kind.WILD, "farms")
	_main.journal.open()
	_main.journal.turn_to(FieldJournal.pages().find(ContentCatalog.creature(Slag.SPAWN)))
	await _seconds(0.4)
	await _save("11-journal")
	_main.journal.hide()
	quit()


func _stand(inside: Vector2, facing: String) -> void:
	_main.world.place_player(FarmsLayout.at(inside))
	_main.world.player.face(facing)


func _talk() -> void:
	for step in 20:
		if not _main.dialogue.visible:
			return
		await _press(KEY_F)


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	for frame in 4:
		await process_frame


func _until(check: Callable) -> void:
	for step in 2400:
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
