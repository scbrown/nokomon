extends SceneTree
## Nothing hides the player, a creature or whoever talks. Whoever would answer the
## interact key has a mark, and answers a little farther the way the player looks. The
## line with the keys goes away when they are known.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const SIGNPOST := Vector2(1029, 444)
const CORIN := Vector2(1014, 501)
const CHILD := Vector2(576, 408)
## In source pixels: the sign, the farmer, the farmhand, the hay, the mill, two stones, the
## oak, the ring, the orchard, the gate, the fallen wall and the old cart.
const FARM_PLACES: Array[Vector2] = [
	Vector2(1226, 276), Vector2(856, 252), Vector2(1040, 276), Vector2(1096, 262), Vector2(116, 288), Vector2(534, 370),
	Vector2(520, 74), Vector2(836, 654), Vector2(1100, 684), Vector2(236, 682), Vector2(488, 502),
	Vector2(128, 534), Vector2(800, 764),
]
const FACES := {"left": Vector2.LEFT, "right": Vector2.RIGHT, "up": Vector2.UP, "down": Vector2.DOWN}

var failures := 0
var main: Main
var world: ExplorationWorld


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	root.size = Vector2i(1280, 720)
	await _start()
	await _test_tall_things()
	await _test_creature_behind()
	await _test_reach()
	await _test_mark()
	await _test_no_empty_words()
	await _test_key_line()
	main.free()
	await _test_talk_at_the_sluice()
	print("seeing: %d failure(s)" % failures)
	quit(1 if failures else 0)


## Behind each tall thing of the world: either enough of the player shows, or the thing
## is see-through.
func _test_tall_things() -> void:
	world._wild.set_physics_process(false)
	_expect(await _hidden_in(FarmsLayout.AREA) > 40, "many things of the farms would hide the player")
	_expect(await _hidden_in(Rect2(Vector2.ZERO, ExplorationWorld.WORLD_SIZE)) > 30, "and many of the town and the forest")
	var tall := _tall_things()
	var rail: Node2D = tall.filter(func(thing: Node2D) -> bool: return thing.z_index < 0).front()
	world.player.position = rail.global_position - Vector2(0, 30)
	await _physics(10)
	_expect(rail.modulate.a == 1.0, "what lies flat under the player stays as it is")

	var sign_post: Node2D = tall.filter(func(thing: Node2D) -> bool: return thing.global_position.is_equal_approx(SIGNPOST)).front()
	world.player.position = SIGNPOST - Vector2(0, 30)
	await _physics(20)
	_expect(sign_post.modulate.a < 0.5, "the signpost in the town does")
	# The familiar comes after, and may be behind it for a moment.
	var companion: Node2D = world.get_node("Familiar/Companion")
	companion.hide()
	world.player.position = SIGNPOST + Vector2(0, 30)
	await _physics(20)
	_expect(sign_post.modulate.a == 1.0, "and is whole again when the player stands before it")
	companion.show()
	world._wild.set_physics_process(true)


## How many tall things of this area would hide the player.
func _hidden_in(area: Rect2) -> int:
	var see_through: SeeThrough = world.get_node("SeeThrough")
	var hid := 0
	world.player.position = area.get_center()
	await _physics(2)
	var tall := _tall_things()
	for thing: Node2D in tall:
		if not area.has_point(thing.global_position):
			continue
		world.player.position = thing.global_position - Vector2(0, 30)
		await _physics(1)
		var covering := tall.filter(func(other: Node2D) -> bool: return (
			other.global_position.y > world.player.position.y and see_through.hides(other, SeeThrough._body_of(world.player))
		))
		if covering.is_empty():
			continue
		hid += 1
		await _physics(10)
		for other: Node2D in covering:
			_expect(other.modulate.a < SeeThrough.OPACITY + 0.01, "%s lets the player be seen" % other.global_position)
	return hid


func _tall_things() -> Array[Node]:
	return get_nodes_in_group(SeeThrough.TALL).filter(func(thing: Node2D) -> bool: return thing.is_visible_in_tree())


func _test_creature_behind() -> void:
	var creature := world.creature_named("Mossling")
	var home := creature.position
	world._wild.set_physics_process(false)
	var tree: Node2D = get_nodes_in_group(SeeThrough.TALL).filter(func(thing: Node2D) -> bool:
		return thing is Sprite2D and thing.texture.get_height() > 80 and thing.global_position.distance_to(home) < 600
	).front()
	world.player.position = tree.global_position + Vector2(200, 60)
	creature.position = tree.global_position - Vector2(0, VisibleCreature.GROUND + 12)
	await _physics(20)
	_expect(tree.modulate.a < 0.5, "a creature behind a tree is seen")
	creature.position = home
	world._wild.set_physics_process(true)
	await _physics(20)


func _test_reach() -> void:
	# As far away as this, the child answers only whoever looks at them.
	for facing: String in FACES:
		world.player._facing = facing
		for other: String in FACES:
			var at: Vector2 = CHILD - FACES[other] * 100.0
			_expect((_who(at) == WorldArt.over_person(CHILD)) == (facing == other), "from %s, looking %s" % [other, facing])
	world.player._facing = "right"
	_expect(_who(CHILD - Vector2(130, 0)) != WorldArt.over_person(CHILD), "but not from anywhere")
	world.player.position = CHILD - Vector2(100, 0)
	_expect(world.try_interact() and main.dialogue.visible, "and the child does answer")
	await _end_talks()


## Everywhere: a mark if and only if the key does something.
func _test_mark() -> void:
	var mark: InteractMark = world.get_node("InteractMark")
	var answered := 0
	world._wild.set_physics_process(false)
	var places: Array[Vector2] = [
		Vector2(1014, 560), Vector2(162, 470), Vector2(309, 450), Vector2(576, 450), Vector2(735, 380), Vector2(840, 590),
		Vector2(912, 480), Vector2(1250, 1040), Vector2(954, 780), Vector2(634, 850), Vector2(1335, 360), Vector2(1560, 860),
		Vector2(1180, 640), Vector2(700, 620), Vector2(2450, 510), Vector2(1100, 900), Vector2(852, 880), Vector2(993, 906), Vector2(1752, 940),
	]
	for inside: Vector2 in FARM_PLACES:
		places.append(FarmsLayout.at(inside))
	for creature in world._creatures:
		places.append(creature.feet() + Vector2(0, 40))
	for place in places:
		world.place_player(place)
		await _physics(3)
		await _frames(3)
		var shown := mark.visible
		_expect(shown == (world.mark_place() != WorldFeature.NOBODY), "%s: the mark is where it should be" % place)
		if shown:
			answered += 1
			_expect(absf(mark.position.x - place.x) < 160 and absf(mark.position.y - place.y) < 260, "%s: the mark is near: %s" % [place, mark.position])
		if world._wild.who_answers(place) != null:
			continue  # Battles have their own tests.
		var taken := world.try_interact()
		_expect(taken == shown, "%s: mark %s, answer %s" % [place, shown, taken])
		await process_frame
		await process_frame
		if main.dialogue.visible:
			_expect(not mark.visible, "%s: no mark during a talk" % place)
		await _end_talks()
		# Some of them are doors.
		while world.get_node("Clinic")._is_fading or world.get_node("Tunnel")._is_fading:
			await process_frame
	_expect(answered > 24, "most of them answer: %d" % answered)
	world._wild.set_physics_process(true)


func _test_no_empty_words() -> void:
	world.place_player(Vector2(1100, 900))
	world.player._facing = "down"
	await _physics(3)
	await _press(KEY_F)
	_expect(main.notice.text == Main.NOTHING_NEAR, "nobody is near: " + main.notice.text)
	main.dialogue.say("Corin Vale", ["Wait."])
	await process_frame
	_expect(main.notice.text != Main.NOTHING_NEAR, "it is not said while somebody talks")
	await _press(KEY_F)
	_expect(main.notice.text != Main.NOTHING_NEAR and not main.dialogue.visible, "nor by the key that ends the talk")


func _test_key_line() -> void:
	var line := main.prompt
	main.session.world_state.set_fact(KeyLine.USED, 0)
	await _frames(3)
	_expect(line.visible and line.text.contains("MOVE") and line.text.contains("PAUSE"), "a new game names every key: " + line.text)
	_expect(line.get_theme_stylebox("normal") == main.notice.get_theme_stylebox("normal"), "on a plate like the notices")
	_expect(root.get_visible_rect().encloses(line.get_global_rect()), "on the screen")
	main.dialogue.say("Doctor", ["Hello."])
	await _frames(2)
	_expect(not line.visible, "not over or behind a talk")
	await _press(KEY_F)
	_hold(KEY_D, true)
	await _physics(4)
	_hold(KEY_D, false)
	await _physics(4)
	_expect(not line.text.contains("MOVE") and line.text.contains("SATCHEL"), "a used key goes: " + line.text)
	for code: Key in [KEY_TAB, KEY_P]:
		await _press(code)
		_expect(not line.visible, "not behind a screen")
		await _press(code)
	world.place_player(CORIN + Vector2(0, 60))
	await _press(KEY_F)
	_expect(main.dialogue.visible, "Corin talks")
	await _end_talks()
	await _press(KEY_ESCAPE)
	var keys: Label = main.pause.find_child("Keys", true, false)
	_expect(main.pause.visible and keys.is_visible_in_tree(), "the pause menu names the keys")
	for word: String in ["MOVE", "INTERACT", "SATCHEL", "PARTY", "PAUSE"]:
		_expect(keys.text.contains(word), "%s is in it: %s" % [word, keys.text])
	await _press(KEY_ESCAPE)
	await _frames(3)
	_expect(not line.visible, "each key was used once, so the line is gone: " + line.text)
	_expect(int(WorldState.decode(main.session.world_state.encode()).get_fact(KeyLine.USED, 0)) == (1 << KeyLine.KEYS.size()) - 1, "and the save knows it")


## Corin and the familiar stand on the screen, and not under the box, while they speak.
func _test_talk_at_the_sluice() -> void:
	for from: Vector2 in [Vector2(2721, 570), Vector2(2650, 520), Vector2(2790, 540)]:
		for goes_to: String in [WaterDecision.TOWN, WaterDecision.POOL]:
			await _start()
			main.session.world_state.set_fact(&"guardian_calmed", true)
			world._camera.position_smoothing_enabled = false
			world.place_player(from)
			await _physics(3)
			var sluice := world.get_node("Sluice")
			var familiar: AnimatedSprite2D = world.get_node("Familiar").companion
			sluice._react(goes_to)
			main.session.world_state._facts[WaterDecision.FACT] = goes_to
			var places := {}
			for step in 20:
				await _physics(6)
				places[familiar.position.round()] = true
			_expect(places.size() > (12 if goes_to == WaterDecision.POOL else 0), "it cannot stand still: %d places" % places.size())
			await _press(KEY_F)
			_expect(main.dialogue._speaker.text == "Corin Vale", "Corin speaks: " + main.dialogue._speaker.text)
			var corin: AnimatedSprite2D = null
			for node in sluice.get_children():
				if node is AnimatedSprite2D:
					corin = node
			_expect(corin != null, "and is there")
			if corin == null:
				continue
			for who: Node2D in [corin, familiar]:
				var body := root.canvas_transform * SeeThrough._body_of(who)
				var free := root.get_visible_rect()
				free.end.y = main.dialogue.get_child(0).get_global_rect().position.y
				_expect(free.encloses(body), "%s, %s: %s can be seen: %s" % [from, goes_to, who.name, body])
			_expect(corin.position.distance_to(world.player.position) > 60, "nobody stands on anybody")
			main.free()
			await _frames(2)


func _who(place: Vector2) -> Vector2:
	world.player.position = place
	return world.mark_place()


func _end_talks() -> void:
	for press in 20:
		await _frames(2)
		if not main.dialogue.visible and world.player.input_enabled:
			return
		await _press(KEY_F if main.dialogue.visible else KEY_NONE)


func _start() -> void:
	main = load("res://src/main/main.tscn").instantiate()
	main.session.world_state.set_fact(&"familiar_name", "Soot")
	main.session.world_state.set_fact(&"adaptation_glow", true)
	root.add_child(main)
	world = main.world
	await _frames(3)


func _hold(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _press(code: Key) -> void:
	for pressed in [true, false]:
		_hold(code, pressed)
	await _frames(3)


func _physics(frames: int) -> void:
	for frame in frames:
		await physics_frame


func _frames(frames: int) -> void:
	for frame in frames:
		await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
