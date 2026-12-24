extends SceneTree
## In a talk the player hides nobody: whoever stood in front of somebody steps back by
## themselves, stays on open ground and within reach, and still looks at them.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
## Of those who stand about and answer.
const SHORTEST_REACH := 62.0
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
	main = load("res://src/main/main.tscn").instantiate()
	main.session.world_state.set_fact(&"familiar_name", "Soot")
	root.add_child(main)
	world = main.world
	await _physics(5)
	world._wild.set_physics_process(false)
	await _test_people()
	await _test_creatures()
	await _test_no_room()
	main.free()
	print("making room: %d failure(s)" % failures)
	quit(1 if failures else 0)


## Everybody who stands about, from every side that is open.
func _test_people() -> void:
	var people := get_nodes_in_group(MakingRoom.PEOPLE).filter(func(who: Node2D) -> bool: return who.is_visible_in_tree())
	_expect(people.size() >= 10, "the town, the farms and the clinic have people: %d" % people.size())
	var hid := 0
	for who: AnimatedSprite2D in people:
		if ClinicInside.area_at(who.global_position) != ClinicInside.Area.OUTSIDE:
			continue
		for facing: String in FACES:
			for distance: float in [27.0, 36.0, 54.0]:
				var place: Vector2 = who.global_position - FACES[facing] * distance
				if world._is_blocked(place):
					continue
				hid += int(await _talk(who, place, facing))
	_expect(hid > 15, "many of them would be hidden: %d" % hid)


func _test_creatures() -> void:
	var hid := 0
	for creature in world._creatures:
		if creature.is_visible_in_tree() and not world._is_blocked(creature.feet() + Vector2(0, 21)):
			hid += int(await _talk(creature, creature.feet() + Vector2(0, 21), "up"))
	_expect(hid > 5, "and many creatures: %d" % hid)


## Returns whether the player hid them at first.
func _talk(who: Node2D, place: Vector2, facing: String) -> bool:
	var companion: Node2D = world.get_node("Familiar").companion
	world.player.position = place
	await _physics(2)
	world.player.face(facing)
	companion.global_position = place + Vector2(150, 0)
	var began := world.player.position
	var before := _covered(who)
	main.dialogue.say("Somebody", ["Good morning."])
	await _physics(40)
	var what := "%s at %s from %s" % [who.name, who.global_position, place]
	_expect(_covered(who) <= MakingRoom.COVERED_AT_MOST, "%s is seen: %.2f hidden, %.2f before, at %s" % [what, _covered(who), before, world.player.position])
	_expect(before > MakingRoom.COVERED_AT_MOST or world.player.position == began or _hides_others(began), "%s: nobody steps back for nothing" % what)
	_expect(world.player.ahead() == FACES[facing], "%s: the player still looks there" % what)
	_expect(not world._is_blocked(world.player.position), "%s: on open ground" % what)
	_expect(world.player.position.distance_to(began) <= MakingRoom.FARTHEST + 0.1, "%s: only a few steps" % what)
	_expect(world.player._sprite.animation == StringName("idle_" + facing), "%s: and stands again" % what)
	if who.is_in_group(MakingRoom.PEOPLE) and world.player.position != began:
		_expect(world.player.position.distance_to(who.global_position) <= SHORTEST_REACH, "%s: near enough to go on talking" % what)
	main.dialogue._answered.emit(-1)
	await _physics(2)
	return before > MakingRoom.COVERED_AT_MOST


## Somebody else may have stood there, too.
func _hides_others(place: Vector2) -> bool:
	var now := world.player.position
	world.player.position = place
	var others := get_nodes_in_group(MakingRoom.PEOPLE) + get_nodes_in_group(SeeThrough.SEEN)
	var hides := others.any(func(who: Node2D) -> bool: return who != world.player and _covered(who) > MakingRoom.COVERED_AT_MOST)
	world.player.position = now
	return hides


## The part of their picture that is behind the player.
func _covered(who: Node2D) -> float:
	if who.global_position.y >= world.player.position.y:
		return 0.0
	var body := SeeThrough._body_of(who)
	var player := SeeThrough._body_of(world.player)
	return player.intersection(body).get_area() / minf(body.get_area(), player.get_area())


## Where every side is shut the player stays, and a talk that is over at once lets them go.
func _test_no_room() -> void:
	var corin: Node2D = world.get_node("Rival")._corin
	var place := corin.global_position + Vector2(0, 27)
	world.player.position = place
	world.player.indoor_limits = func(from: Vector2, _to: Vector2) -> Vector2: return from
	main.dialogue.say("Corin Vale", ["Wait."])
	await _physics(20)
	_expect(world.player.position == place, "nobody goes through a wall")
	main.dialogue._answered.emit(-1)
	world.player.indoor_limits = Callable()
	await _physics(2)
	main.dialogue.say("Corin Vale", ["Wait."])
	await _physics(3)
	main.dialogue._answered.emit(-1)
	await _physics(2)
	var left := world.player.position
	main.dialogue.say("Corin Vale", ["Wait."])
	await _physics(3)
	var elsewhere := Vector2(480, 660)
	world.player.position = elsewhere
	await _physics(10)
	_expect(world.player.position == elsewhere, "whom a scene takes away does not come back for it: %s" % world.player.position)
	main.dialogue._answered.emit(-1)
	await _physics(2)
	world.player.position = left
	await _physics(10)
	_expect(left != place and world.player.position == left, "after the talk the player walks alone: %s, %s" % [left, world.player.position])


func _physics(count: int) -> void:
	for frame in count:
		await physics_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
