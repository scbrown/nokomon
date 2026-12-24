extends SceneTree
## Plays the main scene with a temporary save: watch Brackenewt, clear two
## snags, restart, clear the third, name the newt, restart again.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Pool := preload("res://src/world/features/pool.gd")
## Where to stand, from the corner of the pool.
const AT_REEDS := Vector2(60, 20)
const AT_BRUSH := Vector2(190, 282)
const AT_LOG := Vector2(60, 282)
const AT_STUMP := Vector2(285, 150)

var failures := 0
var main: Main
var pool: Pool
var newt: VisibleCreature
var _folder: DirAccess
var _path: String


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_folder = DirAccess.create_temp("nokomon_pool_test")
	_path = _folder.get_current_dir().path_join("save.json")
	await _start()
	await _watch()
	await _clear_two()
	main.free()
	await _start()
	await _befriend()
	main.free()
	await _start()
	await _after()
	main.free()
	await _full_party()
	_folder = null
	print("pool: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _watch() -> void:
	_expect_stage(0)
	_expect(newt.visible, "the newt watches from the reeds")
	_expect(pool.blocks(Pool.ORIGIN + Vector2(144, 150)), "nobody walks on the water")
	_expect(not pool.blocks(Pool.ORIGIN + Vector2(-6, 150)), "the shore is free")
	var water := Rect2(Pool.ORIGIN + Pool.BASIN.position, Pool.BASIN.size)
	var plants := main.world.get_node("Scenery").get_children().filter(func(node: Node) -> bool: return node is Sprite2D and node.z_index == 0)
	_expect(not plants.is_empty(), "plants grow in the forest")
	_expect(not plants.any(func(plant: Sprite2D) -> bool: return water.has_point(plant.position)), "but none in the water")

	# Standing right beside it does not start a battle, whoever is asked.
	main.world.place_player(newt.position)
	await _physics(6)
	_expect(not newt.interact(), "the newt offers no battle")

	# It watches a player who stands still, and one who walks slowly.
	main.world.place_player(Pool.ORIGIN + AT_REEDS)
	await _physics(6)
	await _press(KEY_F)
	_expect(main.dialogue._message.text == Pool.OBSERVATIONS[0][0], "an observation: %s" % main.dialogue._message.text)
	_expect(not main.battle.visible, "and no battle")
	await _talk()
	await _walk("move_right", 10, 0.6)
	_expect(newt.visible, "slow steps are fine")

	# Hurried steps send it under water until it has been quiet for a while.
	await _walk("move_left", 6)
	_expect(not newt.visible, "it dives from hurried steps")
	await _press(KEY_F)
	_expect(main.dialogue._message.text == Pool.HIDING[0], "the player sees only rings")
	_expect(not main.battle.visible, "still no battle")
	await _talk()
	await _physics(_ticks(Pool.CALM_SECONDS))
	_expect(newt.visible, "it comes back when the player stands still")


func _clear_two() -> void:
	# The log lies under the brush.
	_stand_at(AT_LOG)
	await _press(KEY_F)
	_expect(main.dialogue._message.text.contains("brush"), "the log is held: %s" % main.dialogue._message.text)
	await _talk()
	_expect_stage(0)

	# Impatience: walking off lets the snag sink back.
	_stand_at(AT_BRUSH)
	await _press(KEY_F)
	await _physics(_ticks(Pool.WORK_SECONDS * 0.5))
	await _walk("move_right", 2)
	await _physics(_ticks(Pool.WORK_SECONDS * 1.5))
	_expect_stage(0)
	# The journal may have been saved meanwhile.
	var early := SaveStore.new(_path).load_save()
	_expect(early == null or early.world.get_fact(Pool.SNAGS_CLEARED, 0) == 0, "no snag to save yet")

	# Patience.
	var distance := _newt_distance()
	_stand_at(AT_BRUSH)
	await _press(KEY_F)
	_expect_stage(0)
	await _work()
	_expect_stage(1)
	_expect(SaveStore.new(_path).load_save().world.get_fact(Pool.SNAGS_CLEARED) == 1, "saved after the first snag")
	_expect(_newt_distance() < distance, "the newt comes nearer")
	distance = _newt_distance()

	_stand_at(AT_LOG)
	await _press(KEY_F)
	await _work()
	_expect_stage(2)
	_expect(_newt_distance() < distance, "and nearer")


func _befriend() -> void:
	_expect_stage(2)
	_expect(newt.position == pool._newt_place() and newt.visible, "after a restart the newt is where it was")
	_expect(main.session.party.size() == 1, "nobody has joined yet")
	_stand_at(AT_STUMP)
	await _press(KEY_F)
	await _physics(_ticks(Pool.WORK_SECONDS))
	_expect_stage(3)
	_expect(newt.visible, "the newt is out on the bank")
	await _press_until(func() -> bool: return main.dialogue._options.get_child_count() > 0)

	# A name of the player's own. The letters and Backspace only write.
	await _press(KEY_W)
	await _press(KEY_F)
	_expect(main.dialogue._entry.visible, "the player may write a name")
	var before := main.world.player.position
	# At first it takes no F, see tests/test_reader_pace.gd.
	await create_timer(HeldKeys.SETTLE_SECONDS + 0.1).timeout
	await _press(KEY_BACKSPACE)
	for letter in "Fwas d ":
		await _press(OS.find_keycode_from_string(letter) if letter != " " else KEY_SPACE, letter)
	await _press(KEY_TAB)
	await _press(KEY_ESCAPE)
	await _press(KEY_BACKSPACE)
	await _press(KEY_BACKSPACE)
	_expect(main.dialogue._entry.text == "Fwas ", "the name so far: '%s'" % main.dialogue._entry.text)
	_expect(not main.inventory.visible and main.world.player.position == before, "nothing else reacts")
	await _press(KEY_ENTER)
	var friend: CreatureInstance = main.session.party.back()
	_expect(main.session.party.size() == 2 and friend.definition.id == &"brackenewt", "Brackenewt joins")
	_expect(friend.nickname == "Fwas", "with its name: '%s'" % friend.nickname)
	# Befriending is worth as much as a battle won: 5 * 170. Ampust leads.
	var lead: CreatureInstance = main.session.party[0]
	_expect(main.progress.visible and main.progress._rows.size() == 1, "the EXP is shown, not for the new friend")
	_expect([lead.level, lead.experience] == [5, 850], "850 EXP for the leader: %s" % lead.experience)
	_expect(friend.experience == 0, "none for the new friend")
	var saved := SaveStore.new(_path).load_save()
	_expect(saved.party.size() == 2 and saved.party[0].experience == 850, "saved together with the friend")
	_expect(saved.world.get_fact(Pool.JOINED) == true, "and with the fact")
	await _press_until(func() -> bool: return not main.progress.visible)
	_expect(main.dialogue._message.text.contains("party"), "the player is told")
	await _talk()
	_expect(not newt.visible, "it has left the pool")


func _after() -> void:
	_expect_stage(3)
	_expect(not newt.visible, "after a restart it is still gone")
	_expect(main.session.party.size() == 2 and main.session.party[1].nickname == "Fwas", "and in the party")
	for place: Vector2 in [AT_REEDS, AT_STUMP, Pool.NEWT_PLACES[3]]:
		_stand_at(place)
		await _physics(6)
		await _press(KEY_F)
		# From the stump the player reaches the prints on the bank.
		var is_quiet: bool = not main.dialogue.visible or main.dialogue._speaker.text == "Webbed prints"
		_expect(is_quiet and not main.battle.visible, "the pool is quiet at %s: %s" % [place, main.dialogue._message.text])
		if main.dialogue.visible:
			await _talk()
	_expect(main.session.party.size() == 2 and main.session.sanctuary.is_empty(), "it joins only once")


## Closed between the last snag and the name, with six in the party.
func _full_party() -> void:
	DirAccess.remove_absolute(_path)
	await _start()
	while main.session.party.size() < GameSession.MAX_PARTY_SIZE:
		main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 3))
	main.session.world_state.set_fact(Pool.SNAGS_CLEARED, 3)
	main.session.save()
	main.free()
	await _start()
	_expect(newt.visible, "the newt waits on the bank")
	_stand_at(Pool.NEWT_PLACES[3] + Vector2(48, 0))
	await _press(KEY_F)
	await _press_until(func() -> bool: return main.dialogue._options.get_child_count() > 0)
	await _press(KEY_F)
	_expect(main.session.party[0].experience == 850, "the leader gets all of it")
	_expect(main.session.party[1].experience == 425, "the rest of the party half")
	await _press_until(func() -> bool: return not main.progress.visible)
	_expect(main.dialogue._message.text.contains("sanctuary"), "the player is told: %s" % main.dialogue._message.text)
	await _talk()
	var saved := SaveStore.new(_path).load_save()
	_expect(saved.party.size() == GameSession.MAX_PARTY_SIZE, "the party stays full")
	_expect(saved.sanctuary.size() == 1 and saved.sanctuary[0].nickname == "Brackenewt", "the newt is in the sanctuary")
	_expect(saved.world.get_fact(Pool.JOINED) == true, "and that is saved")
	main.free()


func _start() -> void:
	main = load("res://src/main/main.tscn").instantiate()
	# The familiar is named already, so there is no opening scene.
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	main.save_store = SaveStore.new(_path)
	root.add_child(main)
	await _settle()
	pool = main.world.get_node("Pool")
	newt = main.world.creature_named("Brackenewt")


func _expect_stage(stage: int) -> void:
	_expect(main.session.world_state.get_fact(Pool.SNAGS_CLEARED, 0) == stage, "%d snags cleared" % stage)
	var left := pool._snags.filter(func(snag: Sprite2D) -> bool: return snag.visible).size()
	_expect(left == 3 - stage, "%d snags in the water at stage %d" % [left, stage])
	var water := _open_water()
	_expect(water > 0 if stage > 0 else water == 0, "open water at stage %d: %d" % [stage, water])
	if stage > 0:
		_expect(water > _open_water(stage - 1), "more water than before stage %d" % stage)


## Pixels of clear water in the picture of the pool.
func _open_water(stage := -1) -> int:
	var image: Image = pool._surface.get_image() if stage < 0 else pool._paint_surface(stage)
	var total := 0
	for y in image.get_height():
		for x in image.get_width():
			total += int(image.get_pixel(x, y).is_equal_approx(Color("#2f6880")))
	return total


## How far the newt is from where it comes ashore, once it has swum there.
func _newt_distance() -> float:
	return newt.position.distance_to(Pool.ORIGIN + Pool.NEWT_PLACES[3])


func _stand_at(place: Vector2) -> void:
	main.world.place_player(Pool.ORIGIN + place)


## Stand still until the snag is loose, and hear what happens.
func _work() -> void:
	await _physics(_ticks(Pool.WORK_SECONDS))
	_expect(main.dialogue.visible, "the player is told what changes")
	await _physics(_ticks(1.0))
	await _talk()


func _talk() -> void:
	await _press_until(func() -> bool: return not main.dialogue.visible)


func _press_until(done: Callable) -> void:
	for press in 10:
		if done.call():
			return
		await _press(KEY_F)
	_expect(done.call(), "the talk moves on")


func _walk(action: StringName, ticks: int, strength := 1.0) -> void:
	Input.action_press(action, strength)
	await _physics(ticks)
	Input.action_release(action)
	await _physics(1)


func _press(code: Key, letter := "") -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.unicode = letter.unicode_at(0) if pressed and not letter.is_empty() else 0
		event.pressed = pressed
		Input.parse_input_event(event)
	await _settle()


func _settle() -> void:
	await process_frame
	await process_frame


func _ticks(seconds: float) -> int:
	return ceili(seconds * 60) + 4


func _physics(ticks: int) -> void:
	for tick in ticks:
		await physics_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
