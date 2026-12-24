extends SceneTree
## Those who can still be seen, played with a temporary save: who is where at which hour,
## that only a familiar that has learned it shows them, that whoever stands still sees them,
## what each answer about the water makes of the old wader, and that the journal keeps it.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Ears := preload("res://tests/fixtures/ears.gd")
const EVENING := 370.0
const EARLY := 5.0
const KNOWS := {&"familiar_name": "Wick", Familiar.REVEAL_FACT: true}

var failures := 0
var _ears: Ears
var _folder: DirAccess
var _path: String
var _main: Main
var _familiar: WorldFeature
var _spirits: WorldFeature


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_ears = Ears.new()
	_rules()
	_content()
	_folder = DirAccess.create_temp("nokomon_spirits_test")
	_path = _folder.get_current_dir().path_join("save.json")
	await _nobody_without_the_skill()
	await _wader_and_restart()
	await _who_has_no_time()
	await _beside_the_boulder()
	for goes_to: String in [WaterDecision.TOWN, WaterDecision.POOL]:
		await _wader_after(goes_to)
	await _puller()
	await _wether()
	_main.free()
	_folder = null
	print("spirits: %d failure(s)" % failures)
	quit(1 if failures else 0)


# --- The rules alone -----------------------------------------------------------


func _rules() -> void:
	var facts := WorldState.new()
	_expect(_about(facts, EARLY) == [SpiritSights.PULLER], "early in the morning one stands on the rails")
	_expect(_about(facts, SpiritSights.EARLY + 1) == [], "during the day there is nobody")
	_expect(_about(facts, EVENING) == [SpiritSights.WADER, SpiritSights.WETHER], "in the evening there are two")
	_expect(_about(facts, 600) == [SpiritSights.WADER], "at night there is one")
	facts.set_fact(WaterDecision.FACT, WaterDecision.POOL)
	_expect(SpiritSights.now(facts, _clock(600))[0].feet == SpiritSights.AT_POOL, "the wader goes home with the water")
	facts.set_fact(WaterDecision.FACT, WaterDecision.TOWN)
	_expect(SpiritSights.now(facts, _clock(600))[0].feet == SpiritSights.AT_MILL, "or stays where it is")
	for place: Vector2 in [SpiritSights.AT_POOL, SpiritSights.AT_ENGINE, FarmsLayout.at(SpiritSights.AT_FENCE)]:
		_expect(SpiritSights.hint(place, WorldState.new()).is_empty() == (place == SpiritSights.AT_POOL), "the familiar has a word at %s" % place)
	facts.set_fact(ContentCatalog.spirit(SpiritSights.PULLER).fact(), true)
	_expect(SpiritSights.hint(SpiritSights.AT_ENGINE, facts).is_empty(), "but not about somebody who was seen")
	var told := {}
	for answer: String in [WaterDecision.UNDECIDED, WaterDecision.TOWN, WaterDecision.POOL]:
		facts.set_fact(WaterDecision.FACT, answer)
		told[SpiritSights.words(SpiritSights.WADER, facts)] = true
		told[SpiritSights.again(SpiritSights.WADER, facts)] = true
	_expect(told.size() == 6, "every answer about the water sees the wader differently")


func _about(facts: WorldState, seconds: float) -> Array:
	return SpiritSights.now(facts, _clock(seconds)).map(func(sight: SpiritSights.Sight) -> StringName: return sight.id)


func _clock(seconds: float) -> WorldClock:
	var clock := WorldClock.new()
	clock.seconds = seconds
	return clock


func _content() -> void:
	var ids := ContentCatalog.spirits().map(func(spirit: SpiritDefinition) -> StringName: return spirit.id)
	_expect(ids == [SpiritSights.YOUNG, SpiritSights.LEAD, SpiritSights.WADER, SpiritSights.PULLER, SpiritSights.WETHER], "the journal knows all of them: %s" % [ids])
	var facts := WorldState.new()
	for spirit in ContentCatalog.spirits():
		_expect(spirit.picture != null and not spirit.title.is_empty() and not spirit.whereabouts.is_empty(), "%s has a title and a picture" % spirit.id)
		_expect(spirit.words(facts) == spirit.story, "%s: without a decision there is only the story" % spirit.id)
	facts.set_fact(WaterDecision.FACT, WaterDecision.POOL)
	_expect(ContentCatalog.spirit(SpiritSights.WADER).words(facts).ends_with("home with the water."), "a decision adds a sentence")


# --- In the world ---------------------------------------------------------------


func _nobody_without_the_skill() -> void:
	await _start({&"familiar_name": "Wick"})
	_at_time(EVENING)
	_main.world.place_player(SpiritSights.AT_MILL + Vector2(-60, 90))
	await _physics(400)
	_expect(not _ears.heard("world/spirit_comes"), "nor is anybody heard: %s" % [_ears.sounds])
	_expect(_shape() == null and _familiar._sender != _spirits, "a familiar that has not learned it shows nobody")
	_expect(not _main.dialogue.visible, "and nothing is told")


func _wader_and_restart() -> void:
	await _start(KNOWS)
	_at_time(EVENING)
	_main.world.place_player(SpiritSights.AT_MILL + Vector2(-60, 90))
	Input.action_press("move_left")
	await _physics(20)
	Input.action_release("move_left")
	Input.action_press("move_right")
	await _physics(20)
	Input.action_release("move_right")
	await _until(func() -> bool: return _familiar._sender == _spirits and _familiar.is_there(_spirits), 400)
	_expect(_familiar.is_there(_spirits), "the familiar sits down beside nobody")
	_expect(_spirits._words.text.contains("beside nobody"), "and the game says so: %s" % _spirits._words.text)
	await _until(func() -> bool: return _main.dialogue.visible, 600)
	_expect(_main.dialogue.visible and _shape().clearness == 1.0, "whoever stands still sees who is there")
	_expect(_ears.heard("world/spirit_comes") and not _ears.heard("world/herd"), "it is heard to come, and not as a herd: %s" % [_ears.sounds])
	_expect(not _ears.heard("world/spirit_goes"), "and has not gone")
	_expect(_saved(&"spirit_seen_wader") == true, "and it is saved before a word is said")
	_expect(_main.session.journal.spirits().map(func(spirit: SpiritDefinition) -> StringName: return spirit.id) == [SpiritSights.WADER], "the journal has this one and does not name others")
	await _finish_talk()
	_expect(not _main.battle.visible and _main.session.party.size() == 1, "nobody battles, nobody joins")
	# Away, and the spirit goes and the familiar comes along.
	_main.world.place_player(SpiritSights.AT_MILL + Vector2(-60, 420))
	await _physics(120)
	_expect(_shape() == null and _familiar._sender != _spirits, "whoever leaves it leaves it in peace")
	_expect(_spirits._leaving.is_empty(), "and nothing stays behind")
	_expect(_ears.sounds.count("world/spirit_goes") == 1, "but one hears it go: %s" % [_ears.sounds])
	_ears.forget()
	await _start()
	_at_time(EVENING)
	_main.world.place_player(SpiritSights.AT_MILL + Vector2(-60, 90))
	await _until(func() -> bool: return _shape() != null and _spirits._is_told, 900)
	_expect(_spirits._is_told and not _main.dialogue.visible, "after a restart it is known, and stands there without a talk")
	_expect(_spirits._words.visible, "a line is enough")
	_expect(_ears.heard("world/spirit_comes"), "it is heard each time: %s" % [_ears.sounds])
	# Morning comes, and it is gone.
	_at_time(200)
	await _physics(120)
	_expect(_shape() == null and _spirits._leaving.is_empty(), "with the morning it goes")


## A walk past, and nothing holds anybody up.
func _who_has_no_time() -> void:
	await _start(KNOWS)
	_at_time(EVENING)
	_main.world.place_player(SpiritSights.AT_MILL + Vector2(-130, 110))
	for turn in 10:
		var action := "move_right" if turn % 2 == 0 else "move_left"
		Input.action_press(action)
		await _physics(40)
		Input.action_release(action)
	_expect(not _fact(&"spirit_seen_wader") and not _main.dialogue.visible, "whoever walks on hears nothing")


## The Mossbarrow at the boulder wants the familiar, too, and that is a few steps from the mill.
func _beside_the_boulder() -> void:
	await _start(KNOWS.merged({Familiar.GLOW_FACT: true}))
	var boulder := _main.world.get_node("Boulder")
	_at_time(EVENING)
	_main.world.place_player(SpiritSights.AT_MILL + Vector2(-60, 126))
	await _until(func() -> bool: return _main.dialogue.visible, 900)
	_expect(_fact(&"spirit_seen_wader"), "the wader is seen while somebody leans on the boulder next to it")
	await _finish_talk()
	_main.world.place_player(boulder.PLACE + Vector2(60, 60))
	await _physics(60)
	_expect(_familiar._sender == boulder and _shape() == null, "whoever goes over to the boulder has the familiar there")


func _wader_after(goes_to: String) -> void:
	await _start(KNOWS.merged({WaterDecision.FACT: goes_to, &"brackenewt_joined": true, &"pool_snags_cleared": 3}))
	_at_time(600)
	var feet := SpiritSights.AT_POOL if goes_to == WaterDecision.POOL else SpiritSights.AT_MILL
	_main.world.place_player(feet + (Vector2(-140, 40) if goes_to == WaterDecision.POOL else Vector2(-60, 90)))
	await _until(func() -> bool: return _main.dialogue.visible, 900)
	_expect(_main.dialogue.visible and _fact(&"spirit_seen_wader"), "%s: it is seen where the water is" % goes_to)
	_expect(_shape() != null and _shape().position == feet, "%s: at the right place" % goes_to)
	await _finish_talk()


func _puller() -> void:
	await _start(KNOWS)
	_at_time(EARLY)
	_main.world.place_player(SpiritSights.AT_ENGINE + Vector2(120, 75))
	await _until(func() -> bool: return _main.dialogue.visible, 900)
	_expect(_fact(&"spirit_seen_puller"), "early in the morning somebody stands before the engine")
	await _finish_talk()


func _wether() -> void:
	await _start(KNOWS.merged({&"farms_found": true}))
	_at_time(EVENING)
	_main.world.place_player(FarmsLayout.at(SpiritSights.AT_FENCE) + Vector2(-60, 90))
	await _until(func() -> bool: return _main.dialogue.visible, 900)
	_expect(_fact(&"spirit_seen_wether"), "in the evening somebody lies at the fence")
	await _finish_talk()


# --- Steps of the test --------------------------------------------------------


func _shape() -> SpiritShape:
	return _spirits._shape


func _at_time(seconds: float) -> void:
	_main.session.clock.day = 1
	_main.session.clock.seconds = seconds


func _start(facts := {}) -> void:
	if _main != null:
		_main.free()
	if not facts.is_empty():
		var session := GameSession.new()
		session.store = SaveStore.new(_path)
		session.party.append(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 5))
		for fact: StringName in facts:
			session.world_state.set_fact(fact, facts[fact])
		session.save()
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(_path)
	root.add_child(_main)
	await _settle()
	_familiar = _main.world.get_node("Familiar")
	_spirits = _main.world.get_node("Spirits")


func _fact(id: StringName) -> bool:
	return _main.session.world_state.get_fact(id) == true


func _saved(id: StringName) -> Variant:
	return SaveStore.new(_path).load_save().world.get_fact(id)


func _finish_talk() -> void:
	for press in 12:
		if not _main.dialogue.visible:
			return
		await _press(KEY_F)
	_expect(false, "the talk comes to an end")


func _until(reached: Callable, most := 720) -> void:
	for frame in most:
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
