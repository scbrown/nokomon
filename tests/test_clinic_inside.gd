extends SceneTree
## Plays the main scene with a temporary save: into the clinic, healing in the
## nests, out to two friends in the sanctuary, back to the door, waking beside the
## bed, and a restart from inside.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const DOOR := ExplorationWorld.CLINIC_DOOR
const Area := ClinicInside.Area
## Far more seconds than a fade and the way through a door take.
const DOOR_LIMIT := 10.0

var failures := 0
var _folder: DirAccess
var _path: String
var _main: Main
var _clinic: WorldFeature
var _inside: ClinicInside


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_folder = DirAccess.create_temp("nokomon_clinic_inside_test")
	_path = _folder.get_current_dir().path_join("save.json")
	await _start()
	_check_layout()
	await _go_in()
	await _heal()
	await _sanctuary()
	await _rest_on_straw()
	await _go_out()
	await _wake_and_restart()
	_main.free()
	_folder = null
	print("clinic inside: %d failure(s)" % failures)
	quit(1 if failures else 0)


## Everything the player needs can be walked to, and nobody arrives in a wall.
func _check_layout() -> void:
	var room := _reachable(ClinicInside.BY_FRONT_DOOR)
	var sanctuary := _reachable(ClinicInside.BY_BACK_STEP)
	_expect(not room.is_empty() and not sanctuary.is_empty(), "both parts have ground to walk on")
	for place: Vector2 in [ClinicInside.BY_FRONT_DOOR, ClinicInside.BY_BACK_DOOR, ClinicInside.BEDSIDE]:
		_expect(_is_near_any(place, room), "%s is a free place in the room" % place)
	_expect(_is_near_any(ClinicInside.BY_BACK_STEP, sanctuary), "the back step is free")
	for zone: Rect2 in [ClinicInside.FRONT_MAT, ClinicInside.BACK_DOORWAY, ClinicInside.DOCTOR_REACH]:
		_expect(room.any(func(place: Vector2) -> bool: return zone.has_point(place)), "%s can be reached" % zone)
	for zone: Rect2 in [ClinicInside.BACK_STEP, ClinicInside.SHELTER_REACH] + ClinicInside.STRAW_REACH:
		_expect(sanctuary.any(func(place: Vector2) -> bool: return zone.has_point(place)), "%s can be reached" % zone)
	for thing in ClinicInside.SOLID:
		var middle := thing.get_center()
		_expect(not room.has(middle.snappedf(4)) and not sanctuary.has(middle.snappedf(4)), "%s is solid" % thing)


func _go_in() -> void:
	var player := _main.world.player
	_main.world.place_player(DOOR + Vector2(0, 76))
	await _physics(4)
	await _press(KEY_F)
	_expect(_area() == Area.OUTSIDE and _clinic._shade.color.a == 0.0, "the door is out of reach")
	# The key at the door.
	_main.world.place_player(DOOR + Vector2(20, 30))
	await _physics(4)
	await _press(KEY_F)
	_expect(_area() == Area.OUTSIDE, "the screen fades first")
	Input.action_press("move_left")
	var before := player.position
	await _physics(4)
	_expect(player.position == before, "nobody walks away in the fade")
	Input.action_release("move_left")
	await _through_the_door()
	_expect(_area() == Area.ROOM and _clinic._shade.color.a == 0.0, "the player is in the room")
	_expect(player.input_enabled and not _main.dialogue.visible, "and may walk")
	_expect(_familiar_gap() < 100.0, "the familiar comes along: %s" % _familiar_gap())

	# The wild creatures rest, wherever they are.
	var places := _wild_places()
	await _walk("move_left", 1.5)
	_expect(_wild_places() == places, "creatures outside rest")
	var left := (player.position - ClinicInside.ORIGIN) / ClinicInside.PIXEL
	_expect(left.x > 150 and left.x < 165, "the nest is in the way: %s" % left)
	_expect(_familiar_gap() < 100.0, "the familiar follows: %s" % _familiar_gap())

	# Out over the mat and in again, only by walking.
	player.position = ClinicInside.at(ClinicInside.BY_FRONT_DOOR)
	await _walk("move_down", 0.3)
	await _through_the_door()
	_expect(player.position.distance_to(DOOR) < 40 and _area() == Area.OUTSIDE, "the mat leads to the door: %s" % player.position)
	await _seconds(1.0)
	_expect(_wild_places() != places, "creatures outside are awake again")
	_main.world.place_player(DOOR + Vector2(0, 30))
	await _physics(2)
	await _walk("move_up", 0.4)
	await _through_the_door()
	_expect(_area() == Area.ROOM, "the door opens to whoever walks up to it")


func _heal() -> void:
	var session := _main.session
	session.world_state.set_fact(_clinic.LETTER_CAME, true)
	var player := _main.world.player
	player.position = ClinicInside.at(Vector2(218, 276))
	await _physics(4)
	await _press(KEY_F)
	_expect(_main.dialogue.visible and _main.dialogue._speaker.text == "Doctor", "the doctor answers")
	var healthy: String = _main.dialogue._message.text
	_expect(_inside._patients.is_empty(), "a healthy party stays out of the nests")
	await _press(KEY_F)
	_expect(not _main.dialogue.visible, "one line")

	for id: StringName in [&"mossling", &"cindervole", &"gloamoth"]:
		session.party.append(CreatureInstance.new(ContentCatalog.creature(id), 4))
	session.party[0].receive_damage(3)
	session.party[1].receive_damage(999)
	session.party[3].status = &"scorched"
	var satchel := session.inventory.entries().size()
	# Whoever has just talked answers again a moment later.
	await _seconds(ExplorationWorld.TALKED_SECONDS)
	await _press(KEY_F)
	_expect(_main.dialogue._message.text != healthy, "another line")
	_expect(_in_nests() == [session.party[0], session.party[1]], "two who need care lie in the nests")
	_expect(session.needs_care(), "they are being healed")
	await _press(KEY_F)
	_expect(_in_nests() == [session.party[3]], "then the third; the healthy one does not")
	await _press(KEY_F)
	_expect(_in_nests().is_empty() and not session.needs_care(), "then all are well and up again")
	_expect(_main.dialogue.visible, "the doctor says so")
	await _press(KEY_F)
	_expect(not _main.dialogue.visible and player.input_enabled, "the player may go on")
	_expect(session.inventory.entries().size() == satchel, "it is free")
	for tick in roundi(DOOR_LIMIT * 60.0):
		if _clinic._camera.offset == Vector2.ZERO:
			break
		await _physics(1)
	_expect(_clinic._camera.offset == Vector2.ZERO, "the view is back")
	var saved := SaveStore.new(_path).load_save()
	_expect(saved != null and saved.party[1].current_hp == saved.party[1].max_hp(), "and it is saved")
	_expect(saved != null and saved.player_position == DOOR, "the save continues at the door")


func _sanctuary() -> void:
	var session := _main.session
	var player := _main.world.player
	var tuft := CreatureInstance.new(ContentCatalog.creature(&"mossling"), 3, "Tuft")
	tuft.wear(&"copper_goggles")
	var big := CreatureInstance.new(ContentCatalog.creature(&"ampust"), 3, "Grandfather")
	session.sanctuary.append_array([tuft, big])
	session.friends_changed.emit()
	player.position = ClinicInside.at(ClinicInside.BY_BACK_DOOR + Vector2(0, 8))
	await _walk("move_up", 0.4)
	await _through_the_door()
	_expect(_area() == Area.SANCTUARY, "the green door leads to the sanctuary")
	_expect(_familiar_gap() < 100.0, "with the familiar")
	_expect(_inside.guests.map(func(guest: ClinicGuest) -> CreatureInstance: return guest.friend) == [tuft, big], "both friends are there")
	if _inside.guests.size() != 2:
		return
	_expect(_inside.guests[0].cosmetics == tuft.cosmetics, "in what they wear")
	var drawn := _inside.guests[1]._used_rect().size * _inside.guests[1]._pixel_scale()
	var height := drawn.y * _inside.guests[1].scale.y
	_expect(height > 70.0 and height <= ClinicGuest.LONGEST, "a large friend fits in: %s" % height)

	# They walk about, but stay on open ground.
	var walked := {}
	for step in 60:
		await _physics(20)
		for guest in _inside.guests:
			var place := (guest.feet() - ClinicInside.ORIGIN) / ClinicInside.PIXEL
			walked[guest] = (walked.get(guest, []) as Array) + [place.round()]
			_expect(ClinicInside.PADDOCK.grow(0.1).has_point(place), "%s stays in the fence: %s" % [guest.friend.nickname, place])
			_expect(not ClinicInside.SOLID.any(func(thing: Rect2) -> bool: return thing.has_point(place)), "and off the furniture: %s" % place)
	for guest: ClinicGuest in walked:
		_expect(walked[guest].min() != walked[guest].max(), "%s walks about" % guest.friend.nickname)

	# Each says something under its own name.
	for guest in _inside.guests:
		player.position = guest.feet() + Vector2(0, 20)
		await _physics(1)
		await _press(KEY_F)
		_expect(_main.dialogue.visible and _main.dialogue._speaker.text == guest.friend.nickname, "%s answers" % guest.friend.nickname)
		_expect(_main.dialogue._message.text.contains(guest.friend.nickname), "with a line")
		_expect(_main.dialogue._message.text.contains("shelter"), "that says where it can be asked to come along")
		_expect(not _main.battle.visible, "and does not battle")
		var stood := guest.feet()
		await _physics(30)
		_expect(guest.feet() == stood, "standing still meanwhile")
		await _press(KEY_F)

	for behavior: String in _clinic.GREETINGS:
		for line: String in _clinic.GREETINGS[behavior]:
			_expect(line.contains("shelter"), "%s: %s" % [behavior, line])

	# Who leaves or changes clothes does so at once.
	_expect(session.exchange(session.party.size(), 1), "one friend comes along")
	session.dress(tuft, &"green_neckerchief")
	_expect(_inside.guests.size() == 1 and _inside.guests[0].cosmetics.size() == 2, "the sanctuary is up to date")

	# The one place that changes the party.
	_inside.guests[0].stand_at(ClinicInside.at(Vector2(340, 120)))
	player.position = ClinicInside.at(Vector2(70, 18))
	await _physics(2)
	await _press(KEY_F)
	_expect(_main.party_screen.visible and _main.party_screen._mode == PartyScreen.Mode.SANCTUARY, "the shelter opens the party screen")
	await _press(KEY_ESCAPE)
	_expect(not _main.party_screen.visible and player.input_enabled, "and the player may go on")


## The party rests among the friends who live here, as well as at the doctor's.
func _rest_on_straw() -> void:
	var session := _main.session
	var player := _main.world.player
	var by_straw := ClinicInside.at(Vector2(196, 72))
	player.position = by_straw
	_inside.guests[0].stand_at(ClinicInside.at(Vector2(330, 120)))
	await _press(KEY_F)
	_expect(_main.dialogue.visible and session.patients().is_empty(), "nobody needs a rest")
	await _press(KEY_F)
	_expect(not _main.dialogue.visible and _inside._resting.is_empty(), "so nothing happens")

	session.party[0].receive_damage(3)
	session.party[1].receive_damage(999)
	session.party[2].has_tended = true
	session.party[3].status = &"scorched"
	DirAccess.remove_absolute(_path)
	await _seconds(ExplorationWorld.TALKED_SECONDS)
	await _press(KEY_F)
	await _press(KEY_F)
	_expect(not _main.dialogue.visible and session.party[1].is_fainted(), "the first answer changes nothing")
	await _seconds(ExplorationWorld.TALKED_SECONDS)
	await _press(KEY_F)
	await _press(KEY_S)
	await _press(KEY_F)
	_expect(_main.dialogue.visible and _main.dialogue._message.text.contains(session.party[0].nickname), "they lie down: %s" % _main.dialogue._message.text)
	await _fade_ends()
	_expect(_inside._resting.map(func(friend: ClinicGuest) -> CreatureInstance: return friend.friend) == session.party, "all of them")
	for friend in _inside._resting:
		var place := (friend.feet() - ClinicInside.ORIGIN) / ClinicInside.PIXEL
		_expect(ClinicInside.PADDOCK.grow(12).has_point(place), "%s lies inside the fence: %s" % [friend.friend.nickname, place])
		_expect(place.y <= 72 + ClinicInside.LYING_BELOW, "not behind the words: %s" % place)
		for other: Vector2 in [player.position, _inside.guests[0].feet()] + _inside._resting.map(func(one: ClinicGuest) -> Vector2: return one.feet()):
			var room := ((other - friend.feet()) / ClinicInside.PIXEL / ClinicInside.LYING_ROOM).length()
			_expect(other == friend.feet() or room >= 0.99, "and on nobody: %s" % room)
	_expect(_clinic._shade.color.a > 0.3 and _clinic._shade.color.a < 0.8, "it is dusk: %s" % _clinic._shade.color.a)
	_expect(session.needs_care() and not player.input_enabled, "they are resting")
	await _press(KEY_F)
	await _press(KEY_F)
	_expect(not session.needs_care() and not session.party[2].has_tended, "then all are well, and can tend again")
	await _fade_ends()
	_expect(_inside._resting.is_empty() and _clinic._shade.color.a == 0.0, "and up")
	await _press(KEY_F)
	_expect(not _main.dialogue.visible and player.input_enabled, "the player may go on")
	var saved := SaveStore.new(_path).load_save()
	_expect(saved != null and saved.party[1].current_hp == saved.party[1].max_hp(), "it is saved")


func _go_out() -> void:
	var player := _main.world.player
	player.position = ClinicInside.at(ClinicInside.BY_BACK_STEP)
	await _physics(2)
	await _walk("move_down", 0.3)
	await _through_the_door()
	_expect(_area() == Area.ROOM, "back through the wall into the room")
	# Whoever has just come in can turn round and use the key.
	player.position = ClinicInside.at(ClinicInside.BY_BACK_DOOR)
	await _physics(2)
	await _press(KEY_F)
	await _through_the_door()
	_expect(_area() == Area.SANCTUARY, "the back door answers the key where one comes in")
	_expect(not _main.dialogue.visible, "and nobody else does")
	# The same holds for every door.
	for way: Array in [
		[ClinicInside.BY_FRONT_DOOR, ClinicInside.FRONT_MAT], [ClinicInside.BY_BACK_DOOR, ClinicInside.BACK_DOORWAY],
		[ClinicInside.BY_BACK_STEP, ClinicInside.BACK_STEP],
	]:
		_expect(way[1].has_point(way[0]), "the door at %s answers where one comes in" % way[0])
	player.position = ClinicInside.at(ClinicInside.BY_FRONT_DOOR)
	await _physics(2)
	await _press(KEY_F)
	await _through_the_door()
	_expect(player.position == DOOR, "the key on the mat works, too")
	_expect(_clinic._camera.limit_right == ExplorationWorld.WORLD_SIZE.x and _clinic._camera.limit_top == 0, "the camera is back in the world")
	_expect(_familiar_gap() < 100.0, "and the familiar")

	# Whatever puts the player elsewhere also ends the visit.
	_clinic.wake_up()
	_main.world.place_player(Vector2(1130, 460))
	await _physics(2)
	_expect(player.position == Vector2(1130, 460), "put into the world, they stay there: %s" % player.position)
	_expect(not player.indoor_limits.is_valid() and _main.world._wild.is_physics_processing(), "moved out of the clinic")


func _wake_and_restart() -> void:
	_main.session.party[0].receive_damage(5)
	_main._wake_at_clinic("Nobody can battle.")
	await _settle()
	_expect(_main.world.player.position == ClinicInside.at(ClinicInside.BEDSIDE), "the player wakes beside the bed")
	_expect(not _main.session.needs_care(), "with a healed party")
	while _main.dialogue.visible:
		await _press(KEY_F)
	await _walk("move_right", 0.5)
	_expect(_main.world.player.position.x > ClinicInside.at(ClinicInside.BEDSIDE).x + 60, "and can walk")
	_expect(_main.session.save(), "saving inside")
	_main.free()

	await _start()
	var player := _main.world.player
	_expect(player.position == DOOR and _area() == Area.OUTSIDE, "continues at the door: %s" % player.position)
	_expect(_main.session.sanctuary.size() == 1, "with the friend in the sanctuary")
	await _walk("move_down", 0.5)
	_expect(player.position.y > DOOR.y + 60, "and can walk there: %s" % player.position)


## Every place on a grid of four source pixels that can be walked to from here.
func _reachable(from: Vector2) -> Array[Vector2]:
	var start := from.snappedf(4)
	var found: Dictionary[Vector2, bool] = {start: true}
	var open: Array[Vector2] = [start]
	while not open.is_empty():
		var place: Vector2 = open.pop_back()
		for step: Vector2 in [Vector2(4, 0), Vector2(-4, 0), Vector2(0, 4), Vector2(0, -4)]:
			var next := place + step
			if found.has(next):
				continue
			if _inside.limit_step(ClinicInside.at(place), ClinicInside.at(next)).is_equal_approx(ClinicInside.at(next)):
				found[next] = true
				open.append(next)
	return found.keys()


func _is_near_any(place: Vector2, places: Array[Vector2]) -> bool:
	if ClinicInside.SOLID.any(func(thing: Rect2) -> bool: return thing.has_point(place)):
		return false
	return places.any(func(other: Vector2) -> bool: return other.distance_to(place) < 6.0)


func _in_nests() -> Array:
	return _inside._patients.map(func(patient: ClinicGuest) -> CreatureInstance: return patient.friend)


func _wild_places() -> Array:
	return _main.world._creatures.map(func(creature: VisibleCreature) -> Vector2: return creature.feet())


func _familiar_gap() -> float:
	return _main.world.get_node("Familiar").companion.position.distance_to(_main.world.player.position)


func _area() -> Area:
	return ClinicInside.area_at(_main.world.player.position)


func _start() -> void:
	_main = load("res://src/main/main.tscn").instantiate()
	# The familiar is named already, so there is no opening scene.
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	_main.save_store = SaveStore.new(_path)
	root.add_child(_main)
	await _settle()
	_clinic = _main.world.get_node("Clinic")
	_inside = _clinic.inside


func _walk(action: String, seconds: float) -> void:
	Input.action_press(action)
	await _seconds(seconds)
	Input.action_release(action)
	await _physics(2)


## Until the player has arrived and the view is clear again.
func _through_the_door() -> void:
	for tick in roundi(DOOR_LIMIT * 60.0):
		if not _clinic._is_fading and _clinic._shade.color.a == 0.0:
			return
		await _physics(1)
	_expect(false, "the fade ends")


## It is as dark, or as light, as it will be.
func _fade_ends() -> void:
	for tick in roundi(DOOR_LIMIT * 60.0):
		if not _clinic._fade.is_running():
			return
		await _physics(1)
	_expect(false, "the fade ends")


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


## Of the game, not of the clock.
func _seconds(seconds: float) -> void:
	await _physics(roundi(seconds * 60.0))
	await process_frame


func _physics(frames: int) -> void:
	for frame in frames:
		await physics_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
