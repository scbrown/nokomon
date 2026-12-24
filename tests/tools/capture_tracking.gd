extends SceneTree
## Plays the lesson on the moss, a way that the familiar follows and what lies at its
## end, with a temporary save, and saves a picture of each stage.
##
##     godot --path . --fixed-fps 60 --script res://tests/tools/capture_tracking.gd -- <folder> <part> [frames folder]
##
## The parts are lesson, way, clearing, journal, upright and others, and can run side by side. With a second
## folder it also saves every eighth frame of the way or the clearing, for a recording.
## Nothing is drawn between the pictures, so that it is quick without a graphics card.

const Footprints := preload("res://src/world/features/footprints.gd")
const Shelter := preload("res://src/world/features/shelter.gd")
const FRAME_EVERY := 8
const WALKS: Array[String] = ["move_left", "move_right", "move_up", "move_down"]

var _folder: String
var _frames := ""
var _records := false
var _frame := 0
var _saves: DirAccess
var _main: Main
var _familiar: WorldFeature
var _footprints: WorldFeature
var _tracking: WorldFeature
var _shelter: WorldFeature


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	if OS.get_cmdline_user_args().size() > 2:
		_frames = OS.get_cmdline_user_args()[2]
	_saves = DirAccess.create_temp("nokomon_capture_tracking")
	root.size = Vector2i(1280, 720)
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(_saves.get_current_dir().path_join("save.json"))
	# The familiar is named already, so there is no opening scene.
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	_main.world._camera.position_smoothing_enabled = false
	_familiar = _main.world.get_node("Familiar")
	_footprints = _main.world.get_node("Footprints")
	_tracking = _main.world.get_node("Tracking")
	_shelter = _main.world.get_node("Shelter")
	RenderingServer.render_loop_enabled = false
	physics_frame.connect(_record)

	var part := OS.get_cmdline_user_args()[1]
	if part != "lesson":
		_main.session.world_state.set_fact(Familiar.TRACK_FACT, true)
	match part:
		"lesson":
			await _lesson()
		"way":
			await _way()
		"clearing":
			_main.session.world_state.set_fact(Shelter.OPEN, true)
			_shelter._show_bush()
			_at_time(3, 60)
			_stand_at(Shelter.DOOR + Vector2(0, -20), "down")
			await _wait(0.5)
			await _clearing()
		"journal":
			await _journal()
		"upright":
			root.min_size = Vector2i.ZERO
			root.size = Vector2i(390, 800)
			await _upright()
		"others":
			await _other_tracks()
	_saves = null
	quit()


func _lesson() -> void:
	_at_time(1, 100)
	_stand_at(Footprints.MOSS.position + Vector2(66, -20), "down")
	await _walk("move_down", 0.75)
	await _save("0-steps-in-the-moss")
	await _until(func() -> bool: return _footprints._tended == 1 and _footprints._tending > 0.1)
	await _save("1-somebody-reads-them")
	await _until(func() -> bool: return _footprints._steps.is_empty() or _footprints._tended >= _footprints._steps.size() - 1)
	await _save("2-reading-along")
	await _until(func() -> bool: return _main.dialogue.visible)
	await _press(KEY_F)
	await _save("3-learned")
	await _talk()


func _way() -> void:
	_at_time(3, 6)
	_stand_at(Vector2(1836, 800), "up")
	await _walk("move_up", 0.2)
	await _wait(0.4)
	await _save("4-prints-in-the-morning")
	_records = true
	await _until(func() -> bool: return _tracking.is_following())
	await _wait(0.3)
	await _save("5-nose-down")
	await _until(func() -> bool: return _tracking._waits)
	await _wait(0.4)
	await _save("6-it-waits")
	var has_picture := false
	while _tracking.is_following():
		_go_towards(_familiar.companion.position, 75.0)
		await physics_frame
		if not has_picture and _familiar.companion.position.x < 1700:
			has_picture = true
			await _save("7-along-the-path")
	_go_towards(_main.world.player.position, 0.0)
	await _wait(0.4)
	await _save("8-a-way-through")
	await _wait(1.0)
	await _talk()
	await _wait(0.5)


func _clearing() -> void:
	_records = true
	await _save("9-the-gap")
	await _walk("move_down", 0.5)
	await _until(func() -> bool: return _shelter._is_inside)
	await _wait(0.4)
	await _save("10-behind-the-leaves")
	await _wait(1.0)
	await _talk()
	await _walk("move_down", 0.75)
	await _save("11-an-ear-moves")
	await _wait(1.5)
	await _until(func() -> bool: return _shelter._watched > 6.0)
	await _save("12-somebody-small")
	await _until(func() -> bool: return _main.dialogue.visible)
	await _save("13-asleep")
	await _wait(1.0)
	await _talk()
	_records = false
	_main.session.clock.seconds = 470.0
	await _wait(0.5)
	await _save("14-in-the-evening")
	_main.session.clock.seconds = 250.0
	await _walk("move_left", 0.7)
	await _walk("move_right", 0.7)
	await _wait(0.4)
	await _save("15-too-loud")


## The two pages at their fullest.
func _journal() -> void:
	var notes := _main.session.journal
	for species: StringName in [Shelter.SPECIES, Footprints.SPECIES]:
		notes.note_seen(species, "shelter" if species == Shelter.SPECIES else "forest")
		notes.note_met(species, "asleep" if species == Shelter.SPECIES else "reached")
		notes.note_watched(species)
		notes.note_hour(species, "night" if species == Shelter.SPECIES else "asleep")
		_main.session.world_state.set_fact(FieldJournal.BATTLED + species, true)
	notes.note_sheltered(Shelter.SPECIES)
	for page in FieldJournal.pages().size():
		if FieldJournal.pages()[page].id in [Shelter.SPECIES, Footprints.SPECIES]:
			_main.journal._page = page
			_main.journal.open()
			await _wait(0.3)
			await _save("16-journal-%s" % FieldJournal.pages()[page].id)


## The longest words and pages in a window that is higher than wide.
func _upright() -> void:
	await _journal()
	_main.journal.hide()
	_main._update_player_input()
	_main.session.world_state.set_fact(Shelter.OPEN, true)
	_shelter._show_bush()
	_at_time(3, 60)
	_stand_at(Shelter.DOOR + Vector2(0, -20), "down")
	await _wait(0.5)
	await _save("20-upright-gap")
	await _walk("move_down", 0.5)
	await _until(func() -> bool: return _shelter._is_inside)
	await _wait(0.5)
	await _save("22-upright-asleep")
	await _walk("move_down", 0.4)
	await _walk("move_left", 0.7)
	await _walk("move_right", 0.7)
	await _wait(0.3)
	await _save("21-upright-too-loud")


## Those of the others, in the forest and in the rain.
func _other_tracks() -> void:
	_at_time(1, 100)
	_stand_at(Vector2(1420, 520), "up")
	await _wait(12.0)
	await _save("17-others-walk-too")
	_at_time(1, 480)
	# It does not come out where somebody stands.
	_stand_at(Vector2(1000, 500), "up")
	await _wait(15.0)
	_stand_at(Vector2(1520, 890), "right")
	await _wait(1.0)
	await _save("18-water-in-the-prints")
	_main.session.clock.seconds = 565.0
	await _wait(0.6)
	_main.party_screen.open_party()
	await _wait(0.2)
	_main.party_screen._familiar_card.grab_focus()
	await _save("19-party-screen")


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
	for frame in 1800:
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
