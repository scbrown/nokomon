extends SceneTree
## Plays the lesson at the ice pond, the way across and what lies there, with a temporary
## save, and saves a picture of each stage.
##
##     godot --path . --fixed-fps 60 --script res://tests/tools/capture_swimming.gd -- <folder> <part> [frames folder]
##
## The parts are lesson, across, evening, rain, looks and upright, and can run side by side.
## With a second folder it also saves every eighth frame of the lesson or the way across, for
## a recording. Nothing is drawn between the pictures, so that it is quick without a
## graphics card.

const Pond := preload("res://src/world/features/pond.gd")
const FRAME_EVERY := 8
const WALKS: Array[String] = ["move_left", "move_right", "move_up", "move_down"]

var _folder: String
var _frames := ""
var _records := false
var _frame := 0
var _saves: DirAccess
var _main: Main
var _familiar: WorldFeature
var _pond: WorldFeature


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	if OS.get_cmdline_user_args().size() > 2:
		_frames = OS.get_cmdline_user_args()[2]
	_saves = DirAccess.create_temp("nokomon_capture_swimming")
	root.size = Vector2i(1280, 720)
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(_saves.get_current_dir().path_join("save.json"))
	var facts := _main.session.world_state
	# The familiar is named already, so there is no opening scene.
	facts.set_fact(&"familiar_name", "Wick")
	var part := OS.get_cmdline_user_args()[1]
	if part != "lesson":
		for fact: StringName in [Pond.FOUND, Familiar.SWIM_FACT]:
			facts.set_fact(fact, true)
	if part in ["evening", "rain"]:
		for fact: StringName in [Pond.LINE_ACROSS, Pond.STONE_READ, Familiar.GLOW_FACT]:
			facts.set_fact(fact, true)
	root.add_child(_main)
	_main.world._camera.position_smoothing_enabled = false
	_familiar = _main.world.get_node("Familiar")
	_pond = _main.world.get_node("Pond")
	RenderingServer.render_loop_enabled = false
	physics_frame.connect(_record)
	match part:
		"lesson":
			await _lesson()
		"across":
			await _across()
		"evening":
			await _evening()
		"rain":
			await _rain()
		"looks":
			await _looks()
		"upright":
			root.min_size = Vector2i.ZERO
			root.size = Vector2i(390, 800)
			await _upright()
	_saves = null
	quit()


func _lesson() -> void:
	_at_time(1, 100)
	_stand_at(Pond.SIGN + Vector2(42, -36), "down")
	await _wait(0.5)
	await _save("0-the-track-out-of-town")
	await _go_in()
	await _save("1-the-ice-pond")
	await _talk()
	await _walk("move_down", 1.4)
	await _save("2-nobody-over-there")
	_records = true
	await _until(func() -> bool: return _pond._still > 2.6)
	await _save("3-the-reeds-have-eyes")
	await _until(func() -> bool: return _pond._lesson == Pond.Lesson.CARRYING)
	await _wait(1.0)
	await _save("4-room-on-its-head")
	await _until(func() -> bool: return _pond._lesson == Pond.Lesson.PADDLING)
	await _wait(0.9)
	await _save("5-it-paddles")
	await _until(func() -> bool: return _pond._lesson == Pond.Lesson.SWIMMING_BACK)
	await _wait(0.5)
	await _until(func() -> bool: return _main.dialogue.visible)
	await _press(KEY_F)
	await _save("6-learned")
	await _talk()
	await _wait(1.0)


func _across() -> void:
	_at_time(1, 200)
	await _go_in()
	await _walk("move_down", 1.4)
	await _wait(0.4)
	_records = true
	await _press(KEY_F)
	await _wait(1.9)
	await _save("7-the-line-goes-over")
	await _until(func() -> bool: return _pond._pond.is_line_fast)
	await _wait(0.6)
	await _save("8-around-the-post")
	Input.action_press("move_down")
	await _until(func() -> bool: return _pond._pond.raft > 45.0)
	await _save("9-pulling-over")
	await _until(func() -> bool: return _pond._pond.raft == PondInside.WAY_ACROSS)
	await _wait(0.7)
	Input.action_release("move_down")
	await _walk("move_right", 0.9)
	await _walk("move_up", 0.3)
	await _wait(0.6)
	await _save("10-the-stone-in-the-water")
	await _press(KEY_F)
	await _press(KEY_F)
	await _save("11-who-took-them-over")
	await _talk()
	await _walk("move_left", 2.0)
	await _wait(0.6)
	await _save("12-where-they-waited")
	await _walk("move_right", 0.9)
	Input.action_press("move_up")
	await _until(func() -> bool: return _pond._pond.raft < 45.0)
	await _save("13-it-swims-beside")
	await _until(func() -> bool: return _pond._pond.raft == 0.0)
	Input.action_release("move_up")
	await _wait(1.0)


func _evening() -> void:
	_at_time(3, 100)
	await _go_in()
	await _walk("move_down", 1.0)
	Input.action_press("move_down")
	await _until(func() -> bool: return _pond._pond.raft == PondInside.WAY_ACROSS)
	await _wait(0.6)
	Input.action_release("move_down")
	_at_time(3, WorldClock.start_of(WorldClock.Part.EVENING) + 5)
	_records = true
	await _until(func() -> bool: return _pond._ferried > 78.0)
	await _save("14-in-the-evening")
	await _until(func() -> bool: return _main.dialogue.visible)
	await _talk()
	_records = false
	_at_time(3, 700)
	await _wait(4.0)
	await _save("15-at-night")


func _rain() -> void:
	_at_time(2, 110)
	await _go_in()
	await _walk("move_down", 1.0)
	Input.action_press("move_down")
	await _until(func() -> bool: return _pond._pond.raft == PondInside.WAY_ACROSS)
	await _wait(0.6)
	Input.action_release("move_down")
	await _walk("move_left", 0.5)
	await _wait(0.8)
	await _save("16-rain-in-the-hollows")


## The party screen and the journal, with everything it can learn.
func _looks() -> void:
	for fact: StringName in Familiar.MARKS.values():
		_main.session.world_state.set_fact(fact, true)
	var notes := _main.session.journal
	notes.note_seen(Pond.SPECIES, "pond")
	notes.note_met(Pond.SPECIES, "ferried")
	notes.note_watched(Pond.SPECIES)
	notes.note_hour(Pond.SPECIES, "ferries")
	await _wait(0.5)
	_main.party_screen.open_party()
	await _wait(0.2)
	_main.party_screen._familiar_card.grab_focus()
	await _save("17-party-screen")
	_main.party_screen.hide()
	await _show_page("18-journal")


func _show_page(picture: String) -> void:
	for page in FieldJournal.pages().size():
		if FieldJournal.pages()[page].id == Pond.SPECIES:
			_main.journal._page = page
			_main.journal.open()
			await _wait(0.3)
			await _save(picture)
	_main.journal.hide()
	_main._update_player_input()


func _upright() -> void:
	_at_time(1, 200)
	await _go_in()
	await _walk("move_down", 1.4)
	await _wait(0.4)
	await _press(KEY_F)
	await _wait(1.9)
	await _save("19-upright-the-line")
	await _until(func() -> bool: return _pond._pond.is_line_fast)
	Input.action_press("move_down")
	await _until(func() -> bool: return _pond._pond.raft == PondInside.WAY_ACROSS)
	await _wait(0.7)
	Input.action_release("move_down")
	await _walk("move_right", 0.9)
	await _walk("move_up", 0.3)
	await _press(KEY_F)
	await _press(KEY_F)
	await _save("20-upright-the-stone")
	await _talk()
	_at_time(1, 420)
	await _until(func() -> bool: return _pond._ferried > 60.0)
	await _save("21-upright-evening")


func _go_in() -> void:
	_stand_at(PondInside.DOOR, "down")
	Input.action_press("move_down")
	await _until(func() -> bool: return _pond._is_inside)
	Input.action_release("move_down")
	await _wait(0.5)


func _record() -> void:
	if _frames.is_empty() or not _records:
		return
	_frame += 1
	# The picture of this step is there at the beginning of the next.
	RenderingServer.render_loop_enabled = _frame % FRAME_EVERY == FRAME_EVERY - 1
	if _frame % FRAME_EVERY == 0:
		var picture := root.get_texture().get_image()
		picture.resize(640, 360, Image.INTERPOLATE_NEAREST)
		picture.save_png(_frames.path_join("%04d.png" % (_frame / FRAME_EVERY)))


func _at_time(day: int, seconds: float) -> void:
	_main.session.clock.day = day
	_main.session.clock.seconds = seconds


func _stand_at(place: Vector2, facing: String) -> void:
	_main.world.place_player(place)
	_main.world.player.face(facing)


## Hold the keys that lead there, or none within `near`.
func _go_towards(place: Vector2, near: float) -> void:
	var way := place - _main.world.player.position
	for action in WALKS:
		Input.action_release(action)
	if way.length() <= near:
		return
	if absf(way.x) > 5.0:
		Input.action_press("move_right" if way.x > 0.0 else "move_left")
	if absf(way.y) > 5.0:
		Input.action_press("move_down" if way.y > 0.0 else "move_up")


func _walk(action: String, seconds: float) -> void:
	Input.action_press(action)
	await _wait(seconds)
	Input.action_release(action)
	await physics_frame


func _talk() -> void:
	while _main.dialogue.visible:
		await _press(KEY_F)
		if _records:
			await _wait(1.0)


func _until(reached: Callable) -> void:
	for frame in 3600:
		if reached.call():
			return
		await physics_frame
	push_error("this never came: %s" % reached)
	quit(1)


func _wait(seconds: float) -> void:
	for frame in int(seconds * 60):
		await physics_frame


func _save(picture: String) -> void:
	await process_frame
	RenderingServer.render_loop_enabled = true
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(picture + ".png"))
	RenderingServer.render_loop_enabled = false


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame
	await process_frame
