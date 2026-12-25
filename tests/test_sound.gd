extends SceneTree
## Who and what is heard, when, and how loud. Nobody can listen here: this follows
## what Sound says it begins. The files themselves are measured by test_sounds.py.

const Checks := preload("res://workbench/creature_checks.gd")
const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Look := preload("res://tests/test_battle_look.gd")
const Pool := preload("res://src/world/features/pool.gd")
## The same number as in test_sounds.py, which compares what scripts/make_sounds.py packs.
const PACKED_BY_GODOT := "83de02d2650c5e6329483a3ae51c0615e1232df873b0c0ee6ec2a6a3d906e092"
const ENGINE_SCRIPT := "res://src/battle/engine/battle_state.gd"
## Events that BattleArt shows without an effect, and their sound.
const MORE_EVENTS: Dictionary[StringName, String] = {&"left": "battle/switch", &"counter_ready": "battle/guard"}
## Place in the world -> what is heard there before the decision, with the water in the
## town, and with the water in the pool.
const PLACES: Dictionary[Vector2, Array] = {
	Vector2(430, 500): ["town", "town_water", "town_still"],
	Vector2(1200, 500): ["fernwood", "fernwood", "fernwood"],
	FarmsLayout.CORNER + Vector2(1500, 900): ["farmland", "farmland", "farmland"],
	Vector2(1662, 860): ["pool_low", "pool_dry", "pool_full"],
	Vector2(2400, 500): ["hollow", "hollow", "hollow"],
}

var failures := 0
var _heard: Array[String] = []
var _sound: Sound
var _main: Main


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_sound = Sound._node
	_sound.began.connect(_heard.append)
	_test_content()
	_test_files()
	_test_packing()
	_test_loops()
	_test_battle_events()
	_test_settings()
	await _test_first_key()
	await _test_menu()
	await _open_main()
	_test_places()
	_test_rain_and_night()
	await _test_change_of_hour()
	await _test_steps()
	await _test_change_of_place()
	await _test_moments()
	await _test_battle()
	_main.free()
	Sound.fall_silent()
	_expect(not _sound.get_children().any(func(player: AudioStreamPlayer) -> bool: return player.playing), "silent at the end")
	print("sound: %d failure(s)" % failures)
	quit(1 if failures else 0)


## A missing call or strike fails here, so that no creature is silent.
func _test_content() -> void:
	for creature in ContentCatalog.creatures():
		for problem in Checks.call_of(creature):
			_expect(false, "%s: %s" % [creature.id, problem])
	for affinity in ContentCatalog.affinities():
		_expect(_name_of(affinity.strike).begins_with("strikes/"), "%s has a strike" % affinity.id)


func _test_files() -> void:
	var code := ""
	for file in _files_in("res://src/", ".gd"):
		code += FileAccess.get_file_as_string(file)
	var files := _files_in(Sound.FOLDER, ".wav") + _files_in(Sound.FOLDER, ".tres")
	_expect(files.size() > 50, "all files are found: %d" % files.size())
	for file in files:
		var stream: AudioStreamWAV = load(file)
		var sound := _name_of(stream)
		_expect(file == Sound.path_of(sound), "%s is found by its name" % sound)
		_expect(stream.format == AudioStreamWAV.FORMAT_QOA, "%s is packed in the game, however it is kept" % sound)
		var is_place := sound.begins_with("places/")
		_expect(stream.loop_mode == (AudioStreamWAV.LOOP_FORWARD if is_place else AudioStreamWAV.LOOP_DISABLED), "%s loops only if it is a place" % sound)
		if is_place:
			# One sample is behind the end; see resource() in make_sounds.py.
			_expect(stream.loop_begin == 0 and stream.loop_end + 1 == roundi(stream.get_length() * stream.mix_rate), "%s loops from end to end" % sound)
		if not sound.begins_with("calls/") and not sound.begins_with("strikes/"):
			_expect(code.contains('"%s"' % sound) or code.contains('"%s"' % sound.get_file()), "%s is used" % sound)


## scripts/make_sounds.py packs the long sounds itself. If a new Godot does it in another
## way, this fails, and they would differ from what an imported .wav sounds like.
func _test_packing() -> void:
	var samples := PackedByteArray()
	samples.resize(12002)
	for index in 6001:
		samples.encode_s16(index * 2, index * index * 7 % 20011 - 10005)
	var plain := AudioStreamWAV.new()
	plain.format = AudioStreamWAV.FORMAT_16_BITS
	plain.mix_rate = 12000
	plain.data = samples
	var folder := DirAccess.create_temp("nokomon_packing")
	var path := folder.get_current_dir().path_join("signal.wav")
	plain.save_to_wav(path)
	var packed := AudioStreamWAV.load_from_file(path, {"compress/mode": 2})
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(packed.data)
	_expect(packed.format == AudioStreamWAV.FORMAT_QOA and hash.finish().hex_encode() == PACKED_BY_GODOT, "Godot packs as make_sounds.py does")


## What the engine plays over the end of a loop: no step there is larger than those around.
## The files alone do not show it, because the engine plays one sample from behind the end.
func _test_loops() -> void:
	var rate := AudioServer.get_mix_rate()
	var around := int(rate / 4)
	for file in _files_in(Sound.FOLDER + "places/", ".tres"):
		var stream: AudioStreamWAV = load(file)
		var playback := stream.instantiate_playback()
		playback.start(stream.get_length() - 0.25)
		var frames := playback.mix_audio(1.0, 2 * around)
		var usual := 0.0
		var at_seam := 0.0
		for index in range(1, frames.size()):
			var step := absf(frames[index].x - frames[index - 1].x)
			if absi(index - around) < int(rate / 200):
				at_seam = maxf(at_seam, step)
			else:
				usual = maxf(usual, step)
		_expect(usual > 0.0 and at_seam > 0.0, "%s goes on after its end" % file)
		_expect(at_seam <= usual * 1.25, "%s begins again without a click: %f, elsewhere %f" % [file, at_seam, usual])


## The kinds are read from the engine, so a new one without a sound fails here.
func _test_battle_events() -> void:
	var ampust := CreatureInstance.new(ContentCatalog.creature(&"ampust"), 5)
	_expect(BattleSound.of(BattleEvent.new(&"entered", 0), ampust) == ampust.definition.voice, "whoever enters calls")
	for found in RegEx.create_from_string('_add\\(&"(\\w+)"').search_all(FileAccess.get_file_as_string(ENGINE_SCRIPT)):
		var kind := StringName(found.get_string(1))
		if kind == &"entered":
			continue
		if BattleSound.WITHOUT_SOUND.has(kind):
			_expect(BattleSound.of(BattleEvent.new(kind, 0), null) == null, "%s has none" % kind)
			continue
		var data: Dictionary = Look.SHOWN[kind][0] if Look.SHOWN.has(kind) else {}
		var stream := BattleSound.of(BattleEvent.new(kind, 0, data), null)
		_expect(stream != null, "%s has a sound, or is listed as having none" % kind)
		if MORE_EVENTS.has(kind):
			_expect(_name_of(stream) == MORE_EVENTS[kind], "%s sounds like %s" % [kind, _name_of(stream)])
	for kind: StringName in Look.EMPTY:
		if kind != &"status_blocked":
			_expect(BattleSound.of(BattleEvent.new(kind, 0, Look.EMPTY[kind]), null) == null, "%s without a change is silent" % kind)
	for move in ContentCatalog.moves():
		if not move.is_instinct:
			_expect(BattleSound.of(BattleEvent.new(&"damage", 0, {"cause": move.id}), null) == ContentCatalog.affinity(move.affinity).strike, "a hit by %s" % move.id)
	for status in ContentCatalog.statuses():
		_expect(BattleSound.of(BattleEvent.new(&"damage", 0, {"cause": status.id}), null) != null, "losing HP from being %s" % status.id)


func _test_settings() -> void:
	_expect(_sound.settings.path.is_empty(), "a test never touches the player's settings")
	var folder := DirAccess.create_temp("nokomon_sound_test")
	var path := folder.get_current_dir().path_join("sound.json")
	var settings := SoundSettings.new()
	settings.path = path
	settings.read()
	_expect(settings.volume(SoundSettings.MUSIC) == 1.0, "loud without a file")
	settings.turn(SoundSettings.MUSIC)
	_expect(settings.volume(SoundSettings.MUSIC) == 0.0, "silent after the loudest")
	settings.turn(SoundSettings.MUSIC)
	settings.turn(SoundSettings.PLACES)
	settings.is_off = true
	settings.write()
	var again := SoundSettings.new()
	again.path = path
	again.read()
	_expect(again.is_off and again.volume(SoundSettings.SOUNDS) == 0.0, "all off is kept")
	again.is_off = false
	_expect(again.step(SoundSettings.MUSIC) == 1 and again.step(SoundSettings.PLACES) == 0 and again.step(SoundSettings.SOUNDS) == 5, "every volume is kept")
	for damaged: String in ["{", "[]", '{"music": "loud", "places": 99, "off": 3}']:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(damaged)
		file.close()
		var fresh := SoundSettings.new()
		fresh.path = path
		fresh.read()
		_expect(not fresh.is_off and fresh.step(SoundSettings.MUSIC) == 5 and fresh.step(SoundSettings.PLACES) == 5, "sense from " + damaged)


## As in a browser: nothing at all before the first key, and then what belongs here.
func _test_first_key() -> void:
	_sound._may_sound = false
	Sound.play_music(&"start")
	Sound.stay_in(&"town")
	Sound.play(&"menu/confirm")
	var pad := InputEventJoypadButton.new()
	pad.pressed = true
	Input.parse_input_event(pad)
	await _settle()
	_expect(_heard.is_empty() and not _sound._music.playing, "silent before the first key: %s" % [_heard])
	await _key(KEY_SHIFT)
	_expect(_heard.has("music/start") and _heard.has("places/town") and _heard.size() == 2, "then music and place: %s" % [_heard])
	Sound.stay_in(&"")


func _test_menu() -> void:
	var folder := DirAccess.create_temp("nokomon_sound_menu_test")
	var menu: StartMenu = load("res://src/ui/start/start_menu.tscn").instantiate()
	menu.store = SaveStore.new(folder.get_current_dir().path_join("save.json"))
	_listen()
	root.add_child(menu)
	await _settle()
	_expect(_heard.size() == 1 and _heard[0] == "music/start", "the start menu has its melody, and opens without a click: %s" % [_heard])
	var list := menu._list
	await _key(KEY_S)
	_expect(_heard.back() == "menu/choose", "choosing is heard")
	await _key(KEY_F)
	_expect(list.has_option(MenuList.SOUND), "the settings are open")
	await _key(KEY_F)
	_expect(_heard.back() == "menu/confirm", "and confirming")
	_expect(list.has_option(SoundSettings.MUSIC) and not list.has_option(StartMenu.NEW_GAME), "the sound settings are open")
	var bus := AudioServer.get_bus_index(SoundSettings.SOUNDS)
	await _key(KEY_F)
	_expect(list.option_text(SoundSettings.SOUNDS) == "Sounds   0 of 5" and AudioServer.is_bus_mute(bus), "after the loudest comes silence")
	await _key(KEY_F)
	_expect(not AudioServer.is_bus_mute(bus) and is_equal_approx(AudioServer.get_bus_volume_linear(bus), 0.04), "then the softest")
	for times in 4:
		await _key(KEY_F)
	_expect(is_equal_approx(AudioServer.get_bus_volume_linear(bus), 1.0), "up to the loudest again")
	for times in 3:
		await _key(KEY_S)
	await _key(KEY_F)
	_expect(list.option_text(MenuList.SOUND_OFF).ends_with("Off"), "all off")
	for kind in SoundSettings.KINDS:
		_expect(AudioServer.is_bus_mute(AudioServer.get_bus_index(kind)), "%s is off" % kind)
	await _key(KEY_F)
	_expect(not AudioServer.is_bus_mute(bus), "and on again")
	await _key(KEY_ESCAPE)
	_expect(list.has_option(StartMenu.PACKS) and list.selected_option() == MenuList.SOUND, "Escape leads back to where the player was")
	menu.free()


func _test_places() -> void:
	var hearing: Script = load("res://src/world/features/hearing.gd")
	for goes_to in 3:
		var state := WorldState.new()
		state.set_fact(WaterDecision.FACT, [WaterDecision.UNDECIDED, WaterDecision.TOWN, WaterDecision.POOL][goes_to])
		for place in PLACES:
			var found: StringName = hearing.place_at(place, state)
			_expect(found == StringName(PLACES[place][goes_to]), "%s at %s after %d" % [found, place, goes_to])
			_expect(ResourceLoader.exists(Sound.path_of("places/%s" % found)), "%s has a file" % found)
	var cleared := WorldState.new()
	cleared.set_fact(Pool.SNAGS_CLEARED, 3)
	_expect(hearing.place_at(Vector2(1662, 860), cleared) == &"pool_full", "a cleared pool")
	_expect(hearing.place_at(ClinicInside.at(ClinicInside.BY_FRONT_DOOR), cleared) == &"clinic", "the clinic")
	_expect(hearing.place_at(DenInside.at(DenInside.BY_WAY_IN), cleared) == &"hollow", "the den is not in the town")


func _heard_at(place: StringName, day: int, seconds: float) -> Dictionary[StringName, float]:
	var clock := WorldClock.new()
	clock.day = day
	clock.seconds = seconds
	return load("res://src/world/features/hearing.gd").heard_in(place, clock)


## Day 1 has its shower in the evening, from 390 to 530, and day 3 at night, from 560 to 710.
func _test_rain_and_night() -> void:
	_expect(_heard_at(&"town", 1, 100) == {&"town": 1.0}, "a dry day has only its place")
	_expect(_heard_at(&"fernwood", 1, 400) == {&"fernwood": 1.0, &"rain_light": 1.0}, "a shower begins with light rain")
	_expect(_heard_at(&"town", 1, 460) == {&"town": 1.0, &"rain_light": 1.0, &"rain_strong": 1.0}, "and grows strong")
	_expect(_heard_at(&"town", 2, 650) == {&"night_town": 1.0}, "at night nobody hammers in the town")
	_expect(_heard_at(&"fernwood", 2, 650) == {&"night_fernwood": 1.0}, "and no bird of the day sings in the forest")
	_expect(_heard_at(&"farmland", 2, 650) == {&"night_fernwood": 1.0}, "nor a lark over the lane")
	_expect(_heard_at(&"town_water", 2, 650) == {&"town_water": 1.0, &"night_town": 1.0}, "the brook runs on")
	_expect(_heard_at(&"pool_full", 2, 650) == {&"pool_full": 1.0, &"night_fernwood": 1.0}, "and so does the pool")
	var after := _heard_at(&"fernwood", 2, 260)
	_expect(after.has(&"drops") and not after.has(&"rain_light"), "the leaves drip after the rain: %s" % after)
	_expect(not _heard_at(&"fernwood", 2, 310).has(&"drops"), "until the puddles are dry")
	_expect(not _heard_at(&"town", 2, 260).has(&"drops"), "and not on the roofs")
	for inside: StringName in [&"clinic", &"hollow"]:
		_expect(_heard_at(inside, 3, 640) == {inside: 1.0, &"rain_light": 0.2}, "%s: hardly any rain, and no night" % inside)
	var before := {}
	for place: StringName in [&"town", &"fernwood", &"farmland", &"pool_low", &"clinic"]:
		before = _heard_at(place, 1, 0)
		for second in int(4 * WorldClock.DAY_SECONDS):
			var now := _heard_at(place, 1 + second / int(WorldClock.DAY_SECONDS), second % int(WorldClock.DAY_SECONDS))
			_expect(not now.is_empty(), "never silent in %s at %d" % [place, second])
			for sound: StringName in now.merged(before):
				_expect(absf(now.get(sound, 0.0) - before.get(sound, 0.0)) <= 0.21, "%s comes and goes softly in %s at %d" % [sound, place, second])
				_expect(ResourceLoader.exists(Sound.path_of("places/%s" % sound)), "%s has a file" % sound)
			before = now


## In the running game: the rain fades in over the town, the evening is heard once, and
## all of it has the volume of places, which goes down behind a voice.
func _test_change_of_hour() -> void:
	var clock := _main.session.clock
	_main.world.get_node("Clinic")._put_player(Vector2(430, 500), "down")
	clock.seconds = WorldClock.start_of(WorldClock.Part.EVENING) - 0.2
	await create_timer(Sound.PLACE_FADE_SECONDS + 0.5).timeout
	_expect(_heard.count("world/evening") == 1, "the evening comes: %s" % [_heard])
	_listen()
	clock.seconds = 460.0
	clock.turned.emit()
	await create_timer(0.4).timeout
	var rain := _sound._places[&"rain_strong"]
	_expect(rain.volume_linear > 0.0 and rain.volume_linear < 1.0, "the rain fades in: %f" % rain.volume_linear)
	await create_timer(Sound.PLACE_FADE_SECONDS).timeout
	_expect(_sound._places.size() == 3 and rain.volume_linear == 1.0, "over the town: %s" % [_sound._places.keys()])
	_expect(not _heard.has("world/evening"), "a shower is no new evening")
	for player: AudioStreamPlayer in _sound._places.values() + [_sound._far]:
		_expect(player.bus == SoundSettings.PLACES, "%s is as loud as places" % player.stream.resource_path)
	_main.world.get_node("Clinic")._put_player(ClinicInside.at(ClinicInside.BY_FRONT_DOOR), "up")
	await create_timer(Sound.PLACE_FADE_SECONDS + 0.5).timeout
	_expect(_sound._places.keys().size() == 2 and is_equal_approx(_sound._places[&"rain_light"].volume_linear, 0.2), "quiet in the room: %s" % [_sound._places.keys()])
	_listen()
	clock.sleep_until(WorldClock.Part.MORNING)
	await _settle()
	_expect(_heard.has("world/morning") and is_equal_approx(_sound._far.volume_linear, 0.2), "the morning is heard in bed, from outside: %s" % [_heard])
	clock.seconds = 60.0
	_main.world.get_node("Clinic")._put_player(Vector2(430, 500), "down")
	await create_timer(Sound.PLACE_FADE_SECONDS + 0.5).timeout


func _test_steps() -> void:
	for ground: Array in [
		[Vector2(430, 500), "world/step_earth"], [Vector2(675, 830), "world/step_wood"],
		[ClinicInside.at(Vector2(200, 230)), "world/step_wood"],
	]:
		_main.world.get_node("Clinic")._put_player(ground[0], "left")
		await _settle()
		_listen()
		Input.action_press("move_left")
		await create_timer(0.35).timeout
		Input.action_release("move_left")
		await _settle()
		var steps := _heard.filter(func(sound: String) -> bool: return sound.contains("step"))
		_expect(steps.has(ground[1]), "steps at %s: %s" % [ground[0], steps])
		steps.clear()
		_listen()
		await create_timer(0.3).timeout
		_expect(not _heard.any(func(sound: String) -> bool: return sound.contains("step")), "and none while standing")


## Soft, both ways, and one that comes back does not begin again.
func _test_change_of_place() -> void:
	_main.world.get_node("Clinic")._put_player(Vector2(430, 500), "down")
	await create_timer(Sound.PLACE_FADE_SECONDS + 0.5).timeout
	_expect(_sound._places.keys() == [&"town"] and _sound._places[&"town"].volume_linear == 1.0, "only the town: %s" % [_sound._places.keys()])
	_listen()
	_main.world.place_player(Vector2(1100, 1000))
	await create_timer(0.4).timeout
	var town := _sound._places[&"town"].volume_linear
	var forest := _sound._places[&"fernwood"].volume_linear
	_expect(town > 0.0 and town < 1.0 and is_equal_approx(town + forest, 1.0), "one goes while the other comes: %f %f" % [town, forest])
	_main.world.place_player(Vector2(430, 500))
	await create_timer(Sound.PLACE_FADE_SECONDS + 0.5).timeout
	_expect(_sound._places.keys() == [&"town"], "back again")
	_expect(_heard.count("places/town") == 0, "without a new beginning")


func _test_moments() -> void:
	var state := _main.session.world_state
	for moment: Array in [
		[func() -> void: state.set_fact(Pool.SNAGS_CLEARED, 1), "world/snag"],
		[func() -> void: state.set_fact(Pool.SNAGS_CLEARED, 3), "world/pool_free"],
		[func() -> void: state.set_fact(&"adaptation_glow", true), "world/glow"],
		[func() -> void: state.set_fact(&"burrow_stones_cleared", 1), "world/snag"],
		[func() -> void: state.set_fact(Familiar.BURROW_FACT, true), "battle/friend"],
		[func() -> void: state.set_fact(&"tunnel_open", true), "world/snag"],
		[_main.session.heal_party, "world/clinic"],
		[_main._open_inventory, "world/satchel"],
	]:
		_listen()
		moment[0].call()
		_expect(_heard.has(moment[1]), "%s: %s" % [moment[1], _heard])
	_main._close_inventory()
	# Somebody notices the player.
	_listen()
	_main.world.place_player(Vector2(1110, 400))
	_main.world.get_node("Hearing")._call_pause = 0.0
	_main.world.creature_named("Mossling").behavior_rules.reset()
	await create_timer(1.0).timeout
	_expect(_heard.has("calls/mossling"), "a creature calls when it notices the player: %s" % [_heard])
	_main.world.place_player(Vector2(430, 500))


func _test_battle() -> void:
	_listen()
	var vole := CreatureInstance.new(ContentCatalog.creature(&"cindervole"), 12)
	vole.current_hp = 1
	_main.world.battle([vole] as Array[CreatureInstance], BattleState.Kind.WILD)
	var screen := _main.battle
	while screen.menu.get_child_count() == 0:
		await process_frame
	_expect(_heard.has("calls/ampust") and _heard.has("calls/cindervole"), "both call: %s" % [_heard])
	screen._open_techniques()
	(screen.menu.get_child(0) as BattleButton).pressed.emit()
	while not _main.progress.visible:
		await process_frame
	await create_timer(ProgressScreen.FILL_SECONDS + 0.4).timeout
	var last := -1
	for sound: String in ["menu/confirm", "strikes/spirit", "battle/spent", "battle/exp", "battle/level"]:
		var at := _heard.find(sound)
		_expect(at > last, "%s comes in its turn: %s" % [sound, _heard])
		last = at
	while _main.progress.visible:
		# A choice after a battle takes a key only after a pause, see HeldKeys.
		if _main.dialogue._options.get_child_count() > 0:
			await create_timer(HeldKeys.SETTLE_SECONDS + 0.05).timeout
		await _key(KEY_F)


func _open_main() -> void:
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", "Wick")  # No opening scene.
	root.add_child(_main)
	await _settle()


func _files_in(folder: String, ending: String) -> PackedStringArray:
	var result: PackedStringArray = []
	for file in ResourceLoader.list_directory(folder):
		if file.ends_with("/"):
			result.append_array(_files_in(folder + file, ending))
		elif file.ends_with(ending):
			result.append(folder + file)
	return result


func _name_of(stream: AudioStream) -> String:
	return stream.resource_path.trim_prefix(Sound.FOLDER).get_basename() if stream != null else ""


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await _settle()


func _settle() -> void:
	Input.flush_buffered_events()
	for frame in 4:
		await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)


## From now on. The game runs faster than the clock here, and what sounds twice in a
## moment of real time would be heard once.
func _listen() -> void:
	_heard.clear()
	_sound._last_played.clear()
