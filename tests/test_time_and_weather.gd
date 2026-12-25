extends SceneTree
## The hours and the rain: the rules of the clock alone, then the main scene with a
## temporary save. Everybody can be met within one day, the story answers at every hour,
## the save keeps the time, and the bed leads to the morning or the evening.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Part := WorldClock.Part
const State := CreatureBehavior.State
const TownWater := preload("res://src/world/features/town_water.gd")
const HollowDark := preload("res://src/world/features/hollow_dark.gd")
const Weather := preload("res://src/world/features/weather.gd")
## Day and seconds.
const PLAIN_DAY := Vector2(1, 100)
const EVENING_RAIN := Vector2(1, 450)
const NIGHT_RAIN := Vector2(3, 620)
const MOMENTS: Array[Vector2] = [PLAIN_DAY, EVENING_RAIN, NIGHT_RAIN]
## Where the story answers from one place: Corin, a snag of the pool, the burrow, the webbed
## prints, the guardian. Whoever goes home in the evening is in test_people_day.gd.
const STORY: Array[Vector2] = [
	Vector2(960, 501),
	Vector2(1560, 790), Vector2(1872, 720), Vector2(2360, 520),
	Vector2(954, 770),
]
## The ground creatures walk on, and the lightest color of three of them.
const GROUND := Color("#396858")
const BODIES: Array[Color] = [Color("#bdd28c"), Color("#e7d59e"), Color("#f3e6bd")]
## A path, and the bare earth beside it.
const PATH := Color("#bd8b57")
const EARTH := Color("#926741")

var failures := 0
var main: Main
var _folder: DirAccess
var _path: String


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_test_day()
	_test_sleeping()
	_test_everybody_in_one_day()
	_test_facts()
	_test_light()
	_folder = DirAccess.create_temp("nokomon_weather_test")
	_path = _folder.get_current_dir().path_join("save.json")
	await _test_story_at_every_hour()
	await _test_creatures()
	await _test_time_stands_still()
	await _test_lamps()
	await _test_bed_and_save()
	await _test_farms()
	await _test_sanctuary()
	await _test_less_movement()
	_folder = null
	print("time and weather: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_day() -> void:
	var clock := WorldClock.new()
	_expect(clock.part() == Part.MORNING and not clock.is_raining(), "a new game begins on a dry morning")
	var turns: Array[int] = [0]
	clock.turned.connect(func() -> void: turns[0] += 1)
	var rained := {}
	for day in range(1, 9):
		var parts := {}
		var rain := 0
		while clock.day == day:
			parts[clock.part()] = true
			if clock.is_raining():
				rain += 1
				rained[clock.part()] = true
			clock.advance(1.0)
		_expect(parts.size() == Part.size(), "day %d has a morning, an evening and a night" % day)
		_expect(rain > 60, "day %d has a shower: %d seconds" % [day, rain])
	_expect(rained.size() == Part.size(), "it rains in every part of the day at times")
	_expect(turns[0] >= 8 * 5, "and each change is told: %d" % turns[0])
	_expect(clock.rain() == 0.0 and clock.wetness() == 0.0, "the ground dries")
	clock.advance(10 * WorldClock.DAY_SECONDS)
	_expect(clock.day == 19, "long steps are fine, too")


func _test_sleeping() -> void:
	for wanted: Part in [Part.MORNING, Part.EVENING]:
		for from in range(0, int(WorldClock.DAY_SECONDS), 30):
			var clock := WorldClock.new()
			clock.advance(from)
			clock.sleep_until(wanted)
			var slept := (clock.day - 1) * WorldClock.DAY_SECONDS + clock.seconds - from
			_expect(clock.part() == wanted, "awake at the time that was wanted")
			_expect(slept > 0 and slept <= WorldClock.DAY_SECONDS, "forward, by a day at most: %d" % slept)


## However late the player begins: within a day of walking, each is there and can be met.
func _test_everybody_in_one_day() -> void:
	for spawn in ContentCatalog.spawns():
		var clock := WorldClock.new()
		for day in 8:
			var here := 0
			for step in int(WorldClock.DAY_SECONDS / 5):
				clock.advance(5.0)
				here += 5 if spawn.is_about(clock) else 0
			_expect(here >= 100, "%s is there for long enough on day %d: %d seconds" % [spawn.id, day + 1, here])
		if spawn.comes == SpawnDefinition.Comes.ALWAYS:
			continue
		# The story and the hints need nobody who is not always there.
		_expect(ContentCatalog.creature(spawn.creature).recruitment == null, "%s is nobody the player could miss as a friend" % spawn.id)
		_expect(spawn.always_another, "%s comes again" % spawn.id)
		for other in ContentCatalog.spawns():
			_expect(other.after != spawn.id, "nobody waits for %s" % spawn.id)
	var comes := ContentCatalog.spawns().map(func(spawn: SpawnDefinition) -> int: return spawn.comes)
	_expect(comes.has(SpawnDefinition.Comes.AT_NIGHT) and comes.has(SpawnDefinition.Comes.IN_THE_RAIN), "some come only at night or in the rain")


func _test_facts() -> void:
	var facts := WorldState.new()
	_expect(WorldClock.from_facts(facts).part() == Part.MORNING, "a save from before begins in the morning")
	var clock := WorldClock.new()
	clock.advance(2 * WorldClock.DAY_SECONDS + 600.0)
	clock.write_facts(facts)
	var again := WorldClock.from_facts(facts)
	_expect(again.day == 3 and again.seconds == 600.0 and again.is_raining(), "the time and the weather come back")
	for nonsense: Variant in [-5, 100000, "noon", true]:
		facts = WorldState.new()
		facts.set_fact(WorldClock.SECONDS_FACT, nonsense)
		again = WorldClock.from_facts(facts)
		_expect(again.seconds >= 0.0 and again.seconds < WorldClock.DAY_SECONDS, "%s is no time" % nonsense)


## In the darkest hour the brightness of a creature is still at least twice, and that of
## a path clearly, different from the forest floor. The light never jumps.
func _test_light() -> void:
	var clock := WorldClock.new()
	var before := clock.light()
	for second in int(4 * WorldClock.DAY_SECONDS):
		clock.advance(1.0)
		var light := clock.light()
		var floor_light := _brightness(GROUND * light)
		for body in BODIES:
			_expect(_contrast(_brightness(body * light), floor_light) >= 2.0, "%s stands out at %d" % [body, second])
		_expect(_contrast(_brightness(PATH * light), floor_light) >= 1.4, "the path can be seen at %d" % second)
		_expect(_contrast(_brightness(EARTH * light), floor_light) >= 1.08, "and the earth at %d" % second)
		_expect(light.v >= 0.5, "never dark: %s at %d" % [light, second])
		_expect(absf(light.v - before.v) < 0.05, "no jump at %d" % second)
		before = light


static func _brightness(color: Color) -> float:
	return color.srgb_to_linear().get_luminance()


static func _contrast(one: float, other: float) -> float:
	return (maxf(one, other) + 0.05) / (minf(one, other) + 0.05)


## The same words from everybody, whatever the hour.
func _test_story_at_every_hour() -> void:
	for place in STORY:
		var words: Array[String] = []
		for moment in MOMENTS:
			await _start(moment)
			main.world.place_player(place)
			await _settle()
			await _press(KEY_F)
			words.append(main.dialogue._message.text if main.dialogue.visible else "")
			await _stop()
		_expect(not words[0].is_empty(), "somebody answers at %s" % place)
		_expect(words.count(words[0]) == words.size(), "with the same words at every hour: %s" % [words])


func _test_creatures() -> void:
	await _start(PLAIN_DAY)
	_expect(_state("Mossling") != State.SLEEP and not _wild("Mossling").is_away, "Mossling is awake by day")
	_expect(_wild("KilnvoleNight").is_away and _wild("MossbarrowRain").is_away, "two are not there")
	main.world.place_player(Vector2(430, 500))
	_set_time(NIGHT_RAIN)
	await _physics(90)
	_expect(_state("Mossling") == State.SLEEP and _wild("Mossling")._awake_texture != null, "Mossling sleeps, eyes shut")
	_expect(_state("Srmimilghel") != State.SLEEP, "Srmimilghel does not")
	_expect(not _wild("KilnvoleNight").is_away, "Kilnvole comes at night")
	_expect(not _wild("MossbarrowRain").is_away, "and Mossbarrow in the rain")
	await _meet("Mossling")
	await _meet("KilnvoleNight")

	_set_time(EVENING_RAIN)
	await _physics(600)
	var vole := _wild("Cindervole")
	_expect(_state("Cindervole") == State.SHELTER, "Cindervole sits out the rain")
	_expect(vole.feet().distance_to(vole.spawn.rain_shelter) < 4.0, "in its shelter: %s" % vole.feet())
	await _meet("Cindervole")
	_set_time(PLAIN_DAY)
	await _physics(90)
	_expect(_wild("KilnvoleNight").is_away and _wild("MossbarrowRain").is_away, "both go again")
	_expect(_state("Cindervole") != State.SHELTER, "Cindervole walks about")

	# By day Gloamoth hunts whoever enters its grove. At night it only comes to look.
	for case: Array in [[Vector2(1, 700), false], [PLAIN_DAY, true]]:
		var moth := _wild("Gloamoth")
		main.world.place_player(Vector2(430, 500))
		_set_time(case[0])
		await _physics(10)
		# From its own place: it strolls at random, and beside the edge of its home the
		# player would stand outside. Its home ends just below it, above the ferns.
		moth.come_back()
		main.world.place_player(moth.feet() + Vector2(-150, -60))
		main.world._wild._safe_seconds = 0.0
		var hunted := false
		for frame in 360:
			await physics_frame
			hunted = hunted or moth.behavior_rules.state in [State.STALK, State.WARN, State.CHARGE]
		_expect(hunted == case[1], "Gloamoth hunts by day only: %s" % [case])
		if not case[1]:
			_expect(moth.behavior_rules.state == State.WAIT, "it waits beside the player")
			_expect(moth.feet().distance_to(main.world.player.position) < 105.0, "within reach")
	await _stop()


## Stand beside it and press the key: an encounter begins.
func _meet(node_name: String) -> void:
	var creature := _wild(node_name)
	main.world.place_player(creature.feet() + Vector2(0, 30))
	await _physics(3)
	await _press(KEY_F)
	if main.dialogue.visible:
		# It is much too strong, or has come over by itself. Then "Battle it" is the second answer.
		# The question takes no answer in its first moment.
		await create_timer(HeldKeys.SETTLE_SECONDS).timeout
		await _press(KEY_S)
		await _press(KEY_F)
	_expect(main.battle.visible, "%s can be met" % node_name)
	while main.battle.visible and main.battle.menu.get_child_count() == 0:
		await process_frame
	if main.battle.visible:
		(main.battle.menu.get_node("Withdraw") as Button).pressed.emit()
		await main.battle.hidden
	await _settle()
	main.world.place_player(Vector2(430, 500))
	creature.come_back()


func _test_time_stands_still() -> void:
	await _start(PLAIN_DAY)
	var clock := main.session.clock
	await _physics(30)
	_expect(clock.seconds > PLAIN_DAY.y, "time passes while the player may walk")
	await _press(KEY_TAB)
	var seconds := clock.seconds
	await _physics(30)
	_expect(clock.seconds == seconds, "but not in the satchel")
	await _stop()


func _test_lamps() -> void:
	for case: Array in [[Vector2(1, 100), "", 0], [Vector2(1, 700), "", 2], [Vector2(1, 700), WaterDecision.TOWN, 5], [Vector2(1, 700), WaterDecision.POOL, 2]]:
		await _start(case[0], case[1])
		var lit := main.world.get_node("TownWater").find_children("*", "Sprite2D", true, false).filter(
			func(sprite: Sprite2D) -> bool: return sprite.texture.resource_path.ends_with("lamp_lit.png")
		)
		_expect(lit.size() == case[2], "%s: %d lamps burn" % [case, lit.size()])
		var daylight := main.world.get_node("Daylight")
		_expect(daylight._shade.visible == (case[0].y > 400), "%s: the light of the hour" % [case])
		_test_squares(daylight)
		await _stop()


## Whoever walks out of the town takes the hour and the rain along.
func _test_farms() -> void:
	await _start(NIGHT_RAIN)
	var weather := main.world.get_node("Weather")
	await main.world.get_node("Farms")._go(FarmsLayout.at(FarmsLayout.BY_ROAD_END), "left")
	await _settle()
	_expect(FarmsLayout.AREA.encloses(weather._wet_view()) and weather._wet_view().has_area(), "it rains at the farms")
	var daylight := main.world.get_node("Daylight")
	_expect(daylight._shade.visible and FarmsLayout.AREA in daylight.shaded_places(), "and it is night there, as dark as in the town")
	for corner: Vector2 in [FarmsLayout.AREA.position, FarmsLayout.AREA.end]:
		_expect(corner.posmod(daylight.SQUARE) == Vector2.ZERO, "the area is made of whole squares of the shade")
	_expect(daylight._shown_radius == 0.0 and not _is_lit(daylight, main.world.player.position), "no light without a glow")

	# A familiar that glows lights the same circle at the farms as in the forest.
	main.session.world_state.set_fact(&"adaptation_glow", true)
	for at_farms: bool in [true, false]:
		if not at_farms:
			main.world.get_node("Clinic")._put_player(Vector2(1470, 860), "down")
		# The familiar comes after, and lies down.
		await _physics(240)
		var middle: Vector2 = daylight._shown_place
		_expect(ExplorationWorld.is_at_farms(main.world.player.position) == at_farms, "at the farms: %s" % at_farms)
		_expect(middle.distance_to(main.world.player.position) < 60.0, "the light is around both: %s" % middle)
		var told: Vector2 = daylight._shade_material.get_shader_parameter("carried")
		_expect(told == middle and daylight._shade_material.get_shader_parameter("radius") == HollowDark.RADIUS, "the same circle, farms: %s" % at_farms)
		for turn in 16:
			var rim := middle + Vector2.from_angle(TAU * turn / 16) * (HollowDark.RADIUS - 1.0)
			_expect(_is_lit(daylight, rim), "all of it is shown, farms: %s, %s" % [at_farms, rim])
	await _stop()


## Behind the clinic a familiar that glows lights the same circle. It does not shine
## through the wall when it is in the room, and by day nobody sees it.
func _test_sanctuary() -> void:
	await _start(NIGHT_RAIN)
	var daylight := main.world.get_node("Daylight")
	var clinic := main.world.get_node("Clinic")
	var middle := ClinicInside.at(Vector2(180, 40))
	for area: Rect2 in ClinicInside.OPEN_TO_THE_SKY:
		_expect(Rect2(ClinicInside.at(area.position), area.size * ExplorationWorld.PIXEL) in daylight.shaded_places(), "the hour falls on %s" % area)
	var clearing := Rect2(GladeInside.at(GladeInside.AROUND.position), GladeInside.AROUND.size * ExplorationWorld.PIXEL)
	_expect(clearing in daylight.shaded_places(), "and on the clearing in the thicket")
	clinic._put_player(middle, "down")
	await _physics(240)
	_expect(daylight._shown_radius == 0.0 and not _is_lit(daylight, middle), "no light without a glow")
	main.session.world_state.set_fact(&"adaptation_glow", true)
	await _physics(3)
	var light: Vector2 = daylight._shown_place
	_expect(light.distance_to(middle) < 60.0 and ClinicInside.area_at(light) == ClinicInside.Area.SANCTUARY, "around both: %s" % light)
	_expect(daylight._shade_material.get_shader_parameter("carried") == light, "the shade knows where")
	_expect(daylight._shade_material.get_shader_parameter("radius") == HollowDark.RADIUS, "as wide as in the forest")
	for turn in 16:
		_expect(_is_lit(daylight, light + Vector2.from_angle(TAU * turn / 16) * (HollowDark.RADIUS - 1.0)), "all of it is shown, turn %d" % turn)
	clinic._put_player(ClinicInside.at(ClinicInside.BY_BACK_DOOR), "down")
	await _physics(3)
	_expect(daylight._shown_radius == 0.0 and daylight._window.visible, "in the room it is dark behind the window")
	clinic._put_player(middle, "down")
	_set_time(PLAIN_DAY)
	await _physics(3)
	_expect(not daylight._shade.visible and not daylight._window.visible, "by day there is no shade")
	await _stop()


func _is_lit(daylight: WorldFeature, place: Vector2) -> bool:
	return daylight._is_reached(daylight.square_at(place))


## Only a square that knows of a lamp shows its light, so none may be forgotten.
func _test_squares(daylight: WorldFeature) -> void:
	var lamps: Image = (daylight._shade_material.get_shader_parameter("lamps") as Texture2D).get_image()
	var side: int = daylight.SQUARE / ExplorationWorld.PIXEL
	for y in lamps.get_height():
		for x in lamps.get_width():
			if lamps.get_pixel(x, y).r > 0.0 and not daylight._is_reached(Vector2i(x, y) / side):
				_expect(false, "light at %d, %d is not shown" % [x, y])
				return


func _test_bed_and_save() -> void:
	await _start(PLAIN_DAY)
	main.session.party[0].receive_damage(3)
	main.world.get_node("Clinic")._put_player(ClinicInside.at(ClinicInside.BEDSIDE), "down")
	await _physics(3)
	await _press(KEY_F)
	_expect(main.dialogue._options.get_child_count() == 3, "the bed asks")
	var before := main.session.clock.seconds
	await _press(KEY_F)
	_expect(not main.dialogue.visible and absf(main.session.clock.seconds - before) < 1.0, "the first answer changes nothing")
	_expect(main.session.needs_care(), "not even the party")
	for case: Array in [[2, Part.EVENING, 1], [1, Part.MORNING, 2]]:
		# The bed answers again a moment after it was last asked.
		await _physics(ceili(ExplorationWorld.TALKED_SECONDS * 60) + 2)
		await _press(KEY_F)
		for step: int in case[0]:
			await _press(KEY_DOWN)
		await _press(KEY_F)
		await _physics(120)
		_expect(main.world.get_node("Clinic").inside.has_sun == (case[1] == Part.MORNING), "the sun is on the floor by day only")
		_expect(main.session.clock.part() == case[1] and main.session.clock.day == case[2], "awake at %s" % [case])
		_expect(not main.session.needs_care(), "and well")
		_expect(main.dialogue.visible, "with a word about it")
		await _press(KEY_F)
		_expect(main.world.player.input_enabled, "the player may go on")
		var saved := SaveStore.new(_path).load_save()
		_expect(saved != null and WorldClock.from_facts(saved.world).part() == case[1], "and it is saved")
	_set_time(NIGHT_RAIN)
	_expect(main.session.save(), "saved at night")
	main.free()
	main = load("res://src/main/main.tscn").instantiate()
	main.save_store = SaveStore.new(_path)
	root.add_child(main)
	await _settle()
	var clock := main.session.clock
	_expect(clock.day == 3 and clock.is_night() and clock.is_raining(), "the game goes on in the same night and rain")
	_expect(not _wild("KilnvoleNight").is_away, "with whoever comes then")
	await _stop()


func _test_less_movement() -> void:
	await _start(NIGHT_RAIN)
	var weather := main.world.get_node("Weather")
	await _settle()
	_expect(Settings.shaking_and_flashes and weather._drops.visible, "drops fall")
	_expect(weather._puddles[0].visible and weather._ground_rings.visible, "on puddles with rings")
	Settings.set_shaking_and_flashes(not Settings.shaking_and_flashes)
	await _settle()
	_expect(not Settings.shaking_and_flashes and not weather._drops.visible, "with less movement they do not")
	_expect(weather._puddles[0].visible and weather._ground_rings.visible, "the puddles still tell of the rain")
	var moth := _wild("Gloamoth")
	moth._sign.show_state(State.WARN, CreatureSign.FLASH_SECONDS)
	_expect(moth._sign._state == State.WARN and not moth._sign._flashes, "a warning does not flash")
	_expect(not moth._shivers(State.WARN) and not moth._shivers(State.SHELTER), "nor does anybody shiver")
	_expect(FileAccess.file_exists(_path.get_base_dir().path_join(Settings.FILE)), "it is kept beside the save")
	main.free()
	main = load("res://src/main/main.tscn").instantiate()
	main.save_store = SaveStore.new(_path)
	root.add_child(main)
	await _settle()
	_expect(not Settings.shaking_and_flashes, "and holds after a restart")
	Settings.set_shaking_and_flashes(not Settings.shaking_and_flashes)
	await _stop()


## A fresh game at this moment.
func _start(moment: Vector2, goes_to := "") -> void:
	main = load("res://src/main/main.tscn").instantiate()
	main.save_store = SaveStore.new(_path)
	# No opening scene.
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	if not goes_to.is_empty():
		main.session.world_state.set_fact(WaterDecision.FACT, goes_to)
	main.session.clock.day = int(moment.x)
	main.session.clock.seconds = moment.y
	root.add_child(main)
	await _settle()


func _stop() -> void:
	main.free()
	for file in DirAccess.get_files_at(_path.get_base_dir()):
		DirAccess.remove_absolute(_path.get_base_dir().path_join(file))
	await process_frame


func _set_time(moment: Vector2) -> void:
	main.session.clock.day = int(moment.x)
	main.session.clock.seconds = moment.y
	main.session.clock.turned.emit()


func _wild(node_name: String) -> VisibleCreature:
	return main.world._wild.get_node(node_name)


func _state(node_name: String) -> State:
	return _wild(node_name).behavior_rules.state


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
