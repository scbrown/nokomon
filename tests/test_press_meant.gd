extends SceneTree
## A press goes to whom the player means: the nearest of all who could answer, features and
## creatures alike, and of two about as near the one the player looks at; the mark hangs
## over that one. The press after the last line of a talk does not begin it again, while
## somebody else answers at once. At the pool the snag in turn answers before the reeds and
## the stones beside it. Whoever has the mark answers, and nobody else: not when the marked one
## says no, and not somebody without a mark. Who has just talked is known by who they are, not
## by where their mark hangs. Only the talk that a press began keeps the speaker quiet, and
## not when they have more to say.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Pool := preload("res://src/world/features/pool.gd")
const MadeUp := preload("res://tests/fixtures/made_up_answerer.gd")
const CORIN := Vector2(1014, 501)
const SPEAKER := "Corin Vale"
## Out in the forest, where nobody else stands.
const QUIET := Vector2(1500, 300)

var failures := 0
var main: Main
var world: ExplorationWorld
var moss: VisibleCreature
var _folder: DirAccess
var _path: String


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	root.size = Vector2i(1280, 720)
	_folder = DirAccess.create_temp("nokomon_press_meant_test")
	_path = _folder.get_current_dir().path_join("save.json")
	await _start()
	await _test_nearest()
	main.free()
	await _start()
	await _test_same_talk()
	main.free()
	await _start()
	await _test_only_the_marked()
	main.free()
	await _start()
	await _test_known_by_who()
	main.free()
	await _start()
	await _test_quiet_only_after_own_talk()
	main.free()
	DirAccess.remove_absolute(_path)
	await _start()
	await _test_arrival()
	main.free()
	DirAccess.remove_absolute(_path)
	await _start(0, PathDecision.THROUGH)
	await _test_silent_first()
	main.free()
	for stage in Pool.SNAGS.size():
		DirAccess.remove_absolute(_path)
		await _start(stage)
		await _test_pool(stage)
		main.free()
	_folder = null
	print("press meant: %d failure(s)" % failures)
	quit(1 if failures else 0)


## The mossling beside the player answers, not Corin a little farther off. Of two about as
## near, the one the player looks at answers.
func _test_nearest() -> void:
	world.place_player(CORIN + Vector2(60, 0))
	world.player.face("left")
	_put_moss(world.player.position + Vector2(0, 27))
	await _frames(2)
	_expect(_mark_is_over_moss(), "the mark is over the mossling beside the player: %s" % world.mark_place())
	world.place_player(CORIN + Vector2(48, 0))
	_put_moss(world.player.position + Vector2(48, 0))
	await _frames(2)
	_expect(world.mark_place() == WorldArt.over_person(CORIN), "looking at Corin: %s" % world.mark_place())
	world.player.face("right")
	await _frames(2)
	_expect(_mark_is_over_moss(), "looking at the mossling: %s" % world.mark_place())
	await _press(KEY_F)
	_expect(not _is_corin_talking(), "and the mossling answers, not Corin")


## Corin speaks, and the next press does not begin it again. A moment later, or after a step,
## he does; and somebody else answers at once.
func _test_same_talk() -> void:
	world.place_player(CORIN + Vector2(40, 0))
	world.player.face("left")
	await _frames(2)
	await _press(KEY_F)
	_expect(_is_corin_talking(), "Corin speaks")
	await _talk()
	await _press(KEY_F)
	_expect(not main.dialogue.visible, "the press after the last line does not begin the talk again")
	_expect(main.notice.text != Main.NOTHING_NEAR, "nor tells of nobody near")
	_expect(world.mark_place() == WorldFeature.NOBODY, "nor is there a mark over anybody meanwhile: %s" % world.mark_place())
	await _frames(ceili(ExplorationWorld.TALKED_SECONDS * 60) + 2)
	_expect(world.mark_place() == WorldArt.over_person(CORIN), "a moment later the mark is over him again")
	await _press(KEY_F)
	_expect(_is_corin_talking(), "and he can be asked again without walking away")
	await _talk()
	await _press(KEY_F)
	_expect(not main.dialogue.visible, "again not at once")
	await _walk(&"move_down", 6)
	await _press(KEY_F)
	_expect(_is_corin_talking(), "but after a step")
	await _talk()
	# Somebody else beside him answers at once.
	_put_moss(world.player.position + Vector2(0, 45))
	await _frames(2)
	_expect(_mark_is_over_moss(), "the mossling beside him has the mark at once: %s" % world.mark_place())
	await _press(KEY_F)
	_expect(not _is_corin_talking() and (main.dialogue.visible or main.battle.visible), "and answers at once")


## The marked one says no: then nobody else answers that press, neither Corin, who has just
## talked, nor somebody beside him without a mark. Nor does anybody without a mark answer where
## nobody has one.
func _test_only_the_marked() -> void:
	world.place_player(CORIN + Vector2(40, 0))
	world.player.face("left")
	await _frames(2)
	await _press(KEY_F)
	_expect(_is_corin_talking(), "Corin speaks")
	await _talk()
	var says_no := _made_up({&"no": world.player.position + Vector2(0, 8)})
	says_no.takes = false
	var unmarked := _made_up({})
	await _frames(2)
	_expect(world.mark_place() == WorldArt.over_person(says_no.people[&"no"]), "the mark is over the one who says no: %s" % world.mark_place())
	await _press(KEY_F)
	_expect(says_no.asked == 1, "the marked one is asked: %d" % says_no.asked)
	_expect(not main.dialogue.visible and not main.battle.visible, "and when it says no, nobody else answers: Corin %s" % _is_corin_talking())
	_expect(unmarked.asked == 0, "nobody without a mark is asked: %d" % unmarked.asked)
	_forget(says_no)
	# Where nobody has a mark.
	world.place_player(QUIET)
	await _frames(ceili(ExplorationWorld.TALKED_SECONDS * 60) + 2)
	var mark := world.mark_place()
	await _press(KEY_F)
	_expect(unmarked.asked == 0, "where %s has the mark, nobody without one is asked: %d" % [mark, unmarked.asked])
	_forget(unmarked)


## Somebody who walks on while the talk closes does not begin it again, nor does one who
## answers last and follows the player; and the one beside them in the same feature answers
## at once.
func _test_known_by_who() -> void:
	world.place_player(QUIET)
	world.player.face("down")
	var walker := _made_up({&"walker": QUIET + Vector2(0, 10)})
	await _frames(2)
	await _press(KEY_F)
	_expect(walker.talked == [&"walker"], "the walker speaks: %s" % [walker.talked])
	await _talk()
	walker.people[&"walker"] += Vector2(12, 0)
	await _frames(2)
	_expect(world.mark_place() == WorldFeature.NOBODY, "when the walker has walked on, there is no mark over them: %s" % world.mark_place())
	await _press(KEY_F)
	_expect(walker.talked.size() == 1 and not main.dialogue.visible, "and the press does not begin the talk again: %s" % [walker.talked])
	_expect(main.notice.text != Main.NOTHING_NEAR, "nor tells of nobody near")
	# A neighbour of the same feature, a little ahead.
	walker.people[&"neighbour"] = QUIET + world.player.ahead() * ExplorationWorld.REACHES[-1]
	await _frames(2)
	_expect(world.mark_place() == WorldArt.over_person(walker.people[&"neighbour"]), "the neighbour has the mark at once: %s" % world.mark_place())
	await _press(KEY_F)
	_expect(walker.talked == [&"walker", &"neighbour"], "and answers at once: %s" % [walker.talked])
	await _talk()
	_forget(walker)
	# Somebody who answers last and follows.
	world.place_player(QUIET + Vector2(0, 60))
	await _frames(ceili(ExplorationWorld.TALKED_SECONDS * 60) + 2)
	var follower := _made_up({&"follower": world.player.position + Vector2(-20, 0)})
	follower.last = true
	await _frames(2)
	if world.mark_place() != WorldArt.over_person(follower.people[&"follower"]):
		_expect(false, "the follower has the mark where nobody else has: %s" % world.mark_place())
		return
	await _press(KEY_F)
	_expect(follower.talked == [&"follower"], "the follower speaks: %s" % [follower.talked])
	await _talk()
	follower.people[&"follower"] += Vector2(0, 5)
	await _frames(2)
	_expect(world.mark_place() == WorldFeature.NOBODY, "when it has followed a little, there is no mark over it: %s" % world.mark_place())
	await _press(KEY_F)
	_expect(follower.talked.size() == 1 and not main.dialogue.visible, "and the press does not begin the talk again: %s" % [follower.talked])
	await _frames(ceili(ExplorationWorld.TALKED_SECONDS * 60) + 2)
	_expect(world.mark_place() == WorldArt.over_person(follower.people[&"follower"]), "a moment later it has the mark again")
	_forget(follower)


## Only the talk that the press began keeps the speaker quiet: not a talk that the game
## begins by itself afterwards, such as the familiar learning something, and not once
## anything has changed, because then they may have something new to say.
func _test_quiet_only_after_own_talk() -> void:
	world.place_player(CORIN + Vector2(40, 0))
	world.player.face("left")
	await _frames(2)
	await _press(KEY_F)
	_expect(_is_corin_talking(), "Corin speaks")
	await _talk()
	await _frames(ceili(ExplorationWorld.TALKED_SECONDS * 60) + 2)
	main.dialogue.say("Wick", ["Something happens by itself."])
	await _frames(2)
	await _talk()
	_expect(world.mark_place() == WorldArt.over_person(CORIN), "after a talk he did not begin, Corin has the mark: %s" % world.mark_place())
	await _press(KEY_F)
	_expect(_is_corin_talking(), "and answers the first press at once")
	await _talk()
	main.session.world_state.set_fact(&"press_meant_news", true)
	await _frames(1)
	_expect(world.mark_place() == WorldArt.over_person(CORIN), "once something has changed, Corin has the mark at once: %s" % world.mark_place())
	await _press(KEY_F)
	_expect(_is_corin_talking(), "and answers at once")
	await _talk()
	await _press(KEY_F)
	_expect(not main.dialogue.visible, "when nothing has changed, the press after the last line still begins nothing")


func _test_arrival() -> void:
	world.place_player(IcehouseInside.DOOR)
	world.player.face("up")
	await _frames(3)
	await _press(KEY_F)
	await _frames(24)
	_expect(main.dialogue.visible, "the arrival talk starts after the door fades")
	await _talk()
	_expect(IcehouseInside.has_place(world.player.position), "the player is inside")
	_expect(world.mark_place() == WorldFeature.NOBODY, "the door stays quiet after the last line")
	await _frames(ceili(ExplorationWorld.TALKED_SECONDS * 60) + 2)
	_expect(world.mark_place() != WorldFeature.NOBODY, "then the door answers again")


## Somebody who keeps silent at first talks the next time: the next press is for them at once,
## not for somebody else nearby while they keep quiet.
func _test_silent_first() -> void:
	var town: WorldFeature = world.get_node("TownWater")
	world.place_player(town.place_of(&"porter") + Vector2(0, 30))
	world.player.face("up")
	await _frames(2)
	await _press(KEY_F)
	var silence := Remembrance.silence_of(&"porter", main.session)
	_expect(main.dialogue.visible and main.dialogue._message.text == silence, "the porter keeps silent at first: %s" % main.dialogue._message.text)
	await _talk()
	_expect(world.mark_place() == WorldArt.over_person(town.place_of(&"porter")), "then the porter has the mark at once: %s" % world.mark_place())
	await _press(KEY_F)
	_expect(main.dialogue.visible and main.dialogue._speaker.text == "Porter", "and talks at the next press: %s" % main.dialogue._speaker.text)
	await _talk()


## From every bank from which the snag in turn is within reach, it answers, not the reeds
## and not the stones.
func _test_pool(stage: int) -> void:
	var pool: Pool = world.get_node("Pool")
	var snag: Vector2 = Pool.ORIGIN + pool._snag_middle(stage)
	var basin := Rect2(Pool.ORIGIN + Pool.BASIN.position, Pool.BASIN.size)
	var banks := 0
	for x in range(int(basin.position.x) - 60, int(basin.end.x) + 61, 12):
		for y in range(int(basin.position.y) - 60, int(basin.end.y) + 61, 12):
			var place := Vector2(x, y)
			if world.limit_step(place, place) != place:
				continue
			for way: String in ["left", "right", "up", "down"]:
				world.place_player(place)
				world.player.face(way)
				var probe := place + world.player.ahead() * ExplorationWorld.REACHES[-1]
				if basin.has_point(place) or probe.distance_to(snag) >= Pool.REED_REACH:
					continue
				await _frames(1)
				banks += 1
				var mark := pool.mark_over(probe)
				var over_snag := WorldArt.over(pool._snags[stage]) + Vector2(pool._snags[stage].texture.get_width() * ExplorationWorld.PIXEL / 2.0, 0)
				if world.mark_place() != over_snag:
					_expect(false, "stage %d, from %s looking %s: the mark is over the snag, not %s (%s)" % [stage, place, way, world.mark_place(), mark])
					return
	_expect(banks > 10, "stage %d: the snag is tried from many places: %d" % [stage, banks])
	# And the press there begins the work.
	world.place_player(Vector2(snag.x, basin.end.y + 12))
	world.player.face("up")
	await _frames(2)
	await _press(KEY_F)
	_expect(pool._working and not main.dialogue.visible, "stage %d: from the near bank the snag is worked" % stage)


func _start(snags := 0, path := "") -> void:
	main = load("res://src/main/main.tscn").instantiate()
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	if not path.is_empty():
		PathDecision.make(main.session.world_state, path)
	if snags > 0:
		main.session.world_state.set_fact(Pool.SNAGS_CLEARED, snags)
	main.save_store = SaveStore.new(_path)
	root.add_child(main)
	world = main.world
	world._wild._safe_seconds = INF
	await _frames(3)
	world._wild.set_physics_process(false)
	moss = world.creature_named("Mossling")
	(moss.behavior_rules as CuriousBehavior).is_left_be = true


## Somebody made up who stands at these places, asked after every feature of the game.
func _made_up(people: Dictionary[StringName, Vector2]) -> MadeUp:
	var made_up: MadeUp = MadeUp.new()
	made_up.name = "MadeUp%d" % world._features.size()
	made_up.people = people
	made_up.session = main.session
	made_up.world = world
	made_up.dialogue = main.dialogue
	world._features.append(made_up)
	world.add_child(made_up)
	return made_up


func _forget(made_up: MadeUp) -> void:
	world._features.erase(made_up)
	made_up.queue_free()


func _put_moss(feet: Vector2) -> void:
	moss.is_in_sight = true
	moss.position = feet - Vector2(0, VisibleCreature.GROUND)
	moss.self_modulate.a = 1.0
	moss.show()


func _mark_is_over_moss() -> bool:
	return world.mark_place() == moss.mark_place()


func _is_corin_talking() -> bool:
	return main.dialogue.visible and main.dialogue._speaker.visible and main.dialogue._speaker.text == SPEAKER


func _talk() -> void:
	for press in 12:
		if not main.dialogue.visible:
			return
		await _press(KEY_F)
	_expect(not main.dialogue.visible, "the talk ends")


func _walk(action: StringName, ticks: int) -> void:
	Input.action_press(action)
	await _physics(ticks)
	Input.action_release(action)
	await _physics(1)


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await _frames(2)


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _physics(ticks: int) -> void:
	for tick in ticks:
		await physics_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
