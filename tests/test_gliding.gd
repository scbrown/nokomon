extends SceneTree
## Gliding, played with keys, a gamepad and touch, and a temporary save. First nobody gets
## over the three gaps. Then the old Galewit teaches it: a wrong moment costs nothing. Then
## each gap both ways, the hour of the cleft, a game that is closed in the middle, and the way
## back on foot from wherever one can come.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Ears := preload("res://tests/fixtures/ears.gd")
const Lesson := preload("res://src/world/features/air_lesson.gd")
const BankGap := preload("res://src/world/features/bank_gap.gd")
const SandGap := preload("res://src/world/features/sand_gap.gd")
const CleftGap := preload("res://src/world/features/cleft_gap.gd")
const NAMED := {&"familiar_name": "Wick", &"farms_found": true, &"adaptation_glow": true}
const NEW_GAME := Vector2(430, 500)
const GAPS: Array[String] = ["BankGap", "SandGap", "CleftGap"]
const DAY := 200.0
const EVENING := 400.0
const NIGHT := 600.0
const GRID := 12
const SIDES: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
## In the Hollow, on the way in from Fernwood.
const HOLLOW_PATH := Vector2(2160, 510)

var failures := 0
var _ears: Ears
var _folder: DirAccess
var _path: String
var _main: Main
var _familiar: WorldFeature
var _lesson: WorldFeature


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_ears = Ears.new()
	_folder = DirAccess.create_temp("nokomon_gliding_test")
	_path = _folder.get_current_dir().path_join("save.json")
	_test_the_air()
	await _start(NAMED)
	_far_from_a_new_game()
	_nobody_gets_up_on_foot()
	await _rods_before_the_lesson()
	await _nobody_teaches_at_night()
	await _wrong_moments()
	await _whoever_walks_away()
	await _right_moments()
	await _over_the_bank()
	await _closed_in_the_middle()
	await _over_the_sand_pit()
	await _down_from_the_shelf()
	await _the_cleft_by_day()
	await _the_cleft_in_the_evening()
	await _down_from_the_ledge()
	await _walks_against_the_wall()
	await _with_a_gamepad_and_by_touch()
	_main.free()
	_folder = null
	print("gliding: %d failure(s)" % failures)
	quit(1 if failures else 0)


# --- Rules --------------------------------------------------------------------


func _test_the_air() -> void:
	var clock := WorldClock.new()
	for hour: Array in [[DAY, false, true], [EVENING, true, true], [NIGHT, true, false]]:
		clock.seconds = hour[0]
		_expect(RisingAir.rises_from_the_cleft(clock) == hour[1], "the cleft after %d seconds" % hour[0])
		_expect(RisingAir.is_bird_time(clock) == hour[2], "the birds after %d seconds" % hour[0])
	_expect(RisingAir.gust(0.0) == 0.0 and RisingAir.gust(3.5) == 1.0, "a gust comes and goes")
	_expect(not RisingAir.carries(1.0) and RisingAir.carries(3.0) and not RisingAir.carries(4.8), "and carries while it is there")
	_expect(RisingAir.gust(RisingAir.BOWS + 0.3) > 0.0 and RisingAir.carries(RisingAir.BOWS + 0.3), "whoever jumps when the grass begins to bow is in time")


func _far_from_a_new_game() -> void:
	for id in GAPS:
		for rod: Vector2 in _gap(id).rods:
			_expect(rod.distance_to(NEW_GAME) > 1000.0, "%s is far from where a new game begins" % id)
	_expect(FarmsLayout.at(Lesson.PERCH).distance_to(NEW_GAME) > 1000.0, "and so is the lesson")


## Where the feet alone go, nobody comes to the shelf or the ledge. From there they come
## down, and from the place where they land there is a way out.
func _nobody_gets_up_on_foot() -> void:
	var farms := _reached(FarmsLayout.at(FarmsLayout.BY_ROAD_END))
	var shelf := _gap("SandGap")
	_expect(not _is_in(farms, shelf.stands[1]), "nobody walks up to the shelf")
	_expect(not farms.keys().any(func(cell: Vector2i) -> bool: return shelf.ledge.has_point(Vector2(cell * GRID))), "nor to any part of it")
	_expect(_is_in(farms, shelf.stands[0]), "the rod before it can be reached")
	for x in range(shelf.ledge.position.x + 9, shelf.ledge.end.x, 24):
		_expect(_is_in(farms, Vector2(x, shelf.drop_to)), "from below the shelf there is a way to the road, at %d" % x)
	var bank := _gap("BankGap")
	_expect(_is_in(farms, bank.stands[0]) and _is_in(farms, bank.stands[1]), "both sides of the bank can be reached on foot, too")
	var hollow := _reached(HOLLOW_PATH)
	var ledge := _gap("CleftGap")
	_expect(not hollow.keys().any(func(cell: Vector2i) -> bool: return ledge.ledge.has_point(Vector2(cell * GRID))), "nobody climbs the ledge in the Hollow")
	_expect(_is_in(hollow, ledge.stands[0]), "the rod at the cleft can be reached")
	for x in range(ledge.ledge.position.x + 9, ledge.ledge.end.x, 24):
		_expect(_is_in(hollow, Vector2(x, ledge.drop_to)), "from below the ledge there is a way to the path, at %d" % x)
	_expect(_is_in(hollow, Vector2(1950, 510)), "and out of the Hollow")


# --- Before -------------------------------------------------------------------


func _rods_before_the_lesson() -> void:
	_at_time(DAY)
	for id in GAPS:
		var gap := _gap(id)
		_put(gap.stands[0], "left")
		await _physics(30)
		_expect(_mark() != WorldFeature.NOBODY, "%s: the rod has a mark" % id)
		await _press(KEY_F)
		_expect(_main.dialogue.visible and gap.is_ready(), "%s: it tells what is missing, and nobody sets out" % id)
		_expect(not _main.dialogue._message.text.contains("{"), "in words")
		await _finish_talk()
		_expect(_player().position.distance_to(gap.stands[0]) < 3.0 and not _fact(gap.fact), "%s: the player stays here" % id)


func _nobody_teaches_at_night() -> void:
	_at_time(NIGHT)
	_put(FarmsLayout.at(Vector2(352, 474)), "up")
	await _physics(120)
	_expect(not _lesson._birds.visible, "at night no bird is on the bank")
	_expect(_gap("SandGap")._birds.visible, "they sleep on the shelf")
	_expect(_familiar._sender == null, "and the familiar stays with the player")
	_at_time(DAY)
	await _physics(5)
	_expect(_lesson._birds.visible and not _gap("SandGap")._birds.visible, "by day it is the other way round")


# --- The lesson ---------------------------------------------------------------


func _wrong_moments() -> void:
	_put(FarmsLayout.at(Vector2(352, 474)), "up")
	await _until(func() -> bool: return _lesson._stage == Lesson.Stage.READY)
	_expect(_lesson._stage == Lesson.Stage.READY, "the familiar climbs up to the birds by itself")
	_expect(_familiar.companion.z_index > 0, "in front of the bank")
	await _physics(3)
	_expect(_lesson._words.visible and _lesson._words.text.contains("bows"), "the game says what to wait for: %s" % _lesson._words.text)
	_expect(_mark() != WorldFeature.NOBODY, "and the key is meant for it")
	var stood := _player().position
	for fall in Lesson.FALLS:
		await _until(func() -> bool: return _lesson._stage == Lesson.Stage.READY and fposmod(_lesson._seconds, RisingAir.EVERY) < 1.0)
		await _press(KEY_F)
		_expect(_lesson._stage == Lesson.Stage.FALLING, "before the gust it does not carry")
		_expect(_ears.heard("world/glide_drops") and not _ears.heard("world/glide_carries"), "and one hears that: %s" % [_ears.sounds])
		await _until(func() -> bool: return _lesson._stage == Lesson.Stage.READY)
		_expect(_lesson._falls == fall + 1 and _lesson._good == 0, "that was no use")
	_expect(_player().position == stood, "the player stands where they stood")
	_expect(_player().input_enabled, "and can go at any time")
	_expect(not _main.session.familiar.glides(), "nothing is learned, and nothing is lost")


func _whoever_walks_away() -> void:
	_put(FarmsLayout.at(Vector2(352, 560)), "down")
	await _physics(5)
	_expect(_familiar._sender == null and _familiar.companion.z_index == 0, "whoever leaves takes the familiar along")
	_expect(_familiar.companion.offset == _familiar.FEET, "on its feet")
	_put(FarmsLayout.at(Vector2(352, 474)), "up")
	await _until(func() -> bool: return _lesson._stage == Lesson.Stage.READY)


## After two falls it waits by itself, so any moment is right.
func _right_moments() -> void:
	_ears.forget()
	var poses := {}
	var highest := 0.0
	for jump in Lesson.GOOD_JUMPS:
		await _until(func() -> bool: return _lesson._stage == Lesson.Stage.READY and fposmod(_lesson._seconds, RisingAir.EVERY) < 1.0)
		await _press(KEY_F)
		_expect(_lesson._waits, "it waits for the grass")
		if jump == 0:
			# Night falls while it is in the air. It lands all the same, and the birds go to sleep.
			await _until(func() -> bool: return _lesson._stage == Lesson.Stage.FLYING)
			_at_time(WorldClock.NIGHT_STARTS - 0.1)
		var birds_stayed := true
		for step in 600:
			await physics_frame
			poses[String(_familiar.companion.animation).get_slice("_", 0)] = true
			highest = maxf(highest, _familiar.FEET.y - _familiar.companion.offset.y)
			if _lesson._good > jump:
				break
			birds_stayed = birds_stayed and _lesson._birds.visible
		_expect(_lesson._good == jump + 1, "and is carried: %d" % _lesson._good)
		if jump == 0:
			_expect(birds_stayed, "the birds stay beside it until it is on the ground")
			_expect(not _lesson.interact(_player().position), "after nightfall no jump begins")
			await _physics(5)
			_expect(_lesson._stage == Lesson.Stage.AWAY, "after the landing at night the lesson is over for the day: %s" % _lesson._stage)
			_expect(not _lesson._birds.visible and _gap("SandGap")._birds.visible, "and the birds sleep, as on every evening")
			_at_time(DAY)
	_expect(_ears.heard("world/glide_carries") and not _ears.heard("world/glide_drops"), "one hears that the wind has it: %s" % [_ears.sounds])
	_expect(poses.has("glide") and highest > 20.0, "it was in the air: %s, %d pixels" % [poses.keys(), highest])
	_expect(_main.session.familiar.glides() and _saved(Familiar.GLIDE_FACT) == true, "it has learned to glide, and that is saved")
	_expect(_familiar.companion.sprite_frames == Familiar.frames_of("_glow_glide"), "one can see it")
	_expect(_main.dialogue.visible, "the game explains it")
	var journal := _main.session.journal
	_expect(journal.has_watched(&"galewit") and journal.has_seen_hour(&"galewit", "soars") and not journal.has_befriended(&"galewit"), "the journal knows how a Galewit lives")
	_expect(_main.session.party.size() == 1, "nobody joined")
	await _finish_talk()
	await _physics(20)
	_expect(_lesson._are_leaving and _lesson._birds.visible, "the birds fly off")
	await _physics(330)
	_expect(not _lesson._birds.visible and not _lesson._coil.visible, "and are gone, and so is the line in the grass")
	_expect(_gap("SandGap")._birds.visible, "they are on the shelf now")
	await _start()
	_expect(_main.session.familiar.glides(), "after a restart it still glides")
	_put(FarmsLayout.at(Vector2(352, 474)), "up")
	await _physics(60)
	_expect(_familiar._sender == null and not _lesson._birds.visible, "and nobody begins again")


# --- The gaps -----------------------------------------------------------------


## Over it and back, much faster than round by the crossing.
func _over_the_bank() -> void:
	_at_time(DAY)
	var gap := _gap("BankGap")
	_put(gap.stands[0] + Vector2(-20, -10), "right")
	await _physics(30)
	var frames := await _cross(gap, 0)
	_expect(_fact(gap.fact) and _saved(gap.fact) == true, "that is saved")
	_expect(_main.dialogue.visible, "the first time there is something to say")
	await _finish_talk()
	var round_it: float = 2.0 * (FarmsLayout.at(Vector2(1072, 420)).x - gap.rods[1].x) / _player().movement_speed * 60.0
	_expect(frames * 3.0 < round_it, "%d frames instead of %d on foot" % [frames, round_it])
	await _physics(60)
	_expect(_familiar.companion.position.distance_to(_player().position) < 120.0, "the familiar is beside the player again")
	_expect(_walks("move_down"), "and the player walks on")
	_put(gap.stands[1], "up")
	await _physics(30)
	await _cross(gap, 1)
	_expect(not _main.dialogue.visible, "the second time nobody explains anything")


## A window can be closed at any moment.
func _closed_in_the_middle() -> void:
	var gap := _gap("BankGap")
	_put(gap.stands[0], "right")
	await _physics(30)
	await _press(KEY_F)
	await _until(func() -> bool: return gap._stage == GapFeature.Stage.CROSSING)
	await _physics(60)
	_expect(_player().lift > 0.0 and _player()._sprite.animation.begins_with("walk"), "the player walks on the line")
	_expect(_player().z_index > gap._strands[0].z_index, "before one strand")
	var bank := get_nodes_in_group(SeeThrough.TALL).filter(func(thing: Node2D) -> bool:
		return thing.is_visible_in_tree() and thing.global_position.distance_to(_player().position) < 400.0
	)
	_expect(not bank.is_empty() and bank.all(func(thing: Node2D) -> bool: return thing.modulate.a == 1.0), "nothing becomes see-through under somebody who walks over it")
	_expect(not _player().input_enabled, "nothing else can be done meanwhile")
	_main.session.save()
	var near := gap.stands[0]
	_expect(SaveStore.new(_path).load_save().player_position == near, "a save goes on where they stepped on")
	await _start()
	_expect(_player().position.distance_to(near) < 3.0 and _player().input_enabled, "and it does")
	_expect(_player().lift == 0.0 and _player().z_index == 0, "on the ground")


func _over_the_sand_pit() -> void:
	_at_time(DAY)
	var gap := _gap("SandGap")
	_put(gap.stands[0], "right")
	await _physics(30)
	await _cross(gap, 0)
	await _finish_talk()
	_expect(gap.ledge.has_point(_player().position), "the player stands on the shelf")
	var copper: int = _count(SandGap.TIN_GIVES)
	_put(FarmsLayout.at(SandGap.TIN + Vector2(0, 14)), "up")
	await _physics(20)
	await _press(KEY_F)
	_expect(_fact(SandGap.TIN_FOUND) and _count(SandGap.TIN_GIVES) == copper + SandGap.TIN_COUNT, "the tin has something in it")
	await _finish_talk()
	await _moment()
	await _press(KEY_F)
	_expect(_main.dialogue.visible and _count(SandGap.TIN_GIVES) == copper + SandGap.TIN_COUNT, "once")
	await _finish_talk()


## Also in a game that is loaded up there.
func _down_from_the_shelf() -> void:
	_main.session.save()
	await _start()
	var gap := _gap("SandGap")
	_expect(gap.ledge.has_point(_player().position), "a game that was saved on the shelf goes on there")
	await _drop(gap)
	_expect(_is_in(_reached(FarmsLayout.at(FarmsLayout.BY_ROAD_END)), _player().position), "from there one walks to the road")
	Input.action_press("move_up")
	await _physics(60)
	Input.action_release("move_up")
	_expect(not gap.ledge.has_point(_player().position), "but not up again")
	# And with their own feet, out along the cart track.
	await _walk_to(FarmsLayout.at(Vector2(1158, 104)))
	await _walk_to(FarmsLayout.at(Vector2(1158, 160)))
	_expect(_player().position.y > FarmsLayout.at(Vector2(0, 150)).y, "the cart track leads out: %s" % _player().position)
	_put(gap.stands[1], "left")
	await _physics(30)
	await _cross(gap, 1)


## Nothing is lost at the wrong hour, and one can see it beforehand.
func _the_cleft_by_day() -> void:
	_at_time(DAY)
	var gap := _gap("CleftGap")
	_expect(not gap.carries(0) and gap.carries(1), "by day the air goes down")
	_put(gap.stands[0] + Vector2(-6, 9), "right")
	await _physics(30)
	var stood := _player().position
	var fact_count: int = _main.session.party[0].current_hp
	_ears.forget()
	await _press(KEY_F)
	await _until(func() -> bool: return gap._stage == GapFeature.Stage.TURNING_BACK)
	_expect(gap._stage == GapFeature.Stage.TURNING_BACK, "the familiar jumps and turns round")
	_expect(_ears.heard("world/glide_drops") and not _ears.heard("world/glide_carries"), "nothing carries, and one hears it: %s" % [_ears.sounds])
	await _until(func() -> bool: return gap.is_ready())
	_expect(_player().position.distance_to(stood) < 24.0 and _player().input_enabled, "the player is where they were")
	_expect(_familiar.companion.position.distance_to(gap.edges[0]) < 30.0 and _familiar.companion.offset == _familiar.FEET, "and so is the familiar, on its feet")
	_expect(not _fact(gap.fact) and _main.session.party[0].current_hp == fact_count, "nothing has happened to anybody")
	await _physics(2)
	_expect(gap._words.visible and gap._words.text.contains("goes down"), "and the game says why: %s" % gap._words.text)
	_put(HOLLOW_PATH, "left")
	await _physics(70)
	_expect(not gap._words.visible, "but not to somebody who has gone on")


func _the_cleft_in_the_evening() -> void:
	var gap := _gap("CleftGap")
	for hour: float in [EVENING, NIGHT]:
		_at_time(hour)
		_put(gap.stands[0], "right")
		await _physics(30)
		await _cross(gap, 0)
		await _finish_talk()
		_expect(gap.ledge.has_point(_player().position), "after %d seconds the warm air carries the line up" % hour)
	await _walk_to(CleftGap.STONE + Vector2(0, 24))
	await _press(KEY_F)
	_expect(_main.dialogue.visible and _saved(CleftGap.STONE_READ) == true, "there is a stone to read")
	await _finish_talk()


## In the morning the air no longer rises. Down goes at any hour, on foot and over the line.
func _down_from_the_ledge() -> void:
	_at_time(NIGHT)
	_main.session.save()
	await _start()
	_at_time(DAY)
	var gap := _gap("CleftGap")
	_expect(gap.ledge.has_point(_player().position), "a game that was saved on the ledge goes on there")
	await _drop(gap)
	await _walk_to(HOLLOW_PATH)
	_expect(_player().position.distance_to(HOLLOW_PATH) < 12.0, "from there it is a walk to the path: %s" % _player().position)
	_put(gap.stands[1], "left")
	await _physics(30)
	await _cross(gap, 1)


## The ledge ends at the trees that the roots close. It is no way around them, and neither is
## a game that was closed where the rock is now.
func _walks_against_the_wall() -> void:
	var end: float = _gap("CleftGap").ledge.end.x
	var below: float = _gap("CleftGap").drop_to
	_put(Vector2(end - 30.0, 60.0), "right")
	Input.action_press("move_right")
	await _physics(60)
	Input.action_release("move_right")
	_expect(_player().position.x < end, "the ledge is no way around the roots: %s" % _player().position)
	for inside: Vector2 in [Vector2(2500, 160), Vector2(2230, 60)]:
		_put(inside, "right")
		_main.session.save()
		await _start()
		_expect(not _main.world._is_blocked(_player().position) and _player().position.y >= below, "nobody wakes up inside the rock: %s" % _player().position)


func _with_a_gamepad_and_by_touch() -> void:
	_at_time(DAY)
	var gap := _gap("BankGap")
	_put(gap.stands[0], "right")
	await _physics(30)
	for pressed in [true, false]:
		var button := InputEventJoypadButton.new()
		button.button_index = JOY_BUTTON_A
		button.pressed = pressed
		Input.parse_input_event(button)
		await _settle()
	_expect(not gap.is_ready(), "a gamepad sends the familiar over")
	await _until(func() -> bool: return gap.is_ready(), 900)
	_expect(_player().position == gap.stands[1], "and the player follows")
	await _physics(30)
	var hand := Vector2.ZERO
	for pressed: bool in [true, false, true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = root.get_final_transform() * hand
		touch.pressed = pressed
		Input.parse_input_event(touch)
		await _settle()
		# The first touch only brings the buttons.
		hand = _main.touch_controls._buttons[&"interact"].get_global_rect().get_center()
	_expect(not gap.is_ready(), "a finger does the same")
	await _until(func() -> bool: return gap.is_ready(), 900)
	_expect(_player().position == gap.stands[0], "and the player is back")


# --- Helpers --------------------------------------------------------------------


## Over the gap from this side. Returns how many frames it took.
func _cross(gap: GapFeature, from: int) -> int:
	var clock := _main.session.clock
	_ears.forget()
	await _press(KEY_F)
	_expect(not gap.is_ready() and not _player().input_enabled, "the familiar sets out")
	var before := clock.seconds
	var stages := {}
	var highest := 0.0
	var frames := 0
	while not gap.is_ready() and frames < 1200:
		await physics_frame
		frames += 1
		stages[gap._stage] = true
		highest = maxf(highest, _familiar.FEET.y - _familiar.companion.offset.y)
	_expect(stages.has(GapFeature.Stage.FLYING) and stages.has(GapFeature.Stage.CROSSING) and highest > 10.0, "it flies over, and then the player walks: %s" % [stages.keys()])
	_expect(_ears.heard("world/glide_carries") and _ears.heard("world/line_holds"), "one hears the wind and then the line: %s" % [_ears.sounds])
	_expect(_player().position == gap.stands[1 - from], "the player is on the other side: %s" % _player().position)
	_expect(_player().lift == 0.0 and _player().z_index == 0 and _player().led == Vector2.ZERO, "on their feet")
	_expect(_familiar._sender == null and _familiar.companion.offset == _familiar.FEET and _familiar.companion.z_index == 0, "the familiar as well")
	_expect(clock.seconds - before < 0.1, "no time has passed: %f" % (clock.seconds - before))
	_expect(not _main.world._is_blocked(_player().position), "and nobody stands in anything solid")
	return frames


## Down over the lower edge, with the key alone.
func _drop(gap: GapFeature) -> void:
	Input.action_press("move_down")
	await _until(func() -> bool: return _player().position.y >= gap.drop_to)
	Input.action_release("move_down")
	await _physics(5)
	_expect(gap.is_ready() and _player().input_enabled, "that was all")
	_expect(_player().position.y >= gap.drop_to and not _main.world._is_blocked(_player().position), "walking over the edge leads down: %s" % _player().position)
	_expect(_player().lift == 0.0 and _player().z_index == 0, "to the ground")


## Every place that feet alone come to from here, on a grid.
func _reached(from: Vector2) -> Dictionary[Vector2i, bool]:
	var world := _main.world
	var start := Vector2i(from / GRID)
	var reached: Dictionary[Vector2i, bool] = {start: true}
	var next: Array[Vector2i] = [start]
	var index := 0
	while index < next.size():
		var at := next[index]
		index += 1
		for side in SIDES:
			var cell := at + side
			var place := Vector2(cell * GRID)
			if reached.has(cell) or world._inside_world(place, from) != place or world._is_blocked(place) or world._is_blocked(place - Vector2(side * GRID) / 2):
				continue
			reached[cell] = true
			next.append(cell)
	return reached


func _is_in(reached: Dictionary[Vector2i, bool], place: Vector2) -> bool:
	return reached.keys().any(func(cell: Vector2i) -> bool: return Vector2(cell * GRID).distance_to(place) <= GRID)


func _walks(action: String) -> bool:
	var player := _player()
	var ahead := {"move_down": Vector2(0, 12), "move_up": Vector2(0, -12)}[action] as Vector2
	return player.limit_step(player.position, player.position + ahead) != player.position


func _walk_to(place: Vector2) -> void:
	for step in 900:
		var way := place - _player().position
		for action: String in ["move_left", "move_right", "move_up", "move_down"]:
			Input.action_release(action)
		if way.length() < 8.0:
			break
		if absf(way.x) > 4.0:
			Input.action_press("move_right" if way.x > 0.0 else "move_left")
		if absf(way.y) > 4.0:
			Input.action_press("move_down" if way.y > 0.0 else "move_up")
		await physics_frame
	for action: String in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(action)
	await _physics(2)


func _gap(id: String) -> GapFeature:
	return _main.world.get_node(id)


func _player() -> PlayerController:
	return _main.world.player


func _put(place: Vector2, facing: String) -> void:
	_main.world.place_player(place)
	_player().face(facing)


func _mark() -> Vector2:
	return _main.world.mark_place()


func _count(item: StringName) -> int:
	var entry := _main.session.inventory.find_entry(item)
	return entry.quantity if entry != null else 0


func _at_time(seconds: float) -> void:
	_main.session.clock.day = 1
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
	_lesson = _main.world.get_node("AirLesson")


func _fact(id: StringName) -> bool:
	return _main.session.world_state.get_fact(id) == true


func _saved(id: StringName) -> Variant:
	return SaveStore.new(_path).load_save().world.get_fact(id)


func _finish_talk() -> void:
	for press in 12:
		if not _main.dialogue.visible:
			return
		await _press(KEY_F)
	_expect(false, "the talk comes to an end")


func _until(reached: Callable, most := 720) -> void:
	for frame in most:
		if reached.call():
			return
		await physics_frame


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

## Whoever has just talked answers the same player again only a moment later.
func _moment() -> void:
	for frame in ceili(ExplorationWorld.TALKED_SECONDS * 60) + 1:
		await process_frame
