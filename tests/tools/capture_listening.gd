extends SceneTree
## Pictures of the familiar and the very old ones in the running game, with a temporary
## save, into an existing folder.
##
##     godot --path . --resolution 1280x720 --script res://tests/tools/capture_listening.gd -- <folder> [upright] [names]
##
## Without names it takes all of SHOTS. With `upright` the window is that of a phone.

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")
const Guardian := preload("res://src/world/features/guardian.gd")
const BY_GUARDIAN := Vector2(2436, 440)

const SHOTS: Array[String] = [
	"1-its-turn", "2-your-turn", "3-learned", "4-offers", "5-asks", "6-answers", "7-the-stone",
	"8-the-shell", "9-which-year", "10-what-came-after", "11-around", "12-through", "13-lane",
	"14-clue", "15-the-pictures", "16-they-come", "17-they-pass", "18-around-few",
	"19-journal", "20-decisions", "21-evening",
]

var _folder: String
var _path: String
var _size := Vector2i(1280, 720)


func _initialize() -> void:
	DrawSeldom.start(self)
	call_deferred("_run")


func _run() -> void:
	var arguments := Array(DrawSeldom.words())
	_folder = arguments.pop_front()
	if "upright" in arguments:
		arguments.erase("upright")
		_size = Vector2i(720, 1280)
	root.size = _size
	var temporary := DirAccess.create_temp("nokomon_listening_pictures")
	_path = temporary.get_current_dir().path_join("save.json")
	for shot in SHOTS:
		if DrawSeldom.wants(shot) and (arguments.is_empty() or shot in arguments):
			await _shoot(shot)
	temporary = null
	quit()


func _shoot(shot: String) -> void:
	match shot:
		"1-its-turn", "2-your-turn", "3-learned":
			var main := _start(WaterDecision.POOL, "", false)
			main.world.place_player(BY_GUARDIAN)
			main.world.player.face("up")
			var listening: WorldFeature = main.world.get_node("Listening")
			listening._lesson.rounds = 1 if shot != "3-learned" else 2
			if shot == "1-its-turn":
				await _seconds(2.2)
			else:
				await _seconds(4.2)
			if shot == "3-learned":
				Input.action_press("move_left")
				await _seconds(0.2)
				Input.action_release("move_left")
				await _seconds(1.2)
			await _take(main, shot)
		"4-offers", "5-asks", "6-answers", "7-the-stone":
			var main := _start(WaterDecision.POOL if shot != "7-the-stone" else WaterDecision.TOWN, "")
			if shot == "7-the-stone":
				main.session.world_state.set_fact(OldTalk.ANSWER, "both")
				main.world.place_player(Vector2(2340, 450))
				await _seconds(0.8)
				await _take(main, shot)
				return
			main.world.place_player(BY_GUARDIAN)
			main.world.player.face("up")
			await _seconds(0.5)
			main.world.try_interact()
			await _seconds(0.5)
			if shot != "4-offers":
				main.dialogue._answered.emit(1)
				await _look_on(main, 4 if shot == "5-asks" else 5)
				await _seconds(0.5)
			await _take(main, shot)
		"8-the-shell", "9-which-year", "10-what-came-after":
			var main := _start(WaterDecision.TOWN, PathDecision.THROUGH)
			_join(main, &"hodmadross")
			main.world.place_player(FarmsLayout.at(Vector2(660, 648)))
			main.world.player.face("up")
			await _seconds(0.5)
			main.world.try_interact()
			await _seconds(0.2)
			main.dialogue._answered.emit(1)
			await _look_on(main, 5 if shot == "8-the-shell" else 6)
			if shot == "10-what-came-after":
				_box(main)._answered.emit(2)
				await _look_on(main, 3)
			await _seconds(0.4)
			await _take(main, shot)
		"11-around", "12-through", "13-lane":
			var goes := shot.get_slice("-", 1)
			var main := _start(WaterDecision.TOWN, goes)
			main.session.world_state.set_fact(OldTalk.LINE_FOUND, goes)
			main.world.place_player(FarmsLayout.at(Vector2(440, 350)))
			await _seconds(0.8)
			await _take(main, shot)
		"14-clue", "15-the-pictures":
			var main := _start(WaterDecision.POOL, PathDecision.THROUGH)
			main.session.world_state.set_fact(&"drove_seen", true)
			if shot == "15-the-pictures":
				_join(main, &"drovewyrm")
			main.world.place_player(RowWalk.HOME + Vector2(-20, 45))
			main.world.player.face("up")
			await _seconds(0.5)
			main.world.try_interact()
			await _seconds(0.2)
			main.dialogue._answered.emit(1)
			await _look_on(main, 3 if shot == "14-clue" else 5)
			await _seconds(0.4)
			await _take(main, shot)
		"16-they-come", "17-they-pass", "18-around-few", "21-evening":
			var main := _start(WaterDecision.POOL, PathDecision.AROUND if shot in ["18-around-few", "21-evening"] else PathDecision.THROUGH)
			_join(main, &"drovewyrm")
			var facts := main.session.world_state
			OldTalk.note_heard(OldTalk.DROVEWYRM, facts, OldTalk.pictures(OldTalk.DROVEWYRM, main.session))
			if shot == "18-around-few":
				facts.set_fact(&"habitat_beaten_fernwood", 7)
				facts.set_fact(&"habitat_beaten_day_fernwood", main.session.clock.day)
			main.session.clock.seconds = 10.0 if shot != "21-evening" else 430.0
			main.session.clock.turned.emit()
			main.world.place_player(RowWalk.HOME + Vector2(-20, 15))
			await _seconds(0.3)
			await _walk_to(main, 1640.0)
			if shot != "21-evening":
				await _walk_to(main, 1420.0)
				await _seconds(3.0)
				if shot == "17-they-pass":
					await _walk_to(main, 1240.0)
					await _seconds(2.0)
					await _walk_to(main, 1040.0)
					await _seconds(3.8)
				else:
					await _walk_to(main, 1330.0)
					await _seconds(1.4)
			else:
				await _seconds(0.3)
			await _take(main, shot)
		"19-journal", "20-decisions":
			var main := _start(WaterDecision.POOL, PathDecision.LANE)
			_join(main, &"drovewyrm")
			_join(main, &"hodmadross")
			main.session.world_state.set_fact(&"pool_snags_cleared", 3)
			for who in OldTalk.ALL:
				OldTalk.note_heard(who, main.session.world_state, OldTalk.pictures(who, main.session))
			main.session.world_state.set_fact(OldTalk.ANSWER, "both")
			main.session.world_state.set_fact(OldTalk.LINE_FOUND, PathDecision.LANE)
			main.journal.open()
			main.journal.turn_to(main.journal._old_ones_page() if shot == "19-journal" else main.journal._decisions_page())
			await _seconds(0.5)
			await _take(main, shot)


func _box(main: Main) -> ListeningBox:
	return main.world.get_node("Listening")._box


func _look_on(main: Main, times: int) -> void:
	await _seconds(0.1)
	for index in times - 1:
		_box(main)._answered.emit(-1)
		await _seconds(0.1)


func _walk_to(main: Main, x: float) -> void:
	Input.action_press("move_left")
	while main.world.player.position.x > x:
		await physics_frame
	Input.action_release("move_left")


func _join(main: Main, species: StringName) -> void:
	main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(species), 8))
	main.session.world_state.set_fact(StringName("befriended_" + species), true)
	main.world.get_node("Drove")._lie_down()
	if species == &"hodmadross":
		main.world.get_node("Slag")._snail.leave(0.0)


func _start(water: String, goes: String, listens := true) -> Main:
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)
	var main: Main = load("res://src/main/main.tscn").instantiate()
	var facts := main.session.world_state
	facts.set_fact(&"familiar_name", "Wick")
	facts.set_fact(FarmsLayout.FOUND, true)
	facts.set_fact(Guardian.CALMED, true)
	for fact: StringName in Familiar.MARKS.values() + [&"den_found", &"shelter_open", &"pond_found", &"pond_line_across", &"pond_stone_read", &"pond_ferry_seen", &"glided_sand", &"glided_cleft", PathDecision.FARMER_HEARD, PathDecision.KEEPER_HEARD, PathDecision.HERD_SEEN] + FarmsLayout.LANDMARKS:
		facts.set_fact(fact, true)
	facts.set_fact(Familiar.LISTEN_FACT, listens)
	facts.set_fact(WaterDecision.FACT, water)
	if not goes.is_empty():
		PathDecision.make(facts, goes)
	main.session.clock.day = 3
	main.session.clock.seconds = 200.0
	main.save_store = SaveStore.new(_path)
	root.add_child(main)
	main.world._camera.position_smoothing_enabled = false
	return main


func _seconds(seconds: float) -> void:
	await create_timer(seconds).timeout


func _take(main: Main, shot: String) -> void:
	await DrawSeldom.save(self, _folder.path_join(shot + ".png"))
	main.free()
