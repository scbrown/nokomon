extends SceneTree
## The voice of the story as a player hears it: who taps on quickly, who walks away, who
## opens something, who hears the same hint once more. Nobody can listen here, so this
## follows what the player of the voice does from frame to frame. Its pack are plain tones;
## what a browser makes of it is measured by tests/tools/hear_web.py.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Tones := preload("res://tests/fixtures/tone_pack.gd")
const FRAME := 1.0 / 60.0
const GUIDE := &"narration/guide/first_friend"
const FIRST := &"narration/sluice/1"
const SECOND := &"narration/sluice/2"
## Longer than any test needs. By the clock on the wall, and the steps go faster than that.
const LONG := 20.0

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
	_temporary = DirAccess.create_temp("nokomon_storyteller_test")
	var all := {}
	for line in Narration.lines():
		all[String(line)] = LONG
	Tones.write(_temporary.get_current_dir(), all)
	_pack = SoundPack.open(_temporary.get_current_dir())
	await _test_cut()
	await _test_one_after_the_other()
	_test_slow_frames()
	await _test_out_of_sight()
	await _test_quick_taps()
	await _test_covers()
	await _test_same_hint()
	await _test_new_hint()
	Sound.fall_silent()
	print("storyteller: %d failure(s)" % failures)
	quit(1 if failures else 0)


## A line that ends early gets softer from frame to frame and stops only in silence.
func _test_cut() -> void:
	for cut: Callable in [Sound.stop_speaking, Sound.speak.bind(&""), root.propagate_notification.bind(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)]:
		await _hear(FIRST)
		cut.call()
		_expect(Sound.spoken_line().is_empty(), "the line is over at once for whoever asks")
		var last := 1.0
		var frames := 0
		while _sound._voice.playing and frames < 60:
			var loud := _sound._voice.volume_linear
			_expect(loud <= last and last - loud <= FRAME / Sound.CUT_SECONDS + 0.01, "it fades: %f after %f" % [loud, last])
			last = loud
			frames += 1
			await process_frame
		_expect(last == 0.0, "and stops in silence, not at %f" % last)
		_expect(frames * FRAME <= Sound.CUT_SECONDS + 4 * FRAME, "soon: %d frames" % frames)


## The next line waits until the one before is silent, and is as loud as ever.
func _test_one_after_the_other() -> void:
	await _hear(FIRST)
	var before := _sound._voice.stream
	Sound.speak(SECOND)
	_expect(Sound.spoken_line() == SECOND, "the next line")
	var last := 1.0
	for frame in 60:
		# In between there is none, for the one before is let go of.
		if _sound._voice.stream != before and _sound._voice.stream != null:
			break
		last = _sound._voice.volume_linear if _sound._voice.playing else 0.0
		await process_frame
	_expect(_sound._voice.stream == _pack.sound(SECOND) and _sound._voice.playing, "begins")
	_expect(last == 0.0 and _sound._voice.volume_linear == 1.0, "after the end of the one before")
	_expect(_began == [String(FIRST), String(SECOND)], "once: %s" % [_began])


## On a slow phone a single frame may last longer than the fading and the breath together.
func _test_slow_frames() -> void:
	Sound.use_pack(_pack)
	_sound._voice.stop()
	Sound.speak(FIRST)
	_sound._process(0.5)
	_expect(_sound._voice.playing and _sound._voice.volume_linear == 1.0, "one slow frame, and it speaks")
	Sound.speak(SECOND)
	_sound._process(0.5)
	_expect(_sound._voice.stream == _pack.sound(FIRST) and _sound._voice.volume_linear == 0.0, "one, and the line before is silent")
	_sound._process(0.5)
	_expect(_sound._voice.stream == _pack.sound(SECOND) and _sound._voice.volume_linear == 1.0, "one more, and the next speaks")


## Nothing moves on in a page that is hidden, so whatever sounds has to end within the call.
func _test_out_of_sight() -> void:
	await _hear(FIRST)
	Sound.stay_in(&"town")
	_sound._set_out_of_sight(true)
	_expect(not _sound._voice.playing and Sound.spoken_line().is_empty(), "the voice ends behind another tab")
	_expect(AudioServer.is_bus_mute(0), "and so does all the rest")
	_sound._set_out_of_sight(false)
	_expect(not AudioServer.is_bus_mute(0) and _sound._places[&"town"].playing, "until the player is back")
	await _wait(1.0)
	_expect(not _sound._voice.playing, "but not the voice")
	Sound.stay_in(&"")


func _test_quick_taps() -> void:
	Sound.use_pack(_pack)
	await _open_main({&"familiar_name": "Wick"})
	Sound.stop_speaking()
	_began.clear()
	var sluice: GDScript = load("res://src/world/features/sluice.gd")
	_main.dialogue.say(sluice.SPEAKER, sluice.EXPLANATION)
	for line in 3:
		await _wait(0.15)
		_expect(Sound.spoken_line() == StringName("narration/sluice/%d" % (line + 1)), "the voice knows the words on the screen")
		_key(KEY_F)
	await _wait(0.1)
	_expect(_began.is_empty(), "who taps on quickly hears no scraps: %s" % [_began])
	await _wait(Sound.BREATH_SECONDS)
	_expect(_began == ["narration/sluice/4"], "but the line at which they stop: %s" % [_began])
	_key(KEY_F)
	await _wait(0.3)
	_expect(not _main.dialogue.visible and not _sound._voice.playing, "and nothing after the last one")
	_main.free()


## Whatever takes the hint off the screen ends its voice as well.
func _test_covers() -> void:
	for cover: String in ["battle", "journal", "party", "pause", "start menu"]:
		Sound.use_pack(_pack)
		await _open_main({&"familiar_name": "Wick"})
		await _wait(0.5)
		_expect(_sound._voice.playing and Sound.spoken_line() == GUIDE, "the hint is spoken")
		var menu: StartMenu = null
		match cover:
			"battle":
				_main.world.battle([CreatureInstance.new(ContentCatalog.creature(&"cindervole"), 3)] as Array[CreatureInstance], BattleState.Kind.WILD)
			"journal":
				_main._open_inventory()
				_main.inventory.hide()
				_main.journal.open()
			"party":
				_main._open_sanctuary()
			"pause":
				_main.pause.open()
			"start menu":
				_main.free()
				menu = load("res://src/ui/start/start_menu.tscn").instantiate()
				menu.store = SaveStore.new(_temporary.get_current_dir().path_join("save.json"))
				root.add_child(menu)
		await _wait(Sound.CUT_SECONDS + 0.1)
		_expect(not _sound._voice.playing and Sound.spoken_line().is_empty(), "%s ends it" % cover)
		if menu != null:
			menu.free()
		else:
			_main.free()


## A hint is spoken when it comes, and not again while it is still the present one.
func _test_same_hint() -> void:
	Sound.use_pack(_pack)
	_began.clear()
	await _open_main({&"familiar_name": "Wick"})
	await _wait(0.5)
	for times in 3:
		_main.pause.open()
		await _wait(0.5)
		_main.pause._resume()
		await _wait(0.5)
		_main._open_inventory()
		await _wait(0.5)
		_main._close_inventory()
		await _wait(NoticeLine.SECONDS + 1.0)
	_expect(_began == [String(GUIDE)], "a hint that has not changed is spoken once: %s" % [_began])
	_main.free()


## A new hint is spoken as soon as the old one has gone, also if it came during a talk.
func _test_new_hint() -> void:
	for during_a_talk: bool in [false, true]:
		Sound.use_pack(_pack)
		await _open_main({&"familiar_name": "Wick"})
		await _wait(0.5)
		_began.clear()
		if during_a_talk:
			_main.dialogue.say("", ["Nobody speaks this."])
			await _wait(0.3)
		_main.session.world_state.set_fact(&"guardian_calmed", true)
		if during_a_talk:
			_key(KEY_F)
		else:
			Sound.stop_speaking()
		await _wait(NoticeLine.SECONDS + 1.0)
		_expect(_began == ["narration/guide/sluice"], "the new hint is spoken: %s" % [_began])
		_main.free()


func _hear(line: StringName) -> void:
	Sound.use_pack(_pack)
	_began.clear()
	Sound.speak(line)
	await _wait(Sound.BREATH_SECONDS + 0.1)
	_expect(_sound._voice.playing and _began == [String(line)], "it is spoken: %s" % [_began])


func _open_main(facts: Dictionary) -> void:
	_main = load("res://src/main/main.tscn").instantiate()
	for fact: StringName in facts:
		_main.session.world_state.set_fact(fact, facts[fact])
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
