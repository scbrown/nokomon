extends SceneTree
## Pictures of the Tarrier from the running game, with a temporary save, into an existing
## folder: the place at each hour, the three evenings and both ends of the story.
##
##     godot --path . --resolution 1280x720 --script res://tests/tools/capture_tarrier.gd -- <folder>

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")
const Tarry := preload("res://src/world/features/tarry.gd")

## Not behind the locomotive, which would be drawn faintly then, and not behind the tree.
const BESIDE_THE_RAILS := Vector2(114, 543)

var _main: Main
var _folder: String
var _saves: DirAccess
var _tarry: WorldFeature


func _initialize() -> void:
	DrawSeldom.start(self)
	call_deferred("_run")


func _run() -> void:
	_folder = DrawSeldom.words()[0]
	_saves = DirAccess.create_temp("nokomon_capture_tarrier")
	await _start("first")
	_at(2, WorldClock.Part.MORNING, 20.0)
	_stand(BESIDE_THE_RAILS, "right")
	await _until(func() -> bool: return _tarry._dog.feet().distance_to(Tarry.ROUND[0]) < 2.0)
	await _save("1-by-day")
	_at(1, WorldClock.Part.EVENING, 40.0)
	_stand(BESIDE_THE_RAILS, "up")
	await _until(func() -> bool: return _tarry._company > 1.0)
	await _save("2-evening-in-the-rain")
	_main.session.world_state.set_fact(Tarry.EVENINGS, 1)
	_main.session.world_state.set_fact(Tarry.LAST_DAY, 1)
	_at(2, WorldClock.Part.EVENING)
	_tarry._company = 0.0
	await _until(func() -> bool: return _tarry._is_done_today())
	await _save("3-second-evening")
	_at(2, WorldClock.Part.NIGHT, 30.0)
	await _until(func() -> bool: return _tarry._rules.state == CreatureBehavior.State.SLEEP)
	await _seconds(4.5)
	await _save("4-night")
	_at(3, WorldClock.Part.MORNING, 20.0)
	_stand(_tarry.porter_place() + Vector2(-6, 48), "up")
	await _seconds(0.3)
	await _press(KEY_F)
	await _press(KEY_F)
	await _press(KEY_F)
	await _save("5-what-the-porter-knows")
	await _talk()

	_at(3, WorldClock.Part.EVENING)
	_stand(Vector2(320, 606), "left")
	await _until(func() -> bool: return _tarry._rules.state == CreatureBehavior.State.WATCH or _tarry._looked_for > 0.5)
	await _save("6-third-evening")
	await _until(func() -> bool: return _tarry._rules.is_along)
	await _lead(Vector2(560, 534))
	await _save("7-it-goes-along")
	await _lead(Vector2(900, 534))
	await _seconds(0.5)
	await _save("8-it-sits-down")
	await _lead(Vector2(1010, 566))
	await _seconds(0.5)
	await _save("9-both-ways-are-open")
	await _lead(Vector2(800, 566))
	await _until(func() -> bool: return _main.dialogue.visible)
	await _press(KEY_F)
	await _save("10-somebody-came-back")
	await _through_everything()
	_stand(BESIDE_THE_RAILS, "up")
	await _seconds(0.3)
	await _save("11-the-coat-is-folded")
	_main.session.journal.note_battle([], [_main.session.party[-1]], BattleState.Kind.WILD, "town")
	_main.journal.open()
	_main.journal.turn_to(FieldJournal.pages().find(ContentCatalog.creature(Tarry.SPAWN)))
	await _seconds(0.4)
	await _save("12-journal")
	_main.free()

	await _start("second", {Tarry.EVENINGS: 2, Tarry.LAST_DAY: 2, Tarry.TOLD: 1, Tarry.STAYS: 1})
	_at(4, WorldClock.Part.MORNING, 10.0)
	_stand(Vector2(560, 552), "right")
	await _until(func() -> bool: return _main.dialogue.visible)
	await _press(KEY_F)
	await _save("13-the-other-end")
	await _through_everything()
	_stand(Tarry.HOME + Vector2(-140, 20), "right")
	await _seconds(3.0)
	await _press(KEY_F)
	await _seconds(0.3)
	await _save("14-a-friend-in-brassleaf")
	await _talk()
	_at(4, WorldClock.Part.NIGHT, 30.0)
	_stand(Tarry.HOME + Vector2(-60, 60), "up")
	await _until(func() -> bool: return _tarry._rules.state == CreatureBehavior.State.SLEEP)
	await _seconds(0.5)
	await _save("15-nobody-waits")
	quit()


func _start(save: String, facts := {}) -> void:
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(_saves.get_current_dir().path_join(save + ".json"))
	# No opening scene.
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	for fact: StringName in facts:
		_main.session.world_state.set_fact(fact, facts[fact])
	root.add_child(_main)
	await _seconds(0.3)
	_main.world._camera.position_smoothing_enabled = false
	_tarry = _main.world.get_node("Tarry")


func _through_everything() -> void:
	while _main.dialogue.visible or not _main.world.player.input_enabled or _tarry._busy:
		await _press(KEY_ENTER if _main.dialogue._entry.visible else KEY_F)


func _stand(place: Vector2, facing: String) -> void:
	_main.world.place_player(place)
	_main.world.player.face(facing)


## Walk there in a straight line, as fast as the player does.
func _lead(goal: Vector2) -> void:
	var player := _main.world.player
	player.face("right" if goal.x > player.position.x else "left")
	while player.position != goal and not _main.dialogue.visible:
		player.position = player.position.move_toward(goal, player.movement_speed / 60.0)
		await physics_frame


func _at(day: int, part: WorldClock.Part, seconds := 5.0) -> void:
	_main.session.clock.day = day
	_main.session.clock.seconds = WorldClock.start_of(part) + seconds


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
