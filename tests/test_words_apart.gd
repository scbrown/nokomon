extends SceneTree
## Words that stand on the world never lie on each other, whichever features have something
## to say at once, and none of them is lost. While somebody talks they wait, and the box of
## the talk covers nobody who can be seen beside it. And what is said is what one sees: the
## familiar floats, and it lands beside the player.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Tarry := preload("res://src/world/features/tarry.gd")
const Pond := preload("res://src/world/features/pond.gd")
const Lesson := preload("res://src/world/features/air_lesson.gd")
const Milliner := preload("res://src/world/features/milliner.gd")
const SIZES: Array[Vector2i] = [
	Vector2i(390, 844), Vector2i(844, 390), Vector2i(360, 640), Vector2i(640, 360), Vector2i(700, 1000), Vector2i(1280, 720),
	Vector2i(2560, 1440),
]
## In the middle of the view, in the south, and in the north.
const PLACES: Array[Vector2] = [Vector2(1250, 620), Vector2(1100, 1070), Vector2(1400, 30)]
## So many features have words of their own today.
const FEWEST := 20
const LONG := Tarry.LOOKS_AFTER
const LONGER := "It slips into the grass. Stand still and it will come back."
const NAME := "Pip"

var failures := 0
var _main: Main
var _size: Vector2i


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	root.min_size = Vector2i.ZERO
	_start()
	await _test_dog_and_burrow()
	await _test_who_talks()
	_main.free()
	_start()
	await _test_floats()
	await _test_lands()
	_main.free()
	_start()
	await _test_all_features()
	_main.free()
	print("words apart: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _start() -> void:
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", NAME)
	_main.session.world_state.set_fact(Pond.FOUND, true)
	root.add_child(_main)
	_main.world._camera.position_smoothing_enabled = false


# --- Words and words ----------------------------------------------------------


## What was seen on the third evening, upright and sideways.
func _test_dog_and_burrow() -> void:
	var burrow := _main.world.get_node("Burrow")
	var tarry := _main.world.get_node("Tarry")
	for size: Vector2i in [Vector2i(390, 844), Vector2i(844, 390), Vector2i(1280, 720)]:
		await _resize(size)
		Prompts.use_device(Prompts.Device.TOUCH, self)
		_main.world.place_player(burrow.PLACE + Vector2(-20, 60))
		await _physics(4)
		tarry._said = ""
		tarry._say(Tarry.LOOKS_AFTER)
		burrow._broken_off = 2.0
		await _physics(4)
		_expect(tarry._words.visible and tarry._words.text == LONG, "the dog is told of")
		_expect(burrow._told.visible and burrow._told.text == LONGER, "and the vole")
		_expect_apart("the dog and the vole")
		await _physics(130)
		_expect(tarry._words.visible and burrow._told.text != LONGER, "each goes when its time is over")
		tarry._words.be_quiet()
		burrow._leave_alone()
	Prompts.use_device(Prompts.Device.KEYS, self)


## Every feature with every other, all of them at once, and all of them during a talk.
func _test_all_features() -> void:
	var all := _all_words()
	_expect(all.size() >= FEWEST, "all features with words are found: %d" % all.size())
	# From here on only this test speaks.
	for feature in _main.world._features:
		feature.set_physics_process(false)
	for words in all:
		words.be_quiet()
	for size in SIZES:
		await _resize(size)
		for by_touch: bool in [true, false]:
			Prompts.use_device(Prompts.Device.TOUCH if by_touch else Prompts.Device.KEYS, self)
			for place in PLACES:
				_main.world.place_player(place)
				await _frames(3)
				await _test_pairs(all, place)
			await _test_all_at_once(all)
	Prompts.use_device(Prompts.Device.KEYS, self)


func _test_pairs(all: Array[WorldWords], place: Vector2) -> void:
	for index in all.size():
		var one := all[index]
		var other := all[(index + 1 + index % 7) % all.size()]
		one.say(LONG, place)
		other.say(LONGER, place)
		await process_frame
		one.pass_time(0.01)
		other.pass_time(0.01)
		var what := "%s and %s at %s" % [one.get_parent().name, other.get_parent().name, place]
		_expect(other.visible, "%s: the newer one stands there" % what)
		_expect(one.visible or one._left > WorldWords.SECONDS - 0.1, "%s: the older one stands there or waits" % what)
		_expect_apart(what)
		other.be_quiet()
		one.pass_time(0.01)
		_expect(one.visible, "%s: whoever is left is seen" % what)
		one.be_quiet()


## So many never come together. But then too everybody has their turn.
func _test_all_at_once(all: Array[WorldWords]) -> void:
	var player := _main.world.player.position
	for words in all:
		words.say(LONGER, player)
	await process_frame
	for words in all:
		words.pass_time(0.0)
	_expect_apart("all at once")
	_expect(all[-1].visible, "the newest one is there")
	_main.dialogue.say("Doctor", ["One."])
	for words in all:
		words.pass_time(0.1)
	_expect(_seen(all).is_empty(), "nobody has words over the world while somebody talks")
	_main.dialogue._answered.emit(-1)
	await process_frame
	var read := {}
	for step in 400:
		for words in all:
			words.pass_time(0.25)
		for words in _seen(all):
			read[words] = read.get(words, 0) + 1
		if not all.any(func(words: WorldWords) -> bool: return words.is_saying()):
			break
	_expect(read.size() == all.size(), "everybody had their turn: %d of %d" % [read.size(), all.size()])
	_expect(read.values().all(func(times: int) -> bool: return times * 0.25 >= WorldWords.SECONDS - 0.5), "for long enough: %s" % [read.values()])


func _seen(all: Array[WorldWords]) -> Array[WorldWords]:
	return all.filter(func(words: WorldWords) -> bool: return words.is_visible_in_tree())


func _all_words() -> Array[WorldWords]:
	var all: Array[WorldWords] = []
	for label in _main.world.find_children("*", "Label", true, false):
		if label is WorldWords:
			all.append(label)
	return all


func _expect_apart(what: String) -> void:
	var seen := _seen(_all_words())
	for index in seen.size():
		for other in index:
			var places := [_on_screen(seen[index]), _on_screen(seen[other])]
			_expect(not places[0].intersects(places[1]), "%s: '%s' at %s and '%s' at %s are apart" % [what, seen[index].text, places[0], seen[other].text, places[1]])


# --- Words and people ---------------------------------------------------------


func _test_who_talks() -> void:
	# The boulder says over the world what the familiar then says in the box.
	var words: WorldWords = _main.world.get_node("Boulder")._words
	await _resize(Vector2i(1280, 720))
	_main.world.place_player(Vector2(1125, 420))
	words.say("The boulder does not move at all.", _main.world.player.position, 0.3)
	_expect(words.visible, "it is said over the world")
	_main.dialogue.say(NAME, ["The boulder does not move at all."])
	await _frames(2)
	_expect(not words.visible, "and only there while somebody talks")
	_main.dialogue._answered.emit(-1)
	await _physics(2)
	_expect(not words.visible, "what was almost over does not flash up again")
	# In the south the view goes no further down.
	_main.world._wild.set_physics_process(false)
	for place: Vector2 in [Milliner.FEET + Vector2(0, 30), Pond.SIGN + Vector2(-20, 25), Vector2(1245, 1070)]:
		await _test_box(place, true)
	await _test_box(Vector2(1250, 620), false)


func _test_box(place: Vector2, is_south: bool) -> void:
	for size in SIZES:
		await _resize(size)
		_main.world.place_player(place)
		await _physics(3)
		for asks: bool in [false, true]:
			if asks:
				_main.dialogue.choose("What will you give the milliner?", ["Nothing today", "A ribbon"])
			else:
				_main.dialogue.say("Milliner", ["So you have found some of it. Sit down, this takes a moment, and it wants to be looked at from both sides."])
			await _frames(3)
			var box := _main.dialogue._panel.get_global_rect()
			_expect(root.get_visible_rect().encloses(box), "the box is in the window: %s" % box)
			var there := Rect2(Vector2(box.position.x, root.get_visible_rect().size.y - box.end.y), box.size)
			_expect(_covered(box) <= _covered(there), "at %s it covers less than at the other edge" % place)
			if size.y >= 720:
				_expect(_covered(box) == 0.0, "at %s it covers nobody" % place)
			if is_south and size == Vector2i(1280, 720):
				_expect(box.get_center().y < size.y / 2.0, "at %s it stands at the top" % place)
			elif not is_south and size.y >= 720:
				_expect(box.get_center().y > root.get_visible_rect().size.y / 2.0, "everywhere else it stands below")
			_main.dialogue._answered.emit(0 if asks else -1)
			await _frames(3)


## So much of the player, and of whoever stands with them.
func _covered(box: Rect2) -> float:
	var area := 0.0
	var player := _main.world.player
	var bodies: Array[Node2D] = [player]
	for who: Node2D in get_nodes_in_group(MakingRoom.PEOPLE) + get_nodes_in_group(SeeThrough.SEEN):
		if who != player and who.is_visible_in_tree() and who.global_position.distance_to(player.position) <= ExplorationWorld.TALKS:
			bodies.append(who)
	for who in bodies:
		area += box.intersection(_main.world.get_canvas_transform() * SeeThrough._body_of(who)).get_area()
	return area


# --- Words and pictures -------------------------------------------------------


## "Pip paddles once, and again, and floats."
func _test_floats() -> void:
	var pond := _main.world.get_node("Pond")
	var companion: AnimatedSprite2D = _main.world.get_node("Familiar").companion
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(390, 844)]:
		await _resize(size)
		_main.session.world_state._facts.erase(Familiar.SWIM_FACT)
		_main.world.player.position = PondInside.at(Vector2(224, 144))
		await _physics(5)
		pond._familiar.send_to(pond, PondInside.at(Pond.CARRIES_TO), "swim_up")
		companion.position = PondInside.at(Pond.CARRIES_TO)
		pond._lesson = Pond.Lesson.SWIMMING_BACK
		await _until(func() -> bool: return _main.dialogue.visible, "it has learned to swim")
		for line in Pond.LEARNED:
			await _physics(30)
			_expect(_main.dialogue._message.text == line.replace("{name}", NAME), "the words: %s" % _main.dialogue._message.text)
			_expect(pond._pond.is_water(companion.position) and String(companion.animation).begins_with("swim"), "it floats: %s" % companion.animation)
			var body := _main.world.get_canvas_transform() * SeeThrough._body_of(companion)
			_expect(root.get_visible_rect().encloses(body) and not _main.dialogue._panel.get_global_rect().intersects(body), "and is seen: %s" % body)
			_main.dialogue._answered.emit(-1)
		await _until(func() -> bool: return pond._lesson == Pond.Lesson.WAITING, "it climbs out")
		await _physics(3)
		_expect(not pond._pond.is_water(companion.position) and pond._familiar._sender == null, "and is on the jetty again")


## "It turns, and lands beside your boots."
func _test_lands() -> void:
	await _resize(Vector2i(1280, 720))
	var lesson := _main.world.get_node("AirLesson")
	var companion: AnimatedSprite2D = _main.world.get_node("Familiar").companion
	var player := _main.world.player
	_main.session.clock.seconds = 100.0
	_main.world.place_player(FarmsLayout.at(Vector2(352, 474)))
	await _until(func() -> bool: return lesson._stage == Lesson.Stage.READY, "the lesson begins")
	lesson._good = Lesson.GOOD_JUMPS - 1
	lesson._falls = Lesson.FALLS
	lesson._waits = true
	var last := [companion.position]
	var farthest := [0.0]
	await _until(func() -> bool:
		farthest[0] = maxf(farthest[0], companion.position.distance_to(last[0]))
		last[0] = companion.position
		return _main.dialogue.visible
	, "it has learned to glide")
	_expect(_main.dialogue._message.text.contains("lands beside your boots"), "the words: %s" % _main.dialogue._message.text)
	_expect(companion.position.distance_to(player.position) < 60.0, "it is beside the player: %s and %s" % [companion.position, player.position])
	_expect(farthest[0] < 20.0, "it flew there and did not jump: %s" % farthest[0])
	await _physics(40)
	var see_through: SeeThrough = _main.world.get_node("SeeThrough")
	var body := SeeThrough._body_of(companion)
	for thing: Node2D in get_nodes_in_group(SeeThrough.TALL):
		if thing.global_position.y > companion.position.y and see_through.hides(thing, body):
			_expect(false, "%s stands before it" % thing.name)
	_main.dialogue._answered.emit(-1)


# --- Helpers ------------------------------------------------------------------


func _on_screen(control: Control) -> Rect2:
	return control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)


func _resize(size: Vector2i) -> void:
	_size = size
	root.size = size
	await _frames(4)


func _until(condition: Callable, label: String) -> void:
	for step in 1500:
		if condition.call():
			return
		await physics_frame
	_expect(false, label)


func _physics(count: int) -> void:
	for frame in count:
		await physics_frame


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL at %d x %d: %s" % [_size.x, _size.y, label])
