extends SceneTree
## The line at the top of the world, and the closing scene after each answer to
## the water decision. A game that is left during the scene leaves no errors.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Closing := preload("res://src/world/features/closing.gd")
const SLUICE := Vector2(2721, 570)

var failures := 0
var main: Main
var errors := Errors.new()


## Keeps what the engine prints as an error.
class Errors extends Logger:
	var lines: PackedStringArray = []

	func _log_error(
		_function: String, _file: String, _line: int, code: String, rationale: String,
		_editor_notify: bool, _error_type: int, _backtraces: Array[ScriptBacktrace]
	) -> void:
		lines.append(code + rationale)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	await _test_line()
	for goes_to: String in ["town", "pool"]:
		await _test_closing(goes_to)
	for talks in 4:
		await _test_leaving(talks)
	print("notice line and closing scene: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_line() -> void:
	await _start()
	var notice := main.notice
	var hint: String = StoryGuide.LINES[StoryGuide.FIRST_FRIEND]
	_expect(notice.visible and notice.text == hint, "a new game shows the first hint: " + notice.text)
	# In a small window its letters are twice as large, and it may take two rows.
	_expect(notice.get_line_count() <= (1 if notice.scale.y == 1.0 else 2), "one row: %s" % notice.size)
	main._open_inventory()
	await create_timer(NoticeLine.SECONDS + 1.0).timeout
	_expect(notice.text == hint, "the time stands still while the world is covered")
	main._close_inventory()
	_expect(notice.text == "Satchel closed.", "something newer takes its place")
	await create_timer(NoticeLine.SECONDS + 1.0).timeout
	_expect(notice.visible and notice.text == hint, "the hint it pushed out comes back: " + notice.text)
	await create_timer(NoticeLine.SECONDS + 1.0).timeout
	_expect(not notice.visible and notice.text.is_empty(), "then it goes away: " + notice.text)

	for seconds: float in [0.5, NoticeLine.SEEN_SECONDS + 0.5]:
		notice.text = "You have won the battle."
		await create_timer(seconds).timeout
		main.dialogue.say("", ["It is quiet here."])
		await _settle()
		main.dialogue._answered.emit(-1)
		await _settle()
		_expect(notice.text.is_empty() == (seconds > NoticeLine.SEEN_SECONDS), "after a talk, seen for %.1f s: %s" % [seconds, notice.text])
		await create_timer(NoticeLine.SECONDS + 1.0).timeout

	main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 4, "Moss"))
	await _settle()
	_expect(notice.visible and notice.text == StoryGuide.LINES[StoryGuide.POOL], "a new step shows its hint")
	main.free()


## Below the world the forest goes on, down to where the view ends: ground without a gap,
## and everywhere something that grows on it.
func _test_forest_below() -> void:
	var forest := main.world.find_child("ForestBeyond", true, false)
	_expect(forest != null, "the forest goes on below the world")
	if forest == null:
		return
	var ground: TileMapLayer = forest.find_children("*", "TileMapLayer", false, false)[0]
	var plants := forest.find_children("*", "Sprite2D", false, false).map(
		func(plant: Sprite2D) -> Rect2: return plant.get_global_transform() * plant.get_rect()
	)
	var bare := 0
	var places := 0
	for x in range(24, ExplorationWorld.HOLLOW_X, 48):
		for y in range(ExplorationWorld.WORLD_SIZE.y, ExplorationWorld.WORLD_SIZE.y + Closing.BELOW, 24):
			var place := Vector2(x, y)
			places += 1
			bare += int(not plants.any(func(plant: Rect2) -> bool: return plant.has_point(place)))
			_expect(ground.get_cell_source_id(ground.local_to_map(ground.to_local(place))) >= 0, "ground at %s" % place)
	_expect(bare < places / 10, "no bare strip: %d of %d places" % [bare, places])


## Leave after so many talks of the closing scene: before the first one it still waits
## for the sluice. Once in the talk and once in the fade after it.
func _test_leaving(talks: int) -> void:
	for in_fade: bool in [false, true]:
		await _start()
		main.world.place_player(SLUICE)
		main.dialogue.say("Sluice", ["The lever still moves."])
		main.session.world_state.set_fact(WaterDecision.FACT, "town")
		await _settle()
		_expect(not main.has_node("Interface/Closing"), "the scene waits for the sluice")
		for talk in talks:
			await _press(KEY_F)
			await _next_talk()
		if in_fade:
			await _press(KEY_F)
		OS.add_logger(errors)
		main.free()
		await _settle()
		await create_timer(1.0).timeout
		OS.remove_logger(errors)
		_expect(errors.lines.is_empty(), "left after %d talks: %s" % [talks, errors.lines])
		errors.lines.clear()


func _test_closing(goes_to: String) -> void:
	await _start()
	main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 4, "Moss"))
	main.session.world_state.set_fact(&"guardian_calmed", true)
	main.world.place_player(SLUICE)
	await _settle()
	var players_camera := root.get_camera_2d()
	await _press(KEY_F)
	while main.dialogue._options.get_child_count() == 0:
		await _press(KEY_F)
	if goes_to == "pool":
		await _press(KEY_S)
	await _press(KEY_F)
	await _press(KEY_S)
	await _press(KEY_F)
	_expect(WaterDecision.made(main.session.world_state) == goes_to, "decided: " + goes_to)

	# The familiar and the rival speak first.
	for line in 3:
		_expect(main.dialogue.visible and root.get_camera_2d() == players_camera, "still at the sluice")
		await _press(KEY_F)
	var town := await _next_talk()
	_expect(town.begins_with("Brassleaf: "), "the town first: " + town)
	_expect(_in_view(Vector2(777, 297)) and _in_view(Vector2(672, 345)), "mill and garden are in view")
	await _press(KEY_F)
	_expect(not main.dialogue.visible and not main.world.player.input_enabled, "the player waits between two views")
	for code: Key in [KEY_TAB, KEY_P, KEY_ESCAPE]:
		await _press(code)
		_expect(
			not main.inventory.visible and not main.party_screen.visible and not main.pause.visible,
			"and no other screen opens"
		)
	var pool := await _next_talk()
	_expect(pool.begins_with("The pool: "), "then the pool: " + pool)
	_expect(_in_view(Vector2(1662, 681)), "the pool is in view")
	_test_forest_below()
	_expect(not main.get_node("Interface/Hud").visible, "nothing else is on the screen")
	await _press(KEY_F)
	var words := await _next_talk()
	_expect(words.contains("Ampust, Moss and Soot") and words.contains("Thank you"), "thanks by name: " + words)
	await _press(KEY_F)
	await _press(KEY_F)
	while not main.world.player.input_enabled:
		await process_frame
	await _settle()
	_expect(root.get_camera_2d() == players_camera and main.world.player.position == SLUICE, "back at the sluice")
	_expect(main.get_node("Interface/Hud").visible and not main.has_node("Interface/Closing"), "the world is open again")
	var forests := main.world.find_children("ForestBeyond", "", true, false)
	_expect(forests.size() == 1 and forests[0].get_parent() == main.world.get_node("Scenery"), "and the forest below is the world's own, once")
	await _press(KEY_TAB)
	_expect(main.inventory.visible, "and everything works")
	main.free()


## Waits for the scene to fade to its next picture, and returns what is said.
func _next_talk() -> String:
	while not main.dialogue.visible:
		await process_frame
	await _settle()
	return "%s: %s" % [main.dialogue._speaker.text, main.dialogue._message.text]


## On the screen and not under the dialogue box.
func _in_view(place: Vector2) -> bool:
	var at := place - root.get_camera_2d().get_screen_center_position() + Vector2(640, 360)
	return Rect2(0, 0, 1280, 480).has_point(at)


func _start() -> void:
	main = load("res://src/main/main.tscn").instantiate()
	main.session.world_state.set_fact(&"familiar_name", "Soot")
	main.session.world_state.set_fact(&"adaptation_glow", true)
	root.add_child(main)
	main.world._camera.position_smoothing_enabled = false
	await _settle()


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await _settle()


func _settle() -> void:
	Input.flush_buffered_events()
	for frame in 3:
		await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
