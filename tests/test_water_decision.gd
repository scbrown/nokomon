extends SceneTree
## Plays the water decision in the main scene with a temporary save, once for
## each answer, with a restart after it.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const MILL := Vector2(735, 336)
const TRACKS := Vector2(1872, 696)
const SLUICE := Vector2(2721, 570)
const REEDS := Vector2(1578, 557)
const SNAG := Vector2(1708, 819)
const TREAT := &"moss_biscuit"
const PEOPLE := {"Elder": Vector2(309, 420), "Child": Vector2(576, 420), "Porter": Vector2(840, 555)}

var failures := 0
var _path: String


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	var folder := DirAccess.create_temp("nokomon_water_test")
	_path = folder.get_current_dir().path_join("save.json")
	for goes_to: String in ["town", "pool"]:
		await _play(goes_to)
		if FileAccess.file_exists(_path):
			DirAccess.remove_absolute(_path)
	folder = null
	print("water decision: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _play(goes_to: String) -> void:
	var main := await _start()
	var friend := CreatureInstance.new(ContentCatalog.creature(&"brackenewt"), 4, "Puddle")
	main.session.add_friend(friend)
	# The townspeople have already given their presents, and just talk.
	for present: StringName in [&"bowler_hat", &"knitted_scarf"]:
		main.session.inventory.add_item(ContentCatalog.item(present))

	# Before: both needs can be learned, and the spring is closed.
	_expect_places(main, ["mill_standing", "garden_beans_brown", "lamp_dark", "mill_keeper", "sluice_shut"], ["window_shuttered", "lamp_lit"])
	_expect_pool(main, "pool_low")
	var before := await _hear_everyone(main)
	var need: String = " ".join(await _talk(main, MILL))
	_expect(need.contains("wheel") and need.contains("sluice"), "the mill keeper tells the town's need: " + need)
	need = " ".join(await _talk(main, TRACKS))
	_expect(need.contains("gone") and need.contains("Hollow"), "the tracks tell the pool's need: " + need)
	_expect((await _walk_right(main, Vector2(2500, 510))) < 2544, "roots close the way")
	_expect((await _walk_right(main, Vector2(2500, 230))) < 2544, "and there is no way around")
	_expect((await _walk_right(main, Vector2(2500, 900))) < 2544, "on either side")
	_expect((await _talk(main, Vector2(2523, 591))).size() > 0, "the roots explain themselves")
	_expect(WaterDecision.made(main.session.world_state) == "", "nothing is decided")

	# Calm: the way opens, and both costs are named before the choice.
	main.session.world_state.set_fact(&"guardian_calmed", true)
	_expect((await _walk_right(main, Vector2(2500, 510))) > 2640, "the way to the sluice is open")
	_expect((await _walk_right(main, Vector2(2500, 230))) < 2544, "only through the gap")
	var told := " ".join(await _decide(main, 2, -1))
	_expect(told.contains("Brackenewts are gone") and told.contains("mill keeper has to leave"), "both costs: " + told)
	_expect(WaterDecision.made(main.session.world_state) == "", "it can be left for later")
	var option := 0 if goes_to == "town" else 1
	await _decide(main, option, 0)
	_expect(WaterDecision.made(main.session.world_state) == "" and not main.dialogue.visible, "it asks once more")
	told = " ".join(await _decide(main, option, 1))
	_expect(WaterDecision.made(main.session.world_state) == goes_to, "decided: " + goes_to)
	_expect(told.contains("Wick") and told.contains(WaterDecision.rival_lines(goes_to)[0]), "the familiar and the rival react: " + told)
	await _watch_closing(main)
	_expect(not _pictures(main).has("corin"), "the rival has gone again")
	await _check_result(main, goes_to, before)
	main.free()

	# The save written at the decision is enough.
	main = await _start()
	_expect(WaterDecision.made(main.session.world_state) == goes_to, "still decided after a restart")
	await _check_result(main, goes_to, before)
	_expect((await _talk(main, SLUICE)).size() == 1 and WaterDecision.made(main.session.world_state) == goes_to, "it is final")
	await _check_rest(main, goes_to)


## The closing scene has its own test.
func _watch_closing(main: Main) -> void:
	while not main.world.player.input_enabled:
		if main.dialogue.visible:
			await _press(KEY_F)
		await process_frame


func _check_result(main: Main, goes_to: String, before: Array[String]) -> void:
	var newt := main.world.creature_named("Brackenewt")
	if goes_to == "town":
		_expect_places(
			main, ["mill_turning", "garden_beans_green", "garden_cabbage_green", "lamp_lit", "mill_keeper", "pool_dry", "reeds_dry", "sluice_town"],
			["window_shuttered", "lamp_dark", "mill_standing", "mirewarden_idle_0", "reeds_choked", "reeds_green", "snag_log"]
		)
		_expect(not newt.visible, "the wild Brackenewts are gone")
		for place: Vector2 in [REEDS, SNAG]:
			# Toward the pool, and not to the stones by the path.
			main.world.player.face("up")
			var said := await _talk(main, place)
			_expect(said.is_empty(), "nothing is left to do at the dry pool: %s: %s" % [place, said])
			await _physics(40)
		_expect(not newt.visible and main.session.world_state.get_fact(&"pool_snags_cleared", 0) == 0, "and no snag to clear")
	else:
		_expect_places(
			main, ["mill_standing", "garden_beans_brown", "garden_cabbage_brown", "lamp_dark", "window_shuttered", "reeds_green", "mirewarden_idle_0", "sluice_pool", "snag_log"],
			["mill_keeper", "lamp_lit", "pool_dry", "reeds_choked", "mill_turning"]
		)
		_expect(" ".join(await _talk(main, MILL)).contains("Closed"), "a note at the mill")
		_expect_pool(main, "pool_full")
		_expect(newt.visible and (await _talk(main, REEDS)).size() > 0, "the wild Brackenewt is still there")
		await _check_newcomer(main)
	var tracks := " ".join(await _talk(main, TRACKS))
	_expect(tracks.contains("Puddle"), "the befriended Brackenewt reacts: " + tracks)
	var after := await _hear_everyone(main)
	for index in after.size():
		_expect(after[index] != before[index] and after[index] != "", "a new line: " + after[index])


func _check_newcomer(main: Main) -> void:
	var newcomer: VisibleCreature = main.world.get_node("PoolWater")._newcomer
	main.world.place_player(newcomer.position + Vector2(0, 42))
	await _physics(4)
	await _press(KEY_F)
	var is_weak := main.session.party[0].level < 10
	_expect(main.dialogue.visible == is_weak and main.battle.visible != is_weak, "a weak party hears first that it is much too strong")
	await _battle_it(main)
	_expect(main.battle.visible, "the new creature can be met")
	_expect(main.battle.state.active(1).definition == ContentCatalog.creature(&"mirewarden"), "and is a Mirewarden")
	while main.battle.menu.get_child_count() == 0:
		await process_frame
	_expect(main.battle.state.active(1).level == 8, "fully grown: level %d" % main.battle.state.active(1).level)
	(main.battle.menu.get_node("Withdraw") as Button).pressed.emit()
	await main.battle.hidden
	await _settle()
	_expect(not newcomer.visible and not newcomer.interact(), "it stays away for a while")

	# It comes back once the player is not near, and can be beaten.
	newcomer.away_seconds = 0.0
	await _physics(4)
	_expect(not newcomer.visible, "not while the player is there")
	main.world.place_player(newcomer.position + Vector2(-400, 0))
	await _physics(4)
	_expect(newcomer.visible, "then it is back")
	main.session.heal_party()
	main.world.place_player(newcomer.position + Vector2(0, 42))
	await _physics(4)
	await _press(KEY_F)
	await _battle_it(main)
	while main.battle.menu.get_child_count() == 0:
		await process_frame
	(main.battle.menu.get_node("Offer Food") as Button).pressed.emit()
	var said := {}
	while main.battle.menu.get_child_count() == 0:
		said[main.battle._label_of(main.battle._message).text] = true
		if main.battle._sign.text.contains("GO ON"):
			await _press(KEY_F)
		await process_frame
	_expect(said.has("The wild Mirewarden does not want your food. It means to stay here."), "it refuses food in words: %s" % [said.keys()])
	# Strong enough to strike first and to stand.
	var leader := main.battle.state.active(0)
	leader.level = 20
	leader.current_hp = leader.max_hp()
	main.battle.state.active(1).current_hp = 1
	while main.battle.visible:
		if main.battle.menu.get_child_count() > 0:
			main.battle._chosen.emit(main.battle.state.available_actions(0)[0])
		await process_frame
	_expect(main.battle.state.result() == &"won", "the battle is won")
	while not main.world.player.input_enabled:
		await _press(KEY_F)
	_expect(newcomer.level == 9 and not newcomer.visible, "the next one is a level higher")
	main.session.heal_party()


## The clinic heals either way. Only a turning mill has something to give.
## Restarts on the way, and frees the last scene.
func _check_rest(main: Main, goes_to: String) -> void:
	var gift := 1 if goes_to == "town" else 0
	var start := _treats(main)
	await _talk(main, MILL)
	_expect(_treats(main) == start, "no treat without a rest")
	for round in 2:
		main.session.party[0].receive_damage(5)
		main.world.get_node("Clinic")._put_player(ClinicInside.at(Vector2(218, 276)), "up")
		await _physics(3)
		await _press(KEY_F)
		await _listen(main)
		_expect(not main.session.needs_care(), "the clinic works")
		if round == 1:
			# A treat still waits after a restart.
			main.free()
			main = await _start()
		await _talk(main, MILL)
		_expect(_treats(main) == start + gift * (round + 1), "treats after rest %d: %d" % [round + 1, _treats(main) - start])
		await _talk(main, MILL)
		_expect(_treats(main) == start + gift * (round + 1), "one for each rest")
	if gift == 0:
		main.free()
		return
	var limit := ContentCatalog.item(TREAT).max_stack
	main.session.inventory.add_item(ContentCatalog.item(TREAT), limit)
	main.session.heal_party()
	await _talk(main, MILL)
	main.session.inventory.remove_item(TREAT)
	await _talk(main, MILL)
	_expect(_treats(main) == limit, "a treat that does not fit is kept")
	main.free()


func _hear_everyone(main: Main) -> Array[String]:
	var lines: Array[String] = []
	for id: String in PEOPLE:
		var heard := await _talk(main, PEOPLE[id])
		# Once there is something to remember they begin with that, see Remembrance, and so does
		# whoever speaks for what their group proposes, see Proposals.
		var who := StringName(id.to_lower())
		var remembers := Remembrance.is_told(who, main.session) or Proposals.DECISIONS.any(
			func(decision: StringName) -> bool: return not Proposals.groups_of(who, decision).is_empty()
		)
		_expect(heard.size() == 1 or (heard.size() > 1 and remembers), "%s says one line: %s" % [id, heard])
		lines.append(heard[-1] if not heard.is_empty() else "")
	return lines


## Goes through the sluice's questions. Returns every line on the way.
func _decide(main: Main, option: int, confirm: int) -> PackedStringArray:
	var heard := await _talk(main, SLUICE)
	await _pick(main, option)
	if confirm >= 0:
		await _pick(main, confirm)
	heard.append_array(await _listen(main))
	return heard


func _pick(main: Main, index: int) -> void:
	_expect(main.dialogue._options.get_child_count() > index, "there is an option %d" % index)
	for step in index:
		await _press(KEY_S)
	await _press(KEY_F)


## Interact here and read on until the box closes or asks something.
func _talk(main: Main, place: Vector2) -> PackedStringArray:
	main.world.place_player(place)
	await _physics(3)
	await _press(KEY_F)
	return await _listen(main)


func _listen(main: Main) -> PackedStringArray:
	var heard: PackedStringArray = []
	while main.dialogue.visible and main.dialogue._options.get_child_count() == 0:
		heard.append(main.dialogue._speaker.text + ": " + main.dialogue._message.text)
		await _press(KEY_F)
	return heard


func _walk_right(main: Main, from: Vector2) -> float:
	main.world.place_player(from)
	Input.action_press("move_right")
	await _physics(80)
	Input.action_release("move_right")
	await _physics(1)
	return main.world.player.position.x


func _expect_places(main: Main, present: Array[String], absent: Array[String]) -> void:
	var pictures := _pictures(main)
	for picture in present:
		_expect(pictures.has(picture), "%s is shown" % picture)
	for picture in absent:
		_expect(not pictures.has(picture), "%s is not shown" % picture)


## The pool feature paints its water itself.
func _expect_pool(main: Main, picture: String) -> void:
	var pool := main.world.get_node("Pool")
	var shown: Image = pool._surface.get_image()
	var expected: Image = (load("res://assets/gen/%s.png" % picture) as Texture2D).get_image()
	var middle := expected.get_size() / 2
	_expect(pool.visible and shown.get_pixelv(middle) == expected.get_pixelv(middle), "%s is shown" % picture)


## The names of all pictures that the water features show now.
func _pictures(main: Main) -> Dictionary:
	var names := {}
	for feature_name: String in ["TownWater", "PoolWater", "Pool", "Sluice"]:
		var feature := main.world.get_node_or_null(feature_name)
		_expect(feature != null, "%s is in the world" % feature_name)
		if feature == null:
			continue
		for node: Node in feature.find_children("*", "", true, false):
			if node.is_queued_for_deletion() or not (node as CanvasItem).is_visible_in_tree():
				continue
			if node is Sprite2D:
				names[node.texture.resource_path.get_file().get_basename()] = true
			elif node is AnimatedSprite2D:
				var frames: SpriteFrames = node.sprite_frames
				var path := frames.resource_path
				if path.is_empty():
					path = frames.get_frame_texture(&"default", 0).resource_path.trim_suffix("_0.png")
				names[path.get_file().get_basename().trim_suffix("_frames")] = true
			elif node is VisibleCreature:
				names[node.creature_texture.resource_path.get_file().get_basename()] = true
	return names


func _treats(main: Main) -> int:
	var entry := main.session.inventory.find_entry(TREAT)
	return entry.quantity if entry != null else 0


func _start() -> Main:
	var main: Main = load("res://src/main/main.tscn").instantiate()
	# No opening scene, and light enough to walk into the Hollow.
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	main.session.world_state.set_fact(&"adaptation_glow", true)
	main.save_store = SaveStore.new(_path)
	root.add_child(main)
	await _settle()
	return main


## The second answer, if there is a question whether to battle. It takes none in its first moment.
func _battle_it(main: Main) -> void:
	if not main.dialogue.visible:
		return
	await create_timer(HeldKeys.SETTLE_SECONDS).timeout
	await _press(KEY_S)
	await _press(KEY_F)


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
