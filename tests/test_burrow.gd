extends SceneTree
## Plays the main scene with a temporary save: the familiar runs to the burrow, two
## stones go while the player stands still, it learns to dig once and for good, turns
## up what lies buried, opens the way under the stump, and rests in the den.

const Burrow := preload("res://src/world/features/burrow.gd")
const Buried := preload("res://src/world/features/buried.gd")
const Tunnel := preload("res://src/world/features/tunnel.gd")
const BESIDE := Burrow.PLACE + Vector2(0, 75)

var failures := 0
var _folder: DirAccess
var _path: String
var _main: Main
var _familiar: WorldFeature


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	# Six times as fast, in the same steps of a sixtieth of a second.
	Engine.time_scale = 6.0
	Engine.physics_ticks_per_second = 360
	Engine.max_physics_steps_per_frame = 12
	_folder = DirAccess.create_temp("nokomon_burrow_test")
	_path = _folder.get_current_dir().path_join("save.json")
	await _start()
	await _before()
	await _stones()
	await _finds()
	await _way_down()
	await _den()
	await _glow_stays()
	_main.free()
	_folder = null
	print("burrow: %d failure(s)" % failures)
	quit(1 if failures else 0)


## Without the lesson nothing gives way, and nothing is lost by trying.
func _before() -> void:
	# One that is far from the burrow, where the familiar has reasons of its own.
	var find: Dictionary = Buried.FINDS[1]
	var had := _count(find.item)
	_main.world.place_player(find.place + Vector2(0, 20))
	await _physics(200)
	_expect(_familiar._sender == null, "it does not dig yet")
	await _press(KEY_F)
	_expect(_main.dialogue.visible, "the turned earth is looked at")
	await _finish_talk()
	_expect(_count(find.item) == had, "and nothing is found")
	_main.world.place_player(DenInside.STUMP)
	await _physics(200)
	await _press(KEY_F)
	_expect(_main.dialogue.visible and not _fact(Tunnel.OPEN), "the stump is packed with earth")
	await _finish_talk()
	Input.action_press("move_up")
	await _physics(40)
	Input.action_release("move_up")
	_expect(not DenInside.has_place(_main.world.player.position), "there is no way in")


func _stones() -> void:
	var burrow := _main.world.get_node("Burrow")
	var player := _main.world.player
	_main.world.place_player(BESIDE)
	Input.action_press("move_up")
	await _physics(40)
	Input.action_release("move_up")
	_expect(player.position.y > Burrow.PLACE.y + 20, "nobody walks over the burrow: %s" % player.position)
	_main.world.place_player(BESIDE)
	await _physics(4)
	await _press(KEY_F)
	_expect(_main.dialogue.visible and not burrow._lifting, "first the burrow is only looked at")
	await _finish_talk()
	_expect(StoryGuide.step(_main.session.party, _main.session.world_state) != StoryGuide.BURROW, "the guide says nothing of it yet")
	await _physics(90)
	_expect(_familiar.is_there(burrow), "the familiar runs to the burrow by itself")

	# A step scares the vole away.
	await _until(func() -> bool: return burrow._watched > 0.5)
	_expect(burrow._watched > 0.5 and burrow._vole.visible, "the vole comes when it is quiet")
	Input.action_press("move_left")
	await _physics(3)
	Input.action_release("move_left")
	_expect(burrow._watched == 0.0 and burrow._broken_off > 0.0, "a step scares it, and the game says so")

	for stone in 2:
		await _until(func() -> bool: return burrow._stuck)
		_expect(burrow._stuck, "stone %d stops the vole" % stone)
		_expect(_main.session.journal.has_watched(Burrow.SPECIES), "and the journal knows how it lives")
		# Moving lets the stone fall back.
		await _press(KEY_F)
		await _physics(30)
		_expect(burrow._lifting, "the player lifts stone %d" % stone)
		Input.action_press("move_right")
		await _physics(3)
		Input.action_release("move_right")
		_expect(not burrow._lifting and burrow._cleared() == stone, "moving lets it fall back")
		await _press(KEY_F)
		await _until(func() -> bool: return burrow._cleared() > stone)
		_expect(burrow._cleared() == stone + 1, "standing still moves stone %d" % stone)
		_expect(_saved(Burrow.STONES) == stone + 1, "and it is saved")
		_expect(not _main.session.familiar.digs(), "nothing learned yet")
		_expect(not _main.battle.visible, "nobody battles")
		if stone == 0:
			await _finish_talk()

	# Closed before the end: the rest is done after a restart.
	await _start()
	burrow = _main.world.get_node("Burrow")
	_expect(not _main.session.familiar.digs(), "still nothing learned after a restart")
	_main.world.place_player(BESIDE)
	await _until(func() -> bool: return _main.session.familiar.digs())
	_expect(_main.session.familiar.digs(), "it digs along, and has learned it")
	_expect(_saved(Familiar.BURROW_FACT) == true, "and it is saved")
	_expect(_main.dialogue.visible and _main.dialogue._message.text.contains("home"), "the game explains it")
	_expect(_familiar.companion.sprite_frames == Familiar.FRAMES["_burrow"], "and it shows")
	_expect(not _main.session.familiar.glows(), "it does not glow from it")
	_expect(_main.session.party.size() == 1, "nobody joined, and nobody battled")
	await _finish_talk()

	await _start()
	_main.world.place_player(BESIDE)
	await _physics(400)
	_expect(not _main.dialogue.visible, "it is explained only once")
	_expect(_familiar.companion.sprite_frames == Familiar.FRAMES["_burrow"], "it still shows after a restart")
	var poses := {}
	for frame in 540:
		await physics_frame
		poses[String(_familiar.companion.animation).get_slice("_", 0)] = true
	_expect(poses.has("dig") and poses.has("rest"), "at rest it scratches the ground now and then: %s" % [poses.keys()])


func _finds() -> void:
	var buried := _main.world.get_node("Buried")
	for index in Buried.FINDS.size():
		var find: Dictionary = Buried.FINDS[index]
		var item := ContentCatalog.item(find.item)
		_expect(item != null, "%s holds something" % find.id)
		var had := _count(find.item)
		# The player only stands near it and touches nothing.
		var near: Vector2 = find.place + Vector2(0, 45)
		if find.place.x > ExplorationWorld.HOLLOW_X:
			_main.session.world_state.set_fact(Familiar.GLOW_FACT, true)
		_expect(not _main.world._is_blocked(near), "%s can be reached" % find.id)
		_main.world.place_player(near)
		await _until(func() -> bool: return buried._uncovered.has(index))
		_expect(buried._uncovered.has(index), "the familiar turns up %s by itself" % find.id)
		_expect(_count(find.item) == had, "%s is not yet picked up" % find.id)
		await _press(KEY_F)
		_expect(_count(find.item) == had + find.count, "%s: %d more" % [find.id, find.count])
		_expect(_saved(buried._fact(index)) == true, "%s is saved" % find.id)
		await _finish_talk()
		await _physics(120)
		_expect(buried._target != index and not buried._uncovered.has(index), "%s is found once" % find.id)
		_expect(_familiar.companion.position.distance_to(near) < 100.0, "the familiar comes back from %s" % find.id)
	_main.session.world_state.set_fact(Familiar.GLOW_FACT, false)
	_main.session.save()


func _way_down() -> void:
	var tunnel := _main.world.get_node("Tunnel")
	_expect(StoryGuide.step(_party_of_two(), _with_pool()) == StoryGuide.TUNNEL, "the guide speaks of the stump")
	_main.world.place_player(DenInside.STUMP + Vector2(0, 120))
	await _until(func() -> bool: return _fact(Tunnel.OPEN))
	_expect(_fact(Tunnel.OPEN) and _saved(Tunnel.OPEN) == true, "the familiar opens the way by itself, and it is saved")
	await _finish_talk()
	await _until(func() -> bool: return String(_familiar.companion.animation) == "peek_down")
	_expect(_familiar.is_there(tunnel), "it looks out and waits")
	Input.action_press("move_up")
	await _until(func() -> bool: return tunnel._is_inside)
	Input.action_release("move_up")
	await _physics(40)
	_expect(DenInside.has_place(_main.world.player.position), "walking up leads into the den")
	_expect(_main.dialogue.visible and _saved(Tunnel.FOUND) == true, "which is told once and saved")
	await _finish_talk()
	_expect(_familiar.companion.position.distance_to(_main.world.player.position) < 110.0, "the familiar comes along")


func _den() -> void:
	# Whatever lies below the world keeps to its own ground.
	var night := Rect2(DenInside.at(DenInside.DARK.position), DenInside.DARK.size * DenInside.PIXEL)
	_expect(not night.intersects(Rect2(ExplorationWorld.LANE_CORNER, ExplorationWorld.LANE_SIZE)), "the den is clear of the lane")
	_expect(not night.intersects(Rect2(ClinicInside.at(ClinicInside.DARK.position), ClinicInside.DARK.size * ClinicInside.PIXEL)), "and of the clinic")
	var tunnel := _main.world.get_node("Tunnel")
	var player := _main.world.player
	var ground := _reachable(DenInside.BY_WAY_IN)
	for zone: Rect2 in [DenInside.MAT, DenInside.MURAL_REACH, DenInside.STORE_REACH, DenInside.NEST_REACH]:
		_expect(ground.any(func(place: Vector2) -> bool: return zone.has_point(place)), "%s can be reached" % zone)
	for place in ground:
		_expect(place.y > 80 and place.y < 208, "nobody walks up the wall: %s" % place)

	var friend := _main.session.party[0]
	friend.current_hp = 1
	_main.world.player.position = DenInside.at(Vector2(232, 146))
	await _physics(4)
	await _press(KEY_F)
	await _press(KEY_ENTER)
	_expect(friend.current_hp == 1, "the first answer changes nothing")
	await _physics(30)
	tunnel._offer_rest()
	await _settle()
	await _press(KEY_DOWN)
	await _press(KEY_ENTER)
	await _until(func() -> bool: return _main.dialogue.visible)
	_expect(friend.current_hp == friend.max_hp(), "a rest heals the party")
	await _finish_talk()

	# A save from inside goes on at the stump, whatever the den looks like by then.
	_main.world.player.position = DenInside.at(DenInside.BY_WAY_IN)
	_expect(_main.session.save(), "it saves inside")
	_expect(SaveStore.new(_path).load_save().player_position == DenInside.STUMP, "at the place of the stump")
	Input.action_press("move_down")
	await _until(func() -> bool: return not tunnel._is_inside)
	Input.action_release("move_down")
	await _physics(40)
	_expect(player.position.distance_to(DenInside.STUMP) < 40.0, "and out again: %s" % player.position)
	_expect(not player.indoor_limits.is_valid(), "the world's own limits are back")
	_expect(_main.world._camera.limit_bottom == ExplorationWorld.WORLD_SIZE.y, "and its view")
	_expect(_main.world._wild.is_physics_processing(), "and its creatures move")
	await _start()
	_expect(_main.world.player.position == DenInside.STUMP, "the game goes on at the stump")
	_expect(_main.world.get_node("Tunnel")._is_open(), "which is still open")


## Both at once, in the order that the other test does not play.
func _glow_stays() -> void:
	_main.session.world_state.set_fact(Familiar.GLOW_FACT, true)
	_main.session.save()
	await _start()
	_expect(_main.session.familiar.glows() and _main.session.familiar.digs(), "it glows and digs")
	_expect(_familiar.companion.sprite_frames == Familiar.FRAMES["_glow_burrow"], "both show")
	_expect(_main.dialogue.portrait_of(_main.session.familiar.called()) == Familiar.PORTRAITS["_glow_burrow"], "in the portrait, too")
	_main.world.place_player(Vector2(1880, 510))
	Input.action_press("move_right")
	await _physics(90)
	Input.action_release("move_right")
	_expect(_main.world.player.position.x > ExplorationWorld.HOLLOW_X, "the Hollow is as open as before")
	_expect(_main.world.get_node("HollowDark")._radius == _main.world.get_node("HollowDark").RADIUS, "and as light")


## Places in the den, in source pixels, that a step of four pixels leads to.
func _reachable(from: Vector2) -> Array[Vector2]:
	var den: DenInside = _main.world.get_node("Tunnel")._den
	var seen: Dictionary[Vector2, bool] = {from: true}
	var next: Array[Vector2] = [from]
	while not next.is_empty():
		var at: Vector2 = next.pop_back()
		for step: Vector2 in [Vector2(4, 0), Vector2(-4, 0), Vector2(0, 4), Vector2(0, -4)]:
			var to := at + step
			if not seen.has(to) and den.limit_step(DenInside.at(at), DenInside.at(to)) == DenInside.at(to):
				seen[to] = true
				next.append(to)
	return Array(seen.keys(), TYPE_VECTOR2, &"", null)


func _party_of_two() -> Array[CreatureInstance]:
	var party: Array[CreatureInstance] = []
	for index in 2:
		party.append(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 4))
	return party


## The facts of this game, as if the pool ran free and the familiar glowed.
func _with_pool() -> WorldState:
	var state := WorldState.new()
	for fact: StringName in [Burrow.STONES, Familiar.BURROW_FACT, Tunnel.FOUND]:
		state.set_fact(fact, _main.session.world_state.get_fact(fact))
	for fact: StringName in [&"brackenewt_joined", &"adaptation_glow"]:
		state.set_fact(fact, true)
	state.set_fact(&"familiar_name", "Wick")
	return state


func _start() -> void:
	if _main != null:
		_main.free()
	else:
		var session := GameSession.new()
		session.store = SaveStore.new(_path)
		session.world_state.set_fact(&"familiar_name", "Wick")
		session.party.append(CreatureInstance.new(ContentCatalog.creature(&"ampust"), 5))
		session.save()
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(_path)
	root.add_child(_main)
	await _settle()
	_familiar = _main.world.get_node("Familiar")


func _fact(id: StringName) -> bool:
	return _main.session.world_state.get_fact(id) == true


func _saved(id: StringName) -> Variant:
	return SaveStore.new(_path).load_save().world.get_fact(id)


func _count(id: StringName) -> int:
	var entry := _main.session.inventory.find_entry(id)
	return entry.quantity if entry != null else 0


func _finish_talk() -> void:
	for press in 8:
		if not _main.dialogue.visible:
			return
		await _press(KEY_F)
	_expect(false, "the talk comes to an end")


## Until it is so, but no longer than twelve seconds of the game.
func _until(reached: Callable) -> void:
	for frame in 720:
		if reached.call():
			return
		await physics_frame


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
