extends "res://tests/fixtures/old_saves/old_save_test.gd"
## What the familiar could not learn yet when a game was saved, it learns when that game goes
## on, also where the player has long done what the lesson is about: the light is learned, a
## Galewit has joined, and Antlermoth is calm. tests/fixtures/old_saves/README.md says where the
## saves come from.

const Boulder := preload("res://src/world/features/boulder.gd")
const AirLesson := preload("res://src/world/features/air_lesson.gd")

const DAY := 100.0
const BY_BOULDER := Vector2(1125, 292)
const BY_GUARDIAN := Vector2(2436, 440)


func _more() -> void:
	await _open("37f21e93/water_decided")
	await _move_things()
	await _show_spirits()
	await _listen()
	_everything_is_kept([Familiar.GLOW_FACT, Familiar.MOVE_FACT, Familiar.REVEAL_FACT, Familiar.LISTEN_FACT])
	_main.free()
	await _open("ef2a50cc/farms_done")
	_expect(_main.session.journal.has_befriended(&"galewit"), "a Galewit has joined before")
	await _glide()
	_everything_is_kept([Familiar.GLIDE_FACT])
	_main.free()
	_expect(_complaints.said.is_empty(), "nothing is wrong in the output: %s" % [_complaints.said])


func _open(save: String) -> void:
	_name = save
	DirAccess.copy_absolute(FOLDER + save + ".json", _path)
	await _start()
	# Nobody is met on the way: wild creatures have tests of their own.
	_main.world._wild.set_physics_process(false)
	_main.session.clock.seconds = DAY


func _everything_is_kept(facts: Array[StringName]) -> void:
	var saved := SaveStore.new(_path).load_save()
	for fact in facts:
		_expect(saved.world.get_fact(fact) == true, "%s is in the save" % fact)


## With the Mossbarrow, whenever it leans, and beside the boulder wherever that has come to.
func _move_things() -> void:
	var boulder := _main.world.get_node("Boulder")
	for time in Boulder.GONE.size() - 1:
		_main.world.place_player(BY_BOULDER + Vector2(Boulder.GONE[time], 0))
		await _until(func() -> bool:
			if _main.dialogue.visible or boulder._beat != Boulder.Beat.LEAN:
				Input.action_release("move_left")
			else:
				Input.action_press("move_left")
			return boulder.rolled() > time
		, 40.0)
		Input.action_release("move_left")
		await _finish_talk()
	_expect(_main.session.familiar.moves_things(), "the familiar learns to move things")


func _show_spirits() -> void:
	_main.world.player.position = FenInside.at(Vector2(268, 418))
	await _until(func() -> bool: return _main.session.familiar.shows_spirits(), 60.0)
	_expect(_main.session.familiar.shows_spirits(), "it learns to show who was here")
	await _finish_talk()


## Still in its turn, and a step in one's own.
func _listen() -> void:
	var lesson: ListeningLesson = _main.world.get_node("Listening")._lesson
	_main.world.place_player(BY_GUARDIAN)
	await _until(func() -> bool:
		if lesson.turn == ListeningLesson.Turn.YOURS and not lesson._has_stepped:
			Input.action_press("move_down")
		else:
			Input.action_release("move_down")
		return _main.session.familiar.listens()
	, 60.0)
	Input.action_release("move_down")
	_expect(_main.session.familiar.listens(), "it learns to listen")
	await _finish_talk()


## After two falls it waits for the wind by itself, so any moment is right.
func _glide() -> void:
	var lesson := _main.world.get_node("AirLesson")
	_main.world.place_player(FarmsLayout.at(Vector2(352, 474)))
	await _until(func() -> bool:
		if lesson._stage == AirLesson.Stage.READY and not lesson._waits:
			_send(KEY_F, true)
			_send(KEY_F, false)
		return _main.session.familiar.glides()
	, 90.0)
	_expect(_main.session.familiar.glides(), "it learns to glide")
	await _finish_talk()


## Whatever is said on the way is read.
func _until(is_done: Callable, seconds: float) -> void:
	for frame in roundi(seconds * 60.0):
		if is_done.call():
			return
		if _main.dialogue.visible and frame % 10 == 0:
			_send(KEY_F, true)
			_send(KEY_F, false)
		await physics_frame


func _finish_talk() -> void:
	await _until(func() -> bool: return _main.dialogue.visible, 3.0)
	await _until(func() -> bool: return not _main.dialogue.visible, 30.0)
	_expect(not _main.dialogue.visible, "the talk comes to an end")


func _send(key: Key, is_down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = is_down
	Input.parse_input_event(event)
