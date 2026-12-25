extends SceneTree
## A press goes to whom the player means: the nearest of all who could answer, features and
## creatures alike, and of two about as near the one the player looks at; the mark hangs
## over that one. The press after the last line of a talk does not begin it again, while
## somebody else answers at once. At the pool the snag in turn answers before the reeds and
## the stones beside it.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Pool := preload("res://src/world/features/pool.gd")
const CORIN := Vector2(1014, 501)
const SPEAKER := "Corin Vale"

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


func _start(snags := 0) -> void:
	main = load("res://src/main/main.tscn").instantiate()
	main.session.world_state.set_fact(&"familiar_name", "Wick")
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
