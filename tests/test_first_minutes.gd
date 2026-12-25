extends SceneTree
## What somebody meets who begins a new game and knows nothing, see
## design/verification/first-ten-minutes/. Each of these went wrong for one of three
## players: the friend who waits is not answered for by Corin, the first friend holds
## nobody up, the familiar stays while the first creature is befriended, nobody walks out of
## the picture, and the next goal is shown before the notes of the journal.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
## Where somebody stands who walks along the road until Corin is in the way.
const BEFORE_CORIN := Vector2(984, 500)

var failures := 0
var _main: Main
var _folder: DirAccess
var _path: String


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_folder = DirAccess.create_temp("nokomon_first_minutes_test")
	_path = _folder.get_current_dir().path_join("save.json")
	await _test_opening()
	await _test_who_waits_is_meant()
	await _test_familiar_stays_on_the_road()
	await _test_nobody_leaves_the_picture()
	await _test_goal_before_notes()
	_folder = null
	print("first minutes: %d failure(s)" % failures)
	quit(1 if failures else 0)


## Few words before the first step, and a friend who comes along even without a word.
func _test_opening() -> void:
	await _start("")
	var letters := 0
	var naming: NamingBox
	for press in 12:
		if _main.dialogue.visible:
			letters += _main.dialogue._message.text.length()
		for child in _main.dialogue.get_parent().get_children():
			naming = child as NamingBox if child is NamingBox else naming
		if naming != null and is_instance_valid(naming):
			await create_timer(HeldKeys.SETTLE_SECONDS + 0.1).timeout
			await _key(KEY_ENTER)
			naming = null
			continue
		await _key(KEY_F)
		if _main.world.player.input_enabled and not _main.dialogue.visible:
			break
	_expect(_main.world.player.input_enabled, "the player may walk")
	_expect(letters > 0 and letters < 340, "after %d letters" % letters)
	var guest: ClinicGuest = _main.world.get_node("FirstFriend").get_node("Guest")
	_expect(guest.modulate.a == 1.0, "the first friend stands there")
	await _hold("move_up", 30)
	_expect(is_instance_valid(guest) and guest.modulate.a == 1.0, "it waits while the player looks about")
	await _hold("move_left", 75)
	await _physics(50)
	_expect(not is_instance_valid(guest), "and comes along with whoever goes on without a word")
	_expect(_main.session.party.size() == 1, "it is in the party all the time")
	_end()


## Corin stands where the Mossling comes to meet the player. He once took every key.
func _test_who_waits_is_meant() -> void:
	await _start()
	var moss := _main.world.creature_named("Mossling")
	_main.world.place_player(BEFORE_CORIN)
	_main.world.player.face("right")
	await _until(func() -> bool: return moss.waits_for_player() and moss.is_in_reach())
	_expect(_main.world.mark_place() == moss.mark_place(), "the mark hangs over the one with the heart")
	await _key(KEY_F)
	_expect(_options().size() == 3 and _main.dialogue._message.text.begins_with("Mossling has come over"), "and it is meant: %s" % _main.dialogue._message.text)
	await create_timer(HeldKeys.SETTLE_SECONDS).timeout
	await _key(KEY_S)
	await _key(KEY_S)
	await _key(KEY_F)
	_expect(not _main.dialogue.visible and moss.waits_for_player(), "it is left be, and still waits")
	await _key(KEY_F)
	_expect(_main.dialogue._speaker.text == "Corin Vale", "then Corin can be spoken to: %s" % _main.dialogue._speaker.text)
	_end()

	# Straight behind Corin it cannot come nearer, and waits there, within reach of a hand
	# held out.
	for before: Vector2 in [BEFORE_CORIN, BEFORE_CORIN - Vector2(26, 0)]:
		await _start()
		moss = _main.world.creature_named("Mossling")
		moss.move_feet(Vector2(1090, 501), before, 1.0)
		_main.world.place_player(before)
		_main.world.player.face("right")
		await _until(func() -> bool: return moss.waits_for_player())
		await _key(KEY_F)
		_expect(_main.dialogue._message.text.begins_with("Mossling has come over"), "from %s Corin does not keep it off: %s" % [before, _main.dialogue._message.text])
		_end()

	# Once the water is decided Corin stands aside, below the road and near the burrow. Neither
	# the burrow nor he keeps off the one who waits, and once it is left be, Corin is meant.
	await _start("Wick", {WaterDecision.FACT: WaterDecision.POOL})
	var corin: Vector2 = _main.world.get_node("Rival")._corin.position
	var stand := corin + Vector2(0, 50)
	_main.world.place_player(stand)
	_main.world.player.face("up")
	moss = _main.world.creature_named("Mossling")
	moss.move_feet(moss.feet(), stand + Vector2(30, 10), 1.0)
	await _until(func() -> bool: return moss.waits_for_player() and moss.is_in_reach())
	_expect(_main.world.mark_place() == moss.mark_place(), "beside the burrow the mark hangs over the one with the heart")
	await _key(KEY_F)
	_expect(_main.dialogue._message.text.begins_with("Mossling has come over"), "and not the burrow is meant: %s" % _main.dialogue._message.text)
	await create_timer(HeldKeys.SETTLE_SECONDS).timeout
	await _key(KEY_S)
	await _key(KEY_S)
	await _key(KEY_F)
	await _key(KEY_F)
	_expect(_main.dialogue._speaker.text == "Corin Vale", "then Corin, who is nearer than the burrow: %s" % _main.dialogue._speaker.text)
	_end()


func _test_familiar_stays_on_the_road() -> void:
	await _start()
	var familiar := _main.world.get_node("Familiar")
	_main.world.place_player(Vector2(700, 500))
	familiar._join_player()
	await _hold("move_right", 75)
	_expect(_main.world.player.position.x > 940.0, "the player has gone along the road: %s" % _main.world.player.position)
	await _physics(60)
	_expect(familiar.companion.position.distance_to(_main.world.player.position) < 100.0, "and has the familiar beside them")
	# In the meadow it still runs ahead.
	_main.world.place_player(Vector2(900, 620))
	await _until(func() -> bool: return familiar.is_there(_main.world.get_node("Burrow")))
	_end()


## At the upper edge of the farms the old path goes on, and so did the player.
func _test_nobody_leaves_the_picture() -> void:
	await _start()
	for place: Vector2 in [FarmsLayout.at(Vector2(462, 30)), Vector2(1250, 60)]:
		_main.world.place_player(place)
		await _hold("move_up", 60)
		var player := _main.world.player
		var top := player.position.y + PlayerController.BODY.position.y * ExplorationWorld.PIXEL
		var edge := FarmsLayout.CORNER.y if ExplorationWorld.is_at_farms(player.position) else 0.0
		_expect(top >= edge, "the head stays in the picture at %s: %d" % [player.position, top - edge])
	_end()


## Whoever has just made a friend wants to know what comes next. Notes can wait.
func _test_goal_before_notes() -> void:
	await _start()
	var notice := _main.notice
	await _until(func() -> bool: return not notice.text.is_empty())
	var before: String = notice.text
	for number in 3:
		notice.add("Note %d" % number)
	_main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 3))
	var goal := StoryGuide.line(_main.session.party, _main.session.world_state)
	_expect(goal != before, "a friend changes the goal")
	await _until(func() -> bool: return notice.text not in [before, ""])
	_expect(notice.text == goal, "the goal comes first: %s" % notice.text)
	await _until(func() -> bool: return notice.text not in [goal, ""])
	_expect(notice.text == "Note 0", "then the notes: %s" % notice.text)
	_end()


func _start(familiar := "Wick", facts := {}) -> void:
	_main = load("res://src/main/main.tscn").instantiate()
	if not familiar.is_empty():
		_main.session.world_state.set_fact(&"familiar_name", familiar)
	for fact: StringName in facts:
		_main.session.world_state.set_fact(fact, facts[fact])
	_main.save_store = SaveStore.new(_path)
	root.add_child(_main)
	await process_frame
	await process_frame


func _end() -> void:
	_main.free()
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)


func _options() -> Array:
	return _main.dialogue._options.get_children().map(func(button: Button) -> String: return button.text)


func _hold(action: StringName, frames: int) -> void:
	Input.action_press(action)
	await _physics(frames)
	Input.action_release(action)


func _physics(frames: int) -> void:
	for frame in frames:
		await physics_frame


## Gives up after a while, so that a failure does not hang.
func _until(check: Callable) -> void:
	for frame in 3000:
		if check.call():
			return
		await process_frame
	_expect(false, "waited in vain")


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
