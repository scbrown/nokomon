extends SceneTree
## The link of tools/live/game/ in the project itself, with a small stand-in for the workshop:
## says hello, answers every message, comes back after a break, and does with the
## game what it says. tests/tools/live_build.py does the same with the finished builds and
## looks at the screen.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const LINK := "res://tools/live/game/live_link.gd"
const CREATURE := "res://src/data/creatures/mossling.tres"
const SCRIPT := "res://src/world/player_controller.gd"
const PICTURE := "res://assets/gen/mossling_idle_0.png"
const LEFT := "user://live/"
const UNUSED := "res://assets/gen/kilnvole_asleep.png"
const WAIT_MSEC := 60_000
## A script that is new goes back when an error comes so soon. See live_scripts.gd.
const BACK_MSEC := 8000

var failures := 0
var _server := TCPServer.new()
var _peer: WebSocketPeer
var _heard: Array[Dictionary] = []
var _next_id := 0
var _link: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	await _check_no_reports()
	await _check_two_games()
	_expect(_server.listen(0, "127.0.0.1") == OK, "the stand-in listens")
	ProjectSettings.set_setting("live/address", "ws://127.0.0.1:%d/live" % _server.get_local_port())
	ProjectSettings.set_setting("live/code", "4711")
	ProjectSettings.set_setting("live/reports", true)
	_link = (load(LINK) as GDScript).new()
	root.add_child(_link)
	var hello := await _hear("hello")
	_expect(hello.get("hello", {}).get("code") == "4711" and hello.get("hello", {}).get("sources") == true, "it says hello first: %s" % [hello])
	var device: String = hello.get("hello", {}).get("device", "")
	_expect(device.length() == 32 and device.is_valid_hex_number(), "it has a name of its own: %s" % device)

	await _check_answers()
	await _check_world()
	await _check_report()
	await _check_picture()
	await _check_values()
	await _check_hands()
	await _check_code()
	await _check_talk()
	await _check_comes_back()
	await _check_rooms()

	_link.panel.queue_free()
	_link.queue_free()
	print("live link: %d failure(s)" % failures)
	quit(mini(failures, 1))


## A player can have two games open at once, and both have the same user folder.
func _check_two_games() -> void:
	var old := int(Time.get_unix_time_from_system()) - 31 * 24 * 60 * 60
	var left := LEFT + "%d_left/" % old
	var unused := LEFT + "%d_unused/" % (old + 2 * 24 * 60 * 60)
	for folder: String in [left, unused]:
		DirAccess.make_dir_recursive_absolute(folder)
	# What is in there is new, so the game it belongs to still runs.
	var long_open := LEFT + "%d_open/" % old
	DirAccess.make_dir_recursive_absolute(long_open)
	FileAccess.open(long_open + "0.zip", FileAccess.WRITE).store_string("open")
	FileAccess.open(LEFT + "0.zip", FileAccess.WRITE).store_string("an older build")

	var games: Array[Node] = []
	for index in 2:
		games.append((load(LINK) as GDScript).new())
		root.add_child(games[index])
		_expect(games[index].lay_over({"res://game_%d.txt" % index: "words".to_utf8_buffer()} as Dictionary[String, PackedByteArray]), "game %d lays a file over" % index)
	for index in 2:
		_expect(FileAccess.get_file_as_string("res://game_%d.txt" % index) == "words", "game %d still reads its file" % index)
	_expect(games[0].work != games[1].work, "each has a folder of its own")
	_expect(not DirAccess.dir_exists_absolute(left), "what was left behind long ago is gone")
	_expect(DirAccess.dir_exists_absolute(unused), "an empty folder is kept for a while")
	_expect(FileAccess.file_exists(long_open + "0.zip") and FileAccess.file_exists(LEFT + "0.zip"), "files that are not old are kept")

	var second: String = games[1].work
	_expect(DirAccess.dir_exists_absolute(second), "the second has its folder")
	games[1].panel.queue_free()
	games[1].queue_free()
	await process_frame
	_expect(not DirAccess.dir_exists_absolute(second), "a game that ends takes its folder along")
	_expect(FileAccess.get_file_as_string("res://game_0.txt") == "words", "and the other one goes on")
	games[0].panel.queue_free()
	games[0].queue_free()
	await process_frame


## A workshop that takes no reports says nothing of them, and the form is the one of every other game.
func _check_no_reports() -> void:
	var link: Node = (load(LINK) as GDScript).new()
	root.add_child(link)
	await process_frame
	_expect(not BugReporter.current.deliver.is_valid(), "the form does not send to this workshop")
	BugReporter.open_report()
	_expect(not BugReporter.current.form.send_button.visible, "no Send without the switch")
	BugReporter.current.form.close()
	link.panel.queue_free()
	link.queue_free()
	await process_frame


func _check_answers() -> void:
	var state := await _do({"do": "state"})
	_expect(state.get("state", {}).get("screen") == "start", "no game has begun")
	for wrong: Dictionary in [
		{"do": "dance"}, {"do": "picture", "path": "user://x.png", "png": ""}, {"do": "picture", "path": PICTURE, "png": "eA=="},
		{"do": "code", "path": "res://../x.gd", "source": "x"}, {"do": "code", "path": "res://src/x.txt", "source": "x"},
		{"do": "sound", "path": "res://assets/sound/calls/mossling.wav", "bytes": "eA=="}, {"do": "go", "place": "moon"},
		{"do": "compare", "changes": []}, {"do": "leaf", "versions": [{"name": "now", "changes": []}]}, {"do": "leaf", "versions": [1, 2]}, {"do": "see", "of": "nobody at all"}, {},
	]:
		var answer := await _ask(wrong)
		_expect(answer.get("ok") == false and not String(answer.get("why", "")).is_empty(), "%s is refused with a reason: %s" % [wrong, answer])


func _check_world() -> void:
	await _do({"do": "go", "place": "town", "hour": 12, "rain": false})
	var state: Dictionary = (await _do({"do": "state"})).state
	_expect(state.screen == "world" and state.place == "town" and not state.rain and absf(state.hour - 12.0) < 0.5, "in the town at noon: %s" % [state])
	await _do({"do": "go", "place": "farms", "hour": 19, "rain": true})
	state = (await _do({"do": "state"})).state
	_expect(state.place == "farms" and state.rain, "at the farms in the rain: %s" % [state])
	await _do({"do": "go", "place": "town", "hour": 12, "rain": false})


func _check_report() -> void:
	var form := BugReporter.current.form
	for accepted in [false, true]:
		BugReporter.open_report()
		_expect(form.send_button.visible, "Send is there in the workshop")
		form.send_requested.emit("/undo")
		var sent := await _hear("report")
		var checked := ReportFormat.check(sent.get("report", ""))
		_expect(checked.get("report", {}).get("words") == "/undo", "the same report, never chat")
		_expect(form.status.text != ReportSending.SENT, "no thanks before the receipt")
		_peer.send_text(JSON.stringify({"receipt": int(sent.get("receipt", 0)) * (1 if accepted else -1)}))
		for frame in 120:
			_listen()
			await process_frame
			if form.status.text != "Sending...":
				break
		_expect(form.status.text == (ReportSending.SENT if accepted else ReportSending.UNCERTAIN), "the receipt reaches the form")
		form.close()
		await process_frame


func _check_picture() -> void:
	var held: Texture2D = load(PICTURE)
	var before := held.get_image()
	for size: Vector2i in [before.get_size(), Vector2i(48, 40)]:
		var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
		image.fill(Color.MAGENTA)
		var answer := await _do({"do": "picture", "path": PICTURE, "png": Marshalls.raw_to_base64(image.save_png_to_buffer())})
		_expect(answer.get("size") == [float(size.x), float(size.y)], "the size is in the answer: %s" % [answer])
		_expect(Vector2i(held.get_size()) == size and load(PICTURE) == held, "whoever holds the picture has the new one of %s" % size)
	await _do({"do": "picture", "path": PICTURE, "png": Marshalls.raw_to_base64(before.save_png_to_buffer())})
	# One that nobody uses yet is still the new one when somebody does.
	var red := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	red.fill(Color.RED)
	_expect(not ResourceLoader.has_cached(UNUSED), "nobody uses it yet")
	await _do({"do": "picture", "path": UNUSED, "png": Marshalls.raw_to_base64(red.save_png_to_buffer())})
	await process_frame
	_expect(Vector2i((load(UNUSED) as Texture2D).get_size()) == red.get_size(), "the new one is not forgotten")


func _check_values() -> void:
	var creature: CreatureDefinition = load(CREATURE)
	var attack := creature.attack
	var answer := await _do({"do": "set", "path": CREATURE, "property": "attack", "value": attack + 2})
	_expect(answer.get("was") == float(attack) and creature.attack == attack + 2, "a number: %s" % [answer])
	await _do({"do": "set", "path": CREATURE, "property": "attack", "value": attack})
	answer = await _do({"do": "set", "path": CREATURE, "property": "learnset.ivy_snare", "value": 3})
	_expect(creature.learnset[&"ivy_snare"] == 3, "one entry of a list")
	await _do({"do": "set", "path": CREATURE, "property": "learnset.ivy_snare", "value": answer.was})
	for wrong: Array in [["attack", "many"], ["attack", 1.5], ["atack", 1], ["battle_texture", CREATURE]]:
		_expect((await _ask({"do": "set", "path": CREATURE, "property": wrong[0], "value": wrong[1]})).ok == false, "%s is refused" % [wrong])
	_expect(creature.attack == attack, "and nothing has changed")


func _check_hands() -> void:
	var player: PlayerController = (current_scene as Main).world.player
	var at := player.position
	var answer := await _do({"do": "walk", "way": "right", "seconds": 0.5})
	_expect(player.position.x > at.x + 50.0 and player.position.y == at.y, "it walks to the right: %s" % [answer])
	_expect(absf(answer.get("speed", 0.0) - player.movement_speed) < 1.0 and answer.get("seconds") == 0.5 and not answer.has("stopped"), "as fast as the player: %s" % [answer])
	_expect(not Input.is_action_pressed("move_right"), "and lets go of the key")
	Input.action_press("move_left")
	_expect("walking" in (await _ask({"do": "walk", "way": "right", "seconds": 0.5})).get("why", ""), "not while somebody walks")
	Input.action_release("move_left")
	_link.panel.open(true)
	_expect("writing" in (await _ask({"do": "walk", "way": "right", "seconds": 0.5})).get("why", ""), "and not while somebody types")
	_link.panel.close()
	for wrong: Dictionary in [{"way": "north", "seconds": 1}, {"way": "up", "seconds": 0}, {"way": "up", "seconds": 60}]:
		_expect((await _ask({"do": "walk"}.merged(wrong))).ok == false, "%s is no walk" % [wrong])
	# Somebody presses a key meanwhile: the game is theirs at once.
	create_timer(0.2).timeout.connect(func() -> void: Input.action_press("move_up"))
	answer = await _do({"do": "walk", "way": "right", "seconds": 3})
	Input.action_release("move_up")
	_expect(answer.has("stopped") and answer.seconds < 1.0, "it stops for the player: %s" % [answer])

	var creature: CreatureDefinition = load(CREATURE)
	for look: Array in [["Player.movement_speed", 220.0], ["PlayerController.movement_speed", 220.0], ["mossling.attack", float(creature.attack)], ["player.position.x", player.position.x],
			["mossling.learnset.ivy_snare", float(creature.learnset[&"ivy_snare"])], [CREATURE + ".speed", float(creature.speed)], ["Main.session.party.0.level", null]]:
		answer = await _do({"do": "value", "of": look[0]})
		_expect(look[1] == null or is_equal_approx(answer.get("value"), look[1]), "%s: %s" % [look[0], answer])
	for wrong: String in ["Player", "Player.wings", "nobody.speed", "LiveLink.code", "TalkPanel._line", "", "res://src/x.tres.a"]:
		_expect((await _ask({"do": "value", "of": wrong})).ok == false, "%s is refused" % wrong)
	answer = await _do({"do": "visible"})
	_expect("res://assets/gen/familiar/familiar.png" in answer.get("paths", []), "the familiar beside the player can be seen: %s" % [answer])


func _check_code() -> void:
	var source := FileAccess.get_file_as_string(SCRIPT)
	var player: PlayerController = (current_scene as Main).world.player
	var place := player.position
	var line := "var input_enabled := true\n"
	_expect(line in source, "the script is as this test knows it")
	var answer := await _do({"do": "code", "path": SCRIPT, "source": source.replace(line, "var live_added := [41]\n" + line)})
	_expect(answer.get("lost", 0) == 0 and player.get("live_added") == [41], "another variable: %s" % [answer])
	_expect(player.position == place and player.world == (current_scene as Main).world, "and the values are still there")
	await _do({"do": "code", "path": SCRIPT, "source": source})
	_expect(player.get("live_added") == null, "the old script is back")

	# A new starting value reaches whoever still holds the old one, and nobody else.
	var speed := "var movement_speed := 220.0"
	var faster := source.replace(speed, "var movement_speed := 440.0")
	var slow: PlayerController = _another_player(130.0)
	var fast: PlayerController = _another_player(440.0)
	answer = await _do({"do": "code", "path": SCRIPT, "source": faster})
	_expect([player.movement_speed, slow.movement_speed, fast.movement_speed] == [440.0, 130.0, 440.0], "the new starting value: %s" % [answer])
	_expect(answer.get("starts") == [{"name": "movement_speed", "was": 220.0, "value": 440.0, "changed": 1.0, "kept": 2.0}], "and how many have it: %s" % [answer])
	answer = await _do({"do": "code", "path": SCRIPT, "source": source})
	_expect([player.movement_speed, slow.movement_speed, fast.movement_speed] == [220.0, 130.0, 440.0], "the way back leaves alone what somebody had before: %s" % [answer])
	slow.free()
	fast.free()

	# The same for data: an attack that no file says, one that a file says, and a constant behind it.
	var data := "res://src/data/creature_definition.gd"
	var data_source := FileAccess.get_file_as_string(data)
	var silent: CreatureDefinition = load(CREATURE)
	var stated: CreatureDefinition = load("res://src/data/creatures/drovewyrm.tres")
	var own := silent.attack
	silent.attack = 12
	_expect("var attack := 12" in data_source and stated.attack == 12, "the data is as this test knows it")
	var by_constant := data_source.replace("var attack := 12", "var attack := STRONG").replace("\nenum ", "\nconst STRONG := 12\nenum ")
	await _do({"do": "code", "path": data, "source": by_constant})
	answer = await _do({"do": "code", "path": data, "source": by_constant.replace("STRONG := 12", "STRONG := 15"), "stated": {"attack": [stated.resource_path]}})
	_expect(silent.attack == 15 and stated.attack == 12, "a constant that is a starting value: %s" % [answer])
	await _do({"do": "code", "path": data, "source": data_source, "stated": {"attack": [stated.resource_path]}})
	_expect(silent.attack == 12 and stated.attack == 12, "and back")
	silent.attack = own

	# While objects are put back, every script rests without a constructor and setters. Each one of
	# the game has to compile that way.
	_link.scripts._find_scripts()
	_expect(_link.scripts._scripts.size() > 100, "the scripts of the game are found")
	for path: String in _link.scripts._scripts:
		var script: GDScript = _link.scripts._scripts[path]
		_expect(_link.scripts.try_out(script, _link.scripts.at_rest(script.source_code)) != null, "%s compiles at rest" % path)

	# An error that comes soon afterwards takes the change back.
	_heard.clear()
	var step := "\tvelocity = Vector2.ZERO\n"
	await _do({"do": "code", "path": SCRIPT, "source": source.replace(step, step + "\tpush_error(\"this one is meant\")\n")})
	var start := Time.get_ticks_msec()
	var back := {}
	while back.is_empty() and Time.get_ticks_msec() - start < BACK_MSEC:
		var trouble := await _hear("trouble")
		if trouble.get("trouble", {}).get("back", false):
			back = trouble.trouble
	_expect(back.get("path") == SCRIPT, "it goes back and says so: %s" % [back])
	_expect((load(SCRIPT) as GDScript).source_code == source, "with the text from before")


func _another_player(speed: float) -> PlayerController:
	var other := PlayerController.new()
	other.movement_speed = speed
	other.process_mode = Node.PROCESS_MODE_DISABLED
	(current_scene as Main).add_child(other)
	return other


func _check_talk() -> void:
	await _do({"do": "say", "words": "The ears are shorter.", "ogg": ""})
	await _do({"do": "say", "words": "his ears are too long", "of": "you"})
	var panel: Node = _link.panel
	var lines: Array = panel._lines.get_children().map(func(label: Label) -> String: return label.text)
	_expect(lines.slice(0, 2) == ["You: his ears are too long", "The ears are shorter."], "both sides stand in the chat: %s" % [lines])
	var player: PlayerController = (current_scene as Main).world.player
	panel.open(true)
	_expect(panel.is_typing() and not player.input_enabled, "nobody walks while somebody types")
	var place := player.position
	_press(KEY_D)
	for frame in 10:
		await physics_frame
	_expect(player.position == place, "no key reaches the game")
	_heard.clear()
	panel._line.text = "/undo"
	panel._line.text_submitted.emit("/undo")
	var said := await _hear("said")
	_expect(said.get("said") == {"words": "/undo"} and said.has("png") and said.get("state", {}).get("place") == "town", "a line with the state: %s" % [said.get("said")])
	panel._line.text_submitted.emit(" ")
	_expect(not panel.is_open and player.input_enabled, "Enter on an empty line leads back, and the player walks again")
	var change := {
		"before": {"do": "set", "path": CREATURE, "property": "speed", "value": 8},
		"after": {"do": "set", "path": CREATURE, "property": "speed", "value": 9},
	}
	await _do({"do": "compare", "changes": [change]})
	var creature: CreatureDefinition = load(CREATURE)
	_expect(creature.speed == 8, "first the old one")
	await panel._switch_side()
	_expect(creature.speed == 9, "then the new one")
	await panel._switch_side()
	await panel._end_compare()
	_expect(creature.speed == 9, "and it ends with the new one")

	# Several versions: with keys through all of them, and one is taken.
	var versions := [["now", 9], ["try-1", 4], ["try-2", 5]].map(func(version: Array) -> Dictionary:
		return {"name": version[0], "changes": [{"do": "set", "path": CREATURE, "property": "speed", "value": version[1]}]}
	)
	await _do({"do": "leaf", "versions": versions})
	_expect(creature.speed == 4, "the first version is seen at once")
	for speed: int in [5, 9, 4, 5]:
		_press(KEY_C)
		await process_frame
		await process_frame
		_expect(creature.speed == speed, "the next one is %d, not %d" % [speed, creature.speed])
	_heard.clear()
	_press(KEY_T)
	var asked := await _hear("said")
	_expect(asked.get("said", {}).get("words") == "/bring try-2", "the workshop is asked for it: %s" % [asked])
	_expect(creature.speed == 9 and not panel._strip.visible, "until it comes all is as it was")
	await _do({"do": "leaf", "versions": versions})
	_press(KEY_C)
	await process_frame
	await process_frame
	_press(KEY_C)
	await process_frame
	await process_frame
	_press(KEY_T)
	_expect(creature.speed == 9 and not panel._strip.visible, "or it stays as it is")


func _press(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = is_down
		root.push_input(event)


func _check_comes_back() -> void:
	_peer.close()
	_heard.clear()
	_expect(not (await _hear("hello")).is_empty(), "it comes back after a break")
	await _do({"do": "state"})


func _check_rooms() -> void:
	await _do({"do": "room", "room": "2.home"})
	_expect((await _ask({"do": "choose", "words": "?", "choices": ["one"]})).ok == false, "a choice is between two")
	await _do({"do": "choose", "words": "Together or alone?", "choices": [["TOGETHER", "/together"], ["ALONE", "/apart"]]})
	var panel: Node = _link.panel
	_expect(panel._strip.visible and panel._second.text == "ALONE", "two buttons to choose from")
	_heard.clear()
	panel._on_second.call()
	var said := await _hear("said")
	_expect(said.get("said") == {"words": "/apart"} and not panel._strip.visible, "the choice is said: %s" % [said.get("said")])
	_peer.close()
	_heard.clear()
	var device: String = _link.kept("device", "")
	var hello: Dictionary = (await _hear("hello")).get("hello", {})
	_expect(hello.get("room") == "2.home", "it comes back as the player in the room")
	_expect(not device.is_empty() and hello.get("device") == device, "and by the same name")
	# Another room: this game holds the changes of the old one, and does not connect again.
	var begun := []
	_link.begin_anew = func(player: int) -> void: begun.append(player)
	_heard.clear()
	_peer.close(4002, "2")
	var start := Time.get_ticks_msec()
	while begun.is_empty() and Time.get_ticks_msec() - start < BACK_MSEC:
		_listen()
		await process_frame
	_expect(begun == [2] and not _link.is_linked, "it begins anew as player 2: %s" % [begun])


func _do(message: Dictionary) -> Dictionary:
	var answer := await _ask(message)
	_expect(answer.get("ok") == true, "%s %s: %s" % [message.get("do"), message.get("path", ""), answer.get("why", "no answer")])
	return answer


func _ask(message: Dictionary) -> Dictionary:
	_next_id += 1
	_peer.send_text(JSON.stringify(message.merged({"id": _next_id})))
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < WAIT_MSEC:
		_listen()
		for heard in _heard:
			if heard.get("id") == _next_id:
				_heard.erase(heard)
				return heard
		await process_frame
	return {}


## The next message of this kind.
func _hear(kind: String) -> Dictionary:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < BACK_MSEC:
		_listen()
		for heard in _heard:
			if heard.has(kind):
				_heard.erase(heard)
				return heard
		await process_frame
	return {}


func _listen() -> void:
	if _server.is_connection_available():
		_peer = WebSocketPeer.new()
		_peer.inbound_buffer_size = 1 << 24
		_peer.accept_stream(_server.take_connection())
	if _peer == null:
		return
	_peer.poll()
	while _peer.get_available_packet_count() > 0:
		_heard.append(JSON.parse_string(_peer.get_packet().get_string_from_utf8()))


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + message)
