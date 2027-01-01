extends SceneTree
## "Something is wrong" as the player sees it: the small button after a touch, the window over
## the world and over a battle, wide and upright, the entry in the pause menu, and the picture
## that the report took at the press. Uses no save file.
##
##     godot --path . --script res://tests/tools/capture_bug_report.gd -- design/verification/bug-report

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(390, 844), Vector2i(844, 390)]
const BLOCKED_REPLY := "These words cannot be kept: they seem to name a person. Nothing was written down. You can send the report again without your words; it helps all the same."

var _folder: String
var _main: Main
var _temporary: DirAccess


func _initialize() -> void:
	DrawSeldom.start(self)
	call_deferred("_run")


func _run() -> void:
	_folder = DrawSeldom.words()[0]
	DirAccess.make_dir_recursive_absolute(_folder)
	root.min_size = Vector2i.ZERO
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	# A save of its own, so that the pause menu is as in a game.
	_temporary = DirAccess.create_temp("nokomon_capture_bug_report")
	_main.save_store = SaveStore.new(_temporary.get_current_dir().path_join("save.json"))
	root.add_child(_main)
	_main.world._camera.position_smoothing_enabled = false
	_main.world.place_player(Vector2(1400, 610))
	await create_timer(0.4).timeout
	for size in SIZES:
		root.size = size
		await create_timer(0.3).timeout
		var name := "%dx%d" % [size.x, size.y]
		await _touch(root.get_final_transform() * (root.get_visible_rect().size / 2.0 + Vector2(0, 120)))
		await create_timer(0.2).timeout
		await _save("touch-button-" + name)
		RenderingServer.force_draw(false)
		await _press(KEY_F8)
		await _save("report-in-world-" + name)
		_keep_taken_picture("taken-at-the-press-" + name)
		await _press(KEY_ESCAPE)
	root.size = SIZES[0]
	await create_timer(0.3).timeout
	await _press(KEY_ESCAPE)
	await _save("pause-menu-1280x720")
	await _press(KEY_ESCAPE)
	root.size = SIZES[1]
	await create_timer(0.3).timeout
	await _press(KEY_ESCAPE)
	await _save("pause-menu-390x844")
	await _press(KEY_ESCAPE)
	await _capture_blocked()
	root.size = SIZES[0]
	await create_timer(0.3).timeout
	Engine.time_scale = 4.0
	_main.world.start_encounter(_main.world.creature_named("Cindervole"))
	var battle := _main.battle
	while battle.menu.get_child_count() == 0:
		await process_frame
	for press in 2:
		await _press(KEY_ENTER)
	# Its words go by now, and the battle takes no press. A tool draws only when it asks;
	# the game draws every frame, so that the report finds this picture.
	await create_timer(0.1).timeout
	RenderingServer.force_draw(false)
	await _press(KEY_F8)
	Engine.time_scale = 1.0
	await _save("report-in-battle-1280x720")
	_keep_taken_picture("taken-in-battle-1280x720")
	await _press(KEY_ESCAPE)
	_main.free()
	_temporary = null
	quit()


## A page that kept nothing and says why: its reply, whole, with Send without the Words. No
## request leaves; the answer is the test's own.
func _capture_blocked() -> void:
	var sending := BugReporter.current.sending
	sending.address = "https://play.example.org/reports"
	sending.post = func(_url: String, _text: String) -> Dictionary:
		return {"status": 200, "body": JSON.stringify({"status": "blocked", "reply": BLOCKED_REPLY})}
	for size in SIZES:
		root.size = size
		await create_timer(0.3).timeout
		await _press(KEY_F8)
		BugReporter.current.form.send_button.pressed.emit()
		await create_timer(0.3).timeout
		await _save("blocked-%dx%d" % [size.x, size.y])
		await _press(KEY_ESCAPE)
	sending.address = ""


func _keep_taken_picture(name: String) -> void:
	var report: Dictionary = JSON.parse_string(BugReporter.current.report_text(""))
	var picture := ReportFormat.picture_of(report)
	if picture == null:
		push_error("The report took no picture")
		return
	DrawSeldom.keep(self, picture, _folder.path_join(name + ".png"))


func _save(name: String) -> void:
	await DrawSeldom.save(self, _folder.path_join(name + ".png"))


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	for frame in 4:
		await process_frame


func _touch(at: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = at
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	for frame in 4:
		await process_frame
