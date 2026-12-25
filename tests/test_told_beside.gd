extends SceneTree
## What the storyteller says beside the main story: every line of it is shown somewhere, each
## species has its own, and it gives way to the story. Its pack are plain tones.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Tones := preload("res://tests/fixtures/tone_pack.gd")
const FEATURES := "res://src/world/features/%s.gd"
const FRAME := 1.0 / 60.0
const HINT := &"narration/guide/first_friend"
const LONG := 20.0
const MOST_LETTERS := 12000
const LONGEST_SIGHT := 90
## Species that no spawn brings, and the feature that shows them.
const SHOWN_BY := {&"ampust": "fen", &"antlermoth": "guardian", &"mirewarden": "pond"}

var failures := 0
var _sound: Sound
var _main: Main
var _began: Array[String] = []
var _pack: SoundPack
var _temporary: DirAccess


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_sound = Sound._node
	_sound.began.connect(func(sound: String) -> void:
		if sound.begins_with(Narration.FOLDER):
			_began.append(sound)
	)
	_temporary = DirAccess.create_temp("nokomon_told_beside_test")
	var all := {}
	for line in Narration.lines():
		all[String(line)] = LONG
	Tones.write(_temporary.get_current_dir(), all)
	_pack = SoundPack.open(_temporary.get_current_dir())
	_test_list()
	_test_every_line_is_shown()
	_test_species()
	_test_arrivals()
	_test_after_decisions()
	_test_battle_words()
	_test_old_game()
	await _test_gives_way()
	await _test_not_twice()
	await _test_talk_beside_hint()
	await _test_words_in_the_world()
	await _test_in_the_game()
	await _test_battle()
	Sound.fall_silent()
	print("told beside: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_list() -> void:
	var letters := 0
	var lines := _beside()
	for line in lines:
		var words := Narration.lines()[line]
		letters += words.length()
		_expect(not words.contains("!"), "%s is calm" % line)
		_expect(not words.contains("Nokomon") and Prompts.fill(words) == words, "%s names neither the game nor a key" % line)
	_expect(lines.size() >= 90 and lines.size() <= 160, "a good number of lines: %d" % lines.size())
	_expect(letters <= MOST_LETTERS, "and of letters: %d" % letters)
	_expect(not Narration.is_beside(HINT) and not Narration.is_beside(&""), "a hint carries the story")


## Words that a feature names but never uses would be recorded for nobody.
func _test_every_line_is_shown() -> void:
	var from: Dictionary[StringName, bool] = {}
	for told in Narration.BESIDE:
		var script: GDScript = load(FEATURES % told[1])
		_expect(_uses(script, told[2]) > 1, "%s shows its %s" % [told[1], told[2]])
		var before := from.size()
		for words in _strings(script.get_script_constant_map()[told[2]]):
			var line := Narration.name_of(words)
			if not line.is_empty() and Narration.is_beside(line):
				from[line] = true
		_expect(from.size() > before, "%s has something to say" % told[0])
	for place: Dictionary in load(FEATURES % "landmarks").PLACES:
		_collect(from, place.lines)
	for find: Dictionary in load(FEATURES % "milliner").FINDS.values():
		_collect(from, find.lines)
	for told: Variant in [Telling.PLACES, Telling.AFTER, Telling.BATTLES]:
		_collect(from, told)
	for species in ContentCatalog.creatures():
		_collect(from, species.first_sight)
	for line in _beside():
		_expect(from.has(line), "%s is shown somewhere" % line)


func _test_species() -> void:
	var spawned: Dictionary[StringName, bool] = {}
	for spawn in ContentCatalog.spawns():
		spawned[spawn.creature] = true
	for species in ContentCatalog.creatures():
		var line := species.first_sight
		_expect(not line.is_empty() and line.length() <= LONGEST_SIGHT, "%s has a short line: %d" % [species.id, line.length()])
		_expect(Narration.name_of(line) == StringName("narration/creature/" + species.id), "and it can be spoken")
		if not spawned.has(species.id):
			_expect(SHOWN_BY.has(species.id), "somebody shows %s" % species.id)
	for species: StringName in SHOWN_BY:
		var source: String = load(FEATURES % SHOWN_BY[species]).source_code
		_expect(source.contains("journal.note_seen(SPECIES") or source.contains("journal.note_sighted(SPECIES"), "%s is seen" % species)
	var session := _new_session()
	var said: Array[StringName] = []
	session.journal.sighted.connect(said.append)
	session.journal.note_seen(&"mossling", "mossling")
	session.journal.note_seen(&"mossling", "pool")
	session.journal.note_sighted(&"mossling")
	_expect(said == [&"mossling"], "one line in a game: %s" % [said])
	session.world_state.set_fact(&"journal_seen_cindervole", "forest")
	session.journal.note_seen(&"cindervole", "forest")
	_expect(said == [&"mossling", &"cindervole"], "also for one that the journal knows from a battle")


func _test_arrivals() -> void:
	var session := _new_session()
	var places := {
		&"fernwood": Vector2(ExplorationWorld.TOWN_EDGE + 60, 500),
		&"clinic": ClinicInside.ORIGIN + ClinicInside.BY_FRONT_DOOR * ClinicInside.PIXEL,
		&"sanctuary": ClinicInside.ORIGIN + ClinicInside.BY_BACK_STEP * ClinicInside.PIXEL,
		&"hollow": Vector2(ExplorationWorld.HOLLOW_X + Telling.UNDER_TREES + 30, 500),
	}
	_expect(places.size() == Telling.PLACES.size(), "all places are tried")
	_expect(Telling.arrives(session, places[&"hollow"]).is_empty(), "nobody is in the Hollow without a light")
	session.world_state.set_fact(&"adaptation_glow", true)
	for place: StringName in places:
		_expect(Telling.arrives(session, places[place]) == Telling.PLACES[place], "the first time: %s" % place)
		_expect(Telling.arrives(session, places[place]).is_empty(), "and only that: %s" % place)
	_expect(Telling.arrives(session, Vector2(430, 500)).is_empty(), "the town is where one begins")


func _test_after_decisions() -> void:
	var answers := {
		WaterDecision.FACT: ["water_", [WaterDecision.TOWN, WaterDecision.POOL]], PathDecision.FACT: ["path_", PathDecision.ANSWERS],
	}
	var tried := 0
	for decision: StringName in answers:
		for answer: String in answers[decision][1]:
			tried += 1
			var words: Dictionary = Telling.AFTER[answers[decision][0] + answer]
			var facts := _decided(decision, answer)
			_expect(Telling.turns(facts, WorldClock.Part.EVENING) == PackedStringArray([words.evening]), "the evening after %s" % answer)
			_expect(Telling.turns(facts, WorldClock.Part.NIGHT).is_empty(), "nothing in the night")
			_expect(Telling.turns(facts, WorldClock.Part.MORNING) == PackedStringArray([words.morning]), "the morning after %s" % answer)
			for part: WorldClock.Part in WorldClock.Part.values():
				_expect(Telling.turns(facts, part).is_empty(), "and nothing ever after")
			facts = _decided(decision, answer)
			_expect(Telling.turns(facts, WorldClock.Part.MORNING) == PackedStringArray([words.morning]), "whoever sleeps hears of the morning")
			_expect(Telling.turns(facts, WorldClock.Part.EVENING).is_empty(), "and not of the evening before")
	_expect(tried == Telling.AFTER.size(), "every answer has its hours")


func _test_battle_words() -> void:
	var session := _new_session()
	_expect(Telling.battle_begins(session, BattleState.Kind.WILD, &"mossling") == Telling.BATTLES.wild, "the first wild one")
	_expect(Telling.battle_begins(session, BattleState.Kind.WILD, &"mossling").is_empty(), "and no other")
	_expect(Telling.battle_begins(session, BattleState.Kind.RIVAL, &"mossling") == Telling.BATTLES.corin, "Corin")
	_expect(Telling.battle_begins(session, BattleState.Kind.GUARDIAN, &"antlermoth") == Telling.BATTLES.guardian, "the guardian")
	_expect(not Telling.words_for_spent(session.world_state).is_empty(), "the first friend who cannot go on")
	Telling.note_spent(session.world_state)
	_expect(Telling.words_for_spent(session.world_state).is_empty(), "and no other")


func _test_old_game() -> void:
	var session := _new_session()
	var facts := session.world_state
	facts.set_fact(&"journal_seen_mossling", "mossling")
	facts.set_fact(&"journal_seen_ampust", "friend")
	facts.set_fact(WaterDecision.FACT, WaterDecision.TOWN)
	Telling.catch_up(session)
	facts.set_fact(&"adaptation_glow", true)
	_expect(Telling.arrives(session, Vector2(ExplorationWorld.HOLLOW_X + 300, 500)).is_empty(), "an old game knows the places")
	_expect(session.journal.has_sighted(&"mossling") and not session.journal.has_sighted(&"cindervole"), "and whom it has seen")
	_expect(not session.journal.has_sighted(&"ampust"), "but a friend from the beginning is not one that sits at the graves")
	_expect(Telling.battle_begins(session, BattleState.Kind.WILD, &"mossling").is_empty(), "and what a battle is")
	_expect(Telling.turns(facts, WorldClock.Part.EVENING).is_empty(), "nothing is said of a decision long ago")
	var fresh := GameSession.new()
	Telling.catch_up(fresh)
	fresh.world_state.set_fact(&"familiar_name", "Wick")
	Telling.catch_up(fresh)
	_expect(not Telling.arrives(fresh, Vector2(ExplorationWorld.TOWN_EDGE + 60, 500)).is_empty(), "a new game has it all before it")


## A line of the story goes on, and what is beside it stays silent. The other way round not.
func _test_gives_way() -> void:
	Sound.use_pack(_pack)
	_began.clear()
	var beside := _beside()[0]
	Sound.speak(HINT)
	Sound.speak(beside)
	await _wait(0.5)
	_expect(Sound.spoken_line() == HINT and _began == [String(HINT)], "not even in the breath before it: %s" % [_began])
	Sound.speak(beside)
	await _wait(0.5)
	_expect(Sound.spoken_line() == HINT and _began == [String(HINT)], "the story goes on: %s" % [_began])
	Sound.speak(&"")
	_expect(Sound.spoken_line().is_empty(), "words without a name still end it")
	Sound.speak(beside)
	await _wait(0.5)
	Sound.speak(HINT)
	await _wait(0.5)
	_expect(Sound.spoken_line() == HINT and _began.slice(-2) == [String(beside), String(HINT)], "the story ends what is beside it: %s" % [_began])
	Sound.stop_speaking()
	Sound.use_pack(_pack)
	_began.clear()
	_sound.settings._steps[SoundSettings.VOICE] = 0
	Sound.speak(beside)
	await _wait(0.5)
	_expect(_began.is_empty(), "the volume of the voice is for all of it")
	_sound.settings._steps[SoundSettings.VOICE] = SoundSettings.LOUDEST
	Sound.use_pack(null)


func _test_not_twice() -> void:
	Sound.use_pack(_pack)
	var here: Array[StringName] = []
	var elsewhere := &""
	for line in _beside():
		if Narration.place_of(line) == Narration.place_of(&"narration/pond/stone_1"):
			here.append(line)
		elif elsewhere.is_empty():
			elsewhere = line
	_expect(here.size() >= 3, "a place with several lines")
	_began.clear()
	for times in 2:
		for line in here.slice(0, 3):
			Sound.speak(line)
			await _wait(0.5)
	_expect(_began.size() == 3, "whoever looks again only reads: %s" % [_began])
	Sound.speak(elsewhere)
	await _wait(0.5)
	Sound.speak(here[0])
	await _wait(0.5)
	_expect(_began.size() == 5 and _began[-1] == here[0], "until something else was told: %s" % [_began])
	Sound.use_pack(null)


## The hint that is being spoken is told to its end over the first line of a look at something.
func _test_talk_beside_hint() -> void:
	Sound.use_pack(_pack)
	_began.clear()
	await _open_main()
	await _wait(0.5)
	_expect(Sound.spoken_line() == HINT, "the hint is spoken")
	var stone: PackedStringArray = load(FEATURES % "pond").STONE_LINES
	_main.dialogue.say("The stone", stone)
	await _wait(0.5)
	_expect(Sound.spoken_line() == HINT and _began == [String(HINT)], "and goes on: %s" % [_began])
	_key(KEY_F)
	await _wait(0.5)
	_expect(Sound.spoken_line() == Narration.name_of(stone[1]), "whoever goes on hears the next line")
	for line in stone.size() - 1:
		_key(KEY_F)
		await _wait(0.1)
	_expect(not _main.dialogue.visible and Sound.spoken_line().is_empty(), "and nothing after the last")
	_main.free()
	Sound.use_pack(null)


func _test_words_in_the_world() -> void:
	var tracking: GDScript = load(FEATURES % "tracking")
	Sound.use_pack(_pack)
	await _open_main()
	Sound.stop_speaking()
	await _wait(0.2)
	var words := WorldWords.new()
	_main.world.add_child(words)
	words.tell(tracking.ENDS.here, _main.world.player.position, 0.5)
	for frame in 90:
		words.pass_time(FRAME)
		await process_frame
	_expect(Sound.spoken_line() == Narration.name_of(tracking.ENDS.here) and words.is_saying(), "words stay while they are spoken")
	words.be_quiet()
	_expect(Sound.spoken_line().is_empty(), "and the voice ends with them")
	words.tell(tracking.ENDS.rain, _main.world.player.position)
	await _wait(0.5)
	_expect(not Sound.spoken_line().is_empty(), "the rain")
	_main.pause.open()
	await _wait(0.2)
	_expect(Sound.spoken_line().is_empty(), "a menu ends it")
	_main.free()
	Sound.use_pack(null)


## Through the game itself: with a pack it is shown and spoken, without one only shown.
func _test_in_the_game() -> void:
	for pack: SoundPack in [_pack, null]:
		Sound.use_pack(pack)
		await _open_main()
		Sound.stop_speaking()
		_began.clear()
		_main.notice.text = ""
		_main.session.told.emit(ContentCatalog.creature(&"lambcap").first_sight)
		_main.session.told.emit(Telling.PLACES[&"clinic"])
		var seen: Array[String] = []
		for frame in roundi((2 * NoticeLine.SECONDS + 3.0) / FRAME):
			if _main.notice.text not in seen:
				seen.append(_main.notice.text)
			if Sound.spoken_line() == &"narration/creature/lambcap" and _began.size() == 1 and frame > 200:
				Sound.stop_speaking()
			await process_frame
		_expect(ContentCatalog.creature(&"lambcap").first_sight in seen and Telling.PLACES[&"clinic"] in seen, "both are shown, one after the other: %s" % [seen])
		var spoken := 0 if pack == null else 2
		_expect(_began == (["narration/creature/lambcap", "narration/arrived/clinic"] as Array[String]).slice(0, spoken), "spoken: %s" % [_began])
		_main.free()
	Sound.use_pack(null)
	await _open_main()
	var told: Array[String] = []
	_main.session.told.connect(told.append)
	_main.session.journal.note_seen(&"lambcap", "farms")
	_main.world.place_player(Vector2(ExplorationWorld.TOWN_EDGE + 60, 500))
	await _wait(0.2)
	_main.session.world_state.set_fact(WaterDecision.FACT, WaterDecision.POOL)
	_main.session.sleep_until(WorldClock.Part.EVENING)
	_main.session.sleep_until(WorldClock.Part.MORNING)
	for words: String in [ContentCatalog.creature(&"lambcap").first_sight, Telling.PLACES[&"fernwood"], Telling.AFTER.water_pool.evening, Telling.AFTER.water_pool.morning]:
		_expect(told.count(words) == 1, "told once: %s" % words)
	_main.free()


## The voice begins with the battle, and the battle does not wait for it.
func _test_battle() -> void:
	Sound.use_pack(_pack)
	await _open_main()
	var strong := CreatureInstance.new(ContentCatalog.creature(&"mossling"), 9)
	_main.session.add_friend(strong)
	Sound.stop_speaking()
	_began.clear()
	_main.world.battle([CreatureInstance.new(ContentCatalog.creature(&"cindervole"), 1)] as Array[CreatureInstance], BattleState.Kind.WILD)
	var frames := 0
	while _main.battle.menu.get_child_count() == 0 and frames < 60 * 12:
		frames += 1
		await process_frame
	_expect(_began == ["narration/battle/wild"], "the first wild one is told of: %s" % [_began])
	_expect(frames * FRAME < 12.0 and Sound.spoken_line() == &"narration/battle/wild", "one can choose while the voice goes on: %f s" % (frames * FRAME))
	for turn in 60:
		if not _main.battle.visible:
			break
		if _main.battle.menu.get_child_count() > 0:
			_main.battle._chosen.emit(_main.battle.state.available_actions(0)[0])
		await _wait(0.5)
	_expect(not _main.battle.visible, "the battle is over")
	_expect(Sound.spoken_line() != &"narration/battle/wild", "and so is its line")
	_main.free()
	Sound.use_pack(null)


# --- What helps ---


func _beside() -> Array[StringName]:
	var result: Array[StringName] = []
	for line in Narration.lines():
		if Narration.is_beside(line):
			result.append(line)
	return result


func _uses(script: GDScript, constant: String) -> int:
	return RegEx.create_from_string("\\b%s\\b" % constant).search_all(script.source_code).size()


func _strings(told: Variant) -> PackedStringArray:
	if told is String:
		return [told]
	var result: PackedStringArray = []
	for part: Variant in told.values() if told is Dictionary else told:
		result.append_array(_strings(part))
	return result


func _collect(to: Dictionary[StringName, bool], told: Variant) -> void:
	for words in _strings(told):
		to[Narration.name_of(words)] = true


func _new_session() -> GameSession:
	var session := GameSession.new()
	session.world_state.set_fact(&"familiar_name", "Wick")
	return session


func _decided(decision: StringName, answer: String) -> WorldState:
	var facts := WorldState.new()
	facts.set_fact(decision, answer)
	Telling.note_decision(facts, decision)
	return facts


func _open_main() -> void:
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	_main.session.world_state.set_fact(Telling.KNOWN, true)
	root.add_child(_main)
	await _wait(0.1)


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()


func _wait(seconds: float) -> void:
	for frame in roundi(seconds / FRAME):
		await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
