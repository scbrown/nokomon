extends SceneTree
## The familiar and the very old ones: the rules of the lesson, the talks and the row alone,
## then the main scene with a temporary save. Learning takes turns, a talk shows pictures of
## the world as the player has made it, an answer is kept, an old line changes how the old
## path looks, and whoever goes ahead in the morning has a row behind them.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Ears := preload("res://tests/fixtures/ears.gd")
const Guardian := preload("res://src/world/features/guardian.gd")
const Drove := preload("res://src/world/features/drove.gd")
const Listening := preload("res://src/world/features/listening.gd")
const OldRow := preload("res://src/world/features/old_row.gd")
const STEP := 1.0 / 60.0
const START := Vector2(430, 500)
const BY_GUARDIAN := Vector2(2436, 440)

var failures := 0
var _ears: Ears
var main: Main
var listening: WorldFeature
var row: WorldFeature
var _folder: DirAccess
var _path: String


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_ears = Ears.new()
	root.size = Vector2i(1280, 720)
	_test_lesson_rules()
	_test_pictures()
	_test_answer_rules()
	_test_line_rules()
	_test_journal_lines()
	_test_who_comes()
	_test_row_rules()
	_folder = DirAccess.create_temp("nokomon_listening")
	_path = _folder.get_current_dir().path_join("save.json")
	await _test_start_is_free()
	await _test_box()
	await _test_lesson()
	await _test_question()
	await _test_line()
	await _test_sanctuary()
	await _test_drovewyrm()
	await _test_row()
	await _test_left_behind()
	_folder = null
	print("listening: %d failure(s)" % failures)
	quit(1 if failures else 0)


# --- Rules ---


func _test_lesson_rules() -> void:
	var lesson := ListeningLesson.new()
	_expect(not _advance(lesson, 5.0, false, false) and lesson.turn == ListeningLesson.Turn.NOBODYS, "nothing begins far away")
	_advance(lesson, 3.0, true, true)
	_expect(lesson.turn == ListeningLesson.Turn.NOBODYS, "nor for somebody who walks by")
	_advance(lesson, ListeningLesson.BEGINS_AFTER + STEP, true, false)
	_expect(lesson.turn == ListeningLesson.Turn.ITS, "it begins with who stands still")
	_advance(lesson, 1.0, true, false)
	_advance(lesson, 0.1, true, true)
	_expect(lesson.was_broken and lesson.turn == ListeningLesson.Turn.ITS and lesson.seconds == 0.0, "a step in its turn begins the turn anew")
	_advance(lesson, ListeningLesson.ITS_SECONDS + STEP, true, false)
	_expect(lesson.turn == ListeningLesson.Turn.YOURS and not lesson.was_broken and lesson.rounds == 0, "then it is the player's")
	_advance(lesson, 20.0, true, false)
	_expect(lesson.turn == ListeningLesson.Turn.YOURS, "and it waits for as long as they like")
	_advance(lesson, 0.2, true, true)
	_advance(lesson, ListeningLesson.SETTLED + STEP, true, false)
	_expect(lesson.rounds == 1 and lesson.turn == ListeningLesson.Turn.ITS, "a step, and still again: one round")
	_advance(lesson, 1.0, false, true)
	_expect(lesson.rounds == 1, "whoever goes away loses no round")
	var learned := 0
	for tick in int(60.0 / STEP):
		var is_moving := lesson.turn == ListeningLesson.Turn.YOURS and not lesson._has_stepped
		learned += int(lesson.advance(STEP, true, is_moving))
		if learned > 0:
			break
	_expect(learned == 1 and lesson.rounds == ListeningLesson.ROUNDS, "three rounds are the lesson")


func _advance(lesson: ListeningLesson, seconds: float, is_near: bool, is_moving: bool) -> bool:
	var has_learned := false
	for tick in ceili(seconds / STEP):
		has_learned = lesson.advance(STEP, is_near, is_moving) or has_learned
	return has_learned


func _test_pictures() -> void:
	for id in OldTalk.PICTURES:
		_expect(ResourceLoader.exists(WorldArt.GENERATED % (ListeningBox.PICTURE % id)), "there is a picture of %s" % id)
	var used := {}
	var antlermoth := {}
	var row_pictures := {}
	for water: String in ["", WaterDecision.TOWN, WaterDecision.POOL]:
		for goes: String in [PathDecision.UNDECIDED] + PathDecision.ANSWERS:
			for is_friend: bool in [false, true]:
				for beaten: int in [0, 7, 12]:
					var session := _session(water, goes)
					session.world_state.set_fact(&"befriended_drovewyrm", is_friend)
					session.world_state.set_fact(&"habitat_beaten_fernwood", beaten)
					session.world_state.set_fact(&"habitat_beaten_day_fernwood", session.clock.day)
					for who in OldTalk.ALL:
						var pictures := OldTalk.pictures(who, session)
						_expect_once(not pictures.is_empty() and pictures.size() <= 5, "%s shows one to five" % who)
						for id in pictures + OldTalk.replies(who, session.world_state):
							_expect_once(id in OldTalk.PICTURES, "%s is a picture" % id)
							used[id] = true
						var word := OldTalk.word(who, session)
						_expect_once(word.split(" ").size() <= 2 and word.length() <= 12, "a plain word, no sentence: %s" % word)
					antlermoth[water] = OldTalk.pictures(OldTalk.ANTLERMOTH, session)
					if is_friend:
						row_pictures[OldTalk.pictures(OldTalk.DROVEWYRM, session)[-1]] = true
	_expect(antlermoth[""] != antlermoth[WaterDecision.TOWN] and antlermoth[WaterDecision.TOWN] != antlermoth[WaterDecision.POOL] and antlermoth[""] != antlermoth[WaterDecision.POOL], "Antlermoth shows where the water went")
	_expect(row_pictures.size() == 3, "Drovewyrm shows how many there are now: %s" % [row_pictures.keys()])
	_expect(used.size() == OldTalk.PICTURES.size(), "every picture is shown somewhere: %d" % used.size())


func _test_answer_rules() -> void:
	var facts := WorldState.new()
	_expect(OldTalk.replies(OldTalk.ANTLERMOTH, facts).is_empty(), "no question before the water is decided")
	facts.set_fact(WaterDecision.FACT, WaterDecision.POOL)
	var replies := OldTalk.replies(OldTalk.ANTLERMOTH, facts)
	_expect(replies.size() == 5 and replies[0] == &"silence", "four answers, and first of all none")
	facts.set_fact(OldTalk.ANSWER, "a broken save")
	_expect(OldTalk.answer(facts).is_empty(), "what nobody knows is no answer")
	for index in OldTalk.ANSWERS.size():
		facts = WorldState.new()
		facts.set_fact(WaterDecision.FACT, WaterDecision.TOWN)
		OldTalk.keep_answer(facts, OldTalk.REPLIES[index + 1])
		var kept := OldTalk.answer(WorldState.decode(facts.encode()))
		_expect(kept == OldTalk.ANSWERS[index], "'%s' is kept" % kept)
		_expect(OldTalk.replies(OldTalk.ANTLERMOTH, facts).is_empty(), "and it does not ask again")
		_expect(ResourceLoader.exists(WorldArt.GENERATED % ("old_stone_" + kept)), "a stone for '%s'" % kept)


func _test_line_rules() -> void:
	var facts := WorldState.new()
	_expect(OldTalk.replies(OldTalk.HODMADROSS, facts).is_empty(), "undecided, no line is like the player's")
	_expect(not OldTalk.find_line(facts, &"line_barley") and not OldTalk.is_line_found(facts), "nor can one be found")
	for goes in PathDecision.ANSWERS:
		facts = WorldState.new()
		facts.set_fact(PathDecision.FACT, goes)
		_expect(OldTalk.replies(OldTalk.HODMADROSS, facts).size() == 5, "'%s': four years, and nothing" % goes)
		var right := 0
		for year in OldTalk.YEARS:
			if OldTalk.find_line(facts, year):
				right += 1
				_expect(OldTalk.is_line_found(facts), "'%s': it is found" % goes)
				var after := OldTalk.years_after(year)
				_expect(after.size() == 3 and after[0] == year and after[1] != year and after[2] == &"line_open", "'%s': and something came after it" % goes)
		_expect(right == 1, "'%s': one line is like it: %d" % [goes, right])
		_expect(ResourceLoader.exists(WorldArt.GENERATED % ("old_ground_" + goes)), "'%s': something of it is in the ground" % goes)


## A page that is not understood yet does not give the answer away.
func _test_journal_lines() -> void:
	var facts := WorldState.new()
	for who in OldTalk.ALL:
		_expect(not OldTalk.is_understood(who, facts) and OldTalk.heard(who, facts).is_empty(), "%s: nothing yet" % who)
	facts.set_fact(OldTalk.HEARD + "antlermoth", "crown,nonsense,empty")
	_expect(OldTalk.heard(OldTalk.ANTLERMOTH, facts) == _ids([&"crown", &"empty"]), "unknown pictures are left out")
	for goes in PathDecision.ANSWERS:
		var session := _session(WaterDecision.TOWN, goes)
		facts = session.world_state
		facts.set_fact(&"befriended_drovewyrm", true)
		var before: PackedStringArray = []
		for who in OldTalk.ALL:
			OldTalk.note_heard(who, facts, OldTalk.pictures(who, session))
			_expect(OldTalk.heard(who, facts) == OldTalk.pictures(who, session), "%s: the page has what was shown" % who)
			before.append(OldTalk.line(who, facts))
		_expect(not OldTalk.LATER[goes] in before, "'%s': and does not explain it" % goes)
		OldTalk.find_line(facts, OldTalk.LINE_OF[goes])
		OldTalk.keep_answer(facts, &"nobody")
		facts.set_fact(RowWalk.WALKED, true)
		for index in OldTalk.ALL.size():
			var who := OldTalk.ALL[index]
			_expect(OldTalk.is_understood(who, facts) and OldTalk.line(who, facts) != before[index], "%s: then it does" % who)


func _test_who_comes() -> void:
	var session := _session(WaterDecision.POOL, PathDecision.THROUGH)
	_expect(RowWalk.who_comes(session) == _ids([&"mossling", &"young", &"brackenewt", &"cindervole", &"drovewyrm"]), "everybody: %s" % [RowWalk.who_comes(session)])
	session = _session(WaterDecision.TOWN, PathDecision.AROUND)
	_expect(RowWalk.who_comes(session) == _ids([&"mossling", &"", &"cindervole", &"drovewyrm"]), "nobody from a dry pool, and a gap for the young one: %s" % [RowWalk.who_comes(session)])
	session.world_state.set_fact(&"habitat_beaten_fernwood", 12)
	session.world_state.set_fact(&"habitat_beaten_day_fernwood", session.clock.day)
	_expect(RowWalk.picture(session) == &"row_none" and RowWalk.who_comes(session)[-1] == &"drovewyrm", "after a day of battles nobody but the last")
	session.clock.day += 1
	_expect(RowWalk.picture(session) == &"row_few", "a night later they are back")
	var clock := WorldClock.new()
	for second in 780:
		clock.seconds = second
		for goes: String in [PathDecision.THROUGH, PathDecision.LANE]:
			_expect_once(not (RowWalk.is_time(clock) and DroveWalk.round_of(goes, clock) >= 0), "never while the herd passes")
	clock.seconds = 5.0
	_expect(RowWalk.is_time(clock), "early in the morning")


func _test_row_rules() -> void:
	for size: int in [1, 5]:
		var who: Array[StringName] = []
		who.resize(size)
		who.fill(&"mossling")
		var walk := RowWalk.new(who)
		var player := RowWalk.HOME + Vector2(-90, 10)
		var before: Array[Vector2] = []
		var passed_player := 0
		for tick in 60 * 60:
			var is_moving := false
			if walk.phase == RowWalk.Phase.WALKS and player.x > 1040.0 and not walk.is_far:
				player.x -= 220.0 * STEP
				is_moving = true
			walk.advance(STEP, player, not is_moving)
			for index in size:
				var place := walk.place_of(index)
				if index < before.size():
					_expect_once(place.distance_to(before[index]) <= 2.0 * RowWalk.SPEED * STEP + 0.01, "nobody jumps: %s to %s" % [before[index], place])
					before[index] = place
				else:
					before.append(place)
				_expect_once(walk.opacity_of(index) == 0.0 or place.distance_to(player) > 40.0, "nobody walks through the player")
				if index > 0:
					_expect_once(place.distance_to(walk.place_of(index - 1)) > 40.0 or walk.opacity_of(index - 1) == 0.0, "nor through another")
			if walk.phase == RowWalk.Phase.DONE:
				break
		_expect(walk.phase == RowWalk.Phase.DONE, "%d: they arrive" % size)
		_expect(walk.place_of(size - 1).distance_to(player) < 130.0, "%d: the last one stops beside the player" % size)
		for index in size - 1:
			passed_player += int(walk.opacity_of(index) == 0.0 or walk.place_of(index).x < player.x)
		_expect(passed_player == size - 1, "%d: the others have gone past: %d" % [size, passed_player])
	var left := RowWalk.new([&"mossling", &"drovewyrm"] as Array[StringName])
	var ahead := RowWalk.HOME + Vector2(-90, 0)
	for tick in 60 * 10:
		ahead.x -= 220.0 * STEP
		left.advance(STEP, ahead, false)
	_expect(left.phase == RowWalk.Phase.LOST, "whoever runs ahead is alone")


# --- In the world ---


func _test_start_is_free() -> void:
	_start(WaterDecision.POOL, PathDecision.LANE)
	for reach: float in [0.0, 24.0, 48.0]:
		for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			_expect(listening.mark_over(START + way * reach) == WorldFeature.NOBODY, "nothing answers where a game begins")
	_expect(not listening.blocks(START), "or is in the way")
	main.free()


## Keys, a gamepad and a finger each see all of it and choose.
func _test_box() -> void:
	_start(WaterDecision.POOL, "")
	main.world.set_player_input_enabled(false)
	await _seconds(0.1)
	var box: ListeningBox = listening._box
	var pictures: Array[StringName] = [&"water_pool", &"crown", &"empty"]
	for by: String in ["key", "pad", "finger"]:
		var done := [false]
		var look := func() -> void:
			await box.show_pictures(main.session.familiar.portrait(), pictures, "After?")
			done[0] = true
		look.call()
		await _seconds(0.1)
		_expect(_seen(box) == 1 and box._word.modulate.a == 0.0, "%s: first one picture, and no word" % by)
		await _press(by)
		_expect(_seen(box) == 2, "%s: then the next" % by)
		await _press(by)
		_expect(_seen(box) == 3 and box._word.modulate.a == 1.0, "%s: and the word with the last" % by)
		_expect(not done[0], "%s: which stays until it was seen" % by)
		await _press(by)
		_expect(done[0] and not box.visible, "%s: and then it is over" % by)
		var picked := [-1]
		var choose := func() -> void: picked[0] = await box.choose(main.session.familiar.portrait(), OldTalk.REPLIES, "After?")
		choose.call()
		await _seconds(0.1)
		await _press(by if by != "finger" else "key")
		_expect(picked[0] == -1, "%s: a key that came too early chooses nothing" % by)
		await _seconds(HeldKeys.SETTLE_SECONDS + 0.1)
		if by == "finger":
			await _tap((box._pictures.get_child(3) as Control).get_global_rect().get_center())
			_expect(picked[0] == 3, "a finger shows the picture it touches: %d" % picked[0])
			continue
		await _press(by, 1)
		await _press(by, 1)
		await _press(by, -1)
		await _press(by, 1)
		await _press(by)
		_expect(picked[0] == 2, "%s: there and back, and shown: %d" % [by, picked[0]])
	var opened := box.show_pictures.bind(main.session.familiar.portrait(), pictures, "After?")
	opened.call()
	await _key(KEY_TAB)
	_expect(not main.inventory.visible, "no other key gets past it")
	# The widest there is, upright as well.
	box._close()
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(720, 1280), Vector2i(390, 844)]:
		root.size = size
		box.choose(main.session.familiar.portrait(), OldTalk.REPLIES, "Often.")
		await _seconds(0.2)
		_expect(root.get_visible_rect().encloses(box._panel.get_global_rect()), "%s: the box is on the screen: %s" % [size, box._panel.get_global_rect()])
		for button: Control in box._pictures.get_children():
			_expect(box._panel.get_global_rect().encloses(button.get_global_rect()), "%s: and every picture in it" % size)
			_expect(button.get_global_rect().encloses((button.get_child(0) as Control).get_global_rect()), "%s: each in its frame" % size)
		box._answered.emit(0)
		await _seconds(0.1)
	root.size = Vector2i(1280, 720)
	main.free()


func _test_lesson() -> void:
	_start("", "", false)
	main.world.place_player(BY_GUARDIAN + Vector2(0, 200))
	await _seconds(2.0)
	_expect(listening._lesson.turn == ListeningLesson.Turn.NOBODYS, "not from afar")
	_expect(Guardian.TAKES_TURNS.length() > 0 and listening._who_is_at(BY_GUARDIAN) == &"", "nobody listens yet")
	main.world.place_player(BY_GUARDIAN)
	await _seconds(ListeningLesson.BEGINS_AFTER + 0.3)
	_expect(_words() == Listening.ITS_TURN, "it lowers its crown: %s" % _words())
	_expect(_ears.heard("world/crown_down") and not _ears.heard("world/crown_up"), "and one hears that: %s" % [_ears.sounds])
	_ears.forget()
	main.session.world_state.set_fact(&"journal_watched_antlermoth", true)
	await _seconds(0.1)
	_expect(_antlermoth() == WorldArt.generated(Listening.LOWERED), "to be seen, whatever is noted meanwhile")
	await _step()
	_expect(_words() == Listening.BROKEN, "a step in its turn: %s" % _words())
	for turn in ListeningLesson.ROUNDS:
		await _until(func() -> bool: return listening._lesson.turn == ListeningLesson.Turn.YOURS, 6.0, "round %d: then it is the player's" % turn)
		await _seconds(0.1)
		_expect(_antlermoth() == WorldArt.generated(Listening.LIFTED) and _words() == Listening.YOUR_TURN, "it lifts it: %s" % _words())
		await _step()
		await _until(func() -> bool: return listening._lesson.turn != ListeningLesson.Turn.YOURS or main.session.familiar.listens(), 3.0, "round %d is over" % turn)
	await _until(func() -> bool: return main.dialogue.visible, 3.0, "after the third it is learned")
	_expect(main.session.familiar.listens(), "the familiar listens")
	_expect(_ears.sounds.count("world/crown_up") == 3 and _ears.sounds.count("world/crown_down") == 2, "every turn was heard: %s" % [_ears.sounds])
	_expect(_ears.heard("battle/friend"), "it has learned something, as four times before")
	await _read_to_the_end()
	_expect(SaveStore.new(_path).load_save().world.get_fact(Familiar.LISTEN_FACT) == true, "it is saved")
	_expect(main.session.familiar._look().ends_with("_listen"), "and its face shows it")
	await _seconds(0.5)
	_expect(main.world.get_node("Familiar")._sender == null, "and it comes back")
	main.free()


## What Antlermoth asks, and what stays of the answer.
func _test_question() -> void:
	_start(WaterDecision.TOWN, "")
	main.world.place_player(BY_GUARDIAN)
	main.world.player.face("up")
	await _seconds(0.2)
	main.world.try_interact()
	await _seconds(0.1)
	main.dialogue._answered.emit(0)
	await _seconds(0.1)
	_expect(main.dialogue.visible and main.dialogue._speaker.text == Guardian.SPEAKER, "the first answer does as always")
	await _read_to_the_end()
	await _listen(4)
	_expect(OldTalk.heard(OldTalk.ANTLERMOTH, main.session.world_state) == _ids([&"water_town", &"crown", &"snow", &"empty"]), "the journal has the pictures")
	_expect(_box()._is_choosing, "and it waits for one")
	_expect(_ears.heard("world/old_asks") and not _ears.heard("world/old_answers"), "it is heard to ask: %s" % [_ears.sounds])
	_expect(_antlermoth() == WorldArt.generated(Listening.LOWERED), "with its crown down")
	_box()._answered.emit(0)
	await _seconds(0.2)
	_expect(not _ears.heard("world/old_answers"), "nothing is answered: %s" % [_ears.sounds])
	_expect(OldTalk.answer(main.session.world_state).is_empty() and not listening._stone.visible, "saying nothing changes nothing")
	_expect(main.world.player.input_enabled, "and the player walks on")
	await _listen(4)
	_box()._answered.emit(3)
	await _seconds(0.1)
	await _read_to_the_end()
	_expect(OldTalk.answer(main.session.world_state) == "both", "it keeps the answer")
	_expect(_ears.heard("world/old_answers"), "and is heard to: %s" % [_ears.sounds])
	_expect(listening._stone.visible and listening._stone.texture == WorldArt.generated("old_stone_both"), "and so does a stone")
	_expect(main.world.player.input_enabled and _antlermoth() == WorldArt.generated(Listening.LIFTED), "all is as before")
	main.world.place_player(Listening.STONE + Vector2(0, 40))
	main.world.player.face("up")
	await _seconds(0.1)
	_expect(main.world.mark_place() == WorldArt.over(listening._stone), "a mark hangs over the stone")
	main.world.try_interact()
	await _seconds(0.1)
	_expect(main.dialogue._speaker.text == "The stone", "which can be looked at")
	await _read_to_the_end()
	# Closed where the stone came up.
	var in_stone := Listening.STONE_BASE.get_center()
	_expect(main.world._is_blocked(in_stone), "the stone is solid")
	main.world.player.position = in_stone
	main.session.save()
	main.free()
	_start_again()
	_expect(SaveStore.new(_path).load_save().player_position.distance_to(in_stone) < 1.0, "it was closed inside the stone")
	_expect(not main.world._is_blocked(main.world.player.position) and main.world.player.position.distance_to(in_stone) < 40.0, "nobody wakes up in it: %s" % main.world.player.position)
	_expect(listening._stone.visible and OldTalk.word(OldTalk.ANTLERMOTH, main.session) == "Kept.", "also after loading")
	main.free()


func _test_line() -> void:
	for goes in PathDecision.ANSWERS:
		_start(WaterDecision.POOL, goes)
		_join(&"hodmadross")
		main.world.place_player(FarmsLayout.at(Vector2(660, 648)))
		main.world.player.face("up")
		await _seconds(0.2)
		_expect(not listening._ground.visible, "'%s': nobody sees the old line" % goes)
		_ears.forget()
		await _listen(5)
		var right := 1 + OldTalk.YEARS.find(OldTalk.LINE_OF[goes])
		_box()._answered.emit(4)
		await _seconds(0.1)
		_expect(main.dialogue._message.text == Listening.NOT_THAT, "'%s': another year is none" % goes)
		await _read_to_the_end()
		_expect(_ears.sounds.count("world/old_asks") == 2 and not _ears.heard("world/old_answers"), "'%s': it asks again: %s" % [goes, _ears.sounds])
		_expect(_box().visible and _box()._is_choosing and not main.world.player.input_enabled, "'%s': but the shell is still there" % goes)
		_box()._answered.emit(right)
		await _seconds(0.1)
		for index in 3:
			_expect(_box().visible, "'%s': what came after it, %d" % [goes, index])
			_box()._answered.emit(-1)
			await _seconds(0.1)
		await _read_to_the_end()
		_expect(OldTalk.is_line_found(main.session.world_state) and main.world.player.input_enabled, "'%s': found" % goes)
		_expect(_ears.heard("world/old_answers"), "'%s': it is heard to have understood: %s" % [goes, _ears.sounds])
		_expect(listening._ground.visible and listening._ground.texture == WorldArt.generated("old_ground_" + goes), "'%s': and there it is in the ground" % goes)
		main.world.place_player(listening._ground_middle() + Vector2(0, 30))
		main.world.player.face("up")
		await _seconds(0.1)
		main.world.try_interact()
		await _seconds(0.1)
		_expect(main.dialogue._message.text == Listening.GROUND_LINES[goes][0], "'%s': to be looked at: %s" % [goes, main.dialogue._message.text])
		await _read_to_the_end()
		main.journal.open()
		main.journal.turn_to(main.journal._decisions_page())
		await _seconds(0.1)
		var pictures := main.journal.find_children("*", "TextureRect", true, false)
		_expect(pictures.any(func(picture: TextureRect) -> bool: return picture.texture == WorldArt.generated("old_" + OldTalk.LINE_OF[goes])), "'%s': the page of the decision has it" % goes)
		main.free()


func _test_sanctuary() -> void:
	_start(WaterDecision.POOL, "")
	var friend := CreatureInstance.new(ContentCatalog.creature(&"hodmadross"), 8)
	main.session.world_state.set_fact(&"befriended_hodmadross", true)
	main.session.sanctuary.append(friend)
	main.session.friends_changed.emit()
	main.world.place_player(ClinicInside.at(ClinicInside.BY_BACK_STEP))
	await _seconds(0.3)
	var guest: ClinicGuest = main.world.get_node("Clinic").inside.guests[0]
	main.world.player.position = guest.feet() + Vector2(0, 40)
	main.world.player.face("up")
	await _seconds(0.1)
	_expect(listening._who_is_at(main.world.player.position) == OldTalk.HODMADROSS, "a friend in the sanctuary can be listened to")
	await _listen(5)
	_expect(main.world.player.input_enabled and not OldTalk.heard(OldTalk.HODMADROSS, main.session.world_state).is_empty(), "undecided, it only shows its years")
	main.free()


func _test_drovewyrm() -> void:
	_start(WaterDecision.POOL, PathDecision.THROUGH)
	main.world.place_player(RowWalk.HOME + Vector2(-20, 45))
	main.world.player.face("up")
	await _seconds(0.2)
	_expect(listening._who_is_at(main.world.player.position) == &"", "four stones are four stones")
	main.session.world_state.set_fact(Drove.SEEN, true)
	_expect(listening._who_is_at(main.world.player.position) == OldTalk.DROVEWYRM, "until they were seen to get up")
	await _listen(3)
	_expect(OldTalk.heard(OldTalk.DROVEWYRM, main.session.world_state) == _ids([&"ahead", &"wave", &"silence"]), "it shows how to win its trust")
	_expect(not row._knows_how(), "but not the row")
	main.free()


func _test_row() -> void:
	for goes: String in [PathDecision.THROUGH, PathDecision.AROUND]:
		_start(WaterDecision.POOL, goes)
		_join(&"drovewyrm")
		_set_time(10.0)
		await _set_out()
		_expect(row._walk == null, "'%s': without the pictures nobody comes" % goes)
		main.world.place_player(RowWalk.HOME + Vector2(-20, 45))
		main.world.player.face("up")
		await _seconds(0.2)
		await _listen(5)
		for wrong: float in [250.0, 545.0, 640.0]:
			_set_time(wrong)
			await _set_out()
			_expect(not _ears.heard("world/row_comes"), "'%s': nor are they heard: %s" % [goes, _ears.sounds])
			_expect(row._walk == null and row._words.visible and row._words.text == OldRow.NOT_NOW[main.session.clock.part()], "'%s': at %d nobody comes, and the light says why: %s" % [goes, wrong, row._words.text])
		_set_time(10.0)
		await _set_out()
		_expect(row._walk != null, "'%s': with the low sun behind them they come" % goes)
		_expect(_ears.heard("world/row_comes"), "'%s': one hears feet: %s" % [goes, _ears.sounds])
		_ears.forget()
		var alone := 0.0
		Input.action_press("move_left")
		for tick in 60 * 40:
			var x := main.world.player.position.x
			if x <= 1040.0 or row._walk.is_far:
				Input.action_release("move_left")
			elif not row._walk.is_far:
				Input.action_press("move_left")
			await physics_frame
			alone += STEP
			if row._walk == null or main.dialogue.visible:
				break
		Input.action_release("move_left")
		_expect(_ears.heard("world/old_answers"), "'%s': the last one is content: %s" % [goes, _ears.sounds])
		_expect(main.dialogue.visible and alone < 30.0, "'%s': and arrive: %.1f" % [goes, alone])
		var said: PackedStringArray = []
		while main.dialogue.visible:
			said.append(main.dialogue._message.text)
			main.dialogue._answered.emit(-1)
			await process_frame
		_expect((OldRow.DONE_GAP in said) == (goes == PathDecision.AROUND) and (OldRow.DONE_YOUNG in said) == (goes == PathDecision.THROUGH), "'%s': the young one, or its gap: %s" % [goes, said])
		_expect(SaveStore.new(_path).load_save().world.get_fact(RowWalk.WALKED) == true, "'%s': it is saved" % goes)
		await _seconds(OldRow.FADE_SECONDS + 0.3)
		_expect(row._walkers.is_empty() and row._walk == null, "'%s': and then they are gone" % goes)
		main.world.place_player(Drove.STONE + Vector2(0, 40))
		main.world.player.face("up")
		main.world.try_interact()
		said.clear()
		while main.dialogue.visible:
			said.append(main.dialogue._message.text)
			main.dialogue._answered.emit(-1)
			await process_frame
		_expect(Drove.STONE_NEW in said, "'%s': the stone has two new prints" % goes)
		main.free()


func _test_left_behind() -> void:
	_start(WaterDecision.POOL, "")
	_join(&"drovewyrm")
	OldTalk.note_heard(OldTalk.DROVEWYRM, main.session.world_state, OldTalk.pictures(OldTalk.DROVEWYRM, main.session))
	_set_time(10.0)
	await _set_out()
	_expect(row._walk != null, "they come")
	main.world.place_player(Vector2(700, 912))
	await _seconds(0.1)
	_expect(row._words.text == OldRow.LOST, "whoever leaves them is told: %s" % row._words.text)
	await _seconds(OldRow.FADE_SECONDS + 0.2)
	_expect(row._walk == null and not main.session.world_state.get_fact(RowWalk.WALKED), "and nothing is won")
	await _set_out()
	_expect(row._walk != null, "but they come again")
	main.free()


# --- Hands ---


## From the bed a few steps to the west.
func _set_out() -> void:
	main.world.place_player(RowWalk.HOME + Vector2(-30, 15))
	await _seconds(0.1)
	Input.action_press("move_left")
	await _seconds(0.4)
	Input.action_release("move_left")
	await _seconds(0.1)


func _step() -> void:
	Input.action_press("move_left")
	await _seconds(0.1)
	Input.action_release("move_left")
	Input.action_press("move_right")
	await _seconds(0.1)
	Input.action_release("move_right")
	await _seconds(0.05)


## Ask the old one here, and look at so many pictures.
func _listen(count: int) -> void:
	# Whoever has just been asked answers again only a moment later.
	if main.world._rests(main.world._talked_with, main.world._talked_mark):
		await _moment()
	_expect(main.world.try_interact(), "somebody answers")
	await _seconds(0.1)
	_expect(main.dialogue.visible and main.dialogue._options.get_child_count() == 2, "it can be listened to")
	main.dialogue._answered.emit(1)
	await _seconds(0.1)
	_expect(_box().visible and _box()._pictures.get_child_count() == count and not main.world.player.input_enabled, "%d pictures: %d" % [count, _box()._pictures.get_child_count()])
	for index in count:
		_box()._answered.emit(-1)
		await _seconds(0.05)
	await _seconds(0.1)


func _box() -> ListeningBox:
	return listening._box


func _seen(box: ListeningBox) -> int:
	return box._pictures.get_children().filter(func(picture: Control) -> bool: return picture.modulate.a == 1.0).size()


func _words() -> String:
	return listening._words.text if listening._words.visible else ""


func _antlermoth() -> Texture2D:
	return main.world.get_node("Guardian")._antlermoth.texture


## `step` is 0 to confirm, or one to the left or to the right.
func _press(by: String, step := 0) -> void:
	match by:
		"key":
			await _key([KEY_LEFT, KEY_F, KEY_RIGHT][step + 1])
		"pad":
			var button := [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_A, JOY_BUTTON_DPAD_RIGHT][step + 1] as JoyButton
			for is_down: bool in [true, false]:
				var event := InputEventJoypadButton.new()
				event.button_index = button
				event.pressed = is_down
				Input.parse_input_event(event)
				await _seconds(0.05)
		"finger":
			await _tap(Vector2(640, 200))


func _key(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = is_down
		Input.parse_input_event(event)
		await _seconds(0.05)


func _tap(place: Vector2) -> void:
	for is_down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = place
		event.global_position = place
		event.pressed = is_down
		Input.parse_input_event(event)
		await _seconds(0.05)


func _read_to_the_end() -> void:
	for line in 20:
		if not main.dialogue.visible:
			return
		main.dialogue._answered.emit(-1)
		await _seconds(0.05)


func _join(species: StringName) -> void:
	main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(species), 8))
	main.session.world_state.set_fact(StringName("befriended_" + species), true)


func _set_time(seconds: float) -> void:
	main.session.clock.seconds = seconds
	main.session.clock.turned.emit()


func _ids(ids: Array[StringName]) -> Array[StringName]:
	return ids


func _session(water: String, goes: String) -> GameSession:
	var session := GameSession.new()
	session.world_state.set_fact(WaterDecision.FACT, water)
	session.world_state.set_fact(PathDecision.FACT, goes)
	return session


func _start(water: String, goes: String, listens := true) -> void:
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)
	main = load("res://src/main/main.tscn").instantiate()
	var facts := main.session.world_state
	facts.set_fact(&"familiar_name", "Wick")
	facts.set_fact(FarmsLayout.FOUND, true)
	facts.set_fact(Guardian.CALMED, true)
	facts.set_fact(Familiar.GLOW_FACT, true)
	facts.set_fact(Familiar.TRACK_FACT, true)
	facts.set_fact(Familiar.LISTEN_FACT, listens)
	if not water.is_empty():
		facts.set_fact(WaterDecision.FACT, water)
	if not goes.is_empty():
		PathDecision.make(facts, goes)
	main.session.clock.seconds = 200.0
	_add_main()


func _start_again() -> void:
	main = load("res://src/main/main.tscn").instantiate()
	_add_main()


func _add_main() -> void:
	main.save_store = SaveStore.new(_path)
	root.add_child(main)
	listening = main.world.get_node("Listening")
	row = main.world.get_node("OldRow")


func _seconds(seconds: float) -> void:
	for tick in ceili(seconds / STEP):
		await physics_frame


func _until(check: Callable, seconds: float, what: String) -> void:
	for tick in ceili(seconds / STEP):
		if check.call():
			return
		await physics_frame
	_expect(false, "in time: " + what)


var _said := {}


func _expect_once(condition: bool, message: String) -> void:
	if not condition and not _said.has(message):
		_said[message] = true
		_expect(false, message)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

## Whoever has just talked answers the same player again only a moment later.
func _moment() -> void:
	for frame in ceili(ExplorationWorld.TALKED_SECONDS * 60) + 1:
		await process_frame
