extends SceneTree
## Plays the lesson on the railway bank and the three gaps, with a temporary save, and saves
## a picture of each stage.
##
##     godot --path . --fixed-fps 60 --script res://tests/tools/capture_gliding.gd -- <folder> <part> [frames folder]
##
## The parts are before, lesson, bank, sand, cleft, looks and upright, and can run side by
## side. With a second folder it also saves every fourth frame of a crossing, for a recording.
## Nothing is drawn between the pictures, so that it is quick without a graphics card.

const Lesson := preload("res://src/world/features/air_lesson.gd")
const FRAME_EVERY := 4
const SPECIES := &"galewit"
const DAY := 60.0
const EVENING := 420.0

var _folder: String
var _frames := ""
var _records := false
var _frame := 0
var _saves: DirAccess
var _main: Main
var _familiar: WorldFeature
var _lesson: WorldFeature


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	var part := OS.get_cmdline_user_args()[1]
	if OS.get_cmdline_user_args().size() > 2:
		_frames = OS.get_cmdline_user_args()[2]
	_saves = DirAccess.create_temp("nokomon_capture_gliding")
	root.size = Vector2i(1280, 720)
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(_saves.get_current_dir().path_join("save.json"))
	var facts := _main.session.world_state
	# The familiar is named already, so there is no opening scene.
	facts.set_fact(&"familiar_name", "Wick")
	for fact: StringName in [FarmsLayout.FOUND, Familiar.GLOW_FACT]:
		facts.set_fact(fact, true)
	if part not in ["before", "lesson"]:
		facts.set_fact(Familiar.GLIDE_FACT, true)
	root.add_child(_main)
	_main.world._camera.position_smoothing_enabled = false
	_familiar = _main.world.get_node("Familiar")
	_lesson = _main.world.get_node("AirLesson")
	RenderingServer.render_loop_enabled = false
	physics_frame.connect(_record)
	match part:
		"before":
			await _before()
		"lesson":
			await _teach()
		"bank":
			await _bank()
		"sand":
			await _sand()
		"cleft":
			await _cleft()
		"looks":
			await _looks()
		"upright":
			root.min_size = Vector2i.ZERO
			root.size = Vector2i(390, 800)
			await _upright()
	_saves = null
	quit()


## The three gaps for somebody whose familiar has not learned it yet.
func _before() -> void:
	for gap: Array in [["BankGap", DAY, "1-bank-without"], ["SandGap", DAY, "2-pit-without"], ["CleftGap", EVENING, "3-cleft-without"]]:
		_at_time(gap[1])
		_stand_at(_gap(gap[0]).stands[0], "right")
		await _wait(1.0)
		await _press(KEY_F)
		await _wait(0.4)
		await _save(gap[2])
		await _talk()


func _teach() -> void:
	_at_time(DAY)
	_stand_at(FarmsLayout.at(Vector2(352, 476)), "up")
	await _until(func() -> bool: return _lesson._stage == Lesson.Stage.READY and _lesson._words.visible)
	await _until(func() -> bool: return fposmod(_lesson._seconds, RisingAir.EVERY) < 0.5)
	await _wait(0.4)
	await _save("4-the-birds-wait")
	await _press(KEY_F)
	await _wait(0.8)
	await _save("5-too-early")
	for jump in Lesson.GOOD_JUMPS:
		await _until(func() -> bool:
			var now := fposmod(_lesson._seconds, RisingAir.EVERY)
			return _lesson._stage == Lesson.Stage.READY and now > RisingAir.BOWS + 0.5 and now < RisingAir.BOWS + 0.7
		)
		if jump == 0:
			await _save("6-the-grass-bows")
		await _press(KEY_F)
		await _wait(0.8)
		if jump == 2:
			await _save("7-it-carries")
	await _until(func() -> bool: return _main.dialogue.visible)
	await _press(KEY_F)
	await _save("8-learned")
	await _talk()
	await _wait(1.3)
	await _save("9-they-fly-off")


func _bank() -> void:
	_at_time(DAY)
	var gap := _gap("BankGap")
	_stand_at(gap.stands[0] + Vector2(-20, -10), "right")
	await _wait(0.8)
	await _save("10-bank-with")
	_records = true
	await _wait(0.4)
	await _press(KEY_F)
	await _halfway(gap)
	await _save("11-bank-the-line-goes-over")
	await _until(func() -> bool: return gap._stage == GapFeature.Stage.CROSSING and gap._way > 0.5)
	await _save("12-bank-on-the-line")
	await _until(func() -> bool: return gap.is_ready())
	await _wait(0.4)
	_records = false
	await _save("13-bank-over")
	await _talk()


func _sand() -> void:
	_at_time(DAY)
	var gap := _gap("SandGap")
	_stand_at(gap.stands[0], "right")
	await _wait(0.8)
	await _save("14-pit-with")
	_records = true
	await _press(KEY_F)
	await _halfway(gap)
	await _save("15-pit-the-line-goes-over")
	await _until(func() -> bool: return gap._stage == GapFeature.Stage.CROSSING and gap._way > 0.5)
	await _save("16-pit-on-the-line")
	await _until(func() -> bool: return gap.is_ready())
	await _wait(0.2)
	_records = false
	await _talk()
	await _until(func() -> bool: return gap._birds._birds[0].z_index > 0)
	await _wait(1.0)
	await _save("17-the-shelf")
	Input.action_press("move_down")
	await _until(func() -> bool: return gap._stage == GapFeature.Stage.DROPPING and gap._way > 0.5)
	await _save("18-down-the-sand")
	Input.action_release("move_down")


func _cleft() -> void:
	_at_time(DAY)
	var gap := _gap("CleftGap")
	_stand_at(gap.stands[0], "right")
	await _wait(1.5)
	await _save("19-cleft-by-day")
	await _press(KEY_F)
	await _until(func() -> bool: return gap._stage == GapFeature.Stage.TURNING_BACK and gap._way > 0.4)
	await _save("20-cleft-the-air-goes-down")
	await _until(func() -> bool: return gap.is_ready())
	await _wait(0.3)
	await _save("21-cleft-where-it-stood")
	# The path into the Hollow, where nobody looks for a cleft.
	_at_time(EVENING)
	_stand_at(Vector2(2160, 510), "right")
	await _wait(7.0)
	await _save("22-cleft-in-the-evening-from-the-path")
	_stand_at(gap.stands[0], "right")
	await _wait(1.0)
	await _save("23-cleft-in-the-evening")
	_records = true
	await _press(KEY_F)
	await _halfway(gap)
	await _save("24-cleft-the-line-goes-over")
	await _until(func() -> bool: return gap._stage == GapFeature.Stage.CROSSING and gap._way > 0.5)
	await _save("25-cleft-on-the-line")
	await _until(func() -> bool: return gap.is_ready())
	_records = false
	await _talk()
	_stand_at(Vector2(2463, 102), "up")
	await _wait(0.6)
	await _press(KEY_F)
	await _press(KEY_F)
	await _save("26-the-valley-from-above")


## The party screen and the journal, with everything it can learn.
func _looks() -> void:
	for fact: StringName in Familiar.MARKS.values():
		_main.session.world_state.set_fact(fact, true)
	var notes := _main.session.journal
	notes.note_seen(SPECIES, "farms")
	notes.note_met(SPECIES, "taught")
	notes.note_watched(SPECIES)
	notes.note_hour(SPECIES, "soars")
	await _wait(0.5)
	_main.party_screen.open_party()
	await _wait(0.2)
	_main.party_screen._familiar_card.grab_focus()
	await _save("27-party-screen")
	_main.party_screen.hide()
	for page in FieldJournal.pages().size():
		if FieldJournal.pages()[page].id == SPECIES:
			_main.journal._page = page
			_main.journal.open()
			await _wait(0.3)
			await _save("28-journal")


func _upright() -> void:
	_at_time(DAY)
	_main.session.world_state.set_fact(Familiar.GLIDE_FACT, false)
	_stand_at(FarmsLayout.at(Vector2(352, 476)), "up")
	await _until(func() -> bool: return _lesson._stage == Lesson.Stage.READY and _lesson._words.visible)
	await _wait(0.3)
	await _save("29-upright-the-lesson")
	_main.session.world_state.set_fact(Familiar.GLIDE_FACT, true)
	for part: Array in [["BankGap", DAY, "30-upright-bank"], ["SandGap", DAY, "31-upright-pit"], ["CleftGap", EVENING, "32-upright-cleft"]]:
		var gap := _gap(part[0])
		_at_time(part[1])
		_stand_at(gap.stands[0], "right")
		await _wait(0.6)
		await _press(KEY_F)
		await _until(func() -> bool: return gap._stage == GapFeature.Stage.CROSSING and gap._way > 0.4)
		await _save(part[2])
		await _until(func() -> bool: return gap.is_ready())
		await _talk()


func _halfway(gap: GapFeature) -> void:
	await _until(func() -> bool: return gap._stage == GapFeature.Stage.FLYING and gap._way > 0.45)


func _gap(id: String) -> GapFeature:
	return _main.world.get_node(id)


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


## On the first day, on which it does not rain at these hours.
func _at_time(seconds: float) -> void:
	_main.session.clock.day = 2 if seconds > 360.0 else 1
	_main.session.clock.seconds = seconds


func _stand_at(place: Vector2, facing: String) -> void:
	_main.world.place_player(place)
	_main.world.player.face(facing)


func _talk() -> void:
	while _main.dialogue.visible:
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
