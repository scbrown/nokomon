extends SceneTree
## Tests give the same answer on a busy computer: a slow frame carries one step of
## the game like any other, and every test that lets the game run asks for that. So
## they can also run side by side: each has a user folder of its own.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const STEP := 1.0 / 60.0
## Far longer than a step.
const SLOW_MSEC := 50
## A test that has one of these lets the game run.
const WAITS: Array[String] = ["await process_frame", "await physics_frame", "await create_timer"]
const ASKS := "if SteadyClock.start_again(self):"

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_test_everybody_asks()
	_test_own_folder()
	await _test_slow_frames()
	print("steady clock: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_everybody_asks() -> void:
	var asking := 0
	for file_name in DirAccess.get_files_at("res://tests"):
		if not file_name.begins_with("test_") or not file_name.ends_with(".gd"):
			continue
		var code := FileAccess.get_file_as_string("res://tests/" + file_name)
		# What a test takes over from another file, that one may ask.
		var base := code.get_slice("\n", 0)
		if base.begins_with("extends \"res://tests/"):
			code += FileAccess.get_file_as_string(base.get_slice("\"", 1))
		if not WAITS.any(func(wait: String) -> bool: return code.contains(wait)):
			continue
		asking += 1
		_expect(code.contains(ASKS), "%s lets the game run, so it needs the steady clock" % file_name)
	_expect(asking > 20, "the tests are found: %d" % asking)


func _test_own_folder() -> void:
	var folder := OS.get_user_data_dir()
	_expect("/nokomon_user_" in folder, "the user folder is this test's own: " + folder)
	_expect(DirAccess.dir_exists_absolute(folder), "it is there")
	for file: String in ["save.json", "live.cfg", "sound.json", "screen.json"]:
		_expect(not FileAccess.file_exists("user://" + file), "no %s of the player or of another test" % file)
	_expect(FileAccess.open("user://own.txt", FileAccess.WRITE) != null, "a test can write there")


func _test_slow_frames() -> void:
	var steps := [0]
	physics_frame.connect(func() -> void: steps[0] += 1)
	await process_frame
	for slow: bool in [false, true, true, false, true]:
		var before: int = steps[0]
		if slow:
			OS.delay_msec(SLOW_MSEC)
		await process_frame
		_expect(steps[0] - before == 1, "%d steps in a frame" % (steps[0] - before))
		_expect(is_equal_approx(root.get_process_delta_time(), STEP), "a frame lasts %f s" % root.get_process_delta_time())


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
