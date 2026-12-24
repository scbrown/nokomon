extends SceneTree
## Words over the world that lay on each other, a box that covered those who talk, and words
## that said what was not to be seen: the dog and the vole, the south of the world, the pond,
## the end of the gliding lesson and the boulder. Needs a display:
##
##     godot --path . --fixed-fps 60 --script res://tests/tools/capture_words_apart.gd -- <folder> [part ...]
##
## The parts are words, south, pond, glide and boulder. It asks only for what the game had
## before too, so it also makes the pictures from before.

const Tarry := preload("res://src/world/features/tarry.gd")
const Pond := preload("res://src/world/features/pond.gd")
const Lesson := preload("res://src/world/features/air_lesson.gd")
const Milliner := preload("res://src/world/features/milliner.gd")
const WIDE := Vector2i(1280, 720)
const PHONE := Vector2i(390, 844)
const FLAT_PHONE := Vector2i(844, 390)

var _folder := ""
var _main: Main


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var parts := Array(OS.get_cmdline_user_args())
	_folder = parts.pop_front()
	root.min_size = Vector2i.ZERO
	for part: String in ["words", "south", "pond", "glide", "boulder"]:
		if not parts.is_empty() and not part in parts:
			continue
		_main = load("res://src/main/main.tscn").instantiate()
		_main.session.world_state.set_fact(&"familiar_name", "Pip")
		_main.session.world_state.set_fact(Pond.FOUND, true)
		_main.session.world_state.set_fact(KeyLine.USED, (1 << KeyLine.KEYS.size()) - 1)
		root.add_child(_main)
		_main.world._camera.position_smoothing_enabled = false
		_main.world._wild.set_physics_process(false)
		_main.session.clock.seconds = 100.0
		await _frames(5)
		await call("_" + part)
		Prompts.use_device(Prompts.Device.KEYS, self)
		_main.free()
	quit()


func _words() -> void:
	Prompts.use_device(Prompts.Device.TOUCH, self)
	var burrow := _main.world.get_node("Burrow")
	var tarry := _main.world.get_node("Tarry")
	for size: Vector2i in [PHONE, FLAT_PHONE, WIDE]:
		await _resize(size)
		_main.world.place_player(burrow.PLACE + Vector2(-20, 60))
		await _frames(30)
		tarry._said = ""
		tarry._say(Tarry.LOOKS_AFTER)
		burrow._broken_off = 2.0
		await _frames(20)
		await _save("words-dog-and-vole", size)
		tarry._words.be_quiet()
		burrow._leave_alone()


func _south() -> void:
	for size: Vector2i in [WIDE, PHONE, FLAT_PHONE]:
		Prompts.use_device(Prompts.Device.KEYS if size == WIDE else Prompts.Device.TOUCH, self)
		await _resize(size)
		for talk: Array in [["milliner", Milliner.FEET + Vector2(0, 30)], ["pond-sign", Pond.SIGN + Vector2(-20, 25)]]:
			_main.world.place_player(talk[1])
			_main.world.player.face("up")
			await _frames(30)
			_main.world.try_interact()
			await _frames(30)
			await _save("south-" + talk[0], size)
			await _talk()


func _pond() -> void:
	var pond := _main.world.get_node("Pond")
	for size: Vector2i in [WIDE, PHONE]:
		await _resize(size)
		_main.session.world_state._facts.erase(Familiar.SWIM_FACT)
		_main.world.player.position = PondInside.at(Vector2(224, 144))
		_main.world.player.face("down")
		await _frames(5)
		pond._familiar.send_to(pond, PondInside.at(Pond.CARRIES_TO), "swim_up")
		pond._familiar.companion.position = PondInside.at(Pond.CARRIES_TO)
		pond._lesson = Pond.Lesson.SWIMMING_BACK
		await _until(func() -> bool: return _main.dialogue.visible)
		await _frames(30)
		await _save("pond-it-floats", size)
		await _talk()
		await _frames(150)
		await _save("pond-on-the-jetty-again", size)


func _glide() -> void:
	var lesson := _main.world.get_node("AirLesson")
	for size: Vector2i in [WIDE, PHONE]:
		await _resize(size)
		_main.session.world_state._facts.erase(Familiar.GLIDE_FACT)
		_main.world.place_player(FarmsLayout.at(Vector2(352, 474)))
		lesson._stage = Lesson.Stage.AWAY
		await _until(func() -> bool: return lesson._stage == Lesson.Stage.READY)
		lesson._good = Lesson.GOOD_JUMPS - 1
		lesson._falls = Lesson.FALLS
		lesson._waits = true
		await _until(func() -> bool: return lesson._stage == Lesson.Stage.FLYING and lesson._way > 0.8)
		await _save("glide-on-its-way", size)
		await _until(func() -> bool: return _main.dialogue.visible)
		await _frames(30)
		await _save("glide-it-lands", size)
		await _talk()


func _boulder() -> void:
	await _resize(WIDE)
	_main.world.place_player(Vector2(1125, 420))
	await _frames(30)
	_main.world.get_node("Boulder")._words.say("The boulder does not move at all.", _main.world.player.position, 0.3)
	_main.dialogue.say("Pip", ["The boulder does not move at all."])
	await _frames(30)
	await _save("boulder-said-once", WIDE)
	await _talk()


func _talk() -> void:
	while _main.dialogue.visible:
		_main.dialogue._answered.emit(0 if _main.dialogue._options.get_child_count() > 0 else -1)
		await _frames(2)


func _until(check: Callable) -> void:
	while not check.call():
		await process_frame


func _resize(size: Vector2i) -> void:
	root.size = size
	await _frames(8)


func _save(picture: String, size: Vector2i) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s-%dx%d.png" % [_folder, picture, size.x, size.y])


func _frames(count: int) -> void:
	for frame in count:
		await process_frame
