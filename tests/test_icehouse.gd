extends SceneTree
## The icehouse and its Frazel in the running game, with a temporary save: a new game is
## played from its opening to the new friend, with keys alone. test_icehouse_changes.gd has
## the rest.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const State := CreatureBehavior.State
const Feature := preload("res://src/world/features/icehouse.gd")
const Room := preload("res://src/world/interiors/icehouse_inside.gd")
const MOVES: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down"]

var failures := 0
var main: Main
var icehouse: Feature
var stoat: VisibleCreature
var _folder: DirAccess
var _path: String


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_folder = DirAccess.create_temp("nokomon_icehouse_test")
	_path = _folder.get_current_dir().path_join("save.json")
	await _tests()
	main.free()
	_folder = null
	print("icehouse: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _tests() -> void:
	_test_rules()
	await _start()
	await _opening()
	await _walk_there()
	await _lies_flat_by_day()
	await _comes_in_the_cold()
	await _is_gone_and_saved()


# --- Rules ---


## Without a world: warm air, a warm place, a step, and stillness.
func _test_rules() -> void:
	var bed := Vector2(100, 100)
	var far := Vector2(600, 100)
	var rules := ColdBehavior.new(Rect2(0, 0, 700, 300), 1, [bed, far], 3.0)
	var view := CreatureBehavior.PlayerView.new()
	view.place = Vector2(5000, 100)
	var place := _steps(rules, bed, view, 20)
	_expect(rules.state == State.WANDER and place == bed, "it rests while nobody is in its room")

	view.place = Vector2(300, 100)
	view.still_seconds = 9.0
	rules.is_all_warm = true
	place = _steps(rules, bed, view, 60)
	_expect(rules.state == State.REST and place == bed, "in warm air it lies flat, however still the player is")
	rules.is_all_warm = false
	place = _steps(rules, bed, view, 200)
	_expect(rules.state == State.WAIT, "in the cold it comes to one who stands still")
	_expect(absf(place.distance_to(view.place) - ColdBehavior.BESIDE) < 2.0, "and stops beside them: %s" % place)
	_expect(not rules.can_be_met(), "nobody can start a battle with it")

	rules.reset()
	rules.neighbor = view.place + Vector2(-50, 0)
	place = _steps(rules, bed, view, 200)
	_expect(place == view.place + Vector2(ColdBehavior.BESIDE, 0), "on the free side, if somebody sits there: %s" % place)
	rules.neighbor = Vector2.INF
	view.still_seconds = 0.0
	place = _steps(rules, place, view, 40)
	_expect(place == far or place == bed, "a step near it, and it is in a corner: %s" % place)
	view.still_seconds = 9.0
	rules.is_warm = func(at: Vector2) -> bool: return at.distance_to(view.place) < 120.0
	place = _steps(rules, bed, view, 200)
	_expect(rules.state == State.WATCH and place.distance_to(view.place) >= 120.0, "it stops where a warm place begins: %s" % place)
	view.place = place
	place = _steps(rules, place, view, 19)
	_expect(place.distance_to(far) < 2.0, "and runs from the warmth when that comes to it: %s" % place)


func _steps(rules: ColdBehavior, place: Vector2, view: CreatureBehavior.PlayerView, count: int) -> Vector2:
	for step in count:
		place += rules.step(0.1, place, view) * 0.1
	return place


# --- The first visit, by hand ---


func _opening() -> void:
	for press in 80:
		await _settle()
		if main.world.player.input_enabled and not main.dialogue.visible:
			break
		await _wait_if_asked()
		await _press(KEY_ENTER)
		await _physics(8)
	_expect(main.world.player.input_enabled and main.session.world_state.get_fact(&"familiar_name", "") != "", "the opening is over")
	_expect(main.session.party.size() == 1, "one friend, as in every new game")


func _walk_there() -> void:
	var player := main.world.player
	await _walk(&"move_right", func() -> bool: return player.position.x >= 466, "to the lane between the houses")
	await _walk(&"move_down", func() -> bool: return player.position.y >= 876, "down to the lower street")
	await _walk(&"move_right", func() -> bool: return player.position.x >= 825, "along it")
	await _walk(&"move_down", func() -> bool: return player.position.y >= 1035, "round the mound")
	await _walk(&"move_left", func() -> bool: return player.position.x <= 784, "to the ice keeper")
	await _press(KEY_F)
	_expect(main.dialogue.visible and main.dialogue._message.text == Feature.KEEPER_WORRIES[0], "who talks: %s" % main.dialogue._message.text)
	await _finish_talk()
	await _walk(&"move_left", func() -> bool: return player.position.x <= 690, "in front of the door")
	await _hold(&"move_up", 60)
	await _physics(20)
	_expect(Room.has_place(player.position), "the player walks in: %s" % player.position)
	_expect(main.dialogue.visible, "and is told what it is like")
	await _finish_talk()


## With the door open, nothing brings it to its feet.
func _lies_flat_by_day() -> void:
	_expect(not stoat.is_away and stoat.behavior_rules is ColdBehavior, "it is here, with rules of its own")
	await _physics(90)
	_expect(stoat.behavior_rules.state == State.REST, "it lies flat")
	_expect(stoat.creature_texture == WorldArt.generated("frazel_warm"), "and looks like it")
	_expect(icehouse._words.visible and icehouse._words.text == Feature.WORDS_FAINT, "in words, too")
	await _walk(&"move_up", func() -> bool: return Room.is_in(main.world.player.position, Rect2(0, 0, 320, 140)), "up to the ice")
	await _walk(&"move_left", func() -> bool: return Room.is_in(main.world.player.position, Rect2(0, 0, 100, 208)), "toward it")
	await _physics(300)
	_expect(stoat.behavior_rules.state == State.REST and not main.dialogue.visible, "five seconds of stillness change nothing")
	await _press(KEY_F)
	_expect(not main.battle.visible, "and nobody battles it")
	await _finish_talk()


## The player shuts the door and stands still.
func _comes_in_the_cold() -> void:
	var player := main.world.player
	await _walk(&"move_right", func() -> bool: return Room.is_in(player.position, Rect2(158, 0, 162, 208)), "back to the middle")
	await _walk(&"move_down", func() -> bool: return Room.is_in(player.position, Rect2(0, 172, 320, 36)), "back to the door")
	await _press(KEY_F)
	_expect(icehouse._is_shut and icehouse._room._shut.visible and not icehouse._room._day.visible, "the door is shut, and the day is out")
	await _until(func() -> bool: return stoat.behavior_rules.state == State.WATCH, 4.0, "it lifts its head")
	_expect(icehouse._words.text == Feature.WORDS_RISES, "and shakes itself: %s" % icehouse._words.text)
	await _walk(&"move_up", func() -> bool: return Room.is_in(player.position, Rect2(0, 0, 320, 145)), "into the room")
	await _until(func() -> bool: return stoat.behavior_rules.state == State.APPROACH, 6.0, "it comes to one who stands still")
	await _physics(30)
	await _hold(&"move_left", 20)
	_expect(stoat.behavior_rules.state == State.FLEE, "a step, and it is off")
	_expect(icehouse._words.text == Feature.WORDS_STARTLED, "and the words say so: %s" % icehouse._words.text)
	await _until(func() -> bool: return main.dialogue.visible, 25.0, "it comes again and stays")
	_expect(stoat.feet().distance_to(player.position) < 70.0, "right beside the player")


func _is_gone_and_saved() -> void:
	for press in 80:
		await _settle()
		if main.world.player.input_enabled and not main.dialogue.visible and not main.progress.visible:
			break
		await _wait_if_asked()
		await _press(KEY_ENTER if main.dialogue.visible else KEY_F)
		await _physics(8)
	_expect(main.world.player.input_enabled, "the player walks on")
	_expect(main.session.party.back().definition.id == &"frazel", "Frazel is in the party")
	_expect(stoat.is_away and not icehouse.is_kept_cold(), "its place is empty")
	_expect(icehouse._room._ice.texture == WorldArt.generated("icehouse_ice_low") and icehouse._room._puddle.visible, "the ice grows less")
	_expect(icehouse._sledge.texture == WorldArt.generated("icehouse_sledge_loaded"), "and people fetch it again")
	_expect(main.session.journal.has_befriended(&"frazel"), "the journal knows it")
	_expect(main.session.journal.how(&"frazel") == FieldJournal.WAYS["watched"], "won by keeping still")
	_expect(main.session.journal.where(&"frazel").contains("icehouse"), "and where: " + main.session.journal.where(&"frazel"))
	var saved := SaveStore.new(_path).load_save()
	_expect(saved.party.any(func(friend: CreatureInstance) -> bool: return friend.definition.id == &"frazel"), "it is saved")
	_expect(saved.player_position == Room.DOOR, "a saved game goes on in front of the door: %s" % saved.player_position)
	# Pushing the shut door opens it, and the next step leads out.
	var player := main.world.player
	await _walk(&"move_right", func() -> bool: return Room.is_in(player.position, Rect2(158, 0, 162, 208)), "to the way out")
	await _walk(&"move_down", func() -> bool: return not Room.has_place(player.position), "and out through the shut door")
	await _physics(30)
	_expect(not player.indoor_limits.is_valid() and main.world._camera.limit_top == 0, "into the town")
	await _walk(&"move_right", func() -> bool: return player.position.x >= 760, "to the keeper")
	await _press(KEY_F)
	_expect(main.dialogue.visible and main.dialogue._message.text == Feature.KEEPER_AFTER[0], "who has seen it go")
	await _finish_talk()
	main.free()
	await _start()
	_expect(stoat.is_away and icehouse._room._puddle.visible, "all of it is the same after a restart")


# --- Helpers ---


func _start() -> void:
	main = load("res://src/main/main.tscn").instantiate()
	main.save_store = SaveStore.new(_path)
	root.add_child(main)
	await _settle()
	icehouse = main.world.get_node("Icehouse")
	stoat = main.world._wild.get_node("Frazel")


## Another game, without its opening.
func _fresh() -> void:
	if main != null:
		main.free()
	DirAccess.remove_absolute(_path)
	main = load("res://src/main/main.tscn").instantiate()
	main.save_store = SaveStore.new(_path)
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	main.session.world_state.set_fact(Feature.FOUND, true)
	root.add_child(main)
	await _settle()
	icehouse = main.world.get_node("Icehouse")
	stoat = main.world._wild.get_node("Frazel")


## At this place of the room.
func _stand(place: Vector2) -> void:
	main.world.player.position = Room.at(place)
	await _physics(3)


func _shut_door(is_shut: bool) -> void:
	icehouse._is_shut = is_shut
	icehouse._show_door()
	await _physics(1)


func _walk(action: StringName, done: Callable, label: String) -> void:
	Input.action_press(action)
	await _until(done, 8.0, label + ", but the player is at %s" % main.world.player.position)
	Input.action_release(action)
	await _physics(2)


func _hold(action: StringName, ticks: int) -> void:
	Input.action_press(action)
	await _physics(ticks)
	Input.action_release(action)


func _until(done: Callable, seconds: float, label: String) -> void:
	for tick in ceili(seconds * 60):
		if done.call():
			return
		await _physics(1)
	_expect(done.call(), label)


func _seconds(seconds: float) -> void:
	await _physics(ceili(seconds * 60))


func _physics(ticks: int) -> void:
	for tick in ticks:
		await physics_frame


func _finish_talk() -> void:
	for press in 20:
		if not main.dialogue.visible:
			return
		await _press(KEY_F)


func _finish_talk_and_name() -> void:
	for press in 80:
		await _settle()
		if main.world.player.input_enabled and not main.dialogue.visible and not main.progress.visible:
			return
		await _wait_if_asked()
		await _press(KEY_ENTER if main.dialogue.visible else KEY_F)
		await _physics(8)


## A name or a choice that must not be made in passing takes a key only after a pause, see
## HeldKeys.
func _wait_if_asked() -> void:
	var naming := main.dialogue.get_parent().get_children().any(func(node: Node) -> bool: return node is NamingBox and node.visible)
	if naming or main.dialogue._entry.visible or main.dialogue._options.get_child_count() > 0:
		await _physics(ceili(HeldKeys.SETTLE_SECONDS * 60) + 3)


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


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
