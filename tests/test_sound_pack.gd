extends SceneTree
## A sound pack takes the place of the game's own sounds, and its voice tells the story.
## The packs here are tones that this test makes itself.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Tones := preload("res://tests/fixtures/tone_pack.gd")
const Tool := preload("res://scripts/sound_pack.gd")
const LINES_PAGE := "res://docs/book/src/making/narration.md"
const GUIDE := &"narration/guide/first_friend"
const CALL := "calls/mossling"
const SLUICE := Vector2(2721, 570)

var failures := 0
var _heard: Array[String] = []
var _sound: Sound
var _temporary: DirAccess
var _main: Main


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	# A window as large as the interface, where the line at the top has its usual letters.
	root.size = Vector2i(1280, 720)
	_sound = Sound._node
	_sound.began.connect(_heard.append)
	_temporary = DirAccess.create_temp("nokomon_sound_pack_test")
	_test_names()
	_test_no_pack()
	_test_pack()
	_test_damaged()
	_test_tool()
	await _test_voice()
	await _test_menu()
	await _test_guide()
	await _test_talks()
	await _test_story()
	_test_pck()
	Sound.fall_silent()
	print("sound pack: %d failure(s)" % failures)
	quit(1 if failures else 0)


## Every line has one name, and nobody could have recorded the player's own name.
func _test_names() -> void:
	var lines := Narration.lines()
	_expect(lines.size() == 215, "all lines are named: %d" % lines.size())
	var words := {}
	for line in lines:
		words[lines[line]] = true
		_expect(Narration.name_of(lines[line]) == line, "%s is found by its words" % line)
		_expect(not lines[line].contains("{") and not lines[line].contains("%"), "%s is complete" % line)
	_expect(words.size() == lines.size(), "no two lines have the same words")
	for step in StoryGuide.LINES:
		var is_silent: bool = step == StoryGuide.MEET_FAMILIAR or StoryGuide.LINES[step].contains("{name}")
		_expect(lines.has(StringName("narration/guide/" + step)) != is_silent, "the guide's %s" % step)
	for species in StoryGuide.FRIEND_LINES:
		_expect(not Narration.name_of(StoryGuide.FRIEND_LINES[species]).is_empty(), "the hint to %s has a name" % species)
	_expect(Narration.name_of(StoryGuide.LINES[StoryGuide.LESSON].replace("{name}", "Wick")).is_empty(), "a line with the familiar's name is silent")
	_expect(Narration.name_of(WaterDecision.familiar_line("town", "Wick")).is_empty(), "and so is this one")
	_expect(FileAccess.get_file_as_string(LINES_PAGE) == Tool.lines_page(), "scripts/sound_pack.gd writes the list of lines as it is")
	for name: String in SoundPack.read_list(Tool.CHOSEN):
		_expect(name in Tool.names(), "the game knows %s" % name)
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/sound/new_pieces.json"))
	for sound: Dictionary in plan.sounds:
		_expect(sound.name in Tool.names(), "a pack may replace %s" % sound.name)


func _test_no_pack() -> void:
	_expect(_sound._pack == null and not Sound.has_voice(), "a test begins without a pack")
	Sound.speak(GUIDE)
	_expect(_heard.is_empty() and Sound.spoken_line().is_empty(), "and nobody speaks")
	Sound.play(StringName(CALL))
	_expect(_last_stream() == load(Sound.FOLDER + CALL + ".wav"), "the game's own call")
	_expect(SoundPack.open("") == null and SoundPack.open("/nowhere") == null and SoundPack.open("/nowhere.pck") == null, "no pack where there is none")


func _test_pack() -> void:
	var folder := _pack({CALL: 0.3, "places/fernwood": 0.5, "places/rain_light": 0.4, "world/evening": 0.3, "music/ending": 0.4, "menu/talk": 0.2, String(GUIDE): 0.5}, true)
	var pack := SoundPack.open(folder)
	OS.set_environment(SoundPack.VARIABLE, folder)
	var found := SoundPack.find()
	OS.unset_environment(SoundPack.VARIABLE)
	_expect(found != null and found.folder == pack.folder and SoundPack.find() == null, "the variable names a pack")
	Sound.use_pack(pack)
	_expect(Sound.has_voice(), "it has a voice")
	var own: AudioStream = load(Sound.FOLDER + CALL + ".wav")
	for way: Callable in [Sound.play.bind(StringName(CALL)), Sound.play_stream.bind(own)]:
		_sound._last_played.clear()
		_heard.clear()
		way.call()
		_expect(_last_stream() == pack.sound(CALL) and is_equal_approx(_last_stream().get_length(), 0.3), "the pack's call")
		_expect(_heard == [CALL], "by its own name: %s" % [_heard])
	Sound.play(&"battle/heal")
	_expect(_last_stream() == load(Sound.FOLDER + "battle/heal.wav"), "what the pack leaves out is the game's own")
	Sound.stay_in(&"fernwood")
	var place: AudioStreamWAV = _sound._places[&"fernwood"].stream
	_expect(place == pack.sound("places/fernwood") and place.loop_mode == AudioStreamWAV.LOOP_FORWARD, "a place goes on")
	_expect(place.loop_begin == 0 and place.loop_end == roundi(0.5 * place.mix_rate), "from end to end")
	Sound.stay_among({&"fernwood": 1.0, &"rain_light": 0.5})
	Sound.play_far(&"world/evening")
	_expect(_sound._places[&"rain_light"].stream == pack.sound("places/rain_light"), "so does its rain")
	_expect(_sound._far.stream == pack.sound("world/evening"), "and its evening")
	Sound.stay_in(&"")
	Sound.play_music(&"ending")
	_expect(_sound._music.stream == pack.sound("music/ending") and _sound._music.stream.loop_mode == AudioStreamWAV.LOOP_DISABLED, "music is played once")
	Sound.play_music(&"")
	_expect(_sound._short.has(pack.sound(CALL)) and not _sound._short.has(place), "what is short is kept, what is long is not")
	_expect(not SoundPack.open(_pack({CALL: 0.3}, false)).has_narration(), "a pack without lines has no voice")


## Without a list only a file that cannot be read is found out, with one any change.
func _test_damaged() -> void:
	var folder := _pack({CALL: 0.3, "calls/ampust": 0.3, "calls/gloamoth": 0.3, "calls/kilnvole": 0.3, String(GUIDE): 0.3}, true)
	_write(folder.path_join(CALL + ".wav"), Tones.tone(300, 0.3).slice(0, 2000))
	_write(folder.path_join(GUIDE + ".wav"), "no sound".to_utf8_buffer())
	var pack := SoundPack.open(folder)
	_expect(pack.sound(CALL) == null and pack.sound("calls/ampust") != null, "a file that was cut off")
	Sound.use_pack(pack)
	_sound._last_played.clear()
	Sound.play(StringName(CALL))
	_expect(_last_stream() == load(Sound.FOLDER + CALL + ".wav"), "is replaced by the game's own")
	_heard.clear()
	Sound.speak(GUIDE)
	_expect(_heard.is_empty() and Sound.spoken_line().is_empty(), "and a damaged line is silent")

	for ending: String in SoundPack.ENDINGS:
		for bytes: PackedByteArray in [PackedByteArray(), PackedByteArray([1]), "nothing to hear in here".to_utf8_buffer()]:
			_expect(SoundPack.decode(bytes, ending) == null, "no %s in %d bytes" % [ending, bytes.size()])
	for damaged: String in ["{", "[]", '{"%s": 3}' % CALL]:
		_write(folder.path_join(SoundPack.LIST), damaged.to_utf8_buffer())
		_expect(SoundPack.open(folder).sound("calls/ampust") != null, "a list that makes no sense: " + damaged)


func _test_tool() -> void:
	var folder := _pack({CALL: 0.3, String(GUIDE): 0.5}, false)
	_write(folder.path_join("licence.txt"), "Free.".to_utf8_buffer())
	var to := _temporary.get_current_dir().path_join("copied")
	_expect(Tool.new_copy(folder, to).is_empty(), "a good pack is copied")
	var list := SoundPack.read_list(to.path_join(SoundPack.LIST))
	_expect(list.size() == 2 and list[CALL].seconds == 0.3 and list[CALL].sha256 == FileAccess.get_sha256(folder.path_join(CALL + ".wav")), "with its list: %s" % list)
	_expect(FileAccess.get_file_as_string(to.path_join(CALL + ".wav.import")) == Tool.KEEP, "and goes into the game as it is")
	_expect(SoundPack.open(to).sound(CALL) != null, "and can be heard")
	_write(folder.path_join("calls/nobody.wav"), Tones.tone(300, 0.2))
	_write(folder.path_join("calls/ampust.ogg"), "no sound".to_utf8_buffer())
	var found := Tool.check(folder)
	_expect(not found["calls/nobody.wav"].is_empty() and not found["calls/ampust.ogg"].is_empty() and found[CALL + ".wav"].is_empty(), "names and files are checked: %s" % found)
	_expect(Tool.new_copy(folder, to).size() == 2, "and a bad pack is refused")


## A recording takes its time by the clock on the wall, and the steps of a test do not.
func _voice_ends() -> void:
	var limit := Time.get_ticks_msec() + 20000
	while not Sound.spoken_line().is_empty() and Time.get_ticks_msec() < limit:
		await process_frame


## A line begins a breath after its words are there.
func _breathe() -> void:
	await create_timer(Sound.BREATH_SECONDS + 0.1).timeout


func _test_voice() -> void:
	Sound.use_pack(SoundPack.open(_pack({String(GUIDE): 1.2, "narration/ending/farewell": 0.3}, false)))
	Sound.stay_in(&"")
	_heard.clear()
	Sound.speak(GUIDE)
	_expect(Sound.spoken_line() == GUIDE and _heard.is_empty(), "after a breath")
	await _breathe()
	_expect(Sound.spoken_line() == GUIDE and _heard == [String(GUIDE)], "it speaks: %s" % [_heard])
	_expect(_sound._voice.bus == SoundSettings.VOICE, "with a volume of its own")
	await create_timer(Sound.BEHIND_VOICE_SECONDS + 0.2).timeout
	for kind: StringName in Sound.BEHIND_VOICE:
		var volume := AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(kind))
		_expect(is_equal_approx(volume, Sound.BEHIND_VOICE[kind]) and volume < 1.0, "%s go down: %f" % [kind, volume])
	_expect(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(SoundSettings.VOICE)) == 1.0, "and the voice does not")
	Sound.speak(&"narration/ending/farewell")
	_expect(Sound.spoken_line() == &"narration/ending/farewell", "the next line stops the one before")
	await _breathe()
	_expect(_sound._pack._known.keys() == ["narration/ending/farewell"], "and only the one that is spoken stays in memory: %s" % [_sound._pack._known.keys()])
	await _voice_ends()
	await create_timer(Sound.BEHIND_VOICE_SECONDS + 0.4).timeout
	for kind: StringName in Sound.BEHIND_VOICE:
		_expect(is_equal_approx(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(kind)), 1.0), "then %s are as loud as before" % kind)
	_expect(Sound.spoken_line().is_empty(), "and nobody speaks")

	Sound.speak(&"narration/ending/farewell")
	_expect(Sound.spoken_line().is_empty(), "never twice in a row")
	Sound.speak(&"narration/guide/two_fit")
	Sound.speak(&"narration/ending/farewell")
	_expect(Sound.spoken_line().is_empty(), "not even with a silent line in between")
	Sound.speak(GUIDE)
	Sound.speak(&"")
	_expect(Sound.spoken_line().is_empty(), "a text without a name stops it as well")

	for what: int in [Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		Sound.use_pack(_sound._pack)
		Sound.speak(GUIDE)
		_expect(Sound.spoken_line() == GUIDE, "it speaks")
		root.propagate_notification(what)
		_expect(Sound.spoken_line().is_empty(), "until the window loses the focus")

	Sound.use_pack(_sound._pack)
	_sound.settings.is_off = true
	Sound.speak(GUIDE)
	_expect(Sound.spoken_line().is_empty(), "nothing when all is off")
	_sound.settings.is_off = false
	_sound.settings.turn(SoundSettings.VOICE)
	Sound.apply_settings()
	Sound.speak(GUIDE)
	_expect(Sound.spoken_line().is_empty() and AudioServer.is_bus_mute(AudioServer.get_bus_index(SoundSettings.VOICE)), "or only the voice")
	for times in SoundSettings.LOUDEST:
		_sound.settings.turn(SoundSettings.VOICE)
	Sound.apply_settings()
	_sound._may_sound = false
	Sound.speak(GUIDE)
	_sound._may_sound = true
	_expect(Sound.spoken_line().is_empty(), "or before the first key in a browser")
	Sound.speak(GUIDE)
	_expect(Sound.spoken_line() == GUIDE, "and what was not heard is not lost")
	Sound.stop_speaking()


## The fourth volume is there only for a pack that speaks.
func _test_menu() -> void:
	var list := MenuList.new()
	root.add_child(list)
	list.show_options({MenuList.SOUND: ""})
	list._open_sound()
	_expect(list.option_text(SoundSettings.VOICE) == "Voice   5 of 5" and list._buttons.size() == 6, "the voice has a volume")
	list._pick(SoundSettings.VOICE)
	_expect(_sound.settings.step(SoundSettings.VOICE) == 0 and _sound.settings.step(SoundSettings.MUSIC) == 5, "apart from the others")
	for times in SoundSettings.LOUDEST:
		list._pick(SoundSettings.VOICE)
	list._close_sound()
	var pack := _sound._pack
	Sound.use_pack(null)
	list._open_sound()
	_expect(not list.has_option(SoundSettings.VOICE) and list._buttons.size() == 5, "without a voice there is nothing to turn up")
	list.free()
	Sound.use_pack(pack)
	await process_frame


## The guide's hint is spoken while it is on the screen, and no longer.
func _test_guide() -> void:
	var folder := _pack({String(GUIDE): NoticeLine.SECONDS + 1.5}, false)
	for cover: String in ["pause", "satchel", "talk", "key", "gamepad", "touch"]:
		Sound.use_pack(SoundPack.open(folder))
		await _open_main({&"familiar_name": "Wick"})
		_expect(Sound.spoken_line() == GUIDE and _main.notice.visible, "the hint is spoken")
		match cover:
			"pause":
				_main.pause.open()
			"satchel":
				_main._open_inventory()
			"talk":
				_main.dialogue.say("Corin Vale", ["Hello."])
			"key":
				_key(KEY_F)
			"gamepad":
				var press := InputEventJoypadButton.new()
				press.button_index = JOY_BUTTON_A
				press.pressed = true
				Input.parse_input_event(press)
			"touch":
				_main.touch_controls._hold(&"interact", 1.0)
		await _settle()
		_expect(Sound.spoken_line().is_empty(), "%s ends it" % cover)
		_expect(_main.notice.visible and _main.notice.text == Narration.lines()[GUIDE], "and the words stay")
		if cover == "touch":
			_main.touch_controls._hold(&"interact", 0.0)
		elif cover == "gamepad":
			var release := InputEventJoypadButton.new()
			release.button_index = JOY_BUTTON_A
			Input.parse_input_event(release)
		_main.free()

	Engine.time_scale = 3.0
	Sound.use_pack(SoundPack.open(folder))
	await _open_main({&"familiar_name": "Wick"})
	await create_timer(NoticeLine.SECONDS + 1.0).timeout
	_expect(Sound.spoken_line() == GUIDE and _main.notice.visible and _main.notice.modulate.a == 1.0, "the words stay as long as they are spoken")
	Sound.stop_speaking()
	await create_timer(NoticeLine.FADE_SECONDS + 0.3).timeout
	_expect(not _main.notice.visible, "and then go")
	Engine.time_scale = 1.0
	_main.free()


func _test_talks() -> void:
	var all := {}
	for line in Narration.lines():
		all[String(line)] = 1.0
	Sound.use_pack(SoundPack.open(_pack(all, false)))
	await _open_main({&"familiar_name": "Wick"})
	var box := _main.dialogue
	var sluice: GDScript = load("res://src/world/features/sluice.gd")
	for press: Callable in [_key.bind(KEY_F), _pad, _tap]:
		_main.dialogue.say(sluice.SPEAKER, sluice.EXPLANATION)
		for index in sluice.EXPLANATION.size():
			await _breathe()
			_expect(box._message.text == sluice.EXPLANATION[index] and Sound.spoken_line() == StringName("narration/sluice/%d" % (index + 1)), "what is said is on the screen: %s" % Sound.spoken_line())
			press.call()
		await _settle()
		_expect(not box.visible and Sound.spoken_line().is_empty(), "moving on from the last line ends it")
	box.choose(sluice.QUESTION, ["To the town", "Leave it"])
	await _settle()
	_expect(Sound.spoken_line() == &"narration/sluice/question", "a question")
	_key(KEY_F)
	await _settle()
	_expect(Sound.spoken_line().is_empty(), "until it is answered")
	box.say("Old sluice", [sluice.DECIDED["town"], "What nobody recorded."])
	await _settle()
	_key(KEY_F)
	await _settle()
	_expect(box.visible and Sound.spoken_line().is_empty(), "a line without a voice stops the one before")
	_key(KEY_F)
	await _settle()
	_main.free()


## The opening, and from the decision to the last word, played with the keyboard.
func _test_story() -> void:
	Engine.time_scale = 3.0
	_heard.clear()
	await _open_main({})
	for line in 3:
		while not _main.dialogue.visible:
			await process_frame
		await _breathe()
		_key(KEY_F)
		await _settle()
	_expect(_spoken() == ["opening/1", "opening/2", "opening/3"], "the opening: %s" % [_spoken()])
	_main.free()
	for goes_to: String in ["town", "pool"]:
		await _open_main({&"familiar_name": "Wick", &"guardian_calmed": true})
		_main.world.place_player(SLUICE)
		_heard.clear()
		_main.world.get_node("Sluice")._decide()
		for line in 4:
			await _breathe()
			_key(KEY_F)
		await _breathe()
		if goes_to == "pool":
			_key(KEY_S)
			await _settle()
		_key(KEY_F)
		await _breathe()
		_key(KEY_S)
		await _settle()
		_key(KEY_F)
		var end := Time.get_ticks_msec() + 15000
		while not _heard.has("narration/ending/farewell") and Time.get_ticks_msec() < end:
			await process_frame
			if _main.dialogue.visible:
				# From when the words are there: a key before the breath is over skips the voice.
				await _breathe()
				_key(KEY_F)
				await _settle()
		var expected := ["sluice/1", "sluice/2", "sluice/3", "sluice/4", "sluice/question", "sluice/to_the_" + goes_to]
		for place: String in ["brassleaf", "pool"]:
			expected.append("ending/to_the_%s_%s" % [goes_to, place])
		expected.append("ending/farewell")
		_expect(_spoken().slice(-expected.size()) == expected, "to the %s: %s" % [goes_to, _spoken()])
		_main.free()
	Engine.time_scale = 1.0


## Last, because what a .pck adds to the game stays.
func _test_pck() -> void:
	var folder := _pack({CALL: 0.4}, true)
	var path := _temporary.get_current_dir().path_join("sound_pack.pck")
	var packer := PCKPacker.new()
	packer.pck_start(path)
	for file: String in [CALL + ".wav", SoundPack.LIST]:
		packer.add_file(SoundPack.INSIDE + file, folder.path_join(file))
	packer.flush()
	var pack := SoundPack.open(path)
	_expect(pack != null and pack.sound(CALL) != null and is_equal_approx(pack.sound(CALL).get_length(), 0.4), "a .pck")
	_expect(SoundPack.find() != null, "is found where a built game has it")


func _pack(sounds: Dictionary, with_list: bool) -> String:
	var folder := _temporary.get_current_dir().path_join("pack_%d" % Time.get_ticks_usec())
	Tones.write(folder, sounds)
	if with_list:
		_expect(Tool.new_list(folder, folder.path_join(SoundPack.LIST)).is_empty(), "the pack has a list")
	return folder


func _write(path: String, bytes: PackedByteArray) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


func _last_stream() -> AudioStream:
	return _sound._voices[posmod(_sound._next_voice - 1, Sound.VOICES)].stream


func _spoken() -> Array:
	return _heard.filter(func(sound: String) -> bool: return sound.begins_with(Narration.FOLDER)).map(
		func(sound: String) -> String: return sound.trim_prefix(Narration.FOLDER)
	)


func _open_main(facts: Dictionary) -> void:
	_main = load("res://src/main/main.tscn").instantiate()
	for fact: StringName in facts:
		_main.session.world_state.set_fact(fact, facts[fact])
	root.add_child(_main)
	await _settle()


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)


func _pad() -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = JOY_BUTTON_A
		event.pressed = pressed
		Input.parse_input_event(event)


func _tap() -> void:
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = root.get_final_transform() * Vector2(300, 100)
		event.pressed = pressed
		Input.parse_input_event(event)


func _settle() -> void:
	Input.flush_buffered_events()
	for frame in 4:
		await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
