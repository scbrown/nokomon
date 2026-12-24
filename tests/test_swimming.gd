extends SceneTree
## The ice pond, played with keys and a temporary save: nobody crosses before the lesson, the
## old Mirewarden teaches it, the familiar takes the line over and the player pulls the raft
## across. Then what lies there, by day, in the evening and in the rain, a restart in
## every state, and the same lesson whatever became of the pool.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Pond := preload("res://src/world/features/pond.gd")
const NAMED := {&"familiar_name": "Wick"}

var failures := 0
var _folder: DirAccess
var _path: String
var _main: Main
var _familiar: WorldFeature
var _pond: WorldFeature
var _place: PondInside


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_folder = DirAccess.create_temp("nokomon_swimming_test")
	_path = _folder.get_current_dir().path_join("save.json")
	await _start(NAMED)
	await _way_in_and_out()
	await _nobody_crosses()
	await _lesson()
	await _learned_and_restarted()
	await _line()
	await _crossing()
	await _over_there()
	await _way_back()
	await _line_and_restarted()
	await _evening()
	await _rain()
	await _read_and_restarted()
	for goes_to: String in [WaterDecision.TOWN, WaterDecision.POOL]:
		await _whatever_became_of_the_pool(goes_to)
	_main.free()
	_folder = null
	print("swimming: %d failure(s)" % failures)
	quit(1 if failures else 0)


# --- Before -------------------------------------------------------------------


func _way_in_and_out() -> void:
	_at_time(1, 100)
	_main.world.place_player(Vector2(PondInside.DOOR.x, 1030))
	_expect(_pond.mark_over(Pond.SIGN + Vector2(30, 0)) != WorldFeature.NOBODY, "the sign has a mark")
	await _go_in()
	_expect(_main.dialogue.visible, "the pond is described, once")
	await _finish_talk()
	_expect(_saved(Pond.FOUND) == true, "and it is saved")
	_expect(SaveStore.new(_path).load_save().player_position == PondInside.DOOR, "a game that is saved there goes on in front of it")
	_expect(not _main.world._wild.is_physics_processing(), "nobody outside moves meanwhile")
	await _go_out()
	_expect(_main.world._wild.is_physics_processing(), "and then they do again")
	_expect(not _main.world.player.indoor_limits.is_valid(), "the world's own limits are back")
	_expect(_main.world._camera.limit_bottom == ExplorationWorld.WORLD_SIZE.y, "and its view")
	await _go_in()
	_expect(not _main.dialogue.visible, "nobody hears it twice")


## Deep water stops everybody, and the game says what is missing.
func _nobody_crosses() -> void:
	await _walk("move_down", 200)
	var player := _main.world.player
	_expect(_place.is_on_raft(player.position), "the raft is as far as one gets: %s" % _at())
	for way: String in ["move_left", "move_down", "move_right", "move_down"]:
		await _walk(way, 60)
		_expect(PondInside.is_in(player.position, PondInside.DECK.grow(1)), "%s leads into the water: %s" % [way, _at()])
	_expect(_place.raft == 0.0, "without a line the raft goes nowhere")
	await _walk("move_up", 14)
	_expect(_mark() != WorldFeature.NOBODY, "the coil has a mark")
	await _press(KEY_F)
	_expect(_main.dialogue.visible, "and tells what is missing")
	await _finish_talk()
	_expect(_pond._turn < 0 and not _fact(Pond.LINE_ACROSS), "the familiar stays on land")
	await _go_out()


# --- The lesson ---------------------------------------------------------------


func _lesson() -> void:
	await _go_in()
	var warden: PondWarden = _pond._warden
	await _physics(200)
	_expect(warden.goal == PondWarden.REEDS and warden.place == Pond.LURKS, "nothing happens to somebody on the bank")
	await _walk("move_down", 90)
	await _physics(60)
	_expect(_pond._words.visible, "on the jetty the reeds move, and the game says so")
	_expect(warden.place != Pond.LURKS and warden.out < PondWarden.EYES, "only the reeds can be seen")
	await _physics(110)
	_expect(warden.out > PondWarden.REEDS, "then its eyes")
	# A step sends it back, and the lesson begins again.
	var near: Vector2 = warden.place
	await _walk("move_down", 20)
	_expect(warden.goal == PondWarden.REEDS and warden.place != near, "a step, and there are only reeds")
	_expect(_pond._words.text.contains("Stand still"), "the game says what to do: %s" % _pond._words.text)
	await _until(func() -> bool: return _pond._lesson == Pond.Lesson.CARRYING, 900)
	_expect(_pond._lesson == Pond.Lesson.CARRYING, "whoever stands still sees it come alongside")
	_expect(_familiar.companion.position == warden.top(), "the familiar stands on its head")
	_expect(not _main.session.familiar.swims(), "nothing learned yet")
	var poses := {}
	for step in 1200:
		if _main.session.familiar.swims():
			break
		await physics_frame
		poses[String(_familiar.companion.animation).get_slice("_", 0)] = true
	_expect(_main.session.familiar.swims(), "it has learned to swim")
	_expect(poses.has("swim"), "by swimming: %s" % [poses.keys()])
	_expect(_saved(Familiar.SWIM_FACT) == true, "and it is saved")
	_expect(_main.dialogue.visible, "the game explains it")
	_expect(_familiar.companion.sprite_frames == Familiar.frames_of("_swim"), "and it shows")
	_expect(_main.session.journal.has_watched(Pond.SPECIES), "the journal knows how a Mirewarden lives")
	_expect(_main.session.party.size() == 1 and not _main.battle.visible, "nobody joined, and nobody battled")
	await _finish_talk()
	await _physics(60)
	_expect(_familiar._sender == null and not _place.is_water(_familiar.companion.position), "it is back on the planks")
	_expect(_familiar._shadow.visible, "with its shadow")


func _learned_and_restarted() -> void:
	await _start()
	_expect(_main.world.player.position == PondInside.DOOR, "the game goes on in front of the pond")
	_expect(_main.session.familiar.swims() and _familiar.companion.sprite_frames == Familiar.frames_of("_swim"), "it still swims")
	_expect(not _place.is_line_fast, "the line still lies in its coil")


# --- Across -------------------------------------------------------------------


func _line() -> void:
	await _go_in()
	await _walk("move_down", 110)
	await _press(KEY_F)
	_expect(_pond._turn == 0, "the familiar takes the line")
	await _until(func() -> bool: return _place.is_water(_familiar.companion.position))
	await _physics(5)
	_expect(String(_familiar.companion.animation).begins_with("swim"), "it swims: %s" % _familiar.companion.animation)
	_expect(not _familiar._shadow.visible, "and casts no shadow on the ground")
	_expect(_pond._shown_line[0] != _pond._shown_line[1], "the line runs out behind it")
	# Whoever leaves now finds the line in its coil again.
	await _go_out()
	await _physics(30)
	_expect(not _fact(Pond.LINE_ACROSS) and _familiar._sender == null, "it does not go on without the player")
	await _go_in()
	await _walk("move_down", 110)
	await _press(KEY_F)
	await _until(func() -> bool: return _place.is_line_fast, 900)
	_expect(_saved(Pond.LINE_ACROSS) == true, "the line is around the far post, and it is saved")
	_expect(_place._turns.visible and not _place._coil.visible, "which can be seen")
	await _physics(60)
	_expect(PondInside.is_in(_familiar.companion.position, PondInside.FAR_BANK), "the familiar waits on the far bank")


## With one key all the way.
func _crossing() -> void:
	var player := _main.world.player
	Input.action_press("move_down")
	await _until(func() -> bool: return _place.raft > 20.0, 400)
	_expect(_place.raft > 20.0, "walking along the raft pulls it")
	_expect(_place.is_on_raft(player.position), "with the player on it")
	Input.action_release("move_down")
	await _physics(2)
	var half_way := _place.raft
	await _physics(40)
	_expect(_place.raft == half_way, "it stops when they stop")
	for way: String in ["move_left", "move_right"]:
		await _walk(way, 60)
		_expect(_place.is_on_raft(player.position), "nobody falls into the water: %s" % _at())
	_expect(_main.session.save(), "it saves on the water")
	_expect(SaveStore.new(_path).load_save().player_position == PondInside.DOOR, "and goes on in front of the pond")
	Input.action_press("move_down")
	await _until(func() -> bool: return PondInside.is_in(player.position, PondInside.FAR_BANK.grow(-6)), 600)
	Input.action_release("move_down")
	await _physics(5)
	_expect(PondInside.is_in(player.position, PondInside.FAR_BANK), "the player is across: %s" % _at())
	_expect(_place.raft == PondInside.WAY_ACROSS, "and the raft lies there")
	_expect(_familiar._sender == null, "the familiar comes along again")


func _over_there() -> void:
	await _walk_to(PondInside.at(Vector2(224, 312)))
	await _walk_to(PondInside.at(Vector2(318, 300)))
	_expect(_mark() != WorldFeature.NOBODY, "the stone has a mark: %s" % _at())
	await _press(KEY_F)
	_expect(_main.dialogue.visible and _saved(Pond.STONE_READ) == true, "it can be read, and that is saved")
	await _finish_talk()
	await _walk_to(PondInside.at(Vector2(160, 320)))
	_expect(_mark() != WorldFeature.NOBODY, "so have the hollows: %s" % _at())
	await _press(KEY_F)
	_expect(_main.dialogue.visible, "which tell something, too")
	await _finish_talk()
	_expect(not _place._hollows[-1].visible, "two of them are hidden in the grass")


func _way_back() -> void:
	var player := _main.world.player
	await _walk_to(PondInside.at(Vector2(224, 300)))
	Input.action_press("move_up")
	await _until(func() -> bool: return _place.raft < 50.0, 500)
	_expect(String(_familiar.companion.animation) == "swim_up", "the familiar swims beside the raft: %s" % _familiar.companion.animation)
	await _until(func() -> bool: return _place.raft == 0.0, 500)
	await _until(func() -> bool: return PondInside.is_in(player.position, PondInside.NEAR_BANK), 300)
	Input.action_release("move_up")
	await _physics(90)
	_expect(PondInside.is_in(player.position, PondInside.NEAR_BANK), "the player is back at the town: %s" % _at())
	_expect(_familiar._sender == null and not _place.is_water(_familiar.companion.position), "and so is the familiar")
	await _go_out()


func _line_and_restarted() -> void:
	await _start()
	_expect(_place.is_line_fast and _place.raft == 0.0, "after a restart the line is still across")
	await _go_in()
	await _cross()
	_expect(PondInside.is_in(_main.world.player.position, PondInside.FAR_BANK), "and leads over without another word: %s" % _at())
	_expect(not _main.dialogue.visible, "nobody explains it again")


# --- At another hour ----------------------------------------------------------


func _evening() -> void:
	_expect(_pond._warden.rider == null and _pond._ferried == 0.0, "by day nobody is taken across")
	_at_time(3, WorldClock.start_of(WorldClock.Part.EVENING) + 5)
	await _until(func() -> bool: return _pond._warden.rider != null, 600)
	_expect(_pond._warden.rider != null, "in the evening somebody stands on its head")
	await _until(func() -> bool: return _main.dialogue.visible, 900)
	_expect(_saved(Pond.FERRY_SEEN) == true, "whoever watches knows why the stone shows a low sun")
	_expect(_main.session.journal.has_seen_hour(Pond.SPECIES, "ferries"), "and it is written down")
	await _finish_talk()
	await _raft_waits_for_them()
	var first: Texture2D = _pond._warden.rider
	# It gets dark before they are across, and nobody is dropped.
	_main.session.clock.seconds = WorldClock.start_of(WorldClock.Part.NIGHT) + 1
	await _physics(10)
	_expect(_pond._warden.rider == first, "whoever is on the way arrives")
	await _until(func() -> bool: return _pond._warden.rider == null, 1500)
	await _physics(600)
	_expect(_pond._warden.rider == null, "but at night nobody else comes")


## Nobody pulls a raft through somebody who is on their way.
func _raft_waits_for_them() -> void:
	var player := _main.world.player
	var stood := player.position
	var raft := _place.raft
	var is_on_the_line := func() -> bool: return _pond._warden.rider != null and Pond.RAFT_ROOM.has_point(_pond._warden.place)
	await _until(is_on_the_line, 1500)
	player.position = _place.deck_middle()
	var away := "move_up" if raft > 0.0 else "move_down"
	Input.action_press(away)
	await _physics(30)
	_expect(is_on_the_line.call() and _place.raft == raft, "the raft waits while somebody is taken across: %s" % _place.raft)
	_expect(_pond._words.visible and _pond._words.text == Pond.FERRY_FIRST, "and the game says why")
	await _until(func() -> bool: return not is_on_the_line.call(), 600)
	await _physics(75)
	Input.action_release(away)
	_expect(_place.raft != raft, "then it sets out")
	_expect(not (_pond._words.visible and _pond._words.text == Pond.FERRY_FIRST), "and nobody says any more that it can wait")
	_place.raft = raft
	player.position = stood
	await _physics(5)
	# The next one, who has only begun.
	await _until(func() -> bool: return _pond._warden.rider == null, 1500)
	await _until(func() -> bool: return _pond._warden.rider != null, 900)


func _rain() -> void:
	_at_time(1, WorldClock.SHOWERS[0].x + 60)
	await _physics(5)
	_expect(_place._hollows.all(func(hollow: Sprite2D) -> bool: return hollow.visible), "the rain shows every hollow")
	var view: Rect2 = _main.world.get_node("Weather")._wet_view()
	_expect(view.has_area() and Rect2(PondInside.ORIGIN, PondInside.SIZE * PondInside.PIXEL).encloses(view), "it rains on the pond")
	await _walk_to(PondInside.at(Vector2(160, 320)))
	await _press(KEY_F)
	_expect(_main.dialogue.visible and _pond.HOLLOWS_WET != _pond.HOLLOWS_DRY, "and there is something else to say")
	await _finish_talk()


func _read_and_restarted() -> void:
	await _start()
	for fact: StringName in [Pond.FOUND, Familiar.SWIM_FACT, Pond.LINE_ACROSS, Pond.STONE_READ, Pond.FERRY_SEEN]:
		_expect(_fact(fact), "%s is still known" % fact)
	_expect(_main.world.player.position == PondInside.DOOR, "whoever saved over there is not left there")


# --- Both answers of the sluice -----------------------------------------------


## The pool may be dry, or full with nobody in it who has time. The pond is the same.
func _whatever_became_of_the_pool(goes_to: String) -> void:
	await _start(NAMED.merged({WaterDecision.FACT: goes_to, &"adaptation_glow": true, &"adaptation_burrow": true, &"adaptation_track": true}))
	_expect(WaterDecision.made(_main.session.world_state) == goes_to, "the water goes to the " + goes_to)
	await _go_in()
	await _finish_talk()
	await _walk("move_down", 100)
	await _until(func() -> bool: return _main.session.familiar.swims(), 1800)
	_expect(_main.session.familiar.swims(), "%s: it learns to swim" % goes_to)
	_expect(_familiar.companion.sprite_frames == Familiar.frames_of("_glow_burrow_track_swim"), "%s: beside all the rest" % goes_to)
	await _finish_talk()
	await _press(KEY_F)
	await _until(func() -> bool: return _place.is_line_fast, 900)
	await _cross()
	_expect(PondInside.is_in(_main.world.player.position, PondInside.FAR_BANK), "%s: and the player gets across: %s" % [goes_to, _at()])


# --- Steps of the test --------------------------------------------------------


func _go_in() -> void:
	_main.world.place_player(PondInside.DOOR + Vector2(0, -12))
	await _physics(3)
	Input.action_press("move_down")
	await _until(func() -> bool: return _pond._is_inside)
	Input.action_release("move_down")
	await _physics(20)
	_expect(PondInside.has_place(_main.world.player.position), "walking down out of the town leads to the pond")


func _go_out() -> void:
	Input.action_press("move_up")
	await _until(func() -> bool: return not _pond._is_inside)
	Input.action_release("move_up")
	await _physics(20)
	_expect(_main.world.player.position.distance_to(PondInside.DOOR) < 40.0, "and up leads back into the town: %s" % _main.world.player.position)


## Over the raft to the far bank.
func _cross() -> void:
	Input.action_press("move_down")
	await _until(func() -> bool: return PondInside.is_in(_main.world.player.position, PondInside.FAR_BANK.grow(-6)), 1200)
	Input.action_release("move_down")
	await _physics(5)


func _walk_to(place: Vector2) -> void:
	var player := _main.world.player
	for step in 900:
		var way := place - player.position
		for action: String in ["move_left", "move_right", "move_up", "move_down"]:
			Input.action_release(action)
		if way.length() < 8.0:
			break
		if absf(way.x) > 4.0:
			Input.action_press("move_right" if way.x > 0.0 else "move_left")
		if absf(way.y) > 4.0:
			Input.action_press("move_down" if way.y > 0.0 else "move_up")
		await physics_frame
	await _physics(2)


## Where the mark hangs for the player as they stand, as the world asks for it.
func _mark() -> Vector2:
	return _main.world.mark_place()


## Where the player is, in source pixels.
func _at() -> Vector2:
	return (_main.world.player.position - PondInside.ORIGIN) / PondInside.PIXEL


func _at_time(day: int, seconds: float) -> void:
	_main.session.clock.day = day
	_main.session.clock.seconds = seconds


func _start(facts := {}) -> void:
	if _main != null:
		_main.free()
	if not facts.is_empty():
		var session := GameSession.new()
		session.store = SaveStore.new(_path)
		session.party.append(CreatureInstance.new(ContentCatalog.creature(&"ampust"), 5))
		for fact: StringName in facts:
			session.world_state.set_fact(fact, facts[fact])
		session.save()
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(_path)
	root.add_child(_main)
	await _settle()
	_familiar = _main.world.get_node("Familiar")
	_pond = _main.world.get_node("Pond")
	_place = _pond._pond


func _fact(id: StringName) -> bool:
	return _main.session.world_state.get_fact(id) == true


func _saved(id: StringName) -> Variant:
	return SaveStore.new(_path).load_save().world.get_fact(id)


func _finish_talk() -> void:
	for press in 10:
		if not _main.dialogue.visible:
			return
		await _press(KEY_F)
	_expect(false, "the talk comes to an end")


func _until(reached: Callable, most := 720) -> void:
	for frame in most:
		if reached.call():
			return
		await physics_frame


func _walk(action: String, frames: int) -> void:
	Input.action_press(action)
	await _physics(frames)
	Input.action_release(action)
	await _physics(1)


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await _settle()


func _settle() -> void:
	await process_frame
	await process_frame


func _physics(frames: int) -> void:
	for frame in frames:
		await physics_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
