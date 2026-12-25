extends SceneTree
## The hours of the people: the rules of PeopleDay alone, then the main scene with a
## temporary save. Everybody can be asked at every hour and in the rain, nobody jumps or is
## gone in sight, and the lit windows are those with somebody behind them.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const TownWater := preload("res://src/world/features/town_water.gd")
const FarmFolk := preload("res://src/world/features/farm_folk.gd")
const OldPath := preload("res://src/world/features/old_path.gd")
const Rival := preload("res://src/world/features/rival.gd")
const Milliner := preload("res://src/world/features/milliner.gd")
const Icehouse := preload("res://src/world/features/icehouse.gd")
const Where := PeopleDay.Where
## Walking, nobody covers more than this in a second.
const FASTEST := 100.0
const STEP := 0.05
## After four days the showers begin again.
const DAYS := 4
## Everybody is asked this often in each of them, at odd times, and on the way as well.
const ASKED_EVERY := 97.0
## Seen from whoever is asked: straight on, or a little from one side.
const ASKED_FROM: Array[Vector2] = [Vector2(0, 33), Vector2(15, 43), Vector2(-15, 43)]

var failures := 0
var main: Main
var _folder: DirAccess
var _path: String


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	# Whoever is far outside the view is not moved.
	root.size = Vector2i(1280, 720)
	_test_days()
	_test_two_clocks()
	_folder = DirAccess.create_temp("nokomon_people_day")
	_path = _folder.get_current_dir().path_join("save.json")
	await _test_ways()
	await _test_everybody_at_every_hour()
	await _test_gifts_at_the_door()
	await _test_the_rain_fits()
	await _test_decision_at_night()
	await _test_seen_walking()
	await _test_windows()
	_folder = null
	print("people's day: %d failure(s)" % failures)
	quit(1 if failures else 0)


# --- Rules ---


## What was found for one clock is never told to another one, or for another moment.
func _test_two_clocks() -> void:
	var one := WorldClock.new()
	var other := WorldClock.new()
	other.day = 2
	var same := true
	for index in 200:
		one.seconds = index * 4.0
		other.seconds = fmod(index * 4.0 + 100.0 * (index % 2), 800.0)
		for id in PeopleDay.PEOPLE:
			for clock: WorldClock in [one, other, one]:
				var told := PeopleDay.step_of(id, clock)
				var fresh := PeopleDay._find_step(id, clock)
				same = same and told.where == fresh.where and told.place == fresh.place and told.facing == fresh.facing and told.home == fresh.home and told.to_door == fresh.to_door
	_expect(same, "two clocks do not get into each other's way")


func _test_days() -> void:
	for id in PeopleDay.PEOPLE:
		var clock := WorldClock.new()
		var before := PeopleDay.step_of(id, clock)
		_expect(before.where == Where.OUT, "a new game finds the %s in the open" % id)
		var seen := {}
		var jumped := false
		var vanished := false
		while clock.day <= DAYS:
			clock.advance(STEP)
			var step := PeopleDay.step_of(id, clock)
			jumped = jumped or step.place.distance_to(before.place) > FASTEST * STEP
			if step.is_inside() != before.is_inside():
				var on_the_way := before if step.is_inside() else step
				vanished = vanished or not on_the_way.is_walking() or on_the_way.to_door > FASTEST * STEP
			seen.get_or_add(step.where, {})[clock.part()] = true
			if clock.is_raining() and clock.seconds > clock.shower().x + 20.0 and clock.seconds < clock.shower().y:
				_expect_once(step.where != Where.OUT, "the %s does not stand in the rain" % id)
			before = step
		_expect(not jumped, "the %s walks and never jumps" % id)
		_expect(not vanished, "the %s goes in and comes out through a door" % id)
		_expect(seen.has(Where.OUT) and seen.has(Where.WALKS), "the %s is out, and on the way at times" % id)
		_expect(seen.has(Where.INSIDE) != seen.has(Where.SHELTERED), "the %s goes in, or stands under something" % id)
	var night := WorldClock.new()
	night.seconds = 650.0
	var out := PeopleDay.PEOPLE.keys().filter(func(id: StringName) -> bool: return PeopleDay.step_of(id, night).where == Where.OUT)
	_expect(out == [&"orchardist"], "at night only the orchard keeper waits outside: %s" % [out])
	_expect(PeopleDay.lit_homes(night, WorldState.new()).size() == 5, "and five homes are lit")
	var facts := WorldState.new()
	facts.set_fact(WaterDecision.FACT, WaterDecision.POOL)
	_expect(PeopleDay.MILL_HOUSE not in PeopleDay.lit_homes(night, facts), "but not that of the mill keeper who has left")


# --- In the world ---


## No way goes through a wall, and the player can stand where one knocks.
func _test_ways() -> void:
	await _start()
	for id in PeopleDay.PEOPLE:
		for key: String in ["way", "rain"]:
			var way: Array = PeopleDay.PEOPLE[id].get(key, [])
			for index in range(1, way.size()):
				for part in 21:
					var place: Vector2 = way[index - 1].lerp(way[index], part / 20.0)
					var is_door := index == way.size() - 1 and place.distance_to(way[-1]) < 20.0
					_expect(is_door or not main.world._is_blocked(place), "the way of the %s is free at %s" % [id, place])
	main.free()


## Somebody else may stand nearer, so each is asked from their own side.
func _test_everybody_at_every_hour() -> void:
	for goes_to: String in [WaterDecision.UNDECIDED, WaterDecision.TOWN]:
		await _start(goes_to)
		var town := main.world.get_node("TownWater")
		var farm := main.world.get_node("FarmFolk")
		var asked := 0
		var parts := {}
		for turn in int(DAYS * WorldClock.DAY_SECONDS / ASKED_EVERY):
			_set_time(1, 0.0)
			main.session.clock.advance(turn * ASKED_EVERY)
			var hour := "day %d, %d" % [main.session.clock.day, main.session.clock.seconds]
			parts[[main.session.clock.part(), main.session.clock.is_raining()]] = true
			for id in PeopleDay.PEOPLE:
				var is_farm: bool = FarmFolk.PEOPLE.has(String(id))
				var speaker: String = FarmFolk.PEOPLE[String(id)].name if is_farm else (TownWater.MILL_KEEPER if id == TownWater.KEEPER else String(id).capitalize())
				var lines: PackedStringArray
				if id != TownWater.KEEPER:
					lines = (farm if is_farm else town).lines_of(id)
				elif goes_to == WaterDecision.TOWN:
					lines = TownWater.MILL_WAIT
				else:
					lines = TownWater.MILL_NEED
				var said := await _ask((farm if is_farm else town).place_of(id) + ASKED_FROM[turn % ASKED_FROM.size()], speaker)
				_expect(_contains_all(said, lines), "%s: the %s says all of it: %s" % [hour, id, said])
				asked += 1
			if turn % 4 == 0:
				_expect(not (await _ask(Icehouse.KEEPER + Vector2(0, 30), Icehouse.SPEAKER)).is_empty(), hour + ": the ice keeper answers")
				_expect(not (await _ask(Milliner.FEET + Vector2(0, 30), Milliner.SPEAKER)).is_empty(), hour + ": the milliner answers")
				_expect(not (await _ask(main.world.get_node("Rival")._corin.position - Vector2(50, 0), Rival.SPEAKER)).is_empty(), hour + ": Corin answers")
				_expect(not (await _ask(ClinicInside.at(ClinicInside.DOCTOR_REACH.get_center()), "Doctor")).is_empty(), hour + ": the doctor answers")
		_expect(parts.size() == 6, "by day, in the evening and at night, dry and wet: %d" % parts.size())
		_expect(asked > 200, "all were asked: %d" % asked)
		main.free()


## All that is said from here to a player who presses the key, or nothing if it is not them.
func _ask(place: Vector2, speaker: String) -> PackedStringArray:
	main.world.player.position = place
	main.world.player.face("up")
	_expect(main.world.mark_place() != WorldFeature.NOBODY, "%s: a mark hangs there" % speaker)
	main.world.try_interact()
	var said: PackedStringArray = []
	if main.dialogue.visible and main.dialogue._speaker.text.is_empty():
		# Whoever is disappointed says nothing at first, see Remembrance, and answers when asked again.
		await _press(KEY_F)
		# A moment later, as whoever has just talked answers again only then.
		for frame in ceili(ExplorationWorld.TALKED_SECONDS * 60) + 1:
			await process_frame
		main.world.try_interact()
	if not main.dialogue._speaker.text.begins_with(speaker):
		_expect(false, "not the %s but %s" % [speaker, main.dialogue._speaker.text])
	for line in 12:
		if not main.dialogue.visible:
			break
		said.append(main.dialogue._message.text)
		if main.dialogue._options.get_child_count() > 0:
			main.dialogue._answered.emit(0)
		else:
			await _press(KEY_F)
	_expect(not main.dialogue.visible, "%s comes to an end" % speaker)
	return said


static func _contains_all(said: PackedStringArray, lines: PackedStringArray) -> bool:
	return not lines.is_empty() and Array(lines).all(func(line: String) -> bool: return line in said)


## What belongs to somebody else's story is handed over at the door as well.
func _test_gifts_at_the_door() -> void:
	for moment: Vector2 in [Vector2(1, 650), Vector2(2, 180)]:
		await _start(WaterDecision.TOWN)
		_set_time(int(moment.x), moment.y)
		main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 3))
		main.session.world_state.set_fact(TownWater.TREAT_READY, true)
		var town := main.world.get_node("TownWater")
		for gift: Array in [["porter", &"bowler_hat"], ["elder", &"knitted_scarf"]]:
			_expect(town._folk.step_of(gift[0]).is_inside(), "the %s is inside" % gift[0])
			await _ask(town.place_of(gift[0]) + Vector2(0, 33), gift[0].capitalize())
			_expect(main.session.inventory.find_entry(gift[1]) != null, "and gives the %s at the door" % gift[1])
		await _ask(town.place_of(TownWater.KEEPER) + Vector2(0, 33), TownWater.MILL_KEEPER)
		_expect(not main.session.world_state.get_fact(TownWater.TREAT_READY), "so does the mill keeper with the biscuit")
		main.free()
	await _start()
	_set_time(1, 650.0)
	var note := await _ask(TownWater.MILL_DOOR + Vector2(0, 33), "Note on the door")
	_expect(note == TownWater.MILL_AT_NIGHT, "at night a note at the mill says where to knock")
	main.free()


## In the rain nobody speaks of flour or barley that is not there.
func _test_the_rain_fits() -> void:
	for goes_to: String in [WaterDecision.UNDECIDED, WaterDecision.TOWN]:
		await _start(goes_to)
		_set_time(2, 180.0)
		var town := main.world.get_node("TownWater")
		var said := await _ask(town.place_of(TownWater.KEEPER) + Vector2(0, 33), TownWater.MILL_KEEPER)
		var has_flour := goes_to == WaterDecision.TOWN
		_expect(said[0] == (TownWater.AT_THE_DOOR.mill_keeper[0] if has_flour else TownWater.RAIN_ON_A_DRY_MILL), "the mill keeper in the rain, with the water at '%s': %s" % [goes_to, said[0]])
		main.free()
	for goes: String in PathDecision.ANSWERS:
		await _start(WaterDecision.TOWN)
		main.session.world_state.set_fact(PathDecision.FACT, goes)
		_set_time(2, 180.0)
		var farm := main.world.get_node("FarmFolk")
		var said := await _ask(farm.place_of(&"farmer") + Vector2(0, 33), "Farmer")
		_expect(("barley likes" in said[0]) == (goes != PathDecision.THROUGH), "the farmer in the rain, after '%s': %s" % [goes, said[0]])
		main.free()


## Both sides, the third idea and its props, and the gate, all in one night.
func _test_decision_at_night() -> void:
	await _start(WaterDecision.TOWN)
	_set_time(1, 650.0)
	var facts := main.session.world_state
	var farm := main.world.get_node("FarmFolk")
	for id: StringName in [&"farmer", &"orchardist"]:
		await _ask(farm.place_of(id) + Vector2(0, 33), FarmFolk.PEOPLE[String(id)].name)
	_expect(PathDecision.is_heard(facts), "both sides can be heard at night")
	facts.set_fact(PathDecision.HERD_SEEN, true)
	await _ask(farm.place_of(&"farmhand") + Vector2(0, 33), FarmFolk.PEOPLE.farmhand.name)
	_expect(facts.get_fact(PathDecision.LANE_IDEA), "and the farmhand tells of the lane in the door of the barn")
	_expect(farm._may_ask_for_props(), "the orchard keeper can be asked for the trees")
	var said := await _ask(FarmsLayout.at(OldPath.GATE) + Vector2(0, 45), OldPath.SPEAKER)
	_expect(OldPath.QUESTION in said, "the gate asks its question")
	main.free()


## The pictures follow the rules: nobody is gone or somewhere else from one frame to the next.
func _test_seen_walking() -> void:
	await _start()
	var folk: Folk = main.world.get_node("TownWater")._folk
	main.world.place_player(Vector2(330, 480))
	for case: Array in [[1, 389.0, 12.0], [1, 530.0, 10.0], [2, 428.0, 6.0], [2, 477.0, 12.0], [2, 507.0, 14.0], [1, 744.0, 32.0]]:
		_set_time(case[0], case[1])
		await _frames(3)
		var walked := {}
		var before := {}
		for frame in int(case[2] * 60):
			await physics_frame
			await process_frame
			for id in folk._people:
				var sprite: AnimatedSprite2D = folk._people[id]
				var now := [sprite.position, sprite.visible and sprite.modulate.a > 0.0]
				if before.has(id) and WorldArt.is_near_view(sprite, sprite.position, 0.0):
					_expect_once(now[0].distance_to(before[id][0]) <= 6.0, "%s: the %s jumps" % [case, id])
					_expect_once(now[1] == before[id][1] or folk.step_of(id).to_door < 6.0 or folk.step_of(id).is_inside(), "%s: the %s is gone in sight" % [case, id])
					if sprite.animation.begins_with("walk"):
						walked[id] = true
				before[id] = now
		_expect(not walked.is_empty(), "%s: somebody was seen walking" % [case])
	# Time stands still while the player talks, and so does whoever is on the way.
	_set_time(2, 432.0)
	await _frames(3)
	_expect(folk._people[&"elder"].animation.begins_with("walk"), "the elder is on the way home")
	await _press_beside(folk._people[&"elder"].position)
	_expect(main.dialogue.visible and main.dialogue._speaker.text == "Elder", "and can be spoken to there")
	var place: Vector2 = folk._people[&"elder"].position
	await _frames(30)
	_expect(folk._people[&"elder"].animation == &"idle_down" and folk._people[&"elder"].position == place, "stands and looks at the player: %s, %s" % [folk._people[&"elder"].animation, folk._people[&"elder"].position - place])
	main.free()


func _press_beside(place: Vector2) -> void:
	main.world.player.position = place + Vector2(0, 30)
	await _press(KEY_F)


func _test_windows() -> void:
	await _start()
	var scenery := main.world._scenery
	for case: Array in [[1, 200.0, false], [1, 650.0, true], [2, 180.0, true], [2, 300.0, false]]:
		_set_time(case[0], case[1])
		await _frames(3)
		var pictures := scenery._houses.values().map(func(house: Sprite2D) -> String: return house.texture.resource_path)
		pictures.append(main.world.get_node("Farms").scenery._house.texture.resource_path.replace("house.png", "house_lit.png"))
		for picture: String in pictures.slice(0, 1) + pictures.slice(2):
			_expect(picture.contains("_lit") == case[2], "%s: %s" % [case, picture])
		_expect(main.world.get_node("TownWater")._cab.visible == case[2], "%s: the lantern in the cab" % [case])
		var daylight := main.world.get_node("Daylight")
		var picture: Image = (daylight._shade_material.get_shader_parameter("farm_lamps") as Texture2D).get_image()
		var is_painted := picture.get_used_rect().has_area() and not picture.get_data().count(0) == picture.get_data().size()
		_expect(is_painted == case[2], "%s: light from the farmhouse" % [case])
		_expect(daylight._is_reached(daylight.square_at(FarmsLayout.at(Vector2(800, 190)))) == case[2], "%s: is let through" % [case])
	main.free()


# --- Helpers ---


func _start(goes_to := WaterDecision.UNDECIDED) -> void:
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)
	main = load("res://src/main/main.tscn").instantiate()
	main.save_store = SaveStore.new(_path)
	var facts := main.session.world_state
	facts.set_fact(&"familiar_name", "Wick")
	facts.set_fact(FarmsLayout.FOUND, true)
	if not goes_to.is_empty():
		facts.set_fact(WaterDecision.FACT, goes_to)
	root.add_child(main)
	await _frames(3)


func _set_time(day: int, seconds: float) -> void:
	main.session.clock.day = day
	main.session.clock.seconds = seconds
	main.session.clock.turned.emit()


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


var _told := {}


## For what would fail again in every frame.
func _expect_once(condition: bool, message: String) -> void:
	if not condition and not _told.has(message):
		_told[message] = true
		_expect(false, message)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1
