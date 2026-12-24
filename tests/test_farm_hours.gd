extends SceneTree
## The day of everybody at the farms, in the running game with a temporary save: what each
## species does at noon, at night and in the rain, that nobody of them is in a way, and that
## each can be met wherever it is.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const State := CreatureBehavior.State
## Day and seconds. It rains on the second day from 100 to 250, on the third from 560 to 710.
const NOON := Vector2(1, 200)
const DUSK := Vector2(2, 370)
const NIGHT := Vector2(1, 560)
const RAIN := Vector2(2, 110)
const NIGHT_RAIN := Vector2(3, 570)
const HERE: Array[String] = ["Sparchin", "Levinback", "Lambcap", "Ringram", "Galewit", "Hodmadross"]
const ABOUT: Array[State] = [State.WANDER]
## What each does, and where its feet are then, in source pixels of the farms. Whoever is in
## its home has no such place.
const HABITS: Dictionary[String, Dictionary] = {
	"Sparchin": {NIGHT: [State.SLEEP, Vector2(1022, 424)], NIGHT_RAIN: [State.SLEEP, Vector2(1022, 424)]},
	"Levinback": {RAIN: [State.SHELTER, Vector2(930, 392)], NIGHT_RAIN: [State.SHELTER, Vector2(930, 392)]},
	"Lambcap": {
		DUSK: [State.SLEEP, Vector2(1160, 680)], NIGHT: [State.SLEEP, Vector2(1160, 680)], NIGHT_RAIN: [State.SLEEP, Vector2(1160, 680)],
	},
	"Ringram": {NIGHT: [State.SLEEP, Vector2(1118, 664)], NIGHT_RAIN: [State.SLEEP, Vector2(1118, 664)]},
	"Galewit": {RAIN: [State.SHELTER, FarmsLayout.NEST], NIGHT_RAIN: [State.SHELTER, FarmsLayout.NEST]},
	# The snail stays where it is. Rain wakes it.
	"Hodmadross": {NOON: [State.SLEEP, Vector2(682, 606)]},
}
const FAR_OFF := Vector2(60, 330)
## Where people have to walk: the old path, the crossing, the road, and both ways to the field.
const WAYS: Array[Rect2] = [
	Rect2(436, 0, 100, 800), Rect2(1056, 336, 32, 150), Rect2(80, 276, 1200, 24), Rect2(290, 468, 740, 24),
]

var failures := 0
var main: Main
var wild: WildCreatures
var _folder: DirAccess


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_test_the_way_to_bed()
	_folder = DirAccess.create_temp("nokomon_farm_hours_test")
	await _start()
	_test_places()
	for moment: Vector2 in [NOON, DUSK, NIGHT, NOON, RAIN, NOON, NIGHT_RAIN]:
		await _test_moment(moment)
	await _test_meeting()
	await _test_journal()
	main.free()
	_folder = null
	print("farm hours: %d failure(s)" % failures)
	quit(1 if failures else 0)


## Without a world: out by its places and home by the same ones, also when it turns round
## half way, and nobody who is busy with the player goes to bed.
func _test_the_way_to_bed() -> void:
	var home := Rect2(0, 0, 200, 200)
	var rules := WaryBehavior.new(home, 1)
	rules.way_to_bed = [Vector2(250, 100), Vector2(250, 400)]
	var view := CreatureBehavior.PlayerView.new()
	view.place = Vector2(5000, 5000)
	var place := Vector2(100, 100)
	rules.is_sleepy = true
	var corner := INF
	for tick in 100:
		place += rules.step(0.1, place, view) * 0.1
		corner = minf(corner, place.distance_to(Vector2(250, 100)))
	_expect(rules.state == State.SLEEP and place.distance_to(Vector2(250, 400)) <= 1.0, "it sleeps in its bed: %s" % place)
	_expect(corner <= 1.0, "and has gone round the corner: %s" % corner)
	_expect(rules.bounds().has_point(place), "where it may be")
	rules.is_sleepy = false
	for tick in 15:
		place += rules.step(0.1, place, view) * 0.1
	_expect(rules.state == State.ON_ITS_WAY and place.y < 400.0, "in the morning it goes home")
	rules.is_sleepy = true
	for tick in 100:
		place += rules.step(0.1, place, view) * 0.1
	_expect(rules.state == State.SLEEP, "whoever is tired again turns round")
	rules.is_sleepy = false
	for tick in 60:
		place += rules.step(0.1, place, view) * 0.1
	_expect(rules.state == State.WANDER and home.has_point(place) and rules.bounds() == home, "home, and it stays there: %s" % place)
	view.place = place + Vector2(200, 0)
	rules.step(0.1, place, view)
	rules.is_sleepy = true
	rules.step(0.1, place, view)
	_expect(rules.state == State.WATCH, "it does not turn its back to the player")


## All beds and shelters are at the farms, off the yard, and in nobody's way.
func _test_places() -> void:
	for id in HERE:
		var spawn := _creature(id).spawn
		_expect(spawn.sleeps != 0 or spawn.rain_shelter != Vector2.ZERO, "%s minds the hour or the rain" % id)
		var places := spawn.way_to_bed.slice(-1)
		if spawn.rain_shelter != Vector2.ZERO:
			places.append(spawn.rain_shelter)
		for place: Vector2 in places:
			_expect(FarmsLayout.AREA.has_point(place) and not main.world.is_safe_ground(place), "%s stays at the farms: %s" % [id, place])
			for way in WAYS:
				_expect(not FarmsLayout.area(way).has_point(place), "%s is on no way: %s" % [id, place])


func _test_moment(moment: Vector2) -> void:
	main.world.place_player(FarmsLayout.at(FAR_OFF))
	_set_time(moment)
	await _physics(640)
	for id in HERE:
		var creature := _creature(id)
		var habit: Array = HABITS[id].get(moment, [])
		var state := creature.behavior_rules.state
		if habit.is_empty():
			_expect(state in ABOUT, "%s is about at %s: %s" % [id, moment, State.find_key(state)])
			_expect(creature.spawn.home.grow(1.0).has_point(creature.feet()), "in its home: %s" % creature.feet())
			_expect(not creature.is_up, "and on the ground")
			continue
		_expect(state == habit[0], "%s at %s: %s" % [id, moment, State.find_key(state)])
		_expect(creature.feet().distance_to(FarmsLayout.at(habit[1])) < 4.0, "%s is in its place at %s: %s" % [id, moment, (creature.feet() - FarmsLayout.CORNER) / 3])
		_expect(creature.is_up == (id == "Levinback"), "only Levinback stands on the bank: %s" % id)


## Whoever sleeps or sits somewhere else can be met there, from a place where one can stand.
func _test_meeting() -> void:
	var landmark: StringName = FarmsLayout.LANDMARKS[3]
	main.session.world_state.set_fact(landmark, true)
	for id: String in ["Sparchin", "Levinback", "Lambcap", "Ringram"]:
		var creature := _creature(id)
		var place := Vector2.INF
		for turn in 16:
			var beside := creature.feet() + Vector2.from_angle(TAU * turn / 16) * 66.0
			if not main.world.is_solid(beside) and wild.who_answers(beside) == creature:
				place = beside
		_expect(place != Vector2.INF, "%s can be reached" % id)
		if place == Vector2.INF:
			continue
		main.world.place_player(place)
		await _physics(3)
		await _press(KEY_F)
		if main.dialogue.visible:
			# It is much too strong. "Battle it" is the second answer, and the question takes
			# none in its first moment.
			await create_timer(HeldKeys.SETTLE_SECONDS).timeout
			await _press(KEY_S)
			await _press(KEY_F)
		_expect(main.battle.visible, "%s can be met where it is" % id)
		while main.battle.visible and main.battle.menu.get_child_count() == 0:
			await process_frame
		if main.battle.visible:
			(main.battle.menu.get_node("Withdraw") as Button).pressed.emit()
			await main.battle.hidden
		await _settle()
		main.world.place_player(FarmsLayout.at(FAR_OFF))


func _test_journal() -> void:
	var journal := main.session.journal
	_set_time(NOON)
	await _physics(5)
	for case: Array in [
		[RAIN, "Levinback", Vector2(930, 350), "stands on the railway bank"], [RAIN, "Galewit", Vector2(700, 160), "sits out the rain"],
		[DUSK, "Lambcap", Vector2(1200, 720), "sleeps in the evening and at night"], [NIGHT, "Sparchin", Vector2(1070, 470), "sleeps at night"],
	]:
		main.world.place_player(FarmsLayout.at(FAR_OFF))
		_creature(case[1]).come_back()
		_set_time(case[0])
		await _physics(640)
		main.world.place_player(FarmsLayout.at(case[2]))
		await _physics(5)
		var written := journal.hours(StringName(case[1].to_lower()))
		_expect(written.contains(case[3]), "%s: '%s'" % [case[1], written])
	_expect(not main.world.get_node("NestWatch")._words.visible, "no words about a bird that is only sitting there")


# --- Helpers ---


func _start() -> void:
	main = load("res://src/main/main.tscn").instantiate()
	main.save_store = SaveStore.new(_folder.get_current_dir().path_join("save.json"))
	# No opening scene.
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(main)
	await _settle()
	wild = main.world._wild


func _set_time(moment: Vector2) -> void:
	main.session.clock.day = int(moment.x)
	main.session.clock.seconds = moment.y
	main.session.clock.turned.emit()


func _creature(node_name: String) -> VisibleCreature:
	return wild.get_node(node_name)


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


func _physics(ticks: int) -> void:
	for tick in ticks:
		await physics_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
