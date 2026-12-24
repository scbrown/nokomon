extends SceneTree
## Plays the lesson at the boulder and moves the three other things, with a temporary save,
## and saves a picture of each stage.
##
##     godot --path . --fixed-fps 60 --script res://tests/tools/capture_moving.gd -- <folder> <part> [frames folder]
##
## The parts are first, lesson, tree, ditch, log, broken, looks and upright, and can run side
## by side. With a second folder it also saves every eighth frame, for a recording. Nothing is
## drawn between the pictures, so that it is quick without a graphics card.

const Boulder := preload("res://src/world/features/boulder.gd")
const DeadTree := preload("res://src/world/features/dead_tree.gd")
const DitchStone := preload("res://src/world/features/ditch_stone.gd")
const NurseLog := preload("res://src/world/features/nurse_log.gd")
const FRAME_EVERY := 8
const WALKS: Array[String] = ["move_left", "move_right", "move_up", "move_down"]
## Where the player leans on the boulder.
const BY_BOULDER := Vector2(1125, 292)

var _folder: String
var _frames := ""
var _records := false
var _frame := 0
var _saves: DirAccess
var _main: Main
var _boulder: WorldFeature


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	if OS.get_cmdline_user_args().size() > 2:
		_frames = OS.get_cmdline_user_args()[2]
	_saves = DirAccess.create_temp("nokomon_capture_moving")
	root.size = Vector2i(1280, 720)
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(_saves.get_current_dir().path_join("save.json"))
	var facts := _main.session.world_state
	# The familiar is named already, so there is no opening scene.
	facts.set_fact(&"familiar_name", "Wick")
	var part := OS.get_cmdline_user_args()[1]
	if part != "first":
		facts.set_fact(Familiar.GLOW_FACT, true)
	if part in ["tree", "ditch", "log", "broken", "looks"]:
		facts.set_fact(Familiar.MOVE_FACT, true)
	facts.set_fact(FarmsLayout.FOUND, true)
	if part in ["log", "broken", "looks"]:
		# No lesson at the burrow in the same picture.
		facts.set_fact(Familiar.BURROW_FACT, true)
	root.add_child(_main)
	_main.world._camera.position_smoothing_enabled = false
	# Nobody runs into the pictures.
	_main.world._wild.set_physics_process(false)
	_boulder = _main.world.get_node("Boulder")
	RenderingServer.render_loop_enabled = false
	physics_frame.connect(_record)
	match part:
		"first":
			await _first()
		"lesson":
			await _lesson()
		"tree":
			await _tree()
		"ditch":
			await _ditch()
		"log":
			await _log(false)
		"broken":
			await _log(true)
		"looks":
			await _looks()
		"upright":
			root.min_size = Vector2i.ZERO
			root.size = Vector2i(390, 800)
			await _upright()
			await _party_upright()
	_saves = null
	quit()


func _first() -> void:
	_at_time(1, 60)
	_stand_at(Vector2(1020, 516), "down")
	await _wait(0.5)
	await _save("1-from-the-first-minutes")
	_stand_at(Vector2(1110, 340), "up")
	await _wait(0.5)
	await _press(KEY_F)
	await _press(KEY_F)
	await _save("2-too-heavy")


func _lesson() -> void:
	_at_time(1, 100)
	_stand_at(Vector2(1125, 420), "up")
	_records = true
	await _wait(1.5)
	await _save("3-somebody-leans-on-it")
	await _go_to(BY_BOULDER)
	# Too early, on purpose.
	await _until(func() -> bool: return _boulder._beat == Boulder.Beat.REST and _boulder._beat_left > 2.0)
	Input.action_press("move_left")
	await _until(func() -> bool: return _boulder._beat == Boulder.Beat.STARTLED)
	Input.action_release("move_left")
	await _wait(1.0)
	await _save("4-the-birds-are-up")
	await _lean_once("5-together")
	await _talk()
	await _lean_until(func() -> bool: return _boulder._wronged > 1.0)
	await _save("6-the-wrong-side")
	await _lean_until(func() -> bool: return _main.dialogue.visible)
	await _press(KEY_F)
	await _talk()
	await _lean_once("7-the-right-side")
	await _talk()
	await _lean_once("8-all-three")
	await _save("9-learned")
	await _talk()
	await _until(func() -> bool: return _boulder._on_way == 2)
	await _save("10-the-way-is-open")
	await _until(func() -> bool: return _boulder._is_home())
	await _go_to(Vector2(1050, 300))
	await _go_to(Vector2(1056, 234))
	await _go_to(Vector2(1044, 246))
	await _until(func() -> bool: return _boulder._sat > 0.8)
	await _save("11-somebody-on-the-hat")
	await _until(func() -> bool: return _main.dialogue.visible)
	await _talk()
	_records = false


## Lean when it leans and let go when it rests.
func _lean_until(reached: Callable) -> void:
	await _until(func() -> bool:
		if reached.call():
			return true
		if _boulder._beat == Boulder.Beat.LEAN:
			Input.action_press("move_left")
		else:
			Input.action_release("move_left")
		return false
	)
	if _main.dialogue.visible:
		Input.action_release("move_left")


func _lean_once(picture: String) -> void:
	var stage: int = _boulder.rolled()
	await _lean_until(func() -> bool: return _boulder.thing.leaned > 1.0)
	await _save(picture)
	await _lean_until(func() -> bool: return _boulder.rolled() > stage)
	Input.action_release("move_left")
	await _until(func() -> bool: return _main.dialogue.visible)
	await _press(KEY_F)


func _tree() -> void:
	_at_time(1, 100)
	var tree := _main.world.get_node("DeadTree")
	_stand_at(Vector2(2145, 918), "right")
	_records = true
	await _wait(1.0)
	await _press(KEY_F)
	await _talk()
	await _wait(0.8)
	await _save("12-the-dead-tree")
	Input.action_press("move_right")
	await _until(func() -> bool: return tree.thing.leaned > 1.2)
	await _save("13-leaning-on-it")
	await _until(func() -> bool: return tree._falling >= 0.0)
	Input.action_release("move_right")
	await _until(func() -> bool: return _main.dialogue.visible)
	await _press(KEY_F)
	await _talk()
	_records = false
	await _go_to(Vector2(2145, 1000))
	await _go_to(Vector2(2310, 975))
	await _wait(1.0)
	await _save("14-light-in-the-hollow")
	_at_time(5, 120)
	_main.session.clock.turned.emit()
	await _wait(0.5)
	await _save("15-four-days-later")
	_at_time(5, 640)
	_main.session.clock.turned.emit()
	await _go_to(Vector2(2100, 975))
	await _wait(1.0)
	await _save("16-the-moon-comes-in")


func _ditch() -> void:
	_at_time(2, 300)
	var ditch := _main.world.get_node("DitchStone")
	_stand_at(FarmsLayout.at(Vector2(690, 736)), "right")
	_records = true
	await _wait(0.8)
	await _save("17-a-stone-in-the-ditch")
	_stand_at(FarmsLayout.at(Vector2(690, 717)), "right")
	await _wait(0.8)
	Input.action_press("move_right")
	await _until(func() -> bool: return ditch.thing.leaned > 1.2)
	await _save("18-out-with-it")
	await _until(func() -> bool: return ditch._rolling >= 0.0)
	Input.action_release("move_right")
	await _until(func() -> bool: return ditch._rolling > 1.9)
	await _save("19-the-water-remembers")
	await _until(func() -> bool: return _main.dialogue.visible)
	await _press(KEY_F)
	await _talk()
	_records = false
	_at_time(2, 400)
	_main.session.clock.turned.emit()
	_stand_at(FarmsLayout.at(Vector2(688, 762)), "right")
	await _wait(1.5)
	await _save("20-frogs-in-the-evening")


func _log(breaks: bool) -> void:
	_at_time(1, 200)
	var fallen := _main.world.get_node("NurseLog")
	_stand_at(Vector2(1185, 690), "up")
	await _wait(0.8)
	if not breaks:
		await _save("21-the-log-on-the-path")
	await _press(KEY_F)
	await _talk_until_choice()
	if not breaks:
		await _save("22-better-left")
	else:
		await _press(KEY_DOWN)
	await _press(KEY_F)
	await _wait(0.5)
	await _talk()
	if not breaks:
		_at_time(4, 200)
		_main.session.clock.turned.emit()
		await _wait(0.5)
		await _save("23-three-days-later")
		return
	await _wait(1.0)
	Input.action_press("move_up")
	await _until(func() -> bool: return fallen.is_moved())
	Input.action_release("move_up")
	await _press(KEY_F)
	await _talk()
	await _wait(0.4)
	await _save("24-only-a-straight-path")


## The party screen and the journal, with everything it can learn.
func _looks() -> void:
	var facts := _main.session.world_state
	for fact: StringName in Familiar.MARKS.values():
		facts.set_fact(fact, true)
	facts.set_fact(NurseLog.FACT, NurseLog.LEFT)
	facts.set_fact(&"pool_snags_cleared", 3)
	var notes := _main.session.journal
	notes.note_seen(Boulder.SPECIES, "forest")
	notes.note_met(Boulder.SPECIES, "leaned")
	notes.note_watched(Boulder.SPECIES)
	notes.note_sheltered(Boulder.SPECIES)
	await _wait(0.5)
	_main.party_screen.open_party()
	await _wait(0.2)
	_main.party_screen._familiar_card.grab_focus()
	(_main.party_screen._skills.get_node("Move") as Button).grab_focus()
	await _save("25-party-screen")
	_main.party_screen.hide()
	for page in FieldJournal.pages().size():
		if FieldJournal.pages()[page].id == Boulder.SPECIES:
			await _show_page(page, "26-journal")
	await _show_page(FieldJournal.pages().size() + 1, "27-journal-decisions")


func _show_page(page: int, picture: String) -> void:
	_main.journal._page = page
	_main.journal.open()
	await _wait(0.3)
	await _save(picture)
	_main.journal.hide()
	_main._update_player_input()


func _upright() -> void:
	_at_time(1, 200)
	_stand_at(BY_BOULDER, "left")
	await _wait(0.5)
	await _until(func() -> bool: return _boulder._beat == Boulder.Beat.LEAN)
	Input.action_press("move_left")
	await _until(func() -> bool: return _boulder.thing.leaned > 0.8)
	await _save("28-upright-together")
	Input.action_release("move_left")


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


## Hold the keys that lead there, for at most four seconds.
func _go_to(place: Vector2) -> void:
	for step in 240:
		var way := place - _main.world.player.position
		for action in WALKS:
			Input.action_release(action)
		if way.length() < 6.0:
			break
		if absf(way.x) > 4.0:
			Input.action_press("move_right" if way.x > 0.0 else "move_left")
		if absf(way.y) > 4.0:
			Input.action_press("move_down" if way.y > 0.0 else "move_up")
		await physics_frame
	for action in WALKS:
		Input.action_release(action)
	await physics_frame


func _talk() -> void:
	while _main.dialogue.visible:
		await _press(KEY_F)
		if _records:
			await _wait(1.0)


func _talk_until_choice() -> void:
	for press in 12:
		if _main.dialogue._options.is_visible_in_tree() and _main.dialogue._options.get_child_count() > 0:
			return
		await _press(KEY_F)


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


## The familiar with everything that it can learn, in an upright window.
func _party_upright() -> void:
	for fact: StringName in Familiar.MARKS.values():
		_main.session.world_state.set_fact(fact, true)
	_main.party_screen.open_party()
	await _wait(0.2)
	_main.party_screen._familiar_card.grab_focus()
	(_main.party_screen._skills.get_node("Move") as Button).pressed.emit()
	await _wait(0.2)
	await _save("29-party-screen-upright")
