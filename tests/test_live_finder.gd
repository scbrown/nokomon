extends SceneTree
## How an installed game finds the workshop in the house, tools/live/game/live_finder.gd: what it
## takes from an answer and what not, and what the player is asked. Everything stays on this
## computer: the stand-in for the network listens on 127.0.0.1, and no name is looked up.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Finder := preload("res://tools/live/game/live_finder.gd")
const LINK := "res://tools/live/game/live_link.gd"
const LOCAL := "127.0.0.1"
const ID := 0x1234
## An address as it stands in an answer.
const IN_THE_HOUSE: Array[int] = [172, 20, 0, 5]
const WAIT_MSEC := 15_000
const ATTIC := {"name": "Attic", "host": "attic.example.home", "port": 443}
## Another one on the same computer.
const BARN := {"name": "Barn 2", "host": "attic.example.home", "port": 8443}
## Nothing is wrong with its announcement, and it could have a good certificate for its name. It is only not ours.
const STRANGER := {"name": "Attic", "host": "attic.example.com", "port": 443}

var failures := 0
var _network := PacketPeerUDP.new()
var _link: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_check_read()
	_check_broken()
	_check_wrong_words()
	_check_foreign_names()
	_check_addresses()

	_expect(_network.bind(0, LOCAL) == OK, "the stand-in listens")
	Finder.group = LOCAL
	Finder.port = _network.get_local_port()
	Finder.asks_from = PackedStringArray([LOCAL])
	change_scene_to_file("res://src/main/main.tscn")
	while current_scene == null or not current_scene.is_node_ready():
		await process_frame
	ProjectSettings.set_setting("live/host", ATTIC.host)
	await _check_given_address()
	await _check_no_name()
	await _check_not_found()
	await _check_only_nonsense()
	await _check_stranger()
	await _check_no()
	await _check_yes()
	await _check_two()
	await _check_outside()
	await _check_certificate()

	for file: String in ["live.cfg", "look.json"]:
		DirAccess.remove_absolute("user://" + file)
	print("live finder: %d failure(s)" % failures)
	quit(mini(failures, 1))


# What is taken from an answer.


func _check_read() -> void:
	_expect(_read(_answer([ATTIC])) == [ATTIC], "one workshop: %s" % [_read(_answer([ATTIC]))])
	_expect(_read(_answer([ATTIC, BARN])) == [ATTIC, BARN], "two in one answer")
	_expect(_read(_answer([ATTIC.merged({"more": ["code=4711", "token=abc", "address=wss://elsewhere.example.com"]})])) == [ATTIC], "nothing else is taken from it, and no code")
	_expect(Finder.address_of(ATTIC) == "wss://attic.example.home/live", "always encrypted")
	_expect(Finder.address_of(BARN) == "wss://attic.example.home:8443/live", "with another port")
	_expect(Finder.read(_answer([ATTIC]), ID + 1, ATTIC.host).is_empty(), "an answer to another question")
	var question: PackedByteArray = Finder._question(ID)
	_expect(question.slice(12) == _name("_nokomon-live._tcp.local") + PackedByteArray([0, 12, 0, 1]), "it asks for the service")
	_expect(_read(question).is_empty(), "a question is no answer")


func _check_broken() -> void:
	var whole := _answer([ATTIC, BARN])
	for length in whole.size():
		_expect(_read(whole.slice(0, length)).is_empty(), "cut after %d bytes" % length)
	var padded := whole.duplicate()
	padded.resize(Finder.MOST_BYTES + 1)
	_expect(_read(padded).is_empty(), "too large")
	var many := whole.duplicate()
	many[7] = Finder.MOST_RECORDS + 1
	_expect(_read(many).is_empty(), "too many records")

	# A name that leads to itself, two that lead to each other, one that leads forward, and one that leads outside.
	var head := PackedByteArray([ID >> 8, ID & 0xFF, 0x84, 0, 0, 0, 0, 1, 0, 0, 0, 0])
	var rest := PackedByteArray([0, 12, 0, 1, 0, 0, 0, 9, 0, 0])
	for loop: Array in [[0xC0, 12], [0xC0, 14, 0xC0, 12], [1, 65, 0xC0, 12], [0xC0, 20], [0xFF, 0xFF], [0xC0], [0x80, 0], [63]]:
		_expect(_read(head + PackedByteArray(loop) + rest).is_empty(), "the name %s" % [loop])
	var long := PackedByteArray()
	for index in 5:
		long.append(60)
		for letter in 60:
			long.append(65)
	_expect(_read(head + long + PackedByteArray([0]) + rest).is_empty(), "a name of 300 letters")

	# Nonsense: whatever comes out of it is still short, plain and in order.
	var random := RandomNumberGenerator.new()
	random.seed = 7
	for round in 3000:
		var bytes := whole.duplicate()
		for change in random.randi_range(1, 6):
			bytes[random.randi_range(2, bytes.size() - 1)] = random.randi_range(0, 255)
		for one: Dictionary in _read(bytes):
			_expect(one.size() == 3 and Finder._is_name(one.name) and Finder._is_host(one.host) and one.port > 0 and one.port < 65536, "nonsense: %s" % [one])
	for round in 500:
		var bytes := PackedByteArray([ID >> 8, ID & 0xFF, 0x84, 0, 0, 0, 0, 3, 0, 0, 0, 0])
		for index in random.randi_range(0, 200):
			bytes.append(random.randi_range(0, 255))
		_expect(_read(bytes).is_empty(), "only nonsense")


func _check_wrong_words() -> void:
	for wrong: Dictionary in [
		{"name": "A".repeat(25)}, {"name": ""}, {"name": " Attic"}, {"name": "At\ntic"}, {"name": "Attic\u202e"}, {"name": "<b>Attic"}, {"name": "At.tic"},
		{"host": ""}, {"host": "attic"}, {"host": "203.0.113.9"}, {"host": "attic.example.home/x"}, {"host": "attic.example.home:1"}, {"host": "me@attic.example.home"},
		{"host": "a".repeat(30) + ".example.home"}, {"host": "attic..home"}, {"host": "-attic.home"},
		{"version": "2"}, {"version": ""}, {"version": "1".repeat(200)}, {"port": 0},
		{"at": []}, {"at": [[203, 0, 113, 9]]}, {"at": [IN_THE_HOUSE, [203, 0, 113, 9]]}, {"at": [[127, 0, 0, 1]]},
	]:
		_expect(_read(_answer([ATTIC.merged(wrong, true)])).is_empty(), "%s is refused" % [wrong])
	_expect(_read(_answer([ATTIC.merged({"host": "ATTIC.example.home"}, true)])) == [ATTIC], "a name is the same in large letters")


## Each of them is a workshop for a game that knows it by this name, and none for any other game.
func _check_foreign_names() -> void:
	for foreign: String in [STRANGER.host, "barn.example.home", "example.home", "attic.example.home.example.com", "an.attic.example.home",
			"attic.example.hom", "attic.example.homes", "attic-example.home", "att1c.example.home"]:
		var workshop := ATTIC.merged({"host": foreign}, true)
		_expect(Finder.read(_answer([workshop]), ID, foreign) == [workshop], "%s is well announced" % foreign)
		_expect(_read(_answer([workshop])).is_empty(), "%s is not ours" % foreign)
		var other := workshop.merged({"name": "Shed"}, true)
		_expect(_read(_answer([other, ATTIC])) == [ATTIC] and _read(_answer([ATTIC, other])) == [ATTIC], "only ours beside %s" % foreign)
	_expect(Finder.read(_answer([ATTIC]), ID, "").is_empty(), "without a name nobody is ours")


func _check_addresses() -> void:
	# The networks at home, by their first two numbers.
	for network: Array in [[10, 0], [10, 255], [172, 16], [172, 31], [192, 168]]:
		_expect(Finder.is_private("%d.%d.0.1" % network), "%s is in the house" % [network])
	for address: String in ["fd12:3456::1", "fc00::1"]:
		_expect(Finder.is_private(address), "%s is in the house" % address)
	for address: String in ["", "x", "8.8.8.8", "172.15.0.1", "172.32.0.1", "192.169.0.1", "169.254.1.1", "127.0.0.1", "0.0.0.0", "224.0.0.251", "::1", "fe80::1", "2001:db8::1", "fc::1", "1.10.0.1"]:
		_expect(not Finder.is_private(address), "%s is not" % address)


# What the player is asked.


func _check_given_address() -> void:
	ProjectSettings.set_setting("live/address", "ws://127.0.0.1:1/live")
	await _begin()
	_expect(_finder() == null and _link.address == "ws://127.0.0.1:1/live", "a game that was given an address does not look")
	await _end()
	ProjectSettings.set_setting("live/address", "")


func _check_no_name() -> void:
	ProjectSettings.set_setting("live/host", "")
	await _begin()
	_expect(_finder() == null, "a game that was told no name does not look")
	await create_timer(0.3, true, false, true).timeout
	_expect(_network.get_available_packet_count() == 0 and _link.address.is_empty(), "and asks nobody")
	await _end()
	# As it stands in a certificate, in whatever letters.
	ProjectSettings.set_setting("live/host", "Attic.example.home")


func _check_not_found() -> void:
	await _begin()
	var start := Time.get_ticks_msec()
	_expect(not (await _asked()).is_empty(), "it asks the network")
	while _finder() != null and _question() == null and Time.get_ticks_msec() - start < WAIT_MSEC:
		await process_frame
	var took := Time.get_ticks_msec() - start
	_expect(took > 2500 and took < 5000, "it listens for three seconds: %d" % took)
	_expect(_question() == null and _link.address.is_empty() and _link.panel._lines.get_child_count() == 0, "nothing is shown, and the game goes on as always")
	_expect(_network.get_available_packet_count() == 0, "it has asked once")
	await _end()


func _check_only_nonsense() -> void:
	await _begin()
	var id := await _asked()
	for bytes: PackedByteArray in ["hello".to_utf8_buffer(), id, id + PackedByteArray([0x84, 0]), id + _answer([ATTIC.merged({"at": [[203, 0, 113, 9]]})]).slice(2)]:
		_network.put_packet(bytes)
	for index in 100:
		_network.put_packet(id)
	var start := Time.get_ticks_msec()
	while _finder() != null and _question() == null and Time.get_ticks_msec() - start < WAIT_MSEC:
		await process_frame
	_expect(_finder() == null and _question() == null and _link.address.is_empty(), "nonsense is as nobody, and nothing is shown")
	await _end()


## More of them than are ever offered, and they come first.
func _check_stranger() -> void:
	await _begin()
	var id := await _asked()
	var strangers := range(Finder.MOST_WORKSHOPS + 1).map(func(index: int) -> Dictionary: return STRANGER.merged({"port": 443 + index}, true))
	for stranger: Dictionary in strangers:
		_network.put_packet(id + _answer([stranger]).slice(2))
	var start := Time.get_ticks_msec()
	while _finder() != null and _question() == null and Time.get_ticks_msec() - start < WAIT_MSEC:
		await process_frame
	_expect(_finder() == null and _question() == null and _link.address.is_empty(), "a stranger is never offered")
	await _end()

	await _begin()
	id = await _asked()
	for workshop: Dictionary in strangers + [ATTIC]:
		_network.put_packet(id + _answer([workshop]).slice(2))
	var question := await _wait_for_question()
	_expect(_words(question) == ["Workshop found. Connect?", "No", "Yes, Attic\nattic.example.home"], "strangers do not hide ours: %s" % [_words(question)])
	await _wait_until_it_hears(question)
	await _press(KEY_ESCAPE)
	await _end()


func _check_no() -> void:
	await _begin()
	await _tell([ATTIC])
	var question := await _wait_for_question()
	_expect(_words(question) == ["Workshop found. Connect?", "No", "Yes, Attic\nattic.example.home"], "the question: %s" % [_words(question)])
	_expect(_link.address.is_empty(), "nothing happens before a yes")
	# Somebody was pressing keys already.
	await create_timer(0.2, true, false, true).timeout
	await _press(KEY_ENTER)
	_expect(_question() != null, "a key that was meant for the menu is no answer")
	await _wait_until_it_hears(question)
	await _press(KEY_ENTER)
	_expect(_question() == null and _link.address.is_empty(), "the first thing to press says no")
	await process_frame
	_expect(_finder() == null, "and it does not ask again")
	await _end()

	await _begin()
	await _tell([ATTIC])
	question = await _wait_for_question()
	await _wait_until_it_hears(question)
	await _press(KEY_DOWN)
	await _press(KEY_ESCAPE)
	_expect(_question() == null and _link.address.is_empty(), "Escape says no")
	await _end()


func _check_yes() -> void:
	await _begin()
	var looked_up: Array[String] = []
	_finder().resolve = func(host: String) -> PackedStringArray:
		looked_up.append(host)
		return PackedStringArray(["fd00::5"])
	_finder().patience = 0.2
	await _tell([ATTIC])
	var question := await _wait_for_question()
	_expect(looked_up.is_empty(), "no name is looked up before a yes")
	await _wait_until_it_hears(question)
	await _press_button(JOY_BUTTON_DPAD_DOWN)
	await _press_button(JOY_BUTTON_A)
	_expect(_question() == null and looked_up == ["attic.example.home"] and _link.address == "wss://attic.example.home/live", "a yes with the gamepad: %s" % _link.address)
	while _finder() != null:
		await process_frame
	_expect("does not answer" in _link.panel._toast_words.text, "the player hears that nobody is there")
	await _end()


func _check_two() -> void:
	await _begin()
	_finder().resolve = func(_host: String) -> PackedStringArray: return PackedStringArray(["fd00::7", "fd00::8"])
	var id := await _asked()
	# One of them in two networks.
	for workshop: Dictionary in [ATTIC, BARN, ATTIC]:
		_network.put_packet(id + _answer([workshop]).slice(2))
	var question := await _wait_for_question()
	_expect(_words(question) == ["2 workshops found. Connect to one?", "No", "Attic\nattic.example.home", "Barn 2\nattic.example.home"], "both can be chosen: %s" % [_words(question)])
	await _wait_until_it_hears(question)
	await _tap(Vector2(4, 4))
	_expect(_question() != null, "a finger beside it does nothing")
	await _tap((question._list.get_child(2) as Button).get_global_rect().get_center())
	_expect(_question() == null and _link.address == "wss://attic.example.home:8443/live", "a finger chooses the second: %s" % _link.address)
	await _end()


func _check_outside() -> void:
	for addresses: Array in [["203.0.113.9"], ["fd00::5", "203.0.113.9"], []]:
		await _begin()
		_finder().resolve = func(_host: String) -> PackedStringArray: return PackedStringArray(addresses)
		await _tell([ATTIC])
		var question := await _wait_for_question()
		await _wait_until_it_hears(question)
		await _press(KEY_DOWN)
		await _press(KEY_ENTER)
		_expect(_link.address.is_empty(), "the name leads to %s, and nobody goes there" % [addresses])
		await _end()


## The link speaks only to somebody with a good certificate for the very name in the address. To anybody
## else it never says hello, and its code stays here.
func _check_certificate() -> void:
	_expect(await _speaks_to("localhost", true), "a good certificate for this name")
	_expect(not await _speaks_to("localhost", false), "a certificate that nobody vouches for is refused")
	_expect(not await _speaks_to(STRANGER.host, true), "a good certificate for another name is refused")


## Whether the link says anything to a server at localhost whose certificate is for `name`.
func _speaks_to(name: String, is_vouched_for: bool) -> bool:
	var crypto := Crypto.new()
	var key := crypto.generate_rsa(2048)
	var certificate := crypto.generate_self_signed_certificate(key, "CN=" + name)
	var options := TLSOptions.server(key, certificate)
	var server := TCPServer.new()
	_expect(server.listen(0, LOCAL) == OK, "a server with a certificate for " + name)
	await _begin()
	if is_vouched_for:
		_link.certificates = TLSOptions.client(certificate)
	_link.address = "wss://localhost:%d/live" % server.get_local_port()
	_link.set_process(true)
	var streams: Array[StreamPeerTLS] = []
	var was_refused := false
	var has_spoken := false
	var start := Time.get_ticks_msec()
	while not was_refused and not has_spoken and Time.get_ticks_msec() - start < WAIT_MSEC:
		if server.is_connection_available():
			var stream := StreamPeerTLS.new()
			stream.accept_stream(server.take_connection(), options)
			streams.append(stream)
		for stream in streams:
			stream.poll()
			has_spoken = has_spoken or stream.get_status() == StreamPeerTLS.STATUS_CONNECTED and stream.get_available_bytes() > 0
		was_refused = not streams.is_empty() and _link._socket == null
		await process_frame
	_expect(was_refused != has_spoken and not _link.is_linked, "it is decided for " + name)
	await _end()
	return has_spoken


# The parts of an answer.


## What a computer in the house answers. `more` is added to its words, `at` are its addresses.
func _answer(workshops: Array) -> PackedByteArray:
	var bytes := PackedByteArray([ID >> 8, ID & 0xFF, 0x84, 0, 0, 1, 0, workshops.size(), 0, 0, 0, 0])
	var service := bytes.size()
	bytes += _name("_nokomon-live._tcp.local") + PackedByteArray([0, 12, 0, 1])
	var others := 0
	var instances: Array[int] = []
	for workshop: Dictionary in workshops:
		# As a real one does it: the names lead back to the first one.
		var label: PackedByteArray = workshop.name.to_utf8_buffer()
		bytes += PackedByteArray([0xC0, service]) + _record(12, label.size() + 3)
		instances.append(bytes.size())
		bytes += PackedByteArray([label.size()]) + label + PackedByteArray([0xC0, service])
	for index in workshops.size():
		var workshop: Dictionary = workshops[index]
		var instance := PackedByteArray([0xC0 | instances[index] >> 8, instances[index] & 0xFF])
		var computer := _name("computer%d.local" % index)
		var port: int = workshop.port
		bytes += instance + _record(33, 6 + computer.size()) + PackedByteArray([0, 0, 0, 0, port >> 8, port & 0xFF]) + computer
		var words := PackedByteArray()
		for word: String in ["v=" + workshop.get("version", "1"), "host=" + workshop.host] + workshop.get("more", []):
			words += PackedByteArray([word.length()]) + word.to_utf8_buffer()
		bytes += instance + _record(16, words.size()) + words
		others += 2
		for address: Array in workshop.get("at", [IN_THE_HOUSE]):
			bytes += computer + _record(1, 4) + PackedByteArray(address)
			others += 1
	bytes[11] = others
	return bytes


static func _record(kind: int, size: int) -> PackedByteArray:
	return PackedByteArray([0, kind, 0x80, 1, 0, 0, 0, 10, size >> 8, size & 0xFF])


static func _name(text: String) -> PackedByteArray:
	var bytes := PackedByteArray()
	for label in text.split("."):
		bytes.append(label.length())
		bytes += label.to_utf8_buffer()
	bytes.append(0)
	return bytes


func _read(bytes: PackedByteArray) -> Array:
	return Finder.read(bytes, ID, ATTIC.host)


# The game.


## The link as in a build. It does not run by itself, so that it never looks up a made-up name.
func _begin() -> void:
	while _network.get_available_packet_count() > 0:
		_network.get_packet()
	_link = (load(LINK) as GDScript).new()
	root.add_child(_link)
	_link.set_process(false)
	await process_frame


func _end() -> void:
	_link.panel.queue_free()
	_link.queue_free()
	await process_frame


func _finder() -> Node:
	for child in _link.get_children():
		if child.get_script() == Finder and not child.is_queued_for_deletion():
			return child
	return null


func _question() -> CanvasLayer:
	for child in _link.panel.get_children():
		if child is Finder.Question and not child.is_queued_for_deletion():
			return child
	return null


## The number of the question that came over the network, as its two bytes.
func _asked() -> PackedByteArray:
	var start := Time.get_ticks_msec()
	while _network.get_available_packet_count() == 0 and Time.get_ticks_msec() - start < WAIT_MSEC:
		await process_frame
	var bytes := _network.get_packet()
	_network.set_dest_address(LOCAL, _network.get_packet_port())
	return bytes.slice(0, 2)


func _tell(workshops: Array) -> void:
	_network.put_packet((await _asked()) + _answer(workshops).slice(2))


func _wait_for_question() -> CanvasLayer:
	var start := Time.get_ticks_msec()
	while _question() == null and Time.get_ticks_msec() - start < WAIT_MSEC:
		await process_frame
	_expect(_question() != null, "the player is asked")
	return _question()


func _wait_until_it_hears(question: CanvasLayer) -> void:
	while not question._list.is_processing_input():
		await process_frame


## The first words, and what can be chosen.
func _words(question: CanvasLayer) -> Array:
	var title: Label = question._list.get_parent().get_child(0)
	return [title.text] + question._list.get_children().map(func(button: Button) -> String: return button.text)


func _press(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = is_down
		await _send(event)


func _press_button(button: JoyButton) -> void:
	for is_down: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = is_down
		await _send(event)


func _tap(at: Vector2) -> void:
	for is_down: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = root.get_final_transform() * at
		event.pressed = is_down
		await _send(event)


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + message)
